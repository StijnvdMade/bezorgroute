import 'dart:math' as math;
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'models/stop.dart';
import 'widgets/route_settings.dart';
import 'widgets/scan_sheet.dart';
import 'widgets/stop_tile.dart';
import 'services/address_validator.dart';
import 'services/maps_service.dart';
import 'services/multi_page_route.dart';
import 'services/photo_ocr.dart';
import 'services/scan_cache.dart';
import 'services/route_recognizer.dart';
import 'services/route_batch.dart';
import 'services/route_backup.dart';
import 'services/route_parser.dart';
import 'services/route_storage.dart';
import 'widgets/edit_stop_dialog.dart';
import 'widgets/import_review.dart';
import 'widgets/modal_lifecycle.dart';

part 'widgets/route_cards.dart';
part 'widgets/route_view.dart';

class RouteHome extends StatefulWidget {
  const RouteHome({super.key, this.recognizer, this.storage, this.validator});
  final RouteStorage? storage;
  final RouteRecognizer? recognizer;
  final AddressValidator? validator;
  @override
  State<RouteHome> createState() => _RouteHomeState();
}

class _RouteHomeState extends State<RouteHome> {
  late final _storage = widget.storage ?? RouteStorage();
  final _ocr = PhotoOcr();
  late final RouteRecognizer _recognizer = widget.recognizer ?? _ocr;
  late final _validator = widget.validator ?? AddressValidator();
  List<DeliveryStop> _stops = [];
  bool _loading = true;
  bool _loadFailed = false;
  bool _verifying = false;
  bool _cancelVerification = false;
  int _verifiedProgress = 0;
  int _verificationTotal = 0;
  String _busyMessage = '';
  int _batchSize = 10;
  MapsProvider _provider = MapsProvider.google;
  List<int> _launchedIds = [];
  bool _onlyOpen = true;
  bool get _busy => _loading || _verifying || _loadFailed;
  bool _useCoordinates = true;
  bool _includeHub = false;
  int? _expectedStops;
  int? _expectedBoxes;

  List<DeliveryStop> get _deliveries => _stops.where((s) => !s.isHub).toList();
  List<DeliveryStop> get _remaining => RouteBatch.openStops(_stops);
  List<DeliveryStop> get _activeGroup =>
      RouteBatch.active(_stops, _launchedIds);
  List<DeliveryStop> get _nextGroup =>
      RouteBatch.next(_stops, _launchedIds, _batchSize);
  int get _delivered =>
      _deliveries.where((s) => s.state == StopState.delivered).length;
  int get _skipped =>
      _deliveries.where((s) => s.state == StopState.skipped).length;
  int get _boxTotal =>
      _deliveries.fold<int>(0, (sum, s) => sum + (s.boxes ?? 0));
  int get _missingBoxes => _deliveries.where((s) => s.boxes == null).length;
  int get _needReview => _remaining.where((s) => !s.isReady).length;
  bool get _totalsMismatch =>
      ParseReport(_stops, const [], '').missingNumbers.isNotEmpty ||
      _missingBoxes > 0 ||
      (_expectedStops != null && _expectedStops != _deliveries.length) ||
      (_expectedBoxes != null &&
          (_expectedBoxes != _boxTotal || _missingBoxes > 0));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loadFailed) {
      setState(() {
        _loading = true;
        _loadFailed = false;
      });
    }
    try {
      final loaded = await _storage.load();
      final provider = await RoutePreferences.provider();
      final batch = await RoutePreferences.batchSize(provider);
      final launched = await RoutePreferences.launchedIds();
      final coords = await RoutePreferences.navigateWithCoordinates();
      final hub = await RoutePreferences.includeHub();
      final expectedStops = await RoutePreferences.expectedStops();
      final expectedBoxes = await RoutePreferences.expectedBoxes();
      if (!mounted) return;
      setState(() {
        _stops = loaded;
        _batchSize = batch;
        _provider = provider;
        _launchedIds = launched;
        _useCoordinates = coords;
        _includeHub = hub;
        _expectedStops = expectedStops;
        _expectedBoxes = expectedBoxes;
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
      return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (mounted && Platform.isAndroid) {
      try {
        final photos = await _ocr.recoverPhotos();
        if (photos.isNotEmpty && mounted) {
          final append =
              _stops.isNotEmpty &&
              await _ask(
                'Scan hersteld',
                'Wil je deze foto’s aan de huidige route toevoegen? Annuleren opent de scan als nieuwe route; niets wordt automatisch vervangen.',
                confirm: 'Toevoegen',
              );
          if (mounted) await _scanPages(append: append, recovered: photos);
        }
      } catch (_) {
        _notice('Onderbroken fotoscan kon niet worden hersteld. Scan opnieuw.');
      }
    }
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 5)),
    );
  }

  Future<bool> _ask(
    String title,
    String body, {
    String confirm = 'Doorgaan',
  }) async {
    final result = await showSettledDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirm),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<bool> _setStop(DeliveryStop stop) async {
    try {
      await _storage.save(stop);
      if (!mounted) return false;
      setState(() {
        final idx = _stops.indexWhere((x) => x.number == stop.number);
        if (idx < 0) {
          _stops.add(stop);
        } else {
          _stops[idx] = stop;
        }
        _stops.sort((a, b) => a.number.compareTo(b.number));
      });
      return true;
    } catch (_) {
      _notice('Opslaan mislukt. Controleer de vrije opslagruimte.');
      return false;
    }
  }

  Future<void> _updateStatus(DeliveryStop s, StopState state) async {
    if (_busy) return;
    setState(() => _loading = true);
    try {
      await _setStop(s.copyWith(state: state));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Scan een volledige routelijst in één sessie, inclusief achterkant.
  /// De conceptpagina's blijven lokaal in geheugen tot de gebruiker het
  /// gecombineerde resultaat uitdrukkelijk importeert.
  Future<void> _scanPages({
    required bool append,
    List<XFile> recovered = const [],
  }) async {
    if (_loading || _verifying) return;
    final pages = <ParseReport>[];
    if (recovered.isNotEmpty) {
      setState(() {
        _loading = true;
        _busyMessage = 'Scan herstellen…';
      });
      try {
        for (final photo in recovered) {
          pages.add(await _recognizer.recognize(photo.path));
        }
      } catch (_) {
        _notice('Een herstelde foto kon niet worden gelezen.');
      } finally {
        await ScanCache.release(recovered);
        if (mounted) {
          setState(() {
            _loading = false;
            _busyMessage = '';
          });
        }
      }
    }
    while (mounted) {
      final combined = MultiPageRoute.merge(
        pages,
        existing: append ? _stops : const <DeliveryStop>[],
      );
      if (!mounted) return;
      final choice = await chooseScanAction(
        context,
        pages: pages,
        merged: combined,
        append: append,
      );
      if (!mounted || choice == null || choice == ScanChoice.cancel) return;
      if (choice == ScanChoice.removeLast) {
        if (pages.isNotEmpty) pages.removeLast();
        continue;
      }
      if (choice == ScanChoice.editLast) {
        if (pages.isNotEmpty) {
          final revised = await editOcrText(context, pages.last.rawText);
          if (revised != null && mounted) {
            pages[pages.length - 1] = RouteParser.revise(pages.last, revised);
          }
        }
        continue;
      }
      if (choice == ScanChoice.finish) {
        if (pages.isEmpty) {
          _notice('Voeg minimaal één foto toe.');
          continue;
        }
        if (pages.any((page) => page.stops.isEmpty)) {
          _notice(
            'Minstens één pagina heeft geen herkende stops. '
            'Verwijder die scan en probeer opnieuw.',
          );
          continue;
        }
        if (combined.hasConflicts) {
          _notice(
            'Er zijn dubbele stopnummers met verschillende adressen. '
            'Verwijder de foutieve pagina of scan opnieuw.',
          );
          continue;
        }
        if (combined.addedStops == 0) {
          _notice(
            'Geen nieuwe stops herkend. Scan de ontbrekende pagina opnieuw.',
          );
          continue;
        }
        await _showImportPreview(
          combined.report,
          pageCount: pages.length,
          append: append,
        );
        return;
      }

      final source = choice == ScanChoice.camera
          ? ImageSource.camera
          : ImageSource.gallery;
      List<XFile> photos = [];
      try {
        photos = await _ocr.pickPhotos(
          source,
          multiple: choice == ScanChoice.galleryMultiple,
        );
        if (photos.isEmpty) continue;
        if (pages.length + photos.length > 12) {
          _notice('Maximaal 12 foto’s per scanronde. Kies minder foto’s.');
          continue;
        }
        for (final photo in photos) {
          if (!mounted) return;
          setState(() {
            _loading = true;
            _busyMessage = 'Foto ${pages.length + 1}: adressen herkennen…';
          });
          try {
            final report = await _recognizer.recognize(photo.path);
            pages.add(report);
          } finally {
            if (mounted) {
              setState(() {
                _loading = false;
                _busyMessage = '';
              });
            }
          }
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _loading = false;
            _busyMessage = '';
          });
        }
        _notice('Scannen mislukt. De al gelezen pagina’s blijven beschikbaar.');
      } finally {
        await ScanCache.release(photos);
      }
    }
  }

  Future<void> _exportText({bool backup = false}) async {
    if (_stops.isEmpty) {
      _notice('Nog geen route om te kopiëren.');
      return;
    }
    final message = backup
        ? 'De kopie bevat ook originele regels en voortgang.'
        : 'Afleverstatussen worden niet meegekopieerd.';
    if (!await _ask(
      'Routelijst kopiëren?',
      'Alle adressen en notities gaan naar het systeemklembord. Andere apps kunnen ze lezen. $message',
      confirm: 'Kopiëren',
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
      _notice('Routelijst gekopieerd. Wis het klembord na gebruik.');
    } catch (_) {
      _notice('Kopiëren is niet gelukt.');
    }
  }

  Future<void> _restore(String raw) async {
    final RouteBackup backup;
    try {
      backup = RouteBackup.decode(raw);
    } on FormatException {
      _notice('Ongeldige of onvolledige routekopie. De route is ongewijzigd.');
      return;
    }
    final done = backup.stops
        .where((s) => s.state == StopState.delivered)
        .length;
    if (!await _ask(
          'Routekopie herstellen?',
          '${backup.stops.length} regels, waarvan $done afgeleverd. De huidige route wordt vervangen. Controleer de adressen opnieuw.',
          confirm: 'Herstellen',
        ) ||
        !mounted) {
      return;
    }
    setState(() => _loading = true);
    try {
      await RoutePreferences.setLaunchedIds([]);
      await _storage.replace(backup.stops);
      if (!mounted) return;
      setState(() {
        _launchedIds = [];
        _stops = backup.stops;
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
        'Herstellen niet volledig gelukt. Controleer de route en totalen.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pasteText({bool append = false}) async {
    final raw = await showSettledDialog<String>(
      context: context,
      builder: (_) => ModalForm<String>(
        initialValues: const [''],
        builder: (ctx, fields, close) => AlertDialog(
          title: const Text('Routelijst als tekst plakken'),
          scrollable: true,
          content: SizedBox(
            width: 540,
            child: TextField(
              controller: fields.single,
              maxLines: 8,
              minLines: 4,
              decoration: const InputDecoration(
                hintText:
                    '1 15:00 Vermeerstraat 21, 1816CK, Alkmaar 1\n2 15:04 ...',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => close(null),
              child: const Text('Annuleren'),
            ),
            FilledButton(
              onPressed: () => close(fields.single.text),
              child: const Text('Herkennen'),
            ),
          ],
        ),
      ),
    );
    if (raw != null && raw.trim().isNotEmpty && mounted) {
      if (raw.trim().startsWith('BezorgRoute/')) {
        if (append) {
          _notice('Gebruik Tekst plakken om een routekopie terug te zetten.');
          return;
        }
        await _restore(raw.trim());
        return;
      }
      final page = RouteParser.parse(raw);
      if (append) {
        final merged = MultiPageRoute.merge([page], existing: _stops);
        if (merged.hasConflicts || page.skippedLines || page.duplicates) {
          _notice(
            'Controleer overgeslagen regels of conflicten bij nummers ${merged.conflictingStops.join(', ')}. Je route is ongewijzigd.',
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
    try {
      final reviewed = await reviewImport(
        context,
        report,
        pageCount: pageCount,
        existing: append ? _stops.map((s) => s.number).toSet() : const {},
        expectedStops: append ? _expectedStops : null,
        expectedBoxes: append ? _expectedBoxes : null,
      );
      if (reviewed == null || !mounted) return;
      final (current, expectedStops, expectedBoxes) = reviewed;
      setState(() => _loading = true);
      if (append) {
        final existingNumbers = _stops.map((s) => s.number).toSet();
        final added = current.stops
            .where((s) => !existingNumbers.contains(s.number))
            .toList();
        if (added.isEmpty) {
          _notice(
            'Geen nieuwe stopnummers gevonden. De huidige route is ongewijzigd.',
          );
          return;
        }
        if (!await _ask(
          'Route aanvullen?',
          '${added.length} nieuwe stops toevoegen? De bestaande bezorgingen, '
              'afgevinkte voortgang en adresvalidaties blijven behouden.',
          confirm: 'Voeg stops toe',
        )) {
          return;
        }
        await RoutePreferences.setLaunchedIds([]);
        await _storage.insertNewStops(added);
        if (!mounted) return;
        setState(() {
          _launchedIds = [];
          _stops = [..._stops, ...added]
            ..sort((a, b) => a.number.compareTo(b.number));
          _expectedStops = expectedStops;
          _expectedBoxes = expectedBoxes;
        });
      } else {
        if (_stops.isNotEmpty &&
            !await _ask(
              'Bestaande route vervangen?',
              'Alle huidige stops én afgevinkte voortgang worden vervangen door deze nieuwe lijst.',
              confirm: 'Vervang route',
            )) {
          return;
        }
        await RoutePreferences.setLaunchedIds([]);
        await _storage.replace(current.stops);
        if (!mounted) return;
        setState(() {
          _stops = [...current.stops];
          _launchedIds = [];
          _onlyOpen = true;
          _expectedStops = expectedStops;
          _expectedBoxes = expectedBoxes;
        });
      }
      await RoutePreferences.setExpectedTotals(expectedStops, expectedBoxes);
      _notice(
        'Route opgeslagen. Controleer de adressen via PDOK vóór navigeren.',
      );
    } catch (_) {
      _notice(
        'Route kon niet volledig worden opgeslagen. Controleer de huidige lijst.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyAll() async {
    if (_busy) return;
    final candidates = _remaining
        .where((s) => !s.isReady && !s.checkMessage.startsWith('OCR:'))
        .toList();
    if (candidates.isEmpty) {
      _notice(
        _needReview > 0
            ? 'Corrigeer eerst de gemarkeerde scanregels.'
            : 'Alle openstaande bezorgadressen zijn al gecontroleerd.',
      );
      return;
    }
    if (!await _ask(
          'Adressen controleren via PDOK?',
          'Voor ${candidates.length} stops worden postcode en huisnummer via internet opgevraagd. Foto’s en notities blijven op dit toestel.',
          confirm: 'Controleren',
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      _verifying = true;
      _cancelVerification = false;
      _verifiedProgress = 0;
      _verificationTotal = candidates.length;
    });
    var exact = 0;
    try {
      for (final stop in candidates) {
        if (_cancelVerification || !mounted) break;
        final current = _stops
            .where((s) => s.number == stop.number)
            .firstOrNull;
        if (current == null) continue;
        final checked = await _validator.check(current);
        if (!await _setStop(checked) || !mounted) return;
        if (checked.check == AddressCheck.verified) exact++;
        setState(() => _verifiedProgress++);
        if (checked.check == AddressCheck.offline) {
          _notice(
            'PDOK niet bereikbaar bij stop ${stop.number}. Probeer later opnieuw. Eerdere resultaten zijn bewaard.',
          );
          return;
        }
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
    if (mounted) {
      _notice(
        _verifiedProgress < _verificationTotal
            ? 'Controle gestopt na $_verifiedProgress van $_verificationTotal adressen. Resultaten zijn bewaard.'
            : 'PDOK heeft $exact van $_verifiedProgress adressen exact bevestigd.',
      );
    }
  }

  Future<void> _verifyOne(DeliveryStop s) async {
    if (s.checkMessage.startsWith('OCR:')) {
      _notice(
        'Corrigeer deze stop eerst handmatig: twee OCR-pogingen spraken elkaar tegen.',
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final result = await _validator.check(s);
      if (await _setStop(result)) _notice(result.checkMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editStop(DeliveryStop stop) async {
    final edited = await editStopDialog(context, stop);
    if (edited != null && mounted) await _saveEdited(edited);
  }

  Future<void> _saveEdited(DeliveryStop stop) async {
    if (_busy) return;
    setState(() => _loading = true);
    try {
      if (_launchedIds.contains(stop.number)) {
        await RoutePreferences.setLaunchedIds([]);
        if (mounted) setState(() => _launchedIds = []);
      }
      await _setStop(stop);
    } catch (_) {
      _notice('Wijziging niet opgeslagen. Probeer opnieuw.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _manualApprove(DeliveryStop s) async {
    if ((!s.isHub && !s.hasBasicAddress) ||
        (s.isHub && s.street.trim().isEmpty)) {
      _notice('Vul eerst het volledige adres in.');
      return;
    }
    final ok = await _ask(
      'Zelf controleren: stop ${s.number}',
      '${s.displayAddress}\n\nDit adres is NIET bevestigd door PDOK. Vergelijk de volledige straat, het huisnummer, de postcode en de plaats met je papieren lijst. '
          'Je neemt zelf de verantwoordelijkheid voor de gekozen bestemming. Is alles correct?',
      confirm: 'Zelf gecontroleerd',
    );
    if (ok) {
      await _setStop(
        s.copyWith(
          check: AddressCheck.manuallyConfirmed,
          checkMessage: 'Handmatig gecontroleerd door gebruiker.',
          clearCoordinates: true,
        ),
      );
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
          title: const Text('Stop toevoegen'),
          content: TextField(
            controller: fields.single,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Stopnummer',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => close(null),
              child: const Text('Annuleren'),
            ),
            FilledButton(
              onPressed: () =>
                  close(int.tryParse(fields.single.text.trim()) ?? 0),
              child: const Text('Verder'),
            ),
          ],
        ),
      ),
    );
    if (number == null || !mounted) return;
    if (number < 1 || number > 250 || _stops.any((s) => s.number == number)) {
      _notice('Stopnummer is ongeldig of bestaat al.');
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
      'Stop ${s.number} verwijderen?',
      'Deze stop verdwijnt volledig uit de lijst. Dit kun je niet ongedaan maken.',
      confirm: 'Verwijderen',
    )) {
      return;
    }
    try {
      final ids = _launchedIds.where((id) => id != s.number).toList();
      await RoutePreferences.setLaunchedIds(ids);
      await _storage.delete(s.number);
      if (mounted) {
        setState(() {
          _stops.removeWhere((x) => x.number == s.number);
          _launchedIds = ids;
        });
      }
    } catch (_) {
      _notice('Verwijderen mislukt.');
    }
  }

  Future<void> _launch(
    List<DeliveryStop> targets, {
    bool copyOnly = false,
    bool trackBatch = false,
  }) async {
    if (_busy || targets.isEmpty) return;
    if (copyOnly && _provider == MapsProvider.google && targets.length > 4) {
      _notice(
        'Mobiele browsers ondersteunen maximaal 3 tussenstops. Open in de Maps-app of kies maximaal 4 stops.',
      );
      return;
    }
    if (targets.any((s) => !s.isReady)) {
      _notice('Controleer eerst alle adressen in deze groep.');
      return;
    }
    if ((_totalsMismatch || _expectedStops == null) &&
        !await _ask(
          'Lijst is mogelijk onvolledig',
          'De aantallen wijken af of zijn nog niet bevestigd. Vergelijk met je werktelefoon. Alleen de bekende stops worden geopend.',
          confirm: 'Doorgaan met bekende stops',
        )) {
      return;
    }
    if (!mounted) return;
    Uri? url;
    final previousIds = List<int>.of(_launchedIds);
    var savedBatch = false;
    setState(() => _loading = true);
    try {
      url = MapsService.makeUrl(
        targets,
        provider: _provider,
        useCoordinates: _useCoordinates,
      );
      if (copyOnly || (_provider == MapsProvider.apple && Platform.isAndroid)) {
        await Clipboard.setData(ClipboardData(text: url.toString()));
        _notice(
          'Route-link gekopieerd. Open op een geschikt toestel en controleer alle stops.',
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
        setState(() => _launchedIds = ids);
      }
      await MapsService.open(
        targets,
        provider: _provider,
        useCoordinates: _useCoordinates,
      );
      _notice(
        'Controleer in ${_provider.label} alle ${targets.length} stops en hun volgorde.',
      );
    } catch (_) {
      if (savedBatch) {
        try {
          await RoutePreferences.setLaunchedIds(previousIds);
        } catch (_) {
          /* report launch error below */
        }
        if (mounted) setState(() => _launchedIds = previousIds);
      }
      if (url == null) {
        _notice(
          'Controleer adressen op | of kies minder stops voor een kortere link.',
        );
      } else {
        _notice(
          '${_provider.label} kon niet worden geopend. Gebruik eventueel ‘Kopieer link’.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _completeGroup() async {
    final group = _activeGroup;
    if (_busy || group.isEmpty) return;
    final ok = await _ask(
      'Geopende groep afgeleverd?',
      'Markeer alleen deze nog openstaande stops als afgeleverd: ${group.map((s) => s.number).join(', ')}. Bevestig dit uitsluitend na de bezorging.',
      confirm: 'Ja, afgeleverd',
    );
    if (!ok || !mounted) return;
    await _saveProgress(RouteProgress.complete(_stops, _launchedIds));
  }

  Future<void> _saveProgress(List<DeliveryStop> changed) async {
    if (!mounted || _busy) return;
    setState(() => _loading = true);
    try {
      await _storage.replace(changed);
      if (mounted) setState(() => _stops = changed);
      await RoutePreferences.setLaunchedIds([]);
      if (mounted) setState(() => _launchedIds = []);
    } catch (_) {
      _notice('Voortgang kon niet worden opgeslagen.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clearActiveGroup() async {
    if (!await _ask(
      'Nieuwe groep samenstellen?',
      'De geopende groep wordt vergeten. Afgevinkte stops blijven bewaard.',
      confirm: 'Nieuwe groep',
    )) {
      return;
    }
    try {
      await RoutePreferences.setLaunchedIds([]);
      if (mounted) setState(() => _launchedIds = []);
    } catch (_) {
      _notice('Groep kon niet worden gewist.');
    }
  }

  Future<void> _resumeFrom() async {
    final choices = _deliveries;
    if (choices.isEmpty) {
      _notice('Geen bezorgstops om te hervatten.');
      return;
    }
    final selected = await showSettledDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Hervat vanaf welke stop?'),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Eerdere stops worden pas na jouw bevestiging als afgeleverd gemarkeerd.',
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
      'Hervatten vanaf stop $selected?',
      'Deze stop gaat open. Eerdere niet-overgeslagen stops worden afgeleverd. De actieve groep vervalt. '
          'Doe dit alleen als je deze leveringen echt hebt gedaan.',
      confirm: 'Bevestig voortgang',
    )) {
      return;
    }
    await _saveProgress(RouteProgress.resume(_stops, selected));
  }

  Future<void> _resetProgress() async {
    if (!await _ask(
      'Voortgang wissen?',
      'Alle afleverstatussen gaan terug naar Openstaand. Adresvalidaties blijven behouden.',
      confirm: 'Reset voortgang',
    )) {
      return;
    }
    await _saveProgress(
      _stops.map((s) => s.copyWith(state: StopState.open)).toList(),
    );
  }

  Future<void> _clearPhotos() async {
    if (_busy ||
        !await _ask(
          'Scanfoto’s verwijderen?',
          'Wis tijdelijke foto’s en uitsneden van BezorgRoute. De galerij en je route blijven behouden.',
          confirm: 'Verwijderen',
        ) ||
        !mounted) {
      return;
    }
    setState(() => _loading = true);
    try {
      final count = await ScanCache.clear();
      _notice('$count tijdelijke foto’s verwijderd.');
    } catch (_) {
      _notice(
        'Niet alle foto’s konden worden gewist. Wis de appcache via Android.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clearRoute() async {
    if (!await _ask(
          'Route wissen?',
          'Verwijder alle lokale stops en voortgang van deze dienst.',
          confirm: 'Wissen',
        ) ||
        !mounted) {
      return;
    }
    setState(() => _loading = true);
    try {
      await RoutePreferences.setLaunchedIds([]);
      await _storage.replace([]);
      if (mounted) {
        setState(() {
          _stops = [];
          _launchedIds = [];
          _expectedStops = null;
          _expectedBoxes = null;
        });
      }
      await RoutePreferences.setExpectedTotals(null, null);
    } catch (_) {
      _notice('Route kon niet volledig worden gewist.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showSettings() async {
    final settings = await editSettings(context, (
      _provider,
      _batchSize,
      _useCoordinates,
      _includeHub,
      _expectedStops,
      _expectedBoxes,
    ));
    if (settings == null || !mounted) return;
    final (
      savedProvider,
      savedSize,
      savedCoords,
      savedHub,
      totalStops,
      totalBoxes,
    ) = settings;
    setState(() => _loading = true);
    try {
      await RoutePreferences.setExpectedTotals(totalStops, totalBoxes);
      final resetGroup = savedProvider != _provider || savedSize != _batchSize;
      if (resetGroup) await RoutePreferences.setLaunchedIds([]);
      await RoutePreferences.setProvider(savedProvider);
      await RoutePreferences.setBatchSize(savedProvider, savedSize);
      await RoutePreferences.setNavigateWithCoordinates(savedCoords);
      await RoutePreferences.setIncludeHub(savedHub);
      if (!mounted) return;
      setState(() {
        if (resetGroup) _launchedIds = [];
        _provider = savedProvider;
        _batchSize = savedSize;
        _useCoordinates = savedCoords;
        _includeHub = savedHub;
        _expectedStops = totalStops;
        _expectedBoxes = totalBoxes;
      });
    } catch (_) {
      _notice('Instellingen konden niet volledig worden opgeslagen.');
    } finally {
      if (mounted) setState(() => _loading = false);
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
                leading: const Icon(Icons.document_scanner_outlined),
                title: const Text('Nieuwe route scannen'),
                subtitle: const Text(
                  'Voor-/achterkant; voor nauwkeurigheid ook halve pagina’s',
                ),
                onTap: () => Navigator.pop(ctx, 1),
              ),
              if (_stops.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.post_add_outlined),
                  title: const Text('Extra pagina toevoegen'),
                  subtitle: const Text(
                    'Extra scan of afgesneden achterkant; voortgang blijft',
                  ),
                  onTap: () => Navigator.pop(ctx, 2),
                ),
              ListTile(
                leading: const Icon(Icons.text_snippet_outlined),
                title: const Text('Routelijst als tekst plakken'),
                subtitle: const Text('Alternatief wanneer OCR niet goed werkt'),
                onTap: () => Navigator.pop(ctx, 3),
              ),
              if (_stops.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.playlist_add),
                  title: const Text('Aanvullen met tekst'),
                  subtitle: const Text('Alleen nieuwe nummers toevoegen'),
                  onTap: () => Navigator.pop(ctx, 4),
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
  }

  void _changeFilter(bool value) => setState(() => _onlyOpen = value);

  @override
  Widget build(BuildContext context) => _view();
}
