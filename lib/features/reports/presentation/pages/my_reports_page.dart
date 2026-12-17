import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/location_label.dart';
import '../../../auth/domain/auth_session.dart';
import '../../domain/report_model.dart';
import '../providers/report_list_provider.dart';
import 'create_report_page.dart';
import 'report_detail_page.dart';

class MyReportsPage extends ConsumerStatefulWidget {
  const MyReportsPage({super.key});

  @override
  ConsumerState<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends ConsumerState<MyReportsPage> {
  bool _showResolved = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reportListProvider);
    final reports =
        state.allReports
            .where((report) => report.ownerId == AuthSession.currentUserId)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final activeCount = reports.where((report) => report.isActive).length;
    final resolvedCount = reports.where((report) => report.isResolved).length;
    final visible = reports
        .where((report) => _showResolved ? report.isResolved : report.isActive)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan saya')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(reportListProvider.notifier).loadReports(),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: PraFindColors.isDark(context)
                          ? const [Color(0xFF1A3A2B), Color(0xFF12281E)]
                          : const [PraFindColors.ink, PraFindColors.blueDark],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: PraFindColors.amber.withValues(
                        alpha: PraFindColors.isDark(context) ? 0.34 : 0.25,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.inventory_2_outlined,
                        color: Colors.white,
                        size: 30,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          '$activeCount laporan berjalan · $resolvedCount selesai',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth < 440
                      ? Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              avatar: const Icon(
                                Icons.search_rounded,
                                size: 18,
                              ),
                              label: Text('Berjalan ($activeCount)'),
                              selected: !_showResolved,
                              onSelected: (_) =>
                                  setState(() => _showResolved = false),
                            ),
                            ChoiceChip(
                              avatar: const Icon(
                                Icons.check_circle_outline,
                                size: 18,
                              ),
                              label: Text('Selesai ($resolvedCount)'),
                              selected: _showResolved,
                              onSelected: (_) =>
                                  setState(() => _showResolved = true),
                            ),
                          ],
                        )
                      : SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(
                              value: false,
                              label: Text('Berjalan ($activeCount)'),
                              icon: const Icon(Icons.search_rounded),
                            ),
                            ButtonSegment(
                              value: true,
                              label: Text('Selesai ($resolvedCount)'),
                              icon: const Icon(Icons.check_circle_outline),
                            ),
                          ],
                          selected: {_showResolved},
                          onSelectionChanged: (value) =>
                              setState(() => _showResolved = value.first),
                        ),
                ),
                const SizedBox(height: 12),
                if (state.status == ListStatus.initialLoading &&
                    reports.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(36),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 44),
                    child: Card(
                      color: PraFindColors.surfaceOf(context),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                        side: BorderSide(
                          color: PraFindColors.borderOf(context),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: PraFindColors.primaryOf(context)
                                    .withValues(
                                      alpha: PraFindColors.isDark(context)
                                          ? 0.16
                                          : 0.09,
                                    ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _showResolved
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.search_off_rounded,
                                size: 34,
                                color: PraFindColors.primaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _showResolved
                                  ? 'Belum ada laporan yang selesai'
                                  : 'Belum ada laporan yang berjalan',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: PraFindColors.primaryOf(context),
                                  ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _showResolved
                                  ? 'Laporan yang sudah ditutup akan tersimpan di sini.'
                                  : 'Buat laporan kehilangan atau temuan untuk memulai.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: PraFindColors.mutedOf(context),
                                  ),
                            ),
                            if (!_showResolved) ...[
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const CreateReportPage(),
                                  ),
                                ),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('Buat laporan'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  for (final report in visible)
                    _MyReportCard(
                      report: report,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReportDetailPage(
                            report: report,
                            candidateReports: state.allReports,
                          ),
                        ),
                      ),
                      onResolve: () => _confirmResolved(report),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmResolved(ReportModel report) async {
    final isFound = report.type.toUpperCase() == 'FOUND';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isFound ? 'Barang sudah diserahkan?' : 'Barang sudah ditemukan?',
        ),
        content: Text(
          isFound
              ? 'Tandai selesai setelah barang diserahkan kepada pemiliknya.'
              : 'Tandai selesai jika barang sudah ditemukan kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Periksa lagi nanti'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, tandai selesai'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(reportListProvider.notifier).markAsResolved(report);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status gagal diperbarui: $error')),
      );
    }
  }
}

class _MyReportCard extends StatelessWidget {
  const _MyReportCard({
    required this.report,
    required this.onTap,
    required this.onResolve,
  });

  final ReportModel report;
  final VoidCallback onTap;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) => Card(
    color: PraFindColors.surfaceOf(context),
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: PraFindColors.borderOf(context)),
    ),
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: CircleAvatar(
        backgroundColor: report.isResolved
            ? PraFindColors.greenTintOf(context)
            : (PraFindColors.isDark(context)
                  ? PraFindColors.primaryOf(context).withValues(alpha: 0.16)
                  : const Color(0xFFEAF0FF)),
        child: Icon(
          report.isResolved
              ? Icons.check_circle_outline
              : Icons.inventory_2_outlined,
          color: report.isResolved
              ? (PraFindColors.isDark(context)
                    ? const Color(0xFFA7F0C9)
                    : PraFindColors.green)
              : PraFindColors.primaryOf(context),
        ),
      ),
      title: Text(
        report.title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: PraFindColors.primaryOf(context),
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Text(
          '${report.type.toUpperCase() == 'LOST' ? 'Hilang' : 'Ditemukan'} · ${report.category}\n${LocationLabel.format(report.location)}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: PraFindColors.mutedOf(context)),
        ),
      ),
      isThreeLine: true,
      trailing: report.isActive
          ? IconButton(
              tooltip: report.type.toUpperCase() == 'FOUND'
                  ? 'Konfirmasi sudah diserahkan'
                  : 'Konfirmasi sudah ditemukan',
              icon: Icon(
                Icons.check_circle_outline,
                color: PraFindColors.isDark(context)
                    ? const Color(0xFFA7F0C9)
                    : PraFindColors.green,
              ),
              onPressed: onResolve,
            )
          : Icon(Icons.chevron_right, color: PraFindColors.mutedOf(context)),
      onTap: onTap,
    ),
  );
}
