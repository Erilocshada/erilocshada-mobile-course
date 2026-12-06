import 'package:campus_notify/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bukti deterministik optimasi cache-first minggu 11 — tidak bergantung
/// pada kondisi perangkat (frame time di HP bisa naik-turun karena termal).
void main() {
  test('fetch detail pertama melewati "jaringan" (ada delay)', () async {
    final repo = AnnouncementRepositoryImpl();
    final sw = Stopwatch()..start();
    final result = await repo.fetchAnnouncement('1');
    sw.stop();

    expect(result.announcement, isNotNull);
    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(250));
  });

  test(
    'fetch id yang sama kedua kalinya dilayani dari cache (tanpa delay)',
    () async {
      final repo = AnnouncementRepositoryImpl();
      await repo.fetchAnnouncement('1'); // isi cache

      final sw = Stopwatch()..start();
      final second = await repo.fetchAnnouncement('1');
      sw.stop();

      expect(second.announcement!.id, '1');
      expect(sw.elapsedMilliseconds, lessThan(100));
    },
  );

  test('id berbeda tetap fetch (cache tidak salah serve)', () async {
    final repo = AnnouncementRepositoryImpl();
    await repo.fetchAnnouncement('1');
    final miss = await repo.fetchAnnouncement('99');

    expect(miss.announcement, isNull);
    expect(miss.failure, isNotNull);
  });
}
