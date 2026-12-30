import 'package:material_ui/material_ui.dart';

import '../language.dart';
import 'modal_lifecycle.dart';

String pdokExplanation(BuildContext context) => context.tr(
  'PDOK (Publieke Dienstverlening Op de Kaart) geeft toegang tot officiële adressen uit de Basisregistratie Adressen en Gebouwen (BAG). BezorgRoute zoekt op postcode en huisnummer en vergelijkt straat, plaats en toevoeging op je telefoon. Ook zonder match kan het adres kloppen.',
  'PDOK is a Dutch government service that provides access to official addresses in the national address register (BAG). BezorgRoute looks up the postcode and house number and compares the street, town and suffix on your phone. A missing match does not always mean the address is wrong.',
);

class PdokHelp extends StatelessWidget {
  const PdokHelp({super.key});

  @override
  Widget build(BuildContext context) {
    final title = context.tr('Wat is PDOK?', 'What is PDOK?');
    return TextButton.icon(
      icon: const Icon(Icons.info_outline, size: 18),
      label: Text(title),
      onPressed: () => showSettledDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(pdokExplanation(ctx)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.tr('Sluiten', 'Close')),
            ),
          ],
        ),
      ),
    );
  }
}

class PdokSwitch extends StatelessWidget {
  const PdokSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(context.tr('PDOK na import', 'Check with PDOK after import')),
    subtitle: Text(
      context.tr(
        'Controleer automatisch bij import en hervat onafgeronde controles bij het heropenen. Alleen postcode en huisnummer gaan naar PDOK. Zet uit voor offline gebruik.',
        'Check on import and resume unfinished checks when reopening. Only postcodes and house numbers go to PDOK. Turn off for offline use.',
      ),
    ),
    value: value,
    onChanged: onChanged,
  );
}
