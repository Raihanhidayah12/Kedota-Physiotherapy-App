import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_language.dart';
import '../../services/reward_service.dart';
import '../../utils/app_snackbar.dart';
import '../../widgets/custom_bottom_sheet.dart';
import '../../widgets/kedota_crown_icon.dart';
import '../../widgets/staggered_reveal.dart';
import '../../widgets/voucher_ticket_card.dart';
import 'main_screen.dart';
import 'point_history_screen.dart';
import 'reservation_flow_screen.dart';
import 'voucher_detail_screen.dart';

const _teal = Color(0xFF00A79D);
const _mintBg = Color(0xFFF6FCFB);
const _mintPill = Color(0xFFE0F5F3);
const _mintBorder = Color(0xFFD5EEEC);
const _greyPill = Color(0xFFF1F4F6);
const _ink = Color(0xFF0E2C2F);
const _ink2 = Color(0xFF475569);
const _ink3 = Color(0xFF94A3B8);

/// Konten tab Reward — 100% terhubung ke database Supabase melalui [RewardService].
class RewardBody extends StatefulWidget {
  const RewardBody({
    super.key,
    this.rewardService = const RewardService(),
    this.onNavigateToMembershipTab,
  });

  final RewardService rewardService;
  final VoidCallback? onNavigateToMembershipTab;

  @override
  State<RewardBody> createState() => _RewardBodyState();
}

class _RewardBodyState extends State<RewardBody>
    with TickerProviderStateMixin {
  int _mainSegmentIndex = 0; // 0 = Voucher Saya, 1 = Penukaran Voucher
  int _subTabIndex = 0; // 0 = Terapi, 1 = Ongkir, 2 = Membership (redeem only)

  RewardSummary? _summary;
  bool _loading = true;
  bool _redeeming = false;
  String? _loadError;

  late AnimationController _headerCtrl;
  late Animation<double> _headerFade;
  late Animation<Offset> _headerSlide;

  late AnimationController _contentCtrl;

  @override
  void initState() {
    super.initState();
    _headerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..forward();
    _headerFade = CurvedAnimation(parent: _headerCtrl, curve: Curves.easeOut);
    _headerSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _headerCtrl, curve: Curves.easeOutCubic));

    _contentCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _loadRewardData();
  }

  @override
  void dispose() {
    _headerCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRewardData() async {
    if (mounted) {
      setState(() {
        _loading = _summary == null;
        _loadError = null;
      });
    }
    try {
      final summary = await widget.rewardService.fetchSummary();
      if (!mounted) return;
      final isFirstLoad = _summary == null;
      setState(() {
        _summary = summary;
        _loading = false;
        _loadError = null;
        if (_mainSegmentIndex == 0 &&
            _subTabIndex > 1 &&
            !_showOwnedMembershipTab) {
          _subTabIndex = 0;
        }
      });
      if (isFirstLoad) {
        _contentCtrl.forward(from: 0);
      }
    } catch (error) {
      debugPrint('Failed loading Supabase reward summary: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
      _contentCtrl.forward(from: 0);
    }
  }

  bool get _showOwnedMembershipTab =>
      (_summary?.hasActiveMembership ?? false) ||
      (_summary?.ownedVouchers.any((v) => v.category == 'membership') ?? false);

  String _activeCategory() {
    return switch (_subTabIndex) {
      1 => 'shipping',
      2 => (_mainSegmentIndex == 1 || _showOwnedMembershipTab)
          ? 'membership'
          : 'therapy',
      _ => 'therapy',
    };
  }

  List<RewardVoucher> get _visibleVouchers {
    final summary = _summary;
    if (summary == null) return const [];
    final category = _activeCategory();
    if (_mainSegmentIndex == 0) {
      return summary.ownedVouchers
          .where((v) => v.category == category)
          .toList();
    }
    return summary.catalog.where((v) => v.category == category).toList();
  }

  void _goToMembershipTab() {
    if (widget.onNavigateToMembershipTab != null) {
      widget.onNavigateToMembershipTab!();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      buildSmoothRoute(
        const MainScreen(initialIndex: MainScreen.tabMembership),
      ),
      (route) => false,
    );
  }

  Future<void> _promptMembershipActivation() async {
    final goToMembership = await CustomBottomSheet.show<bool>(
      context,
      type: BottomSheetType.info,
      title: t(context, 'rewardMembershipRequiredTitle'),
      subtitle: t(context, 'rewardMembershipRequiredDesc'),
      secondaryButtonText: t(context, 'membershipCancelBtn'),
      onSecondaryPressed: () => Navigator.of(context).pop(false),
      primaryButtonText: t(context, 'rewardGoToMembershipBtn'),
      onPrimaryPressed: () => Navigator.of(context).pop(true),
    );
    if (goToMembership == true && mounted) {
      _goToMembershipTab();
    }
  }

  Future<void> _redeemVoucher(RewardVoucher voucher) async {
    final summary = _summary;
    if (_redeeming || summary == null) return;
    if (voucher.remainingQuota <= 0) return;

    if (voucher.isMembershipExclusive && !summary.hasActiveMembership) {
      await _promptMembershipActivation();
      return;
    }

    if (summary.pointsBalance < voucher.pointsCost) {
      final missing = voucher.pointsCost - summary.pointsBalance;
      showAppSnackBar(
        context,
        t(
          context,
          'rewardInsufficientPointsMsg',
        ).replaceFirst('{pts}', '$missing'),
        type: AppSnackBarType.warning,
      );
      return;
    }

    final title = '${t(context, 'rewardDiscountLabel')} ${voucher.discountText}';
    final confirmed = await CustomBottomSheet.show<bool>(
      context,
      type: BottomSheetType.info,
      title: t(context, 'rewardConfirmRedeemTitle'),
      subtitle: t(context, 'rewardConfirmRedeemDesc')
          .replaceFirst('{pts}', '${voucher.pointsCost}')
          .replaceFirst('{title}', title),
      secondaryButtonText: t(context, 'membershipCancelBtn'),
      onSecondaryPressed: () => Navigator.of(context).pop(false),
      primaryButtonText: t(context, 'rewardRedeemBtn'),
      onPrimaryPressed: () => Navigator.of(context).pop(true),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _redeeming = true);
    try {
      await widget.rewardService.redeemVoucher(voucher.voucherId);
      await _loadRewardData();
      if (!mounted) return;
      showAppSnackBar(
        context,
        t(context, 'rewardRedeemSuccess').replaceFirst('{title}', title),
        type: AppSnackBarType.success,
      );
    } catch (error) {
      debugPrint('Voucher redemption failed: $error');
      if (!mounted) return;
      showAppSnackBar(
        context,
        error.toString(),
        type: AppSnackBarType.error,
      );
    } finally {
      if (mounted) setState(() => _redeeming = false);
    }
  }

  Future<void> _openDetail(RewardVoucher voucher, {required bool isOwned}) async {
    final summary = _summary;
    final membershipLocked =
        !isOwned &&
        summary != null &&
        voucher.isMembershipExclusive &&
        !summary.hasActiveMembership;
    final canRedeem =
        !isOwned &&
        !membershipLocked &&
        summary != null &&
        voucher.remainingQuota > 0 &&
        summary.pointsBalance >= voucher.pointsCost;

    await Navigator.of(context).push(
      buildSmoothRoute(
        VoucherDetailScreen(
          voucher: voucher,
          isOwned: isOwned,
          canRedeem: canRedeem,
          requiresMembershipActivation: membershipLocked,
          onActivateMembership: membershipLocked ? _goToMembershipTab : null,
          onRedeem: (isOwned || membershipLocked)
              ? null
              : () => _redeemVoucher(voucher),
        ),
      ),
    );
    if (mounted) _loadRewardData();
  }

  Future<void> _openPointHistory() async {
    await Navigator.of(context).push(
      buildSmoothRoute(
        PointHistoryScreen(
          initialBalance: _summary?.pointsBalance ?? 0,
          rewardService: widget.rewardService,
        ),
      ),
    );
    if (mounted) _loadRewardData();
  }

  Future<void> _useOwnedVoucher(RewardVoucher voucher) async {
    if (voucher.category == 'membership') {
      await Clipboard.setData(ClipboardData(text: voucher.code));
      if (!mounted) return;
      showAppSnackBar(
        context,
        t(context, 'rewardCodeCopied').replaceFirst('{code}', voucher.code),
        type: AppSnackBarType.success,
      );
      return;
    }

    await Navigator.of(context).push(
      buildSmoothRoute(ReservationFlowScreen.fromVoucher(voucher)),
    );
    if (mounted) _loadRewardData();
  }

  @override
  Widget build(BuildContext context) {
    final vouchers = _visibleVouchers;

    return Container(
      color: Colors.white,
      child: RefreshIndicator(
        onRefresh: _loadRewardData,
        color: _teal,
        backgroundColor: Colors.white,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            FadeTransition(
              opacity: _headerFade,
              child: SlideTransition(
                position: _headerSlide,
                child: _buildTopBar(),
              ),
            ),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeIn,
              child: _loading
                  ? const Padding(
                      key: ValueKey('reward-loading'),
                      padding: EdgeInsets.symmetric(vertical: 80),
                      child: Center(
                        child: CircularProgressIndicator(color: _teal),
                      ),
                    )
                  : (_summary == null && _loadError != null)
                  ? KeyedSubtree(
                      key: const ValueKey('reward-error'),
                      child: _buildErrorState(),
                    )
                  : Column(
                      key: const ValueKey('reward-loaded'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StaggeredReveal(
                          controller: _contentCtrl,
                          index: 0,
                          totalItems: 5,
                          child: _buildTierBannerCard(_summary!),
                        ),
                        const SizedBox(height: 22),
                        StaggeredReveal(
                          controller: _contentCtrl,
                          index: 1,
                          totalItems: 5,
                          child: _buildVoucherHeader(),
                        ),
                        const SizedBox(height: 14),
                        StaggeredReveal(
                          controller: _contentCtrl,
                          index: 2,
                          totalItems: 5,
                          child: _buildMainSegmentToggle(),
                        ),
                        const SizedBox(height: 16),
                        StaggeredReveal(
                          controller: _contentCtrl,
                          index: 3,
                          totalItems: 5,
                          child: _buildSubCategoryTabs(),
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.04),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: vouchers.isEmpty
                              ? KeyedSubtree(
                                  key: ValueKey(
                                    'empty-$_mainSegmentIndex-$_subTabIndex',
                                  ),
                                  child: _buildEmptyVoucherState(),
                                )
                              : Column(
                                  key: ValueKey(
                                    'list-$_mainSegmentIndex-$_subTabIndex-${vouchers.length}',
                                  ),
                                  children: [
                                    for (var i = 0; i < vouchers.length; i++) ...[
                                      StaggeredReveal(
                                        controller: _contentCtrl,
                                        index: (4 + i).clamp(0, 7),
                                        totalItems: 8,
                                        child: _buildVoucherTicketItem(
                                          vouchers[i],
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                  ],
                                ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Expanded(
          child: Text(
            t(context, 'rewardTitle'),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: _ink,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(width: 12),
        TactilePressScale(
          pressedScale: 0.96,
          child: Material(
            color: _mintPill,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: _openPointHistory,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _mintBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      size: 15,
                      color: Color(0xFF007F78),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      t(context, 'rewardPointHistoryBtn'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF007F78),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: _mintBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _mintBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: _teal, size: 36),
          const SizedBox(height: 12),
          Text(
            t(context, 'rewardLoadError'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loadRewardData,
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: Text(t(context, 'retry')),
            style: FilledButton.styleFrom(
              backgroundColor: _teal,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _tierKey(String tier) => switch (tier) {
    'platinum' => 'rewardTierPlatinum',
    'gold' => 'rewardTierGold',
    'silver' => 'rewardTierSilver',
    _ => 'rewardTierBronze',
  };

  Widget _buildTierBannerCard(RewardSummary summary) {
    final lang = AppLanguageScope.current(context);
    final tier = summary.tier;
    final nextTierKey = _tierKey(summary.nextTier);
    final tierKey = _tierKey(tier);
    final completed = summary.completedSessions;

    final (
      double progress,
      List<Color> gradient,
      Color titleColor,
      Color trackColor,
      Color fillColor,
    ) = switch (tier) {
      'platinum' => (
        1.0,
        const [Color(0xFFF3FBFA), Color(0xFFD0EFEA), Color(0xFF007F78)],
        const Color(0xFF005C56),
        const Color(0xFFD5E9E7),
        const Color(0xFF007F78),
      ),
      'gold' => (
        (completed / 8).clamp(0.45, 0.94),
        const [Color(0xFFFFFDF5), Color(0xFFF7E5AC), Color(0xFFC89116)],
        const Color(0xFF7B5400),
        const Color(0xFFEBE2C5),
        const Color(0xFF8C6200),
      ),
      'silver' => (
        (completed / 5).clamp(0.35, 0.9),
        const [Color(0xFFF8FAFC), Color(0xFFDDE4EC), Color(0xFF7B8FA1)],
        const Color(0xFF334155),
        const Color(0xFFDFE5EC),
        const Color(0xFF475569),
      ),
      _ => (
        ((completed + 1) / 3).clamp(0.3, 0.8),
        const [Color(0xFFFFFBF4), Color(0xFFF2DEC7), Color(0xFFBC7430)],
        const Color(0xFF7A4414),
        const Color(0xFFE8DFD4),
        const Color(0xFF6B3E14),
      ),
    };

    final bottomLeft = summary.sessionsToNextTier <= 0
        ? t(
            context,
            'rewardMaxTierReached',
          ).replaceFirst('{tier}', t(context, tierKey))
        : t(context, 'rewardNextTierProgress')
              .replaceFirst('{count}', '${summary.sessionsToNextTier}')
              .replaceFirst('{tier}', t(context, nextTierKey));

    final validUntilText = RewardVoucher.formatIsoDate(
      summary.tierValidUntilIso,
      lang,
    );

    return TactilePressScale(
      pressedScale: 0.985,
      child: GestureDetector(
        onTap: _openPointHistory,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          stops: const [0.0, 0.45, 1.0],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fillColor.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: fillColor.withValues(alpha: 0.14),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                t(context, tierKey),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: titleColor,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: titleColor.withValues(alpha: 0.18),
                  ),
                ),
                child: Text(
                  t(context, 'rewardStatusActiveBadge'),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: summary.pointsBalance),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, animatedPoints, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$animatedPoints ${t(context, 'rewardPointsUnit')}',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: _ink.withValues(alpha: 0.88),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: titleColor.withValues(alpha: 0.72),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress),
            duration: const Duration(milliseconds: 750),
            curve: Curves.easeOutCubic,
            builder: (context, animatedProgress, _) => ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: animatedProgress,
                minHeight: 7,
                backgroundColor: trackColor,
                valueColor: AlwaysStoppedAnimation<Color>(fillColor),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  bottomLeft,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: titleColor.withValues(alpha: 0.9),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                t(
                  context,
                  'rewardValidUntilShort',
                ).replaceFirst('{date}', validUntilText),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    ),
    );
  }

  Widget _buildVoucherHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t(context, 'rewardVoucherHeading'),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          t(context, 'rewardVoucherSubheading'),
          style: const TextStyle(fontSize: 11.5, color: _ink2),
        ),
      ],
    );
  }

  Widget _buildMainSegmentToggle() {
    return Row(
      children: [
        Expanded(
          child: _segmentPill(
            label: t(context, 'rewardTabOwnVoucher'),
            active: _mainSegmentIndex == 0,
            onTap: () => setState(() {
              _mainSegmentIndex = 0;
              if (_subTabIndex > 1 && !_showOwnedMembershipTab) {
                _subTabIndex = 0;
              }
            }),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _segmentPill(
            label: t(context, 'rewardTabRedeemVoucher'),
            active: _mainSegmentIndex == 1,
            onTap: () => setState(() => _mainSegmentIndex = 1),
          ),
        ),
      ],
    );
  }

  Widget _segmentPill({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: active ? _mintPill : _greyPill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                color: active ? _teal : _ink2,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubCategoryTabs() {
    final showMembershipTab = _mainSegmentIndex == 1 || _showOwnedMembershipTab;
    final items = <({IconData? icon, bool useCrown, String labelKey})>[
      (
        icon: Icons.confirmation_number_rounded,
        useCrown: false,
        labelKey: 'rewardSubTabTherapy',
      ),
      (
        icon: Icons.local_offer_rounded,
        useCrown: false,
        labelKey: 'rewardSubTabShipping',
      ),
      if (showMembershipTab)
        (icon: null, useCrown: true, labelKey: 'rewardSubTabMembership'),
    ];

    return Row(
      children: List.generate(items.length, (i) {
        final item = items[i];
        final active = _subTabIndex == i;
        final color = active ? _teal : _ink3;
        return Expanded(
          child: InkWell(
            onTap: () => setState(() => _subTabIndex = i),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item.useCrown)
                    KedotaCrownIcon(color: color, size: 22)
                  else
                    Icon(item.icon, size: 22, color: color),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      t(context, item.labelKey),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 2.5,
                    width: active ? 76 : 0,
                    decoration: BoxDecoration(
                      color: _teal,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildEmptyVoucherState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: _mintBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _mintBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.confirmation_number_outlined, color: _teal, size: 32),
          const SizedBox(height: 10),
          Text(
            t(context, 'rewardNoVouchersYet'),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            t(context, 'rewardNoVouchersDesc'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: _ink2),
          ),
        ],
      ),
    );
  }

  Widget _buildVoucherTicketItem(RewardVoucher voucher) {
    final isOwnedMode = _mainSegmentIndex == 0;
    return VoucherTicketCard(
      voucher: voucher,
      isOwnedMode: isOwnedMode,
      onTap: () => _openDetail(voucher, isOwned: isOwnedMode),
      onActionTap: () {
        if (isOwnedMode) {
          _useOwnedVoucher(voucher);
        } else if (voucher.remainingQuota > 0) {
          _redeemVoucher(voucher);
        }
      },
    );
  }
}
