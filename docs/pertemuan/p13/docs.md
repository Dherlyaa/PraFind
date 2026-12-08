# Laporan Praktikum Pertemuan ke-13 — Project Review, Bug Fixing, & Small Features (`PraFind`)

- **Tanggal:** 8 Desember 2026
- **Branch Pengembangan:** `V1.1`
- **Repositori:** `https://github.com/Dherlyaa/PraFind`

## 1. Project Review
Peninjauan kode dilakukan pada modul fitur (`lib/features/auth/` dan `lib/features/reports/`). Struktur *Feature-First Layered* dan sanitasi log P12 sudah berjalan baik, namun ditemukan lima *bug* fungsional serta peluang peningkatan UX pada daftar, form, dan detail laporan.

## 2. Finding Bug & Fixing Bug
1. **Bug #1 — Laporan Terhapus Muncul Kembali Saat Sinkronisasi (`ReportRepository`):**
   - **Perbaikan:** Menyimpan daftar ID terhapus (`prafind_deleted_report_ids_v1`) di `SharedPreferences` dan menyaringnya pada `_mergeRemoteAndLocal` agar laporan yang dihapus tidak muncul kembali saat `fetchReports()`.
2. **Bug #2 — Pesan Kosong Tidak Akurat Saat Pencarian Nihil & Tidak Ada Tombol Clear (`ReportListPage`):**
   - **Perbaikan:** Membedakan tampilan kosong akibat pencarian/filter nihil (`'Tidak ada laporan yang cocok dengan pencarian atau filter.'` + tombol `Reset Pencarian & Filter`) dengan kondisi server kosong (`'Data dari server kosong.'`), serta menambahkan tombol `Clear` pada kolom pencarian.
3. **Bug #3 — Tautan WhatsApp Tanpa Kode Negara untuk Nomor Awalan `8xxx` (`ReportDetailPage`):**
   - **Perbaikan:** Memperbarui `ReportDetailPage.buildContactUri` agar otomatis menambahkan awalan `62` pada nomor yang diawali digit `8`.
4. **Bug #4 — Duplikasi Laporan Baru & Tombol Aksi Terbawah Tertutup FAB (`ReportRepository` & `ReportListPage`):**
   - **Perbaikan:** Menambahkan pencocokan *fingerprint* laporan pada `submitReport` dan `_mergeRemoteAndLocal` agar laporan baru tidak tampil ganda saat ID server berbeda dari ID klien, serta menambahkan `padding: EdgeInsets.only(bottom: 88)` pada `ListView.builder` agar kartu terbawah tidak tertutup tombol `+ Buat Laporan`.
5. **Bug #5 — Foto Barang Hilang Setelah Refresh atau Dibuka di Perangkat Lain (`CreateReportPage`, `ReportListPage`, `ReportDetailPage`):**
   - **Perbaikan:** Mengonversi foto menjadi *Data URL Base64* terkompresi (`targetWidth: 320`) sebelum dikirim ke API dan merendernya menggunakan `Image.memory` sehingga foto tetap tampil setelah halaman di-*refresh* maupun dibuka dari perangkat lain.

## 3. Add Small Features
1. **Filter Cepat Tipe & Status Laporan (`ReportListPage` & `ReportListNotifier`):** Filter `Semua`, `Kehilangan (LOST)`, `Ditemukan (FOUND)`, `Aktif`, dan `Selesai`.
2. **Tombol Salin Kontak Pelapor (`ReportDetailPage`):** Menyalin kontak pelapor ke *clipboard* dengan notifikasi `SnackBar`.
3. **Tombol Hapus Foto Terpilih (`CreateReportPage`) & Tombol Keluar Sesi (`ReportListPage`):** Menghapus foto yang salah pilih sebelum submit serta keluar sesi kembali ke `LoginPage`.

## 4. Verifikasi Pengujian
- `flutter analyze --no-fatal-infos`: 0 galat (*No issues found*).
- `flutter test test/features/reports/p13_review_fixes_features_test.dart`: Lulus seluruh 7 pengujian *bug fix* & *small features*.
- `flutter test`: Seluruh 223 unit & widget test lulus.

## 5. Peningkatan Autentikasi: Email Pradita, Durasi Auto-Login, & Fingerprint
1. **Validasi Email Pradita & Password (`AuthSessionService` & `LoginPage`):**
   - Wajib menggunakan domain `@student.pradita.ac.id` atau `@pradita.ac.id` dengan password minimal 6 karakter.
2. **Durasi Auto-Login (`AuthSessionService`):**
   - Menyimpan waktu kedaluwarsa sesi (`prafind_auth_expires_at_v1`) dengan pilihan durasi **5, 15, atau 30 menit** sehingga sesi tetap aktif saat halaman di-*refresh* (`Cmd+R` / `F5`) selama belum kedaluwarsa.
3. **Login Cepat Fingerprint (`LoginPage` & `AuthSessionService`):**
   - Setelah login pertama berhasil, opsi **Login Cepat Fingerprint** aktif pada `LoginPage` untuk masuk kembali secara instan tanpa mengetik ulang kredensial.

## 5. Peningkatan Autentikasi: Validasi Database User, Registrasi Wajib, Auto-Login 15 Menit, & Fingerprint
1. **Validasi Database Pengguna (`AuthSessionService` & `LoginPage`):**
   - Memeriksa keberadaan email Pradita (`@student.pradita.ac.id` / `@pradita.ac.id`) pada endpoint `/users` sebelum mengizinkan akses masuk.
2. **Pendaftaran Wajib ke Database (`registerUser`):**
   - Jika email belum terdaftar di database, pengguna diarahkan ke formulir **Daftar Akun** untuk menyimpan Nama Lengkap, Email Pradita, dan Password ke database (`/users`), lalu wajib login ulang untuk memvalidasi kredensial terhadap database.
3. **Auto-Login Default 15 Menit & Login Cepat Fingerprint:**
   - Sesi login otomatis bertahan selama **15 menit** saat halaman di-*refresh*, dan setelah sesi berakhir atau logout, mahasiswa dapat masuk kembali secara instan menggunakan tombol **Login Cepat Fingerprint**.
