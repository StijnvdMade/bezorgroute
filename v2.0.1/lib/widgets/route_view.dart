part of '../route_home.dart';

extension _RouteView on _RouteHomeState {
  Widget _view() {
    final trip = _tab == 1;
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy) _selectTab(0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(switch (_tab) {
            1 => _t('Mijn rit', 'My route'),
            2 => _t('Instellingen', 'Settings'),
            _ => 'BezorgRoute',
          }, style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (_tab != 2)
              IconButton(
                tooltip: _t('Adres toevoegen', 'Add address'),
                onPressed: _busy ? null : _addStop,
                icon: const Icon(Icons.add_location_alt_outlined),
              ),
            if (!trip)
              IconButton(
                tooltip: _t('Korte handleiding', 'Quick tutorial'),
                onPressed: _busy ? null : _tutorial,
                icon: const Icon(Icons.help_outline),
              ),
            if (trip)
              IconButton(
                tooltip: _t('Importeer lijst', 'Import list'),
                onPressed: _busy ? null : _openImportMenu,
                icon: const Icon(Icons.playlist_add),
              ),
            if (trip && _stops.isNotEmpty)
              PopupMenuButton<String>(
                enabled: !_busy,
                onSelected: (value) {
                  if (value == 'backup') _exportText(backup: true);
                  if (value == 'export') _exportText();
                  if (value == 'resume') _resumeFrom();
                  if (value == 'reset') _resetProgress();
                  if (value == 'add') _addStop();
                  if (value == 'photos') _clearPhotos();
                  if (value == 'clear') _clearRoute();
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'export',
                    child: Text(_t('Routelijst kopiëren', 'Copy route list')),
                  ),
                  PopupMenuItem(
                    value: 'backup',
                    child: Text(
                      _t(
                        'Kopie met voortgang maken',
                        'Copy route with progress',
                      ),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'resume',
                    child: Text(_t('Hervat vanaf stop…', 'Resume from stop…')),
                  ),
                  PopupMenuItem(
                    value: 'add',
                    child: Text(
                      _t('Stop handmatig toevoegen', 'Add stop manually'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'reset',
                    child: Text(_t('Voortgang resetten', 'Reset progress')),
                  ),
                  PopupMenuItem(
                    value: 'photos',
                    child: Text(
                      _t('Tijdelijke foto’s wissen', 'Delete temporary photos'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'clear',
                    child: Text(_t('Route wissen', 'Delete route')),
                  ),
                ],
              ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _busy ? null : _selectTab,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: _t('Start', 'Home'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.route_outlined),
              selectedIcon: const Icon(Icons.route),
              label: _t('Rit', 'Route'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: _t('Instellingen', 'Settings'),
            ),
          ],
        ),
        body: _loadFailed
            ? Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _t(
                          'Opgeslagen route kon niet worden geladen.',
                          'Could not load the saved route.',
                        ),
                      ),
                      FilledButton(
                        onPressed: _load,
                        child: Text(_t('Opnieuw proberen', 'Try again')),
                      ),
                    ],
                  ),
                ),
              )
            : _loading && _stops.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(
                        _busyMessage.isEmpty
                            ? _t('Even laden…', 'Loading…')
                            : _busyMessage,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            : SafeArea(
                top: false,
                bottom: false,
                child: ListView(
                  key: ValueKey((_tab, _stops.isEmpty)),
                  padding: EdgeInsets.symmetric(
                    horizontal: math.max(
                      12.0,
                      (MediaQuery.sizeOf(context).width - 720) / 2,
                    ),
                    vertical: 8,
                  ),
                  children: [
                    if (_loading || _verifying)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LinearProgressIndicator(
                                value: _verifying && _verificationTotal > 0
                                    ? _verifiedProgress / _verificationTotal
                                    : null,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _verifying
                                    ? _t(
                                        'Adrescontrole: $_verifiedProgress / $_verificationTotal',
                                        'Checking addresses · $_verifiedProgress / $_verificationTotal',
                                      )
                                    : _busyMessage.isNotEmpty
                                    ? _busyMessage
                                    : _t('Bezig…', 'Working…'),
                              ),
                              if (_verifying)
                                TextButton.icon(
                                  onPressed: () => _cancelVerification = true,
                                  icon: const Icon(Icons.stop_circle_outlined),
                                  label: Text(
                                    _t(
                                      'Stop na huidig adres',
                                      'Stop after this address',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (_tab == 0) UpdateNotice(controller: _updates),
                    if (_tab == 2)
                      SettingsPage(
                        updates: _updates,
                        provider: _provider.label,
                        groupSize: _batchSize,
                        useCoordinates: _useCoordinates,
                        onEdit: _showSettings,
                        onLanguage: _changeLanguage,
                        onTutorial: _tutorial,
                      )
                    else if (!trip || _stops.isEmpty)
                      IgnorePointer(
                        ignoring: _busy,
                        child: StartPage(
                          hasRoute: _stops.isNotEmpty,
                          delivered: _delivered,
                          total: _deliveries.length,
                          nextStop: _remaining.firstOrNull?.number,
                          onContinue: () => _selectTab(1),
                          onPaste: _pasteText,
                          onAdd: _addStop,
                          onImport: _openImportMenu,
                          onTutorial: _tutorial,
                        ),
                      )
                    else ...[
                      _summaryCard(),
                      _nextRouteCard(),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _t('Bezorgstops', 'Delivery stops'),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            IconButton(
                              tooltip: _t(
                                'Controleer adressen',
                                'Check addresses',
                              ),
                              onPressed: _busy ? null : _verifyAll,
                              icon: const Icon(Icons.verified_user_outlined),
                            ),
                          ],
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                        ),
                        title: Text(
                          _t('Alleen openstaande stops', 'Pending stops only'),
                        ),
                        value: _onlyOpen,
                        onChanged: (v) => _changeFilter(v),
                      ),
                      ...(_onlyOpen
                              ? _stops.where((s) => s.state == StopState.open)
                              : _stops)
                          .map(_stopTile),
                      const SizedBox(height: 14),
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Text(
                          _t(
                            'Veiligheid: bedien de app alleen wanneer je geparkeerd staat. '
                                'Controleer ook in je navigatie-app of alle stops en postcodes overeenkomen. '
                                'Afvinken gebeurt niet automatisch.',
                            'Only use this app while parked. Verify all stops and postcodes in your navigation app. Mark deliveries manually.',
                          ),
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _stopTile(DeliveryStop s) => StopTile(
    s,
    key: ValueKey(s.number),
    busy: _busy,
    hubDestination: s.isHub && _stops.last.number == s.number
        ? _returnHub
        : null,
    onAction: (action) {
      if (_busy) return;
      switch (action) {
        case 'hubSettings':
          _showSettings();
          break;
        case 'edit':
          _editStop(s);
          break;
        case 'check':
          _verifyOne(s);
          break;
        case 'manual':
          _manualApprove(s);
          break;
        case 'deliver':
          _updateStatus(s, StopState.delivered);
          break;
        case 'skip':
          _updateStatus(s, StopState.skipped);
          break;
        case 'open':
          _updateStatus(s, StopState.open);
          break;
        case 'navigate':
          _launch([
            s.isHub && s.number == _stops.last.number ? _returnHub ?? s : s,
          ]);
          break;
        case 'delete':
          _deleteStop(s);
          break;
      }
    },
  );
}
