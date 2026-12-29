part of '../route_home.dart';

extension _NavigationActions on _RouteHomeState {
  Future<void> _launch(
    List<DeliveryStop> targets, {
    bool copyOnly = false,
    bool trackBatch = false,
  }) async {
    if (_busy || targets.isEmpty) return;
    if (copyOnly && _provider == MapsProvider.google && targets.length > 4) {
      _notice(
        _t(
          'Mobiele browsers ondersteunen maximaal 3 tussenstops. Open in de Maps-app of kies maximaal 4 stops.',
          'Mobile browsers allow up to 3 waypoints. Open the Maps app or select up to 4 stops.',
        ),
      );
      return;
    }
    if (targets.any((s) => !s.isReady)) {
      _notice(
        _t(
          'Controleer eerst alle adressen in deze groep.',
          'First check all addresses in this group.',
        ),
      );
      return;
    }
    if ((_totalsMismatch || _expectedStops == null) &&
        !await _ask(
          _t('Lijst is mogelijk onvolledig', 'Your list may be incomplete'),
          _t(
            'De aantallen wijken af of zijn nog niet bevestigd. Vergelijk met je werktelefoon. Alleen de bekende stops worden geopend.',
            'Totals differ or have not been confirmed. Compare them with your work phone. Only known stops will open.',
          ),
          confirm: _t(
            'Doorgaan met bekende stops',
            'Continue with known stops',
          ),
        )) {
      return;
    }
    if (!mounted) return;
    Uri? url;
    final previousIds = List<int>.of(_launchedIds);
    var savedBatch = false;
    _update(() => _loading = true);
    try {
      url = MapsService.makeUrl(
        targets,
        provider: _provider,
        useCoordinates: _useCoordinates,
      );
      if (copyOnly || (_provider == MapsProvider.apple && Platform.isAndroid)) {
        await Clipboard.setData(ClipboardData(text: url.toString()));
        _notice(
          _t(
            'Route-link gekopieerd. Open op een geschikt toestel en controleer alle stops.',
            'Route link copied. Open it on a supported device and check every stop.',
          ),
        );
        return;
      }
      // A new batch is saved BEFORE leaving the app, so a process restart
      // cannot make the completion button refer to the next batch.
      if (trackBatch) {
        final ids = targets
            .where((s) => !s.isHub)
            .map((s) => s.number)
            .toList();
        await RoutePreferences.setLaunchedIds(ids);
        savedBatch = true;
        if (!mounted) return;
        _update(() => _launchedIds = ids);
      }
      await MapsService.open(
        targets,
        provider: _provider,
        useCoordinates: _useCoordinates,
      );
      _notice(
        _t(
          'Controleer in ${_provider.label} alle ${targets.length} stops en hun volgorde.',
          'Check all ${targets.length} stops and their order in ${_provider.label}.',
        ),
      );
    } catch (_) {
      if (savedBatch) {
        try {
          await RoutePreferences.setLaunchedIds(previousIds);
        } catch (_) {
          /* report launch error below */
        }
        if (mounted) _update(() => _launchedIds = previousIds);
      }
      if (url == null) {
        _notice(
          _t(
            'Controleer adressen op | of kies minder stops voor een kortere link.',
            'Check for | in the addresses or choose fewer stops to shorten the link.',
          ),
        );
      } else {
        _notice(
          _t(
            '${_provider.label} kon niet worden geopend. Gebruik eventueel ‘Kopieer link’.',
            'Could not open ${_provider.label}. Try Copy link.',
          ),
        );
      }
    } finally {
      if (mounted) _update(() => _loading = false);
    }
  }

  Future<void> _completeGroup() async {
    final group = _activeGroup;
    if (_busy || group.isEmpty) return;
    final ok = await _ask(
      _t('Geopende groep afgeleverd?', 'Complete the active group?'),
      _t(
        'Markeer alleen deze nog openstaande stops als afgeleverd: ${group.map((s) => s.number).join(', ')}. Bevestig dit uitsluitend na de bezorging.',
        'Mark only these remaining stops as delivered after completing the deliveries. Stops ${group.map((s) => s.number).join(', ')}.',
      ),
      confirm: _t('Ja, afgeleverd', 'Mark delivered'),
    );
    if (!ok || !mounted) return;
    await _saveProgress(RouteProgress.complete(_stops, _launchedIds));
  }

  Future<void> _saveProgress(List<DeliveryStop> changed) async {
    if (!mounted || _busy) return;
    _update(() => _loading = true);
    try {
      await _storage.replace(changed);
      if (mounted) _update(() => _stops = changed);
      await RoutePreferences.setLaunchedIds([]);
      if (mounted) _update(() => _launchedIds = []);
    } catch (_) {
      _notice(
        _t('Voortgang kon niet worden opgeslagen.', 'Could not save progress.'),
      );
    } finally {
      if (mounted) _update(() => _loading = false);
    }
  }

  Future<void> _clearActiveGroup() async {
    if (!await _ask(
      _t('Nieuwe groep samenstellen?', 'Create a new group?'),
      _t(
        'De geopende groep wordt vergeten. Afgevinkte stops blijven bewaard.',
        'This will close the active group and keep completed deliveries.',
      ),
      confirm: _t('Nieuwe groep', 'New group'),
    )) {
      return;
    }
    try {
      await RoutePreferences.setLaunchedIds([]);
      if (mounted) _update(() => _launchedIds = []);
    } catch (_) {
      _notice(
        _t('Groep kon niet worden gewist.', 'Could not clear the group.'),
      );
    }
  }

  Future<void> _resumeFrom() async {
    final choices = _deliveries;
    if (choices.isEmpty) {
      _notice(
        _t(
          'Geen bezorgstops om te hervatten.',
          'There are no deliveries to resume.',
        ),
      );
      return;
    }
    final selected = await showSettledDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(
          _t(
            'Hervat vanaf welke stop?',
            'Which stop do you want to resume from?',
          ),
        ),
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _t(
                'De gekozen stop en alle latere bezorgingen gaan weer open.',
                'The selected stop and all later deliveries will reopen.',
              ),
            ),
          ),
          SizedBox(
            height: 360,
            width: 450,
            child: ListView(
              children: choices
                  .map(
                    (s) => ListTile(
                      title: Text('${s.number}. ${s.displayAddress}'),
                      onTap: () => Navigator.pop(ctx, s.number),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    if (!await _ask(
      _t('Hervatten vanaf stop $selected?', 'Resume from stop $selected?'),
      _t(
        'Stop $selected en alle volgende bezorgingen gaan weer open, ook overgeslagen stops. Eerdere stops worden afgeleverd, behalve eerder overgeslagen stops. De actieve groep vervalt.',
        'Stop $selected and all later deliveries will reopen, including skipped stops. Earlier stops will be marked delivered unless they were skipped. The active group will close.',
      ),
      confirm: _t('Bevestig voortgang', 'Confirm progress'),
    )) {
      return;
    }
    await _saveProgress(RouteProgress.resume(_stops, selected));
  }

  Future<void> _resetProgress() async {
    if (!await _ask(
      _t('Voortgang wissen?', 'Reset progress?'),
      _t(
        'Alle afleverstatussen gaan terug naar Openstaand. Adresvalidaties blijven behouden.',
        'All deliveries will be marked pending. Address checks will be kept.',
      ),
      confirm: _t('Reset voortgang', 'Reset progress'),
    )) {
      return;
    }
    await _saveProgress(
      _stops.map((s) => s.copyWith(state: StopState.open)).toList(),
    );
  }
}
