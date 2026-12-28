# BezorgRoute 2.1.0

BezorgRoute zet een papieren bezorglijst om in opeenvolgende groepen voor Google Maps. De app bewaart stops en voortgang lokaal. Je hebt geen account of betaalde dienst nodig. Gebruik de app uitsluitend als je geparkeerd staat.

## Een dienst voorbereiden

1. Kies **Lijst scannen** voor camera of galerij. Fotografeer de hele tabel met STOP, TIME, ADDRESS en BOXES. Neem bij lange lijsten twee scherpe foto's met drie overlappende regels. Voeg ook de achterkant toe.
2. Je kunt ook **Tekst plakken** kiezen. Gebruik één stop per regel. Voorbeeld met fictieve gegevens.

   ```text
   1 15:02 Fictiefpad 12 HS, 1234ZZ, Proefdorp 1
   2 15:09 Fictiefpad 18, 3 hoog, 1234ZZ, Proefdorp 2
   3 15:15 Hub Proefdorp
   ```

3. Corrigeer aandachtspunten en controleer de volgorde. Als twee foto's voor hetzelfde nummer verschillende adressen of aantallen tonen, corrigeer dan de laatste foto of verwijder die scan. Twee stopnummers op hetzelfde adres blijven afzonderlijke leveringen.
4. Vul alleen onafhankelijk bekende aantallen in. Tel de hub apart. Laat onbekende totalen leeg. Een afgesneden laatste pagina kan een reeks zonder gaten opleveren.
5. Kies **Controleer via PDOK** om postcode en huisnummer online te vergelijken. Bij twijfel controleer je de oorspronkelijke regel en het pakket. Je kunt een adres offline zelf bevestigen. Wijzigen maakt verificatie en coördinaten ongeldig.
6. Stel de groepsgrootte in. Google Maps krijgt maximaal negen tussenstops en één eindbestemming. Controleer het aantal én de volgorde in Maps voordat je vertrekt. Open bij twijfel alleen de eerstvolgende bestemming. Android Auto gebruikt de navigatie van de Maps-app.

## Voortgang en privacy

Vink stops af, sla ze tijdelijk over of rond de expliciet geopende groep af. Schakel **Alleen openstaande stops** uit om eerdere stops terug te zetten. **Hervat vanaf stop** opent de gekozen stop en markeert eerdere, niet-overgeslagen bezorgingen pas na bevestiging als afgeleverd. **Extra pagina toevoegen** en **Aanvullen met tekst** behouden bestaande stops en stellen de volgende groep opnieuw samen.

- **Routelijst kopiëren** exporteert plakbare tekst zonder voortgang.
- **Kopie met voortgang maken** bevat ook originele regels, afleverstatussen en verwachte aantallen. Plak de volledige kopie via **Tekst plakken** en bevestig het vervangen van de route. Adressen moeten opnieuw gecontroleerd worden.
- Beide kopieën gebruiken het systeemklembord. Bewaar ze alleen op een vertrouwde plek en wis het klembord na gebruik. Deel geen klantgegevens via GitHub.
- **Route wissen** verwijdert de actuele stops en voortgang. **Tijdelijke foto’s wissen** ruimt achtergebleven werkkopieën in de appcache op. Verwijder eigen originele foto's zo nodig via de galerij.
- OCR gebruikt lokaal ML Kit. De navigatie-app ontvangt bestemmingen zodra je een route opent. Lees meer over de [architectuur, testgevallen en beperkingen](ARCHITECTUUR.md).

## APK installeren of bijwerken

Gebruik voor de OnePlus 11 en andere ARM64-toestellen vanaf Android 7 een ondertekende APK. Open het bestand op de telefoon en geef alleen de gekozen installatiebron tijdelijk toestemming. Een update vereist pakket-ID `nl.routehelper.bezorgroute`, dezelfde ondertekeningssleutel en een hoger buildnummer. Een tijdelijke debugbuild kan met je huidige installatie botsen. **Verwijder de bestaande app dan niet.** Daarmee verlies je de lokale route. Test op een apart toestel of in een apart profiel.

## Windows en Git Bash

Installeer Git, Flutter stable 3.50.4 met de meegeleverde Dart SDK, JDK 17 en Android Studio met Android SDK 36, platform-tools en command-line tools. Controleer met `flutter doctor -v` of Flutter de juiste Java- en SDK-paden gebruikt. Bekijk de licenties met `flutter doctor --android-licenses`. Het project bevat de native code. Je hoeft geen nieuw project te genereren.

Open Git Bash in de repositoryroot. De appmap heet om historische redenen `v2.0.1`.

```bash
cd v2.0.1
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub --target-platform android-arm64
```

In PowerShell kun je vanuit de repositoryroot ook `.\v2.0.1\setup_windows.ps1` gebruiken. De APK komt in `v2.0.1/build/app/outputs/flutter-apk/app-debug.apk`. Gebruik `flutter devices` en `flutter run` vanuit de appmap voor een aangesloten testtelefoon met USB-foutopsporing.

De afzonderlijke SQLite-integratietest draait op Linux met de SQLite-bibliotheek en ontwikkellink (`libsqlite3-dev` op Ubuntu). Voer vanuit de repositoryroot uit.

```bash
cd integration
flutter pub get
flutter test --no-pub
```

## GitHub Actions

Android ARM64 draait op push naar main en handmatig via Actions. De workflow cachet Flutter, Pub en Gradle, controleert de code, draait tests en controleert APK-handtekening en architectuur. Open [Actions](https://github.com/StijnvdMade/bezorgroute/actions), kies Android ARM64, open de geslaagde run en download onder Artifacts de ZIP. Pak de APK uit. Ondertekende pre-releases staan ook onder [Releases](https://github.com/StijnvdMade/bezorgroute/releases). Voor deze privérepository moet je ingelogd zijn. Gebruik bij een privérepository alleen de inbegrepen Actions-minuten en stel de bestedingslimiet in op nul.

Configureer onder Settings → Secrets and variables → Actions vier repository secrets voor vaste ondertekening op main.

| Secret | Inhoud |
| --- | --- |
| ANDROID_KEYSTORE_BASE64 | Bestaande keystore in Base64, zonder regeleinden |
| ANDROID_STORE_PASSWORD | Wachtwoord van de keystore |
| ANDROID_KEY_ALIAS | Alias van de bestaande sleutel |
| ANDROID_KEY_PASSWORD | Wachtwoord van de sleutel |

Bewaar de originele sleutel veilig buiten Git en zorg voor een back-up. Zonder secrets of buiten main krijg je alleen een debugbuild met tijdelijke sleutel. Een deels ingevulde configuratie op main stopt de build. Gebruik debugbuilds alleen op een apart testtoestel of emulator.

Op main publiceert de workflow een ondertekende APK als pre-release als GitHub Actions schrijfrechten voor Releases mag gebruiken. De tag bevat de versie uit pubspec en het buildnummer (10000 plus het workflowvolgnummer). Start voor een nieuwe versie een nieuwe run. Een herhaling van dezelfde run hergebruikt het nummer. Verhoog bij vervanging van de workflow zo nodig de basis zodat het nummer hoger blijft dan alle eerdere versies.
