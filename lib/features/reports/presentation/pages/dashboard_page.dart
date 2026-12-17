import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/report_model.dart';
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
                        _WeeklyActivityChart(reports: reports),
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

class _WeeklyActivityChart extends StatelessWidget {
  const _WeeklyActivityChart({required this.reports});

  final List<ReportModel> reports;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final days = List.generate(
      7,
      (index) => DateTime(today.year, today.month, today.day - (6 - index)),
    );
    final values = days.map((day) {
      return reports.where((report) {
        final created = report.createdAt;
        return created.year == day.year &&
            created.month == day.month &&
            created.day == day.day;
      }).length;
    }).toList();
    final maxValue = values.fold<int>(
      0,
      (largest, value) => largest > value ? largest : value,
    );
    const weekdayLabels = ['S', 'S', 'R', 'K', 'J', 'S', 'M'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Aktivitas 7 hari terakhir',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text('Jumlah laporan yang dibuat setiap hari.'),
            const SizedBox(height: 18),
            SizedBox(
              height: 112,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List.generate(days.length, (index) {
                  final value = values[index];
                  final barHeight = maxValue == 0
                      ? 4.0
                      : math.max(6.0, 58 * value / maxValue).toDouble();
                  return Expanded(
                    child: Column(
                      children: [
                        Text(
                          '$value',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const Spacer(),
                        Container(
                          height: barHeight,
                          width: 18,
                          decoration: BoxDecoration(
                            color: value == 0
                                ? PraFindColors.border
                                : PraFindColors.blue,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          weekdayLabels[days[index].weekday - 1],
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: color.withValues(alpha: 0.16)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 17,
                  color: color.withValues(alpha: 0.45),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$value',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontSize: 30, height: 1),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: PraFindColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              height: 3,
              width: 38,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
