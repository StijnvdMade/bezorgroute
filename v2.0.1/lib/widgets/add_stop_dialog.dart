import 'package:material_ui/material_ui.dart';

import '../language.dart';
import '../models/stop.dart';
import '../services/address_validator.dart';
import 'modal_lifecycle.dart';

typedef NewStop = ({DeliveryStop stop, bool edit});

Future<NewStop?> addStopDialog(
  BuildContext context, {
  required Set<int> used,
  required AddressValidator validator,
}) {
  final next = Iterable<int>.generate(
    250,
    (i) => i + 1,
  ).where((n) => !used.contains(n)).firstOrNull;
  var busy = false;
  String? error;
  List<DeliveryStop> results = [];
  DeliveryStop? selected;
  return showSettledDialog<NewStop>(
    context: context,
    builder: (_) => ModalForm<NewStop>(
      initialValues: [next?.toString() ?? '', '', '', ''],
      builder: (form, fields, close) => StatefulBuilder(
        builder: (ctx, redraw) {
          final t = ctx.tr;
          final [number, postcode, house, boxes] = fields;
          void reset(String _) => redraw(() {
            results = [];
            selected = null;
            error = null;
          });
          void warn(String message) => redraw(() => error = message);

          DeliveryStop? draft() {
            final n = int.tryParse(number.text.trim());
            if (n == null || n < 1 || n > 250 || used.contains(n)) {
              warn(
                t(
                  'Kies een vrij stopnummer van 1 t/m 250.',
                  'Choose an unused stop number between 1 and 250.',
                ),
              );
              return null;
            }
            final count = int.tryParse(boxes.text.trim());
            if (boxes.text.trim().isNotEmpty && (count == null || count < 0)) {
              warn(
                t(
                  'Vul een geldig aantal dozen in.',
                  'Enter a valid box count.',
                ),
              );
              return null;
            }
            final value = house.text.trim();
            final split = RegExp(r'^([1-9]\d{0,4})(?!\d)(.*)$')
                .firstMatch(value);
            return DeliveryStop(
              number: n,
              street: '',
              city: '',
              postcode: postcode.text
                  .replaceAll(RegExp(r'\s'), '')
                  .toUpperCase(),
              house: split?[1] ?? value,
              addition: split?[2]?.trim() ?? '',
              boxes: count,
            );
          }

          Future<void> search() async {
            if (busy) return;
            final input = draft();
            if (input == null) return;
            if (input.addition.isNotEmpty &&
                !RegExp(r'^[-/]?[a-zA-Z0-9]+(?:[-/ ][a-zA-Z0-9]+)*$')
                    .hasMatch(input.addition)) {
              warn(
                t(
                  'Controleer de huisnummertoevoeging.',
                  'Check the house number suffix.',
                ),
              );
              return;
            }
            FocusScope.of(ctx).unfocus();
            redraw(() {
              busy = true;
              error = null;
            });
            final response = await validator.lookup(input);
            if (!ctx.mounted || ModalRoute.of(ctx)?.isCurrent != true) return;
            redraw(() {
              busy = false;
              results = response.matches;
              selected = results.length == 1 ? results.first : null;
              error = switch (response.error) {
                LookupError.invalid => t(
                  'Vul een postcode en huisnummer in, bijvoorbeeld 1234 AB en 12A.',
                  'Enter a postcode and house number, for example 1234 AB and 12A.',
                ),
                LookupError.offline => t(
                  'PDOK is niet bereikbaar. Probeer opnieuw of vul het adres zelf in.',
                  'PDOK is unavailable. Try again or enter the address manually.',
                ),
                LookupError.noMatch => t(
                  'Geen match. Controleer de invoer, zoek zonder toevoeging of vul het adres zelf in.',
                  'No match. Check your input, search without a suffix or enter the address manually.',
                ),
                LookupError.ambiguous || LookupError.incomplete => t(
                  'PDOK geeft geen eenduidige lijst. Controleer het adres en vul het zelf in.',
                  'PDOK returned an incomplete or conflicting list. Check the address and enter it manually.',
                ),
                null => null,
              };
            });
          }

          Widget field(
            TextEditingController controller,
            String label, {
            String? hint,
            bool digits = false,
            bool last = false,
          }) => TextField(
            controller: controller,
            enabled: !busy,
            keyboardType: digits ? TextInputType.number : TextInputType.text,
            textCapitalization: TextCapitalization.characters,
            textInputAction: last
                ? TextInputAction.search
                : TextInputAction.next,
            onSubmitted: last ? (_) => search() : null,
            onChanged: reset,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: label,
              hintText: hint,
              isDense: true,
            ),
          );

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            title: Text(t('Stop toevoegen', 'Add a stop')),
            scrollable: true,
            content: SizedBox(
              width: 440,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: field(
                          number,
                          t('Stopnummer', 'Stop number'),
                          digits: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: field(
                          boxes,
                          t('Dozen', 'Boxes'),
                          hint: t('Optioneel', 'Optional'),
                          digits: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  field(postcode, 'Postcode', hint: '1234 AB'),
                  const SizedBox(height: 14),
                  field(
                    house,
                    t('Huisnummer', 'House number'),
                    hint: '12, 12A, 12-3',
                    last: true,
                  ),
                  const SizedBox(height: 10),
                  if (busy)
                    const LinearProgressIndicator()
                  else if (error != null)
                    Text(
                      error!,
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    )
                  else if (results.isEmpty)
                    Text(
                      t(
                        'Zoek met postcode en huisnummer bij PDOK. De toevoeging mag je weglaten.',
                        'Search PDOK with the postcode and house number. The suffix is optional.',
                      ),
                      style: Theme.of(ctx).textTheme.bodySmall,
                    )
                  else ...[
                    Text(
                      results.length == 1
                          ? t('Klopt dit adres?', 'Is this address correct?')
                          : t(
                              'Kies het juiste adres (${results.length})',
                              'Choose the correct address (${results.length})',
                            ),
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    if (results.length == 1)
                      Card.filled(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            results.single.displayAddress,
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        height: 175,
                        child: ListView.builder(
                          itemCount: results.length,
                          itemBuilder: (_, i) {
                            final item = results[i];
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              selected: selected == item,
                              title: Text(item.displayAddress),
                              trailing: Icon(
                                selected == item
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                              ),
                              onTap: () => redraw(() => selected = item),
                            );
                          },
                        ),
                      ),
                  ],
                  if (!busy)
                    TextButton.icon(
                      onPressed: () {
                        final input = selected ?? draft();
                        if (input != null) close((stop: input, edit: true));
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(
                        selected == null
                            ? t('Handmatig invullen', 'Enter manually')
                            : t(
                                'Aanpassen of aanvullen',
                                'Edit or add details',
                              ),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => close(null),
                child: Text(t('Annuleren', 'Cancel')),
              ),
              if (results.isEmpty)
                FilledButton(
                  onPressed: busy ? null : search,
                  child: Text(t('Zoek adres', 'Find address')),
                )
              else
                FilledButton(
                  onPressed: selected == null
                      ? null
                      : () => close((stop: selected!, edit: false)),
                  child: Text(t('Adres klopt, toevoegen', 'Confirm and add')),
                ),
            ],
          );
        },
      ),
    ),
  );
}
