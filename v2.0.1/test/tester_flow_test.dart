import 'package:bezorgroute/language.dart';
import 'package:bezorgroute/main.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/import_prompt.dart';
import 'package:bezorgroute/services/route_batch.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:bezorgroute/services/route_storage.dart';
import 'package:bezorgroute/widgets/resources.dart';
import 'package:bezorgroute/widgets/validation_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'memory_storage.dart';

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Both ChatGPT templates use the same importable example', () {
    for (final prompt in [ImportPrompt.dutch, ImportPrompt.english]) {
      expect(prompt, contains(ImportPrompt.sample));
    }
    const block = '```text\r\n${ImportPrompt.sample}\r\n```';
    final parsed = RouteParser.parse(ImportPrompt.unwrap(block));
    expect(parsed.deliveryCount, 3);
    expect(parsed.knownBoxes, 4);
    expect(parsed.warnings, isEmpty);
    expect(parsed.stops[0].addition, 'HS');
    expect(parsed.stops[1].street, 'Voorbeeldweg 20');
    expect(parsed.stops[1].house, '62');
    expect(parsed.stops[2].addition, '-3');
    expect(parsed.stops.last.isHub, isTrue);
    const extra = '$block\nUnclear row 5';
    expect(ImportPrompt.unwrap(extra), extra);
    expect(RouteParser.parse(ImportPrompt.unwrap(extra)).skippedLines, isTrue);
  });

  test(
    'Resume reopens delivered and skipped stops including the selected one',
    () {
      final stops = RouteParser.parse(ImportPrompt.sample).stops;
      final route = [
        stops[0].copyWith(state: StopState.skipped),
        stops[1].copyWith(
          state: StopState.delivered,
          check: AddressCheck.verified,
        ),
        stops[2].copyWith(state: StopState.skipped),
        stops[3].copyWith(state: StopState.delivered),
      ];
      final changed = RouteProgress.resume(route, 2);
      expect(changed.map((s) => s.state), [
        StopState.skipped,
        StopState.open,
        StopState.open,
        StopState.delivered,
      ]);
      expect(changed[1].isReady, isTrue);
      expect(changed[2].addition, '-3');
      expect(changed.last, same(route.last));
      expect(() => RouteProgress.resume(route, 4), throwsArgumentError);
    },
  );

  test(
    'Address mode is the default even after upgrading old preferences',
    () async {
      expect(await RoutePreferences.navigateWithCoordinates(), isFalse);
      SharedPreferences.setMockInitialValues({'coords': true});
      expect(await RoutePreferences.navigateWithCoordinates(), isFalse);
      await RoutePreferences.setNavigateWithCoordinates(true);
      expect(await RoutePreferences.navigateWithCoordinates(), isTrue);
      await RoutePreferences.setNavigateWithCoordinates(false);
      expect(await RoutePreferences.navigateWithCoordinates(), isFalse);
    },
  );

  test(
    'Stored diagnostics display in English without translating street names',
    () {
      final s = RouteParser.parse(ImportPrompt.sample).stops.first.copyWith(
        check: AddressCheck.mismatch,
        checkMessage: 'Postcode en huisnummer bestaan, maar straat/plaats wijkt af. PDOK: Testlaan 12 Proefdorp.',
      );
      expect(checkText(AppLanguage.en, s), contains('Testlaan 12 Proefdorp'));
      expect(checkText(AppLanguage.nl, s), s.checkMessage);
      expect(
        importWarning(
          AppLanguage.en,
          'Pagina 2: Stop 15: tijd niet goed herkend.',
        ),
        'Page 2 · Stop 15 · Check the time.',
      );
      expect(
        Resource.linkedIn.url,
        'https://www.linkedin.com/in/stijn-van-der-made',
      );
      expect(
        Resource.releases.url,
        'https://github.com/StijnvdMade/bezorgroute/releases',
      );
    },
  );

  testWidgets(
    'Switch languages, view help, copy prompt, paste a list and restart',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      String? clipboard;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = call.arguments['text'] as String;
        }
        if (call.method == 'Clipboard.getData') return {'text': clipboard};
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final store = MemoryStorage();
      Future<void> start() async {
        await tester.pumpWidget(BezorgRouteApp(storage: store));
        await tester.pumpAndSettle();
      }

      await start();
      await tap(tester, 'Prompt kopiëren');
      expect(clipboard, ImportPrompt.dutch);
      await tap(tester, 'Instellingen');
      await tap(tester, 'English');
      expect(await RoutePreferences.languageCode(), 'en');
      expect(find.text('Route settings'), findsOneWidget);
      expect(find.text('Updates on GitHub'), findsOneWidget);
      expect(find.text('Stijn van der Made'), findsOneWidget);
      expect(find.text('LinkedIn'), findsOneWidget);
      await tap(tester, 'Quick tutorial');
      expect(find.text('1. Take clear photos'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Go home'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, 'Go home');
      await tap(tester, 'Copy prompt');
      expect(clipboard, ImportPrompt.english);
      await tap(tester, 'Paste text');
      await tap(tester, 'Read list');
      expect(find.text('Paste your list first.'), findsOneWidget);
      clipboard = '```text\n${ImportPrompt.sample}\n```';
      await tap(tester, 'Paste');
      await tap(tester, 'Read list');
      expect(find.text('3 delivery stops · 4 boxes'), findsOneWidget);
      await tap(tester, 'Check with PDOK after import');
      await tap(tester, 'I checked every page and the totals');
      await tap(tester, 'Import');
      expect(store.data, hasLength(4));
      expect(find.text('My route'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Continue route'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await start();
      await tap(tester, 'Continue route');
      expect(find.text('Check with PDOK'), findsOneWidget);
      expect(store.data.first.street, 'Fictiefpad');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('GPS remains optional in English settings', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en', 'coords': true});
    await tester.pumpWidget(BezorgRouteApp(storage: MemoryStorage()));
    await tester.pumpAndSettle();
    await tap(tester, 'Settings');
    expect(find.textContaining('Full addresses'), findsOneWidget);
    await tap(tester, 'Route settings');
    await tap(tester, 'Use GPS coordinates');
    await tap(tester, 'Save settings');
    expect(await RoutePreferences.navigateWithCoordinates(), isTrue);
    expect(find.textContaining('GPS coordinates'), findsOneWidget);
    await tap(tester, 'Nederlands');
    expect(await RoutePreferences.languageCode(), 'nl');
    expect(find.text('Route-instellingen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Resume at stop resets the group and keeps earlier skips', (
    tester,
  ) async {
    final store = MemoryStorage();
    store.data = [
      for (final s in RouteParser.parse(ImportPrompt.sample).stops)
        s.copyWith(
          state: s.number == 1 ? StopState.skipped : StopState.delivered,
        ),
    ];
    await RoutePreferences.setLaunchedIds([2, 3]);
    await tester.pumpWidget(BezorgRouteApp(storage: store));
    await tester.pumpAndSettle();
    await tap(tester, 'Rit bekijken');
    await tap(tester, 'Hervat vanaf stop…');
    await tap(tester, '2. ${store.data[1].displayAddress}');
    await tap(tester, 'Bevestig voortgang');
    expect(RouteBatch.openStops(store.data).map((s) => s.number), [2, 3]);
    expect(store.data.first.state, StopState.skipped);
    expect(await RoutePreferences.launchedIds(), isEmpty);
    await tap(tester, 'Start');
    expect(find.text('Volgende stop 2'), findsOneWidget);
    await tap(tester, 'Rit vervolgen');
    expect(find.text('Mijn rit'), findsOneWidget);
  });
}
