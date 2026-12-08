import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pradita_find_mobile/features/auth/domain/auth_session.dart';
import 'package:pradita_find_mobile/features/auth/presentation/pages/login_page.dart';
import 'package:pradita_find_mobile/features/reports/data/report_repository.dart';
import 'package:pradita_find_mobile/features/reports/domain/report_model.dart';
import 'package:pradita_find_mobile/features/reports/presentation/pages/report_detail_page.dart';
import 'package:pradita_find_mobile/features/reports/presentation/pages/report_list_page.dart';
import 'package:pradita_find_mobile/features/reports/presentation/providers/report_list_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthSession.resetToDefault();
  });

  group('P13 Project Review - Bug Fixes', () {
    test('Bug #1 Fix: Laporan yang dihapus tidak muncul kembali saat fetchReports berikutnya',
        () async {
      final serverData = [
        {
          'id': '1',
          'title': 'KTM Mahasiswa',
          'category': 'Dokumen',
          'location': 'Perpustakaan',
          'description': 'KTM atas nama Budi',
          'type': 'FOUND',
          'status': 'ACTIVE',
          'ownerId': 'user_pradita_01',
          'reporterName': 'Budi',
          'contact': '081234567890',
          'createdAt': '2026-12-07T10:00:00.000',
        },
        {
          'id': '2',
          'title': 'Charger MacBook',
          'category': 'Elektronik',
          'location': 'A301',
          'description': 'Charger putih',
          'type': 'LOST',
          'status': 'ACTIVE',
          'ownerId': 'user_pradita_02',
          'reporterName': 'Siti',
          'contact': '081298765432',
          'createdAt': '2026-12-07T11:00:00.000',
        },
      ];

      final client = MockClient((request) async {
        if (request.method == 'DELETE') {
          return http.Response('Server Error', 500);
        }
        return http.Response(jsonEncode(serverData), 200);
      });

      final repo = ReportRepository(client: client);
      final initial = await repo.fetchReports();
      expect(initial.length, 2);

      await repo.deleteReport('1');
      final afterDelete = await repo.fetchReports();
      expect(afterDelete.length, 1);
      expect(afterDelete.first.id, '2');
    });

    testWidgets(
        'Bug #2 Fix: Menampilkan pesan pencarian nihil & tombol reset saat query tidak cocok',
        (tester) async {
      final client = MockClient((_) async => http.Response(
            jsonEncode([
              {
                'id': '1',
                'title': 'KTM Mahasiswa',
                'category': 'Dokumen',
                'location': 'Perpustakaan',
                'description': 'KTM',
                'type': 'FOUND',
                'status': 'ACTIVE',
                'ownerId': 'user_pradita_01',
                'reporterName': 'Budi',
                'contact': '081234567890',
                'createdAt': '2026-12-07T10:00:00.000',
              }
            ]),
            200,
          ));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [httpClientProvider.overrideWithValue(client)],
          child: const MaterialApp(home: ReportListPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byKey(const Key('search_input')), 'BarangTidakAdaXYZ');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(
        find.text('Tidak ada laporan yang cocok dengan pencarian atau filter.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('reset_filter_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('reset_filter_button')));
      await tester.pumpAndSettle();
      expect(find.text('KTM Mahasiswa'), findsOneWidget);
    });

    test('Bug #3 Fix: buildContactUri menormalkan nomor awalan 8xxx ke kode negara 62', () {
      final uri = ReportDetailPage.buildContactUri('81234567890');
      expect(uri.toString(), 'https://wa.me/6281234567890');
    });
  });


    test('Bug #4 Fix: Laporan baru tidak muncul ganda saat server menetapkan ID berbeda', () async {
      final client = MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'id': '99',
              'title': 'TWS',
              'category': 'Elektronik',
              'location': 'Kamar Mandi Gedung 3',
              'description': 'Hilang TWS putih',
              'type': 'LOST',
              'status': 'ACTIVE',
              'ownerId': 'user_pradita_01',
              'reporterName': 'Dherlya',
              'contact': '081234567890',
              'createdAt': '2026-12-07T10:00:00.000',
            }),
            201,
          );
        }
        return http.Response(
          jsonEncode([
            {
              'id': '99',
              'title': 'TWS',
              'category': 'Elektronik',
              'location': 'Kamar Mandi Gedung 3',
              'description': 'Hilang TWS putih',
              'type': 'LOST',
              'status': 'ACTIVE',
              'ownerId': 'user_pradita_01',
              'reporterName': 'Dherlya',
              'contact': '081234567890',
              'createdAt': '2026-12-07T10:00:00.000',
            }
          ]),
          200,
        );
      });

      final repo = ReportRepository(client: client);
      final clientDraft = ReportModel(
        id: '1733640000000',
        title: 'TWS',
        category: 'Elektronik',
        location: 'Kamar Mandi Gedung 3',
        description: 'Hilang TWS putih',
        type: 'LOST',
        status: 'ACTIVE',
        ownerId: 'user_pradita_01',
        reporterName: 'Dherlya',
        contact: '081234567890',
        createdAt: DateTime(2026, 12, 7, 10, 0),
      );

      await repo.submitReport(clientDraft);
      final reports = await repo.fetchReports();

      expect(reports.length, 1);
      expect(reports.first.id, '99');
    });

  group('P13 Project Review - Small Features', () {
    testWidgets('Small Feature #1: Filter cepat LOST dan FOUND menyaring daftar laporan',
        (tester) async {
      final client = MockClient((_) async => http.Response(
            jsonEncode([
              {
                'id': '1',
                'title': 'KTM Mahasiswa',
                'category': 'Dokumen',
                'location': 'Perpustakaan',
                'description': 'KTM',
                'type': 'FOUND',
                'status': 'ACTIVE',
                'ownerId': 'user_pradita_01',
                'reporterName': 'Budi',
                'contact': '081234567890',
                'createdAt': '2026-12-07T10:00:00.000',
              },
              {
                'id': '2',
                'title': 'Dompet Kulit',
                'category': 'Dokumen',
                'location': 'Kantin',
                'description': 'Dompet',
                'type': 'LOST',
                'status': 'ACTIVE',
                'ownerId': 'user_pradita_02',
                'reporterName': 'Siti',
                'contact': '081298765432',
                'createdAt': '2026-12-07T11:00:00.000',
              },
            ]),
            200,
          ));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [httpClientProvider.overrideWithValue(client)],
          child: const MaterialApp(home: ReportListPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('filter_type_lost')));
      await tester.pumpAndSettle();

      expect(find.text('Dompet Kulit'), findsOneWidget);
      expect(find.text('KTM Mahasiswa'), findsNothing);
    });

    testWidgets('Small Feature #2: Tombol Salin Kontak di ReportDetailPage menyalin ke clipboard',
        (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall methodCall) async {
          if (methodCall.method == 'Clipboard.setData') {
            copiedText = (methodCall.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );

      final report = ReportModel(
        id: '10',
        title: 'Kunci Motor',
        category: 'Kunci',
        location: 'Parkiran',
        description: 'Kunci Honda',
        type: 'FOUND',
        contact: '081234567890',
      );

      await tester.pumpWidget(
        MaterialApp(home: ReportDetailPage(report: report)),
      );
      await tester.pumpAndSettle();

      final copyButton = find.byKey(const Key('copy_contact_button'));
      await tester.ensureVisible(copyButton);
      await tester.pumpAndSettle();
      await tester.tap(copyButton);
      await tester.pumpAndSettle();

      expect(copiedText, '081234567890');
      expect(find.text('Kontak disalin: 081234567890'), findsOneWidget);
    });

    testWidgets('Small Feature #3: Tombol Logout di ReportListPage kembali ke LoginPage',
        (tester) async {
      final client = MockClient((_) async => http.Response('[]', 200));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [httpClientProvider.overrideWithValue(client)],
          child: const MaterialApp(home: ReportListPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
    });
  });
}
