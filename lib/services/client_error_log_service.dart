import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'network_status_service.dart';

class ClientErrorLogService {
  const ClientErrorLogService();

  // ---------------------------------------------------------------------------
  // Core send method — used by the Dio interceptor and all Supabase-client
  // call sites that detect a 5xx condition.
  // ---------------------------------------------------------------------------

  Future<void> sendServerError({
    required String method,
    required String path,
    required int statusCode,
    String? message,
  }) async {
    // Verifikasi kesehatan server Supabase terlebih dahulu sebelum menampilkan
    // layar maintenance, agar gangguan 1 endpoint tidak memblokir seluruh aplikasi.
    if (statusCode >= 500 && statusCode <= 599) {
      NetworkStatusService.verifyHealthOnError().ignore();
    }

    try {
      await Supabase.instance.client.functions.invoke(
        'client-error-log',
        body: {
          'source': 'flutter_client',
          'method': method,
          'path': path,
          'status_code': statusCode,
          if (message != null && message.isNotEmpty) 'message': message,
          'platform': defaultTargetPlatform.name,
        },
      );
    } catch (error) {
      debugPrint('Client 5xx log upload failed: $error');
    }
  }

  // ---------------------------------------------------------------------------
  // Supabase-client helpers
  // ---------------------------------------------------------------------------

  /// Inspect an [AuthException] and fire a 5xx log when its HTTP status is
  /// in the 500–599 range.  Returns true if a log was sent.
  bool logIfAuthServerError(
    AuthException error, {
    required String operation,
  }) {
    final code = int.tryParse(error.statusCode ?? '');
    if (code != null && code >= 500 && code <= 599) {
      debugPrint('Supabase auth 5xx: $code $operation – ${error.message}');
      _sendFireAndForget(
        method: 'POST',
        path: '/auth/v1/$operation',
        statusCode: code,
        message: error.message,
      );
      return true;
    }
    return false;
  }

  /// Inspect a [PostgrestException] (raised by `.from()`, `.rpc()`, `.storage`)
  /// and fire a 5xx log when its HTTP status is 500–599.  Returns true if a
  /// log was sent.
  bool logIfPostgrestServerError(
    PostgrestException error, {
    required String method,
    required String path,
  }) {
    final codeStr = error.code?.trim();
    // PostgrestException.code is normally a Postgres SQLSTATE (5 chars e.g.
    // "23505"), NOT an HTTP status code. Only treat it as an HTTP status if
    // it is strictly a 3-digit HTTP 5xx code.
    final code = (codeStr != null && codeStr.length == 3)
        ? int.tryParse(codeStr)
        : null;
    final httpCode = extractHttpStatus(error.message) ??
        extractHttpStatus(error.details?.toString() ?? '') ??
        code;

    if (httpCode != null && httpCode >= 500 && httpCode <= 599) {
      debugPrint('Supabase postgrest 5xx: $httpCode $method $path – ${error.message}');
      _sendFireAndForget(
        method: method,
        path: path,
        statusCode: httpCode,
        message: error.message,
      );
      return true;
    }
    return false;
  }

  /// Generic catcher for unknown errors that may wrap a 5xx HTTP response.
  /// Parses the stringified error for an explicit HTTP status in 500–599.
  bool logIfUnknownServerError(
    Object error, {
    required String method,
    required String path,
  }) {
    final code = extractHttpStatus(error.toString());
    if (code != null && code >= 500 && code <= 599) {
      debugPrint('Supabase unknown 5xx: $code $method $path – $error');
      _sendFireAndForget(
        method: method,
        path: path,
        statusCode: code,
        message: error.toString(),
      );
      return true;
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  void _sendFireAndForget({
    required String method,
    required String path,
    required int statusCode,
    String? message,
  }) {
    // Deliberately unawaited — logging must never block business logic.
    sendServerError(
      method: method,
      path: path,
      statusCode: statusCode,
      message: message,
    ).ignore();
  }

  static final RegExp _httpStatusPattern = RegExp(
    r'(?:\b(?:http(?:/[\d.]+)?|status(?:[\s_-]*code)?)\b["\x27]?\s*(?:\bof\b\s*|[:=]\s*|\s+))(5\d{2})\b',
    caseSensitive: false,
  );

  /// Extract the first explicit HTTP status code (500–599) found in [text],
  /// ignoring unrelated numbers such as pixel dimensions or line numbers.
  @visibleForTesting
  static int? extractHttpStatus(String text) {
    if (text.isEmpty) return null;
    final match = _httpStatusPattern.firstMatch(text);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }
}
