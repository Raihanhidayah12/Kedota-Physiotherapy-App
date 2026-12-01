import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/config/feature_flags.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/screens/home/reservation_flow_screen.dart';
import 'package:kedotaapp/services/reward_service.dart';
import 'package:kedotaapp/widgets/payment_methods_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({'app_language': 'id'});
    try {
      await Supabase.initialize(
        url: 'https://dummy.supabase.co',
        publishableKey: 'dummy-anon-key',
      );
    } catch (_) {}
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_language': 'id'});
    await loadSavedLanguage();
  });

  testWidgets(
    'Reservation Step 4 renders Pilih Sesi & Pembayaran, owned Voucher/Referral dialog, and Other Payment Methods',
    (tester) async {
      AppFeatureFlags.resetTestOverrides();
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeRewardService = RewardService(
        rpcOverride: (fnName, {params}) async {
          if (fnName == 'get_reward_summary') {
            return {
              'points_balance': 200,
              'completed_sessions': 2,
              'tier': 'silver',
              'next_tier': 'gold',
              'sessions_to_next_tier': 3,
              'tier_valid_until': '2027-01-10',
              'catalog': const [],
              'owned_vouchers': [
                {
                  'user_voucher_id': 'uv-15',
                  'voucher_id': 'v-15',
                  'code': 'KDTV15',
                  'category': 'therapy',
                  'discount_percent': 15,
                  'max_discount_amount': 50000,
                  'min_therapy_count': 1,
                  'points_cost': 100,
                  'valid_until': '2026-12-31',
                  'status': 'active',
                },
                {
                  'user_voucher_id': 'uv-ship',
                  'voucher_id': 'v-ship',
                  'code': 'KDTONGKIR',
                  'category': 'shipping',
                  'discount_percent': 100,
                  'max_discount_amount': 40000,
                  'min_therapy_count': 1,
                  'points_cost': 80,
                  'valid_until': '2026-12-31',
                  'status': 'active',
                },
              ],
            };
          }
          if (fnName == 'validate_booking_referral') {
            if (params?['p_code'] == 'KDT-TEMAN99') {
              return {
                'valid': true,
                'code': 'KDT-TEMAN99',
                'discount_percent': 10,
                'max_discount_amount': 50000,
              };
            }
            return {'valid': false, 'reason': 'not_found'};
          }
          return null;
        },
      );

      await tester.pumpWidget(
        AppLanguageScope(
          notifier: appLanguageNotifier,
          child: MaterialApp(
            home: ReservationFlowScreen(
              initialServiceType: 'Home Care',
              initialClinic: 'Home Care Malang',
              initialAddress: 'Jl. Raya Permata Jingga No.29, Malang',
              initialSessionCount: 3,
              initialStepOverride: 3,
              rewardService: fakeRewardService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 4th step combined screen matches Figma
      expect(find.text('Pilih Sesi & Pembayaran'), findsOneWidget);
      expect(
        find.textContaining('Jenis Pembayaran', findRichText: true),
        findsNWidgets(2),
      );
      expect(find.text('Lunas'), findsOneWidget);
      expect(find.text('DP'), findsOneWidget);
      expect(find.text('Masukkan Referral / Pilih Voucher'), findsOneWidget);
      expect(find.text('Metode Pembayaran Lainnya'), findsOneWidget);
      expect(find.text('Bayar Sekarang'), findsOneWidget);
      // Base 3x (660,000) + Travel Fee Home Care (25,000) = Rp 685.000
      expect(find.text('Total Biaya Rp 685.000'), findsOneWidget);

      // Open Voucher / Referral dialog (Image 2) showing user's owned vouchers
      await tester.tap(find.text('Masukkan Referral / Pilih Voucher'));
      await tester.pumpAndSettle();
      expect(find.text('Masukkan Kode Referral'), findsOneWidget);
      expect(find.text('15%'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      // Dialog uses Pakai (owned vouchers), NOT Tukar points
      expect(find.textContaining('Point'), findsNothing);

      // Apply owned 15% voucher (capped at Rp 50.000 -> 685.000 - 50.000 = 635.000)
      await tester.tap(find.text('Pakai').first);
      await tester.pumpAndSettle();
      expect(find.text('Voucher KDTV15 (Diskon 15%)'), findsOneWidget);
      expect(find.text('Total Biaya Rp 635.000'), findsOneWidget);

      // Re-open dialog, test friend referral code -> replaces voucher (-10% up to 50.000 -> 635.000)
      await tester.tap(find.text('Voucher KDTV15 (Diskon 15%)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'KDT-TEMAN99');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Referral KDT-TEMAN99 (Diskon 10%)'), findsOneWidget);

      // Open Other Payment Methods -> select BCA -> back carries BCA selection
      await tester.scrollUntilVisible(
        find.text('Metode Pembayaran Lainnya'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Metode Pembayaran Lainnya'));
      await tester.pumpAndSettle();

      expect(find.byType(OtherPaymentMethodsPickerScreen), findsOneWidget);
      expect(find.text('Total Biaya Rp 635.000'), findsOneWidget);
      expect(find.text('Bayar Sekarang'), findsOneWidget);
      await tester.tap(find.text('BCA'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      expect(find.text('BCA'), findsOneWidget);
    },
  );

  testWidgets(
    'ReservationFlowScreen.fromVoucher enforces 1x session for Gratis Terapi over stale draft',
    (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final emptyRewardService = RewardService(
        rpcOverride: (fnName, {params}) async => {
          'points_balance': 0,
          'completed_sessions': 0,
          'tier': 'bronze',
          'catalog': const [],
          'owned_vouchers': const [],
        },
      );

      final freeTherapy = const RewardVoucher(
        userVoucherId: 'uv-free-1',
        voucherId: 'v-free-1',
        code: 'KDTMBR_FREE',
        category: 'therapy',
        discountPercent: 100,
        maxDiscountAmount: 300000,
        minTherapyCount: 1,
        maxTherapyCount: 1,
        customLabel: 'Gratis Terapi',
        validUntilIso: '2027-06-30',
        pointsCost: 0,
        source: 'membership',
      );

      SharedPreferences.setMockInitialValues({
        'app_language': 'id',
        'appointment_draft_v1': jsonEncode({
          'step': 2,
          'serviceType': 'clinic',
          'clinic': 'Klinik Kedota Malang',
          'selectedCity': 'Malang',
          'sessionCount': 3,
          'updatedAt': DateTime.now().toIso8601String(),
        }),
      });
      await loadSavedLanguage();

      await tester.pumpWidget(
        AppLanguageScope(
          notifier: appLanguageNotifier,
          child: MaterialApp(
            home: ReservationFlowScreen.fromVoucher(
              freeTherapy,
              key: const ValueKey('free-step0'),
              rewardService: emptyRewardService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reservasi ini untuk siapa?'), findsOneWidget);

      await tester.pumpWidget(
        AppLanguageScope(
          notifier: appLanguageNotifier,
          child: MaterialApp(
            home: ReservationFlowScreen.fromVoucher(
              freeTherapy,
              key: const ValueKey('free-step3'),
              rewardService: emptyRewardService,
              initialStepOverride: 3,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Voucher KDTMBR_FREE (Diskon 100%)'), findsOneWidget);
      expect(find.text('Total Biaya Rp 0'), findsOneWidget);
    },
  );

  testWidgets(
    'ReservationFlowScreen.fromVoucher enforces Home Care for Gratis Ongkir over stale draft',
    (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final emptyRewardService = RewardService(
        rpcOverride: (fnName, {params}) async => {
          'points_balance': 0,
          'completed_sessions': 0,
          'tier': 'bronze',
          'catalog': const [],
          'owned_vouchers': const [],
        },
      );

      final freeShipping = const RewardVoucher(
        userVoucherId: 'uv-ship-1',
        voucherId: 'v-ship-1',
        code: 'KDTMBR_SHIP',
        category: 'shipping',
        discountPercent: 100,
        maxDiscountAmount: 40000,
        minTherapyCount: 1,
        customLabel: 'Gratis Ongkir',
        validUntilIso: '2027-06-30',
        pointsCost: 0,
        source: 'membership',
      );

      SharedPreferences.setMockInitialValues({
        'app_language': 'id',
        'appointment_draft_v1': jsonEncode({
          'step': 2,
          'serviceType': 'clinic',
          'clinic': 'Klinik Kedota Malang',
          'selectedCity': 'Malang',
          'sessionCount': 3,
          'updatedAt': DateTime.now().toIso8601String(),
        }),
      });
      await loadSavedLanguage();

      await tester.pumpWidget(
        AppLanguageScope(
          notifier: appLanguageNotifier,
          child: MaterialApp(
            home: ReservationFlowScreen.fromVoucher(
              freeShipping,
              key: const ValueKey('ship-step3'),
              rewardService: emptyRewardService,
              initialStepOverride: 3,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Voucher KDTMBR_SHIP (Diskon 100%)'), findsOneWidget);
      expect(find.text('- Rp 25.000'), findsOneWidget);
      expect(find.text('Total Biaya Rp 660.000'), findsOneWidget);
    },
  );

  testWidgets(
    'Reservation Step 4 hides Voucher/Referral and zero Discount line when Release 1 toggles are disabled',
    (tester) async {
      AppFeatureFlags.setTestOverrides(
        membershipEnabled: false,
        rewardEnabled: false,
      );
      addTearDown(AppFeatureFlags.resetTestOverrides);
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var summaryCalls = 0;
      final trackingRewardService = RewardService(
        rpcOverride: (fnName, {params}) async {
          summaryCalls += 1;
          return null;
        },
      );

      await tester.pumpWidget(
        AppLanguageScope(
          notifier: appLanguageNotifier,
          child: MaterialApp(
            home: ReservationFlowScreen(
              initialServiceType: 'Home Care',
              initialClinic: 'Home Care Malang',
              initialAddress: 'Jl. Raya Permata Jingga No.29, Malang',
              initialSessionCount: 3,
              initialStepOverride: 3,
              rewardService: trackingRewardService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(summaryCalls, 0);
      expect(find.text('Pilih Sesi & Pembayaran'), findsOneWidget);
      expect(find.text('Lunas'), findsOneWidget);
      expect(find.text('DP'), findsOneWidget);
      expect(find.text('Masukkan Referral / Pilih Voucher'), findsNothing);
      expect(find.text('Diskon'), findsNothing);
      expect(find.text('Total Biaya Rp 685.000'), findsOneWidget);
      expect(find.text('Metode Pembayaran Lainnya'), findsOneWidget);
      expect(find.text('Bayar Sekarang'), findsOneWidget);
    },
  );
}
