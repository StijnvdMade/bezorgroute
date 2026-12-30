import 'dart:async';
import 'dart:convert';

import 'package:bezorgroute/services/github_releases.dart';
import 'package:bezorgroute/services/update_controller.dart';
import 'package:bezorgroute/widgets/update_notice.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> release(
  String tag, {
  bool draft = false,
  String file = 'BezorgRoute-arm64.apk',
}) => {
  'draft': draft,
  'prerelease': true,
  'tag_name': tag,
  'assets': [
    {'state': 'uploaded', 'size': 128, 'name': file},
  ],
};

UpdateController controller(MockClient client) => UpdateController(
  releases: GitHubReleases(client: client),
  version: () async => AppVersion.parse('2.4.0+10007'),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'Compares version components and builds within each distribution channel',
    () {
      final installed = AppVersion.parse('2.4.0+10007')!;
      expect(
        AppVersion.parse('v2.10.0-build.10008')!.newerThan(installed),
        isTrue,
      );
      expect(
        AppVersion.parse('v2.3.9-build.99999')!.newerThan(installed),
        isFalse,
      );
      expect(
        AppVersion.parse('v2.4.0-build.10008')!.newerThan(installed),
        isTrue,
      );
      expect(
        AppVersion.parse('v2.4.0-build.10007')!.newerThan(installed),
        isFalse,
      );
      expect(installed.newerThan(AppVersion.parse('2.4.0+16')!), isFalse);
      expect(AppVersion.parse('v2.5.0')!.newerThan(installed), isTrue);
      expect(AppVersion.parse('v3.0.0/redirect'), isNull);
    },
  );

  test(
    'Public releases include test APKs, skip drafts and ignore API order',
    () async {
      final api = GitHubReleases(
        client: MockClient((request) async {
          expect(request.url.host, 'api.github.com');
          expect(request.url.path, '/repos/StijnvdMade/bezorgroute/releases');
          expect(request.url.queryParameters.keys, ['per_page']);
          expect(request.headers.containsKey('Authorization'), isFalse);
          return http.Response(
            jsonEncode([
              release('v2.2.0-build.10004'),
              release('v9.0.0', draft: true),
              release('v2.5.1-build.10012'),
              release('v2.6.1', file: 'source.zip'),
              release('v2.5.1-build.10011'),
              release('unrelated'),
            ]),
            200,
          );
        }),
      );
      expect(await api.latestTag(), 'v2.5.1-build.10012');
    },
  );

  test('Throttle survives restart, hiding is per version and opt-out stops requests', () async {
    int requests = 0;
    final client = MockClient((_) async {
      requests++;
      return http.Response(jsonEncode([release('v2.5.$requests')]), 200);
    });
    final first = controller(client);
    await first.start();
    expect(first.showBanner, isTrue);
    await first.dismiss();
    await first.check();
    first.dispose();
    final second = controller(client);
    await second.start();
    expect(requests, 1);
    expect(second.available?.name, '2.5.1');
    expect(second.showBanner, isFalse);
    await second.check(manual: true);
    expect(second.showBanner, isTrue);
    expect(second.available?.name, '2.5.2');
    expect(await second.setEnabled(false), isTrue);
    second.dispose();
    final third = controller(client);
    await third.start();
    await third.check();
    expect(third.enabled, isFalse);
    expect(third.showBanner, isFalse);
    expect(requests, 2);
    await third.check(manual: true);
    expect(requests, 3);
    expect(third.enabled, isFalse);
    third.dispose();
  });

  test('A delayed result is ignored when the setting changes', () async {
    final pending = Completer<http.Response>();
    final sent = Completer<void>();
    final updates = controller(
      MockClient((_) {
        sent.complete();
        return pending.future;
      }),
    );
    final started = updates.start();
    await sent.future;
    expect(await updates.setEnabled(false), isTrue);
    pending.complete(http.Response(jsonEncode([release('v3.0.0')]), 200));
    await started;
    expect(updates.showBanner, isFalse);
    expect(updates.available, isNull);
    updates.dispose();
  });

  test(
    'Failed requests and malformed JSON do not claim the app is current',
    () async {
      for (final response in [
        http.Response('', 403),
        http.Response('invalid', 200),
      ]) {
        final updates = controller(MockClient((_) async => response));
        await updates.start();
        expect(updates.status, UpdateStatus.unavailable);
        expect(updates.showBanner, isFalse);
        updates.dispose();
      }
    },
  );

  testWidgets(
    'Reads installed version, renders and dismisses an update, disables automatic checks',
    (tester) async {
      const channel = MethodChannel('bezorgroute/app');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'version');
        return '2.4.0+16';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final updates = UpdateController(
        releases: GitHubReleases(
          client: MockClient(
            (_) async =>
                http.Response(jsonEncode([release('v2.5.0-build.10008')]), 200),
          ),
        ),
      );
      await updates.start();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                UpdateNotice(controller: updates),
                UpdateSettings(controller: updates),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Update beschikbaar'), findsOneWidget);
      expect(find.text('BezorgRoute 2.4.0 · build 16'), findsOneWidget);
      await tester.tap(find.byTooltip('Deze versie verbergen'));
      await tester.pumpAndSettle();
      expect(find.text('Update beschikbaar'), findsNothing);
      await tester.tap(find.text('Automatisch op updates controleren'));
      await tester.pumpAndSettle();
      expect(updates.enabled, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      updates.dispose();
    },
  );
}
