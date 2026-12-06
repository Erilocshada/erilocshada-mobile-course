import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// Jobsheet 15 SEC-003 (M6 — Inadequate Privacy Controls): log diagnostik
/// HANYA boleh keluar pada build debug. `debugPrint` tetap tercetak di
/// release (sekadar di-throttle), jadi semua log fitur dialihkan ke sini.
/// Aturan isi pesan: tidak ada token/kredensial utuh, tidak ada payload
/// pribadi; pakai maskToken() untuk nilai rahasia.
void safeLog(String message, {String name = 'campus_notify'}) {
  if (kDebugMode) {
    developer.log(message, name: name);
  }
}
