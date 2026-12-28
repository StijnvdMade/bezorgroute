import 'package:flutter_test/flutter_test.dart';
import 'package:bezorgroute/services/route_parser.dart';

void main() {
  test(
    'parses number, time, postcode, city, boxes and extra delivery note',
    () {
      final report = RouteParser.parse('''
STOP TIME ADDRESS BOXES
1 15:00 Voorbeeldstraat 21, 1234AB, Amsterdam 1
2 15:04 Rijperweg 37 schuur, 1744HM, Sint Maarten 2
3 15:06 Kerkstraat 81A, 1738BJ, Waarland 1
4 20:10 Hub Diemen
''');
      expect(report.deliveryCount, 3);
      expect(report.knownBoxes, 4);
      expect(report.unknownBoxes, 0);
      expect(report.stops[0].postcode, '1234AB');
      expect(report.stops[1].note, 'schuur');
      expect(report.stops[1].house, '37');
      expect(report.stops[2].addition, 'A');
      expect(report.stops[3].isHub, isTrue);
    },
  );

  test('detects missing stop sequence and unknown boxes', () {
    final report = RouteParser.parse('''
1 15:00 Teststraat 3, 1234AB, Amsterdam 1
3 15:11 Testlaan 7, 1234AC, Amsterdam
''');
    expect(report.deliveryCount, 2);
    expect(report.unknownBoxes, 1);
    expect(report.warnings.any((w) => w.contains('Stop 2 ontbreekt')), isTrue);
  });

  test('leaves incomplete OCR rows for human correction', () {
    final report = RouteParser.parse('1 15:00 Waterweg 14, Alkmaar 1');
    expect(report.deliveryCount, 1);
    expect(report.stops.single.hasBasicAddress, isFalse);
    expect(
      report.warnings.any((w) => w.contains('postcode ontbreekt')),
      isTrue,
    );
  });

  test(
    'twee postcodes op dezelfde regel blokkeren automatisch adresakkoord',
    () {
      final report = RouteParser.parse(
        '3 15:12 Irenelaan 19, 1862EB Bergen Bergerweg 98, 1817MN Alkmaar 1',
      );
      expect(report.deliveryCount, 1);
      expect(report.stops.single.checkMessage.startsWith('OCR:'), true);
      expect(
        report.warnings.any((w) => w.contains('meerdere postcodes')),
        true,
      );
    },
  );
}

// De tijd is geen voorwaarde om een adres met postcode te herkennen.
