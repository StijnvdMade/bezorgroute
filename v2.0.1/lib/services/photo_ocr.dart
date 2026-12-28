import 'dart:io';
import 'dart:math' as math;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../models/stop.dart';
import 'route_parser.dart';
import 'route_recognizer.dart';
import 'ocr_table_parser.dart';

/// Leest niet één keer alle miniatuur-tekst op het vel: bij een onvolledige
/// eerste poging wordt de tabel in overlappende stroken apart en vergroot
/// uitgelezen. Dit voorkomt dat ML Kit kolommen/regels als blok door elkaar zet.
class PhotoOcr implements RouteRecognizer {
  final ImagePicker _picker = ImagePicker();

  /// Eén foto vanuit de camera, of meerdere foto's achter elkaar uit de galerij.
  /// De afbeeldingsbestanden worden alleen tijdens de scan gebruikt.
  Future<List<XFile>> pickPhotos(ImageSource source, {bool multiple = false}) async {
    if (source == ImageSource.gallery && multiple) {
      return _picker.pickMultiImage(imageQuality: 100, maxWidth: 4200, maxHeight: 4200);
    }
    final picked = await _picker.pickImage(
      source: source, imageQuality: 100, maxWidth: 4200, maxHeight: 4200,
    );
    return picked == null ? <XFile>[] : <XFile>[picked];
  }

  Future<List<XFile>> recoverPhotos() async {
    final response = await _picker.retrieveLostData();
    if (response.isEmpty) return [];
    if (response.exception != null) throw response.exception!;
    return response.files ?? [];
  }

  static List<OcrCell> _cells(RecognizedText result,
      {double scale = 1, double xOffset = 0, double yOffset = 0,
       double? coreStart, double? coreEnd}) {
    final output = <OcrCell>[];
    for (final block in result.blocks) {
      for (final line in block.lines) {
        if (line.elements.isEmpty) {
          final b = line.boundingBox;
          final c = OcrCell(line.text, b.left / scale + xOffset,
              b.top / scale + yOffset, b.right / scale + xOffset,
              b.bottom / scale + yOffset);
          if ((coreStart == null || c.y >= coreStart) &&
              (coreEnd == null || c.y < coreEnd)) output.add(c);
        } else {
          for (final element in line.elements) {
            final b = element.boundingBox;
            final c = OcrCell(element.text, b.left / scale + xOffset,
                b.top / scale + yOffset, b.right / scale + xOffset,
                b.bottom / scale + yOffset);
            if ((coreStart == null || c.y >= coreStart) &&
                (coreEnd == null || c.y < coreEnd)) output.add(c);
          }
        }
      }
    }
    return output;
  }

  static int _confidence(DeliveryStop s) {
    if (s.isHub) return 5;
    var score = 0;
    if (s.postcode.isNotEmpty) score += 10;
    if (s.street.isNotEmpty) score += 3;
    if (s.house.isNotEmpty) score += 3;
    if (s.city.isNotEmpty) score += 2;
    if (s.time.isNotEmpty) score += 2;
    if (s.boxes != null) score += 3;
    if (s.sourceLine.split(RegExp(r'\b[1-9]\d{3}\s*[a-zA-Z]{2}\b')).length > 2) {
      score -= 25; // meerdere adressen in dezelfde regel
    }
    if (s.checkMessage.startsWith('OCR:')) score -= 30;
    return score;
  }

  static ParseReport _combine(ParseReport one, ParseReport two) {
    final selected = <int, DeliveryStop>{};
    final conflicts = <int>{};
    // Behoud OCR-tegenstrijdigheden die al in een eerdere scan zijn gevonden.
    // Bij een derde scan mogen deze waarschuwingen niet verdwijnen doordat
    // één van de kandidaten toevallig een hogere scoringswaarde krijgt.
    for (final stop in [...one.stops, ...two.stops]) {
      if (stop.checkMessage.contains('onafhankelijke scans verschillen') ||
          stop.checkMessage.contains('scans geven verschillende adressen')) {
        conflicts.add(stop.number);
      }
    }
    for (final warning in [...one.warnings, ...two.warnings]) {
      if (warning.contains('HANDMATIG CONTROLEREN') &&
          warning.contains('OCR-pogingen')) {
        final number = int.tryParse(RegExp(r'Stop (\d+)').firstMatch(warning)?.group(1) ?? '');
        if (number != null) conflicts.add(number);
      }
    }
    for (final stop in [...one.stops, ...two.stops]) {
      final previous = selected[stop.number];
      if (previous == null) {
        selected[stop.number] = stop;
        continue;
      }
      final bothComplete = previous.postcode.isNotEmpty && stop.postcode.isNotEmpty &&
          previous.house.isNotEmpty && stop.house.isNotEmpty;
      if (bothComplete && (previous.postcode != stop.postcode ||
          previous.house.toLowerCase() != stop.house.toLowerCase() ||
          previous.street.toLowerCase() != stop.street.toLowerCase())) {
        conflicts.add(stop.number);
      }
      if (previous.boxes != null && stop.boxes != null && previous.boxes != stop.boxes) {
        conflicts.add(stop.number);
      }
      if (_confidence(stop) > _confidence(previous)) selected[stop.number] = stop;
    }
    var all = selected.values.toList()..sort((a, b) => a.number.compareTo(b.number));
    all = all.map((s) => conflicts.contains(s.number) ? s.copyWith(
        check: AddressCheck.warning,
        checkMessage: 'OCR: onafhankelijke scans verschillen over adres of dozen; controleer het papier.') : s).toList();

    final reportLines = all.map((s) {
      if (s.sourceLine.trim().isNotEmpty) return s.sourceLine.trim();
      if (s.isHub) return '${s.number} ${s.time} ${s.street}'.trim();
      return '${s.number} ${s.time} ${s.street} ${s.house}${s.addition} ${s.note} '
          '${s.postcode} ${s.city}${s.boxes == null ? '' : ' ${s.boxes}'}'.trim();
    }).join('\n');
    final base = RouteParser.parse(reportLines);
    final warnings = <String>{};
    warnings.addAll(base.warnings);
    // Bewaar alleen waarschuwingen die na het samenvoegen nog relevant zijn.
    for (final warning in [...one.warnings, ...two.warnings]) {
      if (warning.contains('stopnummer afgeleid uit de rijpositie')) {
        final number = int.tryParse(RegExp(r'Stop (\d+)').firstMatch(warning)?.group(1) ?? '');
        if (number != null && selected.containsKey(number)) warnings.add(warning);
      }
    }
    for (final n in conflicts) {
      warnings.add('Stop $n: twee OCR-pogingen kwamen niet overeen. HANDMATIG CONTROLEREN.');
    }
    for (final s in all) {
      if (s.checkMessage.startsWith('OCR:')) warnings.add('Stop ${s.number}: ${s.checkMessage}');
    }
    if (all.isNotEmpty) {
      final hubNumbers = all.where((s) => s.isHub).map((s) => s.number).toList();
      final deliveryNumbers = all.where((s) => !s.isHub).map((s) => s.number).toList();
      final expected = hubNumbers.isNotEmpty ? hubNumbers.reduce(math.min) - 1 :
          (deliveryNumbers.isEmpty ? 0 : deliveryNumbers.reduce(math.max));
      final present = all.where((s) => !s.isHub).map((s) => s.number).toSet();
      final absent = [for (var n = 1; n <= expected; n++) if (!present.contains(n)) n];
      if (absent.isNotEmpty) warnings.add('ONVOLLEDIGE LIJST: stopnummers ontbreken: ${absent.join(', ')}.');
    }
    return ParseReport(all, warnings.toList(), reportLines);
  }

  static math.Rectangle<int> _tableArea(List<OcrCell> cells, int width, int height) {
    OcrCell? find(String text) {
      for (final c in cells) {
        if (c.text.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '') == text) return c;
      }
      return null;
    }
    final stop = find('STOP');
    final time = find('TIME');
    final address = find('ADDRESS');
    final boxes = find('BOXES');
    final found = [stop, time, address, boxes].whereType<OcrCell>().toList();
    if (found.length < 3 || stop == null || boxes == null) {
      return math.Rectangle<int>(0, 0, width, height);
    }
    final left = math.max(0, (stop.left - 35).floor());
    final right = math.min(width, (boxes.right + 35).ceil());
    final top = math.max(0, (found.map((c) => c.top).reduce(math.min) - 28).floor());
    // Snij de onderkant NOOIT af op basis van het laatst herkende stopnummer.
    // Juist ontbrekende OCR-regels onderaan moeten bij de nieuwe scan alsnog
    // gevonden kunnen worden. Een onduidelijke lijst telt dus altijd volledig
    // mee tot de onderrand van de foto.
    if (right - left < 100 || height - top < 120) {
      return math.Rectangle<int>(0, 0, width, height);
    }
    return math.Rectangle<int>(left, top, right - left, height - top);
  }

  @override
  Future<ParseReport> recognize(String filePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    Directory? workDir;
    try {
      final first = await recognizer.processImage(InputImage.fromFilePath(filePath));
      final initialCells = _cells(first);
      final initial = OcrTableParser.parse(initialCells, fallbackText: first.text);
      // Een aaneengesloten reeks stopnummers is niet voldoende bewijs dat
      // alle woorden goed gelezen zijn. We doen daarom ook een tweede,
      // vergrote scan om bijvoorbeeld huisnummers of dooscijfers te toetsen.

      // Het image-package ondersteunt JPG/PNG/WebP. Niet-decodeerbare HEIC
      // foto's behouden de eerste, duidelijke OCR-uitslag als fallback.
      img.Image? decoded;
      try {
        decoded = img.decodeImage(await File(filePath).readAsBytes());
      } catch (_) {
        return ParseReport(initial.stops,
          ['Geavanceerde scan niet beschikbaar voor dit fotoformaat.', ...initial.warnings],
          initial.rawText);
      }
      if (decoded == null) return initial;
      final photo = img.bakeOrientation(decoded);
      final region = _tableArea(initialCells, photo.width, photo.height);
      // V1.4: herken meerdere kleine stukken. Een klein gedrukt adres is op
      // een foto van 55 regels soms maar 10-15 pixels hoog. We bewaren de
      // exacte originele woordcoordinaten zodat kolommen niet door elkaar
      // worden gehaald. Twee onafhankelijke beeldvarianten maken slechte
      // contrasten zichtbaar zonder blind OCR-tekst samen te plakken.
      const count = 8;
      workDir = await Directory.systemTemp.createTemp('bezorgroute_ocr_');
      final variants = <ParseReport>[];
      for (var variant = 0; variant < 2; variant++) {
        final tokens = <OcrCell>[];
        for (var i = 0; i < count; i++) {
          final coreStart = region.top + region.height * i / count;
          final coreEnd = region.top + region.height * (i + 1) / count;
          final overlap = math.max(24.0, region.height / 120);
          final y0 = math.max(0, (coreStart - overlap).floor());
          final y1 = math.min(photo.height, (coreEnd + overlap).ceil());
          if (y1 <= y0) continue;
          final crop = img.copyCrop(photo, x: region.left, y: y0,
              width: region.width, height: y1 - y0);
          final scale = math.max(1.0, math.min(3.2, 2700 / crop.width));
          var processed = scale > 1
              ? img.copyResize(crop, width: (crop.width * scale).round(),
                  interpolation: img.Interpolation.linear)
              : crop;
          if (variant == 1) {
            // Grijs + matig contrast: vermindert het effect van de grijze
            // afwisselende rijen en schaduw, maar behoudt dunne lettervormen.
            processed = img.grayscale(processed);
            processed = img.adjustColor(processed, contrast: 1.20, gamma: 0.93);
          }
          final path = '${workDir.path}/strook_${variant}_$i.jpg';
          await File(path).writeAsBytes(img.encodeJpg(processed, quality: 97));
          final found = await recognizer.processImage(InputImage.fromFilePath(path));
          tokens.addAll(_cells(found,
              scale: scale,
              xOffset: region.left.toDouble(),
              yOffset: y0.toDouble(),
              coreStart: coreStart,
              coreEnd: i == count - 1 ? coreEnd + 1 : coreEnd));
        }
        // De eerste strook hoeft niet per se de kopregel te bevatten.
        // Originale kolomkoppen zijn betrouwbare referentie voor alle stroken.
        tokens.addAll(initialCells.where((c) =>
            ['STOP', 'TIME', 'ADDRESS', 'BOXES'].contains(
                c.text.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), ''))));
        variants.add(OcrTableParser.parse(tokens));
      }
      // De onafhankelijke scans worden per stopnummer beoordeeld.
      // Afwijkende volledige adressen worden uitdrukkelijk gemarkeerd:
      // nooit stilzwijgend een gok naar Google Maps doorsturen.
      final combined = _combine(_combine(initial, variants[0]), variants[1]);
      final added = combined.deliveryCount - initial.deliveryCount;
      return ParseReport(combined.stops, [
        if (added > 0) 'Nauwkeurige OCR heeft $added aanvullende stop(s) herkend.',
        'Tip: maak bij 45+ regels twee scherpe foto’s per vel (boven- en onderhelft met overlap).',
        ...combined.warnings,
      ], combined.rawText);
    } finally {
      await recognizer.close();
      if (workDir != null) {
        try { await workDir.delete(recursive: true); } catch (_) { /* best-effort */ }
      }
    }
  }
}
