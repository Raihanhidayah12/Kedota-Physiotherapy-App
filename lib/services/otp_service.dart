import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

enum OtpChannel {
  auto,
  whatsapp,
  sms;

  String get wireValue => name;
}

class OtpSendResult {
  const OtpSendResult({
    required this.sent,
    this.channel = 'whatsapp',
    this.fallbackUsed = false,
    this.providerConfigured = true,
    this.retryAfterSeconds,
    this.errorCode,
  });

  final bool sent;
  final String channel;
  final bool fallbackUsed;
  final bool providerConfigured;
  final int? retryAfterSeconds;
  final String? errorCode;
}

class OtpVerifyResult {
  const OtpVerifyResult({
    required this.verified,
    this.providerConfigured = true,
    this.rateLimited = false,
    this.attemptsRemaining,
    this.errorCode,
  });

  final bool verified;
  final bool providerConfigured;
  final bool rateLimited;
  final int? attemptsRemaining;
  final String? errorCode;
}

class OtpService {
  OtpService({Dio? dio, String? baseUrl, String? publishableKey})
    : _dio = dio ?? Dio(),
      _baseUrlOverride = baseUrl,
      _publishableKeyOverride = publishableKey;

  final Dio _dio;
  final String? _baseUrlOverride;
  final String? _publishableKeyOverride;

  String get _baseUrl {
    final envUrl = dotenv.isInitialized ? dotenv.env['SUPABASE_URL'] : null;
    final raw =
        (_baseUrlOverride ??
                envUrl ??
                const String.fromEnvironment(
                  'SUPABASE_URL',
                  defaultValue: 'https://wwmctqhbqpsbkyxkeaqv.supabase.co',
                ))
            .trim()
            .replaceFirst(RegExp(r'/+$'), '');
    return raw;
  }

  String get _publishableKey {
    final envKey = dotenv.isInitialized
        ? dotenv.env['SUPABASE_ANON_KEY']
        : null;
    return (_publishableKeyOverride ??
            envKey ??
            const String.fromEnvironment(
              'SUPABASE_ANON_KEY',
              defaultValue: 'sb_publishable_UgW9oHNC_Fzc7fUEFyecoQ_DUUqM25k',
            ))
        .trim();
  }

  Map<String, String> get _headers => {
    if (_publishableKey.isNotEmpty) 'apikey': _publishableKey,
    if (_publishableKey.isNotEmpty)
      'Authorization': 'Bearer $_publishableKey',
    'Content-Type': 'application/json',
  };

  Future<OtpSendResult> sendOtp({
    required String phone,
    OtpChannel channel = OtpChannel.auto,
    String purpose = 'login',
    int digits = 4,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '$_baseUrl/functions/v1/send-otp',
        data: {
          'phone': phone,
          'channel': channel.wireValue,
          'purpose': purpose,
          'digits': digits,
        },
        options: Options(
          headers: _headers,
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          validateStatus: (_) => true,
        ),
      );
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : const <String, dynamic>{};
      final error = data['error']?.toString();

      if (response.statusCode == 200 && data['sent'] == true) {
        return OtpSendResult(
          sent: true,
          channel: (data['channel'] ?? 'whatsapp').toString(),
          fallbackUsed: data['fallback_used'] == true,
        );
      }

      if ((response.statusCode == 503 &&
              error == 'otp_provider_not_configured') ||
          (response.statusCode == 400 && error == null)) {
        return const OtpSendResult(
          sent: false,
          providerConfigured: false,
          errorCode: 'otp_provider_not_configured',
        );
      }

      return OtpSendResult(
        sent: false,
        retryAfterSeconds: (data['retry_after'] as num?)?.toInt(),
        errorCode: error ?? 'otp_send_failed',
      );
    } catch (error) {
      debugPrint('OtpService.sendOtp failed: $error');
      return const OtpSendResult(
        sent: false,
        providerConfigured: false,
        errorCode: 'network_error',
      );
    }
  }

  Future<OtpVerifyResult> verifyOtp({
    required String phone,
    required String code,
    String purpose = 'login',
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '$_baseUrl/functions/v1/verify-otp',
        data: {
          'phone': phone,
          'code': code,
          'purpose': purpose,
        },
        options: Options(
          headers: _headers,
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          validateStatus: (_) => true,
        ),
      );
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : const <String, dynamic>{};
      final error = data['error']?.toString();

      if (response.statusCode == 200 && data['verified'] == true) {
        return const OtpVerifyResult(verified: true);
      }

      if ((response.statusCode == 503 &&
              error == 'otp_provider_not_configured') ||
          (response.statusCode == 400 && error == null)) {
        return const OtpVerifyResult(
          verified: false,
          providerConfigured: false,
          errorCode: 'otp_provider_not_configured',
        );
      }

      return OtpVerifyResult(
        verified: false,
        rateLimited:
            response.statusCode == 429 || error == 'too_many_attempts',
        attemptsRemaining: (data['attempts_remaining'] as num?)?.toInt(),
        errorCode: error ?? 'invalid_otp',
      );
    } catch (error) {
      debugPrint('OtpService.verifyOtp failed: $error');
      return const OtpVerifyResult(
        verified: false,
        providerConfigured: false,
        errorCode: 'network_error',
      );
    }
  }
}
