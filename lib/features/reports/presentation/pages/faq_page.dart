import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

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
  Widget build(BuildContext context) {
    final isDark = PraFindColors.isDark(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bantuan & FAQ')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [Color(0xFF1A3A2B), Color(0xFF12281E)]
                        : const [PraFindColors.ink, PraFindColors.blueDark],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: PraFindColors.amber.withValues(
                      alpha: isDark ? 0.34 : 0.25,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.help_outline_rounded,
                        color: PraFindColors.amber,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pertanyaan yang sering ditanyakan',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.2,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Panduan singkat menggunakan PraFind.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFFDDE7E2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (final item in _items)
                Card(
                  color: PraFindColors.surfaceOf(context),
                  elevation: 0,
                  clipBehavior: Clip.antiAlias,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: PraFindColors.borderOf(context)),
                  ),
                  child: ExpansionTile(
                    shape: const Border(),
                    collapsedShape: const Border(),
                    iconColor: PraFindColors.primaryOf(context),
                    collapsedIconColor: PraFindColors.mutedOf(context),
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: PraFindColors.primaryOf(context)
                            .withValues(alpha: isDark ? 0.16 : 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.help_outline_rounded,
                        size: 20,
                        color: PraFindColors.primaryOf(context),
                      ),
                    ),
                    title: Text(
                      item.$1,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: PraFindColors.primaryOf(context),
                      ),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          item.$2,
                          style: TextStyle(
                            height: 1.45,
                            color: PraFindColors.mutedOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
