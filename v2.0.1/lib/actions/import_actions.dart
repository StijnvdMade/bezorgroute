part of '../route_home.dart';

extension _ImportActions on _RouteHomeState {
  Future<void> _exportText({bool backup = false}) async {
    if (_stops.isEmpty) {
      _notice(
        _t('Nog geen route om te kopiëren.', 'There is no route to copy yet.'),
      );
      return;
    }
    final message = backup
        ? _t(
            'De kopie bevat ook originele regels en voortgang.',
            'This copy includes the original lines and your progress.',
          )
        : _t(
            'Afleverstatussen worden niet meegekopieerd.',
            'Delivery statuses will be left out.',
          );
    if (!await _ask(
      _t('Routelijst kopiëren?', 'Copy route?'),
      _t(
        'Alle adressen en notities gaan naar het systeemklembord. Andere apps kunnen ze lezen. $message',
        'All addresses and notes will go to the system clipboard. Other apps may read them. $message',
      ),
      confirm: _t('Kopiëren', 'Copy'),
    )) {
      return;
    }
    try {
      await Clipboard.setData(
        ClipboardData(
          text: backup
              ? RouteBackup(_stops, _expectedStops, _expectedBoxes).encode()
              : _stops.map(MultiPageRoute.stopAsLine).join('\n'),
        ),
      );
      _notice(
        _t(
          'Routelijst gekopieerd. Wis het klembord na gebruik.',
          'Route copied. Clear your clipboard after use.',
        ),
      );
    } catch (_) {
      _notice(_t('Kopiëren is niet gelukt.', 'Could not copy the route.'));
    }
  }

  Future<void> _restore(String raw) async {
    final RouteBackup backup;
    try {
      backup = RouteBackup.decode(raw);
    } on FormatException {
      _notice(
        _t(
          'Ongeldige of onvolledige routekopie. De route is ongewijzigd.',
          'Invalid or incomplete backup. Your route is unchanged.',
        ),
      );
      return;
    }
    final done = backup.stops
        .where((s) => s.state == StopState.delivered)
        .length;
    if (!await _ask(
          _t('Routekopie herstellen?', 'Restore route backup?'),
          _t(
                '${backup.stops.length} regels, waarvan $done afgeleverd. De huidige route wordt vervangen.',
                '${backup.stops.length} rows, $done delivered. This will replace your current route.',
              ) +
              (_autoPdok
                  ? _t(
                      ' Na herstel gaan postcode en huisnummer van openstaande bezorgingen naar PDOK. Zet dit eventueel eerst uit in Route-instellingen.',
                      ' After restoring, postcodes and house numbers of pending deliveries will be sent to PDOK. You can turn this off in Route settings first.',
                    )
                  : _t(
                      ' Controleer de adressen opnieuw.',
                      ' Check the addresses again.',
                    )),
          confirm: _t('Herstellen', 'Restore'),
        ) ||
        !mounted) {
      return;
    }
    _update(() => _loading = true);
    try {
      await RoutePreferences.setLaunchedIds([]);
      await _storage.replace(backup.stops);
      if (!mounted) return;
      _update(() {
        _launchedIds = [];
        _stops = backup.stops;
        _resumePdok = false;
        _tab = 1;
        _expectedStops = backup.expectedStops;
        _expectedBoxes = backup.expectedBoxes;
        _onlyOpen = true;
      });
      await RoutePreferences.setExpectedTotals(
        backup.expectedStops,
        backup.expectedBoxes,
      );
    } catch (_) {
      _notice(
        _t(
          'Herstellen niet volledig gelukt. Controleer de route en totalen.',
          'Restore incomplete. Check your route and totals.',
        ),
      );
      return;
    } finally {
      if (mounted) _update(() => _loading = false);
    }
    if (mounted && _autoPdok) await _verifyAll(imported: backup.stops);
  }

  Future<void> _pasteText({bool append = false}) async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    String? error;
    final raw = await showSettledDialog<String>(
      context: context,
      builder: (_) => ModalForm<String>(
        initialValues: const [''],
        builder: (_, fields, close) => StatefulBuilder(
          builder: (ctx, refresh) => AlertDialog(
            title: Text(
              _t('Routelijst als tekst plakken', 'Paste your route list'),
            ),
            scrollable: true,
            content: SizedBox(
              width: 540,
              child: TextField(
                controller: fields.single,
                maxLines: 8,
                minLines: 4,
                onChanged: (_) {
                  if (error != null) refresh(() => error = null);
                },
                decoration: InputDecoration(
                  errorText: error,
                  errorMaxLines: 3,
                  hintText: ImportPrompt.sample,
                  helperText: _t(
                    'Eén stop per regel. Plak het codeblok of een routekopie.',
                    'One stop per line. Paste a code block or route backup.',
                  ),
                  helperMaxLines: 3,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => close(null),
                child: Text(_t('Annuleren', 'Cancel')),
              ),
              TextButton.icon(
                icon: const Icon(Icons.content_paste, size: 18),
                label: Text(_t('Plakken', 'Paste')),
                onPressed: () async {
                  try {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (!ctx.mounted || ModalRoute.of(ctx)?.isCurrent != true) {
                      return;
                    }
                    if (data?.text?.trim().isNotEmpty == true) {
                      fields.single.text = data!.text!;
                      refresh(() => error = null);
                      return;
                    }
                  } catch (_) {
                    // Android may deny clipboard access. Manual paste still works.
                  }
                  if (ctx.mounted) {
                    refresh(
                      () => error = _t(
                        'Kopieer eerst de lijst of plak in het tekstvak.',
                        'Copy the list first or paste directly in the text field.',
                      ),
                    );
                  }
                },
              ),
              FilledButton(
                onPressed: () {
                  if (fields.single.text.trim().isEmpty) {
                    refresh(
                      () => error = _t(
                        'Plak eerst je lijst.',
                        'Paste your list first.',
                      ),
                    );
                    return;
                  }
                  close(fields.single.text);
                },
                child: Text(_t('Herkennen', 'Read list')),
              ),
            ],
          ),
        ),
      ),
    );
    if (raw != null && raw.trim().isNotEmpty && mounted) {
      if (raw.trim().startsWith('BezorgRoute/')) {
        if (append) {
          _notice(
            _t(
              'Gebruik Tekst plakken om een routekopie terug te zetten.',
              'Use Paste text to restore a route backup.',
            ),
          );
          return;
        }
        await _restore(raw.trim());
        return;
      }
      final page = RouteParser.parse(ImportPrompt.unwrap(raw));
      if (append) {
        final merged = MultiPageRoute.merge([page], existing: _stops);
        if (merged.hasConflicts || page.skippedLines || page.duplicates) {
          _notice(
            _t(
              'Controleer overgeslagen regels of conflicten bij nummers ${merged.conflictingStops.join(', ')}. Je route is ongewijzigd.',
              'Check skipped rows and conflicting numbers ${merged.conflictingStops.join(', ')}. Your route is unchanged.',
            ),
          );
          return;
        }
        await _showImportPreview(merged.report, append: true);
      } else {
        await _showImportPreview(page);
      }
    }
  }

  Future<void> _showImportPreview(
    ParseReport report, {
    int pageCount = 0,
    bool append = false,
  }) async {
    if (!mounted) return;
    late final List<DeliveryStop> imported;
    try {
      final reviewed = await reviewImport(
        context,
        report,
        autoPdok: _autoPdok,
        includeHub: _includeHub,
        hubAddress: _hubAddress,
        pageCount: pageCount,
        existing: append ? _stops.map((s) => s.number).toSet() : const {},
        expectedStops: append ? _expectedStops : null,
        expectedBoxes: append ? _expectedBoxes : null,
      );
      if (reviewed == null || !mounted) return;
      final (current, expectedStops, expectedBoxes, autoPdok, includeHub) =
          reviewed;
      if (append) {
        final existingNumbers = _stops.map((s) => s.number).toSet();
        imported = current.stops
            .where((s) => !existingNumbers.contains(s.number))
            .toList();
        if (imported.isEmpty) {
          _notice(
            _t(
              'Geen nieuwe stopnummers gevonden. De huidige route is ongewijzigd.',
              'No new stop numbers found. Your current route is unchanged.',
            ),
          );
          return;
        }
        if (!await _ask(
          _t('Route aanvullen?', 'Add to route?'),
          _t(
            '${imported.length} nieuwe stops toevoegen? De bestaande bezorgingen, '
                'afgevinkte voortgang en adresvalidaties blijven behouden.',
            'Add ${imported.length} new stops? Your existing deliveries, progress and address checks will be kept.',
          ),
          confirm: _t('Voeg stops toe', 'Add stops'),
        )) {
          return;
        }
      } else {
        if (_stops.isNotEmpty &&
            !await _ask(
              _t('Bestaande route vervangen?', 'Replace current route?'),
              _t(
                'Alle huidige stops én afgevinkte voortgang worden vervangen door deze nieuwe lijst.',
                'The new list will replace all current stops and delivery progress.',
              ),
              confirm: _t('Vervang route', 'Replace route'),
            )) {
          return;
        }
        imported = current.stops;
      }
      if (!mounted) return;
      _update(() => _loading = true);
      await RoutePreferences.setLaunchedIds([]);
      if (append) {
        await _storage.insertNewStops(imported);
      } else {
        await _storage.replace(imported);
      }
      if (!mounted) return;
      _update(() {
        _stops = [if (append) ..._stops, ...imported]
          ..sort((a, b) => a.number.compareTo(b.number));
        _launchedIds = [];
        if (!append) _onlyOpen = true;
        _expectedStops = expectedStops;
        _expectedBoxes = expectedBoxes;
        _tab = 1;
        _autoPdok = autoPdok;
        _resumePdok = false;
        _includeHub = includeHub;
      });
      await RoutePreferences.setAutoPdok(autoPdok);
      await RoutePreferences.setIncludeHub(includeHub);
      await RoutePreferences.setExpectedTotals(expectedStops, expectedBoxes);
    } catch (_) {
      _notice(
        _t(
          'Route kon niet volledig worden opgeslagen. Controleer de huidige lijst.',
          'Could not save the full route. Check the current list.',
        ),
      );
      return;
    } finally {
      if (mounted) _update(() => _loading = false);
    }
    if (!mounted) return;
    if (_autoPdok) {
      await _verifyAll(imported: imported);
    } else {
      _notice(
        _t(
          'Route opgeslagen. Controleer de adressen vóór vertrek.',
          'Route saved. Check the addresses before leaving.',
        ),
      );
    }
  }

  Future<void> _openImportMenu() async {
    final choice = await showSettledBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.text_snippet_outlined),
                title: Text(
                  _t('Routelijst als tekst plakken', 'Paste your route list'),
                ),
                subtitle: Text(
                  _t(
                    'Plak het codeblok uit ChatGPT',
                    'Paste the code block from ChatGPT',
                  ),
                ),
                onTap: () => Navigator.pop(ctx, 3),
              ),
              if (_stops.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.playlist_add),
                  title: Text(_t('Aanvullen met tekst', 'Add stops from text')),
                  subtitle: Text(
                    _t(
                      'Alleen nieuwe nummers toevoegen',
                      'Add new numbers only',
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, 4),
                ),
              ListTile(
                leading: const Icon(Icons.document_scanner_outlined),
                title: Text(_t('Nieuwe route scannen', 'Scan new route')),
                subtitle: Text(
                  _t(
                    'Voor-/achterkant; voor nauwkeurigheid ook halve pagina’s',
                    'Scan both sides or use overlapping photos',
                  ),
                ),
                onTap: () => Navigator.pop(ctx, 1),
              ),
              if (_stops.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.post_add_outlined),
                  title: Text(_t('Extra pagina toevoegen', 'Add another page')),
                  subtitle: Text(
                    _t(
                      'Extra scan of afgesneden achterkant; voortgang blijft',
                      'Add an extra scan and keep your progress',
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, 2),
                ),
              ListTile(
                leading: const Icon(Icons.add_location_alt_outlined),
                title: Text(_t('Losse stop toevoegen', 'Add a single stop')),
                onTap: () => Navigator.pop(ctx, 5),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 1) await _scanPages(append: false);
    if (choice == 2) await _scanPages(append: true);
    if (choice == 3) await _pasteText();
    if (choice == 4) await _pasteText(append: true);
    if (choice == 5) await _addStop();
  }
}
