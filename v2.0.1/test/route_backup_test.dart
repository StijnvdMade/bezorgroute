import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/route_backup.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:bezorgroute/services/route_batch.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final list = RouteParser.parse(
    '1 12:00 Fictiefpad 12, 3 hoog, 1234ZZ, Testdorp 1\n'
    '2 12:05 Fictiefpad 18, 1234ZZ, Testdorp 3\n3 12:20 Hub Testdorp',
  ).stops;
  test(
    'Herstel de voortgang en oorspronkelijke tekst zonder Maps te vertrouwen',
    () {
      final s = list.first.copyWith(
        check: AddressCheck.verified,
        latitude: 52,
        longitude: 5,
        state: StopState.delivered,
      );
      final text = RouteBackup(
        [s, list[1].copyWith(state: StopState.skipped), list.last],
        2,
        4,
      ).encode();
      final restored = RouteBackup.decode(text);
      expect(restored.expectedStops, 2);
      expect(restored.expectedBoxes, 4);
      expect(restored.stops.last.isHub, isTrue);
      expect(restored.stops[1].state, StopState.skipped);
      expect(restored.stops.first.state, StopState.delivered);
      expect(restored.stops.first.check, AddressCheck.unchecked);
      expect(restored.stops.first.hasCoordinates, isFalse);
      expect(restored.stops.first.sourceLine, s.sourceLine);
      expect(restored.stops.first.floor, '3 hoog');
    },
  );
  test('Weiger beschadigde kopieën en dubbele nummers', () {
    final bad = RouteBackup([list.first, list.first], null, null).encode();
    expect(() => RouteBackup.decode(bad), throwsFormatException);
    expect(
      () => RouteBackup.decode('${RouteBackup.prefix}{'),
      throwsFormatException,
    );
    expect(
      () => RouteBackup.decode('${RouteBackup.prefix}{"stops":[null]}'),
      throwsFormatException,
    );
  });
  test('Een teruggezette eerdere stop gaat voor een oude navigatiegroep', () {
    expect(RouteBatch.active(list, [2]), isEmpty);
    expect(RouteBatch.next(list, [2], 10).map((s) => s.number), [1, 2]);
  });
  test('Afwijkende tijd en dubbele regels blijven zichtbaar', () {
    final input = RouteParser.parse(
      '1 25:18 Fictiefpad 1, 1234ZZ, Testdorp 1\n'
      '2 15:70 Fictiefpad 2, 1234ZZ, Testdorp 2\nongeldig',
    );
    expect(input.uncertainNumbers, {1, 2});
    expect(input.skippedLines, isTrue);
    final revised = RouteParser.revise(
      input,
      '1 12:00 Fictiefpad 8, 1234ZZ, Testdorp 3',
    );
    expect(revised.stops.single.sourceLine, input.stops.first.sourceLine);
  });
}
