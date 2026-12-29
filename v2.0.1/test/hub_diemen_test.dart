import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/hub_diemen.dart';
import 'package:bezorgroute/services/maps_service.dart';
import 'package:bezorgroute/services/multi_page_route.dart';
import 'package:bezorgroute/services/route_batch.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:bezorgroute/services/route_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<DeliveryStop> route(int deliveries, [String hub = 'Hub Diemen']) =>
    RouteParser.parse(
      [
        for (var n = 1; n <= deliveries; n++)
          '$n 12:00 Fictiefpad $n, 1234ZZ, Proefdorp 2',
        '${deliveries + 1} 13:15 $hub',
      ].join('\n'),
    ).stops;

void main() {
  test(
    'Diemen requires an explicit option and an unambiguous last marker',
    () async {
      SharedPreferences.setMockInitialValues({});
      expect(await RoutePreferences.includeHub(), isFalse);
      expect(
        await RoutePreferences.hubAddress(),
        'Weesperstraat 124, 1112 AP Diemen',
      );
      expect(await RoutePreferences.autoPdok(), isTrue);
      final stops = route(2);
      expect(RouteBatch.next(stops, [], 10), hasLength(2));
      for (final name in [
        'HUB DIEMEN',
        'hub  Diemen',
        'HUB: Hub Diemen',
        'Hub: Diemen',
      ]) {
        expect(HubDiemen.isLast(route(1, name)), isTrue, reason: name);
      }
      expect(HubDiemen.isLast([]), isFalse);
      expect(HubDiemen.isLast(route(1, 'Hub Proefdorp')), isFalse);
      expect(HubDiemen.isLast(route(1, 'Hub Diemen-Noord')), isFalse);
      expect(HubDiemen.isLast([...stops, route(4)[3]]), isFalse);
      expect(
        HubDiemen.isLast([stops.last.copyWith(street: 'Fictiefpad 12')]),
        isFalse,
      );
      expect(
        HubDiemen.isLast([stops.last.copyWith(checkMessage: 'OCR: conflict')]),
        isFalse,
      );
    },
  );

  test('Final Maps destination is the configured address, keeping paper and delivery totals intact', () {
    final stops = route(2);
    final hub = HubDiemen.destination(stops, HubDiemen.defaultAddress)!;
    final targets = RouteBatch.next(stops, [], 10, returnHub: hub);
    final url = MapsService.makeUrl(targets, useCoordinates: true);
    expect(
      url.queryParameters['destination'],
      'Weesperstraat 124, 1112 AP Diemen',
    );
    expect(
      url.queryParameters['waypoints'],
      stops.take(2).map((s) => s.fullAddress).join('|'),
    );
    expect(hub.hasBasicAddress, isTrue);
    expect(hub.isReady, isTrue);
    expect(hub.time, '13:15');
    expect(hub.sourceLine, stops.last.sourceLine);
    expect(stops.last.street, 'Hub Diemen');
    final report = RouteParser.parse(
      stops.map(MultiPageRoute.stopAsLine).join('\n'),
    );
    expect(report.deliveryCount, 2);
    expect(report.knownBoxes, 4);
    expect(HubDiemen.isLast(report.stops), isTrue);
    expect(RouteProgress.complete(stops, [1, 2, 3]).last.state, StopState.open);
    expect(RouteBatch.next(stops, [1], 10, returnHub: hub), [stops.first]);
  });

  test(
    'Every delivery appears once and a final group always has room for the hub',
    () {
      for (final length in [1, 2, 9, 10, 11, 20, 41, 48, 50, 51, 55, 64]) {
        for (final limit in [2, 3, 10]) {
          var stops = route(length);
          final hub = HubDiemen.destination(stops, HubDiemen.defaultAddress)!;
          final numbers = <int>[];
          while (RouteBatch.openStops(stops).isNotEmpty) {
            final group = RouteBatch.next(stops, [], limit, returnHub: hub);
            expect(group.length, inInclusiveRange(1, limit));
            final ids = group
                .where((s) => !s.isHub)
                .map((s) => s.number)
                .toList();
            expect(ids, isNotEmpty);
            expect(RouteBatch.next(stops, ids, limit, returnHub: hub), group);
            numbers.addAll(group.map((s) => s.number));
            stops = RouteProgress.complete(stops, ids);
          }
          expect(numbers, List.generate(length + 1, (i) => i + 1));
          expect(RouteBatch.next(stops, [], limit, returnHub: hub), isEmpty);
        }
      }
    },
  );

  test(
    'Single-stop mode and an already launched full group retain every delivery',
    () {
      final stops = route(2);
      final hub = HubDiemen.destination(stops, HubDiemen.defaultAddress)!;
      expect(RouteBatch.next(stops, [1, 2], 2, returnHub: hub), stops.take(2));
      final last = RouteProgress.complete(stops, [1]);
      expect(RouteBatch.next(last, [], 1, returnHub: hub), [stops[1]]);
      expect(
        MapsService.makeUrl([hub]).queryParameters['destination'],
        HubDiemen.defaultAddress,
      );
    },
  );

  test('Custom hub address preserves numbered streets and suffixes and rejects incomplete input', () async {
    SharedPreferences.setMockInitialValues({});
    const address = 'Fictiefpad 20 62A, 1234zz, Proefdorp';
    await RoutePreferences.setHubAddress(address);
    final result = HubDiemen.destination(
      route(1),
      await RoutePreferences.hubAddress(),
    )!;
    expect(result.street, 'Fictiefpad 20');
    expect(result.house, '62');
    expect(result.addition, 'A');
    expect(result.displayAddress, 'Fictiefpad 20 62A, 1234 ZZ Proefdorp');
    for (final invalid in [
      '',
      'Hub Diemen',
      'Fictiefpad, 1234 ZZ Proefdorp',
      'Straat 1, 1234 ZZ',
      'Straat 2, 1234ZZ Proef|dorp',
      'Weg 0, 1234ZZ Proefdorp',
    ]) {
      expect(HubDiemen.destination(route(1), invalid), isNull, reason: invalid);
      await expectLater(
        RoutePreferences.setHubAddress(invalid),
        throwsFormatException,
      );
    }
    expect(await RoutePreferences.hubAddress(), address);
  });
}
