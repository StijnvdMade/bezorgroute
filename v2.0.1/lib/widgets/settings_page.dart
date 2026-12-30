import 'package:material_ui/material_ui.dart';

import '../language.dart';
import 'resources.dart';
import '../services/update_controller.dart';
import 'update_notice.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.onLanguage,
    required this.provider,
    required this.groupSize,
    required this.useCoordinates,
    required this.onEdit,
    required this.onTutorial,
    required this.updates,
  });

  final ValueChanged<AppLanguage> onLanguage;
  final UpdateController updates;
  final String provider;
  final int groupSize;
  final bool useCoordinates;
  final VoidCallback onEdit, onTutorial;

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(color: colors.primary),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title('Taal / Language'),
        SegmentedButton<AppLanguage>(
          segments: const [
            ButtonSegment(value: AppLanguage.nl, label: Text('Nederlands')),
            ButtonSegment(value: AppLanguage.en, label: Text('English')),
          ],
          selected: {context.language},
          onSelectionChanged: (selected) => onLanguage(selected.single),
        ),
        title(t('Navigatie', 'Navigation')),
        Card(
          child: ListTile(
            leading: const Icon(Icons.tune),
            title: Text(t('Route-instellingen', 'Route settings')),
            subtitle: Text(
              '$provider · $groupSize stops\n${useCoordinates ? t("GPS-coördinaten", "GPS coordinates") : t("Volledige adressen", "Full addresses")}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: onEdit,
          ),
        ),
        title(t('Hulp en updates', 'Help and updates')),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: Text(t('Korte handleiding', 'Quick tutorial')),
                trailing: const Icon(Icons.chevron_right),
                onTap: onTutorial,
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: const Icon(Icons.system_update_alt),
                title: Text(t('Updates op GitHub', 'Updates on GitHub')),
                subtitle: Text(
                  t(
                    'Open Releases en kies de APK onder Assets.',
                    'Open Releases and select the APK under Assets.',
                  ),
                ),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => Resource.releases.open(context),
              ),
              UpdateSettings(controller: updates),
            ],
          ),
        ),
        title(t('Over BezorgRoute', 'About BezorgRoute')),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(
                    'Zet je papieren bezorglijst om in opeenvolgende groepen voor Maps. Je rit en voortgang staan op dit toestel.',
                    'Turn your printed delivery list into ordered groups for Maps. Your route and progress stay on this device.',
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  t('Ontwikkeld door', 'Developed by'),
                  style: theme.textTheme.bodySmall,
                ),
                Text('Stijn van der Made', style: theme.textTheme.titleMedium),
                TextButton.icon(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => Resource.linkedIn.open(context),
                  icon: const Icon(Icons.open_in_new, size: 17),
                  label: const Text('LinkedIn'),
                ),
                Text('BezorgRoute 2.2.0', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
