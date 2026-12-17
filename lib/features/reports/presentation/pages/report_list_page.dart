import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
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
  int _selectedTab = 0;
  bool _showMyReports = false;
  String _sortMode = 'created_desc';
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
        title: Row(
          children: [
            Container(
              width: 44,
              height: 38,
              decoration: BoxDecoration(
                color: PraFindColors.blue.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/images/logo_prafind.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.travel_explore_rounded,
                    color: PraFindColors.blue,
                    size: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('PraFind'),
                if (MediaQuery.sizeOf(context).width >= 400)
                  const Text(
                    'PRADITA LOST & FOUND',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: PraFindColors.muted,
                    ),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('notifications_button'),
            tooltip: 'Notifikasi laporan',
            onPressed: _openNotificationCenter,
            icon: Badge(
              isLabelVisible: notificationState.unreadCount > 0,
              label: Text(
                notificationState.unreadCount > 99
                    ? '99+'
                    : '${notificationState.unreadCount}',
              ),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          if (_selectedTab == 0 && MediaQuery.sizeOf(context).width >= 600)
            IconButton(
              key: const Key('dashboard_button'),
              tooltip: 'Ringkasan laporan',
              icon: const Icon(Icons.dashboard_outlined),
              onPressed: () => setState(() => _selectedTab = 1),
            ),
          IconButton(
            key: const Key('logout_button'),
            tooltip: 'Keluar / Ganti Akun',
            icon: const Icon(Icons.logout),
            onPressed: _logoutToLogin,
          ),
        ],
      ),
      body: _selectedTab == 1
          ? const DashboardPage(embedded: true)
          : _selectedTab == 2
          ? _buildAccountTab()
          : Column(
              children: [
                if (showListChrome && !isCompactHeight)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [PraFindColors.ink, PraFindColors.blueDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: PraFindColors.ink.withValues(alpha: 0.16),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Halo, ${AuthSession.currentUserName.split(' ').first} 👋',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 7),
                              const Text(
                                'Barang hilang?\nMari temukan bersama.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  height: 1.2,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '${visibleReports.length} laporan sedang ditampilkan',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.travel_explore_rounded,
                            size: 32,
                            color: PraFindColors.amber,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (showListChrome && !isCompactHeight)
                  _buildOverviewStats(listState.allReports),
                if (showListChrome && !isCompactHeight)
                  _buildReportTypeShortcuts(listState),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    key: const Key('search_input'),
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Cari KTM, kunci, charger…',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              key: const Key('clear_search_button'),
                              tooltip: 'Hapus pencarian',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                ref
                                    .read(reportListProvider.notifier)
                                    .onSearchChanged(
                                      '',
                                      debounce: Duration.zero,
                                    );
                                setState(() {});
                              },
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      ref
                          .read(reportListProvider.notifier)
                          .onSearchChanged(val);
                      setState(() {});
                    },
                  ),
                ),
                if (showListChrome) _buildOwnerAndSortControls(),
                if (showListChrome) _buildQuickFilterBar(visibleState),
                Expanded(child: _buildContent(context, visibleState)),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) {
          if (index == 3) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CreateReportPage()),
            );
            return;
          }
          setState(() => _selectedTab = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Laporan',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Ringkasan',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Akun',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Buat',
          ),
        ],
      ),
      floatingActionButton: _selectedTab == 0
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreateReportPage()),
              ),
              label: const Text('Buat laporan'),
              icon: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildOwnerAndSortControls() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
    child: Wrap(
      spacing: 8,
      runSpacing: 2,
      children: [
        ChoiceChip(
          key: const Key('reports_all_chip'),
          label: const Text('Semua laporan'),
          selected: !_showMyReports,
          onSelected: (_) => setState(() => _showMyReports = false),
        ),
        ChoiceChip(
          key: const Key('my_reports_chip'),
          avatar: const Icon(Icons.person_outline, size: 18),
          label: const Text('Laporan saya'),
          selected: _showMyReports,
          onSelected: (_) => setState(() => _showMyReports = true),
        ),
        Semantics(
          label: 'Urutkan daftar laporan',
          child: DropdownButton<String>(
            key: const Key('report_sort_dropdown'),
            icon: const Icon(Icons.sort_rounded),
            value: _sortMode,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(
                value: 'created_desc',
                child: Text('Laporan terbaru'),
              ),
              DropdownMenuItem(
                value: 'event_desc',
                child: Text('Kejadian terbaru'),
              ),
              DropdownMenuItem(
                value: 'title_asc',
                child: Text('Nama barang A–Z'),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _sortMode = value);
            },
          ),
        ),
      ],
    ),
  );

  Widget _buildAccountTab() {
    final reports = ref.watch(reportListProvider).reports;
    final myReportCount = reports
        .where((report) => report.ownerId == AuthSession.currentUserId)
        .length;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            SizedBox(
              height: 166,
              child: Stack(
                children: [
                  Container(
                    height: 120,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [PraFindColors.blueDark, PraFindColors.green],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 27,
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          child: Text(
                            _profileInitials(AuthSession.currentUserName),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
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
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AuthSession.isAdmin
                                    ? 'Administrator PraFind'
                                    : 'Pelapor PraFind',
                                style: const TextStyle(color: Colors.white70),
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
                            size: 30,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        key: const Key('profile_reports_summary'),
                        borderRadius: BorderRadius.circular(18),
                        onTap: _openMyReports,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: PraFindColors.amber.withValues(
                                    alpha: 0.18,
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(
                                  Icons.inventory_2_outlined,
                                  color: PraFindColors.ink,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Laporan saya',
                                  style: TextStyle(
                                    color: PraFindColors.muted,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Text(
                                '$myReportCount',
                                style: const TextStyle(
                                  color: PraFindColors.ink,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 7),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: PraFindColors.muted,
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
            const SizedBox(height: 24),
            _accountSectionTitle('Personal'),
            _accountMenuItem(
              icon: Icons.person_outline_rounded,
              title: 'Info profil',
              onTap: _showProfileInfo,
            ),
            _accountMenuItem(
              icon: Icons.inventory_2_outlined,
              title: 'Laporan saya',
              onTap: _openMyReports,
            ),
            _accountMenuItem(
              icon: Icons.fingerprint_rounded,
              title: 'Keamanan akun',
              subtitle: 'Login cepat sidik jari di perangkat ini',
              onTap: _showSecurityInfo,
            ),
            const SizedBox(height: 18),
            _accountSectionTitle('Lainnya'),
            _accountMenuItem(
              icon: Icons.help_outline_rounded,
              title: 'Bantuan & FAQ',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FaqPage()),
              ),
            ),
            _accountMenuItem(
              icon: Icons.info_outline_rounded,
              title: 'Tentang PraFind',
              onTap: () => _showAccountInfo(
                'Tentang PraFind',
                'PraFind membantu komunitas kampus Pradita melaporkan dan menemukan barang yang hilang atau tertinggal.',
              ),
            ),
            _accountMenuItem(
              icon: Icons.privacy_tip_outlined,
              title: 'Privasi dan data',
              onTap: () => _showAccountInfo(
                'Privasi dan data',
                'PraFind adalah proyek pembelajaran. Data akun dan laporan disimpan pada layanan demo; informasi kontak yang dicantumkan pada laporan dapat dilihat oleh pengguna aplikasi.',
              ),
            ),
            _accountMenuItem(
              key: const Key('account_logout_button'),
              icon: Icons.logout_rounded,
              title: 'Keluar dari akun',
              onTap: _logoutToLogin,
              showDivider: false,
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
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      title,
      style: const TextStyle(
        color: PraFindColors.ink,
        fontSize: 19,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _accountMenuItem({
    Key? key,
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool showDivider = true,
  }) {
    final accent = title == 'Keluar dari akun'
        ? PraFindColors.red
        : title.contains('Bantuan')
        ? PraFindColors.amber
        : PraFindColors.blue;
    return Card(
      margin: EdgeInsets.only(bottom: showDivider ? 9 : 0),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: PraFindColors.border),
      ),
      child: ListTile(
        key: key,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
        minLeadingWidth: 42,
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: accent, size: 23),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: Icon(Icons.chevron_right_rounded, size: 25, color: accent),
        onTap: onTap,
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

  Widget _buildOverviewStats(List<ReportModel> reports) {
    final lost = reports
        .where((item) => item.type.toUpperCase() == 'LOST')
        .length;
    final found = reports
        .where((item) => item.type.toUpperCase() == 'FOUND')
        .length;
    final active = reports.where((item) => item.isActive).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gap = 8.0;
          final width = (constraints.maxWidth - gap * 2) / 3;
          return Row(
            children: [
              SizedBox(
                width: width,
                child: _ReportStatCard(
                  label: 'Hilang',
                  value: lost,
                  color: PraFindColors.red,
                  icon: Icons.search_rounded,
                ),
              ),
              SizedBox(width: gap),
              SizedBox(
                width: width,
                child: _ReportStatCard(
                  label: 'Ditemukan',
                  value: found,
                  color: PraFindColors.green,
                  icon: Icons.inventory_2_outlined,
                ),
              ),
              SizedBox(width: gap),
              SizedBox(
                width: width,
                child: _ReportStatCard(
                  label: 'Aktif',
                  value: active,
                  color: PraFindColors.blue,
                  icon: Icons.bolt_rounded,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildReportTypeShortcuts(ReportListState state) {
    final lostCount = state.allReports
        .where((report) => report.type.toUpperCase() == 'LOST')
        .length;
    final foundCount = state.allReports
        .where((report) => report.type.toUpperCase() == 'FOUND')
        .length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: _ReportTypeShortcut(
              title: 'Barang hilang',
              subtitle: '$lostCount laporan',
              icon: Icons.search_rounded,
              color: PraFindColors.red,
              selected: state.selectedTypeFilter == 'LOST',
              onTap: () => ref
                  .read(reportListProvider.notifier)
                  .setTypeFilter(
                    state.selectedTypeFilter == 'LOST' ? 'ALL' : 'LOST',
                  ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _ReportTypeShortcut(
              title: 'Barang ditemukan',
              subtitle: '$foundCount laporan',
              icon: Icons.inventory_2_outlined,
              color: PraFindColors.green,
              selected: state.selectedTypeFilter == 'FOUND',
              onTap: () => ref
                  .read(reportListProvider.notifier)
                  .setTypeFilter(
                    state.selectedTypeFilter == 'FOUND' ? 'ALL' : 'FOUND',
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilterBar(ReportListState state) {
    final notifier = ref.read(reportListProvider.notifier);
    final categories = state.reports.map((e) => e.category).toSet().toList()
      ..sort();
    final locations = state.reports.map((e) => e.location).toSet().toList()
      ..sort();
    if (state.selectedCategoryFilter != 'ALL' &&
        !categories.contains(state.selectedCategoryFilter)) {
      categories.add(state.selectedCategoryFilter);
    }
    if (state.selectedLocationFilter != 'ALL' &&
        !locations.contains(state.selectedLocationFilter)) {
      locations.add(state.selectedLocationFilter);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('filter_type_all'),
            label: const Text('Semua'),
            selected: state.selectedTypeFilter == 'ALL',
            onSelected: (_) => notifier.setTypeFilter('ALL'),
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            key: const Key('filter_type_lost'),
            label: const Text('Kehilangan (LOST)'),
            selected: state.selectedTypeFilter == 'LOST',
            onSelected: (_) => notifier.setTypeFilter('LOST'),
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            key: const Key('filter_type_found'),
            label: const Text('Ditemukan (FOUND)'),
            selected: state.selectedTypeFilter == 'FOUND',
            onSelected: (_) => notifier.setTypeFilter('FOUND'),
          ),
          const SizedBox(width: 10),
          FilterChip(
            key: const Key('filter_status_active'),
            label: const Text('Aktif'),
            selected: state.selectedStatusFilter == 'ACTIVE',
            onSelected: (selected) =>
                notifier.setStatusFilter(selected ? 'ACTIVE' : 'ALL'),
          ),
          const SizedBox(width: 8),
          DropdownButton<String>(
            key: const Key('filter_category'),
            value: state.selectedCategoryFilter,
            hint: const Text('Kategori'),
            underline: const SizedBox.shrink(),
            items: [
              const DropdownMenuItem(
                value: 'ALL',
                child: Text('Semua kategori'),
              ),
              ...categories.map(
                (value) => DropdownMenuItem(value: value, child: Text(value)),
              ),
            ],
            onChanged: (value) {
              if (value != null) notifier.setCategoryFilter(value);
            },
          ),
          const SizedBox(width: 8),
          DropdownButton<String>(
            key: const Key('filter_location'),
            value: state.selectedLocationFilter,
            hint: const Text('Lokasi'),
            underline: const SizedBox.shrink(),
            items: [
              const DropdownMenuItem(value: 'ALL', child: Text('Semua lokasi')),
              ...locations.map(
                (value) => DropdownMenuItem(value: value, child: Text(value)),
              ),
            ],
            onChanged: (value) {
              if (value != null) notifier.setLocationFilter(value);
            },
          ),
          const SizedBox(width: 6),
          FilterChip(
            key: const Key('filter_status_resolved'),
            label: const Text('Selesai'),
            selected: state.selectedStatusFilter == 'RESOLVED',
            onSelected: (selected) =>
                notifier.setStatusFilter(selected ? 'RESOLVED' : 'ALL'),
          ),
        ],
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
            Text('Memuat laporan…'),
          ],
        ),
      );
    }

    // 2. Tampilan EMPTY (dibedakan antara pencarian/filter nihil vs server kosong)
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
          actionLabel: 'Reset pencarian & filter',
          actionKey: const Key('reset_filter_button'),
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

    // 4. Tampilan SUCCESS dengan Pull-to-Refresh, Thumbnail Foto, & Navigasi Detail
    final sortedReports = [...state.reports];
    switch (_sortMode) {
      case 'event_desc':
        sortedReports.sort((a, b) => b.eventDate.compareTo(a.eventDate));
        break;
      case 'title_asc':
        sortedReports.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      default:
        sortedReports.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(reportListProvider.notifier).loadReports(),
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: sortedReports.length,
        itemBuilder: (context, index) {
          final item = sortedReports[index];
          final canEdit = item.canModify(
            AuthSession.currentUserId,
            isAdmin: AuthSession.isAdmin,
          );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportDetailPage(
                        report: item,
                        candidateReports: state.allReports,
                      ),
                    ),
                  ),
                  leading: _buildItemThumbnail(item),
                  title: Text(
                    item.title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      decoration: item.isResolved
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.category} • ${item.location}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _reportBadge(
                            item.type == 'LOST' ? 'Hilang' : 'Ditemukan',
                            item.type == 'LOST'
                                ? PraFindColors.red
                                : PraFindColors.green,
                            item.type == 'LOST'
                                ? const Color(0xFFFFEFEC)
                                : const Color(0xFFE7F7EF),
                          ),
                          _reportBadge(
                            item.isActive ? 'Aktif' : 'Selesai',
                            item.isActive
                                ? PraFindColors.blue
                                : PraFindColors.muted,
                            item.isActive
                                ? const Color(0xFFE9F4EC)
                                : const Color(0xFFF0F2F5),
                          ),
                          Text(
                            'Kejadian ${_formatShortDate(item.eventDate)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: PraFindColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  trailing: _buildTrailingActions(item, canEdit),
                ),
              ),
            ),
          );
        },
      ),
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
                          color: PraFindColors.blue.withValues(alpha: 0.09),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 38, color: PraFindColors.blue),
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
                            ?.copyWith(color: PraFindColors.muted),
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
            icon: const Icon(Icons.check_circle_outline, color: Colors.green),
            onPressed: () => _markAsResolved(item),
          ),
        IconButton(
          tooltip: 'Hapus laporan',
          icon: const Icon(Icons.delete_outline, color: Colors.red),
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

  Widget _reportBadge(String label, Color foreground, Color background) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: foreground,
          ),
        ),
      );

  String _formatShortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  Widget _defaultItemAvatar() {
    return CircleAvatar(
      backgroundColor: Colors.blue.shade50,
      child: const Icon(Icons.inventory_2_outlined, color: Colors.blue),
    );
  }

  Widget _buildItemThumbnail(ReportModel item) {
    if (!item.hasImage) {
      return _defaultItemAvatar();
    }

    final path = item.imagePath!.trim();
    if (path.startsWith('data:image/') && path.contains('base64,')) {
      try {
        final base64Part = path
            .split('base64,')
            .last
            .replaceAll(RegExp(r'\s+'), '');
        final bytes = base64Decode(base64Part);
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _defaultItemAvatar(),
            ),
          ),
        );
      } catch (_) {
        return _defaultItemAvatar();
      }
    }

    final isNetwork = path.startsWith('http://') || path.startsWith('https://');
    final isBlob = path.startsWith('blob:');
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 48,
        height: 48,
        child: (kIsWeb || isNetwork || isBlob)
            ? Image.network(
                path,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _defaultItemAvatar(),
              )
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _defaultItemAvatar(),
              ),
      ),
    );
  }
}

class _ReportStatCard extends StatelessWidget {
  const _ReportStatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final int value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 17),
              ),
              const SizedBox(width: 8),
              Text(
                '$value',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

class _ReportTypeShortcut extends StatelessWidget {
  const _ReportTypeShortcut({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? color.withValues(alpha: 0.09) : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: selected ? color.withValues(alpha: 0.5) : PraFindColors.border,
      ),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: PraFindColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: PraFindColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.arrow_forward_rounded,
              color: selected ? color : PraFindColors.muted,
              size: 18,
            ),
          ],
        ),
      ),
    ),
  );
}
