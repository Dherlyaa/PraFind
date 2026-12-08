import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/domain/auth_session.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../domain/report_model.dart';
import '../providers/report_list_provider.dart';
import 'create_report_page.dart';
import 'report_detail_page.dart';

class ReportListPage extends ConsumerStatefulWidget {
  const ReportListPage({super.key});

  @override
  ConsumerState<ReportListPage> createState() => _ReportListPageState();
}

class _ReportListPageState extends ConsumerState<ReportListPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _logoutToLogin() {
    AuthSession.resetToDefault();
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
    await ref.read(reportListProvider.notifier).deleteReport(item.id);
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pradita Find - API Integration'),
        actions: [
          IconButton(
            key: const Key('logout_button'),
            tooltip: 'Keluar / Ganti Akun',
            icon: const Icon(Icons.logout),
            onPressed: _logoutToLogin,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: TextField(
              key: const Key('search_input'),
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari barang (e.g. KTM, Charger)...',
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
                              .onSearchChanged('', debounce: Duration.zero);
                          setState(() {});
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (val) {
                ref.read(reportListProvider.notifier).onSearchChanged(val);
                setState(() {});
              },
            ),
          ),
          _buildQuickFilterBar(listState),
          Expanded(child: _buildContent(context, listState)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreateReportPage()),
        ),
        label: const Text('Buat Laporan'),
        icon: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildQuickFilterBar(ReportListState state) {
    final notifier = ref.read(reportListProvider.notifier);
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
      if (state.hasActiveFilter) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.search_off, size: 48, color: Colors.grey),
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
        );
      }
      return const Center(child: Text('Data dari server kosong.'));
    }

    // 3. Tampilan ERROR & RETRY
    if (state.status == ListStatus.error) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            Text(
              'Gagal memuat data:\n${state.errorMessage}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              key: const Key('retry_button'),
              onPressed: () => ref.read(reportListProvider.notifier).retry(),
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi (Retry)'),
            )
          ],
        ),
      );
    }

    // 4. Tampilan SUCCESS dengan Pull-to-Refresh, Thumbnail Foto, & Navigasi Detail
    return RefreshIndicator(
      onRefresh: () => ref.read(reportListProvider.notifier).loadReports(),
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: state.reports.length,
        itemBuilder: (context, index) {
          final item = state.reports[index];
          final canEdit = item.canModify(
            AuthSession.currentUserId,
            isAdmin: AuthSession.isAdmin,
          );
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ListTile(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ReportDetailPage(report: item),
                ),
              ),
              leading: _buildItemThumbnail(item),
              title: Text(
                item.title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  decoration:
                      item.isResolved ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${item.category} • ${item.location}'),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Chip(
                        label: Text(item.type,
                            style: const TextStyle(fontSize: 10)),
                        padding: EdgeInsets.zero,
                        backgroundColor: item.type == 'LOST'
                            ? Colors.red.shade100
                            : Colors.green.shade100,
                      ),
                    ],
                  )
                ],
              ),
              trailing: canEdit
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item.isActive)
                          IconButton(
                            tooltip: 'Tandai selesai',
                            icon: const Icon(Icons.check_circle_outline,
                                color: Colors.green),
                            onPressed: () => ref
                                .read(reportListProvider.notifier)
                                .markAsResolved(item),
                          ),
                        IconButton(
                          tooltip: 'Hapus laporan',
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red),
                          onPressed: () => _confirmAndDelete(item),
                        )
                      ],
                    )
                  : const Icon(Icons.chevron_right),
            ),
          );
        },
      ),
    );
  }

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
        final base64Part = path.split('base64,').last.replaceAll(RegExp(r'\s+'), '');
        final bytes = base64Decode(base64Part);
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _defaultItemAvatar(),
            ),
          ),
        );
      } catch (_) {
        return _defaultItemAvatar();
      }
    }

    final isNetwork =
        path.startsWith('http://') || path.startsWith('https://');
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
                errorBuilder: (_, __, ___) => _defaultItemAvatar(),
              )
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _defaultItemAvatar(),
              ),
      ),
    );
  }
}
