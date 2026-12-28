# BezorgRoute 2.1.2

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
5. Kies **Controleer via PDOK** en bevestig met **Controleren**. Pas dan vraagt de app per openstaande bezorgstop de combinatie van postcode en huisnummer op. Bij twijfel controleer je de oorspronkelijke regel en het pakket. Je kunt een adres offline zelf bevestigen. Wijzigen maakt verificatie en coördinaten ongeldig.
6. Stel de groepsgrootte in. Google Maps krijgt maximaal negen tussenstops en één eindbestemming. Controleer het aantal én de volgorde in Maps voordat je vertrekt. Open bij twijfel alleen de eerstvolgende bestemming. Android Auto gebruikt de navigatie van de Maps-app.

## Adressen opnieuw controleren

Staan er na een eerdere controle veel meldingen over meerdere mogelijkheden? Open in versie 2.1.2 de bestaande route en kies opnieuw **Controleer via PDOK**. Je hoeft de lijst niet opnieuw te importeren. De app toont afzonderlijk welke openstaande stops nog niet gecontroleerd zijn, welke bevestigd zijn en waar een toevoeging, adres of scan aandacht vraagt.

Bij een verbindingsfout stopt de controle. Eerdere resultaten blijven bewaard. Probeer dezelfde knop opnieuw zodra je verbinding hebt. De groepscontrole slaat al bevestigde stops, afgeleverde of overgeslagen stops en de hub over. Corrigeer tegenstrijdige scanregels eerst. Via **⋮ → Opnieuw PDOK controleren** kun je één bezorgadres opnieuw opvragen.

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

De afzonderlijke SQLite-integratietest draait op Linux met de SQLite-bibliotheek (`libsqlite3-0` op Ubuntu). Voer vanuit de repositoryroot uit.

```bash
cd integration
flutter pub get
flutter test --no-pub
```

## GitHub Actions

De workflow draait bij een push naar `main` en op verzoek. Een commit met `[skip ci]` slaat de automatische start over. De workflow cachet Flutter, Pub en Gradle, analyseert de code, draait de tests en controleert de handtekening, het pakket-ID, de versie en de architectuur van de APK. Gebruik alleen de inbegrepen Actions-minuten en stel de bestedingslimiet in op nul.

### Test-APK downloaden

1. Log in bij GitHub en open [Actions → Android ARM64](https://github.com/StijnvdMade/bezorgroute/actions/workflows/android.yml). Kies **Run workflow** en selecteer **main**. **Re-run jobs** gebruikt de oude commit en mist latere reparaties.
2. Laat de optie voor publicatie van een tijdelijke test-APK aan staan als je zonder vaste sleutel een testversie onder Releases wilt. Start de workflow.
3. Na een geslaagde publicatie staat de downloadlink in het runoverzicht en vind je het bestand onder [Releases → Assets](https://github.com/StijnvdMade/bezorgroute/releases). Kies het bestand dat eindigt op `.apk`. De workflow vergelijkt de SHA-256 met die van de upload.
4. Is alleen de stap **build** geslaagd? Open de run, download de ZIP onder **Artifacts** en pak de APK uit. Het artifact blijft zeven dagen beschikbaar. Bij een mislukte analyse of test wordt geen APK gebouwd.

### Vaste ondertekening

Configureer onder Settings → Secrets and variables → Actions vier repository secrets voor vaste ondertekening op main.

| Secret | Inhoud |
| --- | --- |
| ANDROID_KEYSTORE_BASE64 | Bestaande keystore in Base64, zonder regeleinden |
| ANDROID_STORE_PASSWORD | Wachtwoord van de keystore |
| ANDROID_KEY_ALIAS | Alias van de bestaande sleutel |
| ANDROID_KEY_PASSWORD | Wachtwoord van de sleutel |

Bewaar de originele sleutel veilig buiten Git en zorg voor een back-up. Met alle vier secrets publiceert een geslaagde build op main een vast ondertekende pre-release. Een deels ingevulde configuratie op main stopt de build. Zonder secrets maakt de workflow een debugbuild met een tijdelijke sleutel. Alleen een handmatige run op main met de publicatieoptie aan kan deze als **testversie** publiceren. Gebruik debugbuilds alleen op een apart testtoestel of emulator.

Voor publicatie moet GitHub Actions schrijfrechten voor Releases krijgen. De tag bevat de versie uit pubspec en het buildnummer (10000 plus het workflowvolgnummer). Start voor een nieuwe versie een nieuwe run. Een herhaling van dezelfde run hergebruikt het nummer. Verhoog bij vervanging van de workflow zo nodig de basis zodat het nummer hoger blijft dan alle eerdere versies.
