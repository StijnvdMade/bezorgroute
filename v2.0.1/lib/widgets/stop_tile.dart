import '../language.dart';
import 'validation_text.dart';

import 'package:material_ui/material_ui.dart';

import '../models/stop.dart';

class StopTile extends StatelessWidget {
  const StopTile(
    this.s, {
    super.key,
    required this.busy,
    required this.onAction,
  });
  final DeliveryStop s;
  final bool busy;
  final ValueChanged<String> onAction;
  @override
  Widget build(BuildContext context) {
    final delivered = s.state == StopState.delivered;
    final skipped = s.state == StopState.skipped;
    final good = s.check == AddressCheck.verified;
    final manual = s.check == AddressCheck.manuallyConfirmed;
    final pending = s.check == AddressCheck.unchecked;
    final offline = s.check == AddressCheck.offline;
    final neutral = Theme.of(context).colorScheme.onSurfaceVariant;
    final message = checkText(context.language, s);
    final subtitle = context.tr(
      '${s.time.isEmpty ? '' : '${s.time} • '}${s.boxes ?? '?'} doos/dozen'
          '${s.note.isNotEmpty ? ' • ${s.note}' : ''}'
          '${s.isHub ? ' • HUB' : ''}',
      '${s.time.isEmpty ? '' : '${s.time} • '}${s.boxes ?? '?'} boxes${s.note.isNotEmpty ? ' • ${s.note}' : ''}${s.isHub ? ' • HUB' : ''}',
    );
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        leading: s.isHub
            ? const Icon(Icons.warehouse_outlined)
            : Checkbox(
                value: delivered,
                onChanged: busy
                    ? null
                    : (v) => onAction(v == true ? 'deliver' : 'open'),
              ),
        title: Row(
          children: [
            Text(
              '${s.number}. ',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Expanded(
              child: Text(
                s.displayAddress,
                style: TextStyle(
                  decoration: delivered ? TextDecoration.lineThrough : null,
                  color: skipped ? Colors.grey : null,
                  fontWeight: good || manual
                      ? FontWeight.w500
                      : FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(subtitle, style: const TextStyle(fontSize: 12)),
            Row(
              children: [
                Icon(
                  good
                      ? Icons.verified
                      : manual
                      ? Icons.fact_check_outlined
                      : pending
                      ? Icons.schedule
                      : offline
                      ? Icons.cloud_off_outlined
                      : Icons.warning_amber,
                  color: good
                      ? Colors.green
                      : manual || pending || offline
                      ? neutral
                      : Colors.deepOrange,
                  size: 16,
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    skipped
                        ? context.tr(
                            'Overgeslagen • $message',
                            'Skipped • $message',
                          )
                        : good
                        ? context.tr(
                            'Exact PDOK-gecontroleerd',
                            'Verified by PDOK',
                          )
                        : manual
                        ? context.tr('Zelf gecontroleerd', 'Checked manually')
                        : message.isEmpty
                        ? context.tr(
                            'Nog niet gecontroleerd',
                            'Not checked yet',
                          )
                        : message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: good
                          ? Theme.of(context).colorScheme.primary
                          : manual || pending || offline
                          ? neutral
                          : Colors.deepOrange,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        onTap: busy ? null : () => onAction('edit'),
        trailing: PopupMenuButton<String>(
          enabled: !busy,
          tooltip: context.tr(
            'Acties voor stop ${s.number}',
            'Actions for stop ${s.number}',
          ),
          onSelected: onAction,
          itemBuilder: (ctx) => [
            PopupMenuItem(
              value: 'edit',
              child: Text(context.tr('Adres aanpassen', 'Edit address')),
            ),
            PopupMenuItem(
              value: 'check',
              child: Text(
                context.tr('Opnieuw PDOK controleren', 'Check again with PDOK'),
              ),
            ),
            PopupMenuItem(
              value: 'manual',
              child: Text(
                context.tr('Zelf adres bevestigen', 'Confirm address manually'),
              ),
            ),
            PopupMenuDivider(),
            PopupMenuItem(
              value: 'deliver',
              child: Text(context.tr('Afgeleverd', 'Delivered')),
            ),
            PopupMenuItem(
              value: 'skip',
              child: Text(context.tr('Overslaan', 'Skip')),
            ),
            PopupMenuItem(
              value: 'open',
              child: Text(context.tr('Terug naar openstaand', 'Mark pending')),
            ),
            PopupMenuItem(
              value: 'navigate',
              child: Text(
                context.tr(
                  'Navigeer alleen naar deze stop',
                  'Navigate to this stop only',
                ),
              ),
            ),
            PopupMenuDivider(),
            PopupMenuItem(
              value: 'delete',
              child: Text(context.tr('Stop verwijderen', 'Delete stop')),
            ),
          ],
        ),
      ),
    );
  }
}
