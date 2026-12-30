# BezorgRoute 2.4.0

BezorgRoute zet een papieren bezorglijst om in opeenvolgende groepen voor Google Maps. De app bewaart stops en voortgang lokaal. Gebruik de app uitsluitend als je geparkeerd staat.

**English** · Select **Instellingen → English**. Copy the prompt on **Home**, send it with your photos in ChatGPT and copy the code block back into **Paste text → Read list**. Review and import. PDOK checks addresses automatically unless you turn off **Check with PDOK after import**. For a correct address without a match, choose **Confirm manually** and check the destination in Maps. If the last row is Hub Diemen, enable **Return to Hub Diemen**. You can edit the hub address in **Settings → Route settings**.

To add one stop, tap **Add address**, enter the postcode and house number, tap **Find address** and confirm the correct result. You can also enter the full address manually. In **Settings** you can disable automatic GitHub update checks or tap **Check now**.

Ontwikkeld door [Stijn van der Made](https://www.linkedin.com/in/stijn-van-der-made) · [Updates op GitHub](https://github.com/StijnvdMade/bezorgroute/releases)

## Een dienst voorbereiden

1. Kies op **Start** voor **Prompt kopiëren**. Open ChatGPT, voeg scherpe foto’s van de hele tabel toe en stuur de prompt mee. Denk aan de achterkant. Dit kan met een gratis account binnen de beschikbare uploadlimiet. Je deelt de foto’s zelf met ChatGPT. BezorgRoute kopieert alleen de vaste prompt met fictieve voorbeelden.
2. Kopieer het codeblok uit het antwoord. Kies **Tekst plakken → Plakken → Herkennen**. Je kunt ook zelf een tekstlijst invoeren of via **Andere importopties** de lokale scanner gebruiken. Voorbeeld met fictieve gegevens.

   ```text
   1 15:02 Fictiefpad 12 HS, 1234ZZ, Proefdorp 1
   2 15:09 Fictiefpad 18, 3 hoog, 1234ZZ, Proefdorp 2
   3 15:15 Hub Proefdorp
   ```

3. Corrigeer aandachtspunten en controleer de volgorde. Als twee foto's voor hetzelfde nummer verschillende adressen of aantallen tonen, corrigeer dan de laatste foto of verwijder die scan. Twee stopnummers op hetzelfde adres blijven afzonderlijke leveringen.
4. Vul alleen onafhankelijk bekende aantallen in. Tel de hub apart. Laat onbekende totalen leeg. Een afgesneden laatste pagina kan een reeks zonder gaten opleveren.
5. Controleer de opties en bevestig de import. De app start standaard direct de adrescontrole. Zet **PDOK na import** uit voor offline gebruik. Eindigt je lijst met Hub Diemen, dan kun je **Terug naar Hub Diemen** aanzetten. De app onthoudt beide keuzes.
6. Kies in **Rit** de volgende groep of één bestemming. Google Maps krijgt maximaal negen tussenstops en één eindbestemming. Controleer de volgorde in Maps voordat je vertrekt. Android Auto gebruikt de Maps-app.

Onder **Instellingen → Route-instellingen** bepaal je de groepsgrootte en kun je GPS-coördinaten aanzetten voor exacte PDOK-matches. Vanaf 2.2.0 start iedereen met volledige adressen, inclusief toevoegingen. Je nieuwe keuze blijft bewaard. Onder **Instellingen** vind je ook de taalkeuze, de korte handleiding en de link naar updates.

## Eén adres toevoegen

Kies **Adres toevoegen** op Start of tik op de pin met het plusteken. Het eerste vrije stopnummer staat al ingevuld. Pas het zo nodig aan. Het aantal dozen mag je leeg laten.

Vul postcode en huisnummer in, bijvoorbeeld `1234 AB` en `12A`. **Zoek adres** vraagt deze combinatie op bij PDOK, ook als je automatische controle hebt uitgezet. De app vergelijkt de toevoeging lokaal. Als je zonder toevoeging zoekt, kunnen er meerdere opties zijn. Controleer straat, nummer, toevoeging en plaats en kies **Adres klopt, toevoegen**. Bij een storing of ontbrekende match kun je het adres zelf invullen.

## Terug naar Hub Diemen

De laatste regel mag bijvoorbeeld `52 22:43 Hub Diemen` zijn. Met **Terug naar Hub Diemen** wordt de eindbestemming **Weesperstraat 124, 1112 AP Diemen**. Je kunt dit adres wijzigen of herstellen via **Instellingen → Route-instellingen → Terug naar de hub**. De originele regel blijft bewaard. Andere hubs en zelf ingevulde adressen krijgen nooit automatisch het adres van Diemen.

De hub telt mee voor de limiet van Maps en blijft buiten de bezorg- en dozentotalen. Bij precies tien resterende bezorgingen en een groepsgrootte van tien krijg je eerst negen stops en dan de laatste bezorging met de hub. Bij één stop per groep open je na de laatste bezorging **Navigeer naar hub**. Die knop is ook beschikbaar als je de laatste groep al hebt afgevinkt.

## Wat is PDOK?

PDOK (Publieke Dienstverlening Op de Kaart) ontsluit officiële adresgegevens uit de Basisregistratie Adressen en Gebouwen (BAG). De app vraagt alleen postcode en huisnummer op. Je telefoon vergelijkt de resultaten met straat, plaats en toevoeging. Bij een extra pagina worden alleen nieuwe bezorgingen gecontroleerd. Bij herstel van een kopie geldt je instelling voor openstaande bezorgingen. Je kunt de controle tussentijds stoppen.

Bij ingeschakelde automatische controle kijkt de app ook handmatig ingevoerde of gewijzigde adressen na. Open je na een herstart je opgeslagen rit, dan probeert de app nog niet gecontroleerde en eerder onbereikbare adressen opnieuw. Dit gebeurt alleen als automatische controle eerder ingeschakeld is opgeslagen.

Geen match terwijl het adres klopt? Vergelijk het met je papieren lijst en kies **Zelf bevestigen → Adres klopt** bij de stop. Maps ontvangt het volledige adres, ook als GPS-coördinaten zijn ingeschakeld. Controleer vóór vertrek of Maps de juiste straat, het huisnummer, de toevoeging en de plaats toont. Door het adres te wijzigen vervalt de eerdere bevestiging.

Staan er na een eerdere controle veel meldingen over meerdere mogelijkheden? Open de bestaande route en kies opnieuw **Controleer via PDOK**. Je hoeft de lijst niet opnieuw te importeren. De app toont afzonderlijk welke openstaande stops nog niet gecontroleerd zijn, welke bevestigd zijn en waar een toevoeging, adres of scan aandacht vraagt.

Bij een verbindingsfout stopt de controle. Eerdere resultaten blijven bewaard. Probeer dezelfde knop opnieuw zodra je verbinding hebt. De groepscontrole slaat al bevestigde stops, afgeleverde of overgeslagen stops en de hub over. Corrigeer tegenstrijdige scanregels eerst. Via **⋮ → Opnieuw PDOK controleren** kun je één bezorgadres opnieuw opvragen.

## Voortgang en privacy

Vink stops af, sla ze tijdelijk over of rond de expliciet geopende groep af. Via **Start → Rit vervolgen** ga je zonder wijzigingen terug naar je bestaande rit. **Hervat vanaf stop** zet na bevestiging de gekozen stop en alle latere bezorgingen weer open, inclusief latere overgeslagen stops. Eerdere bezorgingen worden afgeleverd, eerder overgeslagen stops en de hub blijven ongewijzigd. De geopende groep vervalt. **Extra pagina toevoegen** en **Aanvullen met tekst** behouden bestaande stops en stellen de volgende groep opnieuw samen.

- **Routelijst kopiëren** exporteert plakbare tekst zonder voortgang.
- **Kopie met voortgang maken** bevat ook originele regels, afleverstatussen en verwachte aantallen. Plak de volledige kopie via **Tekst plakken** en bevestig het vervangen van de route. Adressen moeten opnieuw gecontroleerd worden.
- Beide kopieën gebruiken het systeemklembord. Bewaar ze alleen op een vertrouwde plek en wis het klembord na gebruik. Deel geen klantgegevens via GitHub.
- **Route wissen** verwijdert de actuele stops en voortgang. **Tijdelijke foto’s wissen** ruimt achtergebleven werkkopieën in de appcache op. Verwijder eigen originele foto's zo nodig via de galerij.
- OCR gebruikt lokaal ML Kit. De navigatie-app ontvangt bestemmingen zodra je een route opent. Lees meer over de [architectuur, testgevallen en beperkingen](ARCHITECTUUR.md).

## APK installeren of bijwerken

Je herkent de app aan de witte locatiepin met een pakketje op een groene achtergrond. Wanneer je BezorgRoute opent of ernaar terugkeert, zoekt de app op GitHub naar releases met een APK, inclusief testversies. Dit gebeurt maximaal eens per zes uur. Er gaan geen ritgegevens naar GitHub. Een melding op **Start** verwijst naar de betreffende release. Je kunt die versie verbergen. Downloaden en installeren doe je zelf.

Via **Instellingen → Automatisch op updates controleren** kun je dit uitzetten. **Nu controleren** werkt ook als de automatische controle uitstaat.

Gebruik voor de OnePlus 11 en andere ARM64-toestellen vanaf Android 7 een ondertekende APK. Open het bestand op de telefoon en geef alleen de gekozen installatiebron tijdelijk toestemming. Een update vereist pakket-ID `nl.routehelper.bezorgroute`, dezelfde ondertekeningssleutel en een hoger buildnummer. Een tijdelijke debugbuild kan met je huidige installatie botsen. **Verwijder de bestaande app dan niet.** Daarmee verlies je de lokale route. Test op een apart toestel of in een apart profiel.

## Windows en Git Bash

Installeer Git, Flutter stable 3.50.4 met de meegeleverde Dart SDK, JDK 21 en Android Studio met Android SDK 36, platform-tools en command-line tools. Controleer met `flutter doctor -v` of Flutter de juiste Java- en SDK-paden gebruikt. Bekijk de licenties met `flutter doctor --android-licenses`. Het project bevat de native code. Je hoeft geen nieuw project te genereren.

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
