import 'package:flutter/material.dart';

import '../../l10n/app_language.dart';
import '../../services/reward_service.dart';
import '../../widgets/staggered_reveal.dart';

const _teal = Color(0xFF00A79D);
const _tealDark = Color(0xFF007F78);
const _mintBg = Color(0xFFF6FCFB);
const _mintPill = Color(0xFFE0F5F3);
const _mintBorder = Color(0xFFD5EEEC);
const _ink = Color(0xFF0E2C2F);
const _ink2 = Color(0xFF475569);
const _ink3 = Color(0xFF94A3B8);

/// Database-backed point transaction history screen (`get_reward_point_history`).
class PointHistoryScreen extends StatefulWidget {
  const PointHistoryScreen({
    super.key,
    this.initialBalance = 0,
    this.rewardService = const RewardService(),
  });

  final int initialBalance;
  final RewardService rewardService;

  @override
  State<PointHistoryScreen> createState() => _PointHistoryScreenState();
}

class _PointHistoryScreenState extends State<PointHistoryScreen>
    with SingleTickerProviderStateMixin {
  int _filterIndex = 0; // 0 = All, 1 = Earned, 2 = Spent
  late int _balance;
  List<RewardPointEvent>? _events;
  bool _loading = true;
  String? _loadError;

  late final AnimationController _contentCtrl;

  @override
  void initState() {
    super.initState();
    _balance = widget.initialBalance;
    _contentCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _loadData();
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _loading = _events == null;
        _loadError = null;
      });
    }
    try {
      final events = await widget.rewardService.fetchPointHistory();
      int? freshBalance;
      try {
        final summary = await widget.rewardService.fetchSummary();
        freshBalance = summary.pointsBalance;
      } catch (_) {}

      if (!mounted) return;
      final isFirstLoad = _events == null;
      setState(() {
        _events = events;
        if (freshBalance != null) {
          _balance = freshBalance;
        }
        _loading = false;
        _loadError = null;
      });
      if (isFirstLoad) {
        _contentCtrl.forward(from: 0);
      }
    } catch (error) {
      debugPrint('Failed loading Supabase point history: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
      _contentCtrl.forward(from: 0);
    }
  }

  List<RewardPointEvent> get _visibleEvents {
    final all = _events ?? const [];
    return switch (_filterIndex) {
      1 => all.where((e) => e.pointsDelta > 0).toList(),
      2 => all.where((e) => e.pointsDelta < 0).toList(),
      _ => all,
    };
  }

  int get _totalEarned => (_events ?? const [])
      .where((e) => e.pointsDelta > 0)
      .fold(0, (sum, e) => sum + e.pointsDelta);

  int get _totalSpent => (_events ?? const [])
      .where((e) => e.pointsDelta < 0)
      .fold(0, (sum, e) => sum + e.pointsDelta.abs());

  @override
  Widget build(BuildContext context) {
    final visible = _visibleEvents;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadData,
                color: _teal,
                backgroundColor: Colors.white,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      child: _loading
                          ? const Padding(
                              key: ValueKey('pts-loading'),
                              padding: EdgeInsets.symmetric(vertical: 90),
                              child: Center(
                                child: CircularProgressIndicator(color: _teal),
                              ),
                            )
                          : (_events == null && _loadError != null)
                          ? KeyedSubtree(
                              key: const ValueKey('pts-error'),
                              child: _buildErrorState(),
                            )
                          : Column(
                              key: const ValueKey('pts-loaded'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                StaggeredReveal(
                                  controller: _contentCtrl,
                                  index: 0,
                                  totalItems: 4,
                                  child: _buildBalanceSummaryCard(),
                                ),
                                const SizedBox(height: 16),
                                StaggeredReveal(
                                  controller: _contentCtrl,
                                  index: 1,
                                  totalItems: 4,
                                  child: _buildFilterBar(),
                                ),
                                const SizedBox(height: 16),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder: (child, anim) =>
                                      FadeTransition(
                                        opacity: anim,
                                        child: SlideTransition(
                                          position: Tween<Offset>(
                                            begin: const Offset(0, 0.03),
                                            end: Offset.zero,
                                          ).animate(anim),
                                          child: child,
                                        ),
                                      ),
                                  child: visible.isEmpty
                                      ? KeyedSubtree(
                                          key: ValueKey('empty-$_filterIndex'),
                                          child: _buildEmptyState(),
                                        )
                                      : Column(
                                          key: ValueKey(
                                            'list-$_filterIndex-${visible.length}',
                                          ),
                                          children: [
                                            for (
                                              var i = 0;
                                              i < visible.length;
                                              i++
                                            ) ...[
                                              StaggeredReveal(
                                                controller: _contentCtrl,
                                                index: (2 + i).clamp(0, 6),
                                                totalItems: 7,
                                                child: _PointEventCard(
                                                  event: visible[i],
                                                ),
                                              ),
                                              const SizedBox(height: 10),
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 20, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: _ink,
              size: 22,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(context, 'rewardPointHistoryTitle'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  t(context, 'rewardPointHistorySubtitle'),
                  style: const TextStyle(fontSize: 11.5, color: _ink2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_mintBg, Color(0xFFE3F7F5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _mintBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D007F78),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(context, 'rewardPointCurrentBalance'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _ink2,
            ),
          ),
          const SizedBox(height: 4),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: _balance),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, animatedVal, _) => Text(
              '$animatedVal ${t(context, 'rewardPointsUnit')}',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: _tealDark,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: t(context, 'rewardPointTotalEarned'),
                  value: '+$_totalEarned',
                  valueColor: _tealDark,
                  icon: Icons.south_west_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: t(context, 'rewardPointTotalSpent'),
                  value: _totalSpent == 0 ? '0' : '-$_totalSpent',
                  valueColor: const Color(0xFFC65353),
                  icon: Icons.north_east_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    final labels = [
      t(context, 'rewardPointFilterAll'),
      t(context, 'rewardPointFilterEarned'),
      t(context, 'rewardPointFilterSpent'),
    ];
    return Row(
      children: List.generate(labels.length, (index) {
        final active = _filterIndex == index;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == labels.length - 1 ? 0 : 8),
            child: TactilePressScale(
              pressedScale: 0.96,
              child: Material(
                color: active ? _mintPill : const Color(0xFFF3F6F6),
                borderRadius: BorderRadius.circular(11),
                child: InkWell(
                  onTap: () => setState(() => _filterIndex = index),
                  borderRadius: BorderRadius.circular(11),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: active
                            ? _teal.withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Text(
                      labels[index],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active ? _tealDark : _ink2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: _mintBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _mintBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.history_toggle_off_rounded, color: _teal, size: 38),
          const SizedBox(height: 10),
          Text(
            t(context, 'rewardPointEmptyTitle'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            t(context, 'rewardPointEmptyDesc'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: _ink2, height: 1.4),
          ),
        ],
      ),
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
            t(context, 'rewardPointLoadError'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loadData,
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
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.icon,
  });

  final String label;
  final String value;
  final Color valueColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _mintBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: valueColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: _ink2),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: valueColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PointEventCard extends StatelessWidget {
  const _PointEventCard({required this.event});

  final RewardPointEvent event;

  @override
  Widget build(BuildContext context) {
    final lang = AppLanguageScope.current(context);
    final isEarned = event.isEarned;
    final (IconData icon, Color bgColor, Color fgColor, String titleKey) =
        switch (event.eventType) {
          'welcome_bonus' => (
            Icons.card_giftcard_rounded,
            const Color(0xFFFEF5DC),
            const Color(0xFFB97D10),
            'rewardPointEventWelcome',
          ),
          'session_completed' => (
            Icons.medical_services_outlined,
            _mintPill,
            _tealDark,
            'rewardPointEventSession',
          ),
          'daily_task' => (
            Icons.task_alt_rounded,
            const Color(0xFFE8F3FF),
            const Color(0xFF1D6FE2),
            'rewardPointEventDailyTask',
          ),
          'voucher_redeemed' => (
            Icons.confirmation_number_outlined,
            const Color(0xFFFDECEC),
            const Color(0xFFC65353),
            'rewardPointEventRedeem',
          ),
          _ => (
            Icons.tune_rounded,
            const Color(0xFFF1F5F9),
            _ink2,
            'rewardPointEventAdjustment',
          ),
        };

    final title = t(context, titleKey);
    final ref = event.referenceLabel;
    final dateText = event.formatCreatedAt(lang);
    final subtitle = ref != null ? '$ref • $dateText' : dateText;
    final deltaText = isEarned ? '+${event.pointsDelta}' : '${event.pointsDelta}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7F0F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0E2C2F),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: fgColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: _ink3,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: isEarned ? _mintPill : const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              deltaText,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: isEarned ? _tealDark : const Color(0xFFC65353),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
