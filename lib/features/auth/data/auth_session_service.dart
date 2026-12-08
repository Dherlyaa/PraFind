import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum FingerprintCheckResult {
  authenticated,
  failed,
  needsFallbackDialog,
}

class AuthSessionService {
  static const String _activeEmailKey = 'prafind_auth_active_email_v1';
  static const String _expiresAtKey = 'prafind_auth_expires_at_v1';
  static const String _sessionMinutesKey = 'prafind_auth_session_minutes_v1';
  static const String _enrolledEmailKey = 'prafind_biometric_enrolled_email_v1';
  static const String _biometricEnabledKey = 'prafind_biometric_enabled_v1';
  static const String _accountsKey = 'prafind_pradita_accounts_v1';

  static const int defaultSessionMinutes = 15;
  static const List<int> availableDurationsMinutes = [5, 15, 30];

  static const MethodChannel _localAuthChannel =
      MethodChannel('plugins.flutter.io/local_auth');

  final Future<bool> Function()? customBiometricVerifier;

  AuthSessionService({this.customBiometricVerifier});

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

  Future<int> getPreferredSessionMinutes() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_sessionMinutesKey) ?? defaultSessionMinutes;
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

    // Sesi kedaluwarsa: hapus sesi aktif, pertahankan pendaftaran fingerprint
    await prefs.remove(_activeEmailKey);
    await prefs.remove(_expiresAtKey);
    return false;
  }

  Future<Duration?> getRemainingSessionDuration({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final expiresRaw = prefs.getString(_expiresAtKey);
    if (expiresRaw == null) return null;
    final expiresAt = DateTime.tryParse(expiresRaw);
    if (expiresAt == null) return null;
    final diff = expiresAt.difference(now ?? DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  Future<String?> getActiveEmail() async {
    if (!await hasValidSession()) return null;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeEmailKey);
  }

  Future<String?> getEnrolledFingerprintEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_biometricEnabledKey) ?? false;
    if (!enabled) return null;
    final email = prefs.getString(_enrolledEmailKey);
    if (email == null || email.isEmpty) return null;
    return email;
  }

  Future<String?> loginWithEmailPassword({
    required String email,
    required String password,
    int sessionMinutes = defaultSessionMinutes,
    bool enableFingerprint = true,
    DateTime? now,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!isValidPraditaEmail(normalizedEmail)) {
      return 'Gunakan email resmi Pradita (@student.pradita.ac.id atau @pradita.ac.id)';
    }
    if (password.trim().length < 6) {
      return 'Password minimal 6 karakter';
    }

    final prefs = await SharedPreferences.getInstance();
    final accountsRaw = prefs.getString(_accountsKey);
    final Map<String, dynamic> accounts = accountsRaw != null
        ? Map<String, dynamic>.from(jsonDecode(accountsRaw) as Map)
        : <String, dynamic>{};

    if (accounts.containsKey(normalizedEmail)) {
      if (accounts[normalizedEmail] != password) {
        return 'Email Pradita atau password tidak sesuai';
      }
    } else {
      accounts[normalizedEmail] = password;
      await prefs.setString(_accountsKey, jsonEncode(accounts));
    }

    await _startSession(
      prefs: prefs,
      email: normalizedEmail,
      sessionMinutes: sessionMinutes,
      enableFingerprint: enableFingerprint,
      now: now,
    );
    return null;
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
    int? sessionMinutes,
    DateTime? now,
  }) async {
    final enrolledEmail = await getEnrolledFingerprintEmail();
    if (enrolledEmail == null) return false;

    final prefs = await SharedPreferences.getInstance();
    final duration = sessionMinutes ?? await getPreferredSessionMinutes();
    await _startSession(
      prefs: prefs,
      email: enrolledEmail,
      sessionMinutes: duration,
      enableFingerprint: true,
      now: now,
    );
    return true;
  }

  Future<void> _startSession({
    required SharedPreferences prefs,
    required String email,
    required int sessionMinutes,
    required bool enableFingerprint,
    DateTime? now,
  }) async {
    final currentTime = now ?? DateTime.now();
    final expiresAt = currentTime.add(Duration(minutes: sessionMinutes));

    await prefs.setString(_activeEmailKey, email);
    await prefs.setString(_expiresAtKey, expiresAt.toIso8601String());
    await prefs.setInt(_sessionMinutesKey, sessionMinutes);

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
    await prefs.remove(_expiresAtKey);
  }

  Future<void> clearFingerprintEnrollment() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_enrolledEmailKey);
    await prefs.setBool(_biometricEnabledKey, false);
  }
}
