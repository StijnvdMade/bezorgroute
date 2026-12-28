import '../models/stop.dart';
import 'route_parser.dart';

/// Combineert de scanresultaten per pagina zonder routes stilzwijgend te
/// overschrijven. Paginanummers staan NIET gelijk aan bezorgstopnummers:
/// de achterzijde kan bijv. bij stop 56 verdergaan.
class MultiPageMergeResult {
  const MultiPageMergeResult({
    required this.report,
    required this.conflictingStops,
    required this.repeatedStops,
    required this.addedStops,
  });

  final ParseReport report;
  final List<int> conflictingStops;
  final List<int> repeatedStops;
  final int addedStops;
  bool get hasConflicts => conflictingStops.isNotEmpty;
}

class MultiPageRoute {
  static String stopAsLine(DeliveryStop stop) {
    if (stop.isHub) {
      final name = stop.fullAddress;
      return '${stop.number} ${stop.time} HUB: $name'.trim();
    }
    final housePart = stop.housePart;
    final address = [
      '${stop.street} $housePart'.trim(),
      if (stop.note.isNotEmpty) stop.note,
      stop.postcode,
      stop.city,
    ].where((x) => x.isNotEmpty).join(', ');
    return '${stop.number} ${stop.time} $address'
            '${stop.boxes == null ? '' : ' ${stop.boxes}'}'
        .trim();
  }

  static String _identity(DeliveryStop stop) {
    String norm(String v) =>
        v.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    return [
      norm(stop.street),
      norm(stop.house),
      norm(stop.suffix),
      norm(stop.postcode),
      norm(stop.city),
      norm(stop.note),
      stop.isHub.toString(),
    ].join('|');
  }

  static MultiPageMergeResult merge(
    List<ParseReport> pages, {
    List<DeliveryStop> existing = const [],
  }) {
    final selected = <int, DeliveryStop>{};
    final origins = <int, String>{};
    final conflict = <int>{};
    final repeats = <int>{};
    final pageWarnings = <String>[];
    final existingNumbers = existing.map((s) => s.number).toSet();

    for (final s in existing) {
      selected[s.number] = s;
      origins[s.number] = 'bestaande route';
    }

    for (var pageIndex = 0; pageIndex < pages.length; pageIndex++) {
      final page = pages[pageIndex];
      final pageNumber = pageIndex + 1;
      if (page.stops.isEmpty) {
        pageWarnings.add(
          'Pagina $pageNumber: geen stops herkend. Scan opnieuw.',
        );
      }
      if (page.duplicates) {
        for (final m in RegExp(
          r'Stop (\d+) staat meerdere keren',
        ).allMatches(page.warnings.join(' '))) {
          conflict.add(int.parse(m[1]!));
        }
      }
      for (final warning in page.warnings) {
        // Bij een vervolgpagina zijn de nummers vóór de eerste rij op die
        // pagina geen ontbrekende regels. De complete lijst controleren we na
        // het samenvoegen opnieuw.
        if (RegExp(
              r'^Stop \d+ ontbreekt in de herkenning\.$',
            ).hasMatch(warning) ||
            warning.startsWith('ONVOLLEDIGE LIJST: stopnummers ontbreken:')) {
          continue;
        }
        pageWarnings.add('Pagina $pageNumber: $warning');
      }
      for (final stop in page.stops) {
        final previous = selected[stop.number];
        if (previous == null) {
          selected[stop.number] = stop;
          origins[stop.number] = 'pagina $pageNumber';
          continue;
        }
        if (_identity(previous) == _identity(stop) &&
            (previous.boxes == null ||
                stop.boxes == null ||
                previous.boxes == stop.boxes)) {
          repeats.add(stop.number);
          // Een scan met leesbare dooswaarde kan een eerdere onbekende
          // OCR-waarde aanvullen, behalve bij een opgeslagen bezorging.
          if (!existingNumbers.contains(stop.number) &&
              previous.boxes == null &&
              stop.boxes != null) {
            selected[stop.number] = stop;
            origins[stop.number] = 'pagina $pageNumber';
          }
        } else {
          conflict.add(stop.number);
          pageWarnings.add(
            'STOP ${stop.number} CONFLICT: ${origins[stop.number]} '
            'en pagina $pageNumber hebben een ander adres. '
            'Verwijder de foutieve scan of corrigeer de bron vóór importeren.',
          );
        }
        // Bewaar de oorspronkelijke stop altijd, met inbegrip van status en
        // geverifieerde coördinaten. Geen last-write-wins.
      }
    }
    final all = selected.values.toList()
      ..sort((a, b) => a.number.compareTo(b.number));
    final combined = RouteParser.parse(all.map(stopAsLine).join('\n'));

    // RouteParser bouwt nieuwe stopobjecten. Herstel bestaande bezorgstatus,
    // PDOK-verificatie en eerder lokaal opgeslagen coördinaten.
    final safeStops = all;
    final warnings = <String>{
      ...combined.warnings,
      ...pageWarnings,
      if (repeats.isNotEmpty)
        'Dezelfde stop(s) op meerdere foto’s: ${repeats.toList()..sort()}. '
            'Ze zijn maar één keer opgenomen.',
      if (conflict.isNotEmpty)
        'CONFLICTEN: ${conflict.toList()..sort()}. Er wordt niets '
            'geïmporteerd zolang adressen met dezelfde stopnummers verschillen.',
    }.toList();
    return MultiPageMergeResult(
      report: ParseReport(safeStops, warnings, combined.rawText),
      conflictingStops: conflict.toList()..sort(),
      repeatedStops: repeats.toList()..sort(),
      addedStops: safeStops
          .where((s) => !existingNumbers.contains(s.number))
          .length,
    );
  }
}
