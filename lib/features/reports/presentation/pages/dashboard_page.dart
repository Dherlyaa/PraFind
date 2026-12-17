import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/location_label.dart';
import '../../../../core/widgets/prafind_brand.dart';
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
    final reports = reportsAsync.value ?? const <ReportModel>[];
    final total = reports.length;
    final lost = reports.where((r) => r.type.toUpperCase() == 'LOST').length;
    final found = reports.where((r) => r.type.toUpperCase() == 'FOUND').length;
    final active = reports.where((r) => r.isActive).length;
    final resolved = reports.where((r) => r.isResolved).length;
    final lostResolved = reports
        .where((r) => r.type.toUpperCase() == 'LOST' && r.isResolved)
        .length;
    final foundResolved = reports
        .where((r) => r.type.toUpperCase() == 'FOUND' && r.isResolved)
        .length;
    final latest = [...reports]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final isDark = PraFindColors.isDark(context);
    final amberAccent = isDark ? PraFindColors.amber : PraFindColors.amberDark;

    String pct(int count) =>
        total == 0 ? '0%' : '${(count * 100 / total).round()}%';

    final body = reportsAsync.isLoading
        ? const Center(child: CircularProgressIndicator())
        : reportsAsync.hasError
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 40,
                    color: PraFindColors.mutedOf(context),
                  ),
                  const SizedBox(height: 10),
                  const Text('Ringkasan belum dapat dimuat.'),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => ref.invalidate(dashboardReportsProvider),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          )
        : RefreshIndicator(
            onRefresh: () async {
              await ref
                  .refresh(dashboardReportsProvider.future)
                  .then<void>((_) {});
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHero(total, active),
                        const SizedBox(height: 14),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            const gap = 10.0;
                            final cardWidth = (constraints.maxWidth - gap) / 2;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                SizedBox(
                                  width: cardWidth,
                                  child: _SummaryCard(
                                    label: 'Total laporan',
                                    valueText: '$total',
                                    badgeText: '$active aktif',
                                    caption: '$resolved sudah selesai',
                                    icon: Icons.layers_outlined,
                                    color: PraFindColors.primaryOf(context),
                                  ),
                                ),
                                SizedBox(
                                  width: cardWidth,
                                  child: _SummaryCard(
                                    label: 'Kehilangan',
                                    valueText: '$lost',
                                    badgeText: pct(lost),
                                    caption: '$lostResolved sudah ketemu',
                                    icon: Icons.search_rounded,
                                    color: PraFindColors.red,
                                  ),
                                ),
                                SizedBox(
                                  width: cardWidth,
                                  child: _SummaryCard(
                                    label: 'Ditemukan',
                                    valueText: '$found',
                                    badgeText: pct(found),
                                    caption: '$foundResolved dikembalikan',
                                    icon: Icons.inventory_2_outlined,
                                    color: PraFindColors.green,
                                  ),
                                ),
                                SizedBox(
                                  width: cardWidth,
                                  child: _SummaryCard(
                                    label: 'Tingkat selesai',
                                    valueText: pct(resolved),
                                    badgeText: '$resolved/$total',
                                    caption: 'Kasus telah ditutup',
                                    icon: Icons.verified_outlined,
                                    color: amberAccent,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        _WeeklyActivityChart(reports: reports),
                        const SizedBox(height: 14),
                        _CategoryBreakdownCard(reports: reports),
                        const SizedBox(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Laporan terbaru',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            PraFindStatusPill(
                              label: '${latest.take(8).length} teratas',
                              color: PraFindColors.primaryOf(context),
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (latest.isEmpty)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'Belum ada laporan tercatat.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: PraFindColors.mutedOf(context),
                                ),
                              ),
                            ),
                          )
                        else
                          ...latest
                              .take(8)
                              .map(
                                (report) => _RecentReportTile(
                                  report: report,
                                  dateText: _formatDate(report.eventDate),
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

  Widget _buildHero(int total, int active) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [PraFindColors.blueDark, PraFindColors.blue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: PraFindColors.blueDark.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -34,
            child: Container(
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PraFindColors.amber.withValues(alpha: 0.16),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: PraFindColors.amber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'PUSAT AKTIVITAS',
                          style: TextStyle(
                            color: PraFindColors.amber,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Ringkasan laporan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$total laporan tercatat · $active masih aktif',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const PraFindMascotBadge(size: 56, circular: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _RecentReportTile extends StatelessWidget {
  const _RecentReportTile({
    required this.report,
    required this.dateText,
    required this.onTap,
  });

  final ReportModel report;
  final String dateText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLost = report.type.toUpperCase() == 'LOST';
    final statusColor = report.isActive
        ? PraFindColors.primaryOf(context)
        : PraFindColors.mutedOf(context);
    final muted = PraFindColors.mutedOf(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _ReportThumbnail(report: report, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: PraFindColors.inkOf(context),
                        decoration: report.isResolved
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${report.category} • ${LocationLabel.format(report.location)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        PraFindStatusPill(
                          label: isLost ? 'Hilang' : 'Ditemukan',
                          color: isLost
                              ? PraFindColors.red
                              : PraFindColors.green,
                          compact: true,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            dateText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PraFindStatusPill(
                label: report.isActive ? 'Aktif' : 'Selesai',
                color: statusColor,
                compact: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportThumbnail extends StatelessWidget {
  const _ReportThumbnail({required this.report, this.size = 52});

  final ReportModel report;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = _fallback(context);
    if (!report.hasImage) return fallback;

    final path = report.imagePath!.trim();
    Widget imageWidget;
    if (path.startsWith('data:image/') && path.contains('base64,')) {
      try {
        final base64Part = path
            .split('base64,')
            .last
            .replaceAll(RegExp(r'\s+'), '');
        imageWidget = Image.memory(
          base64Decode(base64Part),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    } else {
      final isNetwork =
          path.startsWith('http://') || path.startsWith('https://');
      final isBlob = path.startsWith('blob:');
      imageWidget = (kIsWeb || isNetwork || isBlob)
          ? Image.network(
              path,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            )
          : Image.file(
              File(path),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PraFindColors.borderOf(context)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: imageWidget,
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    final accent = LocationLabel.categoryColor(report.category);
    final isDark = PraFindColors.isDark(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.24)),
      ),
      child: Icon(
        LocationLabel.categoryIcon(report.category, title: report.title),
        color: isDark ? Color.lerp(accent, Colors.white, 0.28)! : accent,
        size: size * 0.46,
      ),
    );
  }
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
    final weekTotal = values.fold<int>(0, (sum, value) => sum + value);
    final maxValue = values.fold<int>(
      0,
      (largest, value) => largest > value ? largest : value,
    );
    const weekdayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    final primary = PraFindColors.primaryOf(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);
    final border = PraFindColors.borderOf(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aktivitas 7 hari terakhir',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Jumlah laporan yang dibuat tiap hari.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                PraFindStatusPill(
                  label: '$weekTotal baru',
                  color: PraFindColors.amber,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final barWidth = constraints.maxWidth < 360 ? 22.0 : 28.0;
                return SizedBox(
                  height: 158,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 40,
                        child: Container(height: 1, color: border),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: List.generate(days.length, (index) {
                          final day = days[index];
                          final value = values[index];
                          final isToday = index == days.length - 1;
                          final barHeight = maxValue == 0
                              ? 6.0
                              : math
                                    .max(
                                      value == 0 ? 6.0 : 14.0,
                                      68 * value / maxValue,
                                    )
                                    .toDouble();
                          final barColor = value == 0
                              ? border.withValues(alpha: 0.9)
                              : isToday
                              ? PraFindColors.amber
                              : primary;
                          return Expanded(
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: value > 0
                                        ? barColor.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$value',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: value > 0
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color: value > 0 ? ink : muted,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 280),
                                  height: barHeight,
                                  width: barWidth,
                                  decoration: BoxDecoration(
                                    color: barColor,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  weekdayLabels[day.weekday - 1],
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: isToday
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isToday ? ink : muted,
                                  ),
                                ),
                                Text(
                                  '${day.day}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: isToday
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isToday ? primary : muted,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBreakdownCard extends StatelessWidget {
  const _CategoryBreakdownCard({required this.reports});

  final List<ReportModel> reports;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final report in reports) {
      final key = report.category.trim().isEmpty
          ? 'Lainnya'
          : report.category.trim();
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topEntries = entries.take(4).toList();
    final maxCount = topEntries.isEmpty ? 1 : topEntries.first.value;
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);
    final track = PraFindColors.surfaceSoftOf(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kategori paling sering',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (topEntries.isEmpty)
              Text(
                'Belum ada data kategori.',
                style: TextStyle(fontSize: 12.5, color: muted),
              )
            else
              ...topEntries.map((entry) {
                final accent = LocationLabel.categoryColor(entry.key);
                final barColor = PraFindColors.isDark(context)
                    ? Color.lerp(accent, Colors.white, 0.35)!
                    : accent;
                final ratio = entry.value / maxCount;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.key,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: ink,
                              ),
                            ),
                          ),
                          Text(
                            '${entry.value} laporan',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio.clamp(0.08, 1.0),
                          minHeight: 7,
                          backgroundColor: track,
                          valueColor: AlwaysStoppedAnimation<Color>(barColor),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String valueText;
  final String badgeText;
  final String caption;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.label,
    required this.valueText,
    required this.badgeText,
    required this.caption,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = PraFindColors.isDark(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);
    final fg = isDark ? Color.lerp(color, Colors.white, 0.28)! : color;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: fg, size: 18),
                ),
                const Spacer(),
                PraFindStatusPill(
                  label: badgeText,
                  color: color,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              valueText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                height: 1.05,
                letterSpacing: -0.4,
                color: ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
