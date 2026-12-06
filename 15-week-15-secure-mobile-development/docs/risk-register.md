# Risk Register — campus_notify (Jobsheet 15)

> Risiko SISA setelah hardening minggu 15. Setiap risiko yang DITERIMA wajib
> punya justifikasi eksplisit + kondisi tinjau ulang (jobsheet §Alur review langkah 7).
> Skala: likelihood × impact (Rendah/Sedang/Tinggi).

| ID | Risiko | Sumber (temuan) | L | I | Level | Status & Keputusan | Kondisi tinjau ulang |
|---|---|---|---|---|---|---|---|
| R1 | APK release di-sign debug keystore → identitas penanda build bisa ditiru; build tidak sah untuk Play | SEC-005 | Rendah | Tinggi | Sedang | **DITERIMA** — distribusi hanya internal (App Distribution, tester tunggal = pemilik perangkat). Signing rilis butuh keystore asli + GitHub Secrets; sengaja tidak diotomasi sejak minggu 13 | Saat proyek naik ke Play Store / tester eksternal > internal owner |
| R2 | `google-services.json` ter-commit (API key klien Firebase terlihat publik) | SEC-006 | Rendah | Rendah | Rendah | **DITERIMA** — sesuai model ancaman Firebase (key klien publik, dijaga package+SHA-1). Mitigasi pendamping manual: aktifkan restriction di Google Cloud Console | Bila restriction key belum aktif saat distribusi melebar |
| R3 | 6 direct dependencies tertinggal 1 major (firebase_core 4→5, messaging 16→17, analytics 12→13, crashlytics 5→6, local_notifications 22→23, cupertino_icons 1→2) | SEC-007 | Sedang | Sedang | Sedang | **DITERIMA terprograma** — upgrade mayor menyentuh plugin yang baru di-hardening; dijadwalkan sebagai task tersendiri dengan full regression (host 50/50 + device golden path). Versi saat ini terpelihara & bukan EOL | Sprint berikutnya (minggu 16 pra-expo) |
| R4 | Otorisasi hanya di klien (auth mock; IDOR tak relevan krn tak ada server) | SEC-008 | Rendah (aplikasi kuliah) | Tinggi bila jadi produksi | Sedang | **DITERIMA sebagai batasan desain kursus** — didokumentasikan bahwa backend nyata WAJIB memvalidasi otorisasi per-objek di server; TokenStore/ApiClient sudah disiapkan untuk pola itu. Temuan tambahan dari demo run-as: token mock embed email (`access-token-<email>`) — melanggar minimisasi data; produksi wajib token opaque | Saat backend nyata dibuat |
| R5 | Tidak ada certificate pinning (MITM dengan CA palsu terinstall user tetap mungkin) | SEC-009 | Rendah | Sedang | Rendah | **DITERIMA** — mem-pin CA Google = pin domain pihak ketiga yang tidak kita kendalikan; risiko operasional (rotasi sertifikat mengunci semua user) lebih besar dari manfaat pada konteks kuliah. Kerangka `buildPinnedDio` sudah didokumentasikan jobsheet untuk proyek dengan backend sendiri | Saat ada backend sendiri + proses rotasi pin terdokumentasi |
| R6 | String literal (nama event, pesan error) tetap terbaca di binary meski obfuscated | SEC-004 catatan | Tinggi | Rendah | Rendah | **DITERIMA** — obfuscation memang tidak mengenkripsi string; tidak ada nilai rahasia pada literal yang tersisa (key tidak pernah hardcoded) | Bila suatu saat ada literal berisi rahasia → jadi temuan baru |
| R7 | Data telemetri (Analytics/Crashlytics) mengalir ke project Firebase kuliah | M6 | Tetap | Rendah | Rendah | **DITERIMA** — event hanya nama-aksi + screen_name; stacktrace tanpa PII; DebugView flag dibersihkan setelah pengujian | Audit event saat menambah event baru |
| R8 | Backup perangkat masih mungkin lewat mekanisme OEM kustom (ColorOS) meski allowBackup=false | SEC-002 | Rendah | Sedang | Rendah | **DITUTUP di level API** — allowBackup=false mengecualikan adb/OEM backup standar; sisa risiko fisik (perangkat di-root) berada di luar ancaman yang dapat ditangani klien (prinsip: jangan percayai klien) | — |

## Ringkasan keputusan

- Empat risiko tingkatan tinggi/sedang **diperbaiki nyata** (SEC-001..004) dengan
  bukti sebelum/sesudah; sisanya diterima secara eksplisit dengan justifikasi
  dan kondisi tinjau ulang — bukan diabaikan.
- Tidak ada risiko yang diterima hanya karena "sulit": R1 dan R3 punya jalur
  kerja jelas (keystore + secrets; upgrade mayor terjadwal).
- Prinsip pengaman: klien tidak dipercaya — kontrol sesungguhnya (rotasi
  token, otorisasi, cabut sesi) adalah kewajiban backend saat proyek menjadi
  nyata (R4).
