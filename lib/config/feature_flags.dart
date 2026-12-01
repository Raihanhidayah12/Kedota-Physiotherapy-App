import 'package:flutter/foundation.dart';

/// Central feature toggles for staged app releases.
///
/// Release 1 (`v1.0.0`) hides Membership, Reward, and loyalty voucher surfaces
/// (`false` by default), keeping Beranda, Janji Temu, and Profil clean while
/// preserving all Release 2 implementation intact for toggling back on later
/// via `--dart-define=ENABLE_MEMBERSHIP=true --dart-define=ENABLE_REWARD=true`
/// or flipping defaults here.
class AppFeatureFlags {
  AppFeatureFlags._();

  static const bool defaultMembershipEnabled = bool.fromEnvironment(
    'ENABLE_MEMBERSHIP',
    defaultValue: false,
  );

  static const bool defaultRewardEnabled = bool.fromEnvironment(
    'ENABLE_REWARD',
    defaultValue: false,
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
