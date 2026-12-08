import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pradita_find_mobile/features/auth/data/auth_session_service.dart';
import 'package:pradita_find_mobile/features/auth/presentation/pages/login_page.dart';
import 'package:pradita_find_mobile/features/reports/presentation/pages/report_list_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AuthSessionService - Email Pradita, Auto-Login TTL, & Fingerprint', () {
    test('Menolak email non-Pradita dan menerima domain @student.pradita.ac.id / @pradita.ac.id', () async {
      final service = AuthSessionService();

      final invalidErr = await service.loginWithEmailPassword(
        email: 'mahasiswa@gmail.com',
        password: 'password123',
      );
      expect(invalidErr, isNotNull);
      expect(await service.hasValidSession(), isFalse);

      final validStudentErr = await service.loginWithEmailPassword(
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
        sessionMinutes: 15,
      );
      expect(validStudentErr, isNull);
      expect(await service.hasValidSession(), isTrue);
      expect(
        await service.getEnrolledFingerprintEmail(),
        'dherlya@student.pradita.ac.id',
      );
    });

    test('Auto-login tetap aktif selama durasi menit belum habis dan kedaluwarsa setelah melewati batas', () async {
      final service = AuthSessionService();
      final loginTime = DateTime(2026, 12, 8, 16, 0);

      await service.loginWithEmailPassword(
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
        sessionMinutes: 10,
        now: loginTime,
      );

      // Menit ke-9: sesi masih aktif
      expect(
        await service.hasValidSession(now: DateTime(2026, 12, 8, 16, 9)),
        isTrue,
      );

      // Menit ke-11: sesi kedaluwarsa, tetapi fingerprint tetap terdaftar
      expect(
        await service.hasValidSession(now: DateTime(2026, 12, 8, 16, 11)),
        isFalse,
      );
      expect(
        await service.getEnrolledFingerprintEmail(),
        'dherlya@student.pradita.ac.id',
      );
    });

    test('Login cepat dengan Fingerprint memperbarui sesi setelah logout', () async {
      final service = AuthSessionService(
        customBiometricVerifier: () async => true,
      );

      await service.loginWithEmailPassword(
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
        sessionMinutes: 15,
      );
      await service.logout();
      expect(await service.hasValidSession(), isFalse);

      final verify = await service.verifyFingerprintHardware();
      expect(verify, FingerprintCheckResult.authenticated);

      final ok = await service.completeFingerprintLogin();
      expect(ok, isTrue);
      expect(await service.hasValidSession(), isTrue);
    });
  });

  group('LoginPage Widget Flow', () {
    testWidgets('Login pertama dengan Email Pradita & Password lalu logout menampilkan tombol Fingerprint', (tester) async {
      final service = AuthSessionService(
        customBiometricVerifier: () async => true,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            key: UniqueKey(),
            home: LoginPage(sessionService: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Logo Pradita Find tampil, dropdown durasi tidak ditampilkan (default 15 menit), & tombol fingerprint belum muncul
      expect(find.byKey(const Key('pradita_find_logo')), findsOneWidget);
      expect(find.byKey(const Key('session_duration_dropdown')), findsNothing);
      expect(find.byKey(const Key('fingerprint_login_button')), findsNothing);

      // Coba email non-Pradita -> muncul pesan validasi
      await tester.enterText(
        find.byKey(const Key('email_input')),
        'budi@gmail.com',
      );
      await tester.enterText(
        find.byKey(const Key('password_input')),
        'rahasia123',
      );
      final submitBtn = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Gunakan email resmi Pradita'), findsOneWidget);

      // Isi email Pradita yang valid & login
      await tester.enterText(
        find.byKey(const Key('email_input')),
        'dherlya@student.pradita.ac.id',
      );
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.byType(ReportListPage), findsOneWidget);

      // Simulasi buka ulang LoginPage saat auto-login aktif -> langsung masuk ReportListPage
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            key: UniqueKey(),
            home: LoginPage(sessionService: service),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReportListPage), findsOneWidget);

      // Logout lalu login cepat pakai Fingerprint
      await service.logout();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            key: UniqueKey(),
            home: LoginPage(sessionService: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fpButton = find.byKey(const Key('fingerprint_login_button'));
      expect(fpButton, findsOneWidget);
      await tester.ensureVisible(fpButton);
      await tester.tap(fpButton);
      await tester.pumpAndSettle();

      expect(find.byType(ReportListPage), findsOneWidget);
    });
  });
}
