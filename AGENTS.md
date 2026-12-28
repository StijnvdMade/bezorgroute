# BezorgRoute ontwikkelen

- Werk in de bestaande Flutter-map `v2.0.1`. Gebruik stable, momenteel 3.50.4. Houd lockfile en CI compatibel.
- Behoud pakket-ID `nl.routehelper.bezorgroute`, bestaande SQLite-gegevens en voorkeuren. Test migraties met fictieve routes. Houd ondertekeningsmateriaal, adressen en sleutels buiten Git en logs.
- Gebruik gratis technologie, minimale permissies en zo min mogelijk dependencies. Houd logica in services en platformcode gescheiden voor latere iOS-ondersteuning.
- Gebruik Nederlandse teksten, Material 3, systeemkleuren en responsieve layouts. Valideer invoer, toon voortgang en herstelbare fouten. Controleer mounted na asynchrone taken. Gebruik de bestaande modal_lifecycle-hulpen.
- Draai vanuit de appmap `flutter pub get --enforce-lockfile`, `flutter analyze --no-pub` en `flutter test --no-pub`. Voeg regressietests toe. Controleer Android 16 op OnePlus 11 en andere schermformaten waar beschikbaar.
- Verhoog versie en buildnummer bij releases. Houd README en CHANGELOG actueel. Gebruik duidelijke commitberichten. Rapporteer wijzigingen, versie, tests, beperkingen, buildstatus en APK-locatie.
