import '../language.dart';
import '../models/stop.dart';

/// Render previously stored checks in the current language. Never translate
/// an address, the original line or a driver's instructions.
String checkText(AppLanguage language, DeliveryStop stop) {
  final message = stop.checkMessage;
  if (language == AppLanguage.nl || message.isEmpty) return message;
  if (stop.isHub) return 'Check the hub destination manually.';
  if (message.startsWith('OCR:')) return importWarning(language, message);
  final variant = message.split(
    RegExp('Geregistreerde toevoegingen: |PDOK vermeldt: '),
  );
  final suffixes = variant.length < 2
      ? ''
      : ' Registered suffixes: ${variant.last.split('. ').first.replaceAll('(zonder)', '(none)')}';
  return switch (stop.check) {
    AddressCheck.verified =>
      stop.hasCoordinates
          ? 'Exact address confirmed by PDOK.'
          : 'PDOK confirmed the address. No usable coordinates available.',
    AddressCheck.manuallyConfirmed => 'Checked manually',
    AddressCheck.unchecked => 'Check this address with PDOK.',
    AddressCheck.offline => 'PDOK is unavailable. Try again later.',
    AddressCheck.baseOnly => 'Base address found. Check the suffix.$suffixes',
    AddressCheck.ambiguous =>
      'Multiple possible matches. Check this address.$suffixes',
    AddressCheck.mismatch =>
      message.contains('straat/plaats') && message.contains('PDOK: ')
          ? 'Street or town differs. PDOK returned ${message.split("PDOK: ").last}'
          : 'No matching address. Check the street, number, postcode and town.',
    AddressCheck.warning =>
      message.startsWith('PDOK')
          ? 'Incomplete PDOK result. Try again.'
          : 'Check the house number and postcode against the paper list.',
  };
}

/// The parser uses stable Dutch diagnostics internally for older saved scans.
/// Keep the affected stop and page numbers when presenting them in English.
String importWarning(AppLanguage language, String original) {
  if (language == AppLanguage.nl) return original;
  final page = RegExp(r'^Pagina (\d+): ').firstMatch(original);
  final line = original.substring(page?.end ?? 0);
  final stop = RegExp(r'^Stop (\d+)').firstMatch(line);
  final prefix = [
    if (page != null) 'Page ${page[1]} · ',
    if (stop != null) 'Stop ${stop[1]} · ',
  ].join();
  final text = line.toLowerCase();
  const messages = {
    'overgeslagen': 'Row skipped. Check the stop number.',
    'geen adres leesbaar': 'No readable address.',
    'staat meerdere keren': 'Duplicate stop number.',
    'tijd niet': 'Check the time.',
    'meerdere postcode': 'Multiple postcodes on one line. Correct the row.',
    'meerdere adressen': 'Multiple addresses on one line. Correct the row.',
    'postcode ontbreekt': 'Missing postcode.',
    'huisnummer ontbreekt': 'Missing house number.',
    'plaats ontbreekt': 'Missing town.',
    'aantal dozen': 'Check the number of boxes.',
    'geen regels':
        'No lines recognised. Edit the text or enter stops manually.',
    'geen stops': 'No stops recognised. Scan again.',
    'dezelfde stop': 'Overlapping scans were combined. Each stop appears once.',
    'buiten de tabel': 'Check the first and last rows of the table.',
    'nummer niet herkend': 'Unreadable stop number. Check the printed list.',
    'nummer afgeleid': 'Inferred stop number. Check the printed list.',
    'tabelindeling': 'Table layout unclear. Review each row.',
    'verschillen': 'Scans disagree. Check the address and boxes.',
    'pogingen': 'Scans disagree. Review this stop manually.',
    'conflict': 'Conflicting rows. Correct the scan before importing.',
    'extra scan': 'Second scan failed. Check the first scan.',
    'fotoformaat': 'Advanced scan unavailable for this image format.',
  };
  for (final entry in messages.entries) {
    if (text.contains(entry.key)) return '$prefix${entry.value}';
  }
  return '${prefix}Check the row against your paper list.';
}
