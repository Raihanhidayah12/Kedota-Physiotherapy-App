import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_language.dart';

/// Real database model for a reward voucher from `reward_vouchers` / `user_vouchers`.
class RewardVoucher {
  const RewardVoucher({
    this.userVoucherId,
    required this.voucherId,
    required this.code,
    required this.category,
    required this.discountPercent,
    required this.maxDiscountAmount,
    required this.minTherapyCount,
    this.maxTherapyCount,
    this.customLabel,
    this.requiresMembership = false,
    required this.validUntilIso,
    required this.pointsCost,
    this.remainingQuota = 0,
    this.status = 'active',
    this.source = 'reward',
    this.usedCount = 0,
    this.totalCount = 1,
    this.remainingCount = 1,
  });

  /// Non-null when this voucher belongs to `public.user_vouchers` (owned by user).
  final String? userVoucherId;

  /// UUID of `public.reward_vouchers`.
  final String voucherId;
  final String code;
  final String category; // 'therapy' | 'shipping' | 'membership'
  final int discountPercent;
  final int maxDiscountAmount;
  final int minTherapyCount;
  final int? maxTherapyCount;
  final String? customLabel;
  final bool requiresMembership;
  final String validUntilIso; // YYYY-MM-DD

  /// True for vouchers restricted to active Kedota Care VIP members.
  bool get isMembershipExclusive =>
      requiresMembership || category == 'membership';
  final int pointsCost;
  final int remainingQuota;
  final String status;
  final String source; // 'starter' | 'reward' | 'membership'
  final int usedCount;
  final int totalCount;
  final int remainingCount;

  String get discountText => '$discountPercent%';

  String get maxDiscountLabel => formatRupiah(maxDiscountAmount);

  String formatValidUntil(AppLanguage lang) =>
      formatIsoDate(validUntilIso, lang);

  String subtitleKey() => switch (category) {
    'shipping' => 'voucherDiscountSubShipping',
    'membership' => 'voucherDiscountSubMembership',
    _ => 'voucherDiscountSubTherapy',
  };

  factory RewardVoucher.fromJson(Map<String, dynamic> json) {
    final rawCustomLabel = json['custom_label']?.toString().trim();
    return RewardVoucher(
      userVoucherId: json['user_voucher_id']?.toString(),
      voucherId: (json['voucher_id'] ?? json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      category: (json['category'] ?? 'therapy').toString(),
      discountPercent: parseInt(json['discount_percent']),
      maxDiscountAmount: parseInt(json['max_discount_amount']),
      minTherapyCount: parseInt(json['min_therapy_count'], fallback: 1),
      maxTherapyCount: json['max_therapy_count'] == null
          ? null
          : parseInt(json['max_therapy_count']),
      customLabel: (rawCustomLabel == null || rawCustomLabel.isEmpty)
          ? null
          : rawCustomLabel,
      requiresMembership: json['requires_membership'] == true,
      validUntilIso: (json['valid_until'] ?? '').toString(),
      pointsCost: parseInt(json['points_cost']),
      remainingQuota: parseInt(json['remaining_quota']),
      status: (json['status'] ?? 'active').toString(),
      source: (json['source'] ?? 'reward').toString(),
      usedCount: parseInt(json['used_count']),
      totalCount: parseInt(json['total_count'], fallback: 1),
      remainingCount: parseInt(json['remaining_count'], fallback: 1),
    );
  }

  static int parseInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static String formatRupiah(int amount) {
    final digits = amount.toString();
    final groups = <String>[];
    for (var end = digits.length; end > 0; end -= 3) {
      final start = (end - 3).clamp(0, end);
      groups.insert(0, digits.substring(start, end));
    }
    return 'Rp${groups.join('.')}';
  }

  static String formatIsoDate(String iso, AppLanguage lang) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return _formatDateParts(parsed.year, parsed.month, parsed.day, lang);
  }

  static String _formatDateParts(
    int year,
    int month,
    int day,
    AppLanguage lang,
  ) {
    const monthsId = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    const monthsEn = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final monthName = lang == AppLanguage.en
        ? monthsEn[(month - 1).clamp(0, 11)]
        : monthsId[(month - 1).clamp(0, 11)];
    return '$day $monthName $year';
  }
}

/// Point ledger event from `public.reward_point_events` via `get_reward_point_history`.
class RewardPointEvent {
  const RewardPointEvent({
    required this.id,
    required this.eventType,
    required this.referenceKey,
    required this.pointsDelta,
    required this.description,
    required this.createdAtIso,
  });

  final String id;
  final String eventType;
  final String referenceKey;
  final int pointsDelta;
  final String description;
  final String createdAtIso;

  bool get isEarned => pointsDelta > 0;

  /// Extracts an EMR booking code or redeemed voucher code when present.
  String? get referenceLabel {
    final emrMatch = RegExp(r'EMR-\d{4}-[A-Z0-9]+').firstMatch(description);
    if (emrMatch != null) return emrMatch.group(0);
    if (eventType == 'voucher_redeemed') {
      final cleaned = description
          .replaceFirst(RegExp(r'^Redeemed\s+', caseSensitive: false), '')
          .trim();
      if (cleaned.isNotEmpty) return cleaned;
    }
    return null;
  }

  String formatCreatedAt(AppLanguage lang) {
    final parsed = DateTime.tryParse(createdAtIso)?.toLocal();
    if (parsed == null) return createdAtIso;
    final datePart = RewardVoucher._formatDateParts(
      parsed.year,
      parsed.month,
      parsed.day,
      lang,
    );
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    return '$datePart • $hh:$mm';
  }

  factory RewardPointEvent.fromJson(Map<String, dynamic> json) {
    return RewardPointEvent(
      id: (json['id'] ?? '').toString(),
      eventType: (json['event_type'] ?? 'adjustment').toString(),
      referenceKey: (json['reference_key'] ?? '').toString(),
      pointsDelta: RewardVoucher.parseInt(json['points_delta']),
      description: (json['description'] ?? '').toString(),
      createdAtIso: (json['created_at'] ?? '').toString(),
    );
  }
}

/// Complete database-backed state for the Reward tab.
class RewardSummary {
  const RewardSummary({
    required this.pointsBalance,
    required this.completedSessions,
    required this.tier,
    required this.nextTier,
    required this.sessionsToNextTier,
    required this.tierValidUntilIso,
    this.hasActiveMembership = false,
    required this.catalog,
    required this.ownedVouchers,
  });

  final int pointsBalance;
  final int completedSessions;
  final String tier; // 'bronze' | 'silver' | 'gold' | 'platinum'
  final String nextTier;
  final int sessionsToNextTier;
  final String tierValidUntilIso;
  final bool hasActiveMembership;
  final List<RewardVoucher> catalog;
  final List<RewardVoucher> ownedVouchers;

  factory RewardSummary.fromJson(Map<String, dynamic> json) {
    final rawCatalog = (json['catalog'] as List?) ?? const [];
    final rawOwned = (json['owned_vouchers'] as List?) ?? const [];

    return RewardSummary(
      pointsBalance: RewardVoucher.parseInt(json['points_balance']),
      completedSessions: RewardVoucher.parseInt(json['completed_sessions']),
      tier: (json['tier'] ?? 'bronze').toString(),
      nextTier: (json['next_tier'] ?? 'silver').toString(),
      sessionsToNextTier: RewardVoucher.parseInt(json['sessions_to_next_tier']),
      tierValidUntilIso: (json['tier_valid_until'] ?? '2027-01-10').toString(),
      hasActiveMembership: json['has_active_membership'] == true,
      catalog: rawCatalog
          .map((e) => RewardVoucher.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      ownedVouchers: rawOwned
          .map((e) => RewardVoucher.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

/// Validation outcome from `validate_booking_referral` RPC.
class ReferralValidationResult {
  const ReferralValidationResult({
    required this.valid,
    this.code = '',
    this.discountPercent = 0,
    this.maxDiscountAmount = 0,
    this.reason,
  });

  final bool valid;
  final String code;
  final int discountPercent;
  final int maxDiscountAmount;
  final String? reason;

  factory ReferralValidationResult.fromJson(Map<String, dynamic> json) {
    return ReferralValidationResult(
      valid: json['valid'] == true,
      code: (json['code'] ?? '').toString(),
      discountPercent: RewardVoucher.parseInt(json['discount_percent']),
      maxDiscountAmount: RewardVoucher.parseInt(json['max_discount_amount']),
      reason: json['reason']?.toString(),
    );
  }
}

class RewardService {
  const RewardService({this.rpcOverride});

  @visibleForTesting
  final Future<dynamic> Function(String fnName, {Map<String, dynamic>? params})?
  rpcOverride;

  Future<dynamic> _callRpc(String fnName, {Map<String, dynamic>? params}) {
    if (rpcOverride != null) {
      return rpcOverride!(fnName, params: params);
    }
    final client = Supabase.instance.client;
    return client.rpc(fnName, params: params);
  }

  /// Fetches live synced points, loyalty tier, redeemable catalog (with real stock),
  /// and user-owned active vouchers from PostgreSQL RPC `get_reward_summary`.
  Future<RewardSummary> fetchSummary() async {
    final res = await _callRpc('get_reward_summary');
    if (res is Map<String, dynamic>) {
      return RewardSummary.fromJson(res);
    }
    if (res is Map) {
      return RewardSummary.fromJson(Map<String, dynamic>.from(res));
    }
    throw StateError('Unexpected get_reward_summary response: $res');
  }

  /// Fetches synced point history events from `get_reward_point_history`.
  Future<List<RewardPointEvent>> fetchPointHistory() async {
    final res = await _callRpc('get_reward_point_history');
    if (res is List) {
      return res
          .whereType<Map>()
          .map(
            (e) => RewardPointEvent.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    }
    throw StateError('Unexpected get_reward_point_history response: $res');
  }

  /// Atomically redeems [voucherId] on the server via `redeem_reward_voucher`.
  Future<void> redeemVoucher(String voucherId) async {
    await _callRpc(
      'redeem_reward_voucher',
      params: {'p_voucher_id': voucherId},
    );
  }

  /// Credits/revokes +10 daily independent task points on the server cleanly.
  Future<int?> syncDailyTaskPoints({
    required int taskIndex,
    required bool completed,
  }) async {
    try {
      final res = await _callRpc(
        'sync_daily_task_points',
        params: {'p_task_index': taskIndex, 'p_completed': completed},
      );
      if (res is num) return res.toInt();
      return int.tryParse(res?.toString() ?? '');
    } catch (error) {
      debugPrint('Daily task points sync skipped: $error');
      return null;
    }
  }

  /// Marks an owned voucher (`user_vouchers.id`) as used for an appointment.
  Future<bool> consumeVoucherForAppointment({
    required String userVoucherId,
    required String appointmentId,
  }) async {
    final res = await _callRpc(
      'consume_user_voucher_for_appointment',
      params: {
        'p_user_voucher_id': userVoucherId,
        'p_appointment_id': appointmentId,
      },
    );
    return res == true;
  }

  /// Validates a friend's Kedota referral code via `validate_booking_referral`.
  Future<ReferralValidationResult> validateReferralCode(String code) async {
    final res = await _callRpc(
      'validate_booking_referral',
      params: {'p_code': code.trim().toUpperCase()},
    );
    if (res is Map) {
      return ReferralValidationResult.fromJson(
        Map<String, dynamic>.from(res),
      );
    }
    return const ReferralValidationResult(valid: false, reason: 'invalid');
  }

  /// Calculates actual Rupiah discount for a booking, enforcing voucher
  /// category eligibility and `minTherapyCount` / `maxDiscountAmount` caps.
  static int computeVoucherDiscount({
    required RewardVoucher voucher,
    required int basePrice,
    required int travelFee,
    required int sessionCount,
    required bool isHomeCare,
  }) {
    if (sessionCount < voucher.minTherapyCount) return 0;
    if (voucher.maxTherapyCount != null &&
        sessionCount > voucher.maxTherapyCount!) {
      return 0;
    }

    if (voucher.category == 'shipping') {
      if (!isHomeCare || travelFee <= 0) return 0;
      final raw = (travelFee * voucher.discountPercent) ~/ 100;
      final capped = voucher.maxDiscountAmount > 0
          ? raw.clamp(0, voucher.maxDiscountAmount)
          : raw;
      return capped.clamp(0, travelFee);
    }

    if (voucher.category == 'therapy') {
      if (basePrice <= 0) return 0;
      final raw = (basePrice * voucher.discountPercent) ~/ 100;
      final capped = voucher.maxDiscountAmount > 0
          ? raw.clamp(0, voucher.maxDiscountAmount)
          : raw;
      return capped.clamp(0, basePrice);
    }

    return 0;
  }
}
