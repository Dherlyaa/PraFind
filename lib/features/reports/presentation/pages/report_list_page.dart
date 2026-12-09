import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/domain/auth_session.dart';
import '../../../auth/data/auth_session_service.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../domain/report_model.dart';
import '../providers/report_list_provider.dart';
import 'create_report_page.dart';
import 'dashboard_page.dart';
import 'edit_report_page.dart';
import 'report_detail_page.dart';

class ReportListPage extends ConsumerStatefulWidget {
  const ReportListPage({super.key});

  @override
  ConsumerState<ReportListPage> createState() => _ReportListPageState();
}

class _ReportListPageState extends ConsumerState<ReportListPage> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedTab = 0;
  bool _showMyReports = false;
  String _sortMode = 'created_desc';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
                if (showListChrome)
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

  Widget _buildAccountTab() => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [PraFindColors.ink, PraFindColors.blueDark],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  padding: const EdgeInsets.all(5),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/images/logo_prafind.png',
                  fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AuthSession.currentUserName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AuthSession.isAdmin ? 'Administrator' : 'Pelapor',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: PraFindColors.amber.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.volunteer_activism_outlined,
                      color: PraFindColors.ink,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bantu barang kembali ke pemiliknya',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Bagikan laporan dengan detail yang jelas dan kontak yang bisa dihubungi.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.info_outline,
                color: PraFindColors.blue,
              ),
              title: const Text('Tentang PraFind'),
              subtitle: const Text(
                'Aplikasi laporan barang hilang dan ditemukan di kampus.',
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('account_logout_button'),
            onPressed: _logoutToLogin,
            icon: const Icon(Icons.logout),
            label: const Text('Keluar dari akun'),
          ),
        ],
      ),
    ),
  );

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
        child: CircularProgressIndicator(),
      );
    }

    // 2. Tampilan EMPTY (dibedakan antara pencarian/filter nihil vs server kosong)
    if (state.status == ListStatus.empty) {
      if (_showMyReports && !state.hasActiveFilter) {
        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_search_outlined,
                        size: 48,
                        color: PraFindColors.muted,
                      ),
                      const SizedBox(height: 12),
                      const Text('Kamu belum membuat laporan.'),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CreateReportPage(),
                          ),
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Buat laporan'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
      if (state.hasActiveFilter) {
        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.search_off,
                        size: 48,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Tidak ada laporan yang cocok dengan pencarian atau filter.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('reset_filter_button'),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(reportListProvider.notifier).resetFilters();
                          setState(() {});
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reset Pencarian & Filter'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
      return const Center(child: Text('Data dari server kosong.'));
    }

    // 3. Tampilan ERROR & RETRY
    if (state.status == ListStatus.error) {
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Gagal memuat data:\n${state.errorMessage}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      key: const Key('retry_button'),
                      onPressed: () =>
                          ref.read(reportListProvider.notifier).retry(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba Lagi (Retry)'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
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
            const PopupMenuItem(
              value: 'resolve',
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 20),
                  SizedBox(width: 12),
                  Text('Tandai selesai'),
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
            tooltip: 'Tandai selesai',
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
