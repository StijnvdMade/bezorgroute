import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/address_validator.dart';

Map<String, Object?> address(
  String street,
  String postcode,
  int house, {
  String suffix = '',
  String city = 'Amsterdam',
}) => {
  'type': 'adres',
  'postcode': postcode,
  'huisnummer': house,
  'straatnaam': street,
  'woonplaatsnaam': city,
  'huisletter': '',
  'huisnummertoevoeging': suffix,
  'centroide_ll': 'POINT(4.88 52.37)',
};

AddressValidator validator(List<Map<String, Object?>> docs) => AddressValidator(
  client: MockClient((request) async {
    expect(request.url.path, contains('/locatieserver/search/v3_1/free'));
    expect(request.url.queryParameters['fq'], 'type:adres');
    return http.Response(
      jsonEncode({
        'response': {'docs': docs},
      }),
      200,
    );
  }),
);

DeliveryStop stop(
  String street,
  String house,
  String postcode, {
  String addition = '',
  String note = '',
}) => DeliveryStop(
  number: 1,
  street: street,
  house: house,
  postcode: postcode,
  city: 'Amsterdam',
  addition: addition,
  note: note,
  boxes: 1,
);

void main() {
  test('PDOK zoekt op beide velden en stuurt geen instructies mee', () async {
    late Uri sent;
    final service = AddressValidator(
      client: MockClient((request) async {
        sent = request.url;
        final exact =
            request.url.queryParameters['q'] ==
            'postcode:1234ZZ AND huisnummer:12';
        return http.Response(
          jsonEncode({
            'response': {
              'numFound': exact ? 1 : 30000,
              'numFoundExact': true,
              'start': 0,
              'docs': [address('Testweg', '1234ZZ', 12, suffix: 'X')],
            },
          }),
          200,
        );
      }),
    );
    final checked = await service.check(
      stop('Testweg', '12', '1234zz', addition: 'X', note: 'achterom'),
    );
    expect(checked.check, AddressCheck.verified);
    expect(sent.host, 'api.pdok.nl');
    expect(sent.queryParameters['fq'], 'type:adres');
    expect(sent.queryParameters['rows'], '50');
    expect(sent.queryParameters['start'], '0');
    expect(sent.toString(), isNot(contains('achterom')));
    expect(sent.toString(), isNot(contains('Testweg')));
    expect(checked.note, 'achterom');
  });

  test('Ook een toevoeging op de tweede PDOK-pagina wordt gevonden', () async {
    final offsets = <int>[];
    final docs = [
      for (var n = 1; n <= 51; n++)
        address('Testweg', '1234ZZ', 12, suffix: '$n'),
    ];
    final service = AddressValidator(
      client: MockClient((request) async {
        final start = int.parse(request.url.queryParameters['start']!);
        offsets.add(start);
        return http.Response(
          jsonEncode({
            'response': {
              'numFound': docs.length,
              'numFoundExact': true,
              'start': start,
              'docs': docs.skip(start).take(50).toList(),
            },
          }),
          200,
        );
      }),
    );
    final result = await service.check(
      stop('Testweg', '12', '1234ZZ', addition: '-51'),
    );
    expect(offsets, [0, 50]);
    expect(result.check, AddressCheck.verified);
    expect(result.addition, '-51');
  });

  test('Herhaalde pagina bevestigt geen onvolledig resultaat', () async {
    var requests = 0;
    final service = AddressValidator(
      client: MockClient((_) async {
        requests++;
        return http.Response(
          jsonEncode({
            'response': {
              'numFound': 2,
              'start': 0,
              'docs': [address('Testweg', '1234ZZ', 12)],
            },
          }),
          200,
        );
      }),
    );
    final result = await service.check(stop('Testweg', '12', '1234ZZ'));
    expect(requests, 2);
    expect(result.check, AddressCheck.warning);
    expect(result.hasCoordinates, isFalse);
    expect(result.isReady, isFalse);
  });

  test('Een tweede locatie op een volgende pagina voorkomt groen', () async {
    final service = AddressValidator(
      client: MockClient((request) async {
        final start = int.parse(request.url.queryParameters['start']!);
        return http.Response(
          jsonEncode({
            'response': {
              'numFound': 2,
              'start': start,
              'docs': [
                {
                  ...address('Testweg', '1234ZZ', 12),
                  if (start > 0) 'centroide_ll': 'POINT(4.80 52.38)',
                },
              ],
            },
          }),
          200,
        );
      }),
    );
    final result = await service.check(stop('Testweg', '12', '1234ZZ'));
    expect(result.check, AddressCheck.ambiguous);
    expect(result.hasCoordinates, isFalse);
  });

  test('basishuisnummer zonder toevoeging wordt exact bevestigd', () async {
    final result = await validator([address('Hoofdweg', '1055AB', 690)])
        .check(stop('Hoofdweg', '690', '1055AB'));
    expect(result.check, AddressCheck.verified);
    expect(result.hasCoordinates, true);
  });

  test('Agatha Dekenstraat 46 zonder verdieping blijft niet exact', () async {
    final result = await validator([
      address('Agatha Dekenstraat', '1053AR', 46, suffix: '1'),
      address('Agatha Dekenstraat', '1053AR', 46, suffix: '2'),
      address('Agatha Dekenstraat', '1053AR', 46, suffix: 'H'),
    ]).check(stop('Agatha Dekenstraat', '46', '1053AR'));
    expect(result.check, AddressCheck.ambiguous);
    expect(result.checkMessage, contains('huisnummertoevoeging'));
    expect(result.hasCoordinates, false);
  });

  test('3 hoog wordt verwerkt als officiële toevoeging 3', () async {
    final result = await validator([
      address('Orteliusstraat', '1056PM', 278, suffix: '2'),
      address('Orteliusstraat', '1056PM', 278, suffix: '3'),
    ]).check(stop('Orteliusstraat', '278', '1056PM', note: '3 hoog'));
    expect(result.check, AddressCheck.verified);
  });

  test('HS betekent huis, matcht met officiële H', () async {
    final result = await validator([
      address('Orteliusstraat', '1056PD', 361, suffix: 'H'),
      address('Orteliusstraat', '1056PD', 361, suffix: '1'),
    ]).check(stop('Orteliusstraat', '361', '1056PD', note: 'HS'));
    expect(result.check, AddressCheck.verified);
  });

  test('verkeerde toevoeging nooit stilzwijgend groen', () async {
    final result = await validator([
      address('Bellamyplein', '1053AT', 32, suffix: '2'),
    ]).check(stop('Bellamyplein', '32', '1053AT', note: '-3'));
    expect(result.check, AddressCheck.baseOnly);
    expect(result.hasCoordinates, false);
  });

  test(
    'foutieve straat bij bestaande postcode krijgt specifieke melding',
    () async {
      final result = await validator([address('Echte Straat', '1053AR', 46)])
          .check(stop('Onjuiste Straat', '46', '1053AR'));
      expect(result.check, AddressCheck.mismatch);
      expect(result.checkMessage, contains('straat/plaats'));
    },
  );
  test('Een netwerkfout betekent offline en verwijdert oude GPS', () async {
    final service = AddressValidator(
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    final result = await service.check(
      stop(
        'Testweg',
        '2',
        '1234ZZ',
      ).copyWith(check: AddressCheck.verified, latitude: 52, longitude: 5),
    );
    expect(result.check, AddressCheck.offline);
    expect(result.hasCoordinates, isFalse);
    expect(result.street, 'Testweg');
  });

  test('Gecombineerde etage wordt ook herkend', () async {
    final result = await validator([
      address('Testweg', '1234ZZ', 32, suffix: '3'),
    ]).check(stop('Testweg', '32', '1234ZZ', addition: '-3hg'));
    expect(result.check, AddressCheck.verified);
    expect(result.displayAddress, contains('32-3hg'));
  });
}
