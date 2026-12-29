part of '../route_home.dart';

extension _AddressActions on _RouteHomeState {
  Future<void> _verifyAll({List<DeliveryStop>? imported}) async {
    if (_busy) return;
    final candidates =
        (imported == null ? _remaining : RouteBatch.openStops(imported))
            .where((s) => !s.isReady && !s.scanConflict)
            .toList();
    if (candidates.isEmpty) {
      if (imported != null) {
        _notice(
          _t(
            'Route opgeslagen. Geen nieuwe adressen voor PDOK.',
            'Route saved. No new addresses to check with PDOK.',
          ),
        );
        return;
      }
      _notice(
        _needReview > 0
            ? _t(
                'Corrigeer eerst de gemarkeerde scanregels.',
                'Correct the flagged scan rows first.',
              )
            : _t(
                'Alle openstaande bezorgadressen zijn al gecontroleerd.',
                'All pending delivery addresses have already been checked.',
              ),
      );
      return;
    }
    // The import review already displayed the online lookup switch.
    if (imported == null &&
        !await _ask(
          _t('Adressen controleren via PDOK?', 'Check addresses with PDOK?'),
          _t(
            'Voor ${candidates.length} stops worden postcode en huisnummer via internet opgevraagd. Foto’s en notities blijven op dit toestel.',
            'Postcodes and house numbers for ${candidates.length} stops will be sent to PDOK online. Photos and notes stay on this device.',
          ),
          confirm: _t('Controleren', 'Check'),
        )) {
      return;
    }
    if (!mounted) return;
    _update(() {
      _verifying = true;
      _cancelVerification = false;
      _verifiedProgress = 0;
      _verificationTotal = candidates.length;
    });
    var exact = 0;
    try {
      for (final stop in candidates) {
        if (_cancelVerification || !mounted) break;
        final checked = await _validator.check(stop);
        if (!mounted) return;
        if (!await _setStop(checked) || !mounted) return;
        if (checked.check == AddressCheck.verified) exact++;
        _update(() => _verifiedProgress++);
        if (checked.check == AddressCheck.offline) {
          _notice(
            _t(
              'PDOK niet bereikbaar bij stop ${stop.number}. Probeer later opnieuw. Eerdere resultaten zijn bewaard.',
              'PDOK was unavailable at stop ${stop.number}. Try again later. Earlier results have been saved.',
            ),
          );
          return;
        }
      }
    } finally {
      if (mounted) _update(() => _verifying = false);
    }
    if (mounted) {
      _notice(
        _verifiedProgress < _verificationTotal
            ? _t(
                'Controle gestopt na $_verifiedProgress van $_verificationTotal adressen. Resultaten zijn bewaard.',
                'Stopped after $_verifiedProgress of $_verificationTotal addresses. Results have been saved.',
              )
            : _t(
                'PDOK heeft $exact van $_verifiedProgress adressen exact bevestigd.',
                'PDOK confirmed $exact of $_verifiedProgress addresses exactly.',
              ),
      );
    }
  }

  Future<void> _verifyOne(DeliveryStop s) async {
    if (s.scanConflict) {
      _notice(
        _t(
          'Corrigeer deze stop eerst handmatig: twee OCR-pogingen spraken elkaar tegen.',
          'Edit this stop first. The two scans gave different results.',
        ),
      );
      return;
    }
    _update(() => _loading = true);
    try {
      final result = await _validator.check(s);
      if (await _setStop(result)) _notice(checkText(_language, result));
    } finally {
      if (mounted) _update(() => _loading = false);
    }
  }

  Future<void> _editStop(DeliveryStop stop) async {
    final edited = await editStopDialog(context, stop);
    if (edited != null && mounted) await _saveEdited(edited);
  }

  Future<void> _saveEdited(DeliveryStop stop) async {
    if (_busy) return;
    _update(() => _loading = true);
    try {
      if (_launchedIds.contains(stop.number)) {
        await RoutePreferences.setLaunchedIds([]);
        if (mounted) _update(() => _launchedIds = []);
      }
      if (await _setStop(stop) && mounted) _update(() => _tab = 1);
    } catch (_) {
      _notice(
        _t(
          'Wijziging niet opgeslagen. Probeer opnieuw.',
          'Could not save the change. Try again.',
        ),
      );
    } finally {
      if (mounted) _update(() => _loading = false);
    }
  }

  Future<void> _manualApprove(DeliveryStop s) async {
    if (_busy) return;
    if (!s.canConfirm) {
      _notice(
        _t(
          'Corrigeer eerst de scanregel of vul het volledige adres in.',
          'Correct the scanned row or complete the address first.',
        ),
      );
      return;
    }
    final ok = await _ask(
      _t(
        'Adres van stop ${s.number} bevestigen?',
        'Confirm the address for stop ${s.number}?',
      ),
      _t(
        '${s.displayAddress}\n\nVergelijk dit adres met je papieren lijst. BezorgRoute stuurt het adres zoals het hier staat naar ${_provider.label}.\n\nControleer vóór vertrek of de kaart de juiste straat, het huisnummer, de toevoeging en de plaats toont. Maps kan een andere bestemming kiezen.',
        '${s.displayAddress}\n\nCompare this address with your paper list. BezorgRoute will send it to ${_provider.label} as shown.\n\nBefore leaving, check the street, house number, suffix and town on the map. Maps may select a different destination.',
      ),
      confirm: _t('Adres klopt', 'Address is correct'),
    );
    if (!ok || !mounted) return;
    _update(() => _loading = true);
    try {
      await _setStop(
        s.copyWith(
          check: AddressCheck.manuallyConfirmed,
          checkMessage: 'Handmatig gecontroleerd door gebruiker.',
          clearCoordinates: true,
        ),
      );
    } finally {
      if (mounted) _update(() => _loading = false);
    }
  }

  Future<void> _addStop() async {
    final number = await showSettledDialog<int>(
      context: context,
      builder: (_) => ModalForm<int>(
        initialValues: [
          (_stops.isEmpty ? 1 : _stops.last.number + 1).toString(),
        ],
        builder: (ctx, fields, close) => AlertDialog(
          title: Text(_t('Stop toevoegen', 'Add a stop')),
          content: TextField(
            controller: fields.single,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: _t('Stopnummer', 'Stop number'),
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => close(null),
              child: Text(_t('Annuleren', 'Cancel')),
            ),
            FilledButton(
              onPressed: () =>
                  close(int.tryParse(fields.single.text.trim()) ?? 0),
              child: Text(_t('Verder', 'Next')),
            ),
          ],
        ),
      ),
    );
    if (number == null || !mounted) return;
    if (number < 1 || number > 250 || _stops.any((s) => s.number == number)) {
      _notice(
        _t(
          'Stopnummer is ongeldig of bestaat al.',
          'Invalid or duplicate stop number.',
        ),
      );
      return;
    }
    final edited = await editStopDialog(
      context,
      DeliveryStop(
        number: number,
        street: '',
        house: '',
        postcode: '',
        city: '',
        checkMessage: 'Handmatig ingevoerd; controleer via PDOK.',
      ),
    );
    if (edited != null && mounted) await _saveEdited(edited);
  }

  Future<void> _deleteStop(DeliveryStop s) async {
    if (!await _ask(
      _t('Stop ${s.number} verwijderen?', 'Delete stop ${s.number}?'),
      _t(
        'Deze stop verdwijnt volledig uit de lijst. Dit kun je niet ongedaan maken.',
        'This will permanently remove the stop from the list.',
      ),
      confirm: _t('Verwijderen', 'Delete'),
    )) {
      return;
    }
    try {
      final ids = _launchedIds.where((id) => id != s.number).toList();
      await RoutePreferences.setLaunchedIds(ids);
      await _storage.delete(s.number);
      if (mounted) {
        _update(() {
          _stops.removeWhere((x) => x.number == s.number);
          _launchedIds = ids;
        });
      }
    } catch (_) {
      _notice(_t('Verwijderen mislukt.', 'Could not delete the stop.'));
    }
  }
}
