import 'dart:ffi';
import 'dart:io';

import 'package:bezorgroute/models/stop.dart';
import 'package:bezorgroute/services/multi_page_route.dart';
import 'package:bezorgroute/services/route_batch.dart';
import 'package:bezorgroute/services/route_parser.dart';
import 'package:bezorgroute/services/route_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart';

void _initSqlite() {
  // Linux runners may have only the versioned SQLite runtime library.
  open.overrideFor(
    OperatingSystem.linux,
    () => DynamicLibrary.open('libsqlite3.so.0'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Opslaan, heropenen, pagina toevoegen en rollback op conflict',
    () async {
      sqfliteFfiInit();
      databaseFactory = createDatabaseFactoryFfi(ffiInit: _initSqlite);
      final directory = await Directory.systemTemp.createTemp(
        'bezorgroute_test_',
      );
      await databaseFactory.setDatabasesPath(directory.path);
      addTearDown(() => directory.delete(recursive: true));
      String page(int from, int to) => [
        for (var n = from; n <= to; n++)
          '$n 12:45 Fictiefpad $n-3hg, 1234ZZ, Testplaats 2',
      ].join('\n');

      final first = RouteStorage();
      final list = RouteParser.parse(page(1, 41)).stops;
      await first.replace(RouteProgress.complete(list, [1, 2, 3]));
      await first.save(list[3].copyWith(state: StopState.skipped));
      await (await first.db).close();

      final second = RouteStorage();
      final restored = await second.load();
      final combined = MultiPageRoute.merge([
        RouteParser.parse(page(39, 62)),
      ], existing: restored);
      expect(combined.repeatedStops, [39, 40, 41]);
      await second.insertNewStops(combined.report.stops.skip(41).toList());
      await expectLater(
        second.insertNewStops([
          RouteParser.parse(page(63, 63)).stops.single,
          list.first,
        ]),
        throwsA(isA<DatabaseException>()),
      );
      await (await second.db).close();

      final last = RouteStorage();
      final saved = await last.load();
      expect(saved.length, 62);
      expect(saved[0].state, StopState.delivered);
      expect(saved[3].state, StopState.skipped);
      expect(saved.last.addition, '-3hg');
      expect(
        RouteBatch.next(saved, [], 10).map((s) => s.number),
        List.generate(10, (i) => i + 5),
      );
      await last.replace([]);
      expect(await last.load(), isEmpty);
      await (await last.db).close();
    },
  );
}
