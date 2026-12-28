import '../models/stop.dart';

/// Stable route order and batch membership, independent of the UI.
class RouteBatch {
  static List<DeliveryStop> openStops(List<DeliveryStop> stops) => stops
      .where((s) => !s.isHub && s.state == StopState.open).toList()
      ..sort((a, b) => a.number.compareTo(b.number));

  static List<DeliveryStop> active(List<DeliveryStop> stops, List<int> ids) =>
      openStops(stops).where((s) => ids.contains(s.number)).toList();

  static List<DeliveryStop> next(List<DeliveryStop> stops, List<int> ids, int limit) {
    if (limit < 1) throw ArgumentError.value(limit);
    final current = active(stops, ids);
    return (current.isEmpty ? openStops(stops) : current).take(limit).toList();
  }
}
