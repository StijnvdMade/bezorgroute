# BezorgRoute 2.3.0

De Flutter-app staat in deze map om bestaande installatiescripts en paden te behouden. Volg de [actuele installatie- en buildinstructies](../README.md) voor Android, Windows, Git Bash en GitHub Actions. Deze map bevat de werkende Android-projectstructuur. Het PowerShell-script controleert de dependencies, analyseert de code, draait tests en bouwt een debug-APK. Met `-SkipBuild` sla je alleen de APK over.

Zie ook de [architectuur en testaanpak](../ARCHITECTUUR.md) en de [eerdere toetsenbordfix](UPDATE_2.0.1.md).

## macOS / iPhone

De gedeelde Dart-code ondersteunt iOS. Gebruik macOS, Xcode, CocoaPods en Flutter met CocoaPods-ondersteuning. De nieuwe Apple Maps multi-stop URL vereist iOS 18.4+; daarom stelt het iOS-script dit als minimum in.

```bash
bash setup_ios.sh
open ios/Runner.xcworkspace
```

Stel in Xcode een eigen development team, provisioning en indien nodig unieke bundle identifier in. Test op een echte iPhone via Xcode of `flutter run`. iOS-setup is niet gevalideerd met een daadwerkelijke build. Android kan Apple Maps-links kopiëren, niet de native Apple Maps-app starten. Op iOS wordt geprobeerd Google/Apple via de native app te openen; controleer dit op het toestel en gebruik de kopieerfunctie als terugval.
