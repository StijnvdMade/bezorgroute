part of '../route_home.dart';

extension _RouteCards on _RouteHomeState {
  Widget _summaryCard() => Card(
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('Voortgang', 'Progress'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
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
              _metric(
                _t('Afgeleverd', 'Delivered'),
                '$_delivered / ${_deliveries.length}',
              ),
              _metric(_t('Openstaand', 'Pending'), '${_remaining.length}'),
              _metric(_t('Overgeslagen', 'Skipped'), '$_skipped'),
              _metric(
                _t('Dozen', 'Boxes'),
                '$_boxTotal${_missingBoxes > 0 ? ' (+$_missingBoxes ?)' : ''}',
              ),
              _metric(_t('Nog te bevestigen', 'To confirm'), '$_needReview'),
            ],
          ),
          if (_expectedStops != null || _expectedBoxes != null) ...[
            const SizedBox(height: 7),
            Text(
              _t(
                'Papieren lijst: ${_expectedStops ?? '?'} stops • ${_expectedBoxes ?? '?'} dozen',
                'Paper list · ${_expectedStops ?? '?'} stops • ${_expectedBoxes ?? '?'} boxes',
              ),
              style: const TextStyle(fontSize: 12),
            ),
          ],
          const SizedBox(height: 8),
          if (_expectedStops == null || _expectedBoxes == null)
            Text(
              _t(
                'Aantallen nog niet volledig vergeleken met papier. Vul ze aan in Instellingen.',
                'Some paper totals are missing. Enter them in Settings.',
              ),
            ),
          if (_totalsMismatch) ...[
            const SizedBox(height: 7),
            Text(
              _t(
                'LET OP: lijsttotalen komen niet overeen. Corrigeer adressen/aantallen of pas de verwachte totalen aan in Instellingen.',
                'The totals do not match. Check addresses and counts or change the expected totals in Settings.',
              ),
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
    final canCheck = open.any((s) => !s.isReady && !s.scanConflict);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        Text(
          _t(
            'Adrescontrole van openstaande stops',
            'Address checks for pending stops',
          ),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        if (open.length > review)
          Text(
            [
              if (verified > 0)
                _t(
                  '$verified exact bevestigd door PDOK',
                  '$verified confirmed by PDOK',
                ),
              if (manual > 0)
                _t('$manual zelf bevestigd', '$manual checked manually'),
              if (pending > 0)
                _t('$pending nog niet gecontroleerd', '$pending unchecked'),
              if (offline > 0)
                _t(
                  '$offline zonder resultaat (PDOK niet bereikbaar)',
                  '$offline without a result (PDOK unavailable)',
                ),
            ].join(' · '),
          ),
        if (review > 0)
          Text(
            [
              for (final entry in {
                AddressCheck.ambiguous: _t(
                  'met meerdere mogelijkheden',
                  'with multiple matches',
                ),
                AddressCheck.baseOnly: _t(
                  'met onbevestigde toevoeging',
                  'with an unconfirmed suffix',
                ),
                AddressCheck.mismatch: _t(
                  'zonder adresmatch',
                  'without an address match',
                ),
                AddressCheck.warning: _t('nader te bekijken', 'to review'),
              }.entries)
                if (count(entry.key) > 0) '${count(entry.key)} ${entry.value}',
            ].join(' · '),
            style: const TextStyle(color: Colors.deepOrange),
          ),
        if (open.any(
          (s) =>
              !s.isReady && s.check != AddressCheck.unchecked && s.canConfirm,
        ))
          Text(
            _t(
              'Klopt het adres op papier? Kies bij de stop Zelf bevestigen en controleer de bestemming in Maps.',
              'Does the address match your sheet? Choose Confirm manually at the stop and check the destination in Maps.',
            ),
          ),
        if (!canCheck && review > 0)
          Text(
            _t(
              'Corrigeer eerst de gemarkeerde scanregels.',
              'Correct the flagged scan rows first.',
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (canCheck)
              FilledButton.icon(
                onPressed: _busy ? null : _verifyAll,
                icon: const Icon(Icons.verified_user_outlined),
                label: Text(_t('Controleer via PDOK', 'Check with PDOK')),
              ),
            const PdokHelp(),
          ],
        ),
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
    final manual = targets
        .where((s) => !s.isHub && s.check == AddressCheck.manuallyConfirmed)
        .map((s) => s.number)
        .join(', ');
    final returnHub = _returnHub;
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
                    _activeGroup.isEmpty
                        ? _t('Volgende route', 'Next route')
                        : _t('Actieve route', 'Active route'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: _t('Navigatie-instellingen', 'Navigation settings'),
                  onPressed: _busy ? null : _showSettings,
                  icon: const Icon(Icons.tune),
                ),
              ],
            ),
            Text(
              _t(
                '${_provider.label} • maximaal $_batchSize stops per groep',
                '${_provider.label} • up to $_batchSize stops per group',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              targets.isEmpty
                  ? (_skipped == 0
                        ? _t(
                            'Alle bezorgstops zijn afgehandeld.',
                            'All deliveries have been completed.',
                          )
                        : _t(
                            'Nog $_skipped overgeslagen. Toon alle stops om ze te heropenen.',
                            '$_skipped skipped. Show all stops to reopen them.',
                          ))
                  : '${targets.length} stops: ${targets.map((s) => s.number).join(', ')}',
            ),
            if (targets.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                _t(
                  'Eerst: ${targets.first.displayAddress}',
                  'First stop · ${targets.first.displayAddress}',
                ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (targets.first.note.isNotEmpty) Text(targets.first.note),
              if (targets.last.isHub)
                Text(
                  'Hub Diemen · ${targets.last.displayAddress}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              if (manual.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _t(
                      'Zelf bevestigd · $manual. Controleer deze bestemmingen in ${_provider.label} vóór vertrek.',
                      'Confirmed manually · $manual. Check these destinations in ${_provider.label} before leaving.',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              if (targets.length > 1)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    _t('Bekijk alle bestemmingen', 'View all destinations'),
                  ),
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
                    _t(
                      'Eerst controleren: stop ${bad.map((s) => s.number).join(', ')}',
                      'Check these stops first · ${bad.map((s) => s.number).join(', ')}',
                    ),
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
                        ? _t(
                            'Kopieer ${targets.length} stops voor Apple Maps',
                            'Copy ${targets.length} stops for Apple Maps',
                          )
                        : targets.length == 1
                        ? 'Open 1 stop'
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
                      label: Text(_t('Kopieer link', 'Copy link')),
                    ),
                  if (_activeGroup.isNotEmpty)
                    TextButton(
                      onPressed: _busy ? null : _clearActiveGroup,
                      child: Text(_t('Nieuwe groep', 'New group')),
                    ),
                ],
              ),
              if (targets.length > 1)
                OutlinedButton.icon(
                  onPressed: _busy || !targets.first.isReady
                      ? null
                      : () => _launch([targets.first], trackBatch: true),
                  icon: const Icon(Icons.near_me_outlined),
                  label: Text(
                    _t(
                      'Alleen stop ${targets.first.number} openen',
                      'Open only stop ${targets.first.number}',
                    ),
                  ),
                ),
              if (_activeGroup.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _completeGroup,
                    icon: const Icon(Icons.done_all),
                    label: Text(
                      _t(
                        'Geopende groep afgeleverd',
                        'Mark active group delivered',
                      ),
                    ),
                  ),
                ),
            ],
            if (returnHub != null && !targets.any((s) => s.isHub)) ...[
              const Divider(height: 24),
              Text('Hub Diemen · ${returnHub.displayAddress}'),
              if (_remaining.isEmpty)
                FilledButton.icon(
                  onPressed: _busy ? null : () => _launch([returnHub]),
                  icon: const Icon(Icons.warehouse_outlined),
                  label: Text(_t('Navigeer naar hub', 'Navigate to hub')),
                )
              else
                Text(
                  _batchSize == 1 || _activeGroup.length == _remaining.length
                      ? _t(
                          'Open de hub apart na de laatste bezorging.',
                          'Open the hub separately after the last delivery.',
                        )
                      : _t(
                          'Deze bestemming volgt in de laatste groep.',
                          'This destination will be in the last group.',
                        ),
                ),
            ] else if (_remaining.isEmpty &&
                _includeHub &&
                _stops.last.isHub) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : _stops.last.isReady
                    ? () => _launch([_stops.last])
                    : () => _manualApprove(_stops.last),
                icon: const Icon(Icons.home_outlined),
                label: Text(
                  _stops.last.isReady
                      ? _t('Navigeer naar hub', 'Navigate to hub')
                      : _t('Hubadres bevestigen', 'Confirm hub address'),
                ),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _busy ? null : _resumeFrom,
                icon: const Icon(Icons.restart_alt),
                label: Text(_t('Hervat vanaf stop…', 'Resume from stop…')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
