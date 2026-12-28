# BezorgRoute 2.0.2

Nederlandstalige bezorgassistent voor Android. Importeer foto’s van papieren lijsten, controleer herkende stops en dozen en open groepen adressen in je navigatie-app. De app bewaart routes en voortgang lokaal. OCR werkt op het toestel. PDOK-adrescontrole en externe navigatie kunnen adresgegevens naar de gekozen dienst sturen. Controleer herkenningsfouten voordat je vertrekt.

## Installatie

Gebruik voor de OnePlus 11 en andere ARM64-toestellen vanaf Android 7 de ondertekende APK uit GitHub Releases zodra die beschikbaar is. Open de APK op het toestel en geef alleen de gebruikte installatiebron tijdelijk toestemming. Installeer over de bestaande versie heen. Android vereist dezelfde sleutel, hetzelfde pakket en een hoger buildnummer. Verwijder bij een conflict de oude app niet, want dan verlies je lokale routes.

## Ontwikkelen

De bronmap heet nog steeds `v2.0.1`. Gebruik Flutter stable 3.50.4, JDK 17 en de Android SDK met API 36. Controleer de installatie met `flutter doctor -v`. Voer vanaf de repositoryroot uit:

```sh
cd v2.0.1
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter devices
flutter run
flutter build apk --debug --target-platform android-arm64
```

De lokale testbuild staat in `v2.0.1/build/app/outputs/flutter-apk/app-debug.apk`. Test op Android 16 ook toetsenbord, terugknop, fotoselectie, navigatie en hervatten na een update met fictieve adressen. Zie [platformnotities](v2.0.1/README.md) voor de eerdere Windows- en iOS-instructies. iOS vereist macOS en Xcode.

## GitHub Actions

Android ARM64 draait op push naar main en handmatig via Actions. De workflow cachet Flutter, Pub en Gradle, controleert de code, draait tests en controleert APK-handtekening en architectuur. Download het artifact onder de geslaagde run. Gebruik bij een privérepository alleen de inbegrepen Actions-minuten en stel de bestedingslimiet in op nul.

Configureer onder Settings → Secrets and variables → Actions vier repository secrets voor vaste ondertekening op main.

| Secret | Inhoud |
| --- | --- |
| ANDROID_KEYSTORE_BASE64 | Bestaande keystore in Base64, zonder regeleinden |
| ANDROID_STORE_PASSWORD | Wachtwoord van de keystore |
| ANDROID_KEY_ALIAS | Alias van de bestaande sleutel |
| ANDROID_KEY_PASSWORD | Wachtwoord van de sleutel |

Bewaar de originele sleutel veilig buiten Git en zorg voor een back-up. Zonder secrets of buiten main krijg je alleen een debugbuild met tijdelijke sleutel. Een deels ingevulde configuratie op main stopt de build. Gebruik debugbuilds alleen op een apart testtoestel of emulator.

Op main publiceert de workflow een ondertekende APK als pre-release als GitHub Actions schrijfrechten voor Releases mag gebruiken. De tag bevat de versie uit pubspec en het buildnummer (10000 plus het workflowvolgnummer). Start voor een nieuwe versie een nieuwe run. Een herhaling van dezelfde run hergebruikt het nummer. Verhoog bij vervanging van de workflow zo nodig de basis zodat het nummer hoger blijft dan alle eerdere versies.
