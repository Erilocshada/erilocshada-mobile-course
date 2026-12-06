import 'package:campus_notify/core/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('maskToken — token tidak boleh bocor ke log', () {
    test('token panjang: hanya 6 karakter awal & akhir yang tersisa', () {
      final masked = maskToken('abcdefghijklmnop'); // 16 karakter
      expect(masked, 'abcdef...klmnop');
      expect(masked.contains('ghij'), isFalse);
    });

    test('kasus tepi: panjang tepat 12 (batas) disamarkan penuh', () {
      expect(maskToken('abcdefghijkl'), '***');
    });

    test('kasus tepi: token kosong dan pendek tetap ***', () {
      expect(maskToken(''), '***');
      expect(maskToken('short'), '***');
    });
  });

  group('routeFromMessage — rute deeplink FCM selalu absolut', () {
    test('payload tanpa key route jatuh ke home', () {
      expect(routeFromMessage({}), '/');
    });

    test('route tanpa slash awal diberi prefix; yang sudah absolut utuh', () {
      expect(routeFromMessage({'route': 'pengumuman/3'}), '/pengumuman/3');
      expect(routeFromMessage({'route': '/ai-chat'}), '/ai-chat');
    });

    test('kasus tepi: value non-string (int) di-coerce, bukan crash', () {
      expect(routeFromMessage({'route': 42}), '/42');
    });

    test(
      'kasus tepi: route null eksplisit diperlakukan seperti tanpa route',
      () {
        expect(routeFromMessage({'route': null}), '/');
      },
    );
  });

  group('formatDate — dd/MM/yyyy tanpa intl', () {
    test('hari & bulan satu digit di-pad dengan nol', () {
      expect(formatDate(DateTime(2026, 1, 5)), '05/01/2026');
    });

    test('kasus tepi: batas tahun (31 Des) & tahun 4 digit', () {
      expect(formatDate(DateTime(2026, 12, 31)), '31/12/2026');
      expect(formatDate(DateTime(1000, 1, 1)), '01/01/1000');
    });
  });
}
