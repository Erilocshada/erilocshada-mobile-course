import 'dart:async';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';
import 'package:test/test.dart';

/// Skenario profiling minggu 11 — dijalankan dengan:
///   flutter drive --profile --driver test_driver/perf_scenario_test.dart `
///     --target test_driver/app.dart -d [device]
///
/// Urutan langkah SENGAJA tetap dan identik antara sesi baseline (before) dan
/// sesi verifikasi (after), supaya angka yang keluar bisa dibandingkan langsung.
/// Label + folder keluaran diambil dari environment: PERF_LABEL, PERF_DIR,
/// SHOT_DIR.
void main() {
  final label = Platform.environment['PERF_LABEL'] ?? 'baseline';
  final outDir = Platform.environment['PERF_DIR'] ?? 'docs/profiling';
  final shotDir = Platform.environment['SHOT_DIR'] ?? 'screenshots/week11';

  // driver.screenshot() gagal di perangkat ini (Invalid image dimensions pada
  // Scene.toImage), jadi frame diambil lewat framebuffer adb.
  Future<void> shot(int step, String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final result = await Process.run('adb', const [
      'exec-out',
      'screencap',
      '-p',
    ], stdoutEncoding: null);
    if (result.exitCode != 0) {
      throw StateError('adb screencap gagal: ${result.stderr}');
    }
    await Directory(shotDir).create(recursive: true);
    final file = File('$shotDir/$label-${_pad(step)}-$name.png');
    await file.writeAsBytes(result.stdout as List<int>);
    stdout.writeln('screenshot -> ${file.path}');
  }

  // Sampling PSS (dumpsys meminfo) di checkpoint tetap — host-side, jadi
  // tidak bentrok dengan adb calls flutter tool seperti sampler detached.
  final memFile = File('$outDir/$label-meminfo.csv');
  Future<void> mem(String step) async {
    final result = await Process.run('adb', const [
      'shell',
      'dumpsys',
      'meminfo',
      'com.example.campus_notify',
    ], stdoutEncoding: null);
    final out = String.fromCharCodes(result.stdout as List<int>);
    final pss = RegExp(r'TOTAL PSS:\s+(\d+)').firstMatch(out)?.group(1) ?? 'NA';
    await memFile.parent.create(recursive: true);
    await memFile.writeAsString(
      '$step,${DateTime.now().millisecondsSinceEpoch},$pss\n',
      mode: FileMode.append,
      flush: true,
    );
    stdout.writeln('mem $step -> PSS ${pss}KB');
  }

  // Durasi transisi langkah (tap -> layar tampil) — bukti latency nyata
  // untuk optimasi cache & rebuild, dibandingkan langsung before vs after.
  final stepFile = File('$outDir/$label-steps.csv');
  Future<T> timed<T>(String name, Future<T> Function() body) async {
    final sw = Stopwatch()..start();
    final result = await body();
    sw.stop();
    await stepFile.parent.create(recursive: true);
    await stepFile.writeAsString(
      '$name,${sw.elapsedMilliseconds}\n',
      mode: FileMode.append,
      flush: true,
    );
    stdout.writeln('step $name -> ${sw.elapsedMilliseconds}ms');
    return result;
  }

  test('skenario profiling: login, navigasi bolak-balik, chat AI, scroll', () async {
    await memFile.writeAsString('step,ts,pss_kb\n', flush: true);
    await stepFile.writeAsString('step,ms\n', flush: true);
    final driver = await FlutterDriver.connect();
    await driver.checkHealth();
    await driver.clearTimeline();

    await shot(1, 'login');

    // Sesi bisa tersisa dari run sebelumnya (token di Secure Storage) —
    // login hanya dikerjakan kalau halaman login yang muncul.
    var onLoginPage = true;
    try {
      await driver.waitFor(
        find.byValueKey('login-email'),
        timeout: const Duration(seconds: 10),
      );
    } on TimeoutException {
      onLoginPage = false;
    }

    if (onLoginPage) {
      await driver.tap(find.byValueKey('login-email'));
      await driver.enterText('test@gmail.com');
      await driver.tap(find.byValueKey('login-password'));
      await driver.enterText('123456');
    }

    await driver.startTracing();

    if (onLoginPage) {
      await timed('login-ke-home', () async {
        await driver.tap(find.byValueKey('login-submit'));
        return driver.waitFor(
          find.byValueKey('home-announcement'),
          timeout: const Duration(seconds: 25),
        );
      });
    } else {
      await driver.waitFor(
        find.byValueKey('home-announcement'),
        timeout: const Duration(seconds: 25),
      );
    }
    await shot(2, 'home');
    await mem('home-idle');

    // Navigasi daftar -> detail -> kembali, 3x: memicu rebuild + potensi leak.
    for (var i = 0; i < 3; i++) {
      await timed('navigasi-$i', () async {
        await driver.tap(find.byValueKey('home-announcement'));
        await driver.waitFor(find.text('Detail Pengumuman'));
        await driver.tap(find.pageBack());
        return driver.waitFor(find.byValueKey('home-announcement'));
      });
    }
    await mem('setelah-3x-navigasi');

    // Chat AI: tiga pertanyaan beruntun (fallback lokal) -> daftar pesan memanjang.
    await driver.tap(find.byValueKey('home-ai'));
    await driver.waitFor(find.byValueKey('chat-input'));
    const questions = ['jadwal uts', 'beasiswa', 'perpustakaan'];
    for (final (i, question) in questions.indexed) {
      await driver.tap(find.byValueKey('chat-input'));
      await driver.enterText(question);
      await timed('kirim-$i', () async {
        await driver.tap(find.byValueKey('chat-send'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
        return driver.waitForAbsent(
          find.byType('ProgressIndicator'),
          timeout: const Duration(seconds: 20),
        );
      });
    }
    await shot(3, 'chat-terisi');
    await mem('chat-terisi');

    // Scroll cepat pada daftar pesan.
    final list = find.byType('ListView');
    for (var i = 0; i < 6; i++) {
      await driver.scroll(list, 0, 320, const Duration(milliseconds: 60));
    }
    for (var i = 0; i < 6; i++) {
      await driver.scroll(list, 0, -320, const Duration(milliseconds: 60));
    }
    await mem('setelah-scroll');

    await driver.tap(find.pageBack());
    await driver.waitFor(find.byValueKey('home-ai'));

    final timeline = await driver.stopTracingAndDownloadTimeline();
    final summary = TimelineSummary.summarize(timeline);
    await summary.writeTimelineToFile(
      label,
      destinationDirectory: outDir,
      pretty: true,
    );
    stdout.writeln(
      'timeline + summary -> $outDir/$label.timeline[_summary].json',
    );

    await driver.forceGC();
    await shot(4, 'home-setelah-gc');
    await mem('home-setelah-gc');

    await driver.close();
  }, timeout: const Timeout(Duration(minutes: 8)));
}

String _pad(int n) => n.toString().padLeft(2, '0');
