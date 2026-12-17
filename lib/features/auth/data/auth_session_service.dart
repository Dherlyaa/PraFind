import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/security/password_hasher.dart';

typedef JsonObject = Map<String, dynamic>;

enum FingerprintCheckResult {
  authenticated,
  failed,
  needsFallbackDialog,
  biometricNotEnrolled,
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
  final String passwordHash;
  final String passwordSalt;
  final String legacyPassword;
  final String createdAt;

  const DatabaseUserRecord({
    required this.id,
    required this.name,
    required this.email,
    this.passwordHash = '',
    this.passwordSalt = '',
    this.legacyPassword = '',
    required this.createdAt,
  });

  factory DatabaseUserRecord.fromJson(Map<String, dynamic> json) {
    return DatabaseUserRecord(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString().trim().toLowerCase(),
      passwordHash: (json['passwordHash'] ?? '').toString(),
      passwordSalt: (json['passwordSalt'] ?? '').toString(),
      legacyPassword: (json['password'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      if (passwordHash.isNotEmpty) 'passwordHash': passwordHash,
      if (passwordSalt.isNotEmpty) 'passwordSalt': passwordSalt,
      'createdAt': createdAt,
    };
  }
}

class AuthSessionService {
  static const String _activeEmailKey = 'prafind_auth_active_email_v1';
  static const String _activeNameKey = 'prafind_auth_active_name_v1';
  static const String _activeUserIdKey = 'prafind_auth_active_user_id_v1';
  static const String _expiresAtKey = 'prafind_auth_expires_at_v1';
  static const String _enrolledEmailKey = 'prafind_biometric_enrolled_email_v1';
  static const String _biometricEnabledKey = 'prafind_biometric_enabled_v1';
  static const String _localUsersMirrorKey = 'prafind_users_db_mirror_v1';

  static const int defaultSessionMinutes = 15;
  static const Duration _requestTimeout = Duration(seconds: 15);
  static const String defaultUsersEndpoint =
      'https://6ae42e2d933120ae20f98e78.mockapi.io/users';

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
        final users = decoded
            .whereType<JsonObject>()
            .map(DatabaseUserRecord.fromJson)
            .toList();
        // Remove any legacy plaintext password from the local mirror.
        await prefs.setString(
          _localUsersMirrorKey,
          jsonEncode(users.map((user) => user.toJson()).toList()),
        );
        return users;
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
      final response = await client.get(_usersUri()).timeout(_requestTimeout);
      if (response.statusCode != 200) {
        throw Exception('Server pengguna merespons HTTP ${response.statusCode}.');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const FormatException('Format data pengguna dari server tidak valid.');
      }

      final localUsers = await _readLocalUsersMirror();
      final localByEmail = {for (final user in localUsers) user.email: user};
      final remoteUsers = decoded
          .whereType<JsonObject>()
          .map(DatabaseUserRecord.fromJson)
          .where((user) => user.email.isNotEmpty)
          .map((remote) {
        final local = localByEmail[remote.email];
        // Preserve local KDF data if a demo/mock endpoint omits fields
        // from its response. Never fall back to a plaintext password.
        if ((remote.passwordHash.isEmpty || remote.passwordSalt.isEmpty) &&
            local != null &&
            local.passwordHash.isNotEmpty &&
            local.passwordSalt.isNotEmpty) {
          return DatabaseUserRecord(
            id: remote.id.isNotEmpty ? remote.id : local.id,
            name: remote.name.isNotEmpty ? remote.name : local.name,
            email: remote.email,
            passwordHash: local.passwordHash,
            passwordSalt: local.passwordSalt,
            createdAt: remote.createdAt.isNotEmpty
                ? remote.createdAt
                : local.createdAt,
          );
        }
        return remote;
      }).toList();
      await _writeLocalUsersMirror(remoteUsers);
      return remoteUsers;
    } catch (_) {
      final cachedUsers = await _readLocalUsersMirror();
      if (cachedUsers.isNotEmpty) return cachedUsers;
      rethrow;
    }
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

    final salt = PasswordHasher.newSalt();
    final newRecord = DatabaseUserRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: trimmedName,
      email: normalizedEmail,
      passwordHash: await PasswordHasher.hash(password, salt),
      passwordSalt: salt,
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
          'passwordHash': newRecord.passwordHash,
          'passwordSalt': newRecord.passwordSalt,
          'createdAt': newRecord.createdAt,
        }),
      ).timeout(_requestTimeout);
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final parsed = DatabaseUserRecord.fromJson(decoded);
          if (parsed.email.isNotEmpty) {
            savedRecord = parsed.passwordHash.isNotEmpty &&
                    parsed.passwordSalt.isNotEmpty
                ? parsed
                : DatabaseUserRecord(
                    id: parsed.id.isNotEmpty ? parsed.id : newRecord.id,
                    name: parsed.name.isNotEmpty ? parsed.name : newRecord.name,
                    email: parsed.email,
                    passwordHash: newRecord.passwordHash,
                    passwordSalt: newRecord.passwordSalt,
                    createdAt: parsed.createdAt.isNotEmpty
                        ? parsed.createdAt
                        : newRecord.createdAt,
                  );
          }
        }
      } else {
        return const AuthValidationResult(
          status: AuthValidationStatus.databaseError,
          message:
              'Pendaftaran gagal disimpan ke server. Periksa koneksi lalu coba lagi.',
        );
      }
    } catch (_) {
      return const AuthValidationResult(
        status: AuthValidationStatus.databaseError,
        message:
            'Server pendaftaran tidak dapat dijangkau. Periksa koneksi lalu coba lagi.',
      );
    }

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
            'Email belum terdaftar di database atau ejaannya berbeda. Pastikan alamat tepat, termasuk titik. Jika belum pernah membuat akun PraFind, silakan daftar.',
      );
    }

    final hasModernHash =
        dbUser.passwordHash.isNotEmpty && dbUser.passwordSalt.isNotEmpty;
    final passwordMatches = hasModernHash
        ? await PasswordHasher.verify(
            password, dbUser.passwordSalt, dbUser.passwordHash)
        : dbUser.legacyPassword.isNotEmpty && dbUser.legacyPassword == password;
    if (!passwordMatches) {
      return const AuthValidationResult(
        status: AuthValidationStatus.wrongPassword,
        message: 'Password tidak sesuai dengan data di database.',
      );
    }

    // Upgrade legacy plaintext records after successful verification.
    var authenticatedUser = dbUser;
    if (!hasModernHash) {
      final salt = PasswordHasher.newSalt();
      authenticatedUser = DatabaseUserRecord(
        id: dbUser.id,
        name: dbUser.name,
        email: dbUser.email,
        passwordHash: await PasswordHasher.hash(password, salt),
        passwordSalt: salt,
        createdAt: dbUser.createdAt,
      );
      try {
        final response = await client.put(
          _userDetailUri(dbUser.id),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(authenticatedUser.toJson()),
        ).timeout(_requestTimeout);
        if (response.statusCode < 200 || response.statusCode >= 300) {
          return const AuthValidationResult(
            status: AuthValidationStatus.databaseError,
            message:
                'Akun lama perlu diperbarui ke format password yang lebih aman. Coba lagi.',
          );
        }
      } catch (_) {
        return const AuthValidationResult(
          status: AuthValidationStatus.databaseError,
          message:
              'Akun lama belum dapat diamankan karena server tidak tersedia.',
        );
      }
      final users = await _readLocalUsersMirror();
      users.removeWhere((u) => u.email == authenticatedUser.email);
      users.add(authenticatedUser);
      await _writeLocalUsersMirror(users);
    }

    final prefs = await SharedPreferences.getInstance();
    await _startSession(
      prefs: prefs,
      userId: authenticatedUser.id,
      email: authenticatedUser.email,
      displayName: authenticatedUser.name.isNotEmpty
          ? authenticatedUser.name
          : extractDisplayName(authenticatedUser.email),
      sessionMinutes: sessionMinutes,
      enableFingerprint: enableFingerprint,
      now: now,
    );

    return AuthValidationResult(
      status: AuthValidationStatus.success,
      user: authenticatedUser,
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
    await prefs.remove(_activeUserIdKey);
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

  Future<String?> getActiveUserId() async {
    if (!await hasValidSession()) return null;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeUserIdKey);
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

    final localAuth = LocalAuthentication();
    try {
      if (!await localAuth.isDeviceSupported() ||
          !await localAuth.canCheckBiometrics) {
        return FingerprintCheckResult.needsFallbackDialog;
      }

      final availableBiometrics = await localAuth.getAvailableBiometrics();
      // local_auth 3.x reports Android biometrics as weak/strong rather than
      // the older fingerprint enum. An empty list means no biometric is set up.
      if (availableBiometrics.isEmpty) {
        return FingerprintCheckResult.biometricNotEnrolled;
      }

      final result = await localAuth.authenticate(
        localizedReason: 'Verifikasi sidik jari untuk login cepat ke PraFind',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (result) {
        return FingerprintCheckResult.authenticated;
      }
      return FingerprintCheckResult.failed;
    } on LocalAuthException catch (error) {
      if (error.code == LocalAuthExceptionCode.noBiometricsEnrolled ||
          error.code == LocalAuthExceptionCode.noCredentialsSet) {
        return FingerprintCheckResult.biometricNotEnrolled;
      }
      if (error.code == LocalAuthExceptionCode.userCanceled ||
          error.code == LocalAuthExceptionCode.timeout ||
          error.code == LocalAuthExceptionCode.systemCanceled) {
        return FingerprintCheckResult.failed;
      }
      return FingerprintCheckResult.needsFallbackDialog;
    } catch (_) {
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
      userId: dbUser.id,
      email: dbUser.email,
      displayName: dbUser.name.isNotEmpty
          ? dbUser.name
          : extractDisplayName(dbUser.email),
      sessionMinutes: sessionMinutes,
      enableFingerprint: true,
      now: now,
    );
    return true;
  }

  Future<void> _startSession({
    required SharedPreferences prefs,
    required String userId,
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
    await prefs.setString(_activeUserIdKey, userId);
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
    await prefs.remove(_activeUserIdKey);
    await prefs.remove(_expiresAtKey);
  }

  Uri _userDetailUri(String id) => Uri.parse('$usersEndpoint/$id');

  Future<void> clearFingerprintEnrollment() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_enrolledEmailKey);
    await prefs.setBool(_biometricEnabledKey, false);
  }
}
