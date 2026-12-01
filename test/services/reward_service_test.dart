import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/services/reward_service.dart';

void main() {
  group('RewardVoucher & RewardSummary', () {
    test('parses summary JSON and formats voucher fields cleanly', () {
      final summary = RewardSummary.fromJson({
        'points_balance': 450,
        'completed_sessions': 6,
        'tier': 'silver',
        'next_tier': 'gold',
        'sessions_to_next_tier': 4,
        'tier_valid_until': '2027-01-10',
        'catalog': [
          {
            'voucher_id': 'v-1',
            'code': 'KDTV15',
            'category': 'therapy',
            'discount_percent': 15,
            'max_discount_amount': 50000,
            'min_therapy_count': 1,
            'valid_until': '2026-12-31',
            'points_cost': 100,
            'remaining_quota': 4,
          },
        ],
        'owned_vouchers': [
          {
            'user_voucher_id': 'uv-1',
            'voucher_id': 'v-ship',
            'code': 'KDTONGKIR',
            'category': 'shipping',
            'discount_percent': 100,
            'max_discount_amount': 35000,
            'min_therapy_count': 1,
            'valid_until': '2027-01-31',
            'points_cost': 150,
            'status': 'active',
          },
        ],
      });

      expect(summary.pointsBalance, 450);
      expect(summary.completedSessions, 6);
      expect(summary.tier, 'silver');
      expect(summary.nextTier, 'gold');
      expect(summary.sessionsToNextTier, 4);
      expect(summary.catalog, hasLength(1));
      expect(summary.ownedVouchers, hasLength(1));

      final therapy = summary.catalog.first;
      expect(therapy.discountText, '15%');
      expect(therapy.maxDiscountLabel, 'Rp50.000');
      expect(therapy.formatValidUntil(AppLanguage.id), '31 Desember 2026');
      expect(therapy.formatValidUntil(AppLanguage.en), '31 December 2026');
      expect(therapy.subtitleKey(), 'voucherDiscountSubTherapy');

      final shipping = summary.ownedVouchers.first;
      expect(shipping.userVoucherId, 'uv-1');
      expect(shipping.subtitleKey(), 'voucherDiscountSubShipping');
    });
  });

  group('RewardService RPC calls', () {
    test('calls expected RPC names and arguments', () async {
      final calls = <(String, Map<String, dynamic>?)>[];
      final service = RewardService(
        rpcOverride: (fnName, {params}) async {
          calls.add((fnName, params));
          switch (fnName) {
            case 'get_reward_summary':
              return {
                'points_balance': 150,
                'completed_sessions': 0,
                'tier': 'bronze',
                'next_tier': 'silver',
                'sessions_to_next_tier': 2,
                'tier_valid_until': '2027-01-10',
                'catalog': const [],
                'owned_vouchers': const [],
              };
            case 'redeem_reward_voucher':
              return {'user_voucher_id': 'uv-new', 'points_balance': 50};
            case 'sync_daily_task_points':
              return 160;
            case 'consume_user_voucher_for_appointment':
              return true;
            case 'validate_booking_referral':
              return {
                'valid': true,
                'code': 'KDT-FRIEND1',
                'discount_percent': 10,
                'max_discount_amount': 50000,
              };
            default:
              return null;
          }
        },
      );

      final summary = await service.fetchSummary();
      expect(summary.pointsBalance, 150);

      await service.redeemVoucher('v-1');
      final newPoints = await service.syncDailyTaskPoints(
        taskIndex: 2,
        completed: true,
      );
      expect(newPoints, 160);

      final consumed = await service.consumeVoucherForAppointment(
        userVoucherId: 'uv-1',
        appointmentId: 'apt-123',
      );
      expect(consumed, isTrue);

      final referral = await service.validateReferralCode('kdt-friend1');
      expect(referral.valid, isTrue);
      expect(referral.code, 'KDT-FRIEND1');
      expect(referral.discountPercent, 10);
      expect(referral.maxDiscountAmount, 50000);

      expect(calls[0].$1, 'get_reward_summary');
      expect(calls[1].$1, 'redeem_reward_voucher');
      expect(calls[1].$2, equals({'p_voucher_id': 'v-1'}));
      expect(calls[2].$1, 'sync_daily_task_points');
      expect(
        calls[2].$2,
        equals({'p_task_index': 2, 'p_completed': true}),
      );
      expect(calls[3].$1, 'consume_user_voucher_for_appointment');
      expect(
        calls[3].$2,
        equals({'p_user_voucher_id': 'uv-1', 'p_appointment_id': 'apt-123'}),
      );
      expect(calls[4].$1, 'validate_booking_referral');
      expect(calls[4].$2, equals({'p_code': 'KDT-FRIEND1'}));
    });

    test('syncDailyTaskPoints returns null instead of throwing on error', () async {
      final service = RewardService(
        rpcOverride: (_, {params}) async => throw Exception('offline'),
      );

      final res = await service.syncDailyTaskPoints(
        taskIndex: 0,
        completed: true,
      );
      expect(res, isNull);
    });
  });

  group('RewardService.computeVoucherDiscount', () {
    const therapyVoucher = RewardVoucher(
      userVoucherId: 'uv-t',
      voucherId: 'v-t',
      code: 'KDTV20',
      category: 'therapy',
      discountPercent: 20,
      maxDiscountAmount: 75000,
      minTherapyCount: 2,
      validUntilIso: '2027-01-31',
      pointsCost: 200,
    );

    const shippingVoucher = RewardVoucher(
      userVoucherId: 'uv-s',
      voucherId: 'v-s',
      code: 'KDTONGKIR',
      category: 'shipping',
      discountPercent: 100,
      maxDiscountAmount: 35000,
      minTherapyCount: 1,
      validUntilIso: '2027-01-31',
      pointsCost: 150,
    );

    const membershipVoucher = RewardVoucher(
      userVoucherId: 'uv-m',
      voucherId: 'v-m',
      code: 'KDTMBR50',
      category: 'membership',
      discountPercent: 50,
      maxDiscountAmount: 50000,
      minTherapyCount: 1,
      validUntilIso: '2027-02-28',
      pointsCost: 100,
    );

    test('enforces minTherapyCount and caps therapy discount at maxDiscountAmount', () {
      expect(
        RewardService.computeVoucherDiscount(
          voucher: therapyVoucher,
          basePrice: 300000,
          travelFee: 50000,
          sessionCount: 1,
          isHomeCare: true,
        ),
        0,
      );

      // 20% of 300,000 = 60,000 (< 75,000 cap)
      expect(
        RewardService.computeVoucherDiscount(
          voucher: therapyVoucher,
          basePrice: 300000,
          travelFee: 50000,
          sessionCount: 2,
          isHomeCare: false,
        ),
        60000,
      );

      // 20% of 600,000 = 120,000 -> capped at 75,000
      expect(
        RewardService.computeVoucherDiscount(
          voucher: therapyVoucher,
          basePrice: 600000,
          travelFee: 50000,
          sessionCount: 2,
          isHomeCare: false,
        ),
        75000,
      );
    });

    test('applies shipping voucher only for Home Care and caps by travelFee and maxDiscountAmount', () {
      // Clinic mode or 0 travel fee -> 0
      expect(
        RewardService.computeVoucherDiscount(
          voucher: shippingVoucher,
          basePrice: 300000,
          travelFee: 0,
          sessionCount: 1,
          isHomeCare: false,
        ),
        0,
      );

      // Home Care with 25,000 travel fee (< 35,000 cap) -> 25,000
      expect(
        RewardService.computeVoucherDiscount(
          voucher: shippingVoucher,
          basePrice: 300000,
          travelFee: 25000,
          sessionCount: 1,
          isHomeCare: true,
        ),
        25000,
      );

      // Home Care with 50,000 travel fee (> 35,000 cap) -> 35,000
      expect(
        RewardService.computeVoucherDiscount(
          voucher: shippingVoucher,
          basePrice: 300000,
          travelFee: 50000,
          sessionCount: 1,
          isHomeCare: true,
        ),
        35000,
      );
    });

    test('returns 0 for membership voucher during therapy checkout', () {
      expect(
        RewardService.computeVoucherDiscount(
          voucher: membershipVoucher,
          basePrice: 300000,
          travelFee: 50000,
          sessionCount: 3,
          isHomeCare: true,
        ),
        0,
      );
    });

    test('enforces maxTherapyCount for Gratis Terapi benefit voucher', () {
      const freeTherapyVoucher = RewardVoucher(
        userVoucherId: 'uv-free',
        voucherId: 'v-free',
        code: 'KDTMBR_FREE',
        category: 'therapy',
        discountPercent: 100,
        maxDiscountAmount: 300000,
        minTherapyCount: 1,
        maxTherapyCount: 1,
        customLabel: 'Gratis Terapi',
        validUntilIso: '2027-06-30',
        pointsCost: 1,
        source: 'membership',
        usedCount: 0,
        totalCount: 1,
        remainingCount: 1,
      );

      expect(
        RewardService.computeVoucherDiscount(
          voucher: freeTherapyVoucher,
          basePrice: 280000,
          travelFee: 50000,
          sessionCount: 1,
          isHomeCare: true,
        ),
        280000,
      );

      expect(
        RewardService.computeVoucherDiscount(
          voucher: freeTherapyVoucher,
          basePrice: 560000,
          travelFee: 50000,
          sessionCount: 2,
          isHomeCare: true,
        ),
        0,
      );
    });
  });

  group('Membership-exclusive reward metadata', () {
    test('parses has_active_membership and requires_membership cleanly', () {
      final summary = RewardSummary.fromJson({
        'points_balance': 200,
        'completed_sessions': 2,
        'tier': 'silver',
        'next_tier': 'gold',
        'sessions_to_next_tier': 3,
        'tier_valid_until': '2027-01-10',
        'has_active_membership': true,
        'catalog': [
          {
            'id': 'v-vip-25',
            'code': 'KDTVIP_DISC25',
            'category': 'therapy',
            'discount_percent': 25,
            'max_discount_amount': 100000,
            'min_therapy_count': 1,
            'requires_membership': true,
            'points_cost': 120,
            'remaining_quota': 4,
            'valid_until': '2027-06-30',
          },
          {
            'id': 'v-reg-15',
            'code': 'KDTV15',
            'category': 'therapy',
            'discount_percent': 15,
            'max_discount_amount': 50000,
            'min_therapy_count': 1,
            'requires_membership': false,
            'points_cost': 100,
            'remaining_quota': 3,
            'valid_until': '2026-12-31',
          },
        ],
        'owned_vouchers': const [],
      });

      expect(summary.hasActiveMembership, isTrue);
      expect(summary.catalog[0].requiresMembership, isTrue);
      expect(summary.catalog[0].isMembershipExclusive, isTrue);
      expect(summary.catalog[1].requiresMembership, isFalse);
      expect(summary.catalog[1].isMembershipExclusive, isFalse);
      expect(
        const RewardVoucher(
          voucherId: 'v-m',
          code: 'KDTMBR50',
          category: 'membership',
          discountPercent: 50,
          maxDiscountAmount: 75000,
          minTherapyCount: 1,
          validUntilIso: '2027-02-28',
          pointsCost: 150,
        ).isMembershipExclusive,
        isTrue,
      );
    });
  });
}
