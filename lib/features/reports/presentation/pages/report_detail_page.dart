import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/location_label.dart';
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

  List<String> get _reporterContacts =>
      [report.contact, report.secondaryContact]
          .map((contact) => contact.trim())
          .where((contact) => contact.isNotEmpty)
          .toList();

  String _contactActionLabel(String rawContact) {
    final trimmed = rawContact.trim();
    if (trimmed.startsWith('@')) return 'Kirim DM Instagram';
    if (trimmed.contains('@')) return 'Kirim Email';
    return 'Chat via WhatsApp';
  }

  Uri _buildPrefilledContactUri(String contact) {
    final baseUri = buildContactUri(contact);
    final message =
        'Halo ${report.reporterName}, saya menghubungi terkait laporan '
        '"${report.title}" di PraFind. Saya ingin menindaklanjuti informasi '
        'pada laporan tersebut.';

    if (baseUri.scheme == 'mailto') {
      return Uri(
        scheme: 'mailto',
        path: baseUri.path,
        queryParameters: {
          'subject': 'Tentang laporan PraFind: ${report.title}',
          'body': message,
        },
      );
    }
    if (baseUri.host == 'wa.me' && baseUri.pathSegments.isNotEmpty) {
      return Uri.https('wa.me', '/${baseUri.pathSegments.last}', {
        'text': message,
      });
    }
    if (baseUri.host == 'instagram.com' && baseUri.pathSegments.isNotEmpty) {
      return Uri.https('ig.me', '/m/${baseUri.pathSegments.last}');
    }
    return baseUri;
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
    final contacts = _reporterContacts;
    if (contacts.length > 1) {
      final selectedContact = await showModalBottomSheet<String>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pilih cara menghubungi',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                for (final contact in contacts)
                  ListTile(
                    leading: Icon(_contactIcon(contact)),
                    title: Text(_contactActionLabel(contact)),
                    subtitle: Text(contact),
                    onTap: () => Navigator.pop(sheetContext, contact),
                  ),
              ],
            ),
          ),
        ),
      );
      if (selectedContact == null || !context.mounted) return;
      await _launchReporterContact(context, selectedContact);
      return;
    }
    await _launchReporterContact(context, contacts.first);
  }

  IconData _contactIcon(String contact) {
    final trimmed = contact.trim();
    if (trimmed.startsWith('@')) return Icons.camera_alt_outlined;
    if (trimmed.contains('@')) return Icons.email_outlined;
    return Icons.chat_outlined;
  }

  Future<void> _launchReporterContact(
    BuildContext context,
    String contact,
  ) async {
    final uri = _buildPrefilledContactUri(contact);
    try {
      var launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && uri.host == 'ig.me') {
        launched = await launchUrl(
          buildContactUri(contact),
          mode: LaunchMode.externalApplication,
        );
      }
      if (!launched && context.mounted) {
        showAppSnackBar(
          context,
          'Aplikasi kontak tidak dapat dibuka. Kontak pelapor: $contact',
        );
      }
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(context, 'Kontak pelapor: $contact');
      }
    }
  }

  Future<void> _copyContact(BuildContext context) async {
    final contacts = _reporterContacts;
    final text = contacts.join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      final confirmation = contacts.length == 1
          ? 'Kontak disalin: $text'
          : '${contacts.length} kontak disalin.';
      showAppSnackBar(context, confirmation);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = ReportMatcher.findMatches(
      target: report,
      candidates: candidateReports,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Laporan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPhotoHeader(context),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: PraFindColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: PraFindColors.borderOf(context)),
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
                                  ? (PraFindColors.isDark(context)
                                        ? const Color(0xFFFFB2AC)
                                        : PraFindColors.red)
                                  : (PraFindColors.isDark(context)
                                        ? const Color(0xFFA7F0C9)
                                        : PraFindColors.green),
                            ),
                            label: Text(
                              report.type == 'LOST' ? 'Hilang' : 'Ditemukan',
                            ),
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: report.type == 'LOST'
                                  ? (PraFindColors.isDark(context)
                                        ? const Color(0xFFFFB2AC)
                                        : PraFindColors.red)
                                  : (PraFindColors.isDark(context)
                                        ? const Color(0xFFA7F0C9)
                                        : PraFindColors.green),
                            ),
                            backgroundColor: report.type == 'LOST'
                                ? PraFindColors.redTintOf(context)
                                : PraFindColors.greenTintOf(context),
                            side: BorderSide.none,
                          ),
                          Chip(
                            label: Text(
                              report.isActive ? 'Masih dicari' : 'Selesai',
                            ),
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: report.isActive
                                  ? PraFindColors.primaryOf(context)
                                  : PraFindColors.mutedOf(context),
                            ),
                            backgroundColor: report.isActive
                                ? (PraFindColors.isDark(context)
                                      ? PraFindColors.primaryOf(context)
                                            .withValues(alpha: 0.16)
                                      : const Color(0xFFEAF1FF))
                                : (PraFindColors.isDark(context)
                                      ? const Color(0xFF23372C)
                                      : const Color(0xFFF0F2F5)),
                            side: BorderSide.none,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        report.title,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontSize: 25,
                              height: 1.15,
                              color: PraFindColors.primaryOf(context),
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _buildStatusGuide(context),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: PraFindColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: PraFindColors.borderOf(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoRow(
                        Icons.category_outlined,
                        'Kategori',
                        report.category,
                      ),
                      _buildInfoRow(
                        Icons.location_on_outlined,
                        'Lokasi',
                        LocationLabel.isRawGps(report.location)
                            ? 'Perkiraan lokasi GPS (konfirmasi detail gedung ke pelapor)'
                            : LocationLabel.format(report.location),
                      ),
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
                      Text(
                        'Deskripsi Barang',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: PraFindColors.primaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        report.description.isEmpty
                            ? 'Tidak ada deskripsi tambahan.'
                            : report.description,
                        style: const TextStyle(fontSize: 15),
                      ),
                    ],
                  ),
                ),
                if (report.isActive && candidateReports.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _buildMatchesSection(context, matches),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: PraFindColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: PraFindColors.borderOf(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Informasi Pelapor',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: PraFindColors.primaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildInfoRow(
                        Icons.person_outline,
                        'Nama Pelapor',
                        report.reporterName,
                      ),
                      _buildInfoRow(
                        Icons.chat_outlined,
                        'Kontak utama',
                        report.contact,
                      ),
                      if (report.secondaryContact.trim().isNotEmpty)
                        _buildInfoRow(
                          Icons.alternate_email_rounded,
                          'Kontak alternatif',
                          report.secondaryContact,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _buildContactActions(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusGuide(BuildContext context) {
    final isActive = report.isActive;
    final isFound = report.type.toUpperCase() == 'FOUND';
    final title = isActive
        ? (isFound ? 'Menunggu diserahkan' : 'Masih dalam pencarian')
        : 'Laporan selesai';
    final message = isActive
        ? (isFound
              ? 'Hubungi pelapor untuk mengatur penyerahan barang. Tandai selesai setelah barang diterima pemilik.'
              : 'Jika barang sudah kembali, buka menu laporan Anda dan konfirmasi bahwa pencarian selesai.')
        : (isFound
              ? 'Laporan ini selesai setelah barang diserahkan kepada pemilik.'
              : 'Laporan ini selesai setelah barang ditemukan kembali.');
    final tint = isActive ? PraFindColors.amber : PraFindColors.green;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tint.withValues(
          alpha: PraFindColors.isDark(context) ? 0.14 : 0.10,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: tint.withValues(
            alpha: PraFindColors.isDark(context) ? 0.36 : 0.28,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isActive ? Icons.pending_actions_rounded : Icons.verified_rounded,
            color: isActive
                ? (PraFindColors.isDark(context)
                      ? PraFindColors.amber
                      : PraFindColors.ink)
                : (PraFindColors.isDark(context)
                      ? const Color(0xFFA7F0C9)
                      : PraFindColors.green),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: PraFindColors.primaryOf(context)),
                ),
                const SizedBox(height: 4),
                Text(message, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactActions(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final contactButton = Tooltip(
        message: _reporterContacts.length > 1
            ? 'Pilih kontak pelapor'
            : _contactActionLabel(report.contact),
        child: ElevatedButton.icon(
          key: const Key('contact_reporter_button'),
          onPressed: () => _contactReporter(context),
          icon: const Icon(Icons.send_rounded),
          label: const Text('Hubungi Pelapor'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(48, 52),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            backgroundColor: PraFindColors.isDark(context)
                ? const Color(0xFF237A57)
                : Colors.green.shade700,
            foregroundColor: Colors.white,
          ),
        ),
      );
      final copyButton = OutlinedButton.icon(
        key: const Key('copy_contact_button'),
        onPressed: () => _copyContact(context),
        icon: const Icon(Icons.copy),
        label: const Text('Salin Kontak'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        ),
      );
      if (constraints.maxWidth < 460) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [contactButton, const SizedBox(height: 10), copyButton],
        );
      }
      return Row(
        children: [
          Expanded(child: contactButton),
          const SizedBox(width: 10),
          copyButton,
        ],
      );
    },
  );

  Widget _buildMatchesSection(BuildContext context, List<ReportMatch> matches) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PraFindColors.isDark(context)
            ? PraFindColors.surfaceOf(context)
            : const Color(0xFFEFF5FF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: PraFindColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: PraFindColors.primaryOf(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Laporan yang mungkin cocok',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: PraFindColors.primaryOf(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Saran otomatis berdasarkan kategori, nama barang, ciri-ciri, dan lokasi.',
            style: TextStyle(
              fontSize: 12,
              color: PraFindColors.mutedOf(context),
            ),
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
                          ? PraFindColors.redTintOf(context)
                          : PraFindColors.greenTintOf(context),
                      child: Icon(
                        candidate.type.toUpperCase() == 'LOST'
                            ? Icons.search_rounded
                            : Icons.inventory_2_outlined,
                        color: candidate.type.toUpperCase() == 'LOST'
                            ? (PraFindColors.isDark(context)
                                  ? const Color(0xFFFFB2AC)
                                  : PraFindColors.red)
                            : (PraFindColors.isDark(context)
                                  ? const Color(0xFFA7F0C9)
                                  : PraFindColors.green),
                      ),
                    ),
                    title: Text(
                      candidate.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${candidate.category} • ${LocationLabel.format(candidate.location)}',
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: match.reasons
                              .map(
                                (reason) => Chip(
                                  label: Text(reason),
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                    trailing: Icon(
                      Icons.chevron_right,
                      color: PraFindColors.mutedOf(context),
                    ),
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

  Widget _buildEmptyPhotoBox(
    BuildContext context, [
    String label = 'Tidak ada foto dilampirkan',
  ]) {
    final height = MediaQuery.sizeOf(context).width >= 700 ? 300.0 : 180.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: PraFindColors.isDark(context)
            ? PraFindColors.surfaceOf(context)
            : const Color(0xFFEAF0F8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PraFindColors.borderOf(context)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LocationLabel.categoryIcon(report.category, title: report.title),
            size: 48,
            color: PraFindColors.mutedOf(context),
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(color: PraFindColors.mutedOf(context))),
        ],
      ),
    );
  }

  Widget _buildPhotoHeader(BuildContext context) {
    if (!report.hasImage) {
      return _buildEmptyPhotoBox(context);
    }

    final path = report.imagePath!.trim();
    final height = MediaQuery.sizeOf(context).width >= 700 ? 320.0 : 220.0;
    if (path.startsWith('data:image/') && path.contains('base64,')) {
      try {
        final base64Part = path
            .split('base64,')
            .last
            .replaceAll(RegExp(r'\s+'), '');
        final bytes = base64Decode(base64Part);
        return ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: height,
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  _buildEmptyPhotoBox(context, 'Foto tidak dapat dimuat'),
            ),
          ),
        );
      } catch (_) {
        return _buildEmptyPhotoBox(context, 'Foto tidak dapat dimuat');
      }
    }

    final isNetwork = path.startsWith('http://') || path.startsWith('https://');
    final isBlob = path.startsWith('blob:');
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: height,
        child: (kIsWeb || isNetwork || isBlob)
            ? Image.network(
                path,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _buildEmptyPhotoBox(
                  context,
                  'Foto tidak tersedia di perangkat ini',
                ),
              )
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _buildEmptyPhotoBox(
                  context,
                  'Foto tidak tersedia di perangkat ini',
                ),
              ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Semantics(
      container: true,
      label: '$label: $value',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                constraints.maxWidth < 430 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.2;
            final labelRow = Row(
              mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: PraFindColors.primaryOf(context)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: PraFindColors.mutedOf(context),
                    ),
                  ),
                ),
              ],
            );
            if (compact) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    labelRow,
                    Padding(
                      padding: const EdgeInsets.only(left: 28, top: 3),
                      child: Text(value, softWrap: true),
                    ),
                  ],
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 170, child: labelRow),
                  const SizedBox(width: 10),
                  Expanded(child: Text(value, softWrap: true)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
