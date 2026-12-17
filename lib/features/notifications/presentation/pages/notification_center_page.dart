import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/domain/auth_session.dart';
import '../../../reports/presentation/providers/report_list_provider.dart';
import '../../../reports/presentation/pages/report_detail_page.dart';
import '../../data/notification_center_notifier.dart';
import '../../domain/report_notification.dart';

class NotificationCenterPage extends ConsumerWidget {
  const NotificationCenterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(
      notificationCenterProvider(AuthSession.currentUserId),
    );
    final notifier = ref.read(
      notificationCenterProvider(AuthSession.currentUserId).notifier,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          if (notifications.unreadCount > 0)
            TextButton.icon(
              key: const Key('mark_all_notifications_read_button'),
              onPressed: notifier.markAllRead,
              icon: const Icon(Icons.done_all_rounded),
              label: const Text('Baca semua'),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PraFindColors.primaryOf(context).withValues(
                    alpha: PraFindColors.isDark(context) ? 0.14 : 0.08,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: PraFindColors.primaryOf(context).withValues(
                      alpha: PraFindColors.isDark(context) ? 0.28 : 0.16,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: PraFindColors.primaryOf(context),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Laporan baru yang ditemukan PraFind akan muncul di sini.',
                        style: TextStyle(
                          color: PraFindColors.primaryOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: notifications.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : notifications.notifications.isEmpty
                    ? const _EmptyNotifications()
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: notifications.notifications.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = notifications.notifications[index];
                          return _NotificationCard(
                            item: item,
                            onTap: () =>
                                _openReport(context, ref, notifier, item),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openReport(
    BuildContext context,
    WidgetRef ref,
    NotificationCenterNotifier notifier,
    ReportNotification item,
  ) async {
    await notifier.markRead(item.id);
    if (!context.mounted) return;

    final reportList = ref.read(reportListProvider);
    for (final report in reportList.allReports) {
      if (report.id == item.reportId) {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ReportDetailPage(report: report)),
        );
        return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Laporan ini sudah tidak tersedia.')),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final ReportNotification item;
  final VoidCallback onTap;

  const _NotificationCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final typeLabel = item.reportType == 'FOUND' ? 'Ditemukan' : 'Kehilangan';
    return Material(
      color: item.isRead
          ? PraFindColors.surfaceOf(context)
          : (PraFindColors.isDark(context)
                ? PraFindColors.amber.withValues(alpha: 0.14)
                : const Color(0xFFFFF4ED)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: item.isRead
              ? PraFindColors.borderOf(context)
              : PraFindColors.amber.withValues(
                  alpha: PraFindColors.isDark(context) ? 0.42 : 0.30,
                ),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('notification_${item.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.info_rounded,
                    color: item.isRead
                        ? PraFindColors.mutedOf(context)
                        : PraFindColors.primaryOf(context),
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Info',
                    style: TextStyle(color: PraFindColors.mutedOf(context)),
                  ),
                  const Spacer(),
                  if (!item.isRead)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: PraFindColors.isDark(context)
                            ? const Color(0xFFA7F0C9)
                            : PraFindColors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                  Text(
                    _formatDate(item.createdAt),
                    style: TextStyle(
                      color: PraFindColors.mutedOf(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Laporan $typeLabel',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: PraFindColors.primaryOf(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Ada laporan baru untuk “${item.reportTitle}” di ${item.location}. Ketuk untuk melihat detail.',
                style: TextStyle(
                  color: PraFindColors.mutedOf(context),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime value) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${value.day.toString().padLeft(2, '0')} ${months[value.month - 1]} ${value.year}';
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: PraFindColors.primaryOf(
                context,
              ).withValues(alpha: PraFindColors.isDark(context) ? 0.16 : 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.notifications_none_rounded,
              color: PraFindColors.primaryOf(context),
              size: 38,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada notifikasi',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: PraFindColors.primaryOf(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Laporan baru akan ditampilkan di halaman ini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: PraFindColors.mutedOf(context)),
          ),
        ],
      ),
    ),
  );
}
