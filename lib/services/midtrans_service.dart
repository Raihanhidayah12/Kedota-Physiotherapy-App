import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MidtransChargeResult {
  const MidtransChargeResult({
    required this.created,
    this.providerConfigured = true,
    this.orderId,
    this.paymentType,
    this.status = 'pending',
    this.qrString,
    this.vaNumber,
    this.bankCode,
    this.deeplinkUrl,
    this.snapToken,
    this.snapRedirectUrl,
    this.expiredAt,
    this.errorMessage,
  });

  final bool created;
  final bool providerConfigured;
  final String? orderId;
  final String? paymentType;
  final String status;
  final String? qrString;
  final String? vaNumber;
  final String? bankCode;
  final String? deeplinkUrl;
  final String? snapToken;
  final String? snapRedirectUrl;
  final DateTime? expiredAt;
  final String? errorMessage;
}

class MidtransStatusResult {
  const MidtransStatusResult({
    required this.orderId,
    required this.status,
    required this.paid,
  });

  final String orderId;
  final String status;
  final bool paid;
}

class MidtransService {
  MidtransService({
    Dio? dio,
    this._client,
    String? baseUrl,
    String? publishableKey,
    this._accessTokenProvider,
  }) : _dio = dio ?? Dio(),
       _baseUrlOverride = baseUrl,
       _publishableKeyOverride = publishableKey;

  final Dio _dio;
  final SupabaseClient? _client;
  final String? _baseUrlOverride;
  final String? _publishableKeyOverride;
  final String? Function()? _accessTokenProvider;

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

  String? get _accessToken {
    if (_accessTokenProvider != null) return _accessTokenProvider();
    try {
      return (_client ?? Supabase.instance.client).auth.currentSession?.accessToken;
    } catch (_) {
      return null;
    }
  }

  Map<String, String> _headers() {
    final token = _accessToken;
    return {
      if (_publishableKey.isNotEmpty) 'apikey': _publishableKey,
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<MidtransChargeResult> createTransaction({
    required String referenceType,
    String? referenceId,
    required String paymentMethod,
    required int grossAmount,
    String? customerName,
    String? customerEmail,
    String? customerPhone,
    String? itemName,
  }) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      return const MidtransChargeResult(
        created: false,
        providerConfigured: false,
        errorMessage: 'Not logged in',
      );
    }

    try {
      final response = await _dio.post<dynamic>(
        '$_baseUrl/functions/v1/midtrans-create-transaction',
        data: {
          'reference_type': referenceType,
          'reference_id': referenceId,
          'payment_method': paymentMethod,
          'gross_amount': grossAmount,
          'customer_name': ?customerName,
          'customer_email': ?customerEmail,
          'customer_phone': ?customerPhone,
          'item_name': ?itemName,
        },
        options: Options(
          headers: _headers(),
          sendTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 20),
          validateStatus: (_) => true,
        ),
      );
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : const <String, dynamic>{};
      final error = data['error']?.toString();

      if (response.statusCode == 200 && data['order_id'] != null) {
        final rawExp = data['expired_at']?.toString();
        return MidtransChargeResult(
          created: true,
          orderId: data['order_id']?.toString(),
          paymentType: data['payment_type']?.toString(),
          status: (data['status'] ?? 'pending').toString(),
          qrString: data['qr_string']?.toString(),
          vaNumber: data['va_number']?.toString(),
          bankCode: data['bank_code']?.toString(),
          deeplinkUrl: data['deeplink_url']?.toString(),
          snapToken: data['snap_token']?.toString(),
          snapRedirectUrl: data['snap_redirect_url']?.toString(),
          expiredAt: rawExp != null ? DateTime.tryParse(rawExp) : null,
        );
      }

      if (response.statusCode == 503 && error == 'midtrans_not_configured') {
        return const MidtransChargeResult(
          created: false,
          providerConfigured: false,
          errorMessage: 'midtrans_not_configured',
        );
      }

      return MidtransChargeResult(
        created: false,
        errorMessage:
            data['detail']?.toString() ?? error ?? 'midtrans_charge_failed',
      );
    } catch (error) {
      debugPrint('MidtransService.createTransaction failed: $error');
      return const MidtransChargeResult(
        created: false,
        providerConfigured: false,
        errorMessage: 'network_error',
      );
    }
  }

  Future<MidtransStatusResult?> checkStatus(String orderId) async {
    final token = _accessToken;
    if (token == null || token.isEmpty || orderId.isEmpty) return null;

    try {
      final response = await _dio.post<dynamic>(
        '$_baseUrl/functions/v1/midtrans-status',
        data: {'order_id': orderId},
        options: Options(
          headers: _headers(),
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          validateStatus: (_) => true,
        ),
      );
      if (response.statusCode == 200 && response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        return MidtransStatusResult(
          orderId: (data['order_id'] ?? orderId).toString(),
          status: (data['status'] ?? 'pending').toString(),
          paid: data['paid'] == true,
        );
      }
    } catch (error) {
      debugPrint('MidtransService.checkStatus failed: $error');
    }
    return null;
  }
}
