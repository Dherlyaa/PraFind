import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pradita_find_mobile/core/security/log_sanitizer.dart';
import 'package:pradita_find_mobile/features/reports/data/report_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('P12 Security - LogSanitizer & HTTP Logging', () {
    test('Menyamarkan koordinat GPS presisi dari pesan log', () {
      const raw = 'Lokasi GPS berhasil didapatkan: -6.256712, 106.618409';
      final sanitized = LogSanitizer.sanitizeMessage(raw);

      expect(sanitized, isNot(contains('-6.256712')));
      expect(sanitized, isNot(contains('106.618409')));
      expect(sanitized, contains('[REDACTED_COORDINATES]'));
    });

    test('Menyamarkan URI penuh, email, nomor HP, dan token sesi', () {
      const raw =
          'Request ke https://mockapi.io/reports oleh user@pradita.ac.id (081234567890) Bearer secretToken123';
      final sanitized = LogSanitizer.sanitizeMessage(raw);

      expect(sanitized, isNot(contains('https://mockapi.io/reports')));
      expect(sanitized, isNot(contains('user@pradita.ac.id')));
      expect(sanitized, isNot(contains('081234567890')));
      expect(sanitized, isNot(contains('secretToken123')));
      expect(sanitized, contains('[REDACTED_URI]'));
      expect(sanitized, contains('[REDACTED_EMAIL]'));
      expect(sanitized, contains('[REDACTED_PHONE]'));
      expect(sanitized, contains('[REDACTED_TOKEN]'));
    });

    test('Memformat log HTTP hanya dengan nama kejadian, status, dan durasi',
        () {
      final formatted = LogSanitizer.formatHttpEvent(
        eventName: 'ReportUploadFailed',
        statusCode: 503,
        durationMs: 1200,
      );

      expect(formatted, 'ReportUploadFailed StatusCode=503 Duration=1200ms');
    });

    test(
        'Alur normal fetchReports (HTTP 200) & gagal (HTTP 503) tetap berjalan aman',
        () async {
      final successClient = MockClient((_) async => http.Response(
            jsonEncode([
              {
                'id': '101',
                'title': 'Dompet Hitam',
                'category': 'Dokumen',
                'location': 'Kantin',
                'description': 'Dompet kulit hitam',
                'type': 'LOST',
                'status': 'ACTIVE',
                'ownerId': 'user_pradita_01',
                'reporterName': 'Andi',
                'contact': '081234567890',
                'createdAt': '2026-12-04T03:00:00.000',
              }
            ]),
            200,
          ));

      final repoOk = ReportRepository(client: successClient);
      final list = await repoOk.fetchReports(query: 'Dompet');
      expect(list.length, 1);
      expect(list.first.title, 'Dompet Hitam');

      final failClient =
          MockClient((_) async => http.Response('Service Unavailable', 503));
      final repoFail = ReportRepository(client: failClient);
      final cachedAfterServerError = await repoFail.fetchReports();
      expect(cachedAfterServerError, hasLength(1));
      expect(cachedAfterServerError.first.title, 'Dompet Hitam');
    });
  });
}
