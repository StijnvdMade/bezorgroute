import 'dart:math' as math;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'models/stop.dart';
import 'services/address_validator.dart';
import 'services/maps_service.dart';
import 'services/multi_page_route.dart';
import 'services/photo_ocr.dart';
import 'services/route_recognizer.dart';
import 'services/route_batch.dart';
import 'services/route_parser.dart';
import 'services/route_storage.dart';
import 'widgets/edit_stop_dialog.dart';
import 'widgets/modal_lifecycle.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BezorgRouteApp());
}

class BezorgRouteApp extends StatelessWidget {
  const BezorgRouteApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BezorgRoute', debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff18794e)),
      scaffoldBackgroundColor: const Color(0xfff6f8f7),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xfff6f8f7)),
      cardTheme: CardThemeData(elevation: 0, color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    ),
    home: const RouteHome(),
  );
}

class RouteHome extends StatefulWidget {
  const RouteHome({super.key, this.recognizer});
  final RouteRecognizer? recognizer;
  @override
  State<RouteHome> createState() => _RouteHomeState();
}

enum _ScanChoice { camera, gallery, galleryMultiple, editLast, removeLast, finish, cancel }

class _RouteHomeState extends State<RouteHome> {
  final _storage = RouteStorage();
  final _ocr = PhotoOcr();
  late final RouteRecognizer _recognizer = widget.recognizer ?? _ocr;
  final _validator = AddressValidator();
  List<DeliveryStop> _stops = [];
  bool _loading = true;
  bool _verifying = false;
  bool _cancelVerification = false;
  int _verifiedProgress = 0;
  int _verificationTotal = 0;
  String _busyMessage = '';
  int _batchSize = 10;
  MapsProvider _provider = MapsProvider.google;
  List<int> _launchedIds = [];
  bool _onlyOpen = true;
  bool get _busy => _loading || _verifying;
  bool _useCoordinates = true;
  bool _includeHub = false;
  int? _expectedStops;
  int? _expectedBoxes;

  List<DeliveryStop> get _deliveries => _stops.where((s) => !s.isHub).toList();
  List<DeliveryStop> get _remaining => RouteBatch.openStops(_stops);
  List<DeliveryStop> get _activeGroup => RouteBatch.active(_stops, _launchedIds);
  List<DeliveryStop> get _nextGroup => RouteBatch.next(_stops, _launchedIds, _batchSize);
  int get _delivered => _deliveries.where((s) => s.state == StopState.delivered).length;
  int get _skipped => _deliveries.where((s) => s.state == StopState.skipped).length;
  int get _boxTotal => _deliveries.fold<int>(0, (sum, s) => sum + (s.boxes ?? 0));
  int get _missingBoxes => _deliveries.where((s) => s.boxes == null).length;
  int get _needReview => _remaining.where((s) => !s.isReady).length;
  bool get _totalsMismatch =>
    (_deliveries.isNotEmpty && _deliveries.last.number != _deliveries.length) ||
    (_expectedStops != null && _expectedStops != _deliveries.length) ||
    (_expectedBoxes != null && (_expectedBoxes != _boxTotal || _missingBoxes > 0));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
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
    } catch (e) {
      _notice('Kon opgeslagen route niet laden: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (mounted && Platform.isAndroid) {
      try {
        final photos = await _ocr.recoverPhotos();
        if (photos.isNotEmpty && mounted) {
          final append = _stops.isNotEmpty && await _ask('Scan hersteld',
            'Wil je deze foto’s aan de huidige route toevoegen? Annuleren opent de scan als nieuwe route; niets wordt automatisch vervangen.', confirm: 'Toevoegen');
          if (mounted) await _scanPages(append: append, recovered: photos);
        }
      } catch (_) { _notice('Onderbroken fotoscan kon niet worden hersteld. Scan opnieuw.'); }
    }
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text), duration: const Duration(seconds: 5),
    ));
  }

  Future<bool> _ask(String title, String body, {String confirm = 'Doorgaan'}) async {
    final result = await showSettledDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(title), content: Text(body), scrollable: true, actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuleren')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirm)),
      ],
    ));
    return result ?? false;
  }

  Future<void> _setStop(DeliveryStop stop) async {
    try {
      await _storage.save(stop);
      if (!mounted) return;
      setState(() {
        final idx = _stops.indexWhere((x) => x.number == stop.number);
        if (idx < 0) {
          _stops.add(stop);
        } else {
          _stops[idx] = stop;
        }
        _stops.sort((a, b) => a.number.compareTo(b.number));
      });
    } catch (e) {
      _notice('Opslaan mislukt, wijziging niet verwerkt: $e');
    }
  }

  Future<void> _updateStatus(DeliveryStop s, StopState state) async {
    if (_busy) return;
    setState(() => _loading = true);
    try { await _setStop(s.copyWith(state: state)); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  /// Scan een volledige routelijst in één sessie, inclusief achterkant.
  /// De conceptpagina's blijven lokaal in geheugen tot de gebruiker het
  /// gecombineerde resultaat uitdrukkelijk importeert.
  Future<void> _scanPages({required bool append, List<XFile> recovered = const []}) async {
    if (_loading || _verifying) return;
    final pages = <ParseReport>[];
    if (recovered.isNotEmpty) {
      setState(() { _loading = true; _busyMessage = 'Scan herstellen…'; });
      try {
        for (final photo in recovered) {
          pages.add(await _recognizer.recognize(photo.path));
        }
      } catch (_) { _notice('Een herstelde foto kon niet worden gelezen.'); }
      finally { if (mounted) setState(() { _loading = false; _busyMessage = ''; }); }
    }
    while (mounted) {
      final combined = MultiPageRoute.merge(pages,
        existing: append ? _stops : const <DeliveryStop>[]);
      final choice = await _chooseScanAction(
        pages: pages, merged: combined, append: append);
      if (!mounted || choice == null || choice == _ScanChoice.cancel) return;
      if (choice == _ScanChoice.removeLast) {
        if (pages.isNotEmpty) pages.removeLast();
        continue;
      }
      if (choice == _ScanChoice.editLast) {
        if (pages.isNotEmpty) {
          final revised = await _editOcrText(pages.last.rawText);
          if (revised != null && mounted) {
            pages[pages.length - 1] = RouteParser.revise(pages.last, revised);
          }
        }
        continue;
      }
      if (choice == _ScanChoice.finish) {
        if (pages.isEmpty) {
          _notice('Voeg minimaal één foto toe.');
          continue;
        }
        if (pages.any((page) => page.stops.isEmpty)) {
          _notice('Minstens één pagina heeft geen herkende stops. '
              'Verwijder die scan en probeer opnieuw.');
          continue;
        }
        if (combined.hasConflicts) {
          _notice('Er zijn dubbele stopnummers met verschillende adressen. '
              'Verwijder de foutieve pagina of scan opnieuw.');
          continue;
        }
        if (combined.addedStops == 0) {
          _notice('Geen nieuwe stops herkend. Scan de ontbrekende pagina opnieuw.');
          continue;
        }
        await _showImportPreview(combined.report,
            pageCount: pages.length, append: append);
        return;
      }

      final source = choice == _ScanChoice.camera
          ? ImageSource.camera : ImageSource.gallery;
      try {
        final photos = await _ocr.pickPhotos(source,
            multiple: choice == _ScanChoice.galleryMultiple);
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
            if (mounted) setState(() {
              _loading = false; _busyMessage = '';
            });
          }
        }
      } catch (e) {
        if (mounted) setState(() { _loading = false; _busyMessage = ''; });
        _notice('Scannen mislukt: $e. De al gelezen pagina’s blijven beschikbaar.');
      }
    }
  }

  Future<_ScanChoice?> _chooseScanAction({
    required List<ParseReport> pages,
    required MultiPageMergeResult merged,
    required bool append,
  }) {
    return showSettledBottomSheet<_ScanChoice>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (ctx) => SafeArea(child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .85),
        child: SingleChildScrollView(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(append ? 'Achterkant / extra pagina toevoegen' :
                'Nieuwe route scannen',
                style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text('Fotografeer het hele vel, inclusief de dozenkolom. Bij lange lijsten: scan twee helften met 3 overlappende regels. Vergeet de achterkant niet.'),
            const SizedBox(height: 10),
            Text('${pages.length} foto(’s) gescand • '
                '${merged.report.deliveryCount} bezorgstops totaal'
                '${append ? ' (inclusief huidige route)' : ''}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            for (var i = 0; i < pages.length; i++)
              ListTile(dense: true, contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: Text('Pagina ${i + 1}: ${pages[i].deliveryCount} stops'),
                subtitle: Text('${pages[i].knownBoxes} gelezen dozen'
                    '${pages[i].unknownBoxes > 0 ? ' • ${pages[i].unknownBoxes} onbekend' : ''}'),
              ),
            if (merged.hasConflicts) Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('CONFLICT: stopnummer(s) '
                  '${merged.conflictingStops.join(', ')} staan bij verschillende '
                  'adressen. Deze scan kun je nog niet importeren.',
                  style: const TextStyle(color: Colors.red,
                      fontWeight: FontWeight.bold)),
            ),
            if (merged.repeatedStops.isNotEmpty)
              Text('Dubbele scans van stop(s): '
                  '${merged.repeatedStops.join(', ')}. Niet dubbel toegevoegd.',
                  style: const TextStyle(color: Colors.deepOrange)),
            const Divider(),
            ListTile(leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Volgende foto (ook halve pagina)'),
              onTap: () => Navigator.pop(ctx, _ScanChoice.camera)),
            ListTile(leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Eén foto uit de galerij'),
              onTap: () => Navigator.pop(ctx, _ScanChoice.gallery)),
            ListTile(leading: const Icon(Icons.collections_outlined),
              title: const Text('Meerdere foto’s uit de galerij'),
              onTap: () => Navigator.pop(ctx, _ScanChoice.galleryMultiple)),
            if (pages.isNotEmpty)
              ListTile(leading: const Icon(Icons.edit_document),
                title: const Text('Laatste foto: OCR-regels corrigeren'),
                subtitle: const Text('Handig als overlappende foto’s een conflict geven'),
                onTap: () => Navigator.pop(ctx, _ScanChoice.editLast)),
            if (pages.isNotEmpty)
              ListTile(leading: const Icon(Icons.undo),
                title: const Text('Laatste scan verwijderen en opnieuw proberen'),
                onTap: () => Navigator.pop(ctx, _ScanChoice.removeLast)),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 8, children: [
              TextButton(onPressed: () => Navigator.pop(ctx, _ScanChoice.cancel),
                child: const Text('Annuleren')),
              FilledButton.icon(
                onPressed: pages.isEmpty || merged.hasConflicts ||
                    pages.any((page) => page.stops.isEmpty)
                    ? null : () => Navigator.pop(ctx, _ScanChoice.finish),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Alle pagina’s klaar')),
            ]),
          ]),
        )),
      )),
    );
  }

  Future<void> _pasteText() async {
    final raw = await showSettledDialog<String>(context: context,
      builder: (_) => ModalForm<String>(
        initialValues: const [''],
        builder: (ctx, fields, close) => AlertDialog(
          title: const Text('Routelijst als tekst plakken'),
          scrollable: true,
          content: SizedBox(width: 540, child: TextField(
            controller: fields.single, maxLines: 8, minLines: 4,
            decoration: const InputDecoration(
              hintText: '1 15:00 Vermeerstraat 21, 1816CK, Alkmaar 1\n2 15:04 ...',
              border: OutlineInputBorder(),
            ),
          )),
          actions: [
            TextButton(onPressed: () => close(null), child: const Text('Annuleren')),
            FilledButton(onPressed: () => close(fields.single.text),
              child: const Text('Herkennen')),
          ],
        ),
      ),
    );
    if (raw != null && raw.trim().isNotEmpty && mounted) {
      await _showImportPreview(RouteParser.parse(raw));
    }
  }

  Future<String?> _editOcrText(String raw) {
    return showSettledDialog<String>(context: context,
      builder: (_) => ModalForm<String>(
        initialValues: [raw],
        builder: (ctx, fields, close) => AlertDialog(
          title: const Text('Herkende regels corrigeren'),
          content: SizedBox(width: 600, height: MediaQuery.sizeOf(ctx).height * .56,
            child: Column(children: [
              const Text('Eén stop per regel: stopnummer, tijd, adres + postcode + plaats, aantal dozen. '
                'Je kunt regels toevoegen of corrigeren. Niets wordt opgeslagen voordat je importeert.',
                style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              Expanded(child: TextField(
                controller: fields.single, maxLines: null, expands: true, minLines: null,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(border: OutlineInputBorder(),
                  hintText: '1 15:00 Vermeerstraat 21, 1816CK, Alkmaar 1'),
              )),
            ])),
          actions: [
            TextButton(onPressed: () => close(null), child: const Text('Annuleren')),
            FilledButton(onPressed: () => close(fields.single.text),
              child: const Text('Opnieuw verwerken')),
          ],
        ),
      ),
    );
  }

  Future<String?> _editOcrLine(String original,
      {String title = 'Eén bezorgregel corrigeren'}) {
    return showSettledDialog<String>(context: context,
      builder: (_) => ModalForm<String>(
        initialValues: [original],
        builder: (ctx, fields, close) => AlertDialog(
          title: Text(title),
          scrollable: true,
          content: SizedBox(width: 500, child: Column(
            mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Gebruik: stopnummer tijd straat + huisnr, postcode, plaats, dozen. '
                  'De postcode en het stopnummer zijn belangrijk.'),
              const SizedBox(height: 12),
              TextField(controller: fields.single, minLines: 2, maxLines: 4,
                decoration: const InputDecoration(border: OutlineInputBorder(),
                  hintText: '4 15:23 Irenelaan 19, 1862EB, Bergen 1')),
            ],
          )),
          actions: [
            TextButton(onPressed: () => close(null), child: const Text('Annuleren')),
            FilledButton(onPressed: () => close(fields.single.text.trim()),
              child: const Text('Regel opslaan')),
          ],
        ),
      ),
    );
  }

  Future<void> _showImportPreview(ParseReport report,
      {int pageCount = 0, bool append = false}) async {
    if (!mounted) return;
    var current = report;
    // De hoogste bezorgstop of de hub-regel voorspelt hoeveel regels er horen
    // te zijn, onafhankelijk van de hoeveelheid succesvol geparste adressen.
    final initialExpected = (report.estimatedStopCount ?? report.deliveryCount).toString();
    // Het OCR-dozentotaal is GEEN onafhankelijk totaal van het papier.
    // Laat dit daarom leeg in plaats van foutief 9 of 35 dozen in te vullen.
    var approved = false;
    var allPagesConfirmed = pageCount == 0;
    try {
      final totals = await showSettledDialog<(int, int?)>(context: context, barrierDismissible: false,
        builder: (_) => ModalForm<(int, int?)>(
          initialValues: [initialExpected, ''],
          builder: (formContext, fields, close) {
            final expected = fields[0];
            final expectedBoxes = fields[1];
            return StatefulBuilder(builder: (ctx, update) {
              final inferred = current.estimatedStopCount;
              final countMismatch = inferred != null && inferred != current.deliveryCount;
              final visibleNumbers = current.stops.where((s) => !s.isHub).map((s) => s.number).toSet();
              final missing = inferred == null ? <int>[] :
                  [for (var n = 1; n <= inferred; n++) if (!visibleNumbers.contains(n)) n];
              return AlertDialog(
                title: Text(append ? 'Controleer de aangevulde route' : 'Controleer de geïmporteerde lijst'),
                content: SizedBox(width: 550, height: math.min(MediaQuery.sizeOf(ctx).height * .70, 590),
                  child: ListView(children: [
                    if (pageCount > 0) Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text('$pageCount pagina(’s) gescand. Controleer dat ook alle achterkanten aanwezig zijn.',
                          style: const TextStyle(fontWeight: FontWeight.bold))),
                    if (append) const Text('Bestaande stops en afgeleverde voortgang blijven bewaard. Nieuwe nummers worden toegevoegd.'),
                    Text('${current.deliveryCount} herkende bezorgstops • '
                        '${current.knownBoxes} herkende dozen'
                        '${current.unknownBoxes > 0 ? ' • ${current.unknownBoxes} onbekend' : ''}',
                      style: Theme.of(ctx).textTheme.titleMedium),
                    if (inferred != null) Padding(padding: const EdgeInsets.only(top: 5),
                      child: Text('Afgeleid uit stopnummering: $inferred bezorgstops',
                        style: TextStyle(color: countMismatch ? Colors.red.shade800 : Colors.black87,
                          fontWeight: countMismatch ? FontWeight.bold : FontWeight.normal))),
                    if (countMismatch) const Padding(padding: EdgeInsets.only(top: 7),
                      child: Text('ONVOLLEDIGE LIJST: het aantal herkende adressen wijkt af van de stopnummering. '
                        'Controleer de ontbrekende regels voordat je navigeert.',
                        style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
                    const SizedBox(height: 10),
                    if (current.warnings.isNotEmpty) ...[
                      Text('${current.warnings.length} aandachtspunten:',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrange)),
                      ...current.warnings.take(7).map((w) => Padding(
                        padding: const EdgeInsets.only(top: 3), child: Text('• $w', style: const TextStyle(fontSize: 12)))),
                      if (current.warnings.length > 7)
                        Text('… en nog ${current.warnings.length - 7} aandachtspunten. '
                          'Corrigeer de gemarkeerde stops of ontbrekende nummers.'),
                      const SizedBox(height: 10),
                    ],
                    OutlinedButton.icon(onPressed: () async {
                      FocusManager.instance.primaryFocus?.unfocus();
                      final revised = await _editOcrText(current.rawText);
                      if (revised == null || !ctx.mounted) return;
                      update(() {
                        current = RouteParser.revise(current, revised);
                        approved = false;
                        expected.text = (current.estimatedStopCount ?? current.deliveryCount).toString();
                        // Een eerder zelf ingevuld papiertotaal blijft behouden.
                      });
                    }, icon: const Icon(Icons.edit_note), label: const Text('OCR-tekst corrigeren / regels toevoegen')),
                    if (missing.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Ontbrekende stopnummers: ${missing.join(', ')}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                      const SizedBox(height: 4),
                      Wrap(spacing: 5, runSpacing: 4, children: missing.map((number) =>
                        ActionChip(label: Text('Stop $number toevoegen'),
                          onPressed: () async {
                            FocusManager.instance.primaryFocus?.unfocus();
                            final revised = await _editOcrLine('$number ',
                              title: 'Ontbrekende stop $number toevoegen');
                            if (revised == null || !ctx.mounted) return;
                            update(() {
                              current = RouteParser.revise(current, '${current.rawText}\n$revised');
                              approved = false;
                            });
                          })).toList()),
                    ],
                    const SizedBox(height: 10),
                    const Text('Tik op een stop om alleen die regel te verbeteren:'),
                    ...current.stops.map((s) => Card(
                      child: ListTile(dense: true,
                        title: Text('${s.number}. ${s.displayAddress}',
                            style: const TextStyle(fontSize: 13)),
                        subtitle: Text('${s.time} • ${s.boxes == null ? 'Dozen onbekend' : '${s.boxes} doos/dozen'}',
                          style: TextStyle(fontSize: 12,
                            color: s.boxes == null && !s.isHub ? Colors.deepOrange : null)),
                        trailing: const Icon(Icons.edit_outlined, size: 19),
                        onTap: () async {
                          FocusManager.instance.primaryFocus?.unfocus();
                          final revised = await _editOcrLine(MultiPageRoute.stopAsLine(s));
                          if (revised == null || !ctx.mounted) return;
                          update(() {
                            final lines = current.rawText.split('\n');
                            final at = lines.indexWhere((line) =>
                                RegExp('^\\s*${s.number}\\s+').hasMatch(line));
                            if (at >= 0) {
                              lines[at] = revised;
                            } else {
                              lines.add(revised);
                            }
                            current = RouteParser.revise(current, lines.join('\n'));
                            approved = false;
                          });
                        },
                      ))),
                    const Divider(height: 25),
                    const Text('Vergelijk ook met het aantal stops op je werktelefoon. Als de werktelefoon 60 stops inclusief hub toont, verwacht je 59 BEZORGstops. '
                      'Controleer het stop- en dozenoverzicht op papier. '
                      'Het aantal dozen hieronder is de berekende OCR-som, geen onafhankelijk vastgesteld totaal.',
                      style: TextStyle(fontSize: 12)),
                    const SizedBox(height: 8),
                    TextField(controller: expected, keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Bezorgstops volgens werktelefoon (zonder hub)',
                        border: OutlineInputBorder())),
                    const SizedBox(height: 8),
                    TextField(controller: expectedBoxes, keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Verwacht aantal dozen (check papier)',
                        border: OutlineInputBorder())),
                    if (pageCount > 0) CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ik heb ALLE pagina’s gecontroleerd, ook de achterkant'),
                      subtitle: const Text('Zonder deze controle kan een lijst met opeenvolgende stopnummers toch onvolledig zijn.'),
                      value: allPagesConfirmed,
                      onChanged: (v) => update(() => allPagesConfirmed = v ?? false)),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ik heb de stopnummers en aantallen met de papieren lijst vergeleken'),
                      value: approved, onChanged: (v) => update(() => approved = v ?? false)),
                  ]),
                ),
                actions: [
                  TextButton(onPressed: () => close(null), child: const Text('Annuleren')),
                  FilledButton(
                    onPressed: !approved || !allPagesConfirmed || current.stops.isEmpty ||
                    current.warnings.any((w) => w.contains('staat meerdere keren')) ? null : () async {
                      final count = int.tryParse(expected.text);
                      final boxes = int.tryParse(expectedBoxes.text);
                      if (count == null || count < 1 ||
                          (expectedBoxes.text.trim().isNotEmpty && (boxes == null || boxes < 0))) {
                        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text(
                          'Vul een geldig aantal stops in. Dozentotaal mag leeg zijn als dit niet op papier staat.')));
                        return;
                      }
                      if (count != current.deliveryCount || (boxes != null && boxes != current.knownBoxes) ||
                          current.unknownBoxes > 0 || countMismatch) {
                        FocusManager.instance.primaryFocus?.unfocus();
                        final accepted = await showSettledDialog<bool>(context: ctx, builder: (warningCtx) => AlertDialog(
                          title: const Text('Verschil in aantallen'),
                          content: Text('Verwacht: $count stops, ${boxes?.toString() ?? 'onbekend'} dozen. Herkend: '
                            '${current.deliveryCount} stops, ${current.knownBoxes} zeker herkende dozen '
                            '(${current.unknownBoxes} zonder aantal). De route wordt als ONVOLLEDIG gemarkeerd. '
                            'Gebruik bij voorkeur "OCR-tekst corrigeren" voordat je importeert.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(warningCtx, false), child: const Text('Terug')),
                            FilledButton(onPressed: () => Navigator.pop(warningCtx, true),
                              child: const Text('Importeer met waarschuwing')),
                          ],
                        ));
                        if (accepted == true && ctx.mounted) await close((count, boxes));
                        return;
                      }
                      await close((count, boxes));
                    },
                    child: const Text('Importeren'),
                  ),
                ],
              );
            });
          },
        ));
      if (totals == null || !mounted) return;
      final (expectedStops, expectedBoxes) = totals;
      if (append) {
        final existingNumbers = _stops.map((s) => s.number).toSet();
        final added = current.stops.where((s) => !existingNumbers.contains(s.number)).toList();
        if (added.isEmpty) {
          _notice('Geen nieuwe stopnummers gevonden. De huidige route is ongewijzigd.');
          return;
        }
        if (!await _ask('Route aanvullen?',
            '${added.length} nieuwe stops toevoegen? De bestaande bezorgingen, '
            'afgevinkte voortgang en adresvalidaties blijven behouden.',
            confirm: 'Voeg stops toe')) return;
        await _storage.insertNewStops(added);
        if (!mounted) return;
        setState(() {
          _stops = [..._stops, ...added]
            ..sort((a, b) => a.number.compareTo(b.number));
          _expectedStops = expectedStops;
          _expectedBoxes = expectedBoxes;
        });
      } else {
        if (_stops.isNotEmpty &&
            !await _ask('Bestaande route vervangen?',
              'Alle huidige stops én afgevinkte voortgang worden vervangen door deze nieuwe lijst.',
              confirm: 'Vervang route')) return;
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
      await RoutePreferences.setExpectedTotals(
          expectedStops, expectedBoxes);
      _notice('Route opgeslagen. Controleer de adressen via PDOK vóór navigeren.');
      await _verifyAll();
    } catch (_) {
      _notice('Route kon niet volledig worden opgeslagen. Controleer de huidige lijst.');
    }
  }

  Future<void> _verifyAll() async {
    if (_verifying) return;
    final candidates = _remaining.where((s) => !s.isReady && !s.checkMessage.startsWith('OCR:')).toList();
    if (candidates.isEmpty) {
      _notice('Geen niet-gevalideerde bezorgstops.');
      return;
    }
    setState(() { _verifying = true; _cancelVerification = false;
      _verifiedProgress = 0; _verificationTotal = candidates.length; });
    try {
      for (final stop in candidates) {
        if (_cancelVerification) break;
        final current = _stops.where((s) => s.number == stop.number).firstOrNull;
        if (current == null) continue;
        final checked = await _validator.check(current);
        await _setStop(checked);
        if (!mounted) return;
        setState(() => _verifiedProgress++);
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
    if (mounted) _notice('Adrescontrole afgerond. Controleer de oranje waarschuwingen.');
  }

  Future<void> _verifyOne(DeliveryStop s) async {
    if (s.checkMessage.startsWith('OCR:')) {
      _notice('Corrigeer deze stop eerst handmatig: twee OCR-pogingen spraken elkaar tegen.');
      return;
    }
    setState(() => _loading = true);
    try {
      final result = await _validator.check(s);
      await _setStop(result);
      _notice(result.checkMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editStop(DeliveryStop stop) async {
    final edited = await editStopDialog(context, stop);
    if (edited != null && mounted) await _setStop(edited);
  }

  Future<void> _manualApprove(DeliveryStop s) async {
    if ((!s.isHub && !s.hasBasicAddress) || (s.isHub && s.street.trim().isEmpty)) {
      _notice('Vul eerst het volledige adres in.'); return;
    }
    final ok = await _ask('Zelf controleren: stop ${s.number}',
      'Dit adres is NIET bevestigd door PDOK. Vergelijk de volledige straat, het huisnummer, de postcode en de plaats met je papieren lijst. '
      'Je neemt zelf de verantwoordelijkheid voor de gekozen bestemming. Is alles correct?', confirm: 'Zelf gecontroleerd');
    if (ok) await _setStop(s.copyWith(check: AddressCheck.manuallyConfirmed,
      checkMessage: 'Handmatig gecontroleerd door gebruiker.', clearCoordinates: true));
  }

  Future<void> _addStop() async {
    final number = await showSettledDialog<int>(context: context,
      builder: (_) => ModalForm<int>(
        initialValues: [(_stops.isEmpty ? 1 : _stops.last.number + 1).toString()],
        builder: (ctx, fields, close) => AlertDialog(
          title: const Text('Stop toevoegen'),
          content: TextField(controller: fields.single, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Stopnummer', border: OutlineInputBorder())),
          actions: [
            TextButton(onPressed: () => close(null), child: const Text('Annuleren')),
            FilledButton(onPressed: () => close(int.tryParse(fields.single.text)),
              child: const Text('Verder')),
          ],
        ),
      ),
    );
    if (number == null || !mounted) return;
    if (number < 1 || number > 250 || _stops.any((s) => s.number == number)) {
      _notice('Stopnummer is ongeldig of bestaat al.'); return;
    }
    final edited = await editStopDialog(context, DeliveryStop(
      number: number, street: '', house: '', postcode: '', city: '',
      checkMessage: 'Handmatig ingevoerd; controleer via PDOK.',
    ));
    if (edited != null && mounted) await _setStop(edited);
  }

  Future<void> _deleteStop(DeliveryStop s) async {
    if (!await _ask('Stop ${s.number} verwijderen?',
        'Deze stop verdwijnt volledig uit de lijst. Dit kun je niet ongedaan maken.', confirm: 'Verwijderen')) return;
    try {
      final ids = _launchedIds.where((id) => id != s.number).toList();
      await RoutePreferences.setLaunchedIds(ids);
      await _storage.delete(s.number);
      if (mounted) setState(() { _stops.removeWhere((x) => x.number == s.number); _launchedIds = ids; });
    } catch (e) {
      _notice('Verwijderen mislukt: $e');
    }
  }

  Future<void> _launch(List<DeliveryStop> targets, {bool copyOnly = false, bool trackBatch = false}) async {
    if (_busy || targets.isEmpty) return;
    if (targets.any((s) => !s.isReady)) {
      _notice('Controleer eerst alle adressen in deze groep.');
      return;
    }
    if (_totalsMismatch && !await _ask('Lijst is mogelijk onvolledig',
        'De aantallen wijken af. Vergelijk met je werktelefoon. Alleen de bekende stops worden geopend.',
        confirm: 'Doorgaan met bekende stops')) return;
    if (!mounted) return;
    Uri? url;
    final previousIds = List<int>.of(_launchedIds);
    var savedBatch = false;
    setState(() => _loading = true);
    try {
      url = MapsService.makeUrl(targets, provider: _provider, useCoordinates: _useCoordinates);
      if (copyOnly || (_provider == MapsProvider.apple && Platform.isAndroid)) {
        await Clipboard.setData(ClipboardData(text: url.toString()));
        _notice('Route-link gekopieerd. Open op een geschikt toestel en controleer alle stops.');
        return;
      }
      // A new batch is saved BEFORE leaving the app, so a process restart
      // cannot make the completion button refer to the next batch.
      if (trackBatch) {
        final ids = targets.where((s) => !s.isHub).map((s) => s.number).toList();
        await RoutePreferences.setLaunchedIds(ids);
        savedBatch = true;
        if (!mounted) return;
        setState(() => _launchedIds = ids);
      }
      await MapsService.open(targets, provider: _provider, useCoordinates: _useCoordinates);
      _notice('Controleer in ${_provider.label} alle ${targets.length} stops en hun volgorde.');
    } catch (_) {
      if (savedBatch) {
        try { await RoutePreferences.setLaunchedIds(previousIds); } catch (_) { /* report launch error below */ }
        if (mounted) setState(() => _launchedIds = previousIds);
      }
      if (url == null) {
        _notice('Route-link te lang of ongeldige groep. Kies minder stops.');
      } else {
        _notice('${_provider.label} kon niet worden geopend. Gebruik eventueel ‘Kopieer link’.');
      }
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _completeGroup() async {
    final group = _activeGroup;
    if (_busy || group.isEmpty) return;
    final ok = await _ask('Geopende groep afgeleverd?',
      'Markeer alleen deze nog openstaande stops als afgeleverd: ${group.map((s) => s.number).join(', ')}. Bevestig dit uitsluitend na de bezorging.',
      confirm: 'Ja, afgeleverd');
    if (!ok || !mounted) return;
    final ids = group.map((s) => s.number).toSet();
    final changed = _stops.map((s) => ids.contains(s.number) && s.state == StopState.open
        ? s.copyWith(state: StopState.delivered) : s).toList();
    setState(() => _loading = true);
    try {
      await _storage.replace(changed);
      if (mounted) setState(() => _stops = changed);
      await RoutePreferences.setLaunchedIds([]);
      if (mounted) setState(() => _launchedIds = []);
    } catch (_) { _notice('Voortgang kon niet worden opgeslagen.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _clearActiveGroup() async {
    if (!await _ask('Nieuwe groep samenstellen?',
      'De geopende groep wordt vergeten. Afgevinkte stops blijven bewaard.', confirm: 'Nieuwe groep')) return;
    await RoutePreferences.setLaunchedIds([]);
    if (mounted) setState(() => _launchedIds = []);
  }

  Future<void> _resumeFrom() async {
    final choices = _deliveries.where((s) => s.state != StopState.skipped).toList();
    if (choices.isEmpty) return;
    final selected = await showSettledDialog<int>(context: context, builder: (ctx) => SimpleDialog(
      title: const Text('Hervat vanaf welke stop?'),
      children: [
        const Padding(padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text('Eerdere stops worden pas na jouw bevestiging als afgeleverd gemarkeerd.')),
        SizedBox(height: 360, width: 450, child: ListView(children: choices.map((s) =>
            ListTile(title: Text('${s.number}. ${s.displayAddress}'),
              onTap: () => Navigator.pop(ctx, s.number))).toList())),
      ],
    ));
    if (selected == null || !mounted) return;
    if (!await _ask('Hervatten vanaf stop $selected?',
        'Alle eerdere niet-overgeslagen bezorgstops worden als AFGELEVERD gemarkeerd. '
        'Doe dit alleen als je deze leveringen echt hebt gedaan.', confirm: 'Bevestig voortgang')) return;
    final changed = _stops.map((s) => !s.isHub && s.number < selected && s.state != StopState.skipped
        ? s.copyWith(state: StopState.delivered) : s).toList();
    await _storage.replace(changed);
    if (mounted) setState(() => _stops = changed);
  }

  Future<void> _resetProgress() async {
    if (!await _ask('Voortgang wissen?',
        'Alle afleverstatussen gaan terug naar Openstaand. Adresvalidaties blijven behouden.',
        confirm: 'Reset voortgang')) return;
    await RoutePreferences.setLaunchedIds([]);
    final changed = _stops.map((s) => s.copyWith(state: StopState.open)).toList();
    await _storage.replace(changed);
    if (mounted) setState(() { _stops = changed; _launchedIds = []; });
  }

  Future<void> _clearRoute() async {
    if (!await _ask('Route wissen?', 'Verwijder alle lokale stops en voortgang van deze dienst.', confirm: 'Wissen') || !mounted) return;
    setState(() => _loading = true);
    try {
      await RoutePreferences.setLaunchedIds([]);
      await _storage.replace([]);
      if (mounted) setState(() { _stops = []; _launchedIds = []; _expectedStops = null; _expectedBoxes = null; });
      await RoutePreferences.setExpectedTotals(null, null);
    } catch (_) { _notice('Route kon niet volledig worden gewist.'); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _showSettings() async {
    var provider = _provider;
    var size = _batchSize.toDouble();
    var coords = _useCoordinates;
    var hub = _includeHub;
    final settings = await showSettledBottomSheet<(MapsProvider, int, bool, bool, int?, int?)>(
      context: context, isScrollControlled: true,
      builder: (_) => ModalForm<(MapsProvider, int, bool, bool, int?, int?)>(
        initialValues: [_expectedStops?.toString() ?? '', _expectedBoxes?.toString() ?? ''],
        builder: (formContext, fields, close) {
          final expectedStopsController = fields[0];
          final expectedBoxesController = fields[1];
          return StatefulBuilder(builder: (ctx, redraw) => SafeArea(
              child: SingleChildScrollView(child: Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
                child: Column(
                mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Route-instellingen', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<MapsProvider>(
                    initialValue: provider,
                    decoration: const InputDecoration(labelText: 'Navigatie-app', border: OutlineInputBorder()),
                    items: MapsProvider.values.map((p) => DropdownMenuItem(value: p, child: Text(p.label))).toList(),
                    onChanged: (p) { if (p != null) redraw(() { provider = p; size = p.maxStops.toDouble(); }); }),
                  const SizedBox(height: 12),
                  Text('Stops per route: ${size.toInt()} / ${provider.maxStops}', style: Theme.of(ctx).textTheme.titleMedium),
                  Slider(value: size, min: 1, max: provider.maxStops.toDouble(), divisions: provider.maxStops - 1,
                    label: size.toInt().toString(), onChanged: (v) => redraw(() => size = v)),
                  if (provider == MapsProvider.apple) Text(Platform.isAndroid
                    ? 'Op Android kun je Apple Maps-links kopiëren voor een iPhone.'
                    : 'Voor meerdere stops is iOS 18.4 of nieuwer nodig.'),
                  const SizedBox(height: 12),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('GPS-coördinaten gebruiken'),
                    subtitle: const Text('Alleen bij een exact PDOK-gevalideerd adres.'),
                    value: coords, onChanged: (v) => redraw(() => coords = v)),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Hub als aparte eindbestemming tonen'),
                    subtitle: const Text('De hub wordt nooit automatisch meegenomen in bezorggroepen.'),
                    value: hub, onChanged: (v) => redraw(() => hub = v)),
                  const SizedBox(height: 10),
                  TextField(controller: expectedStopsController, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Verwacht aantal bezorgstops (zonder hub)', isDense: true)),
                  TextField(controller: expectedBoxesController, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Verwacht totaal dozen (optioneel)', isDense: true)),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: FilledButton(onPressed: () async {
                    final totalStops = int.tryParse(expectedStopsController.text.trim());
                    final totalBoxes = int.tryParse(expectedBoxesController.text.trim());
                    if ((expectedStopsController.text.trim().isNotEmpty && (totalStops == null || totalStops < 0)) ||
                        (expectedBoxesController.text.trim().isNotEmpty && (totalBoxes == null || totalBoxes < 0))) {
                      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Ongeldig verwacht totaal.')));
                      return;
                    }
                    await close((provider, size.toInt(), coords, hub, totalStops, totalBoxes));
                  }, child: const Text('Instellingen opslaan'))),
                ],
              ))),
          ));
        },
      ),
    );
    if (settings == null || !mounted) return;
    final (savedProvider, savedSize, savedCoords, savedHub, totalStops, totalBoxes) = settings;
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
        _provider = savedProvider; _batchSize = savedSize; _useCoordinates = savedCoords;
        _includeHub = savedHub; _expectedStops = totalStops; _expectedBoxes = totalBoxes;
      });
    } catch (e) {
      _notice('Instellingen konden niet volledig worden opgeslagen: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openImportMenu() async {
    final choice = await showSettledBottomSheet<int>(context: context,
      builder: (ctx) => SafeArea(child: Wrap(children: [
        ListTile(leading: const Icon(Icons.document_scanner_outlined),
          title: const Text('Nieuwe route scannen'),
          subtitle: const Text('Voor-/achterkant; voor nauwkeurigheid ook halve pagina’s'),
          onTap: () => Navigator.pop(ctx, 1)),
        if (_stops.isNotEmpty) ListTile(
          leading: const Icon(Icons.post_add_outlined),
          title: const Text('Extra pagina toevoegen'),
          subtitle: const Text('Extra scan of afgesneden achterkant; voortgang blijft'),
          onTap: () => Navigator.pop(ctx, 2)),
        ListTile(leading: const Icon(Icons.text_snippet_outlined),
          title: const Text('Routelijst als tekst plakken'),
          subtitle: const Text('Alternatief wanneer OCR niet goed werkt'),
          onTap: () => Navigator.pop(ctx, 3)),
      ])));
    if (!mounted) return;
    if (choice == 1) await _scanPages(append: false);
    if (choice == 2) await _scanPages(append: true);
    if (choice == 3) await _pasteText();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BezorgRoute', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(tooltip: 'Instellingen', onPressed: _busy ? null : _showSettings,
            icon: const Icon(Icons.tune)),
          PopupMenuButton<String>(enabled: !_busy, onSelected: (value) {
            if (value == 'resume') _resumeFrom();
            if (value == 'reset') _resetProgress();
            if (value == 'add') _addStop();
            if (value == 'clear') _clearRoute();
          }, itemBuilder: (ctx) => const [
            PopupMenuItem(value: 'resume', child: Text('Hervat vanaf stop…')),
            PopupMenuItem(value: 'add', child: Text('Stop handmatig toevoegen')),
            PopupMenuItem(value: 'reset', child: Text('Voortgang resetten')),
            PopupMenuItem(value: 'clear', child: Text('Route wissen')),
          ]),
        ]),
      bottomNavigationBar: SafeArea(top: false, child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: FilledButton.tonalIcon(onPressed: _busy ? null : _openImportMenu,
          icon: const Icon(Icons.document_scanner_outlined), label: const Text('Importeer lijst')))),
      body: _loading && _stops.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircularProgressIndicator(), const SizedBox(height: 16), Text(_busyMessage.isEmpty ? 'Even laden…' : _busyMessage, textAlign: TextAlign.center),
            ])))
          : ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 20), children: [
              if (_loading || _verifying) Card(child: Padding(padding: const EdgeInsets.all(15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  LinearProgressIndicator(value: _verifying && _verificationTotal > 0
                    ? _verifiedProgress / _verificationTotal : null),
                  const SizedBox(height: 8),
                  Text(_verifying ? 'Adrescontrole: $_verifiedProgress / $_verificationTotal' : _busyMessage.isNotEmpty
                      ? _busyMessage : 'Bezig…'),
                  if (_verifying) TextButton.icon(onPressed: () => setState(() => _cancelVerification = true),
                      icon: const Icon(Icons.stop_circle_outlined), label: const Text('Stop na huidig adres')),
                ]))),
              if (_stops.isEmpty) _emptyCard() else ...[
                _summaryCard(),
                _nextRouteCard(),
                const SizedBox(height: 6),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Row(children: [
                    Expanded(child: Text('Bezorgstops', style: Theme.of(context).textTheme.titleLarge)),
                    IconButton(tooltip: 'Controleer adressen', onPressed: _busy ? null : _verifyAll,
                      icon: const Icon(Icons.verified_user_outlined)),
                  ])),
                SwitchListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: const Text('Alleen openstaande stops'), value: _onlyOpen,
                  onChanged: (v) => setState(() => _onlyOpen = v)),
                ...(_onlyOpen ? _stops.where((s) => s.state == StopState.open) : _stops).map(_stopTile),
                const SizedBox(height: 14),
                const Padding(padding: EdgeInsets.all(8), child: Text(
                  'Veiligheid: bedien de app alleen wanneer je geparkeerd staat. '
                  'Controleer ook in je navigatie-app of alle stops en postcodes overeenkomen. '
                  'Afvinken gebeurt niet automatisch.',
                  style: TextStyle(color: Colors.black54, fontSize: 12))),
              ],
            ]),
    );
  }

  Widget _emptyCard() => Card(child: Padding(padding: const EdgeInsets.all(26), child: Column(children: [
    const Icon(Icons.delivery_dining, size: 56, color: Color(0xff18794e)),
    const SizedBox(height: 14),
    Text('Klaar voor je bezorgroute?', style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 10),
    const Text('Maak een foto van je lijst of kies een bestaande foto. '
      'Controleer de herkende aantallen en adressen voordat je de route opent.',
      textAlign: TextAlign.center),
    const SizedBox(height: 20),
    FilledButton.icon(onPressed: _openImportMenu, icon: const Icon(Icons.camera_alt_outlined),
        label: const Text('Bezorglijst importeren')),
    const SizedBox(height: 12),
    TextButton.icon(onPressed: _addStop, icon: const Icon(Icons.edit_note),
        label: const Text('Handmatig stop toevoegen')),
  ])));

  Widget _summaryCard() => Card(child: Padding(padding: const EdgeInsets.all(17), child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Voortgang', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      ClipRRect(borderRadius: BorderRadius.circular(10),
        child: LinearProgressIndicator(value: _deliveries.isEmpty ? 0.0 : (_delivered + _skipped) / _deliveries.length, minHeight: 9)),
      const SizedBox(height: 12),
      Wrap(spacing: 15, runSpacing: 8, children: [
        _metric('Afgeleverd', '$_delivered / ${_deliveries.length}'),
        _metric('Openstaand', '${_remaining.length}'),
        _metric('Overgeslagen', '$_skipped'),
        _metric('Dozen', '$_boxTotal${_missingBoxes > 0 ? ' (+$_missingBoxes ?)' : ''}'),
        _metric('Adrescheck nodig', '$_needReview'),
      ]),
      if (_expectedStops != null || _expectedBoxes != null) ...[
        const SizedBox(height: 7),
        Text('Papieren lijst: ${_expectedStops ?? '?'} stops • ${_expectedBoxes ?? '?'} dozen',
            style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ],
      if (_totalsMismatch) ...[
        const SizedBox(height: 7),
        const Text('LET OP: lijsttotalen komen niet overeen. Corrigeer adressen/aantallen of pas de verwachte totalen aan in Instellingen.',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepOrange)),
      ],
      if (_needReview > 0) ...[
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.warning_amber, color: Colors.deepOrange, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text('$_needReview adressen nog niet exact gevalideerd/handmatig bevestigd.',
              style: const TextStyle(color: Colors.deepOrange))),
        ]),
      ],
    ],
  )));

  Widget _metric(String title, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start,
    children: [Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      Text(title, style: const TextStyle(fontSize: 11, color: Colors.black54))]);

  Widget _nextRouteCard() {
    final targets = _nextGroup;
    final bad = targets.where((s) => !s.isReady).toList();
    return Card(child: Padding(padding: const EdgeInsets.all(17), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.route_outlined, color: Color(0xff18794e)),
          const SizedBox(width: 8),
          Expanded(child: Text(_activeGroup.isEmpty ? 'Volgende route' : 'Actieve route', style: Theme.of(context).textTheme.titleMedium)),
          IconButton(tooltip: 'Navigatie-instellingen', onPressed: _busy ? null : _showSettings, icon: const Icon(Icons.tune)),
        ]),
        Text('${_provider.label} • maximaal $_batchSize stops per groep', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        Text(targets.isEmpty ? 'Alle bezorgstops zijn afgehandeld.'
            : '${targets.length} stops: ${targets.first.number} t/m ${targets.last.number}'),
        if (targets.isNotEmpty) ...[
          const SizedBox(height: 7),
          Text('Eerst: ${targets.first.displayAddress}', style: Theme.of(context).textTheme.bodyMedium),
          if (targets.length > 1) ExpansionTile(tilePadding: EdgeInsets.zero,
            title: const Text('Bekijk alle bestemmingen'),
            children: targets.map((s) => ListTile(dense: true, contentPadding: EdgeInsets.zero,
              title: Text('${s.number}. ${s.displayAddress}'))).toList()),
          if (bad.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10),
            child: Text('Eerst controleren: stop ${bad.map((s) => s.number).join(', ')}',
              style: const TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.bold))),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _busy || bad.isNotEmpty ? null : () => _launch(targets, trackBatch: true),
            icon: const Icon(Icons.navigation), label: Text(_provider == MapsProvider.apple && Platform.isAndroid
              ? 'Kopieer ${targets.length} stops voor Apple Maps' : 'Open ${targets.length} stops'))),
          const SizedBox(height: 5),
          Wrap(spacing: 8, children: [
            if (!(_provider == MapsProvider.apple && Platform.isAndroid))
              TextButton.icon(onPressed: _busy || bad.isNotEmpty ? null : () => _launch(targets, copyOnly: true),
              icon: const Icon(Icons.link), label: const Text('Kopieer link')),
            if (_activeGroup.isNotEmpty) TextButton(onPressed: _busy ? null : _clearActiveGroup, child: const Text('Nieuwe groep')),
          ]),
          if (_activeGroup.isNotEmpty) SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: _busy ? null : _completeGroup,
            icon: const Icon(Icons.done_all), label: const Text('Geopende groep afgeleverd'))),
        ],
        if (_remaining.isEmpty && _includeHub && _stops.any((s) => s.isHub)) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: _busy ? null : () => _launch([_stops.firstWhere((s) => s.isHub)]),
            icon: const Icon(Icons.home_outlined), label: const Text('Navigeer naar hub')),
          const Text('Bevestig het hubadres eerst handmatig.', style: TextStyle(fontSize: 12)),
        ],
        Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _busy ? null : _resumeFrom,
          icon: const Icon(Icons.restart_alt), label: const Text('Hervat vanaf stop…'))),
      ],
    )));
  }

  Widget _stopTile(DeliveryStop s) {
    final delivered = s.state == StopState.delivered;
    final skipped = s.state == StopState.skipped;
    final good = s.check == AddressCheck.verified;
    final manual = s.check == AddressCheck.manuallyConfirmed;
    final subtitle = '${s.time.isEmpty ? '' : '${s.time} • '}${s.boxes ?? '?'} doos/dozen'
        '${s.note.isNotEmpty ? ' • ${s.note}' : ''}'
        '${s.isHub ? ' • HUB' : ''}';
    return Card(margin: const EdgeInsets.symmetric(vertical: 4), child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      leading: s.isHub ? const Icon(Icons.warehouse_outlined) : Checkbox(
        value: delivered, onChanged: _busy ? null : (v) => _updateStatus(s, v == true ? StopState.delivered : StopState.open)),
      title: Row(children: [
        Text('${s.number}. ', style: const TextStyle(fontWeight: FontWeight.w800)),
        Expanded(child: Text(s.displayAddress,
            style: TextStyle(decoration: delivered ? TextDecoration.lineThrough : null,
              color: skipped ? Colors.grey : null,
              fontWeight: good || manual ? FontWeight.w500 : FontWeight.bold))),
      ]),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(subtitle, style: const TextStyle(fontSize: 12)),
        Row(children: [
          Icon(good ? Icons.verified : manual ? Icons.fact_check_outlined : Icons.warning_amber,
            color: good ? Colors.green : manual ? Colors.blueGrey : Colors.deepOrange, size: 16),
          const SizedBox(width: 3),
          Expanded(child: Text(skipped ? 'Overgeslagen • ${s.checkMessage}' :
            good ? 'Exact PDOK-gecontroleerd' : manual ? 'Zelf gecontroleerd' :
            s.checkMessage.isEmpty ? 'Nog niet gecontroleerd' : s.checkMessage,
            maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11,
              color: good ? Colors.green.shade700 : manual ? Colors.blueGrey : Colors.deepOrange))),
        ]),
      ]),
      onTap: _busy ? null : () => _editStop(s),
      trailing: PopupMenuButton<String>(enabled: !_busy, tooltip: 'Acties voor stop ${s.number}',
        onSelected: (action) {
          switch (action) {
            case 'edit': _editStop(s); break;
            case 'check': _verifyOne(s); break;
            case 'manual': _manualApprove(s); break;
            case 'deliver': _updateStatus(s, StopState.delivered); break;
            case 'skip': _updateStatus(s, StopState.skipped); break;
            case 'open': _updateStatus(s, StopState.open); break;
            case 'navigate': _launch([s]); break;
            case 'delete': _deleteStop(s); break;
          }
        },
        itemBuilder: (ctx) => const [
          PopupMenuItem(value: 'edit', child: Text('Adres aanpassen')),
          PopupMenuItem(value: 'check', child: Text('Opnieuw PDOK controleren')),
          PopupMenuItem(value: 'manual', child: Text('Zelf adres bevestigen')),
          PopupMenuDivider(),
          PopupMenuItem(value: 'deliver', child: Text('Afgeleverd')),
          PopupMenuItem(value: 'skip', child: Text('Overslaan')),
          PopupMenuItem(value: 'open', child: Text('Terug naar openstaand')),
          PopupMenuItem(value: 'navigate', child: Text('Navigeer alleen naar deze stop')),
          PopupMenuDivider(),
          PopupMenuItem(value: 'delete', child: Text('Stop verwijderen')),
        ]),
    ));
  }
}
