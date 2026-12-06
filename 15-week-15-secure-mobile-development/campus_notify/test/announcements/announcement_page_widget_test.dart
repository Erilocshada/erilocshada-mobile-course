import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/features/announcements/presentation/pages/announcement_page.dart';
import 'package:campus_notify/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  Future<void> pumpDetail(
    WidgetTester tester,
    FakeAnnouncementRepository repo,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [announcementRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: AnnouncementPage(id: '1')),
      ),
    );
  }

  group('AnnouncementPage — tiga state yang dilihat pengguna', () {
    testWidgets('loading → data: judul, tanggal terformat, dan body tampil', (
      tester,
    ) async {
      await pumpDetail(tester, FakeAnnouncementRepository());
      await tester.pump();

      // Jeda pump() pertama belum menyelesaikan Future microtask —
      // pastikan minimal salah satu dari spinner/konten terlihat, tanpa crash.
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(find.text('Jadwal UAS Semester Ganjil'), findsOneWidget);
      expect(find.text('Diterbitkan: 05/01/2026'), findsOneWidget);
      expect(find.text('UAS dimulai minggu depan.'), findsOneWidget);
    });

    testWidgets('kasus kegagalan: error → pesan Failure ramah + tombol retry', (
      tester,
    ) async {
      final repo = FakeAnnouncementRepository(
        failWith: const NetworkFailure('Server gangguan, coba lagi'),
      );
      await pumpDetail(tester, repo);
      await tester.pumpAndSettle();

      // Provider membungkus message jadi Exception — UI mencetak '$e'.
      // Yang diuji: pesan Failure SAMPAI ke pengguna, bukan kode pembungkus.
      expect(find.textContaining('Server gangguan, coba lagi'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
      // Error tidak boleh diam-diam dirender sebagai data kosong.
      expect(find.text('Jadwal UAS Semester Ganjil'), findsNothing);
    });

    testWidgets(
      'retry memulihkan: after fail, repo sukses → coba lagi → data',
      (tester) async {
        final repo = FakeAnnouncementRepository(
          failWith: const NetworkFailure('Server gangguan, coba lagi'),
        );
        await pumpDetail(tester, repo);
        await tester.pumpAndSettle();
        expect(find.text('Coba Lagi'), findsOneWidget);

        repo.failWith = null;
        await tester.tap(find.text('Coba Lagi'));
        await tester.pumpAndSettle();

        expect(find.text('Jadwal UAS Semester Ganjil'), findsOneWidget);
      },
    );

    testWidgets(
      'kasus tepi: id tidak dikenal → kegagalan Validation, bukan crash',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              announcementRepositoryProvider.overrideWithValue(
                FakeAnnouncementRepository(),
              ),
            ],
            child: const MaterialApp(home: AnnouncementPage(id: '404')),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Pengumuman tidak ditemukan'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
