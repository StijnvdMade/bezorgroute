import 'package:bezorgroute/services/ocr_table_parser.dart';
import 'package:bezorgroute/services/photo_ocr.dart';
import 'package:bezorgroute/services/table_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  for (final total in [41, 48, 55, 64]) {
    test(
      'Scheve tabel met $total rijen, perspectief, gat en onleesbare dozen',
      () {
        double slope(double y) => .042 + y * .000035;
        final geometry = TableGeometry.fit([
          for (var y = 0.0; y < 1800; y += 24) (y: y, slope: slope(y)),
        ], 1000);
        final words = <OcrCell>[];
        void cell(String text, double x, double y, double w) {
          final center = y + slope(y) * (x + w / 2);
          words.add(OcrCell(text, x, center - 6, x + w, center + 6));
        }

        cell('STOP', 100, 20, 45);
        cell('TIME', 205, 20, 55);
        cell('ADDRESS', 300, 20, 90);
        cell('BOXES', 850, 20, 65);
        for (var n = 1; n <= total; n++) {
          if (n == 12) continue;
          final y = 20.0 + n * 24;
          cell('$n', 110, y, 20);
          cell('15:00', 205, y, 55);
          cell('Fictiefpad $n, 1234ZZ, Proefdorp', 300, y, 350);
          if (n != 22) cell(n == 5 ? '3' : '1', 865, y, 15);
        }
        final bands = <RowBand>[];
        final report = OcrTableParser.parse(
          geometry.flatten(words.reversed.toList()),
          onRow: bands.add,
        );
        expect(report.deliveryCount, total - 1);
        expect(report.knownBoxes, total);
        expect(report.missingNumbers, [12]);
        expect(report.uncertainNumbers, contains(22));
        expect(bands.map((b) => b.number), contains(12));
        for (final s in report.stops) {
          expect(s.house, s.number.toString());
          expect(
            s.boxes,
            s.number == 22
                ? null
                : s.number == 5
                ? 3
                : 1,
          );
        }
        final band = bands.firstWhere((b) => b.number == 12);
        final image = img.Image(width: 1000, height: 1800);
        for (var x = 0; x < 1000; x++) {
          final y = (308 + slope(308) * x).round();
          img.drawLine(
            image,
            x1: x,
            x2: x,
            y1: y - 2,
            y2: y + 2,
            color: img.ColorRgb8(255, 255, 255),
          );
        }
        final rectified = geometry.crop(image, band)!;
        for (final x in [5, rectified.width ~/ 2, rectified.width - 5]) {
          expect(
            rectified.getPixel(x, rectified.height ~/ 2).r,
            greaterThan(200),
          );
        }
      },
    );
  }

  test('Losse rij moet het nummer en precies één adres bevestigen', () {
    const row = OcrCell(
      '12 15:02 Fictiefpad 12, 1234ZZ, Proefdorp 1',
      1,
      1,
      200,
      30,
    );
    expect(PhotoOcr.readSingleRow([row], 12), row.text);
    expect(PhotoOcr.readSingleRow([row], 13), isNull);
    expect(PhotoOcr.readSingleRow([row, row], 12), isNull);
  });
}
