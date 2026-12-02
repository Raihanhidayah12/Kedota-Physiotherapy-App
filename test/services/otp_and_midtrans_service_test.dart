import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/services/midtrans_service.dart';
import 'package:kedotaapp/services/otp_service.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ({int statusCode, Map<String, dynamic> body}) Function(
    RequestOptions options,
  )
  handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final result = handler(options);
    return ResponseBody.fromString(
      jsonEncode(result.body),
      result.statusCode,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('OtpService', () {
    test('sendOtp sends WhatsApp/auto channel and parses response', () async {
      String? capturedPath;
      Map<String, dynamic>? capturedData;
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) {
          capturedPath = options.path;
          capturedData = Map<String, dynamic>.from(options.data as Map);
          return (
            statusCode: 200,
            body: {'sent': true, 'channel': 'sms', 'fallback_used': true},
          );
        });

      final service = OtpService(
        dio: dio,
        baseUrl: 'https://example.supabase.co',
        publishableKey: 'pub-key',
      );
      final res = await service.sendOtp(
        phone: '+6281234567890',
        channel: OtpChannel.auto,
        purpose: 'login',
      );

      expect(Uri.parse(capturedPath!).path, '/functions/v1/send-otp');
      expect(capturedData?['channel'], 'auto');
      expect(res.sent, isTrue);
      expect(res.channel, 'sms');
      expect(res.fallbackUsed, isTrue);
      expect(res.providerConfigured, isTrue);
    });

    test('sendOtp & verifyOtp flag unconfigured provider on 503', () async {
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter(
          (_) => (
            statusCode: 503,
            body: {'error': 'otp_provider_not_configured'},
          ),
        );
      final service = OtpService(
        dio: dio,
        baseUrl: 'https://example.supabase.co',
        publishableKey: 'pub-key',
      );

      final sendRes = await service.sendOtp(phone: '+6281234567890');
      final verifyRes = await service.verifyOtp(
        phone: '+6281234567890',
        code: '1234',
      );

      expect(sendRes.sent, isFalse);
      expect(sendRes.providerConfigured, isFalse);
      expect(verifyRes.verified, isFalse);
      expect(verifyRes.providerConfigured, isFalse);
    });

    test('verifyOtp returns verified true and rateLimited on 429', () async {
      var codeToSend = '4321';
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) {
          final body = Map<String, dynamic>.from(options.data as Map);
          if (body['code'] == '4321') {
            return (statusCode: 200, body: {'verified': true});
          }
          return (
            statusCode: 429,
            body: {
              'verified': false,
              'error': 'too_many_attempts',
              'attempts_remaining': 0,
            },
          );
        });
      final service = OtpService(
        dio: dio,
        baseUrl: 'https://example.supabase.co',
        publishableKey: 'pub-key',
      );

      final ok = await service.verifyOtp(
        phone: '+6281234567890',
        code: codeToSend,
      );
      final limited = await service.verifyOtp(
        phone: '+6281234567890',
        code: '0000',
      );

      expect(ok.verified, isTrue);
      expect(limited.verified, isFalse);
      expect(limited.rateLimited, isTrue);
    });
  });

  group('MidtransService', () {
    test('createTransaction returns real QRIS payload & VA on 200', () async {
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) {
          if (options.path.endsWith('/midtrans-create-transaction')) {
            return (
              statusCode: 200,
              body: {
                'order_id': 'KDT-123',
                'payment_type': 'qris',
                'status': 'pending',
                'qr_string': '00020101021226610014ID.CO.GOPAY.WWW',
              },
            );
          }
          return (
            statusCode: 200,
            body: {'order_id': 'KDT-123', 'status': 'settlement', 'paid': true},
          );
        });

      final service = MidtransService(
        dio: dio,
        baseUrl: 'https://example.supabase.co',
        publishableKey: 'pub-key',
        accessTokenProvider: () => 'jwt-token',
      );

      final charge = await service.createTransaction(
        referenceType: 'appointment',
        paymentMethod: 'qris',
        grossAmount: 225000,
      );
      expect(charge.created, isTrue);
      expect(charge.orderId, 'KDT-123');
      expect(charge.qrString, contains('ID.CO.GOPAY'));

      final status = await service.checkStatus('KDT-123');
      expect(status?.paid, isTrue);
      expect(status?.status, 'settlement');
    });

    test('createTransaction marks unconfigured on 503', () async {
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter(
          (_) => (
            statusCode: 503,
            body: {'error': 'midtrans_not_configured'},
          ),
        );
      final service = MidtransService(
        dio: dio,
        baseUrl: 'https://example.supabase.co',
        publishableKey: 'pub-key',
        accessTokenProvider: () => 'jwt-token',
      );

      final charge = await service.createTransaction(
        referenceType: 'settlement',
        referenceId: 'appt-1',
        paymentMethod: 'bca',
        grossAmount: 100000,
      );
      expect(charge.created, isFalse);
      expect(charge.providerConfigured, isFalse);
    });
  });
}
