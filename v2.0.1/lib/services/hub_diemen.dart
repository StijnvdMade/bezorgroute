import '../models/address_parts.dart';
import '../models/stop.dart';

/// Resolve the printed marker at display/launch time. Keep the original row
/// intact for overlap detection, backup, edits and turning the option off.
class HubDiemen {
  static const defaultAddress = 'Weesperstraat 124, 1112 AP Diemen';

  static final _label = RegExp(
    r'^(?:hub[\s:–-]+)?diemen[.]?$',
    caseSensitive: false,
  );
  static final _address = RegExp(
    r'^([^,|\r\n]+),\s*([1-9]\d{3})\s*([a-zA-Z]{2})[ ,]+([^,|\r\n\d]+)$',
  );

  static bool isLast(List<DeliveryStop> stops) {
    if (stops.isEmpty) return false;
    final last = stops.last;
    return last.isHub &&
        last.state == StopState.open &&
        !last.scanConflict &&
        _label.hasMatch(last.fullAddress.trim());
  }

  static (AddressParts, String, String)? _parse(String text) {
    if (text.length > 180) return null;
    final match = _address.firstMatch(text.trim());
    if (match == null) return null;
    final parts = AddressParts.parse(match[1]!.trim());
    final city = match[4]!.trim();
    final letters = RegExp(r'\p{L}', unicode: true);
    if (parts == null ||
        !letters.hasMatch(parts.street) ||
        parts.house.startsWith('0') ||
        parts.note.isNotEmpty ||
        !letters.hasMatch(city)) {
      return null;
    }
    return (parts, '${match[2]}${match[3]!.toUpperCase()}', city);
  }

  static bool validAddress(String text) => _parse(text) != null;

  static DeliveryStop? destination(List<DeliveryStop> stops, String address) {
    if (!isLast(stops)) return null;
    final parsed = _parse(address);
    if (parsed == null) return null;
    final (parts, postcode, city) = parsed;
    return stops.last.copyWith(
      street: parts.street,
      house: parts.house,
      addition: parts.addition,
      floor: parts.floor,
      postcode: postcode,
      city: city,
      clearBoxes: true,
      clearCoordinates: true,
      check: AddressCheck.manuallyConfirmed,
      checkMessage: '',
    );
  }
}
