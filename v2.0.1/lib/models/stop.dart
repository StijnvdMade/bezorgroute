import 'dart:convert';

enum StopState { open, delivered, skipped }

enum AddressCheck { unchecked, verified, warning, offline, manuallyConfirmed }

class DeliveryStop {
  const DeliveryStop({
    required this.number,
    required this.street,
    required this.house,
    required this.postcode,
    required this.city,
    this.addition = '',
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

  bool get isReady => check == AddressCheck.verified || check == AddressCheck.manuallyConfirmed;
  bool get hasCoordinates => latitude != null && longitude != null;
  bool get hasBasicAddress => street.isNotEmpty && house.isNotEmpty && postcode.isNotEmpty && city.isNotEmpty;
  String get fullAddress {
    if (isHub) return [street, city].where((s) => s.trim().isNotEmpty).join(', ');
    final housePart = [house, addition].where((s) => s.trim().isNotEmpty).join('');
    return '$street $housePart, $postcode, $city, Nederland'.trim();
  }
  String get displayAddress {
    if (isHub) return fullAddress;
    return '$street $house${addition.isEmpty ? '' : addition}, $postcode $city';
  }
  String get mapsDestination => hasCoordinates && check == AddressCheck.verified
      ? '$latitude,$longitude'
      : fullAddress;

  DeliveryStop copyWith({
    String? street, String? house, String? addition, String? postcode,
    String? city, String? note, String? time, int? boxes,
    bool? isHub, StopState? state, AddressCheck? check,
    double? latitude, double? longitude, String? checkMessage,
    bool clearCoordinates = false, bool clearBoxes = false,
  }) => DeliveryStop(
    number: number, street: street ?? this.street,
    house: house ?? this.house, addition: addition ?? this.addition,
    postcode: postcode ?? this.postcode, city: city ?? this.city,
    note: note ?? this.note, time: time ?? this.time,
    boxes: clearBoxes ? null : (boxes ?? this.boxes), isHub: isHub ?? this.isHub,
    state: state ?? this.state, check: check ?? this.check,
    latitude: clearCoordinates ? null : (latitude ?? this.latitude),
    longitude: clearCoordinates ? null : (longitude ?? this.longitude),
    checkMessage: checkMessage ?? this.checkMessage, sourceLine: sourceLine,
  );

  Map<String, dynamic> toJson() => {
    'number': number, 'street': street, 'house': house,
    'addition': addition, 'postcode': postcode, 'city': city,
    'note': note, 'time': time, 'boxes': boxes, 'isHub': isHub,
    'state': state.name, 'check': check.name,
    'latitude': latitude, 'longitude': longitude,
    'checkMessage': checkMessage, 'sourceLine': sourceLine,
  };

  factory DeliveryStop.fromJson(Map<String, dynamic> json) => DeliveryStop(
    number: (json['number'] as num).toInt(),
    street: (json['street'] ?? '').toString(),
    house: (json['house'] ?? '').toString(),
    addition: (json['addition'] ?? '').toString(),
    postcode: (json['postcode'] ?? '').toString(),
    city: (json['city'] ?? '').toString(),
    note: (json['note'] ?? '').toString(),
    time: (json['time'] ?? '').toString(),
    boxes: (json['boxes'] as num?)?.toInt(),
    isHub: json['isHub'] == true,
    state: StopState.values.firstWhere((v) => v.name == json['state'], orElse: () => StopState.open),
    check: AddressCheck.values.firstWhere((v) => v.name == json['check'], orElse: () => AddressCheck.unchecked),
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    checkMessage: (json['checkMessage'] ?? '').toString(),
    sourceLine: (json['sourceLine'] ?? '').toString(),
  );

  String serialize() => jsonEncode(toJson());
  static DeliveryStop deserialize(String input) => DeliveryStop.fromJson(jsonDecode(input) as Map<String, dynamic>);
}
