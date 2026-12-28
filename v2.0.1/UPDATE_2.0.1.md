# BezorgRoute 2.0.1 — toetsenbord- en dialoogfix (21 december 2026)

Basis: BezorgRoute 2.0.0+8 met de adresfix van 4 december 2026.

## Wijzigingen
- Tekstcontrollers worden nu beheerd door de state van het formulier zelf.
- Opslaan/annuleren haalt focus van het invoerveld, wacht op een Flutter-frame en
  maximaal circa 0,6 seconde op het verdwijnen van de toetsenbord-inset. Daarna
  wordt de dialoog gesloten; dubbele sluitacties worden geweigerd.
- De aanroep wacht op de afgeronde route-overgang vóór verdere verwerking.
- Toegepast op adres wijzigen, handmatig toevoegen, tekstimport, beide
  OCR-correcties, importcontrole en route-instellingen. Ook het importmenu en
  de scankeuze wachten met het openen van het vervolgscherm.
- Instellingen en importtotalen worden als waarden teruggegeven; er wordt na
  het sluiten niet meer uit controllers gelezen. Adreswijzigingen blijven
  PDOK-validatie/coördinaten ongeldig maken zoals in 2.0.
- Geen wijziging in database, Android package-id, opslagformaat of navigatie.

## Installatie over je bestaande bronproject (patch)
Maak een kopie van je huidige projectmap. Pak de patch daarin uit naast
pubspec.yaml en laat de bestaande bestanden overschrijven. Bewaar de map
android/ en je ondertekeningssleutel. Open PowerShell/CMD in die projectmap:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

Of bouw een debug-APK met `flutter build apk --debug`. Installeer alleen als
update met dezelfde applicationId en ondertekeningssleutel; verwijder de app
niet tijdens je dienst. Test bij voorkeur eerst buiten een dienst.

## Praktijktest (fictieve route)
1. Open een bestaande stop, wijzig de toevoeging naar a en tik direct op
   Opslaan met het toetsenbord zichtbaar. Controleer het gewijzigde adres,
   de oorspronkelijke afleverstatus en dat PDOK opnieuw controle vraagt.
2. Herhaal met Annuleren, de terugknop, buiten de dialoog tikken, het
   toetsenbord al gesloten en twee snelle tikken op Opslaan.
3. Test ook handmatig een stop toevoegen, tekst plakken, OCR-regels aanpassen,
   importtotalen (ook waarschuwing bij mismatch) en instellingen opslaan
   terwijl het toetsenbord open is.
4. Hervat een bestaande route en controleer navigatie en aflevervoortgang.

## Teststatus
Regressietests toegevoegd voor de toevoeging met actieve invoer en gesimuleerde
toetsenbordinsets, opslaan/annuleren, opnieuw openen, Android-terug en het
sluiten van een tekstformulier in een dialoog en bottom sheet.
Flutter/Dart en de Android SDK zijn niet beschikbaar in de werkruimte:
de tests, analyzer en APK-build zijn hier niet uitgevoerd. De gemelde assert
kan ook een andere oorzaak hebben; als hij terugkomt, stuur dan de volledige
stacktrace uit `flutter run` of `flutter logs`, inclusief de eerste fout.
