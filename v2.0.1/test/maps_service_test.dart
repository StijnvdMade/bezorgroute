import 'package:flutter_test/flutter_test.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/maps_service.dart';

List<DeliveryStop> stops(int count) => List.generate(
  count,
  (i) => DeliveryStop(
    number: i + 1,
    street: 'Teststraat & laan',
    house: '${i + 1}',
    postcode: '1234AB',
    city: 'Amsterdam',
    check: AddressCheck.verified,
  ),
);

void main() {
  test('Google: 9 waypoints and 1 destination, ordered and escaped', () {
    final list = stops(10);
    final uri = MapsService.makeUrl(list, useCoordinates: false);
    expect(uri.host, 'www.google.com');
    expect(uri.queryParameters['destination'], list.last.fullAddress);
    expect(
      uri.queryParameters['waypoints']!.split('|'),
      list.take(9).map((s) => s.fullAddress),
    );
    expect(uri.queryParameters['dir_action'], 'navigate');
    expect(uri.queryParameters.containsKey('origin'), isFalse);
  });
  test('Apple: 13 repeated waypoint keys and 1 destination', () {
    final list = stops(14);
    final uri = MapsService.makeUrl(
      list,
      provider: MapsProvider.apple,
      useCoordinates: false,
    );
    expect(uri.host, 'maps.apple.com');
    expect(uri.path, '/directions');
    expect(
      uri.queryParametersAll['waypoint'],
      list.take(13).map((s) => s.fullAddress),
    );
    expect(uri.queryParameters['destination'], list.last.fullAddress);
    expect(uri.queryParameters['mode'], 'driving');
    expect(uri.queryParameters.containsKey('source'), isFalse);
  });
  test('hard limits for both providers', () {
    for (final provider in MapsProvider.values) {
      expect(
        () => MapsService.makeUrl([], provider: provider),
        throwsArgumentError,
      );
      expect(
        () => MapsService.makeUrl(
          stops(provider.maxStops + 1),
          provider: provider,
        ),
        throwsArgumentError,
      );
      expect(
        MapsService.makeUrl(
          stops(1),
          provider: provider,
        ).queryParameters.containsKey('waypoint'),
        isFalse,
      );
    }
  });
  test('only verified coordinates are used', () {
    final stop = stops(1).single.copyWith(latitude: 52.1234, longitude: 4.5678);
    expect(
      MapsService.makeUrl([stop]).queryParameters['destination'],
      stop.fullAddress,
    );
    expect(
      MapsService.makeUrl([
        stop,
      ], useCoordinates: true).queryParameters['destination'],
      '52.1234,4.5678',
    );
    expect(
      MapsService.makeUrl([
        stop.copyWith(check: AddressCheck.warning),
      ], useCoordinates: true).queryParameters['destination'],
      stop.fullAddress,
    );
  });
  test('reject excessively long Google URL', () {
    final long = stops(10)
        .map((s) => s.copyWith(street: List.filled(500, 'x').join()))
        .toList();
    expect(() => MapsService.makeUrl(long), throwsArgumentError);
  });
}
