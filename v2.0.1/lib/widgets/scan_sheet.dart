import '../language.dart';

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
                      ? context.tr(
                          'Achterkant / extra pagina toevoegen',
                          'Add the back or another page',
                        )
                      : context.tr('Nieuwe route scannen', 'Scan new route'),
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr(
                    'Fotografeer het hele vel, inclusief de dozenkolom. Bij lange lijsten: scan twee helften met 3 overlappende regels. Vergeet de achterkant niet.',
                    'Include the full sheet and the boxes column. For long lists, scan two halves with three overlapping rows. Check the back too.',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  context.tr(
                    '${pages.length} foto(’s) gescand • '
                        '${merged.report.deliveryCount} bezorgstops totaal'
                        '${append ? ' (inclusief huidige route)' : ''}',
                    '${pages.length} photos scanned • ${merged.report.deliveryCount} deliveries${append ? ' (including current route)' : ''}',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                for (var i = 0; i < pages.length; i++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: Text(
                      context.tr(
                        'Pagina ${i + 1}: ${pages[i].deliveryCount} stops',
                        'Page ${i + 1} · ${pages[i].deliveryCount} stops',
                      ),
                    ),
                    subtitle: Text(
                      context.tr(
                        '${pages[i].knownBoxes} gelezen dozen'
                            '${pages[i].unknownBoxes > 0 ? ' • ${pages[i].unknownBoxes} onbekend' : ''}',
                        '${pages[i].knownBoxes} boxes read${pages[i].unknownBoxes > 0 ? ' • ${pages[i].unknownBoxes} unknown' : ''}',
                      ),
                    ),
                  ),
                if (merged.hasConflicts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      context.tr(
                        'CONFLICT: stopnummer(s) '
                            '${merged.conflictingStops.join(', ')} staan bij verschillende '
                            'adressen. Deze scan kun je nog niet importeren.',
                        'The following stop numbers have conflicting addresses and cannot be imported yet. ${merged.conflictingStops.join(', ')}',
                      ),
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (merged.repeatedStops.isNotEmpty)
                  Text(
                    context.tr(
                      'Dubbele scans van stop(s): '
                          '${merged.repeatedStops.join(', ')}. Niet dubbel toegevoegd.',
                      'These stops appear in multiple scans and will be added only once. ${merged.repeatedStops.join(', ')}',
                    ),
                    style: const TextStyle(color: Colors.deepOrange),
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: Text(
                    context.tr(
                      'Volgende foto (ook halve pagina)',
                      'Next photo or partial page',
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, ScanChoice.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: Text(
                    context.tr(
                      'Eén foto uit de galerij',
                      'One photo from gallery',
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, ScanChoice.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.collections_outlined),
                  title: Text(
                    context.tr(
                      'Meerdere foto’s uit de galerij',
                      'Multiple photos from gallery',
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, ScanChoice.galleryMultiple),
                ),
                if (pages.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.edit_document),
                    title: Text(
                      context.tr(
                        'Laatste foto: OCR-regels corrigeren',
                        'Edit recognised lines in last photo',
                      ),
                    ),
                    subtitle: Text(
                      context.tr(
                        'Handig als overlappende foto’s een conflict geven',
                        'Use this if overlapping photos conflict',
                      ),
                    ),
                    onTap: () => Navigator.pop(ctx, ScanChoice.editLast),
                  ),
                if (pages.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.undo),
                    title: Text(
                      context.tr(
                        'Laatste scan verwijderen en opnieuw proberen',
                        'Remove last scan and try again',
                      ),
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
                      child: Text(context.tr('Annuleren', 'Cancel')),
                    ),
                    FilledButton.icon(
                      onPressed:
                          pages.isEmpty ||
                              merged.hasConflicts ||
                              pages.any((page) => page.stops.isEmpty)
                          ? null
                          : () => Navigator.pop(ctx, ScanChoice.finish),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: Text(
                        context.tr('Alle pagina’s klaar', 'All pages ready'),
                      ),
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
