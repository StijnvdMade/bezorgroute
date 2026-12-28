import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'ocr_table_parser.dart';

typedef Baseline = ({double y, double slope});

/// A small perspective model for a flat sheet. ML Kit provides the corners
/// of each line. Estimate tilt separately near the top and bottom, rejecting
/// short words and vertical text in the caller.
class TableGeometry {
  const TableGeometry(this.topSlope, this.changePerPixel);

  final double topSlope;
  final double changePerPixel;

  static double _median(List<double> values) {
    values.sort();
    return values[values.length ~/ 2];
  }

  factory TableGeometry.fit(Iterable<Baseline> lines, double width) {
    final usable = lines.where((line) => line.slope.abs() < .28).toList()
      ..sort((a, b) => a.y.compareTo(b.y));
    if (usable.length < 4) return const TableGeometry(0, 0);
    final half = usable.length ~/ 2;
    final upper = usable.take(half);
    final lower = usable.skip(half);
    double tilt(Iterable<Baseline> rows) =>
        _median(rows.map((r) => r.slope).toList());
    final a = tilt(upper);
    final b = tilt(lower);
    final distance = usable[half + half ~/ 2].y - usable[half ~/ 2].y;
    final change = distance > 0 ? (b - a) / distance : 0.0;
    if (change.abs() * width > .25) return TableGeometry(tilt(usable), 0);
    return TableGeometry(a - change * usable[half ~/ 2].y, change);
  }

  double _flat(double x, double y) =>
      (y - x * topSlope) / (1 + x * changePerPixel);
  double _original(double x, double y) =>
      y + x * (topSlope + changePerPixel * y);

  List<OcrCell> flatten(List<OcrCell> words) => [
    for (final w in words)
      OcrCell(w.text, w.left, _flat(w.x, w.top), w.right, _flat(w.x, w.bottom)),
  ];

  /// Rectify only an uncertain row, without resizing the full photograph.
  img.Image? crop(img.Image photo, RowBand row) {
    final left = row.left.clamp(0, photo.width - 1).toDouble();
    final right = row.right.clamp(0, photo.width - 1).toDouble();
    final width = right - left;
    if (width < 80 || row.pitch < 6) return null;
    img.Point point(double x, double offset) {
      final center = row.y + (x - row.left) * row.slope;
      final y = _original(x, center + offset * row.pitch);
      return img.Point(x, y.clamp(0, photo.height - 1));
    }

    final scale = math.min(3.0, 2400 / width);
    return img.copyRectify(
      photo,
      topLeft: point(left, -.46),
      topRight: point(right, -.46),
      bottomLeft: point(left, .46),
      bottomRight: point(right, .46),
      interpolation: img.Interpolation.linear,
      toImage: img.Image(
        width: (scale * width).round(),
        height: math.max(8, (scale * row.pitch * .92).round()),
      ),
    );
  }
}
