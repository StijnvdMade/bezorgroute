part of '../route_home.dart';

extension _ScanActions on _RouteHomeState {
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
      _update(() {
        _loading = true;
        _busyMessage = _t('Scan herstellen…', 'Recovering scan…');
      });
      try {
        for (final photo in recovered) {
          pages.add(await _recognizer.recognize(photo.path));
        }
      } catch (_) {
        _notice(
          _t(
            'Een herstelde foto kon niet worden gelezen.',
            'Could not read a recovered photo.',
          ),
        );
      } finally {
        await ScanCache.release(recovered);
        if (mounted) {
          _update(() {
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
          _notice(_t('Voeg minimaal één foto toe.', 'Add at least one photo.'));
          continue;
        }
        if (pages.any((page) => page.stops.isEmpty)) {
          _notice(
            _t(
              'Minstens één pagina heeft geen herkende stops. '
                  'Verwijder die scan en probeer opnieuw.',
              'At least one page has no readable stops. Remove that scan and try again.',
            ),
          );
          continue;
        }
        if (combined.hasConflicts) {
          _notice(
            _t(
              'Er zijn dubbele stopnummers met verschillende adressen. '
                  'Verwijder de foutieve pagina of scan opnieuw.',
              'The same stop number has different addresses. Remove the incorrect page or scan it again.',
            ),
          );
          continue;
        }
        if (combined.addedStops == 0) {
          _notice(
            _t(
              'Geen nieuwe stops herkend. Scan de ontbrekende pagina opnieuw.',
              'No new stops found. Scan the missing page again.',
            ),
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
          _notice(
            _t(
              'Maximaal 12 foto’s per scanronde. Kies minder foto’s.',
              'Choose up to 12 photos at a time.',
            ),
          );
          continue;
        }
        for (final photo in photos) {
          if (!mounted) return;
          _update(() {
            _loading = true;
            _busyMessage = _t(
              'Foto ${pages.length + 1}: adressen herkennen…',
              'Reading addresses in photo ${pages.length + 1}…',
            );
          });
          try {
            final report = await _recognizer.recognize(photo.path);
            pages.add(report);
          } finally {
            if (mounted) {
              _update(() {
                _loading = false;
                _busyMessage = '';
              });
            }
          }
        }
      } catch (_) {
        if (mounted) {
          _update(() {
            _loading = false;
            _busyMessage = '';
          });
        }
        _notice(
          _t(
            'Scannen mislukt. De al gelezen pagina’s blijven beschikbaar.',
            'Scan failed. Previously scanned pages are still available.',
          ),
        );
      } finally {
        await ScanCache.release(photos);
      }
    }
  }

  Future<void> _clearPhotos() async {
    if (_busy ||
        !await _ask(
          _t('Scanfoto’s verwijderen?', 'Delete scan photos?'),
          _t(
            'Wis tijdelijke foto’s en uitsneden van BezorgRoute. De galerij en je route blijven behouden.',
            'Delete temporary photos and crops from BezorgRoute. Your gallery and route will be kept.',
          ),
          confirm: _t('Verwijderen', 'Delete'),
        ) ||
        !mounted) {
      return;
    }
    _update(() => _loading = true);
    try {
      final count = await ScanCache.clear();
      _notice(
        _t(
          '$count tijdelijke foto’s verwijderd.',
          'Temporary photos deleted $count',
        ),
      );
    } catch (_) {
      _notice(
        _t(
          'Niet alle foto’s konden worden gewist. Wis de appcache via Android.',
          'Some photos could not be deleted. Clear the app cache in Android.',
        ),
      );
    } finally {
      if (mounted) _update(() => _loading = false);
    }
  }
}
