import 'package:material_ui/material_ui.dart';

import '../language.dart';
import '../services/import_prompt.dart';
import 'resources.dart';

class StartPage extends StatelessWidget {
  const StartPage({
    super.key,
    required this.hasRoute,
    required this.delivered,
    required this.total,
    required this.nextStop,
    required this.onContinue,
    required this.onPaste,
    required this.onAdd,
    required this.onImport,
    required this.onTutorial,
  });

  final bool hasRoute;
  final int delivered, total;
  final int? nextStop;
  final VoidCallback onContinue, onPaste, onAdd, onImport, onTutorial;

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasRoute)
          Card.filled(
            margin: const EdgeInsets.only(bottom: 16),
            color: colors.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    nextStop == null
                        ? t('Je rit', 'Your route')
                        : t('Volgende stop $nextStop', 'Next stop $nextStop'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t(
                      '$delivered van $total afgeleverd',
                      '$delivered of $total delivered',
                    ),
                    style: TextStyle(color: colors.onPrimaryContainer),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: total == 0 ? 0 : delivered / total,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onContinue,
                    icon: const Icon(Icons.route_outlined),
                    label: Text(
                      nextStop == null
                          ? t('Rit bekijken', 'View route')
                          : t('Rit vervolgen', 'Continue route'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 12),
          child: Text(
            t('Nieuwe rit', 'New route'),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _step(
                  context,
                  1,
                  t(
                    'Foto naar tekst met ChatGPT',
                    'Photo to text with ChatGPT',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  t(
                    'Stuur de prompt samen met alle foto’s naar ChatGPT.',
                    'Send the prompt and all photos together in ChatGPT.',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => copyPrompt(context),
                  icon: const Icon(Icons.copy_rounded),
                  label: Text(t('Prompt kopiëren', 'Copy prompt')),
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 12),
                  title: Text(t('Bekijk prompt', 'View prompt')),
                  children: [
                    SelectableText(
                      t(ImportPrompt.dutch, ImportPrompt.english),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.privacy_tip_outlined,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t(
                          'Je deelt de foto’s zelf in ChatGPT. BezorgRoute uploadt niets.',
                          'You share the photos in ChatGPT yourself. BezorgRoute uploads nothing.',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => Resource.chat.open(context),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Open ChatGPT'),
                ),
                const Divider(height: 24),
                _step(context, 2, t('Plak je lijst', 'Paste your list')),
                const SizedBox(height: 10),
                Text(
                  t(
                    'Kopieer het codeblok uit het antwoord en plak het hier.',
                    'Copy the code block from the reply and paste it here.',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onPaste,
                  icon: const Icon(Icons.content_paste_rounded),
                  label: Text(t('Tekst plakken', 'Paste text')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ListTile(
          leading: const Icon(Icons.add_location_alt_outlined),
          title: Text(t('Adres toevoegen', 'Add address')),
          subtitle: Text(
            t(
              'Zoek op postcode en huisnummer',
              'Find by postcode and house number',
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: onAdd,
        ),
        ListTile(
          leading: const Icon(Icons.add_circle_outline),
          title: Text(t('Andere importopties', 'Other import options')),
          subtitle: Text(
            hasRoute
                ? t(
                    'Rit aanvullen, lokaal scannen of invoeren',
                    'Add to route, scan locally or enter a stop',
                  )
                : t(
                    'Lokaal scannen of handmatig invoeren',
                    'Scan locally or enter a stop',
                  ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: onImport,
        ),
        ListTile(
          leading: const Icon(Icons.school_outlined),
          title: Text(t('Korte handleiding', 'Quick tutorial')),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTutorial,
        ),
      ],
    );
  }

  Widget _step(BuildContext context, int n, String title) {
    final theme = Theme.of(context);
    return Row(
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: theme.colorScheme.onPrimary,
          child: Text('$n'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
