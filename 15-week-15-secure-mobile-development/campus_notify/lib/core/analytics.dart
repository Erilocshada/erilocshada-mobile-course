import 'package:firebase_analytics/firebase_analytics.dart';

/// Telemetry event NON-SENSITIF (jobsheet 14): nama aksi + layar saja —
/// tidak pernah isi formulir, email, token, atau id pengguna.
///
/// Ditelan diam-diam saat plugin tidak ada (host widget test memakai
/// fake repository, bukan plugin Firebase asli) — kegagalan telemetri
/// tidak boleh memutus alur pengguna.
Future<void> logBetaEvent(
  String name, {
  Map<String, Object>? parameters,
}) async {
  try {
    await FirebaseAnalytics.instance.logEvent(
      name: name,
      parameters: parameters,
    );
  } catch (_) {
    // MissingPluginException di host test / Analytics belum aktif — abaikan.
  }
}
