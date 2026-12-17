import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/report_image_cache.dart';
import '../../../../core/utils/location_label.dart';
import '../../../../core/widgets/prafind_brand.dart';
import '../../../auth/domain/auth_session.dart';
import '../../../auth/data/auth_session_service.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../notifications/data/notification_center_notifier.dart';
import '../../../notifications/presentation/pages/notification_center_page.dart';
import '../../domain/report_model.dart';
import '../providers/report_list_provider.dart';
import 'create_report_page.dart';
import 'dashboard_page.dart';
import 'edit_report_page.dart';
import 'faq_page.dart';
import 'my_reports_page.dart';
import 'report_detail_page.dart';

class ReportListPage extends ConsumerStatefulWidget {
  const ReportListPage({super.key});

  @override
  ConsumerState<ReportListPage> createState() => _ReportListPageState();
}

class _ReportListPageState extends ConsumerState<ReportListPage>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  late final Future<String?> _activeEmailFuture = AuthSessionService()
      .getActiveEmail();
  Future<String?> _enrolledFingerprintFuture = AuthSessionService()
      .getEnrolledFingerprintEmail();
  int _selectedTab = 0;
  bool _showMyReports = false;
  String _sortMode = 'created_desc';
  bool _isGridView = false;
  Timer? _reportPollingTimer;
  bool _notificationSyncInProgress = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startReportPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reportPollingTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshReportsSilently();
      _startReportPolling();
    } else {
      _reportPollingTimer?.cancel();
      _reportPollingTimer = null;
    }
  }

  void _startReportPolling() {
    _reportPollingTimer?.cancel();
    _reportPollingTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => _refreshReportsSilently(),
    );
  }

  void _refreshReportsSilently() {
    if (!mounted) return;
    unawaited(ref.read(reportListProvider.notifier).loadReports(silent: true));
  }

  Future<void> _syncIncomingReports(List<ReportModel> reports) async {
    if (_notificationSyncInProgress) return;
    _notificationSyncInProgress = true;
    try {
      final incoming = await ref
          .read(notificationCenterProvider(AuthSession.currentUserId).notifier)
          .syncReports(reports);
      if (!mounted || incoming.isEmpty) return;
      final report = incoming.first;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Laporan baru: ${report.reportTitle}'),
            action: SnackBarAction(
              label: 'Lihat',
              onPressed: _openNotificationCenter,
            ),
          ),
        );
    } finally {
      _notificationSyncInProgress = false;
    }
  }

  void _openNotificationCenter() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationCenterPage()),
    );
  }

  Future<void> _logoutToLogin() async {
    await AuthSessionService().logout();
    AuthSession.resetToDefault();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage(autoRedirect: false)),
    );
  }

  // Dialog konfirmasi hapus beserta opsi Urungkan (Undo) via SnackBar (Issue #10)
  Future<void> _confirmAndDelete(ReportModel item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus laporan ini?'),
        content: Text('Laporan "${item.title}" akan dihapus dari daftar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await ref.read(reportListProvider.notifier).deleteReport(item.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Laporan gagal dihapus: $error')),
        );
      }
      return;
    }
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Laporan "${item.title}" dihapus.'),
          action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () {
              ref.read(reportListProvider.notifier).undoDeleteReport(item);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final listState = ref.watch(reportListProvider);
    final notificationState = ref.watch(
      notificationCenterProvider(AuthSession.currentUserId),
    );
    ref.listen(reportListProvider, (previous, next) {
      if (next.status == ListStatus.success ||
          next.status == ListStatus.empty) {
        unawaited(_syncIncomingReports(next.allReports));
      }
    });
    final isCompactHeight = MediaQuery.sizeOf(context).height < 680;
    final showListChrome =
        listState.status != ListStatus.empty &&
        listState.status != ListStatus.error;
    final visibleReports = _showMyReports
        ? listState.reports
              .where((item) => item.ownerId == AuthSession.currentUserId)
              .toList()
        : listState.reports;
    final visibleStatus =
        listState.status == ListStatus.success ||
            listState.status == ListStatus.empty
        ? visibleReports.isEmpty
              ? ListStatus.empty
              : ListStatus.success
        : listState.status;
    final visibleState = listState.copyWith(
      reports: visibleReports,
      status: visibleStatus,
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        titleSpacing: 16,
        title: Row(
          children: [
            const PraFindMascotBadge(size: 38),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const PraFindWordmark(fontSize: 21),
                if (MediaQuery.sizeOf(context).width >= 380)
                  Text(
                    'PRADITA LOST & FOUND',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w700,
                      color: PraFindColors.mutedOf(context),
                    ),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton(
              key: const Key('notifications_button'),
              tooltip: 'Notifikasi laporan',
              style: IconButton.styleFrom(
                backgroundColor: PraFindColors.surfaceOf(context),
                side: BorderSide(color: PraFindColors.borderOf(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              onPressed: _openNotificationCenter,
              icon: Badge(
                isLabelVisible: notificationState.unreadCount > 0,
                backgroundColor: PraFindColors.amber,
                textColor: const Color(0xFF231600),
                label: Text(
                  notificationState.unreadCount > 99
                      ? '99+'
                      : '${notificationState.unreadCount}',
                ),
                child: const Icon(Icons.notifications_outlined, size: 21),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              key: const Key('logout_button'),
              tooltip: 'Keluar / Ganti Akun',
              style: IconButton.styleFrom(
                backgroundColor: PraFindColors.surfaceOf(context),
                side: BorderSide(color: PraFindColors.borderOf(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              icon: const Icon(Icons.logout_rounded, size: 20),
              onPressed: _logoutToLogin,
            ),
          ),
        ],
      ),
      body: _selectedTab == 1
          ? const DashboardPage(embedded: true)
          : _selectedTab == 2
          ? _buildAccountTab()
          : NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showListChrome && !isCompactHeight)
                            Container(
                              margin: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    PraFindColors.blueDark,
                                    PraFindColors.blue,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: PraFindColors.blueDark.withValues(
                                      alpha: 0.16,
                                    ),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  Positioned(
                                    right: -24,
                                    top: -30,
                                    child: Container(
                                      width: 128,
                                      height: 128,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: PraFindColors.amber.withValues(
                                          alpha: 0.18,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Halo, ${AuthSession.currentUserName.split(' ').first}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 5),
                                              const Text(
                                                'Barang hilang?\nMari temukan bersama.',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 19,
                                                  height: 1.18,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -0.3,
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 6,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Material(
                                                    color: PraFindColors.amber,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                    child: InkWell(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            999,
                                                          ),
                                                      onTap: _openCreateReport,
                                                      child: const Padding(
                                                        padding:
                                                            EdgeInsets.symmetric(
                                                              horizontal: 12,
                                                              vertical: 6,
                                                            ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons.add_rounded,
                                                              size: 16,
                                                              color: Color(
                                                                0xFF231600,
                                                              ),
                                                            ),
                                                            SizedBox(width: 4),
                                                            Text(
                                                              'Buat laporan',
                                                              style: TextStyle(
                                                                color: Color(
                                                                  0xFF231600,
                                                                ),
                                                                fontSize: 12,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    '${visibleReports.length} laporan',
                                                    style: const TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        const PraFindMascotBadge(
                                          size: 62,
                                          circular: true,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (showListChrome && !isCompactHeight)
                            _buildOverviewStats(listState),
                          _buildSearchAndFilterRow(
                            visibleState,
                            showFilterButton: showListChrome,
                          ),
                          if (showListChrome) ...[
                            _buildQuickFilterBar(visibleState),
                            _buildSummaryAndSortBar(visibleState),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              body: _buildContent(context, visibleState),
            ),
      bottomNavigationBar: PraFindFrostedDock(
        maxDesktopWidth: 500,
        child: NavigationBar(
          elevation: 0,
          backgroundColor: Colors.transparent,
          selectedIndex: _selectedTab,
          onDestinationSelected: (index) {
            if (index == 3) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreateReportPage()),
              );
              return;
            }
            if (index == 2) {
              _enrolledFingerprintFuture = AuthSessionService()
                  .getEnrolledFingerprintEmail();
            }
            setState(() => _selectedTab = index);
          },
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2_rounded),
              label: 'Laporan',
            ),
            const NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights_rounded),
              label: 'Ringkasan',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Akun',
            ),
            NavigationDestination(
              icon: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: PraFindColors.amber,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  size: 19,
                  color: Color(0xFF231600),
                ),
              ),
              label: 'Buat',
            ),
          ],
        ),
      ),
    );
  }

  int _activeSheetFilterCount(ReportListState state) {
    var count = 0;
    if (state.selectedStatusFilter != 'ALL') {
      count++;
    }
    if (state.selectedTypeFilter != 'ALL') {
      count++;
    }
    if (state.selectedCategoryFilter != 'ALL') {
      count++;
    }
    if (state.selectedLocationFilter != 'ALL') {
      count++;
    }
    if (_sortMode != 'created_desc') {
      count++;
    }
    return count;
  }

  String _sortLabel(String mode) {
    switch (mode) {
      case 'event_desc':
        return 'Kejadian terbaru';
      case 'title_asc':
        return 'Nama A-Z';
      default:
        return 'Terbaru';
    }
  }

  Widget _buildSearchAndFilterRow(
    ReportListState state, {
    required bool showFilterButton,
  }) {
    final isDark = PraFindColors.isDark(context);
    final surface = PraFindColors.surfaceOf(context);
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);
    final primary = PraFindColors.primaryOf(context);
    final activeCount = _activeSheetFilterCount(state);
    final hasActiveFilter = activeCount > 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: TextField(
                key: const Key('search_input'),
                controller: _searchController,
                style: TextStyle(fontSize: 14, color: ink),
                decoration: InputDecoration(
                  hintText: 'Cari KTM, kunci, charger...',
                  hintStyle: TextStyle(fontSize: 13.5, color: muted),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: muted,
                    size: 22,
                  ),
                  filled: true,
                  fillColor: surface,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide(color: border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide(color: primary, width: 1.4),
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          key: const Key('clear_search_button'),
                          tooltip: 'Hapus pencarian',
                          icon: Icon(Icons.clear_rounded, color: muted),
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(reportListProvider.notifier)
                                .onSearchChanged('', debounce: Duration.zero);
                            setState(() {});
                          },
                        )
                      : null,
                ),
                onChanged: (val) {
                  ref.read(reportListProvider.notifier).onSearchChanged(val);
                  setState(() {});
                },
              ),
            ),
          ),
          if (showFilterButton) ...[
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              child: Material(
                color: hasActiveFilter
                    ? PraFindColors.primaryContainerOf(context)
                    : surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: BorderSide(
                    color: hasActiveFilter
                        ? primary.withValues(alpha: isDark ? 0.55 : 0.40)
                        : border,
                  ),
                ),
                child: InkWell(
                  key: const Key('open_filter_sheet_button'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: _openFilterSheet,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.filter_list_rounded,
                          size: 19,
                          color: hasActiveFilter ? primary : ink,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Filter',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: hasActiveFilter ? primary : ink,
                          ),
                        ),
                        if (hasActiveFilter) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$activeCount',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Theme.of(context).colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryAndSortBar(ReportListState state) {
    final muted = PraFindColors.mutedOf(context);
    final primary = PraFindColors.primaryOf(context);
    final surface = PraFindColors.surfaceOf(context);
    final ink = PraFindColors.inkOf(context);

    final sortOptions = const <(String, String)>[
      ('created_desc', 'Terbaru'),
      ('event_desc', 'Kejadian terbaru'),
      ('title_asc', 'Nama A-Z'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 14, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${state.reports.length} laporan ditampilkan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: muted,
              ),
            ),
          ),
          Semantics(
            label: 'Urutkan daftar laporan',
            child: PopupMenuButton<String>(
              key: const Key('report_sort_dropdown'),
              tooltip: 'Urutkan laporan',
              initialValue: _sortMode,
              color: surface,
              onSelected: (value) {
                setState(() => _sortMode = value);
              },
              itemBuilder: (context) => [
                for (final option in sortOptions)
                  PopupMenuItem<String>(
                    value: option.$1,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            option.$2,
                            style: TextStyle(
                              fontWeight: _sortMode == option.$1
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _sortMode == option.$1 ? primary : ink,
                            ),
                          ),
                        ),
                        if (_sortMode == option.$1)
                          Icon(Icons.check_rounded, size: 18, color: primary),
                      ],
                    ),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  _sortLabel(_sortMode),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChipPill({
    Key? key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final primary = PraFindColors.primaryOf(context);
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final surface = PraFindColors.surfaceOf(context);
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? primary : surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: selected ? primary : border),
        ),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? onPrimary : ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openFilterSheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: PraFindColors.surfaceOf(context),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Consumer(
          builder: (sheetContext, sheetRef, _) {
            final state = sheetRef.watch(reportListProvider);
            final notifier = sheetRef.read(reportListProvider.notifier);
            final ink = PraFindColors.inkOf(sheetContext);
            final muted = PraFindColors.mutedOf(sheetContext);
            final border = PraFindColors.borderOf(sheetContext);

            final categories =
                state.allReports.map((e) => e.category).toSet().toList()
                  ..sort();
            final locations =
                state.allReports.map((e) => e.location).toSet().toList()
                  ..sort();
            if (state.selectedCategoryFilter != 'ALL' &&
                !categories.contains(state.selectedCategoryFilter)) {
              categories.add(state.selectedCategoryFilter);
            }
            if (state.selectedLocationFilter != 'ALL' &&
                !locations.contains(state.selectedLocationFilter)) {
              locations.add(state.selectedLocationFilter);
            }

            final hasFilter =
                _activeSheetFilterCount(state) > 0 || state.hasActiveFilter;

            return Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Filter & Urutkan',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                          ),
                          if (hasFilter)
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                notifier.resetFilters();
                                setState(() {
                                  _showMyReports = false;
                                  _sortMode = 'created_desc';
                                });
                                setSheetState(() {});
                              },
                              child: const Text('Reset'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Status laporan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChipPill(
                            label: 'Semua status',
                            selected: state.selectedStatusFilter == 'ALL',
                            onTap: () => notifier.setStatusFilter('ALL'),
                          ),
                          _buildFilterChipPill(
                            label: 'Aktif',
                            selected: state.selectedStatusFilter == 'ACTIVE',
                            onTap: () => notifier.setStatusFilter('ACTIVE'),
                          ),
                          _buildFilterChipPill(
                            label: 'Selesai',
                            selected: state.selectedStatusFilter == 'RESOLVED',
                            onTap: () => notifier.setStatusFilter('RESOLVED'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Jenis laporan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChipPill(
                            label: 'Semua jenis',
                            selected: state.selectedTypeFilter == 'ALL',
                            onTap: () => notifier.setTypeFilter('ALL'),
                          ),
                          _buildFilterChipPill(
                            label: 'Hilang',
                            selected: state.selectedTypeFilter == 'LOST',
                            onTap: () => notifier.setTypeFilter('LOST'),
                          ),
                          _buildFilterChipPill(
                            label: 'Ditemukan',
                            selected: state.selectedTypeFilter == 'FOUND',
                            onTap: () => notifier.setTypeFilter('FOUND'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Kategori',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _styledFilterDropdown(
                        key: const Key('filter_category'),
                        value: state.selectedCategoryFilter,
                        hint: 'Kategori',
                        expanded: true,
                        isActive: state.selectedCategoryFilter != 'ALL',
                        items: [
                          const DropdownMenuItem(
                            value: 'ALL',
                            child: Text('Semua kategori'),
                          ),
                          ...categories.map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            notifier.setCategoryFilter(value);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Lokasi',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _styledFilterDropdown(
                        key: const Key('filter_location'),
                        value: state.selectedLocationFilter,
                        hint: 'Lokasi',
                        expanded: true,
                        isActive: state.selectedLocationFilter != 'ALL',
                        items: [
                          const DropdownMenuItem(
                            value: 'ALL',
                            child: Text('Semua lokasi'),
                          ),
                          ...locations.map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(
                                LocationLabel.format(value),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            notifier.setLocationFilter(value);
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                      Divider(height: 1, color: border),
                      const SizedBox(height: 14),
                      Text(
                        'Urutkan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChipPill(
                            label: 'Terbaru',
                            selected: _sortMode == 'created_desc',
                            onTap: () {
                              setState(() => _sortMode = 'created_desc');
                              setSheetState(() {});
                            },
                          ),
                          _buildFilterChipPill(
                            label: 'Kejadian terbaru',
                            selected: _sortMode == 'event_desc',
                            onTap: () {
                              setState(() => _sortMode = 'event_desc');
                              setSheetState(() {});
                            },
                          ),
                          _buildFilterChipPill(
                            label: 'Nama A-Z',
                            selected: _sortMode == 'title_asc',
                            onTap: () {
                              setState(() => _sortMode = 'title_asc');
                              setSheetState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text('Terapkan'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAccountTab() {
    final reports = ref.watch(reportListProvider).allReports;
    final myReportCount = reports
        .where((report) => report.ownerId == AuthSession.currentUserId)
        .length;
    final isDark = PraFindColors.isDark(context);
    final surface = PraFindColors.surfaceOf(context);
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 112),
          children: [
            SizedBox(
              height: 184,
              child: Stack(
                children: [
                  Container(
                    height: 138,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [PraFindColors.blueDark, PraFindColors.blue],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -24,
                          top: -32,
                          child: Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: PraFindColors.amber.withValues(
                                alpha: 0.16,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 16, 14, 34),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: PraFindColors.amber,
                                    width: 2,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 25,
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.16,
                                  ),
                                  child: Text(
                                    _profileInitials(
                                      AuthSession.currentUserName,
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 17,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AuthSession.currentUserName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      AuthSession.isAdmin
                                          ? 'Administrator PraFind'
                                          : 'Pelapor PraFind',
                                      style: const TextStyle(
                                        color: PraFindColors.amber,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    FutureBuilder<String?>(
                                      future: _activeEmailFuture,
                                      builder: (context, snapshot) {
                                        final email = snapshot.data;
                                        if (email == null ||
                                            email.trim().isEmpty) {
                                          return const SizedBox.shrink();
                                        }
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2,
                                          ),
                                          child: Text(
                                            email,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Lihat info profil',
                                onPressed: _showProfileInfo,
                                icon: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.white,
                                  size: 26,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 0,
                    child: Material(
                      color: surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: border),
                      ),
                      child: InkWell(
                        key: const Key('profile_reports_summary'),
                        borderRadius: BorderRadius.circular(18),
                        onTap: _openMyReports,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: PraFindColors.amberTintOf(context),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.inventory_2_outlined,
                                  size: 20,
                                  color: isDark
                                      ? PraFindColors.amber
                                      : PraFindColors.ink,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Laporan saya',
                                  style: TextStyle(
                                    color: ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                '$myReportCount',
                                style: TextStyle(
                                  color: PraFindColors.primaryOf(context),
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: muted,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            _accountSectionTitle('Tampilan & Personal'),
            _accountMenuGroup([
              ValueListenableBuilder<ThemeMode>(
                valueListenable: PraFindThemeController.mode,
                builder: (context, mode, _) {
                  final darkEnabled = mode == ThemeMode.dark;
                  return _accountMenuRow(
                    icon: darkEnabled
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    accent: PraFindColors.amber,
                    title: 'Mode gelap',
                    subtitle: darkEnabled
                        ? 'Tema Forest Pine aktif'
                        : 'Tema Krem Hangat aktif',
                    trailing: Switch(
                      key: const Key('theme_mode_switch'),
                      value: darkEnabled,
                      onChanged: (value) =>
                          PraFindThemeController.setDark(value),
                    ),
                    onTap: PraFindThemeController.toggle,
                  );
                },
              ),
              _accountMenuRow(
                icon: Icons.person_outline_rounded,
                accent: PraFindColors.primaryOf(context),
                title: 'Info profil',
                onTap: _showProfileInfo,
              ),
              FutureBuilder<String?>(
                future: _enrolledFingerprintFuture,
                builder: (context, snapshot) {
                  final active = snapshot.data != null;
                  return _accountMenuRow(
                    icon: Icons.fingerprint_rounded,
                    accent: PraFindColors.primaryOf(context),
                    title: 'Keamanan akun',
                    subtitle: kIsWeb
                        ? 'Login cepat sidik jari tersedia di aplikasi HP'
                        : 'Login cepat sidik jari di perangkat ini',
                    trailing:
                        snapshot.connectionState == ConnectionState.waiting
                        ? null
                        : PraFindStatusPill(
                            label: active ? 'Aktif' : 'Nonaktif',
                            color: active
                                ? PraFindColors.green
                                : PraFindColors.mutedOf(context),
                            compact: true,
                          ),
                    onTap: _showSecurityInfo,
                  );
                },
              ),
            ]),
            const SizedBox(height: 18),
            _accountSectionTitle('Lainnya'),
            _accountMenuGroup([
              _accountMenuRow(
                icon: Icons.help_outline_rounded,
                accent: PraFindColors.amber,
                title: 'Bantuan & FAQ',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const FaqPage()),
                ),
              ),
              _accountMenuRow(
                icon: Icons.info_outline_rounded,
                accent: PraFindColors.primaryOf(context),
                title: 'Tentang PraFind',
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const PraFindMascotBadge(size: 68, circular: true),
                        const SizedBox(height: 12),
                        const PraFindWordmark(fontSize: 22),
                        const SizedBox(height: 10),
                        Text(
                          'PraFind membantu komunitas kampus Pradita melaporkan dan menemukan barang yang hilang atau tertinggal.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: PraFindColors.mutedOf(dialogContext),
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Tutup'),
                      ),
                    ],
                  ),
                ),
              ),
              _accountMenuRow(
                icon: Icons.privacy_tip_outlined,
                accent: PraFindColors.primaryOf(context),
                title: 'Privasi dan data',
                onTap: () => _showAccountInfo(
                  'Privasi dan data',
                  'PraFind adalah proyek pembelajaran. Data akun dan laporan disimpan pada layanan demo; informasi kontak yang dicantumkan pada laporan dapat dilihat oleh pengguna aplikasi.',
                ),
              ),
            ]),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              key: const Key('account_logout_button'),
              onPressed: _logoutToLogin,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: PraFindColors.red,
                backgroundColor: PraFindColors.redTintOf(context),
                side: BorderSide(
                  color: PraFindColors.red.withValues(alpha: 0.35),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text(
                'Keluar dari akun',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _profileInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty);
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }

  Widget _accountSectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(
      title,
      style: TextStyle(
        color: PraFindColors.mutedOf(context),
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
      ),
    ),
  );

  Widget _accountMenuGroup(List<Widget> rows) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1)
              Divider(
                height: 1,
                indent: 64,
                endIndent: 14,
                color: PraFindColors.borderOf(context),
              ),
          ],
        ],
      ),
    );
  }

  Widget _accountMenuRow({
    Key? key,
    required IconData icon,
    required Color accent,
    required String title,
    String? subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    final isDark = PraFindColors.isDark(context);
    final fg = isDark ? Color.lerp(accent, Colors.white, 0.25)! : accent;
    return ListTile(
      key: key,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      minLeadingWidth: 38,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: isDark ? 0.2 : 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: fg, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: PraFindColors.inkOf(context),
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: PraFindColors.mutedOf(context),
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?trailing,
          if (trailing == null)
            Icon(
              Icons.chevron_right_rounded,
              color: PraFindColors.mutedOf(context),
              size: 20,
            ),
        ],
      ),
    );
  }

  Future<void> _showProfileInfo() async {
    final email = await _activeEmailFuture;
    if (!mounted) return;
    await _showAccountInfo(
      'Info profil',
      'Nama: ${AuthSession.currentUserName}\nEmail: ${email ?? 'Tidak tersedia'}\nPeran: ${AuthSession.isAdmin ? 'Administrator' : 'Pelapor'}',
    );
  }

  Future<void> _showSecurityInfo() async {
    final enrolledEmail = await AuthSessionService()
        .getEnrolledFingerprintEmail();
    if (!mounted) return;
    await _showAccountInfo(
      'Keamanan akun',
      enrolledEmail == null
          ? 'Login cepat sidik jari belum diaktifkan di perangkat ini. Masuk dengan email dan password, lalu aktifkan opsi sidik jari pada halaman login.'
          : 'Login cepat sidik jari aktif untuk $enrolledEmail di perangkat ini. Pengaturan biometrik tidak ikut berpindah saat Anda login di perangkat lain.',
    );
  }

  Future<void> _showAccountInfo(String title, String message) =>
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );

  void _openMyReports() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MyReportsPage()),
    );
  }

  Widget _buildOverviewStats(ReportListState state) {
    final reports = state.allReports;
    final notifier = ref.read(reportListProvider.notifier);
    final lost = reports
        .where((item) => item.type.toUpperCase() == 'LOST')
        .length;
    final found = reports
        .where((item) => item.type.toUpperCase() == 'FOUND')
        .length;
    final active = reports.where((item) => item.isActive).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: _ReportStatCard(
              label: 'Hilang',
              value: lost,
              color: PraFindColors.red,
              selected: state.selectedTypeFilter == 'LOST',
              onTap: () => notifier.setTypeFilter(
                state.selectedTypeFilter == 'LOST' ? 'ALL' : 'LOST',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ReportStatCard(
              label: 'Ditemukan',
              value: found,
              color: PraFindColors.green,
              selected: state.selectedTypeFilter == 'FOUND',
              onTap: () => notifier.setTypeFilter(
                state.selectedTypeFilter == 'FOUND' ? 'ALL' : 'FOUND',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ReportStatCard(
              label: 'Aktif',
              value: active,
              color: PraFindColors.amber,
              selected: state.selectedStatusFilter == 'ACTIVE',
              onTap: () => notifier.setStatusFilter(
                state.selectedStatusFilter == 'ACTIVE' ? 'ALL' : 'ACTIVE',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilterBar(ReportListState state) {
    final notifier = ref.read(reportListProvider.notifier);
    final isDark = PraFindColors.isDark(context);
    final surface = PraFindColors.surfaceOf(context);
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);
    final primary = PraFindColors.primaryOf(context);
    final isAllSelected =
        !_showMyReports &&
        state.selectedTypeFilter == 'ALL' &&
        state.selectedStatusFilter == 'ALL';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChipPill(
                    key: const Key('filter_type_all'),
                    label: 'Semua',
                    selected: isAllSelected,
                    onTap: () {
                      setState(() => _showMyReports = false);
                      notifier.setTypeFilter('ALL');
                      notifier.setStatusFilter('ALL');
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChipPill(
                    key: const Key('my_reports_chip'),
                    label: 'Laporan saya',
                    selected: _showMyReports,
                    onTap: () =>
                        setState(() => _showMyReports = !_showMyReports),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChipPill(
                    key: const Key('filter_type_lost'),
                    label: 'Hilang',
                    selected: state.selectedTypeFilter == 'LOST',
                    onTap: () => notifier.setTypeFilter(
                      state.selectedTypeFilter == 'LOST' ? 'ALL' : 'LOST',
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChipPill(
                    key: const Key('filter_type_found'),
                    label: 'Ditemukan',
                    selected: state.selectedTypeFilter == 'FOUND',
                    onTap: () => notifier.setTypeFilter(
                      state.selectedTypeFilter == 'FOUND' ? 'ALL' : 'FOUND',
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChipPill(
                    key: const Key('filter_status_active'),
                    label: 'Aktif',
                    selected: state.selectedStatusFilter == 'ACTIVE',
                    onTap: () => notifier.setStatusFilter(
                      state.selectedStatusFilter == 'ACTIVE' ? 'ALL' : 'ACTIVE',
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChipPill(
                    key: const Key('filter_status_resolved'),
                    label: 'Selesai',
                    selected: state.selectedStatusFilter == 'RESOLVED',
                    onTap: () => notifier.setStatusFilter(
                      state.selectedStatusFilter == 'RESOLVED'
                          ? 'ALL'
                          : 'RESOLVED',
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: _isGridView ? 'Tampilan daftar' : 'Tampilan grid',
            child: Material(
              color: _isGridView
                  ? PraFindColors.primaryContainerOf(context)
                  : surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: _isGridView
                      ? primary.withValues(alpha: isDark ? 0.55 : 0.40)
                      : border,
                ),
              ),
              child: InkWell(
                key: const Key('toggle_view_mode_button'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _isGridView = !_isGridView),
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    _isGridView
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                    size: 20,
                    color: _isGridView ? primary : ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _styledFilterDropdown({
    required Key key,
    required String value,
    required String hint,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
    bool isActive = false,
    bool expanded = false,
  }) {
    final primary = PraFindColors.primaryOf(context);
    final surface = PraFindColors.surfaceOf(context);
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);

    return Container(
      height: expanded ? 44 : 36,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: isActive ? PraFindColors.primaryContainerOf(context) : surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isActive ? primary.withValues(alpha: 0.45) : border,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: key,
          value: value,
          dropdownColor: surface,
          isDense: true,
          isExpanded: expanded,
          focusColor: Colors.transparent,
          hint: Text(hint),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: isActive ? primary : muted,
          ),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isActive ? primary : ink,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, ReportListState state) {
    // 1. Tampilan LOADING
    if (state.status == ListStatus.initialLoading) {
      return const Center(
        key: Key('loading_indicator'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat laporan...'),
          ],
        ),
      );
    }

    // 2. Tampilan EMPTY
    if (state.status == ListStatus.empty) {
      if (_showMyReports && !state.hasActiveFilter) {
        return _buildStatePanel(
          icon: Icons.inventory_2_outlined,
          title: 'Belum ada laporan dari akunmu',
          message: 'Buat laporan pertama agar warga kampus bisa membantu.',
          actionLabel: 'Buat laporan',
          onAction: _openCreateReport,
          actionIcon: Icons.add_rounded,
        );
      }
      if (state.hasActiveFilter) {
        return _buildStatePanel(
          icon: Icons.search_off_rounded,
          title: 'Belum ada hasil yang cocok',
          message: 'Tidak ada laporan yang cocok dengan pencarian atau filter.',
          actionKey: const Key('reset_filter_button'),
          actionLabel: 'Reset pencarian & filter',
          actionIcon: Icons.refresh_rounded,
          onAction: () {
            _searchController.clear();
            ref.read(reportListProvider.notifier).resetFilters();
            setState(() {});
          },
        );
      }
      return _buildStatePanel(
        icon: Icons.travel_explore_rounded,
        title: 'Belum ada laporan di PraFind',
        message: 'Jadilah yang pertama membagikan informasi barang hilang atau temuan.',
        actionLabel: 'Buat laporan pertama',
        actionIcon: Icons.add_rounded,
        onAction: _openCreateReport,
      );
    }

    // 3. Tampilan ERROR & RETRY
    if (state.status == ListStatus.error) {
      return _buildStatePanel(
        icon: Icons.cloud_off_rounded,
        title: 'Laporan belum bisa dimuat',
        message: 'Periksa koneksi internet, lalu coba muat ulang laporan.',
        actionLabel: 'Coba lagi',
        actionKey: const Key('retry_button'),
        actionIcon: Icons.refresh_rounded,
        onAction: () => ref.read(reportListProvider.notifier).retry(),
      );
    }

    // 4. Tampilan SUCCESS dengan Pull-to-Refresh & kartu modern mobile-first
    final sortedReports = [...state.reports];
    switch (_sortMode) {
      case 'event_desc':
        sortedReports.sort((a, b) => b.eventDate.compareTo(a.eventDate));
      case 'title_asc':
        sortedReports.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      default:
        sortedReports.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    if (_isGridView) {
      return RefreshIndicator(
        onRefresh: () => ref.read(reportListProvider.notifier).loadReports(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            const maxGridWidth = 620.0;
            final crossAxisCount = width < 340 ? 1 : 2;
            final sidePadding = width > maxGridWidth
                ? (width - maxGridWidth) / 2 + 16
                : 16.0;
            return GridView.builder(
              key: const Key('report_grid_view'),
              physics: const AlwaysScrollableScrollPhysics(),
              scrollCacheExtent: const ScrollCacheExtent.pixels(900),
              padding: EdgeInsets.fromLTRB(sidePadding, 4, sidePadding, 112),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 256,
              ),
              itemCount: sortedReports.length,
              itemBuilder: (context, index) =>
                  _buildReportGridCard(sortedReports[index], state),
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(reportListProvider.notifier).loadReports(),
      child: ListView.builder(
        key: const Key('report_list_view'),
        physics: const AlwaysScrollableScrollPhysics(),
        scrollCacheExtent: const ScrollCacheExtent.pixels(900),
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 112),
        itemCount: sortedReports.length,
        itemBuilder: (context, index) {
          final item = sortedReports[index];
          final canEdit = item.canModify(
            AuthSession.currentUserId,
            isAdmin: AuthSession.isAdmin,
          );
          final isLost = item.type == 'LOST';
          final ink = PraFindColors.inkOf(context);
          final muted = PraFindColors.mutedOf(context);
          final border = PraFindColors.borderOf(context);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportDetailPage(
                        report: item,
                        candidateReports: state.allReports,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildItemThumbnail(item),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: ink,
                                      decoration: item.isResolved
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 13.5,
                                        color: muted,
                                      ),
                                      const SizedBox(width: 3),
                                      Expanded(
                                        child: Text(
                                          '${item.category} • ${LocationLabel.format(item.location)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: muted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      PraFindStatusPill(
                                        label: isLost ? 'Hilang' : 'Ditemukan',
                                        color: isLost
                                            ? PraFindColors.red
                                            : PraFindColors.green,
                                        compact: true,
                                      ),
                                      PraFindStatusPill(
                                        label: item.isActive
                                            ? 'Aktif'
                                            : 'Selesai',
                                        color: item.isActive
                                            ? PraFindColors.primaryOf(context)
                                            : muted,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: border),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          canEdit ? 2 : 8,
                          canEdit ? 6 : 10,
                          canEdit ? 2 : 8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Kejadian ${_formatShortDate(item.eventDate)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                ),
                              ),
                            ),
                            _buildTrailingActions(item, canEdit),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildReportGridCard(ReportModel item, ReportListState state) {
    final isDark = PraFindColors.isDark(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);
    final border = PraFindColors.borderOf(context);
    final surface = PraFindColors.surfaceOf(context);
    final isLost = item.type == 'LOST';
    final typeColor = isLost ? PraFindColors.red : PraFindColors.green;
    final typeFg = isDark
        ? Color.lerp(typeColor, Colors.white, 0.28)!
        : typeColor;
    final canEdit = item.canModify(
      AuthSession.currentUserId,
      isAdmin: AuthSession.isAdmin,
    );

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReportDetailPage(
              report: item,
              candidateReports: state.allReports,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 118,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildGridMedia(item),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: surface.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: typeColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6.5,
                            height: 6.5,
                            decoration: BoxDecoration(
                              color: typeFg,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4.5),
                          Text(
                            isLost ? 'Hilang' : 'Ditemukan',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: typeFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: ink,
                        decoration: item.isResolved
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 12.5,
                          color: muted,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            LocationLabel.format(item.location),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    PraFindStatusPill(
                      label: item.isActive ? 'Aktif' : 'Selesai',
                      color: item.isActive
                          ? PraFindColors.primaryOf(context)
                          : muted,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: border),
            SizedBox(
              height: 38,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 4, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _formatShortDate(item.eventDate),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ),
                    if (canEdit)
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: PopupMenuButton<String>(
                          tooltip: 'Aksi untuk ${item.title}',
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          icon: Icon(Icons.more_vert, color: muted),
                          onSelected: (action) {
                            if (action == 'edit') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EditReportPage(report: item),
                                ),
                              );
                            } else if (action == 'resolve') {
                              _markAsResolved(item);
                            } else if (action == 'delete') {
                              _confirmAndDelete(item);
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 20),
                                  SizedBox(width: 12),
                                  Text('Edit laporan'),
                                ],
                              ),
                            ),
                            if (item.isActive)
                              PopupMenuItem(
                                value: 'resolve',
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle_outline,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      item.type.toUpperCase() == 'FOUND'
                                          ? 'Konfirmasi diserahkan'
                                          : 'Konfirmasi ditemukan',
                                    ),
                                  ],
                                ),
                              ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, size: 20),
                                  SizedBox(width: 12),
                                  Text('Hapus laporan'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: muted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridMedia(ReportModel item) {
    final accent = LocationLabel.categoryColor(item.category);
    final isDark = PraFindColors.isDark(context);
    final fallback = ColoredBox(
      color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
      child: Center(
        child: Icon(
          LocationLabel.categoryIcon(item.category, title: item.title),
          color: isDark ? Color.lerp(accent, Colors.white, 0.28)! : accent,
          size: 40,
        ),
      ),
    );

    if (!item.hasImage) {
      return fallback;
    }

    final path = item.imagePath!.trim();
    if (ReportImageCache.isDataUrl(path)) {
      final bytes = ReportImageCache.decodeDataUrl(path);
      if (bytes == null) return fallback;
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    final isNetwork = path.startsWith('http://') || path.startsWith('https://');
    final isBlob = path.startsWith('blob:');
    return (kIsWeb || isNetwork || isBlob)
        ? Image.network(
            path,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => fallback,
          )
        : Image.file(
            File(path),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => fallback,
          );
  }

  void _openCreateReport() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateReportPage()),
    );
  }

  Widget _buildStatePanel({
    required IconData icon,
    required String title,
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
    required IconData actionIcon,
    Key? actionKey,
  }) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: PraFindColors.primaryOf(context).withValues(
                            alpha: PraFindColors.isDark(context) ? 0.16 : 0.09,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          icon,
                          size: 38,
                          color: PraFindColors.primaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: PraFindColors.mutedOf(context)),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        key: actionKey,
                        onPressed: onAction,
                        icon: Icon(actionIcon),
                        label: Text(actionLabel),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildTrailingActions(ReportModel item, bool canEdit) {
    if (!canEdit) return const Icon(Icons.chevron_right);
    if (MediaQuery.sizeOf(context).width < 600) {
      return PopupMenuButton<String>(
        tooltip: 'Aksi untuk ${item.title}',
        icon: const Icon(Icons.more_vert),
        onSelected: (action) {
          if (action == 'edit') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => EditReportPage(report: item)),
            );
          } else if (action == 'resolve') {
            _markAsResolved(item);
          } else if (action == 'delete') {
            _confirmAndDelete(item);
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                Icon(Icons.edit_outlined, size: 20),
                SizedBox(width: 12),
                Text('Edit laporan'),
              ],
            ),
          ),
          if (item.isActive)
            PopupMenuItem(
              value: 'resolve',
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, size: 20),
                  const SizedBox(width: 12),
                  Text(
                    item.type.toUpperCase() == 'FOUND'
                        ? 'Konfirmasi diserahkan'
                        : 'Konfirmasi ditemukan',
                  ),
                ],
              ),
            ),
          const PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete_outline, size: 20),
                SizedBox(width: 12),
                Text('Hapus laporan'),
              ],
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Edit laporan',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => EditReportPage(report: item)),
          ),
        ),
        if (item.isActive)
          IconButton(
            tooltip: item.type.toUpperCase() == 'FOUND'
                ? 'Konfirmasi barang diserahkan'
                : 'Konfirmasi barang ditemukan',
            icon: Icon(
              Icons.check_circle_outline,
              color: PraFindColors.isDark(context)
                  ? const Color(0xFFA7F0C9)
                  : PraFindColors.green,
            ),
            onPressed: () => _markAsResolved(item),
          ),
        IconButton(
          tooltip: 'Hapus laporan',
          icon: Icon(
            Icons.delete_outline,
            color: PraFindColors.isDark(context)
                ? const Color(0xFFFFB2AC)
                : PraFindColors.red,
          ),
          onPressed: () => _confirmAndDelete(item),
        ),
      ],
    );
  }

  Future<void> _markAsResolved(ReportModel item) async {
    final isFound = item.type.toUpperCase() == 'FOUND';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isFound ? 'Barang sudah diserahkan?' : 'Barang sudah ditemukan?',
        ),
        content: Text(
          isFound
              ? 'Konfirmasi jika barang “${item.title}” sudah diserahkan kepada pemiliknya.'
              : 'Konfirmasi jika barang “${item.title}” sudah ditemukan atau kembali kepada pemiliknya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Belum'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              isFound ? 'Ya, sudah diserahkan' : 'Ya, sudah ditemukan',
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(reportListProvider.notifier).markAsResolved(item);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status gagal diperbarui: $error')),
      );
    }
  }

  String _formatShortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  Widget _defaultItemAvatar(ReportModel item) {
    final accent = LocationLabel.categoryColor(item.category);
    final isDark = PraFindColors.isDark(context);
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.24)),
      ),
      child: Icon(
        LocationLabel.categoryIcon(item.category, title: item.title),
        color: isDark ? Color.lerp(accent, Colors.white, 0.28)! : accent,
        size: 28,
      ),
    );
  }

  Widget _buildItemThumbnail(ReportModel item) {
    if (!item.hasImage) {
      return _defaultItemAvatar(item);
    }

    final path = item.imagePath!.trim();
    Widget imageWidget;
    if (ReportImageCache.isDataUrl(path)) {
      final bytes = ReportImageCache.decodeDataUrl(path);
      if (bytes == null) return _defaultItemAvatar(item);
      imageWidget = Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _defaultItemAvatar(item),
      );
    } else {
      final isNetwork =
          path.startsWith('http://') || path.startsWith('https://');
      final isBlob = path.startsWith('blob:');
      imageWidget = (kIsWeb || isNetwork || isBlob)
          ? Image.network(
              path,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _defaultItemAvatar(item),
            )
          : Image.file(
              File(path),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _defaultItemAvatar(item),
            );
    }

    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PraFindColors.borderOf(context)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: imageWidget,
      ),
    );
  }
}

class _ReportStatCard extends StatelessWidget {
  const _ReportStatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int value;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = PraFindColors.isDark(context);
    final surface = PraFindColors.surfaceOf(context);
    final border = PraFindColors.borderOf(context);
    final ink = PraFindColors.inkOf(context);
    final muted = PraFindColors.mutedOf(context);
    final fg = isDark ? Color.lerp(color, Colors.white, 0.28)! : color;

    return Material(
      color: selected ? color.withValues(alpha: isDark ? 0.22 : 0.10) : surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: selected ? color.withValues(alpha: 0.65) : border,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 8.5,
                  height: 8.5,
                  decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  '$value',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    height: 1.0,
                    color: ink,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 12.5,
                    height: 1.0,
                    color: selected ? fg : muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
