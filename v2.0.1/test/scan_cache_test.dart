import 'dart:io';
import 'package:bezorgroute/services/scan_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Wis alleen tijdelijke scanbestanden', () async {
    final cache = await Directory.systemTemp.createTemp('testcache_');
    addTearDown(() => cache.delete(recursive: true));
    final work = await cache.createTemp('bezorgroute_ocr_');
    await File('${work.path}/rij.jpg').create();
    final other = await File('${cache.path}/origineel.jpg').create();
    final untouched = await File('${work.path}/ander.txt').create();
    expect(await ScanCache.clear(directory: cache), 1);
    expect(await ScanCache.clear(directory: cache), 0);
    expect(await other.exists(), isTrue);
    expect(await untouched.exists(), isTrue);
  });
}
