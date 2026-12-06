import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:campus_notify/features/push/presentation/providers/push_providers.dart'
    show pushRepositoryProvider;
import 'package:campus_notify/main.dart';
import 'package:flutter/material.dart' show ValueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  Future<FakeAuthRepository> pumpAppAtLogin(
    WidgetTester tester, {
    FakeAuthRepository? auth,
  }) async {
    final repo = auth ?? FakeAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          tokenStoreProvider.overrideWithValue(FakeTokenStore()),
          pushRepositoryProvider.overrideWithValue(FakePushRepository()),
        ],
        child: const CampusNotifyApp(),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  Future<void> submitLogin(WidgetTester tester, String email, String pw) async {
    await tester.enterText(find.byKey(const ValueKey('login-email')), email);
    await tester.enterText(find.byKey(const ValueKey('login-password')), pw);
    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pumpAndSettle();
  }

  group('LoginPage — alur pengguna lewat aplikasi utuh', () {
    testWidgets('tampilan awal: form login kosong, tanpa exception', (
      tester,
    ) async {
      await pumpAppAtLogin(tester);

      expect(find.text('Silakan login untuk melanjutkan'), findsOneWidget);
      expect(find.text('Demo Account'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'kasus kegagalan: email tanpa @ → SnackBar ramah, tetap login',
      (tester) async {
        await pumpAppAtLogin(tester);
        await submitLogin(tester, 'bukan-email', '123456');

        expect(find.text('Email tidak valid'), findsOneWidget);
        expect(find.text('Silakan login untuk melanjutkan'), findsOneWidget);
      },
    );

    testWidgets('kasus tepi: password < 6 karakter ditolak', (tester) async {
      await pumpAppAtLogin(tester);
      await submitLogin(tester, 'mahasiswa@it.ac.id', '12345');

      expect(find.text('Password minimal 6 karakter'), findsOneWidget);
    });

    testWidgets('kesuksesan: login valid dialihkan ke beranda', (tester) async {
      await pumpAppAtLogin(tester);
      await submitLogin(tester, 'test@gmail.com', '123456');

      expect(find.text('Selamat Datang!'), findsOneWidget);
      expect(find.text('Silakan login untuk melanjutkan'), findsNothing);
    });

    testWidgets(
      'alur utama E2E: login → kartu pengumuman → detail → back ke beranda',
      (tester) async {
        await pumpAppAtLogin(tester);
        await submitLogin(tester, 'test@gmail.com', '123456');

        await tester.tap(find.byKey(const ValueKey('home-announcement')));
        await tester.pumpAndSettle();
        // Detail dilayani FakeAnnouncementRepository (provider di override
        // oleh test navigasi lain) — di sini repo asli (mock) dipakai, jadi
        // cukup pastikan halaman detail terbuka dengan tombol back.
        expect(find.text('Detail Pengumuman'), findsOneWidget);
        // Regresi minggu 11: jika context.go kembali dipakai, pageBack
        // hilang dan test ini GAGAL — itulah pencegah regresinya.
        expect(find.byTooltip('Back'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Selamat Datang!'), findsOneWidget);
      },
    );
  });
}
