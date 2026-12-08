import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/snackbar_helper.dart';
import '../../domain/report_model.dart';
import '../../domain/report_matcher.dart';

// Halaman detail laporan barang dengan informasi kontak pelapor & tombol WhatsApp (Issue #11)
class ReportDetailPage extends StatelessWidget {
  final ReportModel report;
  final List<ReportModel> candidateReports;

  const ReportDetailPage({
    super.key,
    required this.report,
    this.candidateReports = const [],
  });

  // Mengubah nomor kontak pelapor menjadi tautan WhatsApp https://wa.me/<nomor>
  static Uri buildContactUri(String rawContact) {
    final trimmed = rawContact.trim();
    if (trimmed.startsWith('@')) {
      final username = trimmed.substring(1);
      return Uri.parse('https://instagram.com/$username');
    }
    if (trimmed.contains('@')) {
      return Uri.parse('mailto:$trimmed');
    }
    var digits = trimmed.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    } else if (digits.startsWith('8')) {
      digits = '62$digits';
    }
    return Uri.parse('https://wa.me/$digits');
  }

  static String formatTimestamp(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year.toString();
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute WIB';
  }

  Future<void> _contactReporter(BuildContext context) async {
    final uri = buildContactUri(report.contact);
    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        showAppSnackBar(
            context, 'Tidak dapat membuka aplikasi kontak: ${report.contact}');
      }
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(context, 'Kontak pelapor: ${report.contact}');
      }
    }
  }

  Future<void> _copyContact(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: report.contact));
    if (context.mounted) {
      showAppSnackBar(context, 'Kontak disalin: ${report.contact}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = ReportMatcher.findMatches(
      target: report,
      candidates: candidateReports,
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Laporan'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildPhotoHeader(),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: PraFindColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      Chip(
                        avatar: Icon(
                          report.type == 'LOST'
                              ? Icons.search_rounded
                              : Icons.inventory_2_outlined,
                          size: 16,
                          color: report.type == 'LOST'
                              ? PraFindColors.red
                              : PraFindColors.green,
                        ),
                        label: Text(
                            report.type == 'LOST' ? 'Hilang' : 'Ditemukan'),
                        backgroundColor: report.type == 'LOST'
                            ? const Color(0xFFFFEFEC)
                            : const Color(0xFFE7F7EF),
                        side: BorderSide.none,
                      ),
                      Chip(
                        label:
                            Text(report.isActive ? 'Masih dicari' : 'Selesai'),
                        backgroundColor: report.isActive
                            ? const Color(0xFFEAF1FF)
                            : const Color(0xFFF0F2F5),
                        side: BorderSide.none,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    report.title,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontSize: 25,
                          height: 1.15,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildInfoRow(Icons.category_outlined, 'Kategori', report.category),
            _buildInfoRow(
                Icons.location_on_outlined, 'Lokasi', report.location),
            _buildInfoRow(
              Icons.calendar_month_outlined,
              'Tanggal Kejadian',
              formatTimestamp(report.eventDate).split(' ').first,
            ),
            _buildInfoRow(
              Icons.access_time,
              'Waktu Laporan',
              formatTimestamp(report.createdAt),
            ),
            const Divider(height: 28),
            const Text(
              'Deskripsi Barang',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              report.description.isEmpty
                  ? 'Tidak ada deskripsi tambahan.'
                  : report.description,
              style: const TextStyle(fontSize: 15),
            ),
            if (report.isActive && candidateReports.isNotEmpty) ...[
              const SizedBox(height: 24),
              _buildMatchesSection(context, matches),
            ],
            const Divider(height: 28),
            const Text(
              'Informasi Pelapor',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            _buildInfoRow(
                Icons.person_outline, 'Nama Pelapor', report.reporterName),
            _buildInfoRow(Icons.chat_outlined, 'Kontak', report.contact),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    key: const Key('contact_reporter_button'),
                    onPressed: () => _contactReporter(context),
                    icon: const Icon(Icons.chat),
                    label: const Text('Hubungi Pelapor'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  key: const Key('copy_contact_button'),
                  onPressed: () => _copyContact(context),
                  icon: const Icon(Icons.copy),
                  label: const Text('Salin Kontak'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 14),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchesSection(BuildContext context, List<ReportMatch> matches) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF5FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PraFindColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: PraFindColors.blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Laporan yang mungkin cocok',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Saran otomatis berdasarkan kategori, nama barang, ciri-ciri, dan lokasi.',
            style: TextStyle(fontSize: 12, color: PraFindColors.muted),
          ),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Belum ada laporan aktif sejenis.'),
            )
          else ...[
            const SizedBox(height: 8),
            ...matches.map((match) {
              final candidate = match.report;
              return Column(
                children: [
                  ListTile(
                    key: Key('matched_report_${candidate.id}'),
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: candidate.type.toUpperCase() == 'LOST'
                          ? const Color(0xFFFFEFEC)
                          : const Color(0xFFE7F7EF),
                      child: Icon(
                        candidate.type.toUpperCase() == 'LOST'
                            ? Icons.search_rounded
                            : Icons.inventory_2_outlined,
                        color: candidate.type.toUpperCase() == 'LOST'
                            ? PraFindColors.red
                            : PraFindColors.green,
                      ),
                    ),
                    title: Text(candidate.title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${candidate.category} • ${candidate.location}'),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: match.reasons
                              .map((reason) => Chip(
                                    label: Text(reason),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                  ))
                              .toList(),
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReportDetailPage(
                          report: candidate,
                          candidateReports: candidateReports,
                        ),
                      ),
                    ),
                  ),
                  if (candidate != matches.last.report)
                    const Divider(height: 8),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyPhotoBox([String label = 'Tidak ada foto dilampirkan']) {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: const Color(0xFFEAF0F8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 48, color: Colors.grey),
          const SizedBox(height: 8),
          Text(label),
        ],
      ),
    );
  }

  Widget _buildPhotoHeader() {
    if (!report.hasImage) {
      return _buildEmptyPhotoBox();
    }

    final path = report.imagePath!.trim();
    if (path.startsWith('data:image/') && path.contains('base64,')) {
      try {
        final base64Part =
            path.split('base64,').last.replaceAll(RegExp(r'\s+'), '');
        final bytes = base64Decode(base64Part);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 220,
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  _buildEmptyPhotoBox('Foto tidak dapat dimuat'),
            ),
          ),
        );
      } catch (_) {
        return _buildEmptyPhotoBox('Foto tidak dapat dimuat');
      }
    }

    final isNetwork = path.startsWith('http://') || path.startsWith('https://');
    final isBlob = path.startsWith('blob:');
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 220,
        child: (kIsWeb || isNetwork || isBlob)
            ? Image.network(
                path,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    _buildEmptyPhotoBox('Foto tidak tersedia di perangkat ini'),
              )
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    _buildEmptyPhotoBox('Foto tidak tersedia di perangkat ini'),
              ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: PraFindColors.blue),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                  fontWeight: FontWeight.w500, color: Colors.black54),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
