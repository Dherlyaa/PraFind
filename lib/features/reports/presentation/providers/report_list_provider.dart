import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../data/report_repository.dart';
import '../../domain/report_model.dart';

enum ListStatus { initialLoading, success, empty, error }

class ReportListState {
  final ListStatus status;
  final List<ReportModel> reports;
  final List<ReportModel> allReports;
  final String errorMessage;
  // Menyimpan query pencarian aktif agar tidak hilang setelah aksi tandai selesai/hapus (Issue #9)
  final String currentQuery;
  // Filter tipe & status laporan (Pertemuan 13 - Add Small Features)
  final String selectedTypeFilter;
  final String selectedStatusFilter;
  final String selectedCategoryFilter;
  final String selectedLocationFilter;

  ReportListState({
    required this.status,
    this.reports = const [],
    this.allReports = const [],
    this.errorMessage = '',
    this.currentQuery = '',
    this.selectedTypeFilter = 'ALL',
    this.selectedStatusFilter = 'ALL',
    this.selectedCategoryFilter = 'ALL',
    this.selectedLocationFilter = 'ALL',
  });

  bool get hasActiveFilter =>
      currentQuery.trim().isNotEmpty ||
      selectedTypeFilter != 'ALL' ||
      selectedStatusFilter != 'ALL' ||
      selectedCategoryFilter != 'ALL' ||
      selectedLocationFilter != 'ALL';

  ReportListState copyWith({
    ListStatus? status,
    List<ReportModel>? reports,
    List<ReportModel>? allReports,
    String? errorMessage,
    String? currentQuery,
    String? selectedTypeFilter,
    String? selectedStatusFilter,
    String? selectedCategoryFilter,
    String? selectedLocationFilter,
  }) {
    return ReportListState(
      status: status ?? this.status,
      reports: reports ?? this.reports,
      allReports: allReports ?? this.allReports,
      errorMessage: errorMessage ?? this.errorMessage,
      currentQuery: currentQuery ?? this.currentQuery,
      selectedTypeFilter: selectedTypeFilter ?? this.selectedTypeFilter,
      selectedStatusFilter: selectedStatusFilter ?? this.selectedStatusFilter,
      selectedCategoryFilter:
          selectedCategoryFilter ?? this.selectedCategoryFilter,
      selectedLocationFilter:
          selectedLocationFilter ?? this.selectedLocationFilter,
    );
  }
}

class ReportListNotifier extends StateNotifier<ReportListState> {
  final ReportRepository repository;
  Timer? _debounceTimer;
  int _latestRequestId = 0;
  bool _hasLoadedReports = false;
  List<ReportModel> _lastFetchedReports = const [];

  ReportListNotifier(this.repository)
    : super(ReportListState(status: ListStatus.initialLoading)) {
    loadReports();
  }

  // Pencarian dengan debounce 300ms untuk mencegah request beruntun dan race condition (Issue #9)
  void onSearchChanged(
    String query, {
    Duration debounce = const Duration(milliseconds: 300),
  }) {
    _debounceTimer?.cancel();
    state = state.copyWith(currentQuery: query);
    _debounceTimer = Timer(debounce, () {
      if (_hasLoadedReports) {
        _applyCurrentFilters();
      }
    });
  }

  void setTypeFilter(String typeFilter) {
    final normalized = typeFilter.trim().toUpperCase();
    state = state.copyWith(selectedTypeFilter: normalized);
    _applyCurrentFilters();
  }

  void setStatusFilter(String statusFilter) {
    final normalized = statusFilter.trim().toUpperCase();
    state = state.copyWith(selectedStatusFilter: normalized);
    _applyCurrentFilters();
  }

  void setCategoryFilter(String value) {
    state = state.copyWith(selectedCategoryFilter: value.trim());
    _applyCurrentFilters();
  }

  void setLocationFilter(String value) {
    state = state.copyWith(selectedLocationFilter: value.trim());
    _applyCurrentFilters();
  }

  void resetFilters() {
    _debounceTimer?.cancel();
    state = state.copyWith(
      currentQuery: '',
      selectedTypeFilter: 'ALL',
      selectedStatusFilter: 'ALL',
      selectedCategoryFilter: 'ALL',
      selectedLocationFilter: 'ALL',
    );
    if (_hasLoadedReports) {
      _applyCurrentFilters();
    } else {
      loadReports(query: '');
    }
  }

  List<ReportModel> _applyFilters(
    List<ReportModel> source,
    String typeFilter,
    String statusFilter,
    String categoryFilter,
    String locationFilter,
    String query,
  ) {
    final normalizedQuery = _normalizeSearchText(query);
    return source.where((item) {
      final matchesType =
          typeFilter == 'ALL' || item.type.toUpperCase() == typeFilter;
      final matchesStatus =
          statusFilter == 'ALL' || item.status.toUpperCase() == statusFilter;
      final matchesCategory =
          categoryFilter == 'ALL' ||
          item.category.toLowerCase() == categoryFilter.toLowerCase();
      final matchesLocation =
          locationFilter == 'ALL' ||
          item.location.toLowerCase() == locationFilter.toLowerCase();
      final searchable = _normalizeSearchText(
        '${item.title} ${item.category} ${item.location} ${item.description}',
      );
      final matchesQuery =
          normalizedQuery.isEmpty || searchable.contains(normalizedQuery);
      return matchesType &&
          matchesStatus &&
          matchesCategory &&
          matchesLocation &&
          matchesQuery;
    }).toList();
  }

  String _normalizeSearchText(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  void _applyCurrentFilters() {
    if (!_hasLoadedReports) return;
    final filtered = _applyFilters(
      _lastFetchedReports,
      state.selectedTypeFilter,
      state.selectedStatusFilter,
      state.selectedCategoryFilter,
      state.selectedLocationFilter,
      state.currentQuery,
    );
    state = state.copyWith(
      status: filtered.isEmpty ? ListStatus.empty : ListStatus.success,
      reports: filtered,
      allReports: _lastFetchedReports,
    );
  }

  Future<void> loadReports({String? query, bool silent = false}) async {
    if (query != null) state = state.copyWith(currentQuery: query);
    final requestId = ++_latestRequestId;

    if (!silent && !_hasLoadedReports) {
      final cachedReports = await repository.fetchCachedReports();
      if (!mounted || requestId != _latestRequestId) return;
      if (cachedReports.isNotEmpty) {
        _lastFetchedReports = cachedReports;
        _hasLoadedReports = true;
        _applyCurrentFilters();
      }
    }

    if (!_hasLoadedReports) {
      state = state.copyWith(status: ListStatus.initialLoading);
    }
    try {
      // Keep the complete result set so search matching can inspect reports
      // outside the currently visible query/filter.
      final result = await repository.fetchReports();
      // Abaikan respons dari request yang sudah usang (Issue #9)
      if (!mounted || requestId != _latestRequestId) return;

      _lastFetchedReports = result;
      _hasLoadedReports = true;
      _applyCurrentFilters();
    } catch (e) {
      if (!mounted || requestId != _latestRequestId) return;
      if (silent && _hasLoadedReports) return;
      state = state.copyWith(
        status: ListStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  // Fungsi RETRY yang diminta dosen
  void retry() => loadReports(query: state.currentQuery);

  Future<void> markAsResolved(ReportModel report) async {
    final updatedReport = report.copyWith(status: ReportStatus.resolved.value);
    await repository.updateReport(updatedReport);
    await loadReports(query: state.currentQuery);
  }

  Future<void> updateReport(ReportModel report) async {
    await repository.updateReport(report);
    await loadReports(query: state.currentQuery);
  }

  Future<void> deleteReport(String id) async {
    await repository.deleteReport(id);
    await loadReports(query: state.currentQuery);
  }

  Future<void> undoDeleteReport(ReportModel report) async {
    await repository.restoreReport(report);
    await loadReports(query: state.currentQuery);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }
}

// Injeksi API Client
final httpClientProvider = Provider((ref) => http.Client());

final reportRepositoryProvider = Provider((ref) {
  return ReportRepository(client: ref.watch(httpClientProvider));
});

final reportListProvider =
    StateNotifierProvider<ReportListNotifier, ReportListState>((ref) {
      return ReportListNotifier(ref.watch(reportRepositoryProvider));
    });
