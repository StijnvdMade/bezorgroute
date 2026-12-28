import 'dart:math' as math;

import '../models/stop.dart';
import 'route_parser.dart';

/// Een woord met pixelcoordinaten in de oorspronkelijke (eventueel geroteerde)
/// foto. De parser is onafhankelijk van ML Kit en testbaar met flutter test.
class OcrCell {
  const OcrCell(this.text, this.left, this.top, this.right, this.bottom);
  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;
  double get x => (left + right) / 2;
  double get y => (top + bottom) / 2;
  double get width => right - left;
  double get height => bottom - top;
}

class RowBand {
  const RowBand(
    this.number,
    this.left,
    this.right,
    this.y,
    this.slope,
    this.pitch,
  );
  final int number;
  final double left, right, y, slope, pitch;
}

/// Een vaste tabel wordt met behulp van de gedrukte STOP-kolom en de afstand
/// tussen regels gereconstrueerd. Cruciaal: een ontbrekend stopnummer vergroot
/// NOOIT de hoogte van de vorige rij. Daardoor kunnen twee adressen niet meer
/// stilzwijgend aan elkaar worden geplakt.
class OcrTableParser {
  static final RegExp _digits = RegExp(r'^\d{1,3}[.)]?$');
  static final RegExp _time = RegExp(r'^(?:[01]?\d|2[0-3])\s*[:.]\s*[0-5]\d$');
  static final RegExp _postcode = RegExp(
    r'\b[1-9]\d{3}\s*[A-Z]{2}\b',
    caseSensitive: false,
  );
  static final RegExp _notHeader = RegExp(r'[^A-Z]');

  static double _median(Iterable<double> values) {
    final sorted = values.where((v) => v.isFinite).toList()..sort();
    if (sorted.isEmpty) return 0;
    final i = sorted.length ~/ 2;
    return sorted.length.isOdd ? sorted[i] : (sorted[i - 1] + sorted[i]) / 2;
  }

  static String _norm(String v) => v.toUpperCase().replaceAll(_notHeader, '');

  static String _join(Iterable<OcrCell> words) {
    final ordered = words.toList()..sort((a, b) => a.left.compareTo(b.left));
    return ordered
        .map((w) => w.text.trim())
        .where((s) => s.isNotEmpty)
        .join(' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static ParseReport _fallback(String raw) {
    final parsed = RouteParser.parse(raw);
    return ParseReport(
      parsed.stops
          .map(
            (s) => s.isHub
                ? s
                : s.copyWith(
                    check: AddressCheck.warning,
                    checkMessage:
                        'OCR: tabelindeling niet betrouwbaar herkend; corrigeer of bevestig deze regel.',
                  ),
          )
          .toList(),
      [
        'Tabelindeling kon niet worden herkend. Gebruik een scherpere foto of '
            'controleer iedere regel handmatig voordat je navigeert.',
        ...parsed.warnings,
      ],
      parsed.rawText,
    );
  }

  static int? _number(String v) {
    if (!_digits.hasMatch(v.trim())) return null;
    return int.tryParse(v.replaceAll(RegExp(r'[^0-9]'), ''));
  }

  static ParseReport parse(
    List<OcrCell> input, {
    String fallbackText = '',
    void Function(RowBand)? onRow,
  }) {
    final cells = input
        .where((c) => c.text.trim().isNotEmpty && c.width > 0 && c.height > 0)
        .toList();
    if (cells.isEmpty) return _fallback(fallbackText);

    OcrCell? header(String name) {
      final matching = cells.where((c) => _norm(c.text) == name).toList()
        ..sort((a, b) => a.top.compareTo(b.top));
      return matching.isEmpty ? null : matching.first;
    }

    final stopHeader = header('STOP');
    final timeHeader = header('TIME');
    final addressHeader = header('ADDRESS');
    final boxesHeader = header('BOXES');
    final headers = [
      stopHeader,
      timeHeader,
      addressHeader,
      boxesHeader,
    ].whereType<OcrCell>().toList();
    final headerY = headers.isEmpty
        ? double.negativeInfinity
        : _median(headers.map((c) => c.y));
    final data = cells.where((c) => c.y > headerY + c.height * .4).toList();
    if (data.isEmpty) return _fallback(fallbackText);

    final times = data.where((c) => _time.hasMatch(c.text.trim())).toList();
    final timeX = timeHeader?.x ?? _median(times.map((c) => c.x));
    if (timeX <= 0) return _fallback(fallbackText);
    final timeWidth = _median(times.map((c) => c.width));
    final timeRight =
        timeHeader?.right ??
        (times.isEmpty ? timeX + 16 : _median(times.map((c) => c.right)));

    final leftNumbers = data
        .where(
          (c) =>
              _number(c.text) != null &&
              c.x < timeX - math.max(4, timeWidth * .25),
        )
        .toList();
    if (leftNumbers.isEmpty) return _fallback(fallbackText);
    final stopX = stopHeader?.x ?? _median(leftNumbers.map((c) => c.x));
    final stopMaxX = (stopX + timeX) / 2;
    final duplicates = <int>{};
    final byNumber = <int, OcrCell>{};
    for (final c in leftNumbers) {
      final n = _number(c.text)!;
      if (n < 1 ||
          n > 250 ||
          c.x >= stopMaxX ||
          (c.x - stopX).abs() > math.max(20, (timeX - stopX) * .43)) {
        continue;
      }
      final previous = byNumber[n];
      if (previous != null && (previous.y - c.y).abs() > c.height) {
        duplicates.add(n);
      }
      if (previous == null ||
          (c.x - stopX).abs() < (previous.x - stopX).abs()) {
        byNumber[n] = c;
      }
    }
    if (byNumber.isEmpty) return _fallback(fallbackText);

    final anchors = byNumber.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final pitches = <double>[];
    for (var i = 0; i < anchors.length; i++) {
      for (var j = i + 1; j < math.min(i + 6, anchors.length); j++) {
        final dn = anchors[j].key - anchors[i].key;
        if (dn < 1 || dn > 8) continue;
        final pitch = (anchors[j].value.y - anchors[i].value.y) / dn;
        if (pitch > 6 && pitch < 250) pitches.add(pitch);
      }
    }
    // Een onbekende rijafstand mag niet betekenen dat we meerdere adresregels
    // tot één regel mogen samenvoegen.
    if (pitches.isEmpty) return _fallback(fallbackText);
    final pitch = _median(pitches);
    final intercept = _median(anchors.map((e) => e.value.y - e.key * pitch));
    final valid = <int, OcrCell>{};
    for (final item in anchors) {
      if ((item.value.y - (intercept + item.key * pitch)).abs() <
          math.max(14, pitch * 1.8)) {
        valid[item.key] = item.value;
      }
    }
    if (valid.isEmpty) return _fallback(fallbackText);

    // Bepaal de scheve loop van een tekstregel over de breedte van de foto.
    final slopes = <double>[];
    for (final anchor in valid.values) {
      final nearby = times.where(
        (t) =>
            (t.y - anchor.y).abs() < pitch * .46 && (t.x - anchor.x).abs() > 20,
      );
      for (final t in nearby) {
        final slope = (t.y - anchor.y) / (t.x - anchor.x);
        if (slope.abs() < .07) slopes.add(slope);
      }
    }
    final slope = slopes.isEmpty
        ? 0.0
        : _median(slopes).clamp(-.04, .04).toDouble();

    double rowY(int n) {
      final known = valid[n];
      if (known != null) return known.y;
      final lower = valid.keys.where((v) => v < n).toList()..sort();
      final upper = valid.keys.where((v) => v > n).toList()..sort();
      if (lower.isNotEmpty && upper.isNotEmpty) {
        final a = lower.last;
        final b = upper.first;
        // Interpolatie tussen werkelijke rijankers corrigeert kleine
        // perspectiefvervormingen, zonder een ontbrekende rij te verliezen.
        if (b - a <= 15) {
          return valid[a]!.y + (valid[b]!.y - valid[a]!.y) * (n - a) / (b - a);
        }
      }
      if (lower.isNotEmpty && n - lower.last < 8) {
        return valid[lower.last]!.y + pitch * (n - lower.last);
      }
      if (upper.isNotEmpty && upper.first - n < 8) {
        return valid[upper.first]!.y - pitch * (upper.first - n);
      }
      return intercept + n * pitch;
    }

    final xMin = data.map((c) => c.left).reduce(math.min);
    final xMax = data.map((c) => c.right).reduce(math.max);
    final extent = xMax - xMin;
    final addressLeft = addressHeader != null
        ? math.max(timeRight + 2, addressHeader.left - 10)
        : timeRight + math.max(4, timeWidth * .16);
    final rightDigits = data
        .where(
          (c) =>
              _number(c.text) != null &&
              c.x > xMin + extent * .78 &&
              c.x > addressLeft,
        )
        .toList();
    final rightDigitX = rightDigits.isEmpty
        ? double.infinity
        : _median(rightDigits.map((c) => c.x));
    final boxLeft = boxesHeader?.left != null
        ? boxesHeader!.left - math.max(9, boxesHeader.width * .17)
        : rightDigitX.isFinite
        ? rightDigitX - math.max(9, extent * .035)
        : double.infinity;

    final maxN = valid.keys.reduce(math.max);
    final minN = valid.keys.reduce(math.min);
    final centers = {for (var n = minN; n <= maxN; n++) n: rowY(n)};
    final rows = <int, List<OcrCell>>{};
    for (final c in data) {
      var nearest = -1;
      var best = double.infinity;
      for (var n = minN; n <= maxN; n++) {
        final diff = (c.y - (centers[n]! + slope * (c.x - stopX))).abs();
        if (diff < best) {
          best = diff;
          nearest = n;
        }
      }
      if (nearest > 0 &&
          best <= math.min(pitch * .47, pitch * .40 + c.height * .13)) {
        rows.putIfAbsent(nearest, () => <OcrCell>[]).add(c);
      }
    }

    final lines = <String>[];
    final outside = data
        .where((c) => _time.hasMatch(c.text) || _postcode.hasMatch(c.text))
        .any((c) {
          final center = c.y - slope * (c.x - stopX);
          return center < centers[minN]! - pitch * .49 ||
              center > centers[maxN]! + pitch * .49;
        });
    final issues = <String>[
      if (outside)
        'Adres of tijd buiten de tabel. Controleer de eerste en laatste rij.',
      for (final number in duplicates)
        'Stop $number staat meerdere keren in de STOP-kolom.',
    ];
    for (var n = minN; n <= maxN; n++) {
      final row = rows[n] ?? [];
      final left = math.max(0.0, xMin - 12);
      if (row.any((c) => c.x > stopMaxX) || !valid.containsKey(n)) {
        onRow?.call(
          RowBand(
            n,
            left,
            xMax + 14,
            centers[n]! + slope * (left - stopX),
            slope,
            pitch,
          ),
        );
      }
      if (row.isEmpty) continue;
      final rowTime = row
          .where(
            (c) =>
                _time.hasMatch(c.text.trim()) &&
                c.x > stopMaxX &&
                c.x < addressLeft,
          )
          .toList();
      final time = rowTime.isEmpty
          ? ''
          : rowTime.first.text.trim().replaceAll(' ', '').replaceAll('.', ':');
      var address = _join(
        row.where((c) => c.x >= addressLeft && c.x < boxLeft),
      );
      if (address.isEmpty) {
        address = _join(
          row.where((c) => c.left > timeRight + 2 && c.x < boxLeft),
        );
      }
      final pcs = _postcode.allMatches(address).length;
      final hub = RegExp(r'\bhub\b', caseSensitive: false).hasMatch(address);
      // Voorgedrukte lege nummers onderaan bevatten geen adres/tijd.
      if (address.isEmpty || (pcs == 0 && !hub && time.isEmpty)) continue;
      if (!valid.containsKey(n)) {
        // Een niet-herkend stopnummer kan uit de regelafstand worden afgeleid,
        // maar alleen wanneer in deze rij daadwerkelijk adresbewijs staat.
        if (pcs == 0 || time.isEmpty) {
          issues.add(
            'Stop $n: nummer niet herkend, adres niet veilig gereconstrueerd.',
          );
          continue;
        }
        issues.add(
          'Stop $n: stopnummer afgeleid uit de rijpositie; controleer het papier.',
        );
      }
      if (!hub && pcs == 0) issues.add('Stop $n: postcode ontbreekt.');
      if (pcs > 1) {
        issues.add(
          'Stop $n: meerdere postcodes op één regel! Corrigeer dit adres vóór navigatie.',
        );
      }
      if (time.isEmpty) issues.add('Stop $n: tijd ontbreekt.');
      final digits = row
          .where((c) => c.x >= boxLeft && _number(c.text) != null)
          .toList();
      int? boxes;
      if (!hub && digits.length == 1) boxes = _number(digits.first.text);
      if (!hub && boxes == null) {
        issues.add('Stop $n: aantal dozen niet betrouwbaar herkend.');
      }
      lines.add(
        '$n${time.isEmpty ? '' : ' $time'} $address'
        '${boxes == null ? '' : ' $boxes'}',
      );
    }

    if (lines.isEmpty) return _fallback(fallbackText);
    final report = RouteParser.parse(lines.join('\n'));
    // Dubbele postcodes mogen niet ongemerkt door PDOK als een ander adres
    // worden geaccepteerd. De stop moet eerst handmatig aangepast worden.
    final unsafe = <int>{...duplicates};
    for (final issue in issues) {
      if (!issue.contains('meerdere postcodes')) continue;
      final number = int.tryParse(
        RegExp(r'Stop (\d+)').firstMatch(issue)?.group(1) ?? '',
      );
      if (number != null) unsafe.add(number);
    }
    final checkedStops = report.stops.map((stop) {
      if (!valid.containsKey(stop.number)) {
        return stop.copyWith(
          check: AddressCheck.warning,
          checkMessage: 'OCR: stopnummer afgeleid. Vergelijk met papier.',
        );
      }
      if (!unsafe.contains(stop.number)) return stop;
      return stop.copyWith(
        check: AddressCheck.warning,
        checkMessage:
            'OCR: meerdere adressen op dezelfde regel; eerst corrigeren.',
      );
    }).toList();
    return ParseReport(
      checkedStops,
      {...report.warnings, ...issues}.toList(),
      lines.join('\n'),
    );
  }
}
