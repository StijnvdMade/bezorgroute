# BezorgRoute 2.0.1 — pilot / testbuild

Flutter-bronproject voor bezorgers. Gebaseerd op BezorgRoute 1.5 met de volledige PDOK-fix uit 1.6. Geen account, eigen server of betaalde AI-API. De bestaande SQLite-databasenaam en Android package-id zijn behouden.

Zie [UPDATE_2.0.1.md](UPDATE_2.0.1.md) voor de toetsenbord- en dialoogfix, installatie over een bestaande bronmap en de specifieke regressietests.

## Windows / Android

Benodigd: Flutter stable met Dart >= 3.9, Android Studio/SDK en werkende `flutter doctor`. Android 7.0 (API 24) of hoger is de ingestelde minimumversie; werking per toestel moet worden getest. Pak deze zip in een **nieuwe** map uit. In PowerShell, vanuit de map met pubspec.yaml:

```powershell
powershell -ExecutionPolicy Bypass -File .\setup_windows.ps1
flutter devices
flutter run
```

Het script genereert de ontbrekende native Android-map, kopieert de verplichte Maps-koppeling, doet pub get, analyse en tests en bouwt een debug-APK. `-SkipBuild` laat alleen de APK-build achterwege. APK-pad: `build/app/outputs/flutter-apk/app-debug.apk`. Gebruik niet `flutter create --overwrite`. Voor installatie over v1.5/1.6 zijn dezelfde applicationId en ondertekeningssleutel nodig; test een update met niet-echte adressen. Anders is een nieuwe installatie nodig, waarbij bestaande gegevens niet automatisch meekomen. Bij verschil in signing niet zomaar uninstalleren tijdens een dienst.

Voor delen met testgebruikers: na tests `flutter build apk --release --split-per-abi` (of een universele APK met `flutter build apk --release`); configureer eigen release signing voordat je een bedrijfsrelease uitbrengt. Geen productie-APK meegeleverd.

## macOS / iPhone

De gedeelde Dart-code ondersteunt iOS. Gebruik macOS, Xcode, CocoaPods en Flutter met CocoaPods-ondersteuning. De nieuwe Apple Maps multi-stop URL vereist iOS 18.4+; daarom stelt het iOS-script dit als minimum in.

```bash
bash setup_ios.sh
open ios/Runner.xcworkspace
```

Stel in Xcode een eigen development team, provisioning en indien nodig unieke bundle identifier in. Test op een echte iPhone via Xcode of `flutter run`. iOS-setup is niet gevalideerd met een daadwerkelijke build. Android kan Apple Maps-links kopiëren, niet de native Apple Maps-app starten. Op iOS wordt geprobeerd Google/Apple via de native app te openen; controleer dit op het toestel en gebruik de kopieerfunctie als terugval.

## Gebruik

1. Importeer lijst: camera, meerdere foto's uit galerij of tekst plakken. Bij een lange lijst: twee scherpe halve foto's met overlap; scan ook de achterkant. Extra pagina's kunnen aan een bestaande route worden toegevoegd zonder afleverstatus te wissen.
2. Vergelijk stopnummers en dozentotaal met papier/werktelefoon. Corrigeer OCR-regels waar nodig. De app voert daarna PDOK-controle uit. Een exacte postcode/huisnummercombinatie is onvoldoende als straat, plaats of toevoeging niet matcht. Controleer oranje stops handmatig; verander nooit een adres alleen om de waarschuwing kwijt te raken.
3. Kies navigatie-app en groepsgrootte in instellingen. Google: maximaal 10 afleveradressen (9 tussenstops + eindbestemming). Apple: maximaal 14 volgens gekozen productlimiet (13 tussenstops + eindbestemming). Huidige locatie is de start; volgorde blijft gelijk aan stopnummer. Geen routeoptimalisatie. Google-route-URL's zijn begrensd tot 2048 tekens; kies een kleinere groep als de URL te lang is.
4. Open de groep; controleer het aantal en de volgorde in de navigatie-app vóór vertrek. De Android-koppeling opent Google Maps expliciet en valt niet automatisch terug op de browser (mobiele browser kan maar 3 waypoints ondersteunen). Op Android is Apple Maps een kopieeroptie voor een iPhone. Geen automatische afvinking door Maps.
5. Vink stops individueel af of kies na het bezorgen 'Geopende groep afgeleverd'. De actieve groepsnummers worden lokaal opgeslagen vóór het openen van de navigatie-app. De volgende groep schuift niet automatisch op zolang nog stops uit de actieve groep openstaan. Bij gewijzigde Maps-instellingen wordt een nieuwe groep samengesteld. 'Nieuwe groep' laat openstaande stops intact. Gebruik 'Alleen openstaande stops' uit om afgevinkte/overgeslagen stops terug te zien.
6. Na de dienst: menu > Route wissen, om lokale routegegevens en voortgang uit de app te verwijderen. Dit is geen forensisch veilige verwijdering van alle OS-caches of foto's in de galerij.

## Privacy en herkenning

- Fotoherkenning gebruikt lokale ML Kit. De cloud-AI-module, API-sleutelmenu's en bijbehorende dependency zijn verwijderd. Bij een upgrade kan oude secure-storage data uit v1.5 op het toestel achterblijven; verwijder een eerder ingestelde sleutel in de oude app of trek deze in via het API-dashboard. Versie 2 gebruikt de sleutel niet.
- PDOK ontvangt postcode en huisnummer; Maps ontvangt adressen/coördinaten bij openen. Geen klantfoto wordt naar een AI-API verstuurd. De lokale database is niet applicatie-versleuteld; Android-backup is uitgeschakeld, maar OS- en iOS-backup/caches vragen nog een productieprivacyreview.
- `RouteRecognizer` in `lib/services/route_recognizer.dart` definieert `Future<ParseReport> recognize(String filePath)`. `PhotoOcr` implementeert de bestaande lokale herkenning. Een eigen model kan worden toegevoegd als implementatie en geïnjecteerd via `RouteHome(recognizer: ...)`. Navigatie, controle en opslag hoeven dan niet te veranderen. Train met synthetische of goedgekeurde geanonimiseerde data. Bewaar geen klantfoto's voor training zonder toestemming en passende afspraken.
- Android `retrieveLostData` herstelt een door Android onderbroken camera-/galerijselectie. Eerder gescande maar nog niet geïmporteerde pagina's staan in geheugen en zijn niet crashbestendig. Geïmporteerde stops en voortgang worden wel lokaal opgeslagen.

## Teststatus / acceptatie

Deze bronversie is niet uitgevoerd in Flutter: de omgeving waarin hij is samengesteld heeft geen Flutter/Dart/Android SDK en kan deze niet downloaden. De tests zijn toegevoegd maar niet uitgevoerd. Dit is een pilotkandidaat, niet een gevalideerde productie-release.

Voer `flutter analyze` en `flutter test` uit. Test minimaal op je OnePlus, een Samsung, een Pixel en een ouder/budgettoestel met beperkte RAM; test een iPhone met iOS 18.4+. Gebruik fictieve adressen.

- 1, 10, 11 Google-stops en 1, 14, 15 Apple-stops; linkvolgorde controleren in de echte Maps-app, inclusief Android Auto/CarPlay.
- Vink 3 stops uit groep van 10 af, sla er 1 over, forceer app-stop, heropen; controleer dat groep voltooid alleen originele leden raakt.
- 2 pagina's, overlappende foto's, OCR-conflicten, dubbele stopnummers, toevoegingen (HS/-3), ontbrekende stops, geen internet, PDOK-fouten.
- Camera/galerij weigeren en opnieuw toestaan, Android activity kill, kleine schermen, vergrote tekst, rotatie, donkere omgeving en 50+ regels.
- Google Maps ontbreekt of is uitgeschakeld; geen stilzwijgende browserroute. Controleer GPS-/adreslinks en maximumlengte. Apple op Android: link kopiëren en op iPhone openen.
- Upgrade met bestaande route en oude batchinstelling van 20; oude batchwaarde wordt tot 10 begrensd. Importeer bij voorkeur een nieuwe route om alle adressen met de v1.6-validatie te beoordelen.

Bronnen navigatie: https://developers.google.com/maps/documentation/urls/get-started en https://developer.apple.com/documentation/mapkit/unified-map-urls .
