import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/maps_service.dart';
import 'package:bezorgroute/services/multi_page_route.dart';
import 'package:bezorgroute/services/route_batch.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:flutter_test/flutter_test.dart';

String fixture(int first, int last) => [
  for (int n = first; n <= last; n++)
    '$n 15:02 Fictiefpad $n, 1234ZZ, Proefdorp ${n % 4 == 0 ? 2 : 1}',
].join('\n');

void main() {
  test(
    'Handmatige import houdt huis, verdieping en instructies gescheiden',
    () {
      final cases = [
        ('Pierre Laufferstraat 5', 'Pierre Laufferstraat', '5', '', ''),
        ('Wold 20 62', 'Wold 20', '62', '', ''),
        ('Tjalk 36 15', 'Tjalk 36', '15', '', ''),
        ('Archipel 13 55', 'Archipel 13', '55', '', ''),
        ('De Schans 14 6', 'De Schans 14', '6', '', ''),
        ('Orteliusstraat 361 HS', 'Orteliusstraat', '361', 'HS', ''),
        ('Orteliusstraat 278, 3 hoog', 'Orteliusstraat', '278', '', '3 hoog'),
        ('Bellamyplein 32-3', 'Bellamyplein', '32', '-3', ''),
        (
          'Gerard Terborgstraat 32-3hg',
          'Gerard Terborgstraat',
          '32',
          '-3hg',
          '',
        ),
      ];
      for (final (raw, street, house, addition, floor) in cases) {
        final line = '1 15:02 $raw, 1234ZZ, Proefdorp 2';
        final s = RouteParser.parse(line).stops.single;
        expect(
          (s.street, s.house, s.addition, s.floor),
          (street, house, addition, floor),
        );
        expect(s.note, isEmpty);
        expect(s.sourceLine, line);
        expect(s.boxes, 2);
        final destination = MapsService.makeUrl([s])
            .queryParameters['destination']!;
        expect(destination, contains(raw.replaceAll(',', '')));
        final exported = MultiPageRoute.stopAsLine(s);
        expect(
          RouteParser.parse(exported).stops.single.fullAddress,
          s.fullAddress,
        );
      }
    },
  );

  for (final n in [41, 48, 55, 64]) {
    test('$n stops, overlap, herstart, groepsafronding en hervatten', () {
      final first = RouteParser.parse(fixture(1, 25));
      final opened = RouteBatch.next(
        first.stops,
        [],
        10,
      ).map((s) => s.number).toList();
      final delivered = RouteProgress.complete(first.stops, opened);
      final restored = delivered
          .map((s) => DeliveryStop.deserialize(s.serialize()))
          .toList();
      final merged = MultiPageRoute.merge([
        RouteParser.parse(fixture(22, n)),
      ], existing: restored);
      expect(merged.report.deliveryCount, n);
      expect(merged.report.knownBoxes, n + n ~/ 4);
      expect(merged.repeatedStops, [22, 23, 24, 25]);
      expect(merged.report.missingNumbers, isEmpty);
      var route = merged.report.stops;
      expect(RouteBatch.openStops(route).first.number, 11);
      final seen = <int>[];
      while (RouteBatch.openStops(route).isNotEmpty) {
        final batch = RouteBatch.next(route, [], MapsProvider.google.maxStops);
        final url = MapsService.makeUrl(batch);
        final params = url.queryParameters;
        expect([
          if (params.containsKey('waypoints'))
            ...params['waypoints']!.split('|'),
          params['destination'],
        ], batch.map((s) => s.fullAddress));
        final ids = batch.map((s) => s.number).toList();
        seen.addAll(ids);
        route = RouteProgress.complete(route, ids);
      }
      expect(seen, List.generate(n - 10, (i) => i + 11));
      expect(
        RouteBatch.openStops(RouteProgress.resume(route, 9))
            .map((s) => s.number),
        List.generate(n - 8, (i) => i + 9),
      );
    });
  }

  test('Gelijke adressen blijven aparte leveringen. Dubbel nummer blokkeert.', () {
    final result = RouteParser.parse(
      '${fixture(1, 1)}\n2 15:03 Fictiefpad 1, 1234ZZ, Proefdorp 1\n${fixture(2, 2)}',
    );
    expect(result.repeatedAddresses, {1, 2});
    expect(result.deliveryCount, 2);
    expect(result.duplicates, isTrue);
    expect(MultiPageRoute.merge([result]).hasConflicts, isTrue);
  });

  test('Oud payload met verdieping in notitie blijft bruikbaar', () {
    final old = RouteParser.parse(fixture(1, 1)).stops.single.toJson()
      ..remove('floor')
      ..['note'] = '3 hoog';
    expect(DeliveryStop.fromJson(old).fullAddress, contains('1 3 hoog'));
  });
}
