import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/report_list_provider.dart';
import 'report_detail_page.dart';

final dashboardReportsProvider = FutureProvider(
  (ref) => ref.watch(reportRepositoryProvider).fetchReports(),
);

class DashboardPage extends ConsumerWidget {
  final bool embedded;
  const DashboardPage({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(dashboardReportsProvider);
    final reports = reportsAsync.value ?? const [];
    final lost = reports.where((r) => r.type.toUpperCase() == 'LOST').length;
    final found = reports.where((r) => r.type.toUpperCase() == 'FOUND').length;
    final active = reports.where((r) => r.isActive).length;
    final latest = [...reports]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final body = reportsAsync.isLoading
        ? const Center(child: CircularProgressIndicator())
        : reportsAsync.hasError
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Ringkasan belum dapat dimuat.'),
                TextButton(
                  onPressed: () => ref.invalidate(dashboardReportsProvider),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          )
        : RefreshIndicator(
            onRefresh: () async {
              await ref
                  .refresh(dashboardReportsProvider.future)
                  .then<void>((_) {});
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                PraFindColors.ink,
                                PraFindColors.blueDark,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Pusat aktivitas PraFind',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Ringkasan laporan',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 23,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${reports.length} laporan tercatat di PraFind',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                padding: const EdgeInsets.all(4),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.asset(
                                    'assets/images/logo_prafind.png',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth >= 760 ? 3 : 1;
                            final cardWidth =
                                (constraints.maxWidth - ((columns - 1) * 12)) /
                                columns;
                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                SizedBox(
                                  width: cardWidth,
                                  child: _SummaryCard(
                                    label: 'Kehilangan',
                                    value: lost,
                                    icon: Icons.search,
                                    color: PraFindColors.red,
                                  ),
                                ),
                                SizedBox(
                                  width: cardWidth,
                                  child: _SummaryCard(
                                    label: 'Ditemukan',
                                    value: found,
                                    icon: Icons.inventory_2_outlined,
                                    color: PraFindColors.green,
                                  ),
                                ),
                                SizedBox(
                                  width: cardWidth,
                                  child: _SummaryCard(
                                    label: 'Masih aktif',
                                    value: active,
                                    icon: Icons.pending_actions_outlined,
                                    color: PraFindColors.blue,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Laporan terbaru',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 10),
                        if (latest.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('Belum ada laporan.'),
                          )
                        else
                          ...latest
                              .take(8)
                              .map(
                                (report) => Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor:
                                          (report.type.toUpperCase() == 'LOST'
                                                  ? PraFindColors.red
                                                  : PraFindColors.green)
                                              .withValues(alpha: 0.12),
                                      child: Icon(
                                        report.type.toUpperCase() == 'LOST'
                                            ? Icons.search
                                            : Icons.inventory_2,
                                        color:
                                            report.type.toUpperCase() == 'LOST'
                                            ? PraFindColors.red
                                            : PraFindColors.green,
                                      ),
                                    ),
                                    title: Text(report.title),
                                    subtitle: Text(
                                      '${report.category} • ${report.location}\n'
                                      'Kejadian ${_formatDate(report.eventDate)}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    isThreeLine: true,
                                    trailing: Chip(
                                      label: Text(
                                        report.isActive ? 'Aktif' : 'Selesai',
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ReportDetailPage(
                                          report: report,
                                          candidateReports: reports,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
    return embedded
        ? body
        : Scaffold(
            appBar: AppBar(title: const Text('Ringkasan Laporan')),
            body: body,
          );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 8),
            Text('$value', style: Theme.of(context).textTheme.headlineMedium),
            Text(label),
          ],
        ),
      ),
    ),
  );
}
