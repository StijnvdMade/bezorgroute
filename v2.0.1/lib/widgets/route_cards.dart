part of '../route_home.dart';

extension _RouteCards on _RouteHomeState {
  Widget _emptyCard() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: colors.primaryContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.route_outlined,
                    size: 44,
                    color: colors.onPrimaryContainer,
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Nieuwe bezorgroute',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Scan je lijst per pagina. Laat bij halve pagina’s drie regels overlappen.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => _scanPages(append: false),
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Lijst scannen'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.content_paste_outlined),
                  title: const Text('Tekst plakken'),
                  subtitle: const Text('Eén stop per regel'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pasteText,
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.add_location_alt_outlined),
                  title: const Text('Losse stop toevoegen'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _addStop,
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text(
              'Foto’s worden op je telefoon gelezen. Je kiest zelf wanneer je adressen controleert via PDOK.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard() => Card(
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Voortgang', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: _deliveries.isEmpty
                  ? 0.0
                  : _delivered / _deliveries.length,
              minHeight: 9,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 15,
            runSpacing: 8,
            children: [
              _metric('Afgeleverd', '$_delivered / ${_deliveries.length}'),
              _metric('Openstaand', '${_remaining.length}'),
              _metric('Overgeslagen', '$_skipped'),
              _metric(
                'Dozen',
                '$_boxTotal${_missingBoxes > 0 ? ' (+$_missingBoxes ?)' : ''}',
              ),
              _metric('Nog te bevestigen', '$_needReview'),
            ],
          ),
          if (_expectedStops != null || _expectedBoxes != null) ...[
            const SizedBox(height: 7),
            Text(
              'Papieren lijst: ${_expectedStops ?? '?'} stops • ${_expectedBoxes ?? '?'} dozen',
              style: const TextStyle(fontSize: 12),
            ),
          ],
          const SizedBox(height: 8),
          if (_expectedStops == null || _expectedBoxes == null)
            const Text(
              'Aantallen nog niet volledig vergeleken met papier. Vul ze aan in Instellingen.',
            ),
          if (_totalsMismatch) ...[
            const SizedBox(height: 7),
            const Text(
              'LET OP: lijsttotalen komen niet overeen. Corrigeer adressen/aantallen of pas de verwachte totalen aan in Instellingen.',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.deepOrange,
              ),
            ),
          ],
          if (_remaining.isNotEmpty) _addressSummary(),
        ],
      ),
    ),
  );

  Widget _addressSummary() {
    final open = _remaining;
    int count(AddressCheck status) =>
        open.where((s) => s.check == status).length;
    final verified = count(AddressCheck.verified);
    final manual = count(AddressCheck.manuallyConfirmed);
    final pending = count(AddressCheck.unchecked);
    final offline = count(AddressCheck.offline);
    final review = open.length - verified - manual - pending - offline;
    final canCheck = open.any(
      (s) => !s.isReady && !s.checkMessage.startsWith('OCR:'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        Text(
          'Adrescontrole van openstaande stops',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        if (open.length > review)
          Text(
            [
              if (verified > 0) '$verified exact bevestigd door PDOK',
              if (manual > 0) '$manual zelf bevestigd',
              if (pending > 0) '$pending nog niet gecontroleerd',
              if (offline > 0)
                '$offline zonder resultaat (PDOK niet bereikbaar)',
            ].join(' · '),
          ),
        if (review > 0)
          Text(
            [
              for (final entry in const {
                AddressCheck.ambiguous: 'met meerdere mogelijkheden',
                AddressCheck.baseOnly: 'met onbevestigde toevoeging',
                AddressCheck.mismatch: 'zonder adresmatch',
                AddressCheck.warning: 'nader te bekijken',
              }.entries)
                if (count(entry.key) > 0) '${count(entry.key)} ${entry.value}',
            ].join(' · '),
            style: const TextStyle(color: Colors.deepOrange),
          ),
        if (canCheck) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy ? null : _verifyAll,
            icon: const Icon(Icons.verified_user_outlined),
            label: const Text('Controleer via PDOK'),
          ),
        ] else if (review > 0)
          const Text('Corrigeer eerst de gemarkeerde scanregels.'),
      ],
    );
  }

  Widget _metric(String title, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
      ),
      Text(title, style: const TextStyle(fontSize: 11)),
    ],
  );

  Widget _nextRouteCard() {
    final targets = _nextGroup;
    final bad = targets.where((s) => !s.isReady).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.route_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _activeGroup.isEmpty ? 'Volgende route' : 'Actieve route',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Navigatie-instellingen',
                  onPressed: _busy ? null : _showSettings,
                  icon: const Icon(Icons.tune),
                ),
              ],
            ),
            Text(
              '${_provider.label} • maximaal $_batchSize stops per groep',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              targets.isEmpty
                  ? (_skipped == 0
                        ? 'Alle bezorgstops zijn afgehandeld.'
                        : 'Nog $_skipped overgeslagen. Toon alle stops om ze te heropenen.')
                  : '${targets.length} stops: ${targets.map((s) => s.number).join(', ')}',
            ),
            if (targets.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                'Eerst: ${targets.first.displayAddress}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (targets.first.note.isNotEmpty) Text(targets.first.note),
              if (targets.length > 1)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Bekijk alle bestemmingen'),
                  children: targets
                      .map(
                        (s) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text('${s.number}. ${s.displayAddress}'),
                        ),
                      )
                      .toList(),
                ),
              if (bad.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Eerst controleren: stop ${bad.map((s) => s.number).join(', ')}',
                    style: const TextStyle(
                      color: Colors.deepOrange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy || bad.isNotEmpty
                      ? null
                      : () => _launch(targets, trackBatch: true),
                  icon: const Icon(Icons.navigation),
                  label: Text(
                    _provider == MapsProvider.apple && Platform.isAndroid
                        ? 'Kopieer ${targets.length} stops voor Apple Maps'
                        : 'Open ${targets.length} stops',
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Wrap(
                spacing: 8,
                children: [
                  if (!(_provider == MapsProvider.apple && Platform.isAndroid))
                    TextButton.icon(
                      onPressed: _busy || bad.isNotEmpty
                          ? null
                          : () => _launch(targets, copyOnly: true),
                      icon: const Icon(Icons.link),
                      label: const Text('Kopieer link'),
                    ),
                  if (_activeGroup.isNotEmpty)
                    TextButton(
                      onPressed: _busy ? null : _clearActiveGroup,
                      child: const Text('Nieuwe groep'),
                    ),
                ],
              ),
              if (targets.length > 1)
                OutlinedButton.icon(
                  onPressed: _busy || !targets.first.isReady
                      ? null
                      : () => _launch([targets.first], trackBatch: true),
                  icon: const Icon(Icons.near_me_outlined),
                  label: Text('Alleen stop ${targets.first.number} openen'),
                ),
              if (_activeGroup.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _completeGroup,
                    icon: const Icon(Icons.done_all),
                    label: const Text('Geopende groep afgeleverd'),
                  ),
                ),
            ],
            if (_remaining.isEmpty &&
                _includeHub &&
                _stops.any((s) => s.isHub)) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _launch([_stops.firstWhere((s) => s.isHub)]),
                icon: const Icon(Icons.home_outlined),
                label: const Text('Navigeer naar hub'),
              ),
              const Text(
                'Bevestig het hubadres eerst handmatig.',
                style: TextStyle(fontSize: 12),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _busy ? null : _resumeFrom,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Hervat vanaf stop…'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
