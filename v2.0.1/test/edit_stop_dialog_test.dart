import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/theme.dart';
import 'package:bezorgroute/widgets/edit_stop_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const original = DeliveryStop(
    number: 45,
    street: 'Teststraat',
    house: '13',
    postcode: '1234AB',
    city: 'Testplaats',
    boxes: 2,
    check: AddressCheck.verified,
    latitude: 52.0,
    longitude: 4.0,
    state: StopState.delivered,
  );

  testWidgets('Correct invalid box count in dark mode', (tester) async {
    DeliveryStop? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: routeTheme(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                saved = await editStopDialog(context, original);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final boxes = find.widgetWithText(TextField, 'Dozen');
    await tester.ensureVisible(boxes);
    await tester.enterText(boxes, '-1');
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(find.text('Vul een geheel getal vanaf 0 in.'), findsOneWidget);
    expect(saved, isNull);
    await tester.enterText(boxes, '3');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(saved?.boxes, 3);
    expect(tester.takeException(), isNull);
  });

  for (final save in [true, false]) {
    testWidgets('Edit focused addition and ${save ? 'save' : 'cancel'}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);

      DeliveryStop? result;
      var returned = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await editStopDialog(context, original);
                  returned = true;
                },
                child: const Text('Open editor'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      final addition = find.widgetWithText(TextField, 'Toevoeging');
      await tester.ensureVisible(addition);
      await tester.enterText(addition, 'a');
      // TestTextInput mimics focus; explicit viewInsets simulate the part
      // of the Android IME animation that changes the usable screen height.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);

      final action = find.text(save ? 'Opslaan' : 'Annuleren');
      await tester.tap(action);
      await tester.tap(action); // repeated tap before the next rebuild
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(returned, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);

      tester.view.resetViewInsets();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(returned, isTrue);
      expect(find.byType(AlertDialog), findsNothing);
      if (save) {
        expect(result?.number, original.number);
        expect(result?.house, '13');
        expect(result?.addition, 'a');
        expect(result?.check, AddressCheck.unchecked);
        expect(result?.hasCoordinates, isFalse);
        expect(result?.boxes, 2);
        expect(result?.state, StopState.delivered);
      } else {
        expect(result, isNull);
      }

      // Reopening must create new controllers rather than reuse old ones.
      returned = false;
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Toevoeging'), findsOneWidget);
      await tester.tap(find.text('Annuleren'));
      await tester.pumpAndSettle();
      expect(returned, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Focused editor dismissed with Android back', (tester) async {
    DeliveryStop? result = original;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await editStopDialog(context, original),
              child: const Text('Open editor'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Andere straat');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
