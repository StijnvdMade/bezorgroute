import 'package:bezorgroute/main.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/route_storage.dart';
import 'package:bezorgroute/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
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
