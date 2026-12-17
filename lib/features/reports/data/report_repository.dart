import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/app_logger.dart';
import '../domain/report_model.dart';

class ReportRepository {
  final http.Client client;
  final String baseUrl;
  static const String _cacheStorageKey = 'prafind_cached_reports_v1';
  static const String _deletedIdsStorageKey = 'prafind_deleted_report_ids_v1';

  // Data awal menggunakan status ACTIVE yang seragam dengan model & UI (Issue #6)
  static List<ReportModel> _defaultSeedData() => [
    ReportModel(
      id: '1',
      title: 'KTM Mahasiswa',
      category: 'Dokumen',
      location: 'Perpustakaan Lantai 2',
      description: 'Ditemukan KTM atas nama Budi di meja baca lantai 2.',
      type: 'FOUND',
      status: ReportStatus.active.value,
      ownerId: 'user_pradita_01',
      reporterName: 'Budi Santoso',
      contact: '081234567890',
      createdAt: DateTime(2026, 11, 26, 10, 30),
    ),
    ReportModel(
      id: '2',
      title: 'Charger Laptop MacBook',
      category: 'Elektronik',
      location: 'Ruang Kelas A301',
      description: 'Kehilangan charger USB-C warna putih, mohon infonya.',
      type: 'LOST',
      status: ReportStatus.active.value,
      ownerId: 'user_pradita_02',
      reporterName: 'Siti Rahma',
      contact: '081298765432',
      createdAt: DateTime(2026, 11, 26, 14, 15),
    ),
  ];

  ReportRepository({
    required this.client,
    this.baseUrl = 'https://6ae42e2d933120ae20f98e78.mockapi.io',
  });

  Future<List<ReportModel>> fetchCachedReports() async {
    final cachedReports = await _readLocalCache();
    final deletedIds = await _readDeletedIds();
    return _mergeRemoteAndLocal(
      const [],
      cachedReports,
      deletedIds: deletedIds,
    );
  }

  Future<List<ReportModel>> fetchReports({String query = ''}) async {
    final uri = _reportsUri();
    final stopwatch = Stopwatch()..start();

    http.Response response;
    try {
      response = await client.get(uri).timeout(const Duration(seconds: 15));
    } catch (_) {
      final cachedReports = await _readLocalCache();
      if (cachedReports.isNotEmpty) {
        return _filterByQuery(cachedReports, query);
      }
      rethrow;
    }
    stopwatch.stop();
    if (response.statusCode != 200) {
      // Catat hanya nama kejadian tetap, status HTTP, dan durasi operasi (P12)
      AppLogger.httpEvent(
        'ReportRepository',
        eventName: 'ReportFetchFailed',
        statusCode: response.statusCode,
        durationMs: stopwatch.elapsedMilliseconds,
      );
      final cachedReports = await _readLocalCache();
      if (cachedReports.isNotEmpty) {
        return _filterByQuery(cachedReports, query);
      }
      throw Exception('Gagal memuat laporan (HTTP ${response.statusCode})');
    }
    AppLogger.httpEvent(
      'ReportRepository',
      eventName: 'ReportFetchSuccess',
      statusCode: response.statusCode,
      durationMs: stopwatch.elapsedMilliseconds,
    );

    try {
      final List<dynamic> decoded = jsonDecode(response.body) as List<dynamic>;
      final remoteReports = decoded
          .map((item) => ReportModel.fromJson(item as Map<String, dynamic>))
          .toList();

      // Gabungkan data backend dengan cache lokal & saring ID yang sudah dihapus (Issue #8 & P13 Bug #1)
      final cachedReports = await _readLocalCache();
      final deletedIds = await _readDeletedIds();
      final mergedReports = _mergeRemoteAndLocal(
        remoteReports,
        cachedReports,
        deletedIds: deletedIds,
      );
      await _writeLocalCache(mergedReports);

      AppLogger.info(
        'ReportRepository',
        'Berhasil memuat ${mergedReports.length} laporan',
      );
      return _filterByQuery(mergedReports, query);
    } on FormatException catch (e, stackTrace) {
      AppLogger.error(
        'ReportRepository',
        'FormatException saat mem-parsing JSON laporan',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    } catch (e, stackTrace) {
      AppLogger.error(
        'ReportRepository',
        'Kesalahan saat memproses data laporan',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<bool> submitReport(ReportModel report) async {
    AppLogger.info(
      'ReportRepository',
      'submitReport dipanggil: ${report.title}',
    );
    try {
      final response = await client
          .post(
            _reportsUri(),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(report.toJson()),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 413) {
          throw Exception(
            'Ukuran foto atau data laporan terlalu besar untuk server (HTTP 413). Coba pilih foto lain atau kirim tanpa foto.',
          );
        }
        final responseDetail = response.body.trim();
        final detail = responseDetail.isEmpty
            ? ''
            : ': ${responseDetail.length > 160 ? '${responseDetail.substring(0, 160)}…' : responseDetail}';
        throw Exception(
          'Gagal menyimpan laporan (HTTP ${response.statusCode})$detail',
        );
      }
      if (response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> &&
            decoded.containsKey('id') &&
            decoded.containsKey('title')) {
          report = ReportModel.fromJson(decoded);
        }
      }
    } catch (_) {
      rethrow;
    }

    final deletedIds = await _readDeletedIds();
    if (deletedIds.remove(report.id)) {
      await _writeDeletedIds(deletedIds);
    }

    final current = await _readLocalCache();
    final targetFingerprint = _reportFingerprint(report);
    current.removeWhere(
      (item) =>
          item.id == report.id || _reportFingerprint(item) == targetFingerprint,
    );
    current.insert(0, report);
    await _writeLocalCache(current);
    return true;
  }

  Future<bool> updateReport(ReportModel updatedReport) async {
    AppLogger.info(
      'ReportRepository',
      'updateReport dipanggil (id: ${updatedReport.id})',
    );
    try {
      final response = await client
          .put(
            _reportDetailUri(updatedReport.id),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(updatedReport.toJson()),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'Gagal memperbarui laporan (HTTP ${response.statusCode})',
        );
      }
    } catch (_) {
      rethrow;
    }

    final current = await _readLocalCache();
    final index = current.indexWhere((report) => report.id == updatedReport.id);
    if (index != -1) {
      current[index] = updatedReport;
    } else {
      current.insert(0, updatedReport);
    }
    await _writeLocalCache(current);
    return true;
  }

  Future<bool> deleteReport(String id) async {
    AppLogger.info('ReportRepository', 'deleteReport dipanggil (id: $id)');
    try {
      final response = await client
          .delete(_reportDetailUri(id))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'Gagal menghapus laporan (HTTP ${response.statusCode})',
        );
      }
    } catch (_) {
      rethrow;
    }

    final deletedIds = await _readDeletedIds();
    deletedIds.add(id);
    await _writeDeletedIds(deletedIds);

    final current = await _readLocalCache();
    current.removeWhere((report) => report.id == id);
    await _writeLocalCache(current);
    return true;
  }

  Future<bool> restoreReport(ReportModel report) async {
    AppLogger.info(
      'ReportRepository',
      'restoreReport dipanggil (id: ${report.id})',
    );
    return submitReport(report);
  }

  Uri _reportsUri() => Uri.parse('$baseUrl/reports');
  Uri _reportDetailUri(String id) => Uri.parse('$baseUrl/reports/$id');

  // Pencarian case-insensitive dan menormalkan spasi berlebih pada title, category, dan location (Issue #4)
  List<ReportModel> _filterByQuery(List<ReportModel> reports, String query) {
    final normalizedQuery = _normalizeSearchText(query);
    if (normalizedQuery.isEmpty) return reports;

    return reports.where((item) {
      final searchable = _normalizeSearchText(
        '${item.title} ${item.category} ${item.location} ${item.description}',
      );
      return searchable.contains(normalizedQuery);
    }).toList();
  }

  String _normalizeSearchText(String input) {
    return input.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  List<ReportModel> _mergeRemoteAndLocal(
    List<ReportModel> remote,
    List<ReportModel> local, {
    Set<String> deletedIds = const {},
  }) {
    final byId = <String, ReportModel>{
      for (final item in remote)
        if (!deletedIds.contains(item.id)) item.id: item,
    };
    final seenFingerprints = <String>{
      for (final item in byId.values) _reportFingerprint(item),
    };
    for (final localItem in local) {
      if (deletedIds.contains(localItem.id)) continue;
      if (byId.containsKey(localItem.id)) {
        byId[localItem.id] = localItem;
      } else {
        final fp = _reportFingerprint(localItem);
        if (!seenFingerprints.contains(fp)) {
          byId[localItem.id] = localItem;
          seenFingerprints.add(fp);
        }
      }
    }
    return byId.values.toList();
  }

  String _reportFingerprint(ReportModel item) {
    return '${item.title.trim().toLowerCase()}|'
        '${item.category.trim().toLowerCase()}|'
        '${item.location.trim().toLowerCase()}|'
        '${item.type.trim().toUpperCase()}|'
        '${item.description.trim().toLowerCase()}|'
        '${item.reporterName.trim().toLowerCase()}';
  }

  Future<List<ReportModel>> _readLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheStorageKey);
      if (raw == null || raw.isEmpty) return [];
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => ReportModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeLocalCache(List<ReportModel> reports) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(reports.map((e) => e.toJson()).toList());
      await prefs.setString(_cacheStorageKey, encoded);
    } catch (_) {
      // Abaikan jika binding SharedPreferences tidak tersedia di lingkungan test tertentu
    }
  }

  Future<Set<String>> _readDeletedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_deletedIdsStorageKey);
      return list != null ? list.toSet() : <String>{};
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> _writeDeletedIds(Set<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_deletedIdsStorageKey, ids.toList());
    } catch (_) {
      // Abaikan jika binding SharedPreferences tidak tersedia di lingkungan test tertentu
    }
  }

  // Helper seed data jika diperlukan saat inisialisasi offline
  static List<ReportModel> get seedReports => _defaultSeedData();
}
