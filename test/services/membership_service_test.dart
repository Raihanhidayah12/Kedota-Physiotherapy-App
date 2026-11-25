import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/services/membership_service.dart';

void main() {
  group('MembershipSummary & models', () {
    test('parses Early State summary with VAT calculation', () {
      final summary = MembershipSummary.fromJson({
        'is_active': false,
        'member_name': 'Han',
        'saved_this_month': 0,
        'savings_progress_percent': 0,
        'plan': {
          'code': 'kedota_care_vip',
          'name': 'Kedota Care VIP',
          'subtitle': 'Satu membership untuk layanan Home Care maupun Klinik',
          'price_amount': 399000,
          'tax_percent': 11,
          'tax_amount': 43890,
          'total_amount': 442890,
          'duration_days': 60,
          'potential_monthly_savings': 400000,
        },
        'active_membership': null,
        'benefits': const [],
      });

      expect(summary.isActive, isFalse);
      expect(summary.memberName, 'Han');
      expect(summary.plan.priceAmount, 399000);
      expect(summary.plan.taxAmount, 43890);
      expect(summary.plan.totalAmount, 442890);
      expect(summary.plan.durationDays, 60);
      expect(summary.activeMembership, isNull);
      expect(summary.benefits, isEmpty);
    });

    test('parses Active State summary with savings and benefit usage counts', () {
      final summary = MembershipSummary.fromJson({
        'is_active': true,
        'member_name': 'Han',
        'profile_photo_url': 'https://example.com/avatar.png',
        'saved_this_month': 200000,
        'savings_progress_percent': 50,
        'plan': {
          'code': 'kedota_care_vip',
          'name': 'Kedota Care VIP',
          'subtitle': 'All-in-one',
          'price_amount': 399000,
          'tax_percent': 11,
          'tax_amount': 43890,
          'total_amount': 442890,
          'duration_days': 60,
          'potential_monthly_savings': 400000,
        },
        'active_membership': {
          'id': 'm-1',
          'plan_code': 'kedota_care_vip',
          'status': 'active',
          'payment_method': 'qris',
          'base_price': 399000,
          'tax_amount': 43890,
          'total_amount': 442890,
          'starts_at': '2026-11-26',
          'valid_until': '2027-01-25',
          'current_cycle': 1,
        },
        'benefits': [
          {
            'user_voucher_id': 'uv-free',
            'voucher_id': 'v-free',
            'code': 'KDTMBR_FREE',
            'category': 'therapy',
            'discount_percent': 100,
            'max_discount_amount': 300000,
            'min_therapy_count': 1,
            'max_therapy_count': 1,
            'custom_label': 'Gratis Terapi',
            'points_cost': 1,
            'valid_until': '2027-06-30',
            'status': 'active',
            'source': 'membership',
            'used_count': 0,
            'total_count': 1,
            'remaining_count': 1,
          },
          {
            'user_voucher_id': 'uv-15',
            'voucher_id': 'v-15',
            'code': 'KDTMBR_DISC15',
            'category': 'therapy',
            'discount_percent': 15,
            'max_discount_amount': 50000,
            'min_therapy_count': 1,
            'points_cost': 1,
            'valid_until': '2027-06-30',
            'status': 'active',
            'source': 'membership',
            'used_count': 2,
            'total_count': 5,
            'remaining_count': 3,
          },
        ],
      });

      expect(summary.isActive, isTrue);
      expect(summary.savedThisMonth, 200000);
      expect(summary.savingsProgressPercent, 50);
      expect(
        summary.activeMembership?.formatValidUntil(AppLanguage.id),
        '25 Januari 2027',
      );
      expect(summary.benefits, hasLength(2));
      expect(summary.benefits.first.maxTherapyCount, 1);
      expect(summary.benefits.first.customLabel, 'Gratis Terapi');
      expect(summary.benefits[1].usedCount, 2);
      expect(summary.benefits[1].totalCount, 5);
      expect(summary.benefits[1].remainingCount, 3);
    });
  });

  group('MembershipService RPC calls', () {
    test('calls get_membership_summary and purchase_kedota_membership', () async {
      final calls = <(String, Map<String, dynamic>?)>[];
      final service = MembershipService(
        rpcOverride: (fnName, {params}) async {
          calls.add((fnName, params));
          return {
            'is_active': fnName == 'purchase_kedota_membership',
            'member_name': 'Han',
            'saved_this_month': 0,
            'savings_progress_percent': 0,
            'plan': {
              'code': 'kedota_care_vip',
              'name': 'Kedota Care VIP',
              'subtitle': 'All-in-one',
              'price_amount': 399000,
              'tax_percent': 11,
              'tax_amount': 43890,
              'total_amount': 442890,
              'duration_days': 60,
              'potential_monthly_savings': 400000,
            },
            'active_membership': null,
            'benefits': const [],
          };
        },
      );

      final early = await service.fetchSummary();
      expect(early.isActive, isFalse);

      final purchased = await service.purchaseMembership(paymentMethod: 'ovo');
      expect(purchased.isActive, isTrue);

      expect(calls[0].$1, 'get_membership_summary');
      expect(calls[1].$1, 'purchase_kedota_membership');
      expect(
        calls[1].$2,
        equals({
          'p_payment_method': 'ovo',
          'p_plan_code': 'kedota_care_vip',
        }),
      );
    });
  });
}
