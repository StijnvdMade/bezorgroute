import '../models/address_parts.dart';
import '../models/stop.dart';

class ParseReport {
  ParseReport(this.stops, this.warnings, this.rawText);
  final List<DeliveryStop> stops;
  final List<String> warnings;
  final String rawText;
  int get deliveryCount => stops.where((s) => !s.isHub).length;
  int get knownBoxes => stops
      .where((s) => !s.isHub)
      .fold<int>(0, (sum, s) => sum + (s.boxes ?? 0));
  int get unknownBoxes =>
      stops.where((s) => !s.isHub && s.boxes == null).length;
  List<int> get missingNumbers {
    final numbers = stops.map((s) => s.number).toSet();
    return [
      for (var n = 1; n <= (stops.isEmpty ? 0 : stops.last.number); n++)
        if (!numbers.contains(n)) n,
    ];
  }

  Set<int> get repeatedAddresses {
    final first = <String, int>{};
    final repeated = <int>{};
    for (final s in stops.where((s) => !s.isHub && s.hasBasicAddress)) {
      final key = s.fullAddress.toLowerCase().replaceAll(RegExp(r'\s+'), '');
      final previous = first[key];
      if (previous != null) repeated.addAll([previous, s.number]);
      first[key] = s.number;
    }
    return repeated;
  }

  bool get skippedLines => warnings.any(
    (w) => w.contains('overgeslagen') || w.contains('geen adres leesbaar'),
  );
  bool get duplicates =>
      warnings.any((w) => w.contains('staat meerdere keren'));
  Set<int> get uncertainNumbers => {
    ...repeatedAddresses,
    for (final s in stops)
      if (!s.isHub &&
          (!s.hasBasicAddress ||
              s.time.isEmpty ||
              s.boxes == null ||
              s.check == AddressCheck.warning ||
              s.checkMessage.startsWith('OCR:')))
        s.number,
    for (final match
        in warnings
            .map(RegExp(r'Stop (\d+):').firstMatch)
            .whereType<RegExpMatch>())
      int.parse(match[1]!),
  };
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
  static final _row = RegExp(
    r'^\s*(\d{1,3})\s+(?:(\d{1,2}\s*[:.]\s*\d\d)\s+)?(.+?)\s*$',
    caseSensitive: false,
  );
  static final _postcode = RegExp(
    r'\b([1-9]\d{3})\s*([A-Z]{2})\b',
    caseSensitive: false,
  );

  /// Keep verification and OCR uncertainty for unchanged rows after editing
  /// another row. Only a genuinely changed row loses its previous status.
  static ParseReport revise(ParseReport previous, String input) {
    final parsed = parse(input);
    final old = {for (final stop in previous.stops) stop.number: stop};
    final result = parsed.stops.map((s) {
      final before = old[s.number];
      if (before == null) return s;
      if (before.street == s.street &&
          before.house == s.house &&
          before.floor == s.floor &&
          before.addition == s.addition &&
          before.postcode == s.postcode &&
          before.city == s.city &&
          before.note == s.note &&
          before.boxes == s.boxes &&
          before.time == s.time &&
          before.isHub == s.isHub) {
        return before;
      }
      return s.copyWith(sourceLine: before.sourceLine);
    }).toList();
    return ParseReport(result, [
      ...parsed.warnings,
      for (final s in result)
        if (s.checkMessage.startsWith('OCR:'))
          'Stop ${s.number}: ${s.checkMessage}',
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
      if (m == null || int.parse(m[1]!) < 1 || int.parse(m[1]!) > 250) {
        if (line.isNotEmpty && !line.toUpperCase().startsWith('STOP ')) {
          warnings.add(
            'Regel zonder geldig stopnummer overgeslagen. Controleer de tekst.',
          );
        }
        continue;
      }
      final number = int.parse(m.group(1)!);
      final time = (m.group(2) ?? '').replaceAll(' ', '').replaceAll('.', ':');
      var text = m.group(3)!.trim();
      if (!RegExp(r'[a-zA-Z]').hasMatch(text)) {
        warnings.add('Stop $number: geen adres leesbaar.');
        continue;
      }
      if (!seen.add(number)) {
        warnings.add('Stop $number staat meerdere keren in de herkende tekst.');
        continue;
      }
      if (time.isEmpty ||
          int.parse(time.split(':').first) > 23 ||
          int.parse(time.split(':').last) > 59) {
        warnings.add('Stop $number: tijd niet goed herkend.');
      }
      if (text.startsWith('HUB: ')) {
        result.add(
          DeliveryStop(
            number: number,
            time: time,
            street: text.substring(5),
            house: '',
            city: '',
            postcode: '',
            isHub: true,
            sourceLine: original,
          ),
        );
        continue;
      }
      final postcodeHits = _postcode.allMatches(text).toList();
      final pc = postcodeHits.isEmpty ? null : postcodeHits.first;
      final ambiguousPostcode = postcodeHits.length > 1;
      if (ambiguousPostcode) {
        warnings.add(
          'Stop $number: meerdere postcodes op één regel. '
          'Dit is waarschijnlijk een samengevoegd adres; corrigeer eerst.',
        );
      }

      if (pc == null) {
        // Hub lines have no postal code; treat other rows as incomplete stops.
        final hub = RegExp(r'\bhub\b', caseSensitive: false).hasMatch(text);
        result.add(
          DeliveryStop(
            number: number,
            street: text,
            house: '',
            postcode: '',
            city: '',
            time: time,
            isHub: hub,
            boxes: null,
            sourceLine: original,
            check: AddressCheck.warning,
            checkMessage: hub
                ? 'Hub: controleer de bestemming handmatig.'
                : 'Geen postcode gevonden; controleer deze regel.',
          ),
        );
        if (!hub) warnings.add('Stop $number: postcode ontbreekt.');
        continue;
      }

      var before = text
          .substring(0, pc.start)
          .trim()
          .replaceAll(RegExp(r'[,;]\s*$'), '');
      var after = text
          .substring(pc.end)
          .trim()
          .replaceFirst(RegExp(r'^[,;]\s*'), '');
      int? boxes;
      final boxMatch = RegExp(r'\s+(\d{1,2})\s*$').firstMatch(after);
      if (boxMatch != null) {
        boxes = int.tryParse(boxMatch.group(1)!);
        after = after.substring(0, boxMatch.start).trim();
      } else {
        warnings.add('Stop $number: aantal dozen ontbreekt of is onduidelijk.');
      }
      after = after.replaceAll(RegExp(r'[,;]\s*$'), '').trim();
      final houseMatch = AddressParts.parse(before);
      if (houseMatch == null) {
        result.add(
          DeliveryStop(
            number: number,
            street: before,
            house: '',
            postcode: '${pc.group(1)}${pc.group(2)!.toUpperCase()}',
            city: after,
            time: time,
            boxes: boxes,
            sourceLine: original,
            check: AddressCheck.warning,
            checkMessage: 'Huisnummer niet herkend.',
          ),
        );
        warnings.add('Stop $number: huisnummer ontbreekt.');
        continue;
      }
      final stop = DeliveryStop(
        number: number,
        street: houseMatch.street,
        house: houseMatch.house,
        addition: houseMatch.addition,
        floor: houseMatch.floor,
        note: houseMatch.note,
        postcode: '${pc.group(1)}${pc.group(2)!.toUpperCase()}',
        city: after,
        time: time,
        boxes: boxes,
        sourceLine: original,
        check: ambiguousPostcode
            ? AddressCheck.warning
            : AddressCheck.unchecked,
        checkMessage: ambiguousPostcode
            ? 'OCR: meerdere postcodes in één regel; eerst corrigeren.'
            : '',
      );
      if (after.isEmpty) warnings.add('Stop $number: plaats ontbreekt.');
      result.add(stop);
    }

    result.sort((a, b) => a.number.compareTo(b.number));
    if (result.isEmpty) {
      warnings.add(
        'Geen regels herkend. Plak de OCR-tekst of voeg adressen handmatig toe.',
      );
    }
    if (result.isNotEmpty) {
      for (var i = 1; i <= result.last.number; i++) {
        if (!seen.contains(i)) {
          warnings.add('Stop $i ontbreekt in de herkenning.');
        }
      }
    }
    return ParseReport(result, warnings, input);
  }
}
