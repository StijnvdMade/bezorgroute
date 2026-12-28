import 'dart:io';
import 'package:image_picker/image_picker.dart';

/// Delete only app-private working copies, never the source in the gallery.
class ScanCache {
  static Future<void> release(Iterable<XFile> photos) async {
    if (!Platform.isAndroid) return;
    final cache = Directory.systemTemp.absolute.path;
    for (final photo in photos) {
      try {
        final file = File(photo.path);
        final actual = await file.resolveSymbolicLinks();
        if (actual.startsWith('$cache/')) await file.delete();
      } on FileSystemException {
        // Already gone, or eligible for a later explicit cleanup.
      }
    }
  }

  /// Clean abandoned row crops and Android image_picker working copies.
  /// Only called on explicit request, never while a picker is active.
  static Future<int> clear({Directory? directory}) async {
    final cache = directory ?? Directory.systemTemp;
    final uuid = RegExp(
      r'^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}',
      caseSensitive: false,
    );
    final image = RegExp(
      r'\.(?:jpe?g|png|heic|heif|webp)$',
      caseSensitive: false,
    );
    var removed = 0;
    await for (final entry in cache.list(followLinks: false)) {
      final name = entry.path.split(Platform.pathSeparator).last;
      if (entry is File &&
          (name.startsWith('scaled_') || uuid.hasMatch(name)) &&
          image.hasMatch(name)) {
        await entry.delete();
        removed++;
      }
      if (entry is Directory &&
          (name.startsWith('bezorgroute_ocr_') ||
              uuid.firstMatch(name)?.group(0) == name)) {
        await for (final child in entry.list(followLinks: false)) {
          if (child is File && image.hasMatch(child.path)) {
            await child.delete();
            removed++;
          }
        }
        if (await entry.list().isEmpty) await entry.delete();
      }
    }
    return removed;
  }
}
