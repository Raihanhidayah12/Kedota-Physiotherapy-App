import 'package:flutter/foundation.dart';

/// Central feature toggles for staged app releases.
///
/// Current active build (`v2.0.0`) enables Membership, Reward, and loyalty
/// voucher surfaces by default (`true`) so `flutter run` and default builds
/// launch the complete app. Build Release 1 (`v1.0.0` without Membership &
/// Reward) via:
/// `--build-name=1.0.0 --build-number=1 --dart-define=ENABLE_MEMBERSHIP=false --dart-define=ENABLE_REWARD=false`.
class AppFeatureFlags {
  AppFeatureFlags._();

  static const bool defaultMembershipEnabled = bool.fromEnvironment(
    'ENABLE_MEMBERSHIP',
    defaultValue: true,
  );

  static const bool defaultRewardEnabled = bool.fromEnvironment(
    'ENABLE_REWARD',
    defaultValue: true,
  );

  static bool? _testMembershipEnabled;
  static bool? _testRewardEnabled;

  /// Whether the Membership tab and VIP membership flows are enabled.
  static bool get membershipEnabled =>
      _testMembershipEnabled ?? defaultMembershipEnabled;

  /// Whether the Reward tab, point syncing, and voucher catalog are enabled.
  static bool get rewardEnabled =>
      _testRewardEnabled ?? defaultRewardEnabled;

  /// True when either Membership or Reward (including voucher checkout UI)
  /// should be shown to users.
  static bool get anyLoyaltyFeatureEnabled =>
      membershipEnabled || rewardEnabled;

  @visibleForTesting
  static void setTestOverrides({
    bool? membershipEnabled,
    bool? rewardEnabled,
  }) {
    _testMembershipEnabled = membershipEnabled;
    _testRewardEnabled = rewardEnabled;
  }

  @visibleForTesting
  static void resetTestOverrides() {
    _testMembershipEnabled = null;
    _testRewardEnabled = null;
  }
}
