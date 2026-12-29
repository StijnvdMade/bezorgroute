import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/route_storage.dart';

class MemoryStorage extends RouteStorage {
  List<DeliveryStop> data = [];
  @override
  Future<List<DeliveryStop>> load() async => [...data];
  @override
  Future<void> replace(List<DeliveryStop> stops) async => data = [...stops];
  @override
  Future<void> save(DeliveryStop stop) async {
    data[data.indexWhere((s) => s.number == stop.number)] = stop;
  }
}
