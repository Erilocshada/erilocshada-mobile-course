import 'package:campus_notify/features/home/presentation/pages/home_page.dart';
import 'package:campus_notify/features/push/domain/repositories/push_repository.dart';
import 'package:campus_notify/features/push/presentation/providers/push_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  group('HomePage — tile topik terisolasi (warisan optimasi minggu 11)', () {
    late FakePushRepository push;

    setUp(() => push = FakePushRepository());

    Future<void> pumpHome(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [pushRepositoryProvider.overrideWithValue(push)],
          child: const MaterialApp(home: HomePage()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('tampilan awal: dua kartu fitur + switch aktif', (
      tester,
    ) async {
      await pumpHome(tester);

      expect(find.text('Selamat Datang!'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-announcement')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-ai')), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
    });

    testWidgets(
      'toggle off memanggil unsubscribeTopic pada kontrak + snackbar',
      (tester) async {
        await pumpHome(tester);
        expect(push.subscribed, isEmpty);

        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();

        expect(push.unsubscribed, [PushTopics.kampus]);
        expect(
          find.text('Berhasil unsubscribe pengumuman-kampus'),
          findsOneWidget,
        );
        expect(find.text('Tidak terdaftar'), findsOneWidget);
      },
    );

    testWidgets('toggle on memanggil subscribeTopic (kembali ke awal)', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(push.subscribed, [PushTopics.kampus]);
      expect(find.text('Terdaftar di topik pengumuman-kampus'), findsOneWidget);
    });
  });
}
