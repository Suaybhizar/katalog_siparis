import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/barcode/scan_gate.dart';
import 'package:katalog_siparis/core/barcode/scanned_barcode.dart';

void main() {
  group('barkod kurallari', () {
    test('gecerli barkodlar', () {
      for (final code in ['8690000000012', '96385074', '036000291452', '1']) {
        expect(barcodeError(code), isNull, reason: code);
      }
      expect(barcodeError('1' * 32), isNull);
    });

    test('gecersiz barkodlar mesaj verir', () {
      expect(barcodeError(''), 'Barkod yazın.');
      expect(barcodeError('86A'), contains('rakamlardan'));
      expect(barcodeError('1' * 33), contains('32'));
      expect(barcodeError('8690000000013'), contains('hatalı'));
    });

    test('kameradan gelen metin temizlenir, gecersizse atlanir', () {
      expect(barcodeFromScan(' 8690000000012\n'), '8690000000012');
      expect(barcodeFromScan('https://ornek.com'), isNull);
      expect(barcodeFromScan('8690000000013'), isNull);
    });

    test('UPC-A ile basinda 0 olan EAN-13 birbirinin yerine aranir', () {
      expect(
          barcodeCandidates('036000291452'), ['036000291452', '0036000291452']);
      expect(barcodeCandidates('0036000291452'),
          ['0036000291452', '036000291452']);
      expect(barcodeCandidates('8690000000012'), ['8690000000012']);
      expect(barcodeCandidates('96385074'), ['96385074']);
    });
  });

  group('ScanGate', () {
    final start = DateTime(2026);
    DateTime at(int ms) => start.add(Duration(milliseconds: ms));

    test('gorunen barkod bir kez gecer; 2 sn gorunmezse yeniden gecer', () {
      final gate = ScanGate();
      expect(gate.accept('1', at(0)), isTrue);
      expect(gate.accept('1', at(1500)), isFalse);
      expect(gate.accept('1', at(3000)), isFalse); // hep gorunuyordu
      expect(gate.accept('1', at(5000)), isTrue);
    });

    test('baska barkod hemen gecer', () {
      final gate = ScanGate()..accept('1', at(0));
      expect(gate.accept('2', at(100)), isTrue);
    });

    test('engelliyken gecmez; engel kalkinca bekleyen barkod gecer', () {
      final gate = ScanGate()..accept('1', at(0));
      expect(gate.accept('2', at(100), blocked: true), isFalse);
      expect(gate.accept('2', at(200)), isTrue);
    });

    test('kart kapaninca kamerada duran ayni urun yeniden acilmaz', () {
      final gate = ScanGate()..accept('1', at(0));
      // Kart uzun sure acikken barkod bir ara kaybolup yeniden gorundu.
      expect(gate.accept('1', at(9000), blocked: true), isFalse);
      expect(gate.accept('1', at(9100)), isFalse);
    });
  });
}
