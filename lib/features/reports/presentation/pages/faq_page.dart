import 'package:material_ui/material_ui.dart';

class FaqPage extends StatelessWidget {
  const FaqPage({super.key});

  static const _items = <(String, String)>[
    (
      'Bagaimana membuat laporan?',
      'Pilih Buat laporan, tentukan barang hilang atau ditemukan, lalu isi nama barang, kategori, ciri-ciri, lokasi, tanggal, dan minimal satu kontak yang bisa dihubungi.',
    ),
    (
      'Bagaimana menghubungi pelapor?',
      'Buka detail laporan lalu tekan Hubungi Pelapor. PraFind akan membuka WhatsApp, email, atau Instagram sesuai format kontak yang dicantumkan.',
    ),
    (
      'Bagaimana menandai laporan selesai?',
      'Buka Laporan saya. Untuk barang hilang, tandai selesai jika sudah ditemukan. Untuk barang temuan, tandai selesai setelah diserahkan kepada pemilik.',
    ),
    (
      'Mengapa laporan saya belum terlihat di perangkat lain?',
      'Pastikan perangkat menggunakan akun yang sama dan tersambung ke internet. Tarik layar ke bawah untuk memuat ulang daftar laporan.',
    ),
    (
      'Apakah foto dan kontak saya terlihat oleh pengguna lain?',
      'Informasi yang dicantumkan pada laporan dapat dilihat pengguna PraFind agar mereka dapat mengenali barang dan menghubungi pelapor. Cantumkan kontak yang memang bersedia Anda bagikan.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bantuan & FAQ')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Pertanyaan yang sering ditanyakan',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text('Panduan singkat menggunakan PraFind.'),
        const SizedBox(height: 16),
        for (final item in _items)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              leading: const Icon(Icons.help_outline_rounded),
              title: Text(item.$1),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [Text(item.$2)],
            ),
          ),
      ],
    ),
  );
}
