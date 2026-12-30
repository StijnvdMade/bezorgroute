import 'dart:math' as math;
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'models/stop.dart';
import 'language.dart';
import 'services/import_prompt.dart';
import 'services/hub_diemen.dart';
import 'services/update_controller.dart';
import 'widgets/update_notice.dart';
import 'widgets/pdok_help.dart';
import 'widgets/start_page.dart';
import 'widgets/settings_page.dart';
import 'widgets/tutorial_page.dart';
import 'widgets/validation_text.dart';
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
import 'widgets/add_stop_dialog.dart';
import 'widgets/import_review.dart';
import 'widgets/modal_lifecycle.dart';

part 'actions/scan_actions.dart';
part 'actions/import_actions.dart';
part 'actions/address_actions.dart';
part 'actions/navigation_actions.dart';
part 'widgets/route_cards.dart';
part 'widgets/route_view.dart';

class RouteHome extends StatefulWidget {
  const RouteHome({
    super.key,
    this.recognizer,
    this.storage,
    this.validator,
    this.onLanguage,
  });
  final ValueChanged<AppLanguage>? onLanguage;
  final RouteStorage? storage;
  final RouteRecognizer? recognizer;
  final AddressValidator? validator;
  @override
  State<RouteHome> createState() => _RouteHomeState();
}

class _RouteHomeState extends State<RouteHome> {
  int _tab = 0;
  AppLanguage _language = AppLanguage.nl;
  String _t(String nl, String en) => _language.text(nl, en);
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
  bool _useCoordinates = false;
  bool _includeHub = false;
  String _hubAddress = HubDiemen.defaultAddress;
  bool _autoPdok = true;
  bool _resumePdok = false;
  final _updates = UpdateController();
  late final AppLifecycleListener _lifecycle;
  DeliveryStop? get _returnHub =>
      _includeHub ? HubDiemen.destination(_stops, _hubAddress) : null;
  int? _expectedStops;
  int? _expectedBoxes;

  List<DeliveryStop> get _deliveries => _stops.where((s) => !s.isHub).toList();
  List<DeliveryStop> get _remaining => RouteBatch.openStops(_stops);
  List<DeliveryStop> get _activeGroup =>
      RouteBatch.active(_stops, _launchedIds);
  List<DeliveryStop> get _nextGroup =>
      RouteBatch.next(_stops, _launchedIds, _batchSize, returnHub: _returnHub);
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
    _lifecycle = AppLifecycleListener(onResume: () => _updates.check());
    _updates.start();
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _updates.dispose();
    super.dispose();
  }

  void _update(VoidCallback change) => setState(change);

  void _selectTab(int tab) {
    if (_busy || tab == _tab) return;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() => _tab = tab);
    if (tab == 1 && _resumePdok) {
      _resumePdok = false;
      final pending = _remaining
          .where(
            (s) =>
                !s.scanConflict &&
                (s.check == AddressCheck.unchecked ||
                    s.check == AddressCheck.offline),
          )
          .toList();
      if (_autoPdok && pending.isNotEmpty) _verifyAll(imported: pending);
    }
  }

  Future<void> _tutorial() async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final goHome = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const TutorialPage()),
    );
    if (mounted && goHome == true) _selectTab(0);
  }

  Future<void> _changeLanguage(AppLanguage value) async {
    if (_busy || _language == value) return;
    try {
      await RoutePreferences.setLanguageCode(value.name);
      if (!mounted) return;
      setState(() => _language = value);
      widget.onLanguage?.call(value);
    } catch (_) {
      _notice(
        _t('Taal kon niet worden opgeslagen.', 'Could not save your language.'),
      );
    }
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
      final language = await RoutePreferences.languageCode() == 'en'
          ? AppLanguage.en
          : AppLanguage.nl;
      final provider = await RoutePreferences.provider();
      final batch = await RoutePreferences.batchSize(provider);
      final launched = await RoutePreferences.launchedIds();
      final coords = await RoutePreferences.navigateWithCoordinates();
      final hub = await RoutePreferences.includeHub();
      final hubAddress = await RoutePreferences.hubAddress();
      final autoPdok = await RoutePreferences.autoPdok();
      final resumePdok =
          loaded.isNotEmpty && await RoutePreferences.resumePdok();
      final expectedStops = await RoutePreferences.expectedStops();
      final expectedBoxes = await RoutePreferences.expectedBoxes();
      if (!mounted) return;
      widget.onLanguage?.call(language);
      setState(() {
        _language = language;
        _stops = loaded;
        _batchSize = batch;
        _provider = provider;
        _launchedIds = launched;
        _useCoordinates = coords;
        _includeHub = hub;
        _hubAddress = hubAddress;
        _autoPdok = autoPdok;
        _resumePdok = resumePdok;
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
                _t('Scan hersteld', 'Scan recovered'),
                _t(
                  'Wil je deze foto’s aan de huidige route toevoegen? Annuleren opent de scan als nieuwe route; niets wordt automatisch vervangen.',
                  'Add these photos to your current route? Cancel opens them as a new route. Nothing will be replaced automatically.',
                ),
                confirm: _t('Toevoegen', 'Add'),
              );
          if (mounted) await _scanPages(append: append, recovered: photos);
        }
      } catch (_) {
        _notice(
          _t(
            'Onderbroken fotoscan kon niet worden hersteld. Scan opnieuw.',
            'Could not recover the interrupted scan. Scan again.',
          ),
        );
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

  Future<bool> _ask(String title, String body, {String? confirm}) async {
    final result = await showSettledDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t('Annuleren', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirm ?? _t('Doorgaan', 'Continue')),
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
      _notice(
        _t(
          'Opslaan mislukt. Controleer de vrije opslagruimte.',
          'Could not save. Check the available storage.',
        ),
      );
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

  Future<void> _clearRoute() async {
    if (!await _ask(
          _t('Route wissen?', 'Delete route?'),
          _t(
            'Verwijder alle lokale stops en voortgang van deze dienst.',
            'Delete all stops and progress for this shift from this device.',
          ),
          confirm: _t('Wissen', 'Delete'),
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
          _tab = 0;
          _launchedIds = [];
          _expectedStops = null;
          _expectedBoxes = null;
        });
      }
      await RoutePreferences.setExpectedTotals(null, null);
    } catch (_) {
      _notice(
        _t(
          'Route kon niet volledig worden gewist.',
          'Could not fully delete the route.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showSettings() async {
    final settings = await editSettings(context, (
      provider: _provider,
      size: _batchSize,
      coords: _useCoordinates,
      hub: _includeHub,
      hubAddress: _hubAddress,
      autoPdok: _autoPdok,
      expectedStops: _expectedStops,
      expectedBoxes: _expectedBoxes,
    ));
    if (settings == null || !mounted) return;
    setState(() => _loading = true);
    try {
      await RoutePreferences.setExpectedTotals(
        settings.expectedStops,
        settings.expectedBoxes,
      );
      final resetGroup =
          settings.provider != _provider || settings.size != _batchSize;
      if (resetGroup) await RoutePreferences.setLaunchedIds([]);
      await RoutePreferences.setProvider(settings.provider);
      await RoutePreferences.setBatchSize(settings.provider, settings.size);
      await RoutePreferences.setNavigateWithCoordinates(settings.coords);
      if (settings.hub) {
        await RoutePreferences.setHubAddress(settings.hubAddress);
      }
      await RoutePreferences.setIncludeHub(settings.hub);
      await RoutePreferences.setAutoPdok(settings.autoPdok);
      if (!mounted) return;
      setState(() {
        if (resetGroup) _launchedIds = [];
        _provider = settings.provider;
        _batchSize = settings.size;
        _useCoordinates = settings.coords;
        _includeHub = settings.hub;
        _hubAddress = settings.hubAddress;
        _autoPdok = settings.autoPdok;
        _expectedStops = settings.expectedStops;
        _expectedBoxes = settings.expectedBoxes;
      });
    } catch (_) {
      _notice(
        _t(
          'Instellingen konden niet volledig worden opgeslagen.',
          'Could not save all settings.',
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changeFilter(bool value) => setState(() => _onlyOpen = value);

  @override
  Widget build(BuildContext context) => _view();
}
