# Architectuur en validatie van BezorgRoute

## Van papier tot navigatie

De app start in `v2.0.1/lib/main.dart`. Het hoofdscherm in `route_home.dart` bewaakt laden, annuleren, opslag en platformaanroepen. De widgets in `lib/widgets` tekenen de route, scanselectie, importcontrole, stopeditor en instellingen. De invoercontrollers leven in de widget die ze toont. Die laat de toetsenbordfocus los, wacht begrensd op de animatie en voorkomt twee gelijktijdige sluitacties. De aanroeper wacht op de afgeronde routeovergang.

| Bestand onder lib | Verantwoordelijkheid |
| --- | --- |
| language.dart, widgets/validation_text.dart | Taalkeuze en weergave van opgeslagen meldingen zonder de adresgegevens te wijzigen. |
| actions/ | Afzonderlijke handelingen voor import, lokale scans, adrescontrole en navigatie op de gedeelde ritstatus. |
| widgets/start_page.dart, settings_page.dart, tutorial_page.dart | Start, taalvoorkeur, gebruikshulp, updates en externe links. |
| services/import_prompt.dart | Vaste tweetalige instructies met fictieve voorbeelden en herkenning van één omhullend codeblok. |
| models/stop.dart | Bezorgstatus, gestructureerd adres, oorspronkelijke regel, controlestatus en optionele coördinaten. Leest ook oudere SQLite-payloads. |
| models/address_parts.dart | Straat en huisnummer splitsen, verdieping herkennen en toevoeging vergelijken met BAG. |
| services/route_parser.dart | Eén tekstregel per stop. Controle op tijd, huisnummer, postcode, dozen, ontbrekende nummers en herhaalde adressen. |
| services/route_recognizer.dart | Contract voor een lokale herkenner. |
| services/photo_ocr.dart, table_geometry.dart, ocr_table_parser.dart | Oriëntatie, regelhoeken, kolomgrenzen, rijafstand, alternatieve lezingen en controle op conflicten. |
| services/multi_page_route.dart | Overlap per stopnummer vergelijken, echte conflicten blokkeren en bestaande stops intact laten. |
| services/address_validator.dart, widgets/add_stop_dialog.dart | PDOK opvragen met postcode en huisnummer. Straat, plaats, nummer en toevoeging lokaal vergelijken. Een opgezocht adres pas na bevestiging opslaan. |
| services/github_releases.dart, services/update_controller.dart, widgets/update_notice.dart | Android-versie vergelijken met gepubliceerde APK’s, voorkeuren bewaren en de melding en handmatige controle tonen. |
| services/hub_diemen.dart | Herkennen van de laatste hubregel en valideren van het ingestelde retouradres zonder de bronregel te wijzigen. |
| services/route_batch.dart | Volgorde, actieve groep, afronden en hervatten. |
| services/maps_service.dart | Providerlimieten, URL-opbouw en expliciete Android Intent via MainActivity.kt. |
| services/route_storage.dart | SQLite voor route en voortgang, SharedPreferences voor voorkeuren, totalen en geopende groep. |
| services/route_backup.dart, scan_cache.dart | Overdraagbare routekopie, invoervalidatie en opruimen van tijdelijke beelden. |

## Regels voor veilig gebruik

- Het gedrukte stopnummer bepaalt de volgorde. Nummers 1–250 zijn ondersteund. Een ontbrekend nummer is een aanleiding om de lijst na te kijken. Het hoogste nummer is geen onafhankelijk vastgesteld totaal. Een identiek adres met twee nummers blijft twee leveringen.
- De database heet `bezorgroute_v1.db`. Stopnummer is de primaire sleutel. Nieuwe pagina’s voegen alleen nieuwe rijen toe binnen één transactie. Een conflict draait de hele toevoeging terug. Losse instellingen en de database vormen geen gezamenlijke transactie. Vergelijk bij een onderbroken import ook de verwachte totalen.
- Een groepsactie geldt uitsluitend voor de eerder geopende, nog openstaande bezorgstops. Nieuwe stops schuiven niet in een deels afgeronde groep. Als een eerdere stop weer opengaat, wordt de route opnieuw samengesteld. Bij ingeschakelde terugrit krijgt een afsluitende Hub Diemen voor weergave en navigatie het lokaal ingestelde adres. De database en export houden de originele hubregel. De hub gaat alleen mee in de laatste groep en valt buiten de afvinkbare nummers. Een volle nieuwe groep laat één bezorging over voor de terugrit. Bij groepsgrootte één of een al geopende volle groep blijft de afzonderlijke hubknop beschikbaar.
- Alleen een exacte PDOK-match kan coördinaten opleveren. Andere uitkomsten zijn onbevestigde toevoeging, meerdere mogelijkheden, afwijkend adres, onbereikbaar en nog niet gecontroleerd. Zelf bevestigen behoudt de adresgegevens. De chauffeur ziet de toevoeging en notitie ook bij navigatie op coördinaten.
- Google Maps krijgt een URL met maximaal 2.048 tekens, negen tussenstops en één eindbestemming. De Android Intent richt zich op `com.google.android.apps.maps`. Bij kopiëren geldt de conservatieve mobiele browsergrens van drie tussenstops. Controleer in Maps welke punten zijn overgenomen. De app krijgt geen terugmelding over iedere bestemming. Zie de [Maps URLs-documentatie](https://developers.google.com/maps/documentation/urls/get-started). De Apple Maps-provider gebruikt [Unified Map URLs](https://developer.apple.com/documentation/mapkit/unified-map-urls).

## PDOK

De importweergave toont vóór bevestiging welke gegevens worden opgevraagd. De controle begint pas na het opslaan en gebruikt de gedeelde controlelus voor tekst, scans en herstel. Bij aanvullen gaan alleen nieuwe rijen door die lus. Een handmatige toevoeging of wijziging doorloopt dezelfde controle bij ingeschakelde voorkeur. Een al bevestigd zoekresultaat hoeft niet opnieuw naar PDOK. Bij de eerste keer openen van een opgeslagen rit na een herstart worden nog niet gecontroleerde en eerder onbereikbare openstaande adressen opnieuw geprobeerd, uitsluitend bij een opgeslagen positieve keuze. De handmatige knop blijft beschikbaar bij een storing of offline import. Een handmatig bevestigd adres verliest eventuele coördinaten.

De vrije geocoder van de [PDOK Locatieserver](https://github.com/PDOK/locatieserver/wiki/API-Locatieserver) combineert losse zoektermen standaard met `OR`. De app geeft beide veldnamen mee met `AND` en filtert op `type:adres`. Alleen gevalideerde postcodes en huisnummers worden in de zoekopdracht opgenomen. Straat, plaats, toevoeging en verdieping worden lokaal vergeleken.

De app vraagt maximaal 50 resultaten per pagina op. Een onvolledige, veranderende of te grote set (meer dan tien pagina’s) kan geen exacte bevestiging opleveren. De app bewaart elk resultaat afzonderlijk. De tests in `address_validator_test.dart` en `home_flow_test.dart` simuleren PDOK-antwoorden zonder gegevens te versturen.

## GitHub-updates

Het Android-kanaal `bezorgroute/app` leest de geïnstalleerde versie en het werkelijke buildnummer uit de pakketbeheerder. Bij starten en hervatten controleert de app standaard maximaal eens per zes uur de 50 recentste GitHub-releases. De openbare API krijgt geen adresgegevens of tokens. De app bewaart het laatste geslaagde resultaat, het tijdstip, de voorkeur en de eventueel verborgen tag lokaal. De knop **Nu controleren** omzeilt het tijdsinterval. Een mislukking blokkeert de rit niet.

Alleen gepubliceerde releases met een geüploade APK tellen mee, inclusief pre-releases. De app vergelijkt versienummers numeriek. Bij dezelfde versie vergelijkt de app buildnummers alleen binnen dezelfde reeks (lokaal onder 10000 of GitHub Actions vanaf 10000). De link gebruikt een gecontroleerde tag op de vaste GitHub-pagina. De app downloadt of installeert niets zelf. Android controleert bij installatie de ondertekening.

## Lokale OCR

ML Kit levert tekst en woordposities. De scanner schat de helling boven en onder op basis van lange gedetecteerde tekstregels. De tabelkoppen en de posities van tijden en cijfers geven de kolomgrenzen. De verticale afstand tussen betrouwbare stopnummers begrenst elke rij. Een afgeleid nummer blijft gemarkeerd. Bij een twijfelachtige meting vergelijkt de scanner vergrote overlappende stroken en gericht rechtgetrokken rijen. Een herlezing moet zelf het verwachte nummer, een tijd en precies één postcode opleveren. Tegenstrijdigheden vragen menselijke controle.

De correctie veronderstelt een redelijk vlak vel met leesbare tekstregels. Er is geen algemene herkenning van vier papierhoeken of correctie van omgevouwen papier. OpenCV en PaddleOCR zijn niet toegevoegd. De huidige aanpak gebruikt de aanwezige beeldbibliotheek en vereist geen extra native model of externe verwerking. Vergelijk alternatieven pas op dezelfde geanonimiseerde foto’s, inclusief geheugenverbruik en scantijd.

## Testprotocol

De fictieve lijsten worden gegenereerd in `test/route_flow_test.dart` en `test/table_geometry_test.dart`. Ze omvatten 41, 48, 55 en 64 stops, overlappende pagina’s, gaten, extra dozen en veranderende regelhoeken. De geometrische tests controleren ook de pixels van een rechtgetrokken rij. De tests voeren de ML Kit-camera zelf niet uit. De integratietest onder `integration` gebruikt een tijdelijke SQLite-database op de host. Er worden geen klantfoto’s meegeleverd.

Voor een praktijktest op de OnePlus 11 met Android 16:

1. Fotografeer een geanonimiseerde lijst recht, schuin, in de schaduw, in overlappende delen en met afgesneden onderrand. Controleer per stop nummer, tijd, adres inclusief toevoeging en dozen. Noteer aantallen correcte, ontbrekende, samengevoegde en onterecht toegevoegde rijen vóór handmatige correctie.
2. Test cameraweigering, offline gebruik, controle via PDOK, toetsenbord open/dicht, terugknop en opnieuw openen. Herhaal op een smaller scherm.
3. Open groepen van 1 en 10 en controleer bij 11 stops de volgende groep. Vergelijk Maps en Android Auto met het papier. Probeer ook uitgeschakelde Maps en onbereikbare PDOK.
4. Vink drie stops af, sla er één over, forceer afsluiten en hervat. Voeg de achterkant toe. Controleer dezelfde gegevens na een update met de oorspronkelijke sleutel.
5. Wis de route en tijdelijke foto's, heropen en controleer of de galerij intact is gebleven.
