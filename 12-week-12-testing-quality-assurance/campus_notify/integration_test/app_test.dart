import 'package:campus_notify/main.dart' as app;
import 'package:flutter/material.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Jobsheet 12 — SATU pengujian integrasi untuk alur utama, dijalankan
/// pada perangkat asli (OPPO CPH1933 / Android 11):
///
///   flutter test integration_test/app_test.dart -d 5da204b0
///
/// Aplikasi utuh (Firebase asli + router + Riverpod) berjalan seperti
/// dipakai pengguna; yang membedakan dari widget test: binding perangkat
/// nyata, tanpa override provider.

Future<void> waitUntil(
  WidgetTester tester,
  Finder finder, {
  required String label,
  int maxSeconds = 30,
}) async {
  final maxTicks = maxSeconds * 10;
  for (var i = 0; i < maxTicks; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  throw StateError('"$label" tidak muncul dalam $maxSeconds detik');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('alur utama: login → beranda → detail pengumuman → kembali', (
    tester,
  ) async {
    app.main();
    await tester.pump();

    // Perangkat fresh -> form login; sesi lama -> langsung beranda.
    if (find.byKey(const ValueKey('login-email')).evaluate().isEmpty) {
      await waitUntil(tester, find.text('Selamat Datang!'), label: 'beranda');
    } else {
      await tester.enterText(
        find.byKey(const ValueKey('login-email')),
        'test@gmail.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password')),
        '123456',
      );
      // Mock auth punya delay 1 s internal — tunggu transisi selesai.
      await tester.tap(find.byKey(const ValueKey('login-submit')));
      await waitUntil(
        tester,
        find.text('Selamat Datang!'),
        label: 'beranda setelah login',
      );
    }

    // Navigasi ke detail pengumuman (jalur push — harus ada tombol back).
    await tester.tap(find.byKey(const ValueKey('home-announcement')));
    await waitUntil(
      tester,
      find.text('Detail Pengumuman'),
      label: 'layar detail pengumuman',
    );

    // Kembali ke beranda lewat tombol back bawaan AppBar.
    await tester.tap(find.byTooltip('Back'));
    await waitUntil(
      tester,
      find.text('Selamat Datang!'),
      label: 'beranda setelah back',
    );

    expect(tester.takeException(), isNull);
  });
}
