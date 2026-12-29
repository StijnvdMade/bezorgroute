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
    this.hubDestination,
  });
  final DeliveryStop s;
  final DeliveryStop? hubDestination;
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
    final subtitle = s.isHub
        ? [
            s.time,
            s.note,
            if (hubDestination != null) hubDestination!.displayAddress,
          ].where((v) => v.isNotEmpty).join(' • ')
        : context.tr(
            '${s.time.isEmpty ? '' : '${s.time} • '}${s.boxes ?? '?'} doos/dozen'
                '${s.note.isNotEmpty ? ' • ${s.note}' : ''}',
            '${s.time.isEmpty ? '' : '${s.time} • '}${s.boxes ?? '?'} boxes${s.note.isNotEmpty ? ' • ${s.note}' : ''}',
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
                hubDestination != null ? 'Hub Diemen' : s.displayAddress,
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
            if (subtitle.isNotEmpty)
              Text(subtitle, style: const TextStyle(fontSize: 12)),
            if (hubDestination != null)
              Text(
                context.tr(
                  'Eindbestemming · adres wijzigen',
                  'Final destination · change address',
                ),
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              )
            else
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
                          ? context.tr(
                              'Zelf bevestigd · controleer in Maps',
                              'Confirmed manually · check in Maps',
                            )
                          : message.isEmpty
                          ? context.tr(
                              'Nog niet gecontroleerd',
                              'Not checked yet',
                            )
                          : message,
                      maxLines: good || pending ? 2 : 5,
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
            if (hubDestination == null &&
                !s.isReady &&
                !delivered &&
                s.canConfirm)
              TextButton.icon(
                onPressed: busy ? null : () => onAction('manual'),
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: Text(context.tr('Zelf bevestigen', 'Confirm manually')),
              ),
          ],
        ),
        onTap: busy
            ? null
            : () => onAction(hubDestination == null ? 'edit' : 'hubSettings'),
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
            if (!s.isHub)
              PopupMenuItem(
                value: 'check',
                child: Text(
                  context.tr(
                    'Opnieuw PDOK controleren',
                    'Check again with PDOK',
                  ),
                ),
              ),
            if (hubDestination == null && s.canConfirm && !s.isReady)
              PopupMenuItem(
                value: 'manual',
                child: Text(
                  context.tr(
                    'Zelf adres bevestigen',
                    'Confirm address manually',
                  ),
                ),
              ),
            if (!s.isHub) ...[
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
                child: Text(
                  context.tr('Terug naar openstaand', 'Mark pending'),
                ),
              ),
            ],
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
