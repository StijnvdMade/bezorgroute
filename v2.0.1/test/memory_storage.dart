import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/route_storage.dart';

class MemoryStorage extends RouteStorage {
  List<DeliveryStop> data = [];
  @override
  Future<List<DeliveryStop>> load() async => [...data];
  @override
  Future<void> replace(List<DeliveryStop> stops) async => data = [...stops];
  @override
  Future<void> insertNewStops(List<DeliveryStop> stops) async {
    if (stops.any((s) => data.any((old) => old.number == s.number))) {
      throw StateError('Duplicate stop number');
    }
    data = [...data, ...stops]..sort((a, b) => a.number.compareTo(b.number));
  }

  @override
  Future<void> save(DeliveryStop stop) async {
    final index = data.indexWhere((s) => s.number == stop.number);
    if (index < 0) {
      data.add(stop);
      data.sort((a, b) => a.number.compareTo(b.number));
    } else {
      data[index] = stop;
    }
  }
}
