import 'package:material_ui/material_ui.dart';
import '../services/route_parser.dart';
import '../services/multi_page_route.dart';
import 'modal_lifecycle.dart';

Future<String?> editOcrText(BuildContext context, String raw) {
  return showSettledDialog<String>(
    context: context,
    builder: (_) => ModalForm<String>(
      initialValues: [raw],
      builder: (ctx, fields, close) => AlertDialog(
        title: const Text('Herkende regels corrigeren'),
        scrollable: true,
        content: SizedBox(
          width: 600,
          child: Column(
            children: [
              const Text(
                'Eén stop per regel: stopnummer, tijd, adres + postcode + plaats, aantal dozen. '
                'Je kunt regels toevoegen of corrigeren. Niets wordt opgeslagen voordat je importeert.',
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
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: () => close(fields.single.text),
            child: const Text('Opnieuw verwerken'),
          ),
        ],
      ),
    ),
  );
}

Future<String?> editOcrLine(
  BuildContext context,
  String original, {
  String title = 'Eén bezorgregel corrigeren',
}) {
  return showSettledDialog<String>(
    context: context,
    builder: (_) => ModalForm<String>(
      initialValues: [original],
      builder: (ctx, fields, close) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Gebruik: stopnummer tijd straat + huisnr, postcode, plaats, dozen. '
                'De postcode en het stopnummer zijn belangrijk.',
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
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: () => close(fields.single.text.trim()),
            child: const Text('Regel opslaan'),
          ),
        ],
      ),
    ),
  );
}

typedef ImportResult = (ParseReport, int?, int?);

Future<ImportResult?> reviewImport(
  BuildContext context,
  ParseReport report, {
  required int pageCount,
  required Set<int> existing,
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
                  () => error =
                      'Bestaande stop ${saved.number} kan alleen op het hoofdscherm worden gewijzigd.',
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
              existing.isEmpty ? 'Controleer je lijst' : 'Route aanvullen',
            ),
            content: SizedBox(
              width: 560,
              height: MediaQuery.sizeOf(ctx).height * .68,
              child: ListView(
                children: [
                  Text(
                    '${current.deliveryCount} bezorgstops · ${current.knownBoxes} dozen',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  Text(
                    '${current.stops.where((s) => s.isHub).length} hub(s) apart · '
                    '${current.unknownBoxes} zonder doosaantal',
                  ),
                  if (pageCount > 0)
                    Text('$pageCount foto’s. Controleer ook de achterkant.'),
                  if (existing.isNotEmpty)
                    const Text(
                      'Bestaande stops blijven ongewijzigd. De navigatiegroep wordt opnieuw samengesteld.',
                    ),
                  if (repeated.isNotEmpty)
                    Text(
                      'Zelfde adres, aparte stops: ${repeated.join(', ')}. Beide blijven behouden.',
                    ),
                  if (current.skippedLines)
                    const Text(
                      'Regels zonder nummer of adres. Corrigeer de tekst vóór import.',
                    ),
                  if (current.duplicates)
                    const Text(
                      'Dubbele nummers. Corrigeer de tekst vóór import.',
                    ),
                  if (warnings.isNotEmpty)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Bekijk aandachtspunten'),
                      children: [
                        for (final w in warnings)
                          ListTile(dense: true, title: Text(w)),
                      ],
                    ),
                  OutlinedButton.icon(
                    onPressed: () => revise(),
                    icon: const Icon(Icons.edit_note),
                    label: const Text('Lijst als tekst corrigeren'),
                  ),
                  if (missing.isNotEmpty) ...[
                    const Text('Ontbrekende nummers · tik om toe te voegen'),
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
                              ? 'Stops op papier (zonder hub)'
                              : 'Dozen op papier',
                          helperText: 'Onbekend? Laat leeg.',
                        ),
                      ),
                    ),
                  if (mismatch)
                    Text(
                      'Controleer ontbrekende nummers of afwijkende aantallen. De route blijft gemarkeerd.',
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Ik heb alle pagina’s en aantallen gecontroleerd',
                    ),
                    value: checked,
                    onChanged: (v) => update(() => checked = v ?? false),
                  ),
                  if (uncertain.isNotEmpty)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Alleen aandachtspunten (${uncertain.length})',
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
                            if (!s.isHub) '${s.boxes ?? '?'} dozen',
                            s.note,
                            s.checkMessage,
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
                child: const Text('Annuleren'),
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
                            () => error =
                                'Controleer de totalen of laat ze leeg.',
                          );
                          return;
                        }
                        close((current, count, boxes));
                      },
                child: Text(
                  mismatch ? 'Met waarschuwing importeren' : 'Importeren',
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
