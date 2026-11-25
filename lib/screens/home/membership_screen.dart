import 'package:flutter/material.dart';

import '../../l10n/app_language.dart';
import '../../services/membership_service.dart';
import '../../services/reward_service.dart';
import '../../widgets/payment_methods_picker.dart';
import '../../widgets/staggered_reveal.dart';
import '../../widgets/voucher_ticket_card.dart';
import 'membership_benefit_detail_screen.dart';
import 'membership_payment_screen.dart';
import 'reservation_flow_screen.dart';
import 'voucher_detail_screen.dart';

const _teal = Color(0xFF00A79D);
const _tealDark = Color(0xFF007F78);
const _mintBg = Color(0xFFF6FCFB);
const _mintBorder = Color(0xFFD5EEEC);
const _ink = Color(0xFF0E2C2F);
const _ink2 = Color(0xFF475569);
const _ink3 = Color(0xFF8AA8AC);

/// Konten tab Membership — terhubung langsung ke Supabase melalui [MembershipService].
class MembershipBody extends StatefulWidget {
  const MembershipBody({
    super.key,
    this.membershipService = const MembershipService(),
    this.onSuccessRedirectCompleted,
  });

  final MembershipService membershipService;
  final VoidCallback? onSuccessRedirectCompleted;

  @override
  State<MembershipBody> createState() => _MembershipBodyState();
}

class _MembershipBodyState extends State<MembershipBody>
    with TickerProviderStateMixin {
  MembershipSummary? _summary;
  bool _loading = true;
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
      duration: const Duration(milliseconds: 950),
    );
    _loadMembershipData();
  }

  @override
  void dispose() {
    _headerCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMembershipData() async {
    if (_summary == null && mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final summary = await widget.membershipService.fetchSummary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _loading = false;
        _loadError = null;
      });
      _contentCtrl.forward(from: 0);
    } catch (error) {
      debugPrint('Failed loading Supabase membership summary: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
      _contentCtrl.forward(from: 0);
    }
  }

  Future<void> _openBenefitDetail() async {
    await Navigator.of(context).push(
      buildSmoothRoute(const MembershipBenefitDetailScreen()),
    );
  }

  Future<void> _openPayment(MembershipPlanInfo plan) async {
    await Navigator.of(context).push(
      buildSmoothRoute(
        MembershipPaymentScreen(
          plan: plan,
          membershipService: widget.membershipService,
          onSuccessRedirectCompleted: widget.onSuccessRedirectCompleted,
        ),
      ),
    );
    if (mounted) _loadMembershipData();
  }

  Future<void> _openVoucherDetail(RewardVoucher voucher) async {
    await Navigator.of(context).push(
      buildSmoothRoute(VoucherDetailScreen(voucher: voucher, isOwned: true)),
    );
    if (mounted) _loadMembershipData();
  }

  Future<void> _useBenefitVoucher(RewardVoucher voucher) async {
    await Navigator.of(context).push(
      buildSmoothRoute(ReservationFlowScreen.fromVoucher(voucher)),
    );
    if (mounted) _loadMembershipData();
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final showEarlyFooter =
        !_loading && summary != null && !summary.isActive;

    return Container(
      color: Colors.white,
      child: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadMembershipData,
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
                      child: _buildTabHeader(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeIn,
                    child: _loading
                        ? const Padding(
                            key: ValueKey('mbr-loading'),
                            padding: EdgeInsets.symmetric(vertical: 80),
                            child: Center(
                              child: CircularProgressIndicator(color: _teal),
                            ),
                          )
                        : (summary == null && _loadError != null)
                        ? KeyedSubtree(
                            key: const ValueKey('mbr-error'),
                            child: _buildErrorState(),
                          )
                        : (summary != null && summary.isActive)
                        ? Column(
                            key: ValueKey('mbr-active-${summary.activeMembership?.id}'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _buildActiveContent(summary),
                          )
                        : (summary != null)
                        ? Column(
                            key: const ValueKey('mbr-early'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _buildEarlyStateContent(summary),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
          if (showEarlyFooter)
            StaggeredReveal(
              controller: _contentCtrl,
              index: 4,
              totalItems: 6,
              offset: const Offset(0, 0.25),
              child: PaymentStickyFooterBar(
                primaryText: t(context, 'membershipOnlyPriceLabel').replaceFirst(
                  '{price}',
                  RewardVoucher.formatRupiah(summary.plan.priceAmount),
                ),
                secondaryText: t(
                  context,
                  'membershipDurationDays',
                ).replaceFirst('{days}', '${summary.plan.durationDays}'),
                buttonText: t(context, 'membershipBuyBtn'),
                onPressed: () => _openPayment(summary.plan),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabHeader() {
    return Text(
      t(context, 'membershipTitle'),
      style: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: _ink,
        letterSpacing: -0.3,
      ),
    );
  }

  Widget _buildErrorState() {
    return StaggeredReveal(
      controller: _contentCtrl,
      index: 0,
      totalItems: 2,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
        decoration: BoxDecoration(
          color: _mintBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _mintBorder),
        ),
        child: Column(
          children: [
            const Icon(Icons.cloud_off_rounded, color: _teal, size: 36),
            const SizedBox(height: 10),
            Text(
              t(context, 'membershipLoadError'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _loadMembershipData,
              style: FilledButton.styleFrom(
                backgroundColor: _teal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(t(context, 'retryButton')),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildEarlyStateContent(MembershipSummary summary) {
    final plan = summary.plan;
    return [
      StaggeredReveal(
        controller: _contentCtrl,
        index: 0,
        totalItems: 6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              plan.name,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              plan.subtitle.isNotEmpty
                  ? plan.subtitle
                  : t(context, 'membershipVipSubtitle'),
              style: const TextStyle(fontSize: 12.5, color: _ink2),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      StaggeredReveal(
        controller: _contentCtrl,
        index: 1,
        totalItems: 6,
        child: _buildSavingsPotentialBanner(plan.potentialMonthlySavings),
      ),
      const SizedBox(height: 20),
      StaggeredReveal(
        controller: _contentCtrl,
        index: 2,
        totalItems: 6,
        child: Row(
          children: [
            Expanded(
              child: Text(
                t(context, 'membershipBenefitGridTitle'),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ),
            InkWell(
              onTap: _openBenefitDetail,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t(context, 'membershipViewBenefitDetail'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _teal,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: _teal,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      StaggeredReveal(
        controller: _contentCtrl,
        index: 3,
        totalItems: 6,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _EarlyBenefitCard(
                  icon: Icons.edit_calendar_rounded,
                  title: t(context, 'membershipBenefitFreeApptTitle'),
                  subtitle: t(context, 'membershipBenefitFreeApptDesc'),
                  onTap: _openBenefitDetail,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _EarlyBenefitCard(
                  icon: Icons.local_offer_rounded,
                  title: t(context, 'membershipBenefitFreeShipTitle'),
                  subtitle: t(context, 'membershipBenefitFreeShipDesc'),
                  onTap: _openBenefitDetail,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      StaggeredReveal(
        controller: _contentCtrl,
        index: 4,
        totalItems: 6,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _EarlyBenefitCard(
                  icon: Icons.confirmation_number_rounded,
                  title: t(context, 'membershipBenefitDisc15Title'),
                  subtitle: t(context, 'membershipBenefitDisc15Desc'),
                  onTap: _openBenefitDetail,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _EarlyBenefitCard(
                  icon: Icons.workspace_premium_rounded,
                  title: t(context, 'membershipBenefitRewardTitle'),
                  subtitle: t(context, 'membershipBenefitRewardDesc'),
                  onTap: _openBenefitDetail,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      StaggeredReveal(
        controller: _contentCtrl,
        index: 5,
        totalItems: 6,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF3FAFA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _mintBorder),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 19, color: _teal),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t(context, 'membershipMonthlyRefreshNote'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: _tealDark,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildSavingsPotentialBanner(int potentialSavings) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF6FCFB), Color(0xFFCFF1EE)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD5EEEC)),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -12,
              bottom: -24,
              child: Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: _teal.withValues(alpha: 0.20),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              right: 28,
              top: 10,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _teal.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 72, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(context, 'membershipSavingsBannerLabel'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: RewardVoucher.formatRupiah(potentialSavings),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: _teal,
                            ),
                          ),
                          TextSpan(
                            text: t(context, 'membershipPerMonth'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: _ink2,
                            ),
                          ),
                        ],
                      ),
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

  List<Widget> _buildActiveContent(MembershipSummary summary) {
    final lang = AppLanguageScope.current(context);
    final active = summary.activeMembership;
    final benefits = summary.benefits;
    final totalStages = benefits.length + 3;

    return [
      StaggeredReveal(
        controller: _contentCtrl,
        index: 0,
        totalItems: totalStages,
        child: _buildActiveMemberCard(
          summary,
          active?.formatValidUntil(lang) ?? '-',
        ),
      ),
      const SizedBox(height: 14),
      StaggeredReveal(
        controller: _contentCtrl,
        index: 1,
        totalItems: totalStages,
        child: _buildSavingsProgressCard(
          savedAmount: summary.savedThisMonth,
          progressPercent: summary.savingsProgressPercent,
        ),
      ),
      const SizedBox(height: 20),
      StaggeredReveal(
        controller: _contentCtrl,
        index: 2,
        totalItems: totalStages,
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Expanded(
                child: Text(
                  t(context, 'membershipBenefitSectionTitle'),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.55,
                ),
                child: Text(
                  t(context, 'membershipRenewedMonthlyLabel'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 11.5, color: _ink3),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (benefits.isEmpty)
        StaggeredReveal(
          controller: _contentCtrl,
          index: 3,
          totalItems: totalStages,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
            decoration: BoxDecoration(
              color: _mintBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _mintBorder),
            ),
            child: Text(
              t(context, 'membershipNoActiveBenefits'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: _ink2),
            ),
          ),
        )
      else
        for (var i = 0; i < benefits.length; i++) ...[
          StaggeredReveal(
            controller: _contentCtrl,
            index: 3 + i,
            totalItems: totalStages,
            child: VoucherTicketCard(
              voucher: benefits[i],
              isOwnedMode: true,
              onTap: () => _openVoucherDetail(benefits[i]),
              onActionTap: () => _useBenefitVoucher(benefits[i]),
            ),
          ),
          const SizedBox(height: 12),
        ],
    ];
  }

  Widget _buildActiveMemberCard(
    MembershipSummary summary,
    String validUntilText,
  ) {
    final photoUrl = summary.profilePhotoUrl;
    final hasPhoto = photoUrl != null && photoUrl.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFD5F3F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0F1F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120E2C2F),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: const Color(0xFFDDF5F3),
                backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
                onBackgroundImageError: hasPhoto ? (_, _) {} : null,
                child: hasPhoto
                    ? null
                    : const Icon(Icons.person_rounded, color: _tealDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.plan.name,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: _teal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary.memberName.isNotEmpty
                          ? summary.memberName
                          : t(context, 'membershipDefaultPatientName'),
                      style: const TextStyle(fontSize: 12, color: _ink2),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                Expanded(
                  child: Text(
                    t(context, 'membershipActiveUntilLabel'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: _ink2),
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.58,
                  ),
                  child: Text(
                    validUntilText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _ink2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavingsProgressCard({
    required int savedAmount,
    required int progressPercent,
  }) {
    final normalized = (progressPercent / 100.0).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7F1F1)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0E2C2F),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 850),
        curve: Curves.easeOutCubic,
        builder: (context, tVal, _) {
          final animatedAmount = (savedAmount * tVal).round();
          final animatedPercent = (progressPercent * tVal).round();
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t(context, 'membershipSavedThisMonthLabel'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: _ink2,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        RewardVoucher.formatRupiah(animatedAmount),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: _teal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 54,
                      height: 54,
                      child: CircularProgressIndicator(
                        value: normalized * tVal,
                        strokeWidth: 5.5,
                        backgroundColor: const Color(0xFFE3F4F3),
                        valueColor: const AlwaysStoppedAnimation<Color>(_teal),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Text(
                      '$animatedPercent%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _tealDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EarlyBenefitCard extends StatelessWidget {
  const _EarlyBenefitCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactilePressScale(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE9F2F2)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A0E2C2F),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 28, color: _teal),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _teal,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: _ink2,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
