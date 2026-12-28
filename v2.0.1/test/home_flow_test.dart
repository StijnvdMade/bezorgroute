import 'dart:convert';

import 'package:bezorgroute/main.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/address_validator.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:bezorgroute/services/route_storage.dart';
import 'package:bezorgroute/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStorage extends RouteStorage {
  List<DeliveryStop> data = [];
  @override
  Future<List<DeliveryStop>> load() async => [...data];
  @override
  Future<void> replace(List<DeliveryStop> stops) async => data = [...stops];
  @override
  Future<void> save(DeliveryStop stop) async {
    data[data.indexWhere((s) => s.number == stop.number)] = stop;
  }
}

void main() {
  testWidgets('Hercontrole van 51 oude waarschuwingen na toestemming', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final lines = [
      for (var n = 1; n <= 51; n++)
        '$n 12:00 Fictiefpad $n, 1234ZZ, Proefdorp ${n == 47 ? 2 : 1}',
      '52 13:00 Hub Proefdorp',
    ];
    final store = MemoryStorage()
      ..data = [
        for (final stop in RouteParser.parse(lines.join('\n')).stops)
          stop.isHub
              ? stop
              : stop.copyWith(
                  check: AddressCheck.ambiguous,
                  checkMessage:
                      'Te veel mogelijke matches. Controleer het adres.',
                ),
      ];
    final calls = <int>[];
    final validator = AddressValidator(
      client: MockClient((req) async {
        final query = req.url.queryParameters['q']!;
        final n = int.parse(query.split('huisnummer:').last);
        calls.add(n);
        return http.Response(
          jsonEncode({
            'response': {
              'start': 0,
              'numFound': 1,
              'docs': [
                {
                  'type': 'adres',
                  'postcode': '1234ZZ',
                  'huisnummer': n,
                  'straatnaam': n == 33 ? 'Andereweg' : 'Fictiefpad',
                  'woonplaatsnaam': 'Proefdorp',
                  if (n == 39) 'huisletter': 'A',
                },
              ],
            },
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RouteHome(storage: store, validator: validator),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('51 met meerdere mogelijkheden'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.text('Controleer via PDOK'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Voor 51 stops'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.text('Controleren'));
    await tester.pumpAndSettle();
    expect(calls, List.generate(51, (i) => i + 1));
    expect(store.data.where((s) => s.isReady), hasLength(49));
    expect(store.data[32].check, AddressCheck.mismatch);
    expect(store.data[38].check, AddressCheck.baseOnly);
    expect(store.data.last.isHub, isTrue);
    expect(store.data[46].boxes, 2);
    expect(find.text('49 exact bevestigd door PDOK'), findsOneWidget);
    expect(find.textContaining('1 zonder adresmatch'), findsOneWidget);
    expect(
      find.textContaining('1 met onbevestigde toevoeging'),
      findsOneWidget,
    );
    expect(find.textContaining('Eerst controleren: stop'), findsNothing);
    await tester.tap(find.text('Controleer via PDOK'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Voor 2 stops'), findsOneWidget);
    await tester.tap(find.text('Annuleren'));
    await tester.pumpAndSettle();
    expect(calls, hasLength(51));
    expect(tester.takeException(), isNull);
  });

  testWidgets('PDOK-storing en nog niet gecontroleerd blijven apart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = MemoryStorage()
      ..data = RouteParser.parse(
        [
          for (var n = 1; n <= 3; n++)
            '$n 12:00 Fictiefpad $n, 1234ZZ, Proefdorp 1',
        ].join('\n'),
      ).stops;
    final calls = <int>[];
    final validator = AddressValidator(
      client: MockClient((req) async {
        final n = int.parse(
          req.url.queryParameters['q']!.split('huisnummer:').last,
        );
        calls.add(n);
        if (calls.length == 2) return http.Response('', 503);
        return http.Response(
          jsonEncode({
            'response': {
              'numFound': 1,
              'docs': [
                {
                  'type': 'adres',
                  'postcode': '1234ZZ',
                  'huisnummer': n,
                  'straatnaam': 'Fictiefpad',
                  'woonplaatsnaam': 'Proefdorp',
                },
              ],
            },
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RouteHome(storage: store, validator: validator),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 nog niet gecontroleerd'), findsOneWidget);
    Future<void> check() async {
      await tester.tap(find.text('Controleer via PDOK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Controleren'));
      await tester.pumpAndSettle();
    }

    await check();
    expect(calls, [1, 2]);
    expect(find.textContaining('1 nog niet gecontroleerd'), findsOneWidget);
    expect(find.textContaining('1 zonder resultaat'), findsOneWidget);
    expect(store.data[1].check, AddressCheck.offline);
    expect(store.data[2].check, AddressCheck.unchecked);
    await check();
    expect(calls, [1, 2, 2, 3]);
    expect(find.text('3 exact bevestigd door PDOK'), findsOneWidget);
    expect(store.data.every((stop) => stop.isReady), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tekstimport, controleren en terugkeren naar de bewaarde route', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = MemoryStorage();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Future<void> start() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: routeTheme(Brightness.dark),
          home: RouteHome(storage: store),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await start();
    await tap('Importeer lijst');
    await tap('Routelijst als tekst plakken');
    await tester.enterText(
      find.byType(TextField),
      '1 15:02 Fictiefpad 12 HS, 1234ZZ, Proefdorp 1\n2 15:10 Fictiefpad 18, 1234ZZ, Proefdorp 3',
    );
    await tap('Herkennen');
    expect(find.text('2 bezorgstops · 4 dozen'), findsOneWidget);
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.controller!.text, isEmpty);
    }
    await tap('Ik heb alle pagina’s en aantallen gecontroleerd');
    await tap('Importeren');
    expect(store.data.length, 2);
    expect(store.data.first.addition, 'HS');
    expect(store.data.first.check, AddressCheck.unchecked);
    expect(await RoutePreferences.expectedStops(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await start();
    expect(find.text('Volgende route'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey(1)),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final box = find.descendant(
      of: find.byKey(const ValueKey(1)),
      matching: find.byType(Checkbox),
    );
    await tester.ensureVisible(box);
    await tester.pumpAndSettle();
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(store.data.first.state, StopState.delivered);
    expect(tester.takeException(), isNull);
  });
}
