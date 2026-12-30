import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/stop.dart';

import 'dart:io';

import 'maps_service.dart';
import 'hub_diemen.dart';

class RouteStorage {
  Database? _database;

  Future<Database> get db async {
    if (_database != null) return _database!;
    final dbPath = '${await getDatabasesPath()}/bezorgroute_v1.db';
    _database = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE stops (number INTEGER PRIMARY KEY, payload TEXT NOT NULL)',
        );
      },
    );
    return _database!;
  }

  Future<List<DeliveryStop>> load() async {
    final rows = await (await db).query('stops', orderBy: 'number ASC');
    return rows
        .map((row) => DeliveryStop.deserialize(row['payload'] as String))
        .toList();
  }

  Future<void> replace(List<DeliveryStop> stops) async {
    await (await db).transaction((tx) async {
      await tx.delete('stops');
      for (final stop in stops) {
        await tx.insert('stops', {
          'number': stop.number,
          'payload': stop.serialize(),
        });
      }
    });
  }

  /// Voeg een achterkant atomair toe. Een bestaand nummer wordt NOOIT
  /// overschreven (belangrijk voor reeds afgeleverde stops).
  Future<void> insertNewStops(List<DeliveryStop> stops) async {
    await (await db).transaction((tx) async {
      for (final stop in stops) {
        await tx.insert('stops', {
          'number': stop.number,
          'payload': stop.serialize(),
        }, conflictAlgorithm: ConflictAlgorithm.abort);
      }
    });
  }

  Future<void> save(DeliveryStop stop) async {
    await (await db).insert('stops', {
      'number': stop.number,
      'payload': stop.serialize(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(int number) async {
    await (await db).delete('stops', where: 'number = ?', whereArgs: [number]);
  }
}

class RoutePreferences {
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();
  static Future<MapsProvider> provider() async {
    final value = (await _p).getString('maps_provider');
    return MapsProvider.values.firstWhere(
      (p) => p.name == value,
      orElse: () => Platform.isIOS ? MapsProvider.apple : MapsProvider.google,
    );
  }

  static Future<void> setProvider(MapsProvider value) async {
    await (await _p).setString('maps_provider', value.name);
  }

  static Future<int> batchSize(MapsProvider provider) async {
    final p = await _p;
    final value =
        p.getInt('batch_size_${provider.name}') ??
        (provider == MapsProvider.google ? p.getInt('batch_size') : null) ??
        provider.maxStops;
    return value.clamp(1, provider.maxStops).toInt();
  }

  static Future<void> setBatchSize(MapsProvider provider, int v) async {
    await (await _p).setInt(
      'batch_size_${provider.name}',
      v.clamp(1, provider.maxStops).toInt(),
    );
  }

  static Future<List<int>> launchedIds() async =>
      ((await _p).getStringList('launched_ids') ?? [])
          .map(int.tryParse)
          .whereType<int>()
          .toList();
  static Future<void> setLaunchedIds(List<int> ids) async {
    final ok = await (await _p).setStringList(
      'launched_ids',
      ids.map((n) => '$n').toList(),
    );
    if (!ok) throw StateError('Groep kon niet worden opgeslagen.');
  }

  static Future<String> languageCode() async =>
      (await _p).getString('language') ?? 'nl';
  static Future<void> setLanguageCode(String code) async {
    if (!await (await _p).setString('language', code)) {
      throw StateError('Language preference could not be saved.');
    }
  }

  // The old 'coords' flag was also written when saving unrelated settings.
  // Start with addresses until the driver explicitly opts in on this version.
  static Future<bool> navigateWithCoordinates() async =>
      (await _p).getBool('navigate_by_coordinates') ?? false;
  static Future<void> setNavigateWithCoordinates(bool v) async {
    if (!await (await _p).setBool('navigate_by_coordinates', v)) {
      throw StateError('Navigation preference could not be saved.');
    }
  }

  static Future<int?> expectedStops() async =>
      (await _p).getInt('expected_stops');
  static Future<int?> expectedBoxes() async =>
      (await _p).getInt('expected_boxes');
  static Future<void> setExpectedTotals(int? stops, int? boxes) async {
    final p = await _p;
    if (stops == null) {
      await p.remove('expected_stops');
    } else {
      await p.setInt('expected_stops', stops);
    }
    if (boxes == null) {
      await p.remove('expected_boxes');
    } else {
      await p.setInt('expected_boxes', boxes);
    }
  }

  static Future<bool> includeHub() async => (await _p).getBool('hub') ?? false;
  static Future<void> setIncludeHub(bool v) async {
    if (!await (await _p).setBool('hub', v)) {
      throw StateError('Could not save hub preference.');
    }
  }

  static Future<String> hubAddress() async =>
      (await _p).getString('hub_address') ?? HubDiemen.defaultAddress;
  static Future<void> setHubAddress(String value) async {
    if (!HubDiemen.validAddress(value)) throw const FormatException();
    if (!await (await _p).setString('hub_address', value.trim())) {
      throw StateError('Could not save hub address.');
    }
  }

  static Future<bool> autoPdok() async =>
      (await _p).getBool('auto_pdok') ?? true;
  // Routes from before the import switch must not be sent on first open.
  static Future<bool> resumePdok() async =>
      (await _p).getBool('auto_pdok') ?? false;
  static Future<void> setAutoPdok(bool enabled) async {
    if (!await (await _p).setBool('auto_pdok', enabled)) {
      throw StateError('Could not save PDOK preference.');
    }
  }
}
