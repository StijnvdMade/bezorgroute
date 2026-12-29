import 'package:material_ui/material_ui.dart';

enum AppLanguage {
  nl,
  en;

  String text(String dutch, String english) => this == en ? english : dutch;
}

/// Above the navigator so dialogs and sheets always follow the chosen language.
class LanguageScope extends InheritedWidget {
  const LanguageScope({
    super.key,
    required this.language,
    required super.child,
  });
  final AppLanguage language;

  @override
  bool updateShouldNotify(LanguageScope oldWidget) =>
      language != oldWidget.language;
}

extension LocalText on BuildContext {
  AppLanguage get language =>
      dependOnInheritedWidgetOfExactType<LanguageScope>()?.language ??
      AppLanguage.nl;

  String tr(String dutch, String english) => language.text(dutch, english);
}
