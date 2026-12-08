import 'package:flutter/foundation.dart';

/// Layanan sanitasi log untuk mencegah kebocoran lokasi presisi, URI, kredensial,
/// maupun data pribadi pengguna pada keluaran log aplikasi (Pertemuan 12).
class LogSanitizer {
  static final RegExp _coordinateRegex = RegExp(
    r'-?\d{1,3}\.\d+\s*,\s*-?\d{1,3}\.\d+',
  );
  static final RegExp _uriRegex = RegExp(r'https?://[^\s,)]+');
  static final RegExp _emailRegex = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _phoneRegex = RegExp(
    r'(?:\+62|62|0)8[1-9][0-9]{6,10}',
  );
  static final RegExp _tokenRegex = RegExp(
    r'(Bearer\s+[A-Za-z0-9\-._~+/]+=*|token["\s:=]+[A-Za-z0-9\-._~+/]+=*)',
    caseSensitive: false,
  );

  /// Menyamarkan data sensitif dari pesan teks sebelum dicatat ke log.
  static String sanitizeMessage(String message) {
    return message
        .replaceAll(_coordinateRegex, '[REDACTED_COORDINATES]')
        .replaceAll(_uriRegex, '[REDACTED_URI]')
        .replaceAll(_emailRegex, '[REDACTED_EMAIL]')
        .replaceAll(_phoneRegex, '[REDACTED_PHONE]')
        .replaceAll(_tokenRegex, '[REDACTED_TOKEN]');
  }

  /// Menyusun format log HTTP minimal: hanya nama kejadian, status HTTP, dan durasi.
  static String formatHttpEvent({
    required String eventName,
    required int statusCode,
    required int durationMs,
  }) {
    return '$eventName StatusCode=$statusCode Duration=${durationMs}ms';
  }

  /// Memastikan pencatatan log hanya diizinkan pada mode debug.
  static bool get isLoggingAllowed => kDebugMode;
}
