import 'package:flutter_test/flutter_test.dart';
import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/route_batch.dart';

void main() {
  final stops = List.generate(
    15,
    (i) => DeliveryStop(
      number: i + 1,
      street: 'Teststraat',
      house: '1',
      postcode: '1234AB',
      city: 'Testplaats',
    ),
  );
  test('next group skips delivered, skipped and hub; preserves order', () {
    final list = [...stops];
    list[0] = list[0].copyWith(state: StopState.delivered);
    list[2] = list[2].copyWith(state: StopState.skipped);
    list[4] = list[4].copyWith(isHub: true);
    expect(
      RouteBatch.next(list.reversed.toList(), [], 4).map((s) => s.number),
      [2, 4, 6, 7],
    );
  });
  test('partial completion never pulls in the next group', () {
    final list = [...stops];
    final ids = RouteBatch.next(list, [], 10).map((s) => s.number).toList();
    list[0] = list[0].copyWith(state: StopState.delivered);
    list[1] = list[1].copyWith(state: StopState.skipped);
    expect(RouteBatch.active(list, ids).map((s) => s.number), [
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
    ]);
    expect(RouteBatch.next(list, ids, 10).last.number, 10);
    for (var i = 2; i < 10; i++) {
      list[i] = list[i].copyWith(state: StopState.delivered);
    }
    expect(RouteBatch.next(list, ids, 10).first.number, 11);
  });
}
