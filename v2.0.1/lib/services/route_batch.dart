import '../models/stop.dart';

/// Stable route order and batch membership, independent of the UI.
class RouteBatch {
  static List<DeliveryStop> openStops(List<DeliveryStop> stops) =>
      stops.where((s) => !s.isHub && s.state == StopState.open).toList()
        ..sort((a, b) => a.number.compareTo(b.number));

  static List<DeliveryStop> active(List<DeliveryStop> stops, List<int> ids) {
    final open = openStops(stops);
    final group = open.where((s) => ids.contains(s.number)).toList();
    // Inserting or reopening an earlier delivery invalidates a stale group.
    for (var i = 0; i < group.length; i++) {
      if (group[i].number != open[i].number) return [];
    }
    return group;
  }

  static List<DeliveryStop> next(
    List<DeliveryStop> stops,
    List<int> ids,
    int limit, {
    DeliveryStop? returnHub,
  }) {
    if (limit < 1) throw ArgumentError.value(limit);
    final current = active(stops, ids);
    final open = openStops(stops);
    final group = (current.isEmpty ? open : current).take(limit).toList();
    if (returnHub == null || group.isEmpty || group.length != open.length) {
      return group;
    }
    if (group.length < limit) return [...group, returnHub];
    // Keep the last delivery and return journey together without exceeding
    // the provider limit or changing a group already handed to Maps.
    if (current.isEmpty && limit > 1) group.removeLast();
    return group;
  }
}

/// Only explicitly opened deliveries can be completed in bulk.
class RouteProgress {
  static List<DeliveryStop> complete(
    List<DeliveryStop> stops,
    List<int> launched,
  ) {
    final active = RouteBatch.active(
      stops,
      launched,
    ).map((s) => s.number).toSet();
    return [
      for (final s in stops)
        if (active.contains(s.number))
          s.copyWith(state: StopState.delivered)
        else
          s,
    ];
  }

  static List<DeliveryStop> resume(List<DeliveryStop> stops, int number) {
    if (!stops.any((s) => !s.isHub && s.number == number)) {
      throw ArgumentError.value(number);
    }
    return [
      for (final s in stops)
        if (s.isHub)
          s
        else if (s.number >= number)
          s.copyWith(state: StopState.open)
        else if (s.state == StopState.skipped)
          s
        else
          s.copyWith(state: StopState.delivered),
    ];
  }
}
