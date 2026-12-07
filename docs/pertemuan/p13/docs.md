# Laporan Praktikum Pertemuan ke-13 — Project Review, Bug Fixing, & Small Features (`PraFind`)

- **Tanggal:** 7 Desember 2026
- **Branch Pengembangan:** `V1.1`
- **Repositori:** `https://github.com/Dherlyaa/PraFind`

## 1. Project Review
Peninjauan kode dilakukan pada seluruh modul fitur (`lib/features/auth/` dan `lib/features/reports/`). Struktur *Feature-First Layered* dan sanitasi log P12 sudah berfungsi dengan baik, namun ditemukan tiga *bug* fungsional pada sinkronisasi penghapusan data, umpan balik pencarian kosong, dan normalisasi tautan WhatsApp.

## 2. Finding Bug & Fixing Bug
1. **Bug #1 — Laporan Terhapus Muncul Kembali Saat Sinkronisasi (`ReportRepository`):**
   - **Perbaikan:** Menyimpan daftar ID terhapus (`prafind_deleted_report_ids_v1`) di `SharedPreferences` dan menyaringnya pada `_mergeRemoteAndLocal` sehingga laporan yang dihapus tidak muncul kembali saat `fetchReports()`.
2. **Bug #2 — Pesan Kosong Tidak Akurat Saat Pencarian Nihil & Tidak Ada Tombol Clear (`ReportListPage`):**
   - **Perbaikan:** Membedakan tampilan kosong akibat pencarian/filter nihil (`'Tidak ada laporan yang cocok dengan pencarian atau filter.'` + tombol `Reset Pencarian & Filter`) dengan kondisi server kosong (`'Data dari server kosong.'`), serta menambahkan tombol `Clear` pada input pencarian.
3. **Bug #3 — Tautan WhatsApp Tanpa Kode Negara untuk Nomor Awalan `8xxx` (`ReportDetailPage`):**
   - **Perbaikan:** Memperbarui `ReportDetailPage.buildContactUri` agar otomatis menambahkan awalan `62` pada nomor yang diawali digit `8`.

## 3. Add Small Features
1. **Filter Cepat Tipe & Status Laporan (`ReportListPage` & `ReportListNotifier`):** Filter `Semua`, `Kehilangan (LOST)`, `Ditemukan (FOUND)`, `Aktif`, dan `Selesai`.
2. **Tombol Salin Kontak Pelapor (`ReportDetailPage`):** Menyalin kontak pelapor ke *clipboard* dengan notifikasi `SnackBar`.
3. **Tombol Hapus Foto Terpilih (`CreateReportPage`) & Tombol Keluar Sesi (`ReportListPage`):** Menghapus foto yang salah pilih sebelum submit serta keluar sesi kembali ke `LoginPage`.

## 4. Verifikasi Pengujian
- `flutter analyze --no-fatal-infos`: 0 galat (*No issues found*).
- `flutter test test/features/reports/p13_review_fixes_features_test.dart`: Lulus seluruh 6 pengujian *bug fix* & *small features*.
- `flutter test`: Seluruh 222 unit & widget test lulus.
