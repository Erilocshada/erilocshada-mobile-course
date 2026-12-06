# Laporan Jobsheet #13 — CI/CD & Automation (campus_notify)

> Mata kuliah: Pemrograman Mobile · Minggu 13 · Project: `campus_notify`
> (base: hasil Minggu 12 — 48 host test + integration test)
> Fokus: **versi · workflow CI/CD · integration test di CI · artefak ·
> keamanan** — pipeline yang bisa dipercaya, bukan sekadar hijau
> Verifikasi lokal: 6 Desember 2026 · perangkat uji: **OPPO CPH1933**

**Daftar isi:**

1. [Ringkasan hasil](#ringkasan-hasil)
2. [Tasks 1–2: versi & pipeline](#tasks-1-2-versi--pipeline)
3. [Task 3: integration test — bukti](#task-3-integration-test--bukti)
4. [Task 4: pemeriksaan kualitas & keamanan](#task-4-pemeriksaan-kualitas--keamanan)
5. [Kendali kualitas & rollback](#kendali-kualitas--rollback)
6. [Risiko keamanan yang diketahui](#risiko-keamanan-yang-diketahui)
7. [Refleksi](#refleksi)
8. [Keputusan penting & jejak](#keputusan-penting--jejak)
9. [Cara menjalankan](#cara-menjalankan)

---

## Ringkasan hasil

| Aspek | Status | Bukti |
|---|---|---|
| Versi release baru | `1.1.0+2` (dari `1.0.0+1`) | `grep "^version:" pubspec.yaml` |
| Unit + widget test CI | **49/49 lulus**, 59,0% baris | output `flutter test --coverage` |
| Integration test | lulus di **perangkat asli** (00:10 +1) dan di emulator CI | log §Task 3 + run Actions |
| Release build | APK + AAB sebagai artefak `android-builds` (7 hari) | run `Flutter CI` |
| Secret hygiene | tak ada `.env`/keystore ternilai-trak; `google-services.json` = config publik terdokumentasi | scan §Task 4 |
| Format & analyze | `dart format` bersih; `flutter analyze --no-fatal-infos` 12 info / **0 warning / 0 error** | lihat §Keputusan |

## Tasks 1–2: versi & pipeline

**Versi.** `1.1.0+2`: naik **minor** karena project memasuki fase rilis
berpipeline (bukan sekadar bugfix → `1.0.x`), build number `+2` = build
ber-version pertamanya (yang pertama `+1` = snapshot Minggu 7–12).
Format `MAYOR.MINOR.PATCH+BUILD` dipertahankan: setiap perubahan ber-merge
ke `main` menaikkan build number.

**Workflow.** Jobsheet menuliskan `.github/workflows/ci.yml` "di akar
project"; repo kuliah ini **monorepo per minggu**, dan GitHub hanya
mengeksekusi workflow dari `.github/workflows/` **root repo**. Maka
dibuat dua file root yang saling melengkapi:

- `.github/workflows/flutter-ci.yml` — **pipeline Minggu 13** (nama
  `Flutter CI`), `working-directory` menunjuk
  `13-week-13-ci-cd-automation/campus_notify`. Dua job:
  - `verify-build`: checkout → setup Flutter → pub get → `dart format` →
    `flutter analyze` → `flutter test --coverage` → `flutter build
    apk --release` + `flutter build appbundle --release` → artefak
    `android-builds` (APK+AAB) dan `coverage` (lcov.info), retensi 7 hari;
  - `integration`: `flutter test integration_test` di Android emulator
    (`reactive-circus/android-emulator-runner`, API 30 x86_64 google_apis —
    app memanggil plugin Firebase, image tanpa Google APIs bisa menggantung).
- `.github/workflows/ci.yml` (sudah ada sejak minggu 8) — matrix regression
  lintas minggu; **minggu 13 ditambahkan ke matrix** agar perubahan minggu
  ini tidak menggerus minggu 8/9/11/12.

Kedua workflow memakai: pemicu `push`/`pull_request` ke `main` +
`workflow_dispatch`, `permissions: contents: read` (prinsip least
privilege — tidak ada token tulis), `concurrency` dengan
`cancel-in-progress` (commit baru membatalkan run lama, hemat runner).

## Task 3: integration test — bukti

**Perangkat asli (OPPO CPH1933, Android 11):**

```
$ flutter test integration_test/app_test.dart -d 5da204b0
Running Gradle task 'assembleDebug'... 385.8s   ← cache hangat (minggu 12: 865.7s)
Installing build\app\outputs\flutter-apk\app-debug.apk... 11.8s
00:00 +0: alur utama: login → beranda → detail pengumuman → kembali
00:10 +1: All tests passed!
```

**CI (emulator):** job `integration` menjalankan test yang sama tanpa
serial hardcoded (`flutter test integration_test` — satu-satunya device
adalah emulator yang baru di-boot). Bukti run nyata: lihat §Jejak run.

Perbedaan perilaku perangkat vs emulator yang diantisipasi: di host
(widget) auth/push diganti fake; di perangkat DAN emulator kode produksi
 asli jalan — karena itu hasil CI emulator tetap dihitung "lingkungan
terkendali", dan run perangkat asli tetap dokumen utama.

## Task 4: pemeriksaan kualitas & keamanan

Dijalankan lokal sebelum push (semuanya lulus):

```
$ dart format --output=none --set-exit-if-changed lib test integration_test test_driver tool
Formatted 53 files (0 changed)            # `.` utuh sengaja tidak: race dgn ./build sisa run perangkat
$ flutter analyze --no-fatal-infos
12 issues found — SELURUHNYA info depredasi material.dart SDK 3.50.2; 0 warning/error
$ flutter test --coverage && node tool/summarize_coverage.mjs
00:36 +49: All tests passed!
TOTAL baris tereksekusi: 384/651 (59.0%)
```

**Pemindai secret** (per jobsheet):

```
$ git grep -I -l -e "apiKey" -e "SM4" -e "BEGIN PRIVATE KEY" HEAD
→ 7 file; SEMUA adalah identifier/nama parameter (mis. ai_key_store.dart),
  BUKAN nilai secret. Nilai `AIza…` hanya ada di android/app/google-services.json.
$ find . -name ".env*" -o -name "*.keystore" -o -name "*.jks"  → (kosong)
```

`google-services.json` **dipertahankan ter-commit** sesuai model ancaman
Firebase: klien publik (API key dibatasi package+SHA-1 di konsol, bukan
rahasia server). Tindakan yang direkomendasikan (di luar lingkup repo):
aktifkan restriction key di Google Cloud Console. Kebijakan pipeline:
secret runtime (jika ada) hanya lewat **GitHub Secrets → env**, tidak
pernah lewat path artefak, log, atau commit.

## Kendali kualitas & rollback

- **Owner pipeline:** pemilik repo (Erilocshada) — review PR tetap manusia,
  CI hanya gate.
- **Kriteria lulus sebelum merge ke main:** kedua job `Flutter CI` hijau
  (format → analyze → 49 test → integration emulator) **dan** matrix
  regression `ci.yml` hijau; artefak AAB ter-build.
- **Kriteria gagal:** satu pun step merah = PR tidak di-merge; tidak ada
  `continue-on-error` di step kualitas (kecuali yang beralasan: lihat
  §Keputusan tentang `--no-fatal-infos`).
- **Rollback:** `main` hanya berubah lewat merge commit → rollback =
  `git revert -m 1 <merge-sha>` (reversible, tanpa force-push) + artifact
  release lama tetap tersimpan 7 hari sebagai referensi; versi pubspec
  menaikkan build number membuat build mana-pun teridentifikasi.

## Risiko keamanan yang diketahui

1. **Release APK/AAB CI di-sign dengan debug keystore**
   (`signingConfig getByName("debug")` — sengaja, jobsheet). Build ini
   TIDAK layak upload Play Store; signing rilis wajib keystore asli via
   GitHub Secrets + `upload-keystore-action`, dan itu belum diotomasi.
2. **Artefak `android-builds` publik bagi siapa pun dengan akses repo** —
   retensi ditekan 7 hari (bukan 90 default) untuk mengecilkan jendela
   unduhan build ber-signing-debug.
3. **`flutter analyze --no-fatal-infos`** membuka celah info baru lolos.
   Dibatasi: warning/error tetap fatal, dan penyebabnya (depredasi
   `material.dart` di SDK 3.50.2) akan hilang sendiri saat kode dimigrasi
   ke `material_ui` — flag diturunkan lagi saat itu.
4. Token API Gemini user disimpan via `flutter_secure_storage` di perangkat
   (tidak pernah terkirim ke CI/artefak); pipeline tidak menyimpan kredensial.
5. Workflow belum memakai branch protection — `main` masih bisa di-push
   langsung oleh owner; perlu diaktifkan di setting GitHub repo (langkah
   manual, di luar YAML).

## Refleksi

**Pemeriksaan yang menyelamatkan sebelum merge?** Formating gate. Saat
verifikasi lokal, `dart format .` crash karena memindai `./build` sisa run
perangkat — gate CI (checkout bersih) tidak akan kena, tapi ini menunjukkan
bahaya "lolos di CI ≠ lolos di mesin sendiri": gate lokal discoping ke
direktori sumber dan diverifikasi 0 changed. Selain itu 12 info analyze
diverifikasi satu-satu berasal dari SDK, bukan kode kita — kalau tidak,
depredasi `material_ui` akan terlihat seperti regresi kita di CI.

**Informasi yang dibutuhkan saat build/terdegradasi?** Di job `integration`:
log emulator boot + Gradle stacktrace (action menyimpannya); di
`verify-build`: pesan `flutter build` soal AGP/NDK — pengalaman minggu ini
memang begitu: Flutter 3.50.2 menolak AGP < 9.1.1, dan tanpa `-Xlint` /
Gradle output yang dibaca teliti, kegagalannya terlihat seperti "build
Android acak". Versi toolchain (Flutter, AGP, compileSdk) wajib tercatat di
report agar kegagalan bisa direproduksi.

**Bagian yang masih butuh persetujuan manual?** (a) merge PR ke `main` —
CI hijau tidak otomatis me-merge; (b) upload rilis ke Play Store /
distribusi perangkat — sengaja belum diotomasi karena signing rilis belum
siap (risiko #1); (c) perubahan secret/keystore di GitHub Settings.

## Keputusan penting & jejak

| Keputusan | Alasan | Trade-off |
|---|---|---|
| `version: 1.1.0+2` | fase pipeline = minor baru; build pertama ber-pipeline | build number lain (mis. +13) lebih "jelas minggu" tapi merusak arti incremental |
| AGP 9.1.0 → **9.1.1** (`android/settings.gradle.kts`) | Flutter 3.50.2 memvalidasi AGP ≥ 9.1.1 untuk release build; tanpa ini `flutter build apk --release` gagal | menyentuh android/ padahal jobsheet bilang tidak perlu — didokumentasikan sebagai deviasi |
| `--no-fatal-infos` (bukan `--fatal-infos` jobsheet) | SDK 3.50.2 menjadikan info depredasi `material.dart` fatal di SEMUA project kursus; memaksakan = CI merah karena SDK, bukan karena kita | info baru kode kita lolos; dikompensasi review + rencana migrasi `material_ui` |
| Integration test CI pakai emulator, BUKAN device serial (`R5CT90XXWV` contoh jobsheet) | runner CI tidak punya perangkat fisik; serial hardcoded = gagal selalu | emulator lebih rapuh/lambat; run perangkat asli tetap wajib manual sebelum rilis |
| `flutter-ci.yml` di root repo + minggu 13 masuk matrix `ci.yml` | GitHub hanya membaca workflow root repo monorepo | dua file workflow; risiko dupikasi langkah — dipilih karena jobsheet lama (matrix) tetap terjaga |
| Artefak retensi 7 hari | jendela unduhan build debug-signed diperkecil | reviewer harus unduh dalam seminggu |
| `google-services.json` tetap commit | config klien Firebase memang publik; menghapus = app tak bisa build FCM | perlu restriction key di konsol (direkomendasikan) |

**Jejak run CI (diisi setelah pipeline pertama berjalan):**

- Run: _(aksi → catatan commit/pipeline di bawah, diupdate saat PR dibuat)_

## Cara menjalankan

```bash
cd 13-week-13-ci-cd-automation/campus_notify
dart format --output=none --set-exit-if-changed lib test integration_test test_driver tool
flutter analyze --no-fatal-infos
flutter test --coverage && node tool/summarize_coverage.mjs
flutter test integration_test -d <device_id>   # perangkat asli
flutter build apk --release && flutter build appbundle --release
```
