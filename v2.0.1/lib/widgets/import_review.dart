import '../language.dart';
import 'validation_text.dart';

import 'package:material_ui/material_ui.dart';

import '../services/route_parser.dart';
import '../services/multi_page_route.dart';
import '../services/hub_diemen.dart';
import 'pdok_help.dart';
import 'modal_lifecycle.dart';

Future<String?> editOcrText(BuildContext context, String raw) {
  return showSettledDialog<String>(
    context: context,
    builder: (_) => ModalForm<String>(
      initialValues: [raw],
      builder: (ctx, fields, close) => AlertDialog(
        title: Text(
          context.tr('Herkende regels corrigeren', 'Edit recognised lines'),
        ),
        scrollable: true,
        content: SizedBox(
          width: 600,
          child: Column(
            children: [
              Text(
                context.tr(
                  'Eén stop per regel: stopnummer, tijd, adres + postcode + plaats, aantal dozen. '
                      'Je kunt regels toevoegen of corrigeren. Niets wordt opgeslagen voordat je importeert.',
                  'Enter one stop per line with the number, time, address, postcode, town and boxes. Add or correct lines here. Changes are saved on import.',
                ),
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: fields.single,
                maxLines: 10,
                minLines: 4,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '1 15:00 Vermeerstraat 21, 1816CK, Alkmaar 1',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => close(null),
            child: Text(context.tr('Annuleren', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => close(fields.single.text),
            child: Text(context.tr('Opnieuw verwerken', 'Read again')),
          ),
        ],
      ),
    ),
  );
}

Future<String?> editOcrLine(
  BuildContext context,
  String original, {
  String? title,
}) {
  return showSettledDialog<String>(
    context: context,
    builder: (_) => ModalForm<String>(
      initialValues: [original],
      builder: (ctx, fields, close) => AlertDialog(
        title: Text(
          title ??
              context.tr(
                'Eén bezorgregel corrigeren',
                'Edit one delivery line',
              ),
        ),
        scrollable: true,
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'Gebruik: stopnummer tijd straat + huisnr, postcode, plaats, dozen. '
                      'De postcode en het stopnummer zijn belangrijk.',
                  'Enter the stop number, time, street and house number, postcode, town and boxes. Check the postcode and stop number carefully.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: fields.single,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '4 15:23 Irenelaan 19, 1862EB, Bergen 1',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => close(null),
            child: Text(context.tr('Annuleren', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => close(fields.single.text.trim()),
            child: Text(context.tr('Regel opslaan', 'Save line')),
          ),
        ],
      ),
    ),
  );
}

typedef ImportResult = (ParseReport, int?, int?, bool, bool);

Future<ImportResult?> reviewImport(
  BuildContext context,
  ParseReport report, {
  required int pageCount,
  required Set<int> existing,
  required bool autoPdok,
  required bool includeHub,
  required String hubAddress,
  int? expectedStops,
  int? expectedBoxes,
}) {
  var current = report;
  var filter = report.uncertainNumbers.isNotEmpty;
  var checked = false;
  String? error;
  return showSettledDialog<ImportResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ModalForm<ImportResult>(
      initialValues: [
        expectedStops?.toString() ?? '',
        expectedBoxes?.toString() ?? '',
      ],
      builder: (_, fields, close) => StatefulBuilder(
        builder: (ctx, update) {
          final uncertain = current.uncertainNumbers;
          final missing = current.missingNumbers;
          final repeated = current.repeatedAddresses;
          final hasDiemen = HubDiemen.isLast(current.stops);
          final count = int.tryParse(fields[0].text.trim());
          final boxes = int.tryParse(fields[1].text.trim());
          final mismatch =
              missing.isNotEmpty ||
              current.unknownBoxes > 0 ||
              count != null && count != current.deliveryCount ||
              boxes != null && boxes != current.knownBoxes;
          final warnings = current.warnings
              .where((w) => !w.contains('ontbreekt in de herkenning'))
              .toSet();
          Future<void> revise([int? number, String? original]) async {
            FocusManager.instance.primaryFocus?.unfocus();
            final text = number == null
                ? await editOcrText(ctx, current.rawText)
                : await editOcrLine(ctx, original ?? '$number ');
            if (text == null || !ctx.mounted) return;
            final lines = current.rawText.split('\n');
            if (number != null) {
              final at = lines.indexWhere(
                (line) => RegExp('^\\s*$number\\s+').hasMatch(line),
              );
              if (at < 0) {
                lines.add(text);
              } else {
                lines[at] = text;
              }
            }
            final next = RouteParser.revise(
              current,
              number == null ? text : lines.join('\n'),
            );
            // Never let an edit to the preview change or hide a saved delivery.
            for (final saved in report.stops.where(
              (s) => existing.contains(s.number),
            )) {
              final row = next.stops
                  .where((s) => s.number == saved.number)
                  .firstOrNull;
              if (row == null ||
                  MultiPageRoute.stopAsLine(row) !=
                      MultiPageRoute.stopAsLine(saved)) {
                update(
                  () => error = context.tr(
                    'Bestaande stop ${saved.number} kan alleen op het hoofdscherm worden gewijzigd.',
                    'Edit existing stop ${saved.number} in the Route tab.',
                  ),
                );
                return;
              }
            }
            update(() {
              current = next;
              checked = false;
              error = null;
              filter = filter && current.uncertainNumbers.isNotEmpty;
            });
          }

          return AlertDialog(
            insetPadding: const EdgeInsets.all(12),
            title: Text(
              existing.isEmpty
                  ? context.tr('Controleer je lijst', 'Check your list')
                  : context.tr('Route aanvullen', 'Add to route'),
            ),
            content: SizedBox(
              width: 560,
              height: MediaQuery.sizeOf(ctx).height * .68,
              child: ListView(
                children: [
                  Text(
                    context.tr(
                      '${current.deliveryCount} bezorgstops · ${current.knownBoxes} dozen',
                      '${current.deliveryCount} delivery stops · ${current.knownBoxes} boxes',
                    ),
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  Text(
                    context.tr(
                      '${current.stops.where((s) => s.isHub).length} hub(s) apart · '
                          '${current.unknownBoxes} zonder doosaantal',
                      'Separate hubs · ${current.stops.where((s) => s.isHub).length} · missing box counts · ${current.unknownBoxes}',
                    ),
                  ),
                  if (pageCount > 0)
                    Text(
                      context.tr(
                        '$pageCount foto’s. Controleer ook de achterkant.',
                        '$pageCount photos. Remember to check the back of the sheet.',
                      ),
                    ),
                  if (existing.isNotEmpty)
                    Text(
                      context.tr(
                        'Bestaande stops blijven ongewijzigd. De navigatiegroep wordt opnieuw samengesteld.',
                        'Existing stops will stay unchanged. A new navigation group will be created.',
                      ),
                    ),
                  if (repeated.isNotEmpty)
                    Text(
                      context.tr(
                        'Zelfde adres, aparte stops: ${repeated.join(', ')}. Beide blijven behouden.',
                        'Same address, separate stops ${repeated.join(', ')}. All will be kept.',
                      ),
                    ),
                  if (current.skippedLines)
                    Text(
                      context.tr(
                        'Regels zonder nummer of adres. Corrigeer de tekst vóór import.',
                        'Some lines have no number or address. Correct the text before importing.',
                      ),
                    ),
                  if (current.duplicates)
                    Text(
                      context.tr(
                        'Dubbele nummers. Corrigeer de tekst vóór import.',
                        'Duplicate numbers. Correct the text before importing.',
                      ),
                    ),
                  if (warnings.isNotEmpty)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        context.tr('Bekijk aandachtspunten', 'Review issues'),
                      ),
                      children: [
                        for (final w in warnings)
                          ListTile(
                            dense: true,
                            title: Text(importWarning(ctx.language, w)),
                          ),
                      ],
                    ),
                  OutlinedButton.icon(
                    onPressed: () => revise(),
                    icon: const Icon(Icons.edit_note),
                    label: Text(
                      context.tr(
                        'Lijst als tekst corrigeren',
                        'Edit list as text',
                      ),
                    ),
                  ),
                  if (missing.isNotEmpty) ...[
                    Text(
                      context.tr(
                        'Ontbrekende nummers · tik om toe te voegen',
                        'Missing numbers · tap to add',
                      ),
                    ),
                    Wrap(
                      spacing: 5,
                      children: [
                        for (final n in missing)
                          ActionChip(
                            label: Text('+$n'),
                            onPressed: () => revise(n),
                          ),
                      ],
                    ),
                  ],
                  for (var i = 0; i < 2; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: TextField(
                        controller: fields[i],
                        keyboardType: TextInputType.number,
                        onChanged: (_) => update(() {
                          checked = false;
                          error = null;
                        }),
                        decoration: InputDecoration(
                          labelText: i == 0
                              ? context.tr(
                                  'Stops op papier (zonder hub)',
                                  'Stops on paper (excluding hub)',
                                )
                              : context.tr('Dozen op papier', 'Boxes on paper'),
                          helperText: context.tr(
                            'Onbekend? Laat leeg.',
                            'Leave blank if unknown.',
                          ),
                        ),
                      ),
                    ),
                  if (mismatch)
                    Text(
                      context.tr(
                        'Controleer ontbrekende nummers of afwijkende aantallen. De route blijft gemarkeerd.',
                        'Check missing numbers or inconsistent totals. The route will remain flagged.',
                      ),
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                  const Divider(),
                  PdokSwitch(
                    value: autoPdok,
                    onChanged: (v) => update(() => autoPdok = v),
                  ),
                  if (hasDiemen)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        context.tr(
                          'Terug naar Hub Diemen',
                          'Return to Hub Diemen',
                        ),
                      ),
                      subtitle: Text(
                        context.tr(
                          'Na de laatste bezorging naar $hubAddress. Wijzig het adres in Route-instellingen.',
                          'After the last delivery, return to $hubAddress. Change the address in Route settings.',
                        ),
                      ),
                      value: includeHub,
                      onChanged: (v) => update(() => includeHub = v),
                    ),
                  Text(
                    context.tr(
                      'De app onthoudt je keuze voor volgende ritten.',
                      'Your selection is saved for future routes.',
                    ),
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const Divider(),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      context.tr(
                        'Ik heb alle pagina’s en aantallen gecontroleerd',
                        'I checked every page and the totals',
                      ),
                    ),
                    value: checked,
                    onChanged: (v) => update(() => checked = v ?? false),
                  ),
                  if (uncertain.isNotEmpty)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        context.tr(
                          'Alleen aandachtspunten (${uncertain.length})',
                          'Only show issues (${uncertain.length})',
                        ),
                      ),
                      value: filter,
                      onChanged: (v) => update(() => filter = v),
                    ),
                  for (final s in current.stops)
                    if (!filter || uncertain.contains(s.number))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${s.number}. ${s.displayAddress}'),
                        subtitle: Text(
                          [
                            s.time,
                            if (!s.isHub)
                              context.tr(
                                '${s.boxes ?? '?'} dozen',
                                '${s.boxes ?? '?'} boxes',
                              ),
                            s.note,
                            if (includeHub &&
                                hasDiemen &&
                                s == current.stops.last)
                              hubAddress
                            else
                              checkText(ctx.language, s),
                          ].where((v) => v.isNotEmpty).join(' · '),
                        ),
                        trailing: Icon(
                          existing.contains(s.number)
                              ? Icons.lock_outline
                              : Icons.edit_outlined,
                        ),
                        onTap: existing.contains(s.number)
                            ? null
                            : () => revise(
                                s.number,
                                MultiPageRoute.stopAsLine(s),
                              ),
                      ),
                ],
              ),
            ),
            actions: [
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              TextButton(
                onPressed: () => close(null),
                child: Text(context.tr('Annuleren', 'Cancel')),
              ),
              FilledButton(
                onPressed:
                    !checked ||
                        current.skippedLines ||
                        current.duplicates ||
                        current.stops.isEmpty
                    ? null
                    : () {
                        if ((fields[0].text.trim().isNotEmpty &&
                                (count == null || count < 1 || count > 250)) ||
                            (fields[1].text.trim().isNotEmpty &&
                                (boxes == null || boxes < 0))) {
                          update(
                            () => error = context.tr(
                              'Controleer de totalen of laat ze leeg.',
                              'Check the totals or leave them blank.',
                            ),
                          );
                          return;
                        }
                        close((current, count, boxes, autoPdok, includeHub));
                      },
                child: Text(
                  mismatch
                      ? context.tr(
                          'Met waarschuwing importeren',
                          'Import with warning',
                        )
                      : context.tr('Importeren', 'Import'),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
