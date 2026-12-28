# BezorgRoute ontwikkelen

- Werk in de bestaande Flutter-map `v2.0.1`. Gebruik stable, momenteel 3.50.4. Houd lockfile en CI compatibel.
- Behoud pakket-ID `nl.routehelper.bezorgroute`, bestaande SQLite-gegevens en voorkeuren. Test migraties met fictieve routes. Houd ondertekeningsmateriaal, adressen en sleutels buiten Git en logs.
- Gebruik gratis technologie, minimale permissies en zo min mogelijk dependencies. Houd logica in services en platformcode gescheiden voor latere iOS-ondersteuning.
- Gebruik Nederlandse teksten, Material 3, systeemkleuren en responsieve layouts. Valideer invoer, toon voortgang en herstelbare fouten. Controleer mounted na asynchrone taken. Gebruik de bestaande modal_lifecycle-hulpen.
- Draai vanuit de appmap `flutter pub get --enforce-lockfile`, `flutter analyze --no-pub` en `flutter test --no-pub`. Voeg regressietests toe. Controleer Android 16 op OnePlus 11 en andere schermformaten waar beschikbaar.
- Verhoog versie en buildnummer bij releases. Houd README en CHANGELOG actueel. Gebruik duidelijke commitberichten. Rapporteer wijzigingen, versie, tests, beperkingen, buildstatus en APK-locatie.
- Voer daarnaast vanuit `integration` de zelfstandige SQLite-test uit met `flutter pub get` en `flutter test --no-pub`. De extra testbibliotheken horen niet bij de mobiele app.
- Houd de gedrukte stopvolgorde aan, bewaar de oorspronkelijke regel en blokkeer tegenstrijdige nummers. Voeg pagina’s transactioneel toe. Verifieer adressen opnieuw na wijzigen of terugzetten van een kopie.
- Houd de Maps-app expliciet als Android-bestemming aan. Gebruik maximaal negen tussenstops plus bestemming. Controleer de ARM64-APK, ondertekening en het buildnummer vóór publicatie.
- Importeer Material via `package:material_ui/material_ui.dart`. Houd de analyse strikt. Publiceer een tijdelijke debugbuild uitsluitend als herkenbare testversie op handmatig verzoek. Gebruik voor updates de bestaande vaste sleutel.
