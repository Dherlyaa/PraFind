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
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PraFindColors.blue.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded, color: PraFindColors.blue),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Laporan baru yang ditemukan PraFind akan muncul di sini.',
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
                        onTap: () => _openReport(context, ref, notifier, item),
                      );
                    },
                  ),
          ),
        ],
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
      color: item.isRead ? Colors.white : const Color(0xFFFFF4ED),
      borderRadius: BorderRadius.circular(16),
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
                        ? PraFindColors.muted
                        : PraFindColors.blue,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Text('Info', style: TextStyle(color: Colors.grey.shade800)),
                  const Spacer(),
                  if (!item.isRead)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: const BoxDecoration(
                        color: PraFindColors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                  Text(
                    _formatDate(item.createdAt),
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Laporan $typeLabel',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Ada laporan baru untuk “${item.reportTitle}” di ${item.location}. Ketuk untuk melihat detail.',
                style: TextStyle(color: Colors.grey.shade800, height: 1.35),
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
              color: PraFindColors.blue.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: PraFindColors.blue,
              size: 38,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Belum ada notifikasi',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Laporan baru akan ditampilkan di halaman ini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ],
      ),
    ),
  );
}
