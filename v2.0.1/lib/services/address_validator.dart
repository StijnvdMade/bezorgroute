import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/stop.dart';
import '../models/address_parts.dart';

enum LookupError { invalid, offline, incomplete, noMatch, ambiguous }

typedef LookupResult = ({List<DeliveryStop> matches, LookupError? error});

/// BAG/PDOK validation. A postcode+house match is NOT necessarily a unique
/// delivery address: Dutch flat numbers and house-letter suffixes matter.
class AddressValidator {
  AddressValidator({this._client});

  final http.Client? _client;

  // Locatieserver v3.1 accepts at most 50 rows per request. A single
  // postcode/number pair can still have multiple pages of apartment numbers.
  static const _pageSize = 50;
  static const _maxPages = 10;

  Future<List<Map<String, dynamic>>?> _fetchAddresses(
    String postcode,
    String house,
  ) async {
    final docs = <Map<String, dynamic>>[];
    int? expected;
    for (var page = 0; page < _maxPages; page++) {
      // Solr joins bare search terms with OR. Require both fields, leaving
      // suffixes out so we can compare all registered variants locally.
      final uri = Uri.https(
        'api.pdok.nl',
        '/bzk/locatieserver/search/v3_1/free',
        {
          'q': 'postcode:$postcode AND huisnummer:$house',
          'fq': 'type:adres',
          'rows': '$_pageSize',
          'start': '${docs.length}',
          'fl':
              'type,postcode,huisnummer,straatnaam,woonplaatsnaam,'
              'huisletter,huisnummertoevoeging,centroide_ll',
        },
      );
      const headers = {'Accept': 'application/json'};
      final response =
          await (_client?.get(uri, headers: headers) ??
                  http.get(uri, headers: headers))
              .timeout(const Duration(seconds: 9));
      if (response.statusCode != 200) {
        throw http.ClientException('HTTP ${response.statusCode}');
      }
      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final result = json['response'] as Map<String, dynamic>;
      final batch = result['docs'] as List<dynamic>;
      final count = result['numFound'] as int? ?? batch.length;
      expected ??= count;
      // Never use an incomplete or changing set to confirm a unique address.
      if (result['numFoundExact'] == false ||
          (result['start'] ?? 0) != docs.length ||
          count != expected ||
          count > _maxPages * _pageSize ||
          docs.length + batch.length > count ||
          (batch.isEmpty && docs.length < count)) {
        return null;
      }
      docs.addAll(batch.cast<Map<String, dynamic>>());
      if (docs.length == count) return docs;
    }
    return null;
  }

  static String _normalize(String input) => input
      .toLowerCase()
      .replaceAll(RegExp(r'\([^)]*\)'), '')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');

  static double? _asDouble(dynamic x) =>
      x is num ? x.toDouble() : double.tryParse('$x');

  static String _pdokSuffix(Map<String, dynamic> doc) => AddressParts.suffixKey(
    '${doc['huisletter'] ?? ''}${doc['huisnummertoevoeging'] ?? ''}',
  );

  static String _readableSuffix(Map<String, dynamic> doc) {
    final value = _pdokSuffix(doc);
    return value.isEmpty ? '(zonder)' : value.toUpperCase();
  }

  static bool _validQuery(String pc, String house) =>
      RegExp(r'^[1-9]\d{3}[A-Z]{2}$').hasMatch(pc) &&
      RegExp(r'^[1-9]\d{0,4}$').hasMatch(house);

  static bool _matches(Map<String, dynamic> doc, String pc, String house) =>
      doc['type'] == 'adres' &&
      _normalize('${doc['postcode'] ?? ''}') == _normalize(pc) &&
      int.tryParse('${doc['huisnummer'] ?? ''}') == int.parse(house);

  /// Present every exact BAG variant to the driver, never guess a suffix.
  /// Only the postcode and base number leave the device.
  Future<LookupResult> lookup(DeliveryStop input) async {
    LookupResult fail(LookupError error) => (matches: const [], error: error);
    final pc = input.postcode.replaceAll(RegExp(r'\s'), '').toUpperCase();
    final house = input.house.trim();
    if (!_validQuery(pc, house) || input.isHub) {
      return fail(LookupError.invalid);
    }
    try {
      final docs = await _fetchAddresses(pc, house);
      if (docs == null) return fail(LookupError.incomplete);
      final options = <String, DeliveryStop>{};
      for (final doc in docs) {
        if (!_matches(doc, pc, house)) continue;
        final street = doc['straatnaam'];
        final city = doc['woonplaatsnaam'];
        if (street is! String || city is! String) {
          return fail(LookupError.incomplete);
        }
        final letter = '${doc['huisletter'] ?? ''}'.trim();
        final extra = '${doc['huisnummertoevoeging'] ?? ''}'.trim();
        final suffix = extra.isEmpty
            ? letter
            : letter.isNotEmpty || RegExp(r'^\d').hasMatch(extra)
            ? '$letter-$extra'
            : extra;
        if (input.addition.isNotEmpty &&
            AddressParts.suffixKey(input.addition) !=
                AddressParts.suffixKey(suffix)) {
          continue;
        }
        final candidate = input.copyWith(
          street: street.trim(),
          house: house,
          postcode: pc,
          city: city.trim(),
          addition: suffix,
          clearCoordinates: true,
        );
        if (!candidate.hasBasicAddress) return fail(LookupError.incomplete);
        final key = candidate.fullAddress.toLowerCase();
        final found = _confirmed(candidate, doc);
        final previous = options[key];
        if (previous != null &&
            (previous.latitude != found.latitude ||
                previous.longitude != found.longitude)) {
          return fail(LookupError.ambiguous);
        }
        options[key] = found;
      }
      if (options.isEmpty) return fail(LookupError.noMatch);
      final matches = options.values.toList()
        ..sort((a, b) => a.displayAddress.compareTo(b.displayAddress));
      return (matches: matches, error: null);
    } catch (_) {
      return fail(LookupError.offline);
    }
  }

  static DeliveryStop _warn(
    DeliveryStop stop,
    String message, [
    AddressCheck reason = AddressCheck.mismatch,
  ]) => stop.copyWith(
    check: reason,
    checkMessage: message,
    clearCoordinates: true,
  );

  Future<DeliveryStop> check(DeliveryStop stop) async {
    if (stop.isHub) {
      return _warn(
        stop,
        'Hub: bestemming handmatig controleren.',
        AddressCheck.warning,
      );
    }
    if (!_validQuery(stop.postcode.toUpperCase(), stop.house) ||
        stop.street.trim().isEmpty ||
        stop.city.trim().isEmpty) {
      return _warn(
        stop,
        'Postcode, straat, huisnummer of woonplaats ontbreekt.',
      );
    }

    try {
      final docs = await _fetchAddresses(
        stop.postcode.toUpperCase(),
        stop.house,
      );
      if (docs == null) {
        return _warn(
          stop,
          'PDOK gaf geen volledig resultaat. Probeer opnieuw.',
          AddressCheck.warning,
        );
      }
      final addresses = docs
          .where((d) => '${d['type'] ?? ''}'.toLowerCase() == 'adres')
          .toList();
      if (addresses.isEmpty) {
        return _warn(
          stop,
          'Geen adresresultaat bij PDOK voor ${stop.postcode} ${stop.house}. '
          'Controleer postcode en huisnummer.',
        );
      }

      final pcHouse = addresses
          .where((d) => _matches(d, stop.postcode, stop.house))
          .toList();
      if (pcHouse.isEmpty) {
        return _warn(
          stop,
          'Geen combinatie postcode + huisnummer gevonden in PDOK. '
          'Controleer ${stop.postcode} ${stop.house}.',
        );
      }

      final streetCity = pcHouse
          .where(
            (d) =>
                _normalize('${d['straatnaam'] ?? ''}') ==
                    _normalize(stop.street) &&
                _normalize('${d['woonplaatsnaam'] ?? ''}') ==
                    _normalize(stop.city),
          )
          .toList();
      if (streetCity.isEmpty) {
        final example = pcHouse.first;
        return _warn(
          stop,
          'Postcode en huisnummer bestaan, maar straat/plaats wijkt af. '
          'PDOK: ${example['straatnaam'] ?? '?'} '
          '${example['huisnummer'] ?? '?'} '
          '${example['woonplaatsnaam'] ?? '?'}.',
        );
      }

      // Dedupe identical address variants if the API returned the same variant
      // through more than one matching document.
      final variants = <String, Map<String, dynamic>>{};
      final ambiguous = <String>{};
      for (final d in streetCity) {
        final key = _pdokSuffix(d);
        final previous = variants.putIfAbsent(key, () => d);
        if (previous['centroide_ll'] != d['centroide_ll']) ambiguous.add(key);
      }
      final suffix = AddressParts.suffixKey(
        stop.suffix.isEmpty
            ? AddressParts.legacySuffix(stop.note)
            : stop.suffix,
      );
      if (ambiguous.contains(suffix)) {
        return _warn(
          stop,
          'Meerdere locaties bij dit adres. Controleer de bestemming.',
          AddressCheck.ambiguous,
        );
      }
      Map<String, dynamic>? found;

      if (suffix.isNotEmpty) {
        found = variants[suffix];
        if (found == null) {
          final available = variants.values.map(_readableSuffix).toList()
            ..sort();
          return _warn(
            stop,
            'Basisadres bestaat, maar toevoeging "${stop.suffix.isNotEmpty ? stop.suffix : stop.note}" '
            'komt niet exact overeen met PDOK. '
            'Geregistreerde toevoegingen: ${available.take(12).join(', ')}'
            '${available.length > 12 ? ', …' : ''}.',
            AddressCheck.baseOnly,
          );
        }
      } else if (variants.length == 1 && variants.containsKey('')) {
        found = variants[''];
      } else {
        final available = variants.values.map(_readableSuffix).toList()..sort();
        return _warn(
          stop,
          'Straat, postcode en huisnummer bestaan, maar de '
          'huisnummertoevoeging is niet bevestigd. '
          'PDOK vermeldt: ${available.take(12).join(', ')}'
          '${available.length > 12 ? ', …' : ''}. '
          'Controleer verdieping/toevoeging op het pakket.',
          variants.length > 1 ? AddressCheck.ambiguous : AddressCheck.baseOnly,
        );
      }

      // Only a uniquely identified address gets a green status / GPS position.
      final selected = found;
      if (selected == null) {
        return _warn(
          stop,
          'Adres niet eenduidig gevonden; controleer toevoeging.',
        );
      }
      return _confirmed(stop, selected);
    } catch (_) {
      return stop.copyWith(
        check: AddressCheck.offline,
        clearCoordinates: true,
        checkMessage: 'PDOK tijdelijk niet bereikbaar of ongeldig antwoord. Probeer opnieuw.',
      );
    }
  }

  static DeliveryStop _confirmed(
    DeliveryStop stop,
    Map<String, dynamic> selected,
  ) {
    final point = RegExp(r'POINT\s*\(\s*(-?[\d.]+)\s+(-?[\d.]+)\s*\)')
        .firstMatch('${selected['centroide_ll'] ?? ''}');
    final lng = point == null ? null : _asDouble(point.group(1));
    final lat = point == null ? null : _asDouble(point.group(2));
    if (lat == null ||
        lng == null ||
        lat < 50 ||
        lat > 54 ||
        lng < 3 ||
        lng > 8) {
      return stop.copyWith(
        check: AddressCheck.verified,
        clearCoordinates: true,
        checkMessage:
            'Exact adres gevonden in PDOK. '
            'Geen bruikbare GPS-coördinaten; controleer Maps.',
      );
    }
    return stop.copyWith(
      check: AddressCheck.verified,
      latitude: lat,
      longitude: lng,
      checkMessage: 'Exacte BAG/PDOK-adresmatch inclusief toevoeging.',
    );
  }
}
