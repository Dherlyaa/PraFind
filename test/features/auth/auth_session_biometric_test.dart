import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pradita_find_mobile/features/auth/data/auth_session_service.dart';
import 'package:pradita_find_mobile/features/auth/presentation/pages/login_page.dart';
import 'package:pradita_find_mobile/features/reports/presentation/pages/report_list_page.dart';

typedef JsonObject = Map<String, dynamic>;

http.Client _createInMemoryUsersApiClient([
  List<JsonObject>? initialUsers,
]) {
  final db = List<JsonObject>.from(initialUsers ?? []);
  return MockClient((request) async {
    if (request.method == 'GET') {
      return http.Response(jsonEncode(db), 200);
    }
    if (request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final created = <String, dynamic>{
        'id': (db.length + 1).toString(),
        'name': body['name'],
        'email': body['email'],
        'password': body['password'],
        'createdAt': body['createdAt'] ?? DateTime.now().toIso8601String(),
      };
      db.add(created);
      return http.Response(jsonEncode(created), 201);
    }
    return http.Response('Not found', 404);
  });
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AuthSessionService - Validasi Database User, Registrasi Wajib, Auto-Login 15 Menit, & Fingerprint', () {
    test('Menolak login jika email belum terdaftar di database dan mewajibkan daftar lebih dulu', () async {
      final mockClient = _createInMemoryUsersApiClient();
      final service = AuthSessionService(client: mockClient);

      // 1. Tolak email non-Pradita
      final nonPradita = await service.loginWithEmailPassword(
        email: 'mahasiswa@gmail.com',
        password: 'password123',
      );
      expect(nonPradita.status, AuthValidationStatus.invalidInput);

      // 2. Tolak email Pradita yang belum ada di database
      final notRegistered = await service.loginWithEmailPassword(
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
      );
      expect(notRegistered.status, AuthValidationStatus.userNotFoundInDatabase);
      expect(await service.hasValidSession(), isFalse);

      // 3. Daftar dan simpan ke database
      final reg = await service.registerUser(
        fullName: 'Dherlya Putri',
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
      );
      expect(reg.status, AuthValidationStatus.success);

      // 4. Tolak jika password tidak cocok dengan database
      final wrongPass = await service.loginWithEmailPassword(
        email: 'dherlya@student.pradita.ac.id',
        password: 'salahpassword',
      );
      expect(wrongPass.status, AuthValidationStatus.wrongPassword);

      // 5. Berhasil masuk jika email & password tervalidasi di database
      final validLogin = await service.loginWithEmailPassword(
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
      );
      expect(validLogin.isSuccess, isTrue);
      expect(await service.hasValidSession(), isTrue);
    });

    test('Auto-login default 15 menit aktif sebelum batas waktu dan kedaluwarsa setelah 15 menit', () async {
      final mockClient = _createInMemoryUsersApiClient();
      final service = AuthSessionService(client: mockClient);
      final loginTime = DateTime(2026, 12, 8, 17, 0);

      await service.registerUser(
        fullName: 'Dherlya Putri',
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
      );
      await service.loginWithEmailPassword(
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
        now: loginTime,
      );

      // Menit ke-14: masih valid
      expect(
        await service.hasValidSession(now: DateTime(2026, 12, 8, 17, 14)),
        isTrue,
      );

      // Menit ke-16: kedaluwarsa, tetapi fingerprint tetap terdaftar
      expect(
        await service.hasValidSession(now: DateTime(2026, 12, 8, 17, 16)),
        isFalse,
      );
      expect(
        await service.getEnrolledFingerprintEmail(),
        'dherlya@student.pradita.ac.id',
      );
    });

    test('Login cepat dengan Fingerprint memvalidasi ulang ke database setelah logout', () async {
      final mockClient = _createInMemoryUsersApiClient();
      final service = AuthSessionService(
        client: mockClient,
        customBiometricVerifier: () async => true,
      );

      await service.registerUser(
        fullName: 'Dherlya Putri',
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
      );
      await service.loginWithEmailPassword(
        email: 'dherlya@student.pradita.ac.id',
        password: 'password123',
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

  group('LoginPage Widget Flow - Cek Database -> Daftar Wajib -> Login Validasi DB', () {
    testWidgets('Email belum terdaftar wajib daftar ke database dulu, lalu login masuk & fingerprint aktif setelah logout', (tester) async {
      final mockClient = _createInMemoryUsersApiClient();
      final service = AuthSessionService(
        client: mockClient,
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

      // Logo Pradita Find tampil & tombol fingerprint belum ada
      expect(find.byKey(const Key('pradita_find_logo')), findsOneWidget);
      expect(find.byKey(const Key('fingerprint_login_button')), findsNothing);

      // Coba login dengan email Pradita yang belum terdaftar di database
      await tester.enterText(
        find.byKey(const Key('email_input')),
        'dherlya@student.pradita.ac.id',
      );
      await tester.enterText(
        find.byKey(const Key('password_input')),
        'rahasia123',
      );
      final loginBtn = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      await tester.pumpAndSettle();

      // Muncul pesan wajib daftar & tombol Daftar Akun Sekarang
      expect(find.textContaining('belum terdaftar di database'), findsOneWidget);
      final goRegisterBtn = find.byKey(const Key('go_to_register_button'));
      expect(goRegisterBtn, findsOneWidget);
      await tester.ensureVisible(goRegisterBtn);
      await tester.tap(goRegisterBtn);
      await tester.pumpAndSettle();

      // Isi form registrasi dan simpan ke database
      await tester.enterText(
        find.byKey(const Key('register_name_input')),
        'Dherlya Putri',
      );
      await tester.enterText(
        find.byKey(const Key('password_input')),
        'rahasia123',
      );
      await tester.enterText(
        find.byKey(const Key('register_confirm_password_input')),
        'rahasia123',
      );
      final registerSubmitBtn = find.byKey(const Key('register_submit_button'));
      await tester.ensureVisible(registerSubmitBtn);
      await tester.tap(registerSubmitBtn);
      await tester.pumpAndSettle();

      // Kembali ke halaman login dengan notifikasi sukses simpan database
      expect(find.byKey(const Key('auth_success_banner')), findsOneWidget);

      // Login ulang dengan kredensial yang baru disimpan di database
      await tester.enterText(
        find.byKey(const Key('password_input')),
        'rahasia123',
      );
      final loginBtnAfterReg = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(loginBtnAfterReg);
      await tester.tap(loginBtnAfterReg);
      await tester.pumpAndSettle();

      // Tervalidasi di database -> masuk ke ReportListPage
      expect(find.byType(ReportListPage), findsOneWidget);

      // Simulasi logout lalu login cepat pakai Fingerprint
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
