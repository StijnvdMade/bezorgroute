import 'dart:convert';

import 'address_parts.dart';

enum StopState { open, delivered, skipped }

enum AddressCheck {
  unchecked,
  verified,
  warning,
  baseOnly,
  ambiguous,
  mismatch,
  offline,
  manuallyConfirmed,
}

class DeliveryStop {
  const DeliveryStop({
    required this.number,
    required this.street,
    required this.house,
    required this.postcode,
    required this.city,
    this.addition = '',
    this.floor = '',
    this.note = '',
    this.time = '',
    this.boxes,
    this.isHub = false,
    this.state = StopState.open,
    this.check = AddressCheck.unchecked,
    this.latitude,
    this.longitude,
    this.checkMessage = '',
    this.sourceLine = '',
  });

  final int number;
  final String street;
  final String house;
  final String addition;
  final String floor;
  final String postcode;
  final String city;
  final String note;
  final String time;
  final int? boxes;
  final bool isHub;
  final StopState state;
  final AddressCheck check;
  final double? latitude;
  final double? longitude;
  final String checkMessage;
  final String sourceLine;

  bool get isReady =>
      check == AddressCheck.verified || check == AddressCheck.manuallyConfirmed;
  bool get scanConflict => checkMessage.startsWith('OCR:');
  bool get canConfirm =>
      !scanConflict && (isHub ? street.trim().isNotEmpty : hasBasicAddress);
  bool get hasCoordinates => latitude != null && longitude != null;
  bool get hasBasicAddress =>
      street.trim().isNotEmpty &&
      RegExp(r'^[1-9]\d{0,4}$').hasMatch(house) &&
      RegExp(r'^[1-9]\d{3}[A-Z]{2}$').hasMatch(postcode) &&
      city.trim().isNotEmpty &&
      !RegExp(r'\b[1-9]\d{3}\s*[A-Za-z]{2}\b').hasMatch(city) &&
      !fullAddress.contains('|');
  String get suffix => [addition, floor].where((v) => v.isNotEmpty).join(' ');
  String get housePart {
    if (suffix.isEmpty) return house;
    final separator = RegExp(r'^([a-zA-Z]$|[-/])').hasMatch(suffix) ? '' : ' ';
    return '$house$separator$suffix';
  }

  String get fullAddress {
    if (isHub) {
      if (postcode.length == 6 && city.isNotEmpty && house.isNotEmpty) {
        return '$street $housePart, ${postcode.substring(0, 4)} ${postcode.substring(4)} $city';
      }
      return [
        '$street $housePart'.trim(),
        postcode,
        city,
      ].where((s) => s.isNotEmpty).join(', ');
    }
    return '$street $housePart, $postcode, $city, Nederland'.trim();
  }

  String get displayAddress =>
      isHub ? fullAddress : '$street $housePart, $postcode $city';
  String get mapsDestination => hasCoordinates && check == AddressCheck.verified
      ? '$latitude,$longitude'
      : fullAddress;

  DeliveryStop copyWith({
    String? sourceLine,
    String? street,
    String? house,
    String? addition,
    String? floor,
    String? postcode,
    String? city,
    String? note,
    String? time,
    int? boxes,
    bool? isHub,
    StopState? state,
    AddressCheck? check,
    double? latitude,
    double? longitude,
    String? checkMessage,
    bool clearCoordinates = false,
    bool clearBoxes = false,
  }) => DeliveryStop(
    number: number,
    street: street ?? this.street,
    house: house ?? this.house,
    addition: addition ?? this.addition,
    floor: floor ?? this.floor,
    postcode: postcode ?? this.postcode,
    city: city ?? this.city,
    note: note ?? this.note,
    time: time ?? this.time,
    boxes: clearBoxes ? null : (boxes ?? this.boxes),
    isHub: isHub ?? this.isHub,
    state: state ?? this.state,
    check: check ?? this.check,
    latitude: clearCoordinates ? null : (latitude ?? this.latitude),
    longitude: clearCoordinates ? null : (longitude ?? this.longitude),
    checkMessage: checkMessage ?? this.checkMessage,
    sourceLine: sourceLine ?? this.sourceLine,
  );

  Map<String, dynamic> toJson() => {
    'number': number,
    'street': street,
    'house': house,
    'addition': addition,
    'floor': floor,
    'postcode': postcode,
    'city': city,
    'note': note,
    'time': time,
    'boxes': boxes,
    'isHub': isHub,
    'state': state.name,
    'check': check.name,
    'latitude': latitude,
    'longitude': longitude,
    'checkMessage': checkMessage,
    'sourceLine': sourceLine,
  };

  factory DeliveryStop.fromJson(Map<String, dynamic> json) {
    final note = (json['note'] ?? '').toString();
    final legacy = !json.containsKey('floor') && (json['addition'] ?? '') == ''
        ? AddressParts.legacySuffix(note)
        : '';
    return DeliveryStop(
      number: (json['number'] as num).toInt(),
      street: (json['street'] ?? '').toString(),
      house: (json['house'] ?? '').toString(),
      floor: (json['floor'] ?? '').toString(),
      addition: legacy.isNotEmpty
          ? legacy
          : (json['addition'] ?? '').toString(),
      postcode: (json['postcode'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      note: legacy.isEmpty ? note : '',
      time: (json['time'] ?? '').toString(),
      boxes: (json['boxes'] as num?)?.toInt(),
      isHub: json['isHub'] == true,
      state: StopState.values.firstWhere(
        (v) => v.name == json['state'],
        orElse: () => StopState.open,
      ),
      check: AddressCheck.values.firstWhere(
        (v) => v.name == json['check'],
        orElse: () => AddressCheck.unchecked,
      ),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      checkMessage: (json['checkMessage'] ?? '').toString(),
      sourceLine: (json['sourceLine'] ?? '').toString(),
    );
  }

  String serialize() => jsonEncode(toJson());
  static DeliveryStop deserialize(String input) =>
      DeliveryStop.fromJson(jsonDecode(input) as Map<String, dynamic>);
}
