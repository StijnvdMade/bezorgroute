# BezorgRoute ontwikkelen

- Werk in de bestaande Flutter-map `v2.0.1`. Gebruik Flutter stable 3.50.4 en JDK 21 voor Gradle en Android Lint. Houd lockfile en CI compatibel.
- Behoud pakket-ID `nl.routehelper.bezorgroute`, bestaande SQLite-gegevens en voorkeuren. Test migraties met fictieve routes. Houd ondertekeningsmateriaal, adressen en sleutels buiten Git en logs.
- Gebruik gratis technologie, minimale permissies en zo min mogelijk dependencies. Houd logica in services en platformcode gescheiden voor latere iOS-ondersteuning.
- Houd alle schermen, meldingen, prompts en uitleg beschikbaar in het Nederlands en Engels. Vertaal nooit de adresgegevens. Gebruik Material 3, systeemkleuren en responsieve layouts. Valideer invoer, toon voortgang en herstelbare fouten. Controleer mounted na asynchrone taken. Gebruik de bestaande modal_lifecycle-hulpen.
- Houd tekst plakken de hoofdroute. De vaste ChatGPT-prompt bevat alleen fictieve voorbeelden. Deel geen route of foto’s automatisch. Gebruik standaard volledige adressen in Maps. Onderscheid rit vervolgen van hervatten vanaf een stop.
- Draai vanuit de appmap `flutter pub get --enforce-lockfile`, `flutter analyze --no-pub` en `flutter test --no-pub`. Voeg regressietests toe. Controleer Android 16 op OnePlus 11 en andere schermformaten waar beschikbaar.
- Verhoog versie en buildnummer bij releases. Houd README en CHANGELOG actueel. Gebruik duidelijke commitberichten. Rapporteer wijzigingen, versie, tests, beperkingen, buildstatus en APK-locatie.
- Voer daarnaast vanuit `integration` de zelfstandige SQLite-test uit met `flutter pub get` en `flutter test --no-pub`. De extra testbibliotheken horen niet bij de mobiele app.
- Houd de gedrukte stopvolgorde aan, bewaar de oorspronkelijke regel en blokkeer tegenstrijdige nummers. Voeg pagina’s transactioneel toe. Verifieer adressen opnieuw na wijzigen of terugzetten van een kopie.
- Respecteer de offlinekeuze bij import en herstel. Controleer bij aanvullen alleen nieuwe stops. Herken Hub Diemen uitsluitend op de laatste hubregel van een lijst die daarmee eindigt. Tel de hub mee voor de Maps-limiet en houd hem buiten de bezorg- en dozentotalen.
- Laat de gebruiker elk opgezocht adres bevestigen. Verstuur alleen postcode en huisnummer naar PDOK. Respecteer bij hervatten de opgeslagen keuze. Houd GitHub-updatecontroles optioneel, zonder ritgegevens en zonder automatische installatie. Ondersteun ook gepubliceerde testversies met APK.
- Houd de Maps-app expliciet als Android-bestemming aan. Gebruik maximaal negen tussenstops plus bestemming. Controleer de ARM64-APK, ondertekening en het buildnummer vóór publicatie.
- Importeer Material via `package:material_ui/material_ui.dart`. Houd de analyse strikt. Publiceer een tijdelijke debugbuild uitsluitend als herkenbare testversie op handmatig verzoek. Gebruik voor updates de bestaande vaste sleutel.
