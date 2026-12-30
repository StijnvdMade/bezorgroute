import 'package:material_ui/material_ui.dart';

import '../language.dart';
import '../services/update_controller.dart';
import 'resources.dart';

class UpdateNotice extends StatelessWidget {
  const UpdateNotice({super.key, required this.controller});
  final UpdateController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final item = controller.available;
      if (!controller.showBanner || item == null) {
        return const SizedBox.shrink();
      }
      final t = context.tr;
      final theme = Theme.of(context);
      return Card.filled(
        color: theme.colorScheme.secondaryContainer,
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.system_update_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t('Update beschikbaar', 'Update available'),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: t('Deze versie verbergen', 'Hide this version'),
                    onPressed: controller.dismiss,
                  ),
                ],
              ),
              Text('BezorgRoute ${item.label}'),
              const SizedBox(height: 4),
              Text(
                t(
                  'Maak eerst een kopie van je rit. Bewaar je huidige app als Android de update weigert.',
                  'Back up your route first. Keep your current app if Android refuses the update.',
                ),
                style: theme.textTheme.bodySmall,
              ),
              TextButton.icon(
                icon: const Icon(Icons.open_in_new),
                onPressed: () =>
                    Resource.releases.open(context, tag: controller.tag),
                label: Text(t('Bekijk op GitHub', 'View on GitHub')),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class UpdateSettings extends StatelessWidget {
  const UpdateSettings({super.key, required this.controller});
  final UpdateController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final t = context.tr;
      final version = controller.installed;
      final update = controller.available;
      final message = switch (controller.status) {
        UpdateStatus.idle => '',
        UpdateStatus.checking => t('Controleren…', 'Checking…'),
        UpdateStatus.current => t(
          'Je hebt de nieuwste versie.',
          'You are up to date.',
        ),
        UpdateStatus.available => t(
          'Beschikbaar · ${update?.label}',
          'Available · ${update?.label}',
        ),
        UpdateStatus.unavailable => t(
          'Controleren mislukt. Probeer het later opnieuw.',
          'Check failed. Try again later.',
        ),
        UpdateStatus.empty => t(
          'Geen geschikte APK gevonden.',
          'No compatible APK found.',
        ),
      };
      return Column(
        children: [
          const Divider(height: 1, indent: 56),
          SwitchListTile(
            title: Text(
              t(
                'Automatisch op updates controleren',
                'Check for updates automatically',
              ),
            ),
            subtitle: Text(
              t(
                'Bij openen en terugkeren, maximaal eens per 6 uur. Inclusief testversies. Er gaan geen ritgegevens naar GitHub.',
                'On launch and resume, at most once every 6 hours. Includes test versions. No route details are sent to GitHub.',
              ),
            ),
            value: controller.enabled,
            onChanged: !controller.ready
                ? null
                : (value) async {
                    final messenger = ScaffoldMessenger.of(context);
                    final error = t(
                      'Keuze kon niet worden opgeslagen.',
                      'Could not save your choice.',
                    );
                    if (!await controller.setEnabled(value) &&
                        context.mounted) {
                      messenger.showSnackBar(SnackBar(content: Text(error)));
                    }
                  },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (version != null)
                  Text(
                    'BezorgRoute ${version.label}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                if (message.isNotEmpty) Text(message),
                if (controller.status == UpdateStatus.checking)
                  const LinearProgressIndicator(),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed:
                          !controller.ready ||
                              controller.status == UpdateStatus.checking
                          ? null
                          : () => controller.check(manual: true),
                      icon: const Icon(Icons.refresh),
                      label: Text(t('Nu controleren', 'Check now')),
                    ),
                    if (update != null)
                      TextButton(
                        onPressed: () => Resource.releases.open(
                          context,
                          tag: controller.tag,
                        ),
                        child: Text(t('Naar update', 'View update')),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
