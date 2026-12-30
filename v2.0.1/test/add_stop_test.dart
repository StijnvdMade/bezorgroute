import 'dart:async';
import 'dart:convert';

import 'package:bezorgroute/main.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/address_validator.dart';
import 'package:bezorgroute/services/maps_service.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'memory_storage.dart';

Map<String, Object> row({
  String extra = '',
  String letter = '',
  int house = 12,
  String street = 'Fictiefpad',
}) => {
  'type': 'adres',
  'postcode': '1234ZZ',
  'huisnummer': house,
  'straatnaam': street,
  'woonplaatsnaam': 'Proefdorp',
  'huisletter': letter,
  'huisnummertoevoeging': extra,
  'centroide_ll': 'POINT(4.81 52.32)',
};

http.Response response(List<Map<String, Object>> rows) => http.Response(
  jsonEncode({
    'response': {'docs': rows, 'numFound': rows.length},
  }),
  200,
);

const input = DeliveryStop(
  number: 3,
  street: '',
  house: '12',
  postcode: '1234 zz',
  city: '',
);
AddressValidator lookup(MockClientHandler handler) =>
    AddressValidator(client: MockClient(handler));

Future<void> tap(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> start(
  WidgetTester tester,
  MemoryStorage store,
  AddressValidator validator,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: RouteHome(storage: store, validator: validator),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> enterAddress(WidgetTester tester, {String number = '12'}) async {
  await tester.tap(find.byTooltip('Adres toevoegen'));
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextField, 'Postcode'), '1234 zz');
  await tester.enterText(find.widgetWithText(TextField, 'Huisnummer'), number);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Postcode lookup sends only the base keys and keeps the selected suffix in Maps', () async {
    final api = lookup((req) async {
      expect(req.url.queryParameters['q'], 'postcode:1234ZZ AND huisnummer:12');
      expect(req.url.toString(), isNot(contains('achterom')));
      return response([
        row(letter: 'A'),
        row(letter: 'B'),
        row(letter: 'A'),
        row(house: 14),
      ]);
    });
    final result = await api.lookup(input.copyWith(note: 'achterom'));
    expect(result.matches.map((s) => s.addition), ['A', 'B']);
    final a = (await api.lookup(input.copyWith(addition: 'a'))).matches.single;
    expect(a.isReady, isTrue);
    expect(a.hasCoordinates, isTrue);
    expect(
      MapsService.makeUrl([a]).queryParameters['destination'],
      'Fictiefpad 12A, 1234ZZ, Proefdorp, Nederland',
    );
    expect(
      (await api.lookup(input.copyWith(addition: 'C'))).error,
      LookupError.noMatch,
    );
  });

  test('Reject bad input without a request, distinguish no match, incomplete, duplicate locations and outage', () async {
    var calls = 0;
    final api = lookup((_) async {
      calls++;
      return response([]);
    });
    expect(
      (await api.lookup(input.copyWith(house: '12 OR *'))).error,
      LookupError.invalid,
    );
    expect(
      (await api.lookup(input.copyWith(postcode: '12'))).error,
      LookupError.invalid,
    );
    expect(calls, 0);
    expect((await api.lookup(input)).error, LookupError.noMatch);
    final partial = lookup((_) async => response([row(street: '')]));
    expect((await partial.lookup(input)).error, LookupError.incomplete);
    final conflict = lookup(
      (_) async => response([
        row(),
        {...row(), 'centroide_ll': 'POINT(4.6 52.1)'},
      ]),
    );
    expect((await conflict.lookup(input)).error, LookupError.ambiguous);
    final outage = lookup((_) async => http.Response('', 503));
    expect((await outage.lookup(input)).error, LookupError.offline);
  });

  testWidgets(
    'Only save after confirming the full address, no second network request',
    (tester) async {
      final store = MemoryStorage();
      var calls = 0;
      final api = lookup((_) async {
        calls++;
        return response([row(letter: 'A')]);
      });
      await start(tester, store, api);
      await enterAddress(tester, number: '12a');
      await tester.enterText(find.widgetWithText(TextField, 'Dozen'), '2');
      await tap(tester, 'Zoek adres');
      expect(find.text('Fictiefpad 12A, 1234ZZ Proefdorp'), findsOneWidget);
      expect(store.data, isEmpty);
      await tap(tester, 'Adres klopt, toevoegen');
      expect(store.data.single.number, 1);
      expect(store.data.single.boxes, 2);
      expect(store.data.single.check, AddressCheck.verified);
      expect(store.data.single.addition, 'A');
      expect(calls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Multiple results need a choice. Changing the query invalidates it and gaps are filled',
    (tester) async {
      final store = MemoryStorage()
        ..data = [input.copyWith(state: StopState.delivered)];
      final api = lookup(
        (_) async => response([row(extra: '3'), row(letter: 'B')]),
      );
      await start(tester, store, api);
      await enterAddress(tester);
      await tap(tester, 'Zoek adres');
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Adres klopt, toevoegen'),
            )
            .onPressed,
        isNull,
      );
      await tap(tester, 'Fictiefpad 12-3, 1234ZZ Proefdorp');
      await tester.enterText(
        find.widgetWithText(TextField, 'Huisnummer'),
        '12B',
      );
      await tester.pumpAndSettle();
      expect(find.text('Adres klopt, toevoegen'), findsNothing);
      await tap(tester, 'Zoek adres');
      await tap(tester, 'Adres klopt, toevoegen');
      expect(store.data.first.number, 1);
      expect(store.data.first.addition, 'B');
      expect(store.data.last.state, StopState.delivered);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Manual fallback retains the query and respects offline settings',
    (tester) async {
      SharedPreferences.setMockInitialValues({'auto_pdok': false});
      var calls = 0;
      final api = lookup((_) async {
        calls++;
        return http.Response('', 503);
      });
      final store = MemoryStorage();
      await start(tester, store, api);
      await enterAddress(tester);
      await tap(tester, 'Zoek adres');
      expect(find.textContaining('PDOK is niet bereikbaar'), findsOneWidget);
      await tap(tester, 'Handmatig invullen');
      await tester.enterText(
        find.widgetWithText(TextField, 'Straat'),
        'Testpad',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Woonplaats'),
        'Proefdorp',
      );
      await tap(tester, 'Opslaan');
      expect(store.data.single.postcode, '1234ZZ');
      expect(store.data.single.house, '12');
      expect(store.data.single.isReady, isFalse);
      expect(calls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Closing search during a request discards its response', (
    tester,
  ) async {
    final store = MemoryStorage();
    final pending = Completer<http.Response>();
    await start(tester, store, lookup((_) => pending.future));
    await enterAddress(tester);
    await tester.tap(find.text('Zoek adres'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    pending.complete(response([row()]));
    await tester.pumpAndSettle();
    expect(store.data, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Auto PDOK resumes pending checks once on opening a saved route, skipping confirmed deliveries and hub',
    (tester) async {
      SharedPreferences.setMockInitialValues({'auto_pdok': true});
      final calls = <int>[];
      final api = lookup((req) async {
        final n = int.parse(
          req.url.queryParameters['q']!.split('huisnummer:').last,
        );
        calls.add(n);
        return response([row(house: n)]);
      });
      final route = RouteParser.parse(
        [
          for (var i = 1; i <= 5; i++)
            '$i 12:00 Fictiefpad $i, 1234ZZ, Proefdorp 1',
          '6 13:15 Hub Diemen',
        ].join('\n'),
      ).stops;
      route[0] = route[0].copyWith(state: StopState.delivered);
      route[1] = route[1].copyWith(check: AddressCheck.manuallyConfirmed);
      route[2] = route[2].copyWith(check: AddressCheck.offline);
      route[4] = route[4].copyWith(check: AddressCheck.mismatch);
      final store = MemoryStorage()..data = route;
      await start(tester, store, api);
      expect(calls, isEmpty);
      await tap(tester, 'Rit vervolgen');
      expect(calls, [3, 4]);
      await tap(tester, 'Start');
      await tap(tester, 'Rit vervolgen');
      expect(calls, [3, 4]);
      expect(tester.takeException(), isNull);
    },
  );
}
