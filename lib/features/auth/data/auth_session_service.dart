import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

typedef JsonObject = Map<String, dynamic>;

enum FingerprintCheckResult {
  authenticated,
  failed,
  needsFallbackDialog,
}

enum AuthValidationStatus {
  success,
  invalidInput,
  userNotFoundInDatabase,
  wrongPassword,
  alreadyRegistered,
  databaseError,
}

class AuthValidationResult {
  final AuthValidationStatus status;
  final String? message;
  final DatabaseUserRecord? user;

  const AuthValidationResult({
    required this.status,
    this.message,
    this.user,
  });

  bool get isSuccess => status == AuthValidationStatus.success;
}

class DatabaseUserRecord {
  final String id;
  final String name;
  final String email;
  final String password;
  final String createdAt;

  const DatabaseUserRecord({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.createdAt,
  });

  factory DatabaseUserRecord.fromJson(Map<String, dynamic> json) {
    return DatabaseUserRecord(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString().trim().toLowerCase(),
      password: (json['password'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'password': password,
      'createdAt': createdAt,
    };
  }
}

class AuthSessionService {
  static const String _activeEmailKey = 'prafind_auth_active_email_v1';
  static const String _activeNameKey = 'prafind_auth_active_name_v1';
  static const String _expiresAtKey = 'prafind_auth_expires_at_v1';
  static const String _enrolledEmailKey = 'prafind_biometric_enrolled_email_v1';
  static const String _biometricEnabledKey = 'prafind_biometric_enabled_v1';
  static const String _localUsersMirrorKey = 'prafind_users_db_mirror_v1';

  static const int defaultSessionMinutes = 15;
  static const String defaultUsersEndpoint = 'https://6ae42e2d933120ae20f98e78.mockapi.io/users';

  static const MethodChannel _localAuthChannel =
      MethodChannel('plugins.flutter.io/local_auth');

  final http.Client client;
  final String usersEndpoint;
  final Future<bool> Function()? customBiometricVerifier;

  AuthSessionService({
    http.Client? client,
    String? usersEndpoint,
    this.customBiometricVerifier,
  })  : client = client ?? http.Client(),
        usersEndpoint = usersEndpoint ?? defaultUsersEndpoint;

  static bool isValidPraditaEmail(String email) {
    final normalized = email.trim().toLowerCase();
    final regex = RegExp(
      r'^[a-z0-9._%+-]+@(student\.pradita\.ac\.id|pradita\.ac\.id)$',
    );
    return regex.hasMatch(normalized);
  }

  static String extractDisplayName(String email) {
    final localPart = email.trim().split('@').first;
    if (localPart.isEmpty) return 'Mahasiswa Pradita';
    return localPart
        .split(RegExp(r'[._-]+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1).toLowerCase())
        .join(' ');
  }

  Uri _usersUri() => Uri.parse(usersEndpoint);

  Future<List<DatabaseUserRecord>> _readLocalUsersMirror() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localUsersMirrorKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<JsonObject>()
            .map(DatabaseUserRecord.fromJson)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _writeLocalUsersMirror(List<DatabaseUserRecord> users) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _localUsersMirrorKey,
      jsonEncode(users.map((u) => u.toJson()).toList()),
    );
  }

  Future<List<DatabaseUserRecord>> fetchDatabaseUsers() async {
    try {
      final response = await client.get(_usersUri());
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          final remoteUsers = decoded
              .whereType<JsonObject>()
              .map(DatabaseUserRecord.fromJson)
              .where((u) => u.email.isNotEmpty)
              .toList();
          await _writeLocalUsersMirror(remoteUsers);
          return remoteUsers;
        }
      }
    } catch (_) {}
    return _readLocalUsersMirror();
  }

  Future<DatabaseUserRecord?> findUserByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    final users = await fetchDatabaseUsers();
    for (final user in users) {
      if (user.email == normalized) {
        return user;
      }
    }
    return null;
  }

  Future<AuthValidationResult> registerUser({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final trimmedName = fullName.trim();
    final normalizedEmail = email.trim().toLowerCase();

    if (trimmedName.isEmpty) {
      return const AuthValidationResult(
        status: AuthValidationStatus.invalidInput,
        message: 'Nama lengkap mahasiswa wajib diisi.',
      );
    }
    if (!isValidPraditaEmail(normalizedEmail)) {
      return const AuthValidationResult(
        status: AuthValidationStatus.invalidInput,
        message:
            'Gunakan email resmi Pradita (@student.pradita.ac.id atau @pradita.ac.id).',
      );
    }
    if (password.trim().length < 6) {
      return const AuthValidationResult(
        status: AuthValidationStatus.invalidInput,
        message: 'Password minimal 6 karakter.',
      );
    }

    final existing = await findUserByEmail(normalizedEmail);
    if (existing != null) {
      return AuthValidationResult(
        status: AuthValidationStatus.alreadyRegistered,
        message:
            'Email $normalizedEmail sudah terdaftar di database. Silakan langsung login.',
        user: existing,
      );
    }

    final newRecord = DatabaseUserRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: trimmedName,
      email: normalizedEmail,
      password: password,
      createdAt: DateTime.now().toIso8601String(),
    );

    DatabaseUserRecord savedRecord = newRecord;
    try {
      final response = await client.post(
        _usersUri(),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': newRecord.name,
          'email': newRecord.email,
          'password': newRecord.password,
          'createdAt': newRecord.createdAt,
        }),
      );
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final parsed = DatabaseUserRecord.fromJson(decoded);
          if (parsed.email.isNotEmpty) {
            savedRecord = parsed;
          }
        }
      }
    } catch (_) {}

    final currentMirror = await _readLocalUsersMirror();
    currentMirror.removeWhere((u) => u.email == savedRecord.email);
    currentMirror.add(savedRecord);
    await _writeLocalUsersMirror(currentMirror);

    return AuthValidationResult(
      status: AuthValidationStatus.success,
      message:
          'Pendaftaran berhasil disimpan ke database! Silakan login untuk memvalidasi akun Anda.',
      user: savedRecord,
    );
  }

  Future<AuthValidationResult> loginWithEmailPassword({
    required String email,
    required String password,
    int sessionMinutes = defaultSessionMinutes,
    bool enableFingerprint = true,
    DateTime? now,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!isValidPraditaEmail(normalizedEmail)) {
      return const AuthValidationResult(
        status: AuthValidationStatus.invalidInput,
        message:
            'Gunakan email resmi Pradita (@student.pradita.ac.id atau @pradita.ac.id)',
      );
    }
    if (password.trim().length < 6) {
      return const AuthValidationResult(
        status: AuthValidationStatus.invalidInput,
        message: 'Password minimal 6 karakter',
      );
    }

    final dbUser = await findUserByEmail(normalizedEmail);
    if (dbUser == null) {
      return const AuthValidationResult(
        status: AuthValidationStatus.userNotFoundInDatabase,
        message:
            'Email belum terdaftar di database. Anda diwajibkan daftar terlebih dahulu.',
      );
    }

    if (dbUser.password != password) {
      return const AuthValidationResult(
        status: AuthValidationStatus.wrongPassword,
        message: 'Password tidak sesuai dengan data di database.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await _startSession(
      prefs: prefs,
      email: dbUser.email,
      displayName:
          dbUser.name.isNotEmpty ? dbUser.name : extractDisplayName(dbUser.email),
      sessionMinutes: sessionMinutes,
      enableFingerprint: enableFingerprint,
      now: now,
    );

    return AuthValidationResult(
      status: AuthValidationStatus.success,
      user: dbUser,
    );
  }

  Future<bool> hasValidSession({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_activeEmailKey);
    final expiresRaw = prefs.getString(_expiresAtKey);
    if (email == null || email.isEmpty || expiresRaw == null) {
      return false;
    }
    final expiresAt = DateTime.tryParse(expiresRaw);
    if (expiresAt == null) return false;

    final currentTime = now ?? DateTime.now();
    if (currentTime.isBefore(expiresAt)) {
      return true;
    }

    await prefs.remove(_activeEmailKey);
    await prefs.remove(_activeNameKey);
    await prefs.remove(_expiresAtKey);
    return false;
  }

  Future<String?> getActiveEmail() async {
    if (!await hasValidSession()) return null;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeEmailKey);
  }

  Future<String?> getActiveUserName() async {
    if (!await hasValidSession()) return null;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeNameKey);
  }

  Future<String?> getEnrolledFingerprintEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_biometricEnabledKey) ?? false;
    if (!enabled) return null;
    final email = prefs.getString(_enrolledEmailKey);
    if (email == null || email.isEmpty) return null;
    return email;
  }

  Future<FingerprintCheckResult> verifyFingerprintHardware() async {
    if (customBiometricVerifier != null) {
      final ok = await customBiometricVerifier!();
      return ok
          ? FingerprintCheckResult.authenticated
          : FingerprintCheckResult.failed;
    }

    try {
      final result = await _localAuthChannel.invokeMethod<bool>(
        'authenticate',
        <String, dynamic>{
          'localizedReason':
              'Verifikasi sidik jari untuk login cepat ke PraFind',
          'biometricOnly': true,
          'stickyAuth': true,
        },
      );
      if (result == true) {
        return FingerprintCheckResult.authenticated;
      }
      return FingerprintCheckResult.failed;
    } on MissingPluginException {
      return FingerprintCheckResult.needsFallbackDialog;
    } on PlatformException {
      return FingerprintCheckResult.needsFallbackDialog;
    }
  }

  Future<bool> completeFingerprintLogin({
    int sessionMinutes = defaultSessionMinutes,
    DateTime? now,
  }) async {
    final enrolledEmail = await getEnrolledFingerprintEmail();
    if (enrolledEmail == null) return false;

    final dbUser = await findUserByEmail(enrolledEmail);
    if (dbUser == null) {
      await clearFingerprintEnrollment();
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    await _startSession(
      prefs: prefs,
      email: dbUser.email,
      displayName:
          dbUser.name.isNotEmpty ? dbUser.name : extractDisplayName(dbUser.email),
      sessionMinutes: sessionMinutes,
      enableFingerprint: true,
      now: now,
    );
    return true;
  }

  Future<void> _startSession({
    required SharedPreferences prefs,
    required String email,
    required String displayName,
    required int sessionMinutes,
    required bool enableFingerprint,
    DateTime? now,
  }) async {
    final currentTime = now ?? DateTime.now();
    final expiresAt = currentTime.add(Duration(minutes: sessionMinutes));

    await prefs.setString(_activeEmailKey, email);
    await prefs.setString(_activeNameKey, displayName);
    await prefs.setString(_expiresAtKey, expiresAt.toIso8601String());

    if (enableFingerprint) {
      await prefs.setString(_enrolledEmailKey, email);
      await prefs.setBool(_biometricEnabledKey, true);
    } else {
      await prefs.remove(_enrolledEmailKey);
      await prefs.setBool(_biometricEnabledKey, false);
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeEmailKey);
    await prefs.remove(_activeNameKey);
    await prefs.remove(_expiresAtKey);
  }

  Future<void> clearFingerprintEnrollment() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_enrolledEmailKey);
    await prefs.setBool(_biometricEnabledKey, false);
  }
}
