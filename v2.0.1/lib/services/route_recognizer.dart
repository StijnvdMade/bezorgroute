import 'route_parser.dart';

/// The recognition contract. A future on-device model can implement this
/// interface without changing navigation, persistence or the review screen.
abstract interface class RouteRecognizer {
  Future<ParseReport> recognize(String filePath);
}
