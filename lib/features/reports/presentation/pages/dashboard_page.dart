import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/report_list_provider.dart';
import 'report_detail_page.dart';

final dashboardReportsProvider =
    FutureProvider((ref) => ref.watch(reportRepositoryProvider).fetchReports());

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
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Ringkasan belum dapat dimuat.'),
                TextButton(
                    onPressed: () => ref.invalidate(dashboardReportsProvider),
                    child: const Text('Coba lagi')),
              ]))
            : RefreshIndicator(
                onRefresh: () async {
                  await ref
                      .refresh(dashboardReportsProvider.future)
                      .then<void>((_) {});
                },
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      _SummaryCard(
                          label: 'Kehilangan',
                          value: lost,
                          icon: Icons.search,
                          color: Colors.red),
                      _SummaryCard(
                          label: 'Ditemukan',
                          value: found,
                          icon: Icons.inventory_2,
                          color: Colors.green),
                      _SummaryCard(
                          label: 'Masih aktif',
                          value: active,
                          icon: Icons.pending_actions,
                          color: Colors.blue),
                    ]),
                    const SizedBox(height: 24),
                    Text('Laporan terbaru',
                        style: Theme.of(context).textTheme.titleLarge),
                    if (latest.isEmpty)
                      const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('Belum ada laporan.'))
                    else
                      ...latest.take(8).map((report) => ListTile(
                            leading: Icon(report.type == 'LOST'
                                ? Icons.search
                                : Icons.inventory_2),
                            title: Text(report.title),
                            subtitle: Text(
                              '${report.category} • ${report.location}\n'
                              'Kejadian ${_formatDate(report.eventDate)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            isThreeLine: true,
                            trailing: Chip(
                              label:
                                  Text(report.isActive ? 'Aktif' : 'Selesai'),
                              visualDensity: VisualDensity.compact,
                            ),
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ReportDetailPage(
                                    report: report,
                                    candidateReports: reports,
                                  ),
                                )),
                          )),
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
  const _SummaryCard(
      {required this.label,
      required this.value,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 160,
        child: Card(
            child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: color),
            const SizedBox(height: 8),
            Text('$value', style: Theme.of(context).textTheme.headlineMedium),
            Text(label),
          ]),
        )),
      );
}
