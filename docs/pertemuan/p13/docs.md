# Dokumentasi Praktikum Pertemuan ke-13 — PraFind

- **Topik:** Project review, perbaikan bug, peningkatan UI, dan fitur kecil
- **Tanggal dokumentasi:** 9 Desember 2026
- **Branch pengembangan:** `V1.1`
- **Repositori:** <https://github.com/Dherlyaa/PraFind>

## 1. Ringkasan

PraFind adalah aplikasi Flutter untuk latihan pelaporan barang hilang dan ditemukan di lingkungan kampus. Pada pertemuan ini, aplikasi ditinjau dan diperbaiki pada alur laporan, pencarian, autentikasi, serta tampilan halaman. Aplikasi dibuat sebagai tugas sumatif pemrograman mobile dan menggunakan backend demo; aplikasi ini bukan layanan resmi untuk mahasiswa.

## 2. Perbaikan Bug

1. **Laporan yang dihapus muncul kembali setelah sinkronisasi** — daftar ID yang dihapus disimpan di `SharedPreferences` dan digunakan saat menggabungkan data server dengan cache lokal.
2. **Pencarian tanpa hasil tidak memberi arahan yang sesuai** — keadaan data kosong dibedakan antara daftar server yang memang kosong dan pencarian/filter yang tidak menemukan hasil. Kondisi kedua menampilkan tombol **Reset Pencarian & Filter**. Kolom pencarian juga menyediakan tombol untuk menghapus query.
3. **Tautan WhatsApp untuk nomor berawalan `8` tidak memiliki kode negara** — nomor dinormalisasi ke format Indonesia `62` sebelum tautan kontak dibuat.
4. **Laporan baru dapat tampil ganda setelah server memberi ID berbeda** — repository mencocokkan fingerprint laporan saat menyimpan dan menggabungkan data. Daftar juga memiliki ruang bawah agar aksi pada kartu terakhir tidak tertutup tombol buat laporan.
5. **Foto tidak terbaca setelah laporan diambil dari server** — foto diserialisasi sebagai Data URL Base64 dan ditampilkan dari data gambar tersebut. Pemilihan foto membatasi ukuran gambar, dan aplikasi memberi pesan jika data foto melebihi batas pemrosesan.
6. **Kegagalan menyimpan laporan sulit diketahui penyebabnya** — status proses simpan ditampilkan pada tombol, dan pesan kegagalan dari repository ditampilkan kepada pengguna agar dapat membedakan masalah validasi, koneksi, atau respons server.
7. **Tombol reset pencarian tertutup navigasi bawah dan tampilan error overflow pada layar pendek** — header dan filter disederhanakan saat daftar kosong/error, sedangkan konten kosong dan pesan error dapat discroll sehingga tombol tetap terlihat dan dapat disentuh.

## 3. Fitur dan Perubahan UI

### 3.1 Pembuatan dan pengeditan laporan

- Form dibuat dalam bagian **Detail barang**, **Lokasi & tanggal**, dan **Kontak pelapor**.
- Pilihan jenis laporan menampilkan label **Kehilangan (LOST)** dan **Menemukan (FOUND)**.
- Pelapor dapat memilih **tanggal kejadian**. Nilai `eventDate` disimpan pada `ReportModel`, dikirim/diterima melalui JSON, dan tetap memiliki nilai bawaan dari tanggal laporan lama yang belum memiliki field tersebut.
- Sebelum pengiriman, dialog pratinjau menampilkan jenis, barang, kategori, lokasi, tanggal kejadian, identitas dan kontak pelapor, serta foto jika tersedia. Pengguna dapat kembali memperbaiki form atau mengirim laporan.
- Tombol kirim menampilkan indikator **Menyimpan...** saat proses berlangsung dan menampilkan hasil berhasil/gagal melalui notifikasi.
- Foto yang dipilih dapat diperiksa dan dihapus sebelum form dikirim.
- Form edit laporan tersedia untuk pemilik laporan atau admin; kategori, judul, deskripsi, lokasi, dan tanggal kejadian dapat diperbarui.

### 3.2 Daftar dan detail laporan

- Kartu laporan menampilkan kategori, lokasi, tanggal kejadian, tipe **Hilang/Ditemukan**, serta status **Aktif/Selesai**.
- Filter mencakup tipe, status, kategori, dan lokasi. Pencarian dapat dihapus dan filter dapat direset.
- Keadaan kosong karena pencarian dapat discroll agar tetap dapat digunakan pada layar pendek.
- Detail laporan menampilkan tanggal kejadian secara terpisah dari waktu laporan dibuat, serta informasi kontak pelapor.
- Aksi yang tersedia mengikuti hak pemilik laporan/admin: edit, tandai selesai, dan hapus. Penghapusan menyediakan opsi urungkan.
- Kontak pelapor dapat disalin atau dibuka melalui aplikasi yang sesuai.

### 3.3 Ringkasan, navigasi, dan tampilan

- Navigasi bawah menyediakan tab **Laporan**, **Ringkasan**, **Akun**, dan **Buat**.
- Halaman ringkasan memperlihatkan jumlah laporan kehilangan, ditemukan, dan masih aktif, serta daftar laporan terbaru.
- Tab akun menampilkan nama dan peran akun serta tombol keluar.
- Tema Material 3 menggunakan warna, kartu, kolom input, tombol, dan jarak yang konsisten untuk mengurangi kesan polos dan meningkatkan keterbacaan.

### 3.4 Empat peningkatan lanjutan

- **Laporan Saya:** daftar dapat dibatasi ke laporan dengan `ownerId` akun yang sedang aktif. Jika belum ada laporan milik akun tersebut, aplikasi menampilkan keadaan kosong dan tombol untuk membuat laporan.
- **Simpan draf otomatis:** isi teks, kategori, tipe, tanggal, nama, dan kontak disimpan lokal dengan kunci yang dipisahkan per akun. Foto tidak ikut disimpan. Form memberi tahu pengguna bahwa nama dan kontak tersimpan pada perangkat; tombol **Hapus draf** menghapus isi draf.
- **Pengurutan:** daftar dapat diurutkan menurut waktu laporan terbaru, tanggal kejadian terbaru, atau nama barang A–Z.
- **Aksesibilitas dan layar sempit:** label jenis laporan dipendekkan pada layar sangat kecil, badge status dapat berpindah baris, tombol aksi kartu berubah menjadi menu pada layar ponsel, kontrol foto memakai tata letak yang dapat membungkus, dan tampilan kosong/error dapat discroll tanpa tertutup navigasi.

### 3.5 Pencocokan laporan

- Pada detail laporan aktif, aplikasi mencari laporan aktif dengan jenis berlawanan (`LOST` ↔ `FOUND`).
- Peringkat kecocokan mempertimbangkan kategori, kata yang sama pada nama/deskripsi barang, serta kesamaan lokasi. Maksimal tiga saran teratas ditampilkan.
- Setiap saran menyertakan alasan yang cocok, seperti **Kategori sama**, **Nama barang mirip**, **Ciri-ciri mirip**, atau **Lokasi serupa**. Pengguna dapat membuka detail laporan saran untuk meninjau sebelum menghubungi pelapor.

## 4. Autentikasi dan Penyimpanan Sesi

- Registrasi dan login memvalidasi email domain Pradita (`@student.pradita.ac.id` atau `@pradita.ac.id`) serta password minimal enam karakter.
- Registrasi memeriksa email di endpoint pengguna, menyimpan nama, email, hash password, dan salt, lalu meminta pengguna login untuk memvalidasi akun.
- Login standar memvalidasi akun terhadap data pengguna. Hash password digunakan untuk menghindari penyimpanan password mentah pada alur yang sudah memakai format baru.
- Sesi login default berlaku **15 menit** dan diperiksa saat aplikasi memulihkan sesi.
- Login biometrik dapat diaktifkan setelah login dan diverifikasi oleh perangkat. Jika biometrik tidak tersedia, pengguna dapat memakai email dan password.
- Logout menghapus data sesi aktif.

## 5. Catatan Implementasi dan Batasan

- Data laporan dan pengguna menggunakan endpoint demo MockAPI yang dikonfigurasi di repository. Karena itu, ketersediaan dan perilaku penyimpanan bergantung pada layanan demo tersebut.
- Draf menggunakan penyimpanan lokal `SharedPreferences` untuk kebutuhan tugas; isinya tidak dienkripsi. Jangan gunakan data pribadi sungguhan pada build demonstrasi ini.
- Hashing password di sisi aplikasi merupakan perlindungan untuk kebutuhan demonstrasi. Untuk sistem sungguhan, autentikasi dan pengelolaan kredensial harus dilakukan oleh backend tepercaya.
- Login biometrik hanya memakai kemampuan perangkat yang tersedia; aplikasi tidak membaca atau menyimpan data sidik jari.
- Aplikasi ini merupakan tugas pembelajaran, bukan sistem operasional resmi kampus.

## 6. Verifikasi

- **`flutter test`:** seluruh **227 test lulus** setelah penambahan pencocokan laporan serta perbaikan tampilan kosong/error dan empat peningkatan lanjutan pada bagian 3.4.
- **`flutter analyze --no-fatal-infos`:** dokumentasi sebelumnya mencatat tidak ada temuan analyzer. Perintah ini tidak dijalankan ulang sebagai bagian dari pembaruan dokumentasi ini.
