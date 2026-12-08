import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

import '../security/log_sanitizer.dart';

class AppLogger {
  static const String _appTag = 'PraditaFind';

  static void info(String feature, String message) {
    if (!LogSanitizer.isLoggingAllowed) return;
    final safeMessage = LogSanitizer.sanitizeMessage(message);
    developer.log(safeMessage, name: '$_appTag/INFO/$feature');
    debugPrint('[$_appTag][INFO][$feature] $safeMessage');
  }

  static void warn(String feature, String message, [Object? error]) {
    if (!LogSanitizer.isLoggingAllowed) return;
    final safeMessage = LogSanitizer.sanitizeMessage(message);
    final safeError =
        error != null ? LogSanitizer.sanitizeMessage(error.toString()) : null;
    developer.log(safeMessage, name: '$_appTag/WARN/$feature', error: safeError);
    debugPrint(
      '[$_appTag][WARN][$feature] $safeMessage${safeError != null ? ' | $safeError' : ''}',
    );
  }

  static void error(
    String feature,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!LogSanitizer.isLoggingAllowed) return;
    final safeMessage = LogSanitizer.sanitizeMessage(message);
    final safeError =
        error != null ? LogSanitizer.sanitizeMessage(error.toString()) : null;
    developer.log(
      safeMessage,
      name: '$_appTag/ERROR/$feature',
      error: safeError,
      stackTrace: stackTrace,
    );
    debugPrint(
      '[$_appTag][ERROR][$feature] $safeMessage${safeError != null ? ' | $safeError' : ''}',
    );
  }

  /// Mencatat kejadian HTTP secara ringkas tanpa header, URL, maupun payload (P12).
  static void httpEvent(
    String feature, {
    required String eventName,
    required int statusCode,
    required int durationMs,
  }) {
    if (!LogSanitizer.isLoggingAllowed) return;
    final formatted = LogSanitizer.formatHttpEvent(
      eventName: eventName,
      statusCode: statusCode,
      durationMs: durationMs,
    );
    developer.log(formatted, name: '$_appTag/HTTP/$feature');
    debugPrint('[$_appTag][HTTP][$feature] $formatted');
  }
}
