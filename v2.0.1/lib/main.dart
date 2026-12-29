import 'package:material_ui/material_ui.dart';

import 'language.dart';
import 'route_home.dart';
import 'services/route_storage.dart';
import 'theme.dart';

export 'route_home.dart' show RouteHome;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BezorgRouteApp());
}

class BezorgRouteApp extends StatefulWidget {
  const BezorgRouteApp({super.key, this.storage});
  final RouteStorage? storage;

  @override
  State<BezorgRouteApp> createState() => _BezorgRouteAppState();
}

class _BezorgRouteAppState extends State<BezorgRouteApp> {
  AppLanguage _language = AppLanguage.nl;

  @override
  Widget build(BuildContext context) => LanguageScope(
    language: _language,
    child: MaterialApp(
      title: 'BezorgRoute',
      debugShowCheckedModeBanner: false,
      locale: Locale(_language.name),
      supportedLocales: const [Locale('nl'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: routeTheme(Brightness.light),
      darkTheme: routeTheme(Brightness.dark),
      home: RouteHome(
        storage: widget.storage,
        onLanguage: (value) {
          if (value != _language) setState(() => _language = value);
        },
      ),
    ),
  );
}
