import 'package:material_ui/material_ui.dart';
import '../services/multi_page_route.dart';
import '../services/route_parser.dart';
import 'modal_lifecycle.dart';

enum ScanChoice {
  camera,
  gallery,
  galleryMultiple,
  editLast,
  removeLast,
  finish,
  cancel,
}

Future<ScanChoice?> chooseScanAction(
  BuildContext context, {
  required List<ParseReport> pages,
  required MultiPageMergeResult merged,
  required bool append,
}) {
  return showSettledBottomSheet<ScanChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * .85,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  append
                      ? 'Achterkant / extra pagina toevoegen'
                      : 'Nieuwe route scannen',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Fotografeer het hele vel, inclusief de dozenkolom. Bij lange lijsten: scan twee helften met 3 overlappende regels. Vergeet de achterkant niet.',
                ),
                const SizedBox(height: 10),
                Text(
                  '${pages.length} foto(’s) gescand • '
                  '${merged.report.deliveryCount} bezorgstops totaal'
                  '${append ? ' (inclusief huidige route)' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                for (var i = 0; i < pages.length; i++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: Text(
                      'Pagina ${i + 1}: ${pages[i].deliveryCount} stops',
                    ),
                    subtitle: Text(
                      '${pages[i].knownBoxes} gelezen dozen'
                      '${pages[i].unknownBoxes > 0 ? ' • ${pages[i].unknownBoxes} onbekend' : ''}',
                    ),
                  ),
                if (merged.hasConflicts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'CONFLICT: stopnummer(s) '
                      '${merged.conflictingStops.join(', ')} staan bij verschillende '
                      'adressen. Deze scan kun je nog niet importeren.',
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (merged.repeatedStops.isNotEmpty)
                  Text(
                    'Dubbele scans van stop(s): '
                    '${merged.repeatedStops.join(', ')}. Niet dubbel toegevoegd.',
                    style: const TextStyle(color: Colors.deepOrange),
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Volgende foto (ook halve pagina)'),
                  onTap: () => Navigator.pop(ctx, ScanChoice.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Eén foto uit de galerij'),
                  onTap: () => Navigator.pop(ctx, ScanChoice.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.collections_outlined),
                  title: const Text('Meerdere foto’s uit de galerij'),
                  onTap: () => Navigator.pop(ctx, ScanChoice.galleryMultiple),
                ),
                if (pages.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.edit_document),
                    title: const Text('Laatste foto: OCR-regels corrigeren'),
                    subtitle: const Text(
                      'Handig als overlappende foto’s een conflict geven',
                    ),
                    onTap: () => Navigator.pop(ctx, ScanChoice.editLast),
                  ),
                if (pages.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.undo),
                    title: const Text(
                      'Laatste scan verwijderen en opnieuw proberen',
                    ),
                    onTap: () => Navigator.pop(ctx, ScanChoice.removeLast),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, ScanChoice.cancel),
                      child: const Text('Annuleren'),
                    ),
                    FilledButton.icon(
                      onPressed:
                          pages.isEmpty ||
                              merged.hasConflicts ||
                              pages.any((page) => page.stops.isEmpty)
                          ? null
                          : () => Navigator.pop(ctx, ScanChoice.finish),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Alle pagina’s klaar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
