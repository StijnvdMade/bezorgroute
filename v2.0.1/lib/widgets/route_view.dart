part of '../route_home.dart';

extension _RouteView on _RouteHomeState {
  Widget _view() {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'BezorgRoute',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Instellingen',
            onPressed: _busy ? null : _showSettings,
            icon: const Icon(Icons.tune),
          ),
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
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'export',
                child: Text('Routelijst kopiëren'),
              ),
              PopupMenuItem(
                value: 'backup',
                child: Text('Kopie met voortgang maken'),
              ),
              PopupMenuItem(value: 'resume', child: Text('Hervat vanaf stop…')),
              PopupMenuItem(
                value: 'add',
                child: Text('Stop handmatig toevoegen'),
              ),
              PopupMenuItem(value: 'reset', child: Text('Voortgang resetten')),
              PopupMenuItem(
                value: 'photos',
                child: Text('Tijdelijke foto’s wissen'),
              ),
              PopupMenuItem(value: 'clear', child: Text('Route wissen')),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton.tonalIcon(
            onPressed: _busy ? null : _openImportMenu,
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Importeer lijst'),
          ),
        ),
      ),
      body: _loadFailed
          ? Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Opgeslagen route kon niet worden geladen.'),
                    FilledButton(
                      onPressed: _load,
                      child: const Text('Opnieuw proberen'),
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
                      _busyMessage.isEmpty ? 'Even laden…' : _busyMessage,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView(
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
                                ? 'Adrescontrole: $_verifiedProgress / $_verificationTotal'
                                : _busyMessage.isNotEmpty
                                ? _busyMessage
                                : 'Bezig…',
                          ),
                          if (_verifying)
                            TextButton.icon(
                              onPressed: () => _cancelVerification = true,
                              icon: const Icon(Icons.stop_circle_outlined),
                              label: const Text('Stop na huidig adres'),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (_stops.isEmpty)
                  _emptyCard()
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
                            'Bezorgstops',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Controleer adressen',
                          onPressed: _busy ? null : _verifyAll,
                          icon: const Icon(Icons.verified_user_outlined),
                        ),
                      ],
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    title: const Text('Alleen openstaande stops'),
                    value: _onlyOpen,
                    onChanged: (v) => _changeFilter(v),
                  ),
                  ...(_onlyOpen
                          ? _stops.where((s) => s.state == StopState.open)
                          : _stops)
                      .map(_stopTile),
                  const SizedBox(height: 14),
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'Veiligheid: bedien de app alleen wanneer je geparkeerd staat. '
                      'Controleer ook in je navigatie-app of alle stops en postcodes overeenkomen. '
                      'Afvinken gebeurt niet automatisch.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _stopTile(DeliveryStop s) => StopTile(
    s,
    key: ValueKey(s.number),
    busy: _busy,
    onAction: (action) {
      if (_busy) return;
      switch (action) {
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
          _launch([s]);
          break;
        case 'delete':
          _deleteStop(s);
          break;
      }
    },
  );
}
