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
    final subtitle =
        '${s.time.isEmpty ? '' : '${s.time} • '}${s.boxes ?? '?'} doos/dozen'
        '${s.note.isNotEmpty ? ' • ${s.note}' : ''}'
        '${s.isHub ? ' • HUB' : ''}';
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
                        ? 'Overgeslagen • ${s.checkMessage}'
                        : good
                        ? 'Exact PDOK-gecontroleerd'
                        : manual
                        ? 'Zelf gecontroleerd'
                        : s.checkMessage.isEmpty
                        ? 'Nog niet gecontroleerd'
                        : s.checkMessage,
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
          tooltip: 'Acties voor stop ${s.number}',
          onSelected: onAction,
          itemBuilder: (ctx) => const [
            PopupMenuItem(value: 'edit', child: Text('Adres aanpassen')),
            PopupMenuItem(
              value: 'check',
              child: Text('Opnieuw PDOK controleren'),
            ),
            PopupMenuItem(
              value: 'manual',
              child: Text('Zelf adres bevestigen'),
            ),
            PopupMenuDivider(),
            PopupMenuItem(value: 'deliver', child: Text('Afgeleverd')),
            PopupMenuItem(value: 'skip', child: Text('Overslaan')),
            PopupMenuItem(value: 'open', child: Text('Terug naar openstaand')),
            PopupMenuItem(
              value: 'navigate',
              child: Text('Navigeer alleen naar deze stop'),
            ),
            PopupMenuDivider(),
            PopupMenuItem(value: 'delete', child: Text('Stop verwijderen')),
          ],
        ),
      ),
    );
  }
}
