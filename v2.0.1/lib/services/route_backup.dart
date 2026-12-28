import 'dart:convert';
import '../models/stop.dart';

/// Portable copy of a shift. A copied route is untrusted input. Never import
/// a verification, external launch state or GPS override from the clipboard.
class RouteBackup {
  const RouteBackup(this.stops, this.expectedStops, this.expectedBoxes);
  final List<DeliveryStop> stops;
  final int? expectedStops, expectedBoxes;
  static const prefix = 'BezorgRoute/1\n';

  String encode() =>
      prefix +
      jsonEncode({
        'expectedStops': expectedStops,
        'expectedBoxes': expectedBoxes,
        'stops': [
          for (final s in stops)
            s.toJson()..removeWhere(
              (key, _) => const {
                'latitude',
                'longitude',
                'check',
                'checkMessage',
              }.contains(key),
            ),
        ],
      });

  static RouteBackup decode(String text) {
    const invalid = FormatException('Ongeldige routekopie');
    if (!text.startsWith(prefix) || text.length > 1000000) throw invalid;
    final data = jsonDecode(text.substring(prefix.length));
    if (data is! Map<String, dynamic>) throw invalid;
    final rows = data['stops'];
    if (rows is! List || rows.isEmpty || rows.length > 250) throw invalid;
    final numbers = <int>{};
    final stops = <DeliveryStop>[];
    for (final row in rows) {
      if (row is! Map<String, dynamic>) throw invalid;
      final number = row['number'];
      if (number is! int ||
          number < 1 ||
          number > 250 ||
          !numbers.add(number) ||
          row['isHub'] is! bool ||
          !StopState.values.any((s) => s.name == row['state'])) {
        throw invalid;
      }
      for (final key in [
        'street',
        'house',
        'addition',
        'floor',
        'postcode',
        'city',
        'time',
        'note',
        'sourceLine',
      ]) {
        final field = row[key];
        if (field is! String || field.length > 4000) throw invalid;
      }
      final boxes = row['boxes'];
      if (boxes != null && (boxes is! int || boxes < 0)) throw invalid;
      stops.add(
        DeliveryStop.fromJson({
          ...row,
          'latitude': null,
          'longitude': null,
          'check': AddressCheck.unchecked.name,
          'checkMessage': '',
        }),
      );
    }
    stops.sort((a, b) => a.number.compareTo(b.number));
    final count = data['expectedStops'];
    final boxes = data['expectedBoxes'];
    if (count != null && (count is! int || count < 0 || count > 250)) {
      throw invalid;
    }
    if (boxes != null && (boxes is! int || boxes < 0)) throw invalid;
    return RouteBackup(stops, count as int?, boxes as int?);
  }
}
