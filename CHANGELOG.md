# Wijzigingen

## 2.4.0+16

- Nieuw Android-icoon met een pakketje, locatiepin en route. Inclusief een monochrome variant voor themakleuren.
- De startpagina meldt nieuwe GitHub-releases met APK. Automatisch controleren staat standaard aan en is uit te zetten in Instellingen. Daar kun je ook direct op updates controleren.
- Eén stop toevoegen via postcode en huisnummer. Controleer en bevestig het volledige adres of kies zelf de juiste toevoeging. Handmatig invoeren blijft mogelijk.
- Automatische PDOK-controle na handmatige invoer of aanpassen en bij het opnieuw openen van een opgeslagen rit met nog niet gecontroleerde of onbereikbare adressen. De offlinekeuze blijft behouden.
- Nederlandse en Engelse uitleg en regressietests voor adreszoeken, bevestigen, verbindingsproblemen en updatemeldingen.

## 2.3.0+15

- Automatische PDOK-controle na bevestigde import met een blijvende keuze voor offline gebruik. Bij aanvullen worden alleen nieuwe bezorgingen gecontroleerd.
- Uitleg over PDOK in de rit, route-instellingen en handleiding. De knop **Zelf bevestigen** staat direct bij het adres. Een herinnering vóór vertrek helpt de juiste bestemming in Maps te controleren.
- Optionele terugrit als de lijst eindigt met Hub Diemen. Het instelbare adres gaat als laatste bestemming naar Maps. De oorspronkelijke regel, voortgang en aantallen blijven behouden.
- Nederlandse en Engelse bediening en tests voor import, herstel, uitval, handmatig bevestigen en volle routegroepen.

## 2.2.0+14

- Startpagina voor import vanuit ChatGPT met Nederlandse en Engelse kopieerprompt, tekst plakken en een lokale scanner als alternatief.
- Nieuwe tabbladen voor de rit en instellingen. Taalkeuze, handleiding, credits voor Stijn van der Made en links naar LinkedIn en GitHub Releases.
- Standaard navigeren op het volledige adres, ook na een update. GPS-coördinaten blijven optioneel.
- Hervatten vanaf een nummer heropent ook alle latere bezorgingen. Rit vervolgen houdt de bestaande voortgang intact.
- Android-builds gebruiken JDK 21 voor Android Lint. De releasebuild vereist alleen de Latijnse tekstherkenning van ML Kit.

## 2.1.2+13

- PDOK zoekt op postcode én huisnummer. Een lange resultatenlijst leidde eerder al vóór de adresvergelijking tot de melding 'Te veel mogelijke matches'. De app verwerkt nu ook volgende pagina’s met toevoegingen.
- Het overzicht onderscheidt openstaande controles, exacte en handmatige bevestigingen, een storing en afwijkingen bij een adres. Een onderbroken controle laat zien waar die is gestopt.
- Nieuwe tests simuleren een bestaande route met 51 waarschuwingen, meerdere pagina’s, een verbroken verbinding en het hervatten van de controle.

## 2.1.1+12

- De app en widgettests gebruiken het officiële pakket `material_ui` voor Flutter 3.50.4. De strikte analyse blijft actief.
- De SQLite-integratietest werkt ook op Linux met alleen de standaard SQLite-bibliotheek.
- Een handmatige build op main kan zonder vaste sleutel een duidelijk gemarkeerde testversie met ARM64-APK onder Releases publiceren.
- De workflow toont analysefouten in GitHub, controleert pakket-ID en versie van de APK en verifieert de SHA-256 van de publicatie voordat de downloadlink in het runoverzicht verschijnt.

## 2.1.0+11

- Verbeterde handmatige import voor genummerde straten, huisletters, etages en instructies. De oorspronkelijke regel blijft raadpleegbaar.
- Lokale tabelherkenning met schatting van perspectief en herlezing van onzekere rijen. De importcontrole kan aandachtspunten apart tonen.
- Expliciete PDOK-controle met aparte uitkomsten voor onbevestigde toevoegingen, meerdere kandidaten, afwijkende adressen en netwerkproblemen.
- Tekst en foto’s toevoegen met behoud van voortgang. Plakbare lijst of kopie met afleverstatussen exporteren. Tijdelijke foto’s wissen.
- Knop voor één bestemming, veilig hervatten, controle van routevolgorde en apart vergeleken totalen.
- Gescheiden schermcomponenten, vereenvoudigde Windows-installatie en regressietests voor de scanner, opslag en de volledige handmatige invoerroute.

## 2.0.2+10

- Systeemthema voor lichte en donkere weergave en begrensde inhoudsbreedte op grote schermen.
- Foutmelding bij het veld Dozen en een regressietest voor corrigeren in donkere modus.
- ARM64-builds via GitHub Actions met optionele vaste ondertekening en pre-releases.

## 2.0.1+9

- Herstel van dialoog- en toetsenbordproblemen. Zie [de versienotities](v2.0.1/UPDATE_2.0.1.md).
