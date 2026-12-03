# Laporan Praktikum Pertemuan ke-12 — Arsitektur Kode & Keamanan Log Aplikasi (`PraFind`)

- **Tanggal:** 4 Desember 2026
- **Branch Pengembangan:** `V1.1`
- **Repositori:** `https://github.com/Dherlyaa/PraFind`

## 1. Penjelasan & Alasan Pemilihan Arsitektur Folder
Proyek `PraFind` menerapkan pola **Feature-First Layered Architecture**:
- **`lib/core/` (`security/`, `utils/`, `constants/`, `widgets/`):** Menyimpan komponen bersama dan kebijakan keamanan terpusat (`LogSanitizer`, `AppLogger`) sehingga tidak terjadi duplikasi logika sensitif pada lapisan antarmuka pengguna.
- **`lib/features/` (`auth/` dan `reports/`):** Mengisolasi setiap domain bisnis ke dalam lapisan `data/`, `domain/`, dan `presentation/` sehingga perubahan pada satu fitur tidak memengaruhi fitur lain (*high cohesion, low coupling*).
- **`test/` (`test/core/` dan `test/features/`):** Mencerminkan struktur `lib/` secara langsung sehingga lokasi pengujian unit maupun widget mudah ditelusuri.

## 2. Identifikasi Risiko & Perbaikan
- **Fitur & Pemicu:** Pembuatan laporan baru (`CreateReportPage`) saat mengambil koordinat GPS dan sinkronisasi laporan (`ReportRepository`) saat melakukan request HTTP.
- **Data Terpapar (Sebelum):** Koordinat GPS presisi (`latitude, longitude`), URI lengkap endpoint, kata kunci pencarian pengguna, dan objek exception mentah tercatat ke log tanpa pembatasan `kDebugMode`.
- **Implementasi Perbaikan (Sesudah):**
  1. Membuat `LogSanitizer` (`lib/core/security/log_sanitizer.dart`) untuk menyamarkan koordinat, URI, email, nomor telepon, dan token.
  2. Membatasi seluruh metode `AppLogger` (`lib/core/utils/app_logger.dart`) hanya aktif pada `kDebugMode`.
  3. Mengubah log HTTP pada `ReportRepository` menggunakan `AppLogger.httpEvent` agar hanya mencatat nama kejadian tetap (`ReportFetchSuccess` / `ReportFetchFailed`), `StatusCode`, dan `Duration` dalam milidetik.

## 3. Verifikasi Pengujian
- `flutter analyze --no-fatal-infos`: 0 galat (*No issues found*).
- `flutter test test/core/security/log_sanitizer_test.dart`: Lulus seluruh 4 skenario penyamaran koordinat, URI, email, telepon, token, serta simulasi HTTP 200 & HTTP 503.
- `flutter test`: Seluruh 216 unit & widget test lulus tanpa galat.
![alt text](unit&widgetTest.png)