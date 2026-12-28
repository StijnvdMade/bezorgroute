import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/stop.dart';

/// BAG/PDOK validation. A postcode+house match is NOT necessarily a unique
/// delivery address: Dutch flat numbers and house-letter suffixes matter.
class AddressValidator {
  AddressValidator({http.Client? client}) : _client = client;

  final http.Client? _client;

  static String _normalize(String input) => input
      .toLowerCase()
      .replaceAll(RegExp(r'\([^)]*\)'), '')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');

  static double? _asDouble(dynamic x) =>
      x is num ? x.toDouble() : double.tryParse('$x');

  /// The existing route parser stores 'HS', '-3' and '3 hoog' in [note]
  /// instead of [addition]. Only clearly recognizable delivery-floor notes
  /// are interpreted as an address suffix; unrelated notes are untouched.
  static String? _requestedSuffix(DeliveryStop stop) {
    if (stop.addition.trim().isNotEmpty) return _normalize(stop.addition);
    final note = stop.note.trim().toLowerCase();
    if (note.isEmpty) return null;
    if (const {'hs', 'huis', 'bg', 'begane grond'}.contains(note)) return 'h';
    final floor = RegExp(r'^-?\s*(\d{1,2})\s*(?:hoog|e|de|ste)?$')
        .firstMatch(note);
    if (floor != null) return floor.group(1);
    // One-letter house suffix written after a space.
    if (RegExp(r'^[a-z]$').hasMatch(note)) return note;
    return null;
  }

  static String _pdokSuffix(Map<String, dynamic> doc) => _normalize(
      '${doc['huisletter'] ?? ''}${doc['huisnummertoevoeging'] ?? ''}');

  static String _readableSuffix(Map<String, dynamic> doc) {
    final value = _pdokSuffix(doc);
    return value.isEmpty ? '(zonder)' : value.toUpperCase();
  }

  static DeliveryStop _warn(DeliveryStop stop, String message) =>
      stop.copyWith(check: AddressCheck.warning, checkMessage: message,
          clearCoordinates: true);

  Future<DeliveryStop> check(DeliveryStop stop) async {
    if (stop.isHub) return _warn(stop, 'Hub: bestemming handmatig controleren.');
    if (!RegExp(r'^[1-9][0-9]{3}[A-Z]{2}$')
            .hasMatch(stop.postcode.toUpperCase()) ||
        int.tryParse(stop.house) == null ||
        stop.street.trim().isEmpty || stop.city.trim().isEmpty) {
      return _warn(stop, 'Postcode, straat, huisnummer of woonplaats ontbreekt.');
    }

    // Query the base address without suffix: PDOK may register floor numbers
    // separately and a query such as '1053AR 46H' can hide valid matches.
    final uri = Uri.https('api.pdok.nl',
        '/bzk/locatieserver/search/v3_1/free', {
      'q': '${stop.postcode} ${stop.house}',
      'fq': 'type:adres',
      'rows': '100',
      'fl': 'type,postcode,huisnummer,straatnaam,woonplaatsnaam,'
          'huisletter,huisnummertoevoeging,centroide_ll',
    });

    try {
      // Dependency injection permits deterministic offline widget/unit tests.
      final client = _client;
      final response = await (client == null
              ? http.get(uri, headers: {'Accept': 'application/json'})
              : client.get(uri, headers: {'Accept': 'application/json'}))
          .timeout(const Duration(seconds: 9));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');

      final json = jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
      final docs = ((json['response'] as Map<String, dynamic>?)?['docs']
              as List<dynamic>?) ??
          const [];
      final addresses = docs.whereType<Map<String, dynamic>>()
          .where((d) => '${d['type'] ?? ''}'.toLowerCase() == 'adres').toList();
      if (addresses.isEmpty) {
        return _warn(stop,
            'Geen adresresultaat bij PDOK voor ${stop.postcode} ${stop.house}. '
            'Controleer postcode en huisnummer.');
      }

      final pcHouse = addresses.where((d) =>
          _normalize('${d['postcode'] ?? ''}') == _normalize(stop.postcode) &&
          int.tryParse('${d['huisnummer'] ?? ''}') == int.parse(stop.house))
          .toList();
      if (pcHouse.isEmpty) {
        return _warn(stop,
            'Geen combinatie postcode + huisnummer gevonden in PDOK. '
            'Controleer ${stop.postcode} ${stop.house}.');
      }

      final streetCity = pcHouse.where((d) =>
          _normalize('${d['straatnaam'] ?? ''}') == _normalize(stop.street) &&
          _normalize('${d['woonplaatsnaam'] ?? ''}') == _normalize(stop.city))
          .toList();
      if (streetCity.isEmpty) {
        final example = pcHouse.first;
        return _warn(stop,
            'Postcode en huisnummer bestaan, maar straat/plaats wijkt af. '
            'PDOK: ${example['straatnaam'] ?? '?'} '
            '${example['huisnummer'] ?? '?'} '
            '${example['woonplaatsnaam'] ?? '?'}.');
      }

      // Dedupe identical address variants if the API returned the same variant
      // through more than one matching document.
      final variants = <String, Map<String, dynamic>>{};
      for (final d in streetCity) {
        variants.putIfAbsent(_pdokSuffix(d), () => d);
      }
      final suffix = _requestedSuffix(stop);
      Map<String, dynamic>? found;

      if (suffix != null) {
        found = variants[suffix];
        if (found == null) {
          final available = variants.values.map(_readableSuffix).toList()..sort();
          return _warn(stop,
              'Basisadres bestaat, maar toevoeging "${stop.addition.isNotEmpty ? stop.addition : stop.note}" '
              'komt niet exact overeen met PDOK. '
              'Geregistreerde toevoegingen: ${available.take(12).join(', ')}'
              '${available.length > 12 ? ', …' : ''}.');
        }
      } else if (variants.length == 1 && variants.containsKey('')) {
        found = variants[''];
      } else {
        final available = variants.values.map(_readableSuffix).toList()..sort();
        return _warn(stop,
            'Straat, postcode en huisnummer bestaan, maar de '
            'huisnummertoevoeging is niet bevestigd. '
            'PDOK vermeldt: ${available.take(12).join(', ')}'
            '${available.length > 12 ? ', …' : ''}. '
            'Controleer verdieping/toevoeging op het pakket.');
      }

      // Only a uniquely identified address gets a green status / GPS position.
      final selected = found;
      if (selected == null) {
        return _warn(stop, 'Adres niet eenduidig gevonden; controleer toevoeging.');
      }
      final point = RegExp(r'POINT\s*\(\s*(-?[\d.]+)\s+(-?[\d.]+)\s*\)')
          .firstMatch('${selected['centroide_ll'] ?? ''}');
      final lng = point == null ? null : _asDouble(point.group(1));
      final lat = point == null ? null : _asDouble(point.group(2));
      if (lat == null || lng == null || lat < 50 || lat > 54 ||
          lng < 3 || lng > 8) {
        return stop.copyWith(check: AddressCheck.verified,
            clearCoordinates: true,
            checkMessage: 'Exact adres gevonden in PDOK. '
                'Geen bruikbare GPS-coördinaten; controleer Maps.');
      }
      return stop.copyWith(check: AddressCheck.verified,
          latitude: lat, longitude: lng,
          checkMessage: 'Exacte BAG/PDOK-adresmatch inclusief toevoeging.');
    } catch (e) {
      return stop.copyWith(check: AddressCheck.offline,
          clearCoordinates: true,
          checkMessage: 'PDOK niet bereikbaar ($e). Probeer opnieuw.');
    }
  }
}
