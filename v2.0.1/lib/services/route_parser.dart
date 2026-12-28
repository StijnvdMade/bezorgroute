import '../models/stop.dart';

class ParseReport {
  ParseReport(this.stops, this.warnings, this.rawText);
  final List<DeliveryStop> stops;
  final List<String> warnings;
  final String rawText;
  int get deliveryCount => stops.where((s) => !s.isHub).length;
  int get knownBoxes => stops.where((s) => !s.isHub).fold<int>(0, (sum, s) => sum + (s.boxes ?? 0));
  int get unknownBoxes => stops.where((s) => !s.isHub && s.boxes == null).length;
  // Afgeleid van de stopnummers, niet van hoeveel OCR-regels toevallig lukten.
  int? get estimatedStopCount {
    if (stops.isEmpty) return null;
    final hubs = stops.where((s) => s.isHub).map((s) => s.number).toList();
    if (hubs.isNotEmpty) {
      hubs.sort();
      return hubs.first - 1;
    }
    return stops.map((s) => s.number).reduce((a, b) => a > b ? a : b);
  }
}

class RouteParser {
  // Een foutief herkende tijd mag niet tot het wegvallen van een heel adres leiden.
  static final _row = RegExp(r'^\s*(\d{1,3})\s+(?:([012]?\d\s*[:.]\s*[0-5]\d)\s+)?(.+?)\s*$', caseSensitive: false);
  static final _postcode = RegExp(r'\b([1-9]\d{3})\s*([A-Z]{2})\b', caseSensitive: false);
  static final _house = RegExp(r'^(.+?)\s+(\d{1,5})([A-Za-z]?)\s*(.*)$');

  /// Keep verification and OCR uncertainty for unchanged rows after editing
  /// another row. Only a genuinely changed row loses its previous status.
  static ParseReport revise(ParseReport previous, String input) {
    final parsed = parse(input);
    final old = {for (final stop in previous.stops) stop.number: stop};
    final result = parsed.stops.map((s) {
      final before = old[s.number];
      if (before == null) return s;
      if (before.street == s.street && before.house == s.house &&
          before.addition == s.addition && before.postcode == s.postcode &&
          before.city == s.city && before.note == s.note && before.boxes == s.boxes &&
          before.time == s.time && before.isHub == s.isHub) return before;
      return s;
    }).toList();
    return ParseReport(result, [
      ...parsed.warnings,
      for (final s in result)
        if (s.checkMessage.startsWith('OCR:')) 'Stop ${s.number}: ${s.checkMessage}',
    ], parsed.rawText);
  }

  static ParseReport parse(String input) {
    final result = <DeliveryStop>[];
    final warnings = <String>[];
    final seen = <int>{};
    final lines = input.replaceAll('\r', '').split('\n');

    for (final original in lines) {
      final line = original.trim().replaceAll(RegExp(r'\s{2,}'), ' ');
      final m = _row.firstMatch(line);
      if (m == null) continue;
      final number = int.parse(m.group(1)!);
      if (number > 250 || number < 1) continue;
      final time = (m.group(2) ?? '').replaceAll(' ', '').replaceAll('.', ':');
      var text = m.group(3)!.trim();
      if (text.isEmpty || !RegExp(r'[A-Za-z]{3,}').hasMatch(text)) continue;
      if (!seen.add(number)) {
        warnings.add('Stop $number staat meerdere keren in de herkende tekst.');
        continue;
      }
      if (time.isEmpty) warnings.add('Stop $number: tijd niet goed herkend.');
      final postcodeHits = _postcode.allMatches(text).toList();
      final pc = postcodeHits.isEmpty ? null : postcodeHits.first;
      final ambiguousPostcode = postcodeHits.length > 1;
      if (ambiguousPostcode) {
        warnings.add('Stop $number: meerdere postcodes op één regel. '
            'Dit is waarschijnlijk een samengevoegd adres; corrigeer eerst.');
      }

      if (pc == null) {
        // Hub lines have no postal code; treat other rows as incomplete stops.
        final hub = RegExp(r'\bhub\b', caseSensitive: false).hasMatch(text);
        result.add(DeliveryStop(
          number: number, street: text, house: '', postcode: '', city: '',
          time: time, isHub: hub, boxes: null, sourceLine: original,
          check: AddressCheck.warning,
          checkMessage: hub ? 'Hub: controleer de bestemming handmatig.' : 'Geen postcode gevonden; controleer deze regel.',
        ));
        if (!hub) warnings.add('Stop $number: postcode ontbreekt.');
        continue;
      }

      var before = text.substring(0, pc.start).trim().replaceAll(RegExp(r'[,;]\s*$'), '');
      var after = text.substring(pc.end).trim().replaceFirst(RegExp(r'^[,;]\s*'), '');
      int? boxes;
      final boxMatch = RegExp(r'\s+(\d{1,2})\s*$').firstMatch(after);
      if (boxMatch != null) {
        boxes = int.tryParse(boxMatch.group(1)!);
        after = after.substring(0, boxMatch.start).trim();
      } else {
        warnings.add('Stop $number: aantal dozen ontbreekt of is onduidelijk.');
      }
      after = after.replaceAll(RegExp(r'[,;]\s*$'), '').trim();
      final houseMatch = _house.firstMatch(before);
      if (houseMatch == null) {
        result.add(DeliveryStop(
          number: number, street: before, house: '', postcode: '${pc.group(1)}${pc.group(2)!.toUpperCase()}',
          city: after, time: time, boxes: boxes, sourceLine: original,
          check: AddressCheck.warning, checkMessage: 'Huisnummer niet herkend.',
        ));
        warnings.add('Stop $number: huisnummer ontbreekt.');
        continue;
      }
      final stop = DeliveryStop(
        number: number, street: houseMatch.group(1)!.trim(),
        house: houseMatch.group(2)!, addition: houseMatch.group(3)!.trim(),
        note: houseMatch.group(4)!.replaceAll(RegExp(r'[,;]'), '').trim(),
        postcode: '${pc.group(1)}${pc.group(2)!.toUpperCase()}',
        city: after, time: time, boxes: boxes, sourceLine: original,
        check: ambiguousPostcode ? AddressCheck.warning : AddressCheck.unchecked,
        checkMessage: ambiguousPostcode
            ? 'OCR: meerdere postcodes in één regel; eerst corrigeren.' : '',
      );
      if (after.isEmpty) warnings.add('Stop $number: plaats ontbreekt.');
      result.add(stop);
    }

    result.sort((a, b) => a.number.compareTo(b.number));
    if (result.isEmpty) warnings.add('Geen regels herkend. Plak de OCR-tekst of voeg adressen handmatig toe.');
    if (result.isNotEmpty) {
      for (var i = 1; i <= result.last.number; i++) {
        if (!seen.contains(i)) warnings.add('Stop $i ontbreekt in de herkenning.');
      }
    }
    return ParseReport(result, warnings, input);
  }
}
