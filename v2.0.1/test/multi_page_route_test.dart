import 'package:flutter_test/flutter_test.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:bezorgroute/services/multi_page_route.dart';

void main() {
  final firstPage = RouteParser.parse('''
1 14:17 Hartenveld 28, 1359HT, Almere 1
2 14:21 Hartenveld 26, 1359HT, Almere 1
3 14:33 Peppengouw 32, 1351NC, Almere 1
''');
  final secondPage = RouteParser.parse('''
4 14:41 Groenhof 68, 1352AE, Almere 1
5 14:49 Buitenhof 38, 1354GK, Almere 2
''');

  test('voorkant en achterkant combineren in stopnummer-volgorde', () {
    final merged = MultiPageRoute.merge([secondPage, firstPage]);
    expect(merged.hasConflicts, false);
    expect(merged.report.deliveryCount, 5);
    expect(merged.report.knownBoxes, 6);
    expect(merged.report.stops.map((s) => s.number).toList(), [1, 2, 3, 4, 5]);
    expect(merged.addedStops, 5);
  });

  test('dezelfde stop op meerdere paginas wordt niet dubbel geteld', () {
    final repeat = RouteParser.parse(
      '3 14:33 Peppengouw 32, 1351NC, Almere 1\n'
      '4 14:41 Groenhof 68, 1352AE, Almere 1',
    );
    final merged = MultiPageRoute.merge([firstPage, repeat]);
    expect(merged.report.deliveryCount, 4);
    expect(merged.repeatedStops, contains(3));
    expect(merged.hasConflicts, false);
  });

  test('ander adres op hetzelfde stopnummer is een blokkerend conflict', () {
    final wrong = RouteParser.parse('3 14:33 Anderstraat 32, 1351NC, Almere 1');
    final merged = MultiPageRoute.merge([firstPage, wrong]);
    expect(merged.hasConflicts, true);
    expect(merged.conflictingStops, [3]);
    expect(merged.report.deliveryCount, 3);
  });

  test('andere aantallen dozen op dezelfde stop zijn een conflict', () {
    final wrong = RouteParser.parse('3 14:33 Peppengouw 32, 1351NC, Almere 2');
    final merged = MultiPageRoute.merge([firstPage, wrong]);
    expect(merged.hasConflicts, true);
    expect(merged.conflictingStops, [3]);
  });

  test('bestaande afleverstatus blijft behouden bij toevoegen achterkant', () {
    final existing = [
      firstPage.stops.first.copyWith(
        state: StopState.delivered,
        check: AddressCheck.verified,
        latitude: 52.3,
        longitude: 5.2,
      ),
      ...firstPage.stops.skip(1),
    ];
    final merged = MultiPageRoute.merge([secondPage], existing: existing);
    expect(merged.hasConflicts, false);
    expect(merged.addedStops, 2);
    expect(merged.report.deliveryCount, 5);
    final old = merged.report.stops.first;
    expect(old.state, StopState.delivered);
    expect(old.check, AddressCheck.verified);
    expect(old.latitude, 52.3);
  });

  test('ontbrekende stop in overgang wordt zichtbaar', () {
    final missingPage = RouteParser.parse(
      '5 14:49 Buitenhof 38, 1354GK, Almere 1',
    );
    final merged = MultiPageRoute.merge([firstPage, missingPage]);
    expect(merged.report.deliveryCount, 4);
    expect(merged.report.warnings.join(' '), contains('Stop 4 ontbreekt'));
  });
}
