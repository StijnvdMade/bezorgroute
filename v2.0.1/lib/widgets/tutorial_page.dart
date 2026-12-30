import 'package:material_ui/material_ui.dart';

import '../language.dart';
import 'pdok_help.dart';

class TutorialPage extends StatelessWidget {
  const TutorialPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final theme = Theme.of(context);
    final steps = [
      (
        Icons.photo_camera_outlined,
        t('Maak duidelijke foto’s', 'Take clear photos'),
        t(
          'Fotografeer alle kolommen en ook de achterkant. Houd overbodige gegevens buiten beeld.',
          'Include every column and the back of the sheet. Keep unrelated details out of the picture.',
        ),
      ),
      (
        Icons.copy_rounded,
        t('Gebruik de prompt', 'Use the prompt'),
        t(
          'Tik op Start op Prompt kopiëren. Voeg in ChatGPT de foto’s toe en plak de prompt. Een gratis account kan een uploadlimiet hebben. Via Andere importopties kun je ook lokaal scannen.',
          'On Home, tap Copy prompt. Attach the photos in ChatGPT and paste the prompt. A free account may have upload limits. Other import options also lets you scan locally.',
        ),
      ),
      (
        Icons.content_paste_rounded,
        t('Vergelijk met het papier', 'Check the paper list'),
        t(
          'Kopieer het codeblok. Kies Tekst plakken en dan Herkennen. Controleer volgorde, huisnummers, toevoegingen en dozen. Vul alleen bekende totalen in. Tel de hub apart en bevestig de import.',
          'Copy the code block. Select Paste text, then Read list. Check the order, house numbers, suffixes and boxes. Enter only known totals. Count the hub separately and confirm the import.',
        ),
      ),
      (
        Icons.verified_user_outlined,
        t('Wat is PDOK?', 'What is PDOK?'),
        pdokExplanation(context),
      ),
      (
        Icons.fact_check_outlined,
        t('Controleer de adressen', 'Verify addresses'),
        t(
          'De controle start na import. Zet PDOK na import uit voor offline gebruik. Tik op een stop om het adres te corrigeren. Klopt het toch? Kies Zelf bevestigen en controleer vóór vertrek de bestemming in Maps.',
          'Checks start after import. Turn off Check with PDOK after import to work offline. Tap a stop to edit it. If the address is correct, select Confirm manually and check the destination in Maps before leaving.',
        ),
      ),
      (
        Icons.add_location_alt_outlined,
        t('Eén adres toevoegen', 'Add a single address'),
        t(
          'Tik op de pin met het plusje. Vul postcode en huisnummer in en kies Zoek adres. Kies bij meerdere resultaten de juiste toevoeging. Vergelijk met papier en bevestig het adres. Handmatig invullen werkt ook offline.',
          'Tap the pin with the plus sign. Enter the postcode and house number and tap Find address. Choose the correct suffix if there are several matches. Check the paper list and confirm. Enter manually also works offline.',
        ),
      ),
      (
        Icons.warehouse_outlined,
        t('Terug naar de hub', 'Return to the hub'),
        t(
          'Staat Hub Diemen als laatste op papier? Zet Terug naar Hub Diemen aan bij import. Pas het adres zo nodig aan in Route-instellingen. De hub telt niet mee als bezorging.',
          'Is Hub Diemen the last entry on the sheet? Enable Return to Hub Diemen during import. Edit the address in Route settings if needed. The hub is separate from delivery totals.',
        ),
      ),
      (
        Icons.navigation_outlined,
        t('Open Google Maps', 'Open Google Maps'),
        t(
          'Open de volgende groep of één stop. Controleer vóór vertrek of Maps alle adressen in de juiste volgorde toont. Android Auto gebruikt de Maps-app. Vink na aflevering zelf af.',
          'Open the next group or one stop. Before leaving, check that Maps shows every address in order. Android Auto uses the Maps app. Mark each stop delivered yourself.',
        ),
      ),
      (
        Icons.system_update,
        t('Updates bekijken', 'Check for updates'),
        t(
          'Op Start verschijnt een melding als er een nieuwere APK op GitHub staat. Kies onder Instellingen of je dit automatisch wilt controleren. Maak vóór een update een kopie met voortgang.',
          'Home shows a notice when a newer APK is available on GitHub. You can turn automatic checks on or off in Settings. Copy your route with progress before updating.',
        ),
      ),
      (
        Icons.restart_alt,
        t('Ga verder waar je was', 'Pick up where you left off'),
        t(
          'Rit vervolgen bewaart de voortgang. Hervat vanaf stop zet die stop en alle latere bezorgingen weer open. Eerdere overgeslagen stops blijven overgeslagen.',
          'Continue route preserves progress. Resume from stop reopens that stop and all later deliveries. Earlier skipped stops stay skipped.',
        ),
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t('Korte handleiding', 'Quick tutorial'))),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  t(
                    'Bedien de app alleen als je geparkeerd staat.',
                    'Use the app only while parked.',
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                for (final (index, step) in steps.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(child: Icon(step.$1)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${index + 1}. ${step.$2}',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(step.$3),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.home_outlined),
                  label: Text(t('Naar start', 'Go home')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
