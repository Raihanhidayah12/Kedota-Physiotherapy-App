import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:kedotaapp/services/supabase_auth_service.dart';
import 'package:kedotaapp/services/supabase_api_client.dart';

// Anotasi ini akan memberitahu build_runner untuk membuat class MockSupabaseClient, dll.
@GenerateMocks([SupabaseClient, GoTrueClient, SupabaseApiClient])
void main() {
  late SupabaseAuthService authService;

  setUp(() {
    authService = SupabaseAuthService();
    // Catatan: Untuk men-test fungsi yang memanggil 'client' (seperti signIn, signUp),
    // kamu perlu me-refactor SupabaseAuthService agar menerima SupabaseClient via constructor 
    // atau menyediakan setter untuk me-replace '_client' dengan mock client.
    // Contoh refactor di SupabaseAuthService:
    // SupabaseAuthService({SupabaseClient? client}) : _client = client;
  });

  group('SupabaseAuthService - Pure Logic Tests', () {
    test('buildEmailFromPhone normalizes phone number', () {
      final email = authService.buildEmailFromPhone('+62 812-3456-7890');
      expect(email, '6281234567890@kedota.local');
    });

    test('resolveAuthEmail uses supplied email if valid', () {
      final email = authService.resolveAuthEmail('081234567890', suppliedEmail: 'test@example.com');
      expect(email, 'test@example.com');
    });

    test('resolveAuthEmail falls back to phone email if supplied email is invalid', () {
      final email = authService.resolveAuthEmail('081234567890', suppliedEmail: 'invalid-email');
      expect(email, '081234567890@kedota.local');
    });

    test('resolveAuthEmail falls back to phone email if supplied email is empty', () {
      final email = authService.resolveAuthEmail('081234567890');
      expect(email, '081234567890@kedota.local');
    });

    test('hashPin returns consistent SHA-256 hash', () {
      final hash1 = authService.hashPin('123456');
      final hash2 = authService.hashPin('123456');
      expect(hash1, hash2);
      // Validasi hash ini (bisa dicari online sha256 dari "123456")
      expect(hash1, '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92');
    });
  });

  group('SupabaseAuthService - Least-Privilege RPCs', () {
    test('checkAccountStatus maps dormant masked email without raw PII', () async {
      final calls = <(String, Map<String, dynamic>?)>[];
      final svc = SupabaseAuthService(
        rpcOverride: (fnName, {params}) async {
          calls.add((fnName, params));
          return {
            'is_registered': true,
            'is_own': false,
            'is_dormant': true,
            'has_pin_hash': true,
            'masked_email': 'h***n@gmail.com',
            'status': 'active',
          };
        },
      );

      final res = await svc.checkAccountStatus('081234567890');
      expect(calls.single.$1, 'check_phone_account_status');
      expect(res.isRegistered, isTrue);
      expect(res.isDormant, isTrue);
      expect(res.hasPinHash, isTrue);
      expect(res.email, 'h***n@gmail.com');
    });

    test('checkPhoneExists ignores own registered phone', () async {
      final ownSvc = SupabaseAuthService(
        rpcOverride: (_, {params}) async => {
          'is_registered': true,
          'is_own': true,
        },
      );
      final otherSvc = SupabaseAuthService(
        rpcOverride: (_, {params}) async => {
          'is_registered': true,
          'is_own': false,
        },
      );
      expect(await ownSvc.checkPhoneExists('081234567890'), isFalse);
      expect(await otherSvc.checkPhoneExists('081234567890'), isTrue);
    });

    test('verifyBirthDate & isPinSameAsOld verify server-side via RPC', () async {
      final calls = <(String, Map<String, dynamic>?)>[];
      final svc = SupabaseAuthService(
        rpcOverride: (fnName, {params}) async {
          calls.add((fnName, params));
          return true;
        },
      );

      expect(
        await svc.verifyBirthDate(
          phone: '081234567890',
          birthDate: DateTime(2000, 5, 19),
        ),
        isTrue,
      );
      expect(calls[0].$1, 'verify_profile_birth_date');
      expect(calls[0].$2?['p_birth_date'], '2000-05-19');

      expect(
        await svc.isPinSameAsOld(phone: '081234567890', pin: '123456'),
        isTrue,
      );
      expect(calls[1].$1, 'is_pin_same_as_stored');
      expect(
        calls[1].$2?['p_pin_hash'],
        '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92',
      );
      expect(calls[1].$2?.containsKey('pin'), isFalse);
    });

    test('getBookedAppointmentTimes & isAppointmentTimeAvailable call slot RPCs', () async {
      final svc = SupabaseAuthService(
        rpcOverride: (fnName, {params}) async {
          if (fnName == 'get_booked_appointment_times') {
            return ['09:00:00', '13:00'];
          }
          if (fnName == 'is_appointment_time_available') {
            return params?['p_time'] != '09:00';
          }
          return null;
        },
      );

      final times = await svc.getBookedAppointmentTimes(
        dateIso: '2026-12-01',
        serviceType: 'Klinik',
        clinicName: 'Klinik Kedota Malang',
      );
      expect(times, {'09:00', '13:00'});
      expect(
        await svc.isAppointmentTimeAvailable(
          dateIso: '2026-12-01',
          time: '09:00',
          serviceType: 'Klinik',
          clinicName: 'Klinik Kedota Malang',
        ),
        isFalse,
      );
      expect(
        await svc.isAppointmentTimeAvailable(
          dateIso: '2026-12-01',
          time: '10:00',
          serviceType: 'Klinik',
          clinicName: 'Klinik Kedota Malang',
        ),
        isTrue,
      );
    });

    test('lookupOwnGoogleLinkedProfile returns null when not found', () async {
      final svc = SupabaseAuthService(
        rpcOverride: (fnName, {params}) async => {'found': false},
      );
      expect(await svc.lookupOwnGoogleLinkedProfile(), isNull);
    });
  });
}
