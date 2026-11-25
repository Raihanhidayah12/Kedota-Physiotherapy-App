import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_language.dart';
import 'reward_service.dart';

/// Plan definition from `public.membership_plans`.
class MembershipPlanInfo {
  const MembershipPlanInfo({
    required this.code,
    required this.name,
    required this.subtitle,
    required this.priceAmount,
    required this.taxPercent,
    required this.taxAmount,
    required this.totalAmount,
    required this.durationDays,
    required this.potentialMonthlySavings,
  });

  final String code;
  final String name;
  final String subtitle;
  final int priceAmount;
  final int taxPercent;
  final int taxAmount;
  final int totalAmount;
  final int durationDays;
  final int potentialMonthlySavings;

  factory MembershipPlanInfo.fromJson(Map<String, dynamic> json) {
    final price = RewardVoucher.parseInt(
      json['price_amount'],
      fallback: 399000,
    );
    final taxPct = RewardVoucher.parseInt(json['tax_percent'], fallback: 11);
    final taxAmt = RewardVoucher.parseInt(
      json['tax_amount'],
      fallback: ((price * taxPct) / 100).round(),
    );
    return MembershipPlanInfo(
      code: (json['code'] ?? 'kedota_care_vip').toString(),
      name: (json['name'] ?? 'Kedota Care VIP').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      priceAmount: price,
      taxPercent: taxPct,
      taxAmount: taxAmt,
      totalAmount: RewardVoucher.parseInt(
        json['total_amount'],
        fallback: price + taxAmt,
      ),
      durationDays: RewardVoucher.parseInt(json['duration_days'], fallback: 60),
      potentialMonthlySavings: RewardVoucher.parseInt(
        json['potential_monthly_savings'],
        fallback: 400000,
      ),
    );
  }
}

/// Active membership subscription row from `public.user_memberships`.
class ActiveMembershipInfo {
  const ActiveMembershipInfo({
    required this.id,
    required this.planCode,
    required this.status,
    required this.paymentMethod,
    required this.basePrice,
    required this.taxAmount,
    required this.totalAmount,
    required this.startsAtIso,
    required this.validUntilIso,
    required this.currentCycle,
  });

  final String id;
  final String planCode;
  final String status;
  final String paymentMethod;
  final int basePrice;
  final int taxAmount;
  final int totalAmount;
  final String startsAtIso;
  final String validUntilIso;
  final int currentCycle;

  String formatValidUntil(AppLanguage lang) =>
      RewardVoucher.formatIsoDate(validUntilIso, lang);

  factory ActiveMembershipInfo.fromJson(Map<String, dynamic> json) {
    return ActiveMembershipInfo(
      id: (json['id'] ?? '').toString(),
      planCode: (json['plan_code'] ?? 'kedota_care_vip').toString(),
      status: (json['status'] ?? 'active').toString(),
      paymentMethod: (json['payment_method'] ?? 'qris').toString(),
      basePrice: RewardVoucher.parseInt(json['base_price']),
      taxAmount: RewardVoucher.parseInt(json['tax_amount']),
      totalAmount: RewardVoucher.parseInt(json['total_amount']),
      startsAtIso: (json['starts_at'] ?? '').toString(),
      validUntilIso: (json['valid_until'] ?? '').toString(),
      currentCycle: RewardVoucher.parseInt(json['current_cycle'], fallback: 1),
    );
  }
}

/// Complete live state for the Membership tab returned by `get_membership_summary`.
class MembershipSummary {
  const MembershipSummary({
    required this.isActive,
    required this.memberName,
    this.profilePhotoUrl,
    required this.savedThisMonth,
    required this.savingsProgressPercent,
    required this.plan,
    this.activeMembership,
    required this.benefits,
  });

  final bool isActive;
  final String memberName;
  final String? profilePhotoUrl;
  final int savedThisMonth;
  final int savingsProgressPercent;
  final MembershipPlanInfo plan;
  final ActiveMembershipInfo? activeMembership;
  final List<RewardVoucher> benefits;

  factory MembershipSummary.fromJson(Map<String, dynamic> json) {
    final rawPlan = json['plan'] is Map
        ? Map<String, dynamic>.from(json['plan'] as Map)
        : <String, dynamic>{};
    final rawActive = json['active_membership'];
    final rawBenefits = (json['benefits'] as List?) ?? const [];

    return MembershipSummary(
      isActive: json['is_active'] == true,
      memberName: (json['member_name'] ?? 'Pasien Kedota').toString(),
      profilePhotoUrl: json['profile_photo_url']?.toString(),
      savedThisMonth: RewardVoucher.parseInt(json['saved_this_month']),
      savingsProgressPercent: RewardVoucher.parseInt(
        json['savings_progress_percent'],
      ).clamp(0, 100),
      plan: MembershipPlanInfo.fromJson(rawPlan),
      activeMembership: rawActive is Map
          ? ActiveMembershipInfo.fromJson(Map<String, dynamic>.from(rawActive))
          : null,
      benefits: rawBenefits
          .map((e) => RewardVoucher.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class MembershipService {
  const MembershipService({this.rpcOverride});

  @visibleForTesting
  final Future<dynamic> Function(String fnName, {Map<String, dynamic>? params})?
  rpcOverride;

  Future<dynamic> _callRpc(String fnName, {Map<String, dynamic>? params}) {
    if (rpcOverride != null) {
      return rpcOverride!(fnName, params: params);
    }
    return Supabase.instance.client.rpc(fnName, params: params);
  }

  /// Fetches live membership plan pricing, active subscription, real monthly
  /// savings from `appointments`, and active monthly benefit vouchers.
  Future<MembershipSummary> fetchSummary() async {
    final res = await _callRpc('get_membership_summary');
    if (res is Map) {
      return MembershipSummary.fromJson(Map<String, dynamic>.from(res));
    }
    throw StateError('Unexpected get_membership_summary response: $res');
  }

  /// Purchases a membership plan and immediately issues Cycle 1 monthly
  /// benefit vouchers inside PostgreSQL via `purchase_kedota_membership`.
  Future<MembershipSummary> purchaseMembership({
    required String paymentMethod,
    String planCode = 'kedota_care_vip',
  }) async {
    final res = await _callRpc(
      'purchase_kedota_membership',
      params: {'p_payment_method': paymentMethod, 'p_plan_code': planCode},
    );
    if (res is Map) {
      return MembershipSummary.fromJson(Map<String, dynamic>.from(res));
    }
    throw StateError('Unexpected purchase_kedota_membership response: $res');
  }
}
