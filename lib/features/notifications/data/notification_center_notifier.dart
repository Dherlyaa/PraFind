import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../reports/domain/report_model.dart';
import '../domain/report_notification.dart';

class NotificationCenterState {
  final bool isLoading;
  final List<ReportNotification> notifications;

  const NotificationCenterState({
    this.isLoading = true,
    this.notifications = const [],
  });

  int get unreadCount => notifications.where((item) => !item.isRead).length;
}

class NotificationCenterNotifier
    extends StateNotifier<NotificationCenterState> {
  final String userId;
  late final Future<void> _initialLoad;

  NotificationCenterNotifier(this.userId)
    : super(const NotificationCenterState()) {
    _initialLoad = _load();
  }

  String get _notificationsKey => 'prafind_report_notifications_v1_$userId';
  String get _knownReportIdsKey => 'prafind_known_report_ids_v1_$userId';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_notificationsKey);
    final List<ReportNotification> items = [];
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          items.addAll(
            decoded.whereType<Map<String, dynamic>>().map(
              ReportNotification.fromJson,
            ),
          );
        }
      } catch (_) {
        // Abaikan riwayat lokal yang rusak; laporan tetap dapat dimuat ulang.
      }
    }
    if (mounted) {
      state = NotificationCenterState(
        isLoading: false,
        notifications: _newestFirst(items),
      );
    }
  }

  Future<List<ReportNotification>> syncReports(
    List<ReportModel> reports,
  ) async {
    await _initialLoad;
    final prefs = await SharedPreferences.getInstance();
    final knownIds = prefs.getStringList(_knownReportIdsKey);
    final currentIds = reports.map((report) => report.id).toSet();

    // Jadikan laporan yang sudah ada saat pemasangan awal sebagai titik awal.
    // Hanya laporan yang muncul setelahnya yang menghasilkan notifikasi.
    if (knownIds == null) {
      await prefs.setStringList(_knownReportIdsKey, currentIds.toList());
      return const [];
    }

    final known = knownIds.toSet();
    final incoming =
        reports
            .where(
              (report) =>
                  !known.contains(report.id) && report.ownerId != userId,
            )
            .map(
              (report) => ReportNotification(
                id: 'report_${report.id}',
                reportId: report.id,
                reportTitle: report.title,
                reportType: report.type.toUpperCase(),
                location: report.location,
                createdAt: report.createdAt,
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final allKnownIds = {...known, ...currentIds}.toList();
    if (allKnownIds.length > 1000) {
      allKnownIds.removeRange(0, allKnownIds.length - 1000);
    }
    await prefs.setStringList(_knownReportIdsKey, allKnownIds);

    if (incoming.isEmpty) return incoming;
    final merged = _newestFirst([...incoming, ...state.notifications]);
    state = NotificationCenterState(
      isLoading: false,
      notifications: merged.take(100).toList(),
    );
    await _persist(state.notifications);
    return incoming;
  }

  Future<void> markRead(String id) async {
    await _initialLoad;
    final items = state.notifications
        .map((item) => item.id == id ? item.copyWith(isRead: true) : item)
        .toList();
    state = NotificationCenterState(isLoading: false, notifications: items);
    await _persist(items);
  }

  Future<void> markAllRead() async {
    await _initialLoad;
    final items = state.notifications
        .map((item) => item.copyWith(isRead: true))
        .toList();
    state = NotificationCenterState(isLoading: false, notifications: items);
    await _persist(items);
  }

  Future<void> _persist(List<ReportNotification> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _notificationsKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
  }

  List<ReportNotification> _newestFirst(List<ReportNotification> items) =>
      items..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

final notificationCenterProvider =
    StateNotifierProvider.family<
      NotificationCenterNotifier,
      NotificationCenterState,
      String
    >((ref, userId) => NotificationCenterNotifier(userId));
