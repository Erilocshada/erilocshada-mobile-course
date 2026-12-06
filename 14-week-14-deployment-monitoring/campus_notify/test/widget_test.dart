import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:campus_notify/features/push/presentation/providers/push_providers.dart'
    show pushRepositoryProvider;
import 'package:campus_notify/main.dart';
import 'package:flutter/material.dart' show ValueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fakes.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester, FakeTokenStore tokens) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          tokenStoreProvider.overrideWithValue(tokens),
          pushRepositoryProvider.overrideWithValue(FakePushRepository()),
        ],
        child: const CampusNotifyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('alur penuh: tanpa sesi -> login, kredensial valid -> beranda', (
    WidgetTester tester,
  ) async {
    // Sesi kosong: router harus membuang user ke halaman login.
    await pumpApp(tester, FakeTokenStore());
    expect(find.text('Silakan login untuk melanjutkan'), findsOneWidget);

    // Isi kredensial valid lalu submit — mock login punya delay ±1 s,
    // pumpAndSettle memajukan timer fake sampai transisi selesai.
    await tester.enterText(
      find.byKey(const ValueKey('login-email')),
      'test@gmail.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login-password')),
      '123456',
    );
    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pumpAndSettle();

    // Beranda tampil, halaman login hilang, tidak ada exception lolos.
    expect(find.text('Selamat Datang!'), findsOneWidget);
    expect(find.text('Silakan login untuk melanjutkan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sesi tersimpan: login dilewati, langsung beranda', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, FakeTokenStore(initialAccessToken: 'tok'));

    expect(find.text('Selamat Datang!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
