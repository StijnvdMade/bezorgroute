import 'package:bezorgroute/widgets/modal_lifecycle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final sheet in [false, true]) {
    testWidgets(
      'Focused ${sheet ? 'bottom sheet' : 'dialog'} returns text after closing',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);
        String? result;
        Widget buildForm(BuildContext _) => ModalForm<String>(
          initialValues: const ['old'],
          builder: (ctx, fields, close) {
            final form = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: fields.single),
                FilledButton(
                  onPressed: () => close(fields.single.text),
                  child: const Text('Save'),
                ),
              ],
            );
            return sheet
                ? Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(ctx).bottom,
                    ),
                    child: form,
                  )
                : AlertDialog(content: form);
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => TextButton(
                  onPressed: () async {
                    result = sheet
                        ? await showSettledBottomSheet<String>(
                            context: ctx,
                            isScrollControlled: true,
                            builder: buildForm,
                          )
                        : await showSettledDialog<String>(
                            context: ctx,
                            builder: buildForm,
                          );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'new');
        tester.view.viewInsets = const FakeViewPadding(bottom: 250);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 32));
        expect(result, isNull);
        expect(find.byType(TextField), findsOneWidget);
        tester.view.resetViewInsets();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        expect(result, 'new');
        expect(find.byType(TextField), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
