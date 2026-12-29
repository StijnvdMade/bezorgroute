import 'dart:convert';

import 'package:bezorgroute/main.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/address_validator.dart';
import 'package:bezorgroute/services/hub_diemen.dart';
import 'package:bezorgroute/services/route_backup.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:bezorgroute/services/route_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'memory_storage.dart';

const list =
    '1 12:00 Fictiefpad 1, 1234ZZ, Proefdorp 1\n'
    '2 12:10 Fictiefpad 2 HS, 1234ZZ, Proefdorp 2\n'
    '3 12:45 Hub Diemen';

Future<void> tap(WidgetTester tester, String label) async {
  final finder = find.text(label).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> start(
  WidgetTester tester,
  MemoryStorage store,
  List<int> calls, {
  bool offline = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 1050);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final validator = AddressValidator(
    client: MockClient((request) async {
      final query = request.url.queryParameters['q']!;
      final number = int.parse(query.split('huisnummer:').last);
      expect(query, 'postcode:1234ZZ AND huisnummer:$number');
      calls.add(number);
      if (offline) return http.Response('', 503);
      return http.Response(
        jsonEncode({
          'response': {
            'docs': [
              {
                'type': 'adres',
                'postcode': '1234ZZ',
                'huisnummer': number,
                'straatnaam': number == 2 ? 'Andereweg' : 'Fictiefpad',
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
}

Future<void> paste(
  WidgetTester tester,
  String text, {
  bool append = false,
}) async {
  if (append) {
    await tester.tap(find.byTooltip('Importeer lijst'));
    await tester.pumpAndSettle();
    await tap(tester, 'Aanvullen met tekst');
  } else {
    await tap(tester, 'Tekst plakken');
  }
  await tester.enterText(find.byType(TextField), text);
  await tap(tester, 'Herkennen');
}

Future<void> accept(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Ik heb alle pagina’s en aantallen gecontroleerd'),
    160,
    scrollable: find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
  await tap(tester, 'Ik heb alle pagina’s en aantallen gecontroleerd');
  await tap(tester, 'Importeren');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Only a confirmed import triggers PDOK. Manual confirmation keeps the address and the hub is last in Maps',
    (tester) async {
      final store = MemoryStorage();
      final calls = <int>[];
      String? link;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          link = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await start(tester, store, calls);
      await paste(tester, list);
      expect(calls, isEmpty);
      await tap(tester, 'Terug naar Hub Diemen');
      expect(find.textContaining(HubDiemen.defaultAddress), findsWidgets);
      expect(
        find.textContaining('controleer de bestemming handmatig'),
        findsNothing,
      );
      await accept(tester);
      expect(calls, [1, 2]);
      expect(await RoutePreferences.includeHub(), isTrue);
      expect(store.data.last.street, 'Hub Diemen');
      expect(store.data.first.check, AddressCheck.verified);
      expect(store.data[1].check, AddressCheck.mismatch);
      await tap(tester, 'Wat is PDOK?');
      expect(
        find.textContaining('Publieke Dienstverlening Op de Kaart'),
        findsOneWidget,
      );
      await tap(tester, 'Sluiten');
      await tester.scrollUntilVisible(
        find.text('Zelf bevestigen'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, 'Zelf bevestigen');
      expect(
        find.textContaining('Maps kan een andere bestemming kiezen'),
        findsOneWidget,
      );
      await tap(tester, 'Annuleren');
      expect(store.data[1].isReady, isFalse);
      await tap(tester, 'Zelf bevestigen');
      await tap(tester, 'Adres klopt');
      expect(store.data[1].check, AddressCheck.manuallyConfirmed);
      expect(store.data[1].hasCoordinates, isFalse);
      expect(store.data[1].addition, 'HS');
      await tap(tester, 'Kopieer link');
      await tap(tester, 'Doorgaan met bekende stops');
      final params = Uri.parse(link!).queryParameters;
      expect(params['destination'], HubDiemen.defaultAddress);
      expect(
        params['waypoints'],
        store.data.take(2).map((s) => s.fullAddress).join('|'),
      );
      expect(find.textContaining('Zelf bevestigd · 2.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Cancel and append never recheck the original stops, an outage keeps the route',
    (tester) async {
      final store = MemoryStorage()
        ..data = [RouteParser.parse(list).stops.first];
      final calls = <int>[];
      await start(tester, store, calls, offline: true);
      await paste(tester, list);
      await tap(tester, 'Annuleren');
      expect(calls, isEmpty);
      expect(store.data, hasLength(1));
      await tap(tester, 'Rit vervolgen');
      await paste(tester, list.split('\n').skip(1).join('\n'), append: true);
      await accept(tester);
      expect(calls, isEmpty);
      await tap(tester, 'Voeg stops toe');
      expect(calls, [2]);
      expect(store.data, hasLength(3));
      expect(store.data.first.check, AddressCheck.unchecked);
      expect(store.data[1].check, AddressCheck.offline);
      expect(find.textContaining('1 zonder resultaat'), findsOneWidget);
      expect(await RoutePreferences.includeHub(), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Restore checks pending deliveries only and keeps delivered stops',
    (tester) async {
      final stops = RouteParser.parse(list).stops;
      stops[0] = stops[0].copyWith(state: StopState.delivered);
      final store = MemoryStorage();
      final calls = <int>[];
      await start(tester, store, calls);
      await paste(tester, RouteBackup(stops, 2, 3).encode());
      expect(calls, isEmpty);
      await tap(tester, 'Herstellen');
      expect(calls, [2]);
      expect(store.data.first.state, StopState.delivered);
      expect(store.data.last.isHub, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Configurable hub, validation and a separate return after completion',
    (tester) async {
      const custom = 'Voorbeeldweg 9, 1234 ZZ Proefdorp';
      final store = MemoryStorage()
        ..data = RouteParser.parse(list).stops
            .map((s) => s.isHub ? s : s.copyWith(state: StopState.delivered))
            .toList();
      final calls = <int>[];
      await start(tester, store, calls);
      await tap(tester, 'Instellingen');
      await tap(tester, 'Route-instellingen');
      await tap(tester, 'Terug naar de hub');
      final field = find.byType(TextField).first;
      expect(
        tester.widget<TextField>(field).controller!.text,
        HubDiemen.defaultAddress,
      );
      await tester.enterText(field, 'Onvolledig');
      await tap(tester, 'Instellingen opslaan');
      expect(find.textContaining('Vul straat en huisnummer'), findsOneWidget);
      await tester.enterText(field, custom);
      await tap(tester, 'Instellingen opslaan');
      expect(await RoutePreferences.hubAddress(), custom);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await start(tester, store, calls);
      await tap(tester, 'Rit bekijken');
      expect(find.text('Navigeer naar hub'), findsOneWidget);
      expect(find.textContaining(custom), findsWidgets);
      expect(calls, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
