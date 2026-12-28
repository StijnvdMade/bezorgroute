import 'package:material_ui/material_ui.dart';
import 'route_home.dart';
import 'theme.dart';

export 'route_home.dart' show RouteHome;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BezorgRouteApp());
}

class BezorgRouteApp extends StatelessWidget {
  const BezorgRouteApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BezorgRoute',
    debugShowCheckedModeBanner: false,
    theme: routeTheme(Brightness.light),
    darkTheme: routeTheme(Brightness.dark),
    home: const RouteHome(),
  );
}
