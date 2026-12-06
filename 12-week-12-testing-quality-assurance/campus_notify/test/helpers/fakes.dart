import 'dart:async';

import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/features/announcements/domain/entities/announcement.dart';
import 'package:campus_notify/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:campus_notify/features/auth/data/token_store.dart';
import 'package:campus_notify/features/auth/domain/entities/auth_session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';
import 'package:campus_notify/features/push/domain/repositories/push_repository.dart';

/// Fake lintas test (minggu 12) — implementasi KONTRAK domain, bukan
/// subclass implementasi data. Tidak ada plugin/Firebase/jaringan asli
/// yang tersentuh, sehingga hasil test deterministik.

class FakePushRepository implements PushRepository {
  final _controller = StreamController<String>.broadcast();
  final List<String> subscribed = [];
  final List<String> unsubscribed = [];

  @override
  Future<void> start() async {}

  @override
  Stream<String> get navigationStream => _controller.stream;

  @override
  Future<void> subscribeTopic(String topic) async => subscribed.add(topic);

  @override
  Future<void> unsubscribeTopic(String topic) async => unsubscribed.add(topic);

  @override
  Future<String?> deviceToken() async => 'fake-token';

  @override
  void dispose() => _controller.close();
}

class FakeTokenStore extends TokenStore {
  FakeTokenStore({String? initialAccessToken}) {
    if (initialAccessToken != null) {
      _store['access_token'] = initialAccessToken;
      _store['refresh_token'] = 'fake-refresh';
    }
  }

  final Map<String, String> _store = {};

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _store['access_token'] = accessToken;
    _store['refresh_token'] = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _store['access_token'];

  @override
  Future<String?> getRefreshToken() async => _store['refresh_token'];

  @override
  Future<void> clear() async => _store.clear();
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.failWith});

  /// Jika diisi, login selalu mengembalikan Failure ini (skenario error).
  final Failure? failWith;

  @override
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    if (failWith != null) return (session: null, failure: failWith);
    if (!email.contains('@')) {
      return (
        session: null,
        failure: const ValidationFailure('Email tidak valid'),
      );
    }
    if (password.length < 6) {
      return (
        session: null,
        failure: const ValidationFailure('Password minimal 6 karakter'),
      );
    }
    return (
      session: AuthSession(
        accessToken: 'access-$email',
        refreshToken: 'refresh-$email',
      ),
      failure: null,
    );
  }

  @override
  Future<({String? accessToken, Failure? failure})> refresh(
    String refreshToken,
  ) async {
    if (refreshToken.isEmpty) {
      return (
        accessToken: null,
        failure: const AuthFailure('Refresh token tidak tersedia'),
      );
    }
    return (accessToken: 'new-access', failure: null);
  }
}

/// Repo pengumuman terkendali: mode sukses/error dapat diubah antar-pump
/// untuk menguji state error DILANJUT pemulihan (retry).
class FakeAnnouncementRepository implements AnnouncementRepository {
  FakeAnnouncementRepository({this.failWith});

  Failure? failWith;

  static final sample = Announcement(
    id: '1',
    title: 'Jadwal UAS Semester Ganjil',
    body: 'UAS dimulai minggu depan.',
    publishedAt: DateTime(2026, 1, 5),
  );

  @override
  Future<({Announcement? announcement, Failure? failure})> fetchAnnouncement(
    String id,
  ) async {
    if (failWith != null) return (announcement: null, failure: failWith);
    if (id != sample.id) {
      return (
        announcement: null,
        failure: const ValidationFailure('Pengumuman tidak ditemukan'),
      );
    }
    return (announcement: sample, failure: null);
  }

  @override
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements() async {
    if (failWith != null) {
      return (announcements: const <Announcement>[], failure: failWith);
    }
    return (announcements: [sample], failure: null);
  }
}
