import 'package:flutter_test/flutter_test.dart';
import 'package:bezorgroute/services/ocr_table_parser.dart';

void main() {
  OcrCell c(String text, double x, double y, {double w = 28, double h = 12}) =>
      OcrCell(text, x, y, x + w, y + h);

  test('48 bezorgregels + hub + 6 blanco voorgedrukte regels', () {
    final tokens = <OcrCell>[
      c('STOP', 124, 45, w: 40),
      c('TIME', 240, 45, w: 45),
      c('ADDRESS', 310, 45, w: 72),
      c('BOXES', 802, 45, w: 60),
    ];
    for (var n = 1; n <= 55; n++) {
      final y = 70.0 + n * 21.0;
      tokens.add(c('$n', 143, y, w: 15));
      if (n >= 50) continue; // Niet als bezorgstop meetellen.
      final hour = 15 + ((n - 1) ~/ 10);
      final minute = (n * 4) % 60;
      tokens.add(
        c(
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
          240,
          y + 1,
          w: 44,
        ),
      );
      if (n == 49) {
        tokens.add(c('Hub', 310, y, w: 35));
        tokens.add(c('Diemen', 350, y, w: 58));
        continue;
      }
      tokens.add(c('Voorbeeldstraat', 310, y, w: 120));
      tokens.add(c('$n,', 436, y, w: 32));
      tokens.add(c('1816CK,', 482, y, w: 78));
      tokens.add(c('Alkmaar', 565, y, w: 75));
      tokens.add(c(n == 25 ? '2' : '1', 836, y + .5, w: 11));
    }
    // ML Kit levert blokken soms kolomsgewijs of in willekeurige volgorde.
    tokens.sort((a, b) => b.left.compareTo(a.left));
    final result = OcrTableParser.parse(tokens);
    expect(result.deliveryCount, 48);
    expect(result.stops.length, 49);
    expect(result.estimatedStopCount, 48);
    expect(result.knownBoxes, 49);
    expect(result.unknownBoxes, 0);
    expect(result.stops.last.isHub, true);
    expect(result.stops.last.number, 49);
    expect(result.stops[19].postcode, '1816CK');
    expect(result.stops[24].boxes, 2);
    expect(result.stops.any((s) => s.number >= 50), false);
  });

  test(
    'een ontbrekende BOXES-cel geeft geen nieuwe stop en geen verzonnen doos',
    () {
      final tokens = <OcrCell>[
        c('STOP', 120, 10),
        c('TIME', 240, 10),
        c('ADDRESS', 320, 10),
        c('BOXES', 830, 10),
        c('1', 130, 40),
        c('15:00', 240, 40),
        c('Teststraat', 320, 40),
        c('3,', 425, 40),
        c('1234AB,', 470, 40),
        c('Amsterdam', 560, 40),
        c('2', 850, 40),
        c('2', 130, 62),
        c('15:05', 240, 62),
        c('Andereweg', 320, 62),
        c('7,', 425, 62),
        c('1234AC,', 470, 62),
        c('Amsterdam', 560, 62),
      ];
      final result = OcrTableParser.parse(tokens);
      expect(result.deliveryCount, 2);
      expect(result.knownBoxes, 2);
      expect(result.unknownBoxes, 1);
      expect(result.stops.last.boxes, isNull);
    },
  );

  test('als stopnummer 2 ontbreekt wordt het verschil gemeld', () {
    final tokens = <OcrCell>[
      c('STOP', 120, 10),
      c('TIME', 240, 10),
      c('ADDRESS', 320, 10),
      c('BOXES', 830, 10),
    ];
    for (final n in [1, 3]) {
      final y = n * 23.0 + 40;
      tokens.addAll([
        c('$n', 130, y),
        c('15:00', 240, y),
        c('Teststraat', 320, y),
        c('3,', 425, y),
        c('1234AB,', 470, y),
        c('Amsterdam', 560, y),
        c('1', 850, y),
      ]);
    }
    final result = OcrTableParser.parse(tokens);
    expect(result.deliveryCount, 2);
    expect(result.estimatedStopCount, 3);
    expect(result.warnings.any((w) => w.contains('Stop 2 ontbreekt')), isTrue);
  });

  test(
    'ontbrekend stopnummer wordt via vaste rijafstand hersteld zonder adresmix',
    () {
      final tokens = <OcrCell>[
        c('STOP', 125, 40, w: 38),
        c('TIME', 236, 40, w: 45),
        c('ADDRESS', 313, 40, w: 72),
        c('BOXES', 826, 40, w: 50),
      ];
      for (var n = 1; n <= 8; n++) {
        final y = 55.0 + n * 22;
        // Van rij 4 is alleen het stopnummer zelf onleesbaar; alle andere
        // gegevens moeten binnen hun eigen rij blijven.
        if (n != 4) tokens.add(c('$n', 141, y, w: 12));
        tokens.addAll([
          c('15:${(n * 3).toString().padLeft(2, '0')}', 236, y, w: 46),
          c(
            n == 3
                ? 'Bergerweg'
                : n == 4
                ? 'Irenelaan'
                : 'Andereweg',
            314,
            y,
            w: 95,
          ),
          c(
            n == 3
                ? '98,'
                : n == 4
                ? '19,'
                : '$n,',
            414,
            y,
            w: 28,
          ),
          c(
            n == 3
                ? '1817MN,'
                : n == 4
                ? '1862EB,'
                : '1816CK,',
            450,
            y,
            w: 76,
          ),
          c(n == 4 ? 'Bergen' : 'Alkmaar', 532, y, w: 68),
          c('1', 840, y, w: 12),
        ]);
      }
      final report = OcrTableParser.parse(tokens.reversed.toList());
      expect(report.deliveryCount, 8);
      expect(report.stops[2].postcode, '1817MN');
      expect(report.stops[3].postcode, '1862EB');
      expect(report.stops[2].street, 'Bergerweg');
      expect(report.stops[3].street, 'Irenelaan');
      expect(report.stops[3].boxes, 1);
      expect(
        report.warnings.any((w) => w.contains('Stop 4: stopnummer afgeleid')),
        true,
      );
    },
  );

  test('ontbrekende hele rij wordt niet bij de vorige gevoegd', () {
    final tokens = <OcrCell>[
      c('STOP', 125, 10),
      c('TIME', 240, 10),
      c('ADDRESS', 315, 10),
      c('BOXES', 830, 10),
    ];
    for (var n = 1; n <= 6; n++) {
      final y = 30.0 + n * 23;
      if (n == 4) continue;
      tokens.addAll([
        c('$n', 135, y, w: 14),
        c('15:00', 240, y, w: 45),
        c(
          n == 3
              ? 'Bergerweg'
              : n == 5
              ? 'Luiveland'
              : 'Andereweg',
          315,
          y,
          w: 105,
        ),
        c('$n,', 430, y, w: 25),
        c('1816CK,', 470, y, w: 70),
        c('Alkmaar', 560, y, w: 80),
        c('1', 840, y, w: 12),
      ]);
    }
    final report = OcrTableParser.parse(tokens);
    expect(report.deliveryCount, 5);
    expect(report.stops.any((s) => s.number == 4), false);
    expect(report.stops.firstWhere((s) => s.number == 3).street, 'Bergerweg');
    expect(report.stops.firstWhere((s) => s.number == 5).street, 'Luiveland');
    expect(report.warnings.any((w) => w.contains('Stop 4 ontbreekt')), true);
  });

  test('twee postcodes binnen één rij markeert die stop als onveilig', () {
    final tokens = <OcrCell>[
      c('STOP', 125, 10),
      c('TIME', 240, 10),
      c('ADDRESS', 315, 10),
      c('BOXES', 830, 10),
    ];
    for (var n = 1; n <= 3; n++) {
      final y = 30.0 + n * 23;
      tokens.addAll([
        c('$n', 135, y, w: 14),
        c('15:00', 240, y, w: 45),
        c('Teststraat', 315, y, w: 100),
        c('$n,', 430, y, w: 22),
        c('1816CK,', 463, y, w: 68),
        if (n == 2) c('1862EB,', 544, y, w: 68),
        c('Alkmaar', 635, y, w: 75),
        c('1', 840, y, w: 12),
      ]);
    }
    final report = OcrTableParser.parse(tokens);
    expect(report.deliveryCount, 3);
    expect(report.stops[1].checkMessage.startsWith('OCR:'), true);
    expect(report.warnings.any((w) => w.contains('meerdere postcodes')), true);
  });
}
