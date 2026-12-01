import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_language.dart';
import '../../services/reward_service.dart';
import '../../utils/app_snackbar.dart';
import '../../widgets/staggered_reveal.dart';
import 'reservation_flow_screen.dart';

const _teal = Color(0xFF00A79D);
const _tealDark = Color(0xFF007F78);
const _mintBg = Color(0xFFF6FCFB);
const _mintPill = Color(0xFFE0F5F3);
const _mintBorder = Color(0xFFD0ECEA);
const _ink = Color(0xFF0E2C2F);
const _ink2 = Color(0xFF3D6065);
const _ink3 = Color(0xFF8AA8AC);

/// Detail page for inspecting a voucher's discount cap, expiry date, remaining
/// uses, how-to-use steps, and terms & conditions.
class VoucherDetailScreen extends StatefulWidget {
  const VoucherDetailScreen({
    super.key,
    required this.voucher,
    required this.isOwned,
    this.canRedeem = false,
    this.requiresMembershipActivation = false,
    this.onActivateMembership,
    this.onRedeem,
  });

  final RewardVoucher voucher;
  final bool isOwned;
  final bool canRedeem;
  final bool requiresMembershipActivation;
  final VoidCallback? onActivateMembership;
  final Future<void> Function()? onRedeem;

  @override
  State<VoucherDetailScreen> createState() => _VoucherDetailScreenState();
}

class _VoucherDetailScreenState extends State<VoucherDetailScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  RewardVoucher get voucher => widget.voucher;

  @override
  Widget build(BuildContext context) {
    final lang = AppLanguageScope.current(context);
    final validUntilFormatted = voucher.formatValidUntil(lang);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: Text(
          t(context, 'voucherDetailTitle'),
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StaggeredReveal(
              controller: _animCtrl,
              index: 0,
              totalItems: 5,
              child: _buildDetailTicketCard(context, validUntilFormatted),
            ),
            if (voucher.totalCount > 1) ...[
              const SizedBox(height: 16),
              StaggeredReveal(
                controller: _animCtrl,
                index: 1,
                totalItems: 5,
                child: _buildRemainingUsesCard(context),
              ),
            ],
            const SizedBox(height: 24),
            StaggeredReveal(
              controller: _animCtrl,
              index: 2,
              totalItems: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(context, 'voucherHowToUseTitle'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _numberedStep(1, t(context, 'voucherHowToUse1')),
                  const SizedBox(height: 6),
                  _numberedStep(2, t(context, 'voucherHowToUse2')),
                  const SizedBox(height: 6),
                  _numberedStep(3, t(context, 'voucherHowToUse3')),
                ],
              ),
            ),
            const SizedBox(height: 22),
            StaggeredReveal(
              controller: _animCtrl,
              index: 3,
              totalItems: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(context, 'voucherTncTitle'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _bulletItem(
                    voucher.maxTherapyCount != null
                        ? t(context, 'voucherTncMax').replaceFirst(
                            '{count}',
                            '${voucher.maxTherapyCount}',
                          )
                        : t(context, 'voucherTnc1').replaceFirst(
                            '{count}',
                            '${voucher.minTherapyCount}',
                          ),
                  ),
                  const SizedBox(height: 6),
                  _bulletItem(t(context, 'voucherTnc2')),
                ],
              ),
            ),
            const SizedBox(height: 28),
            if (widget.isOwned) ...[
              StaggeredReveal(
                controller: _animCtrl,
                index: 4,
                totalItems: 5,
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: _mintBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _mintBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              t(
                                context,
                                'voucherCodeLabel',
                              ).replaceFirst('{code}', voucher.code),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _tealDark,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: voucher.code),
                              );
                              if (!context.mounted) return;
                              showAppSnackBar(
                                context,
                                t(
                                  context,
                                  'rewardCodeCopied',
                                ).replaceFirst('{code}', voucher.code),
                                type: AppSnackBarType.success,
                              );
                            },
                            icon: const Icon(
                              Icons.copy_rounded,
                              size: 18,
                              color: _tealDark,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                    if (voucher.category != 'membership') ...[
                      const SizedBox(height: 14),
                      TactilePressScale(
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                buildSmoothRoute(
                                  ReservationFlowScreen.fromVoucher(voucher),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: _teal,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: Text(t(context, 'voucherUseNowBtn')),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else if (widget.onRedeem != null ||
                (widget.requiresMembershipActivation &&
                    widget.onActivateMembership != null)) ...[
              StaggeredReveal(
                controller: _animCtrl,
                index: 4,
                totalItems: 5,
                child: TactilePressScale(
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: widget.requiresMembershipActivation
                          ? (voucher.remainingQuota > 0 &&
                                    widget.onActivateMembership != null
                                ? () {
                                    Navigator.of(context).pop();
                                    widget.onActivateMembership!();
                                  }
                                : null)
                          : (widget.canRedeem && widget.onRedeem != null
                                ? () async {
                                    await widget.onRedeem!();
                                    if (context.mounted) {
                                      Navigator.of(context).pop();
                                    }
                                  }
                                : null),
                      style: FilledButton.styleFrom(
                        backgroundColor: _teal,
                        disabledBackgroundColor: const Color(0xFFE5EEEE),
                        foregroundColor: Colors.white,
                        disabledForegroundColor: _ink3,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(
                        widget.requiresMembershipActivation
                            ? t(context, 'rewardGoToMembershipBtn')
                            : t(context, 'rewardRedeemActionMultiline')
                                .replaceFirst('\n', ' ')
                                .replaceFirst('{pts}', '${voucher.pointsCost}'),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailTicketCard(
    BuildContext context,
    String validUntilFormatted,
  ) {
    return CustomPaint(
      painter: const _HorizontalTicketCardPainter(
        borderColor: _mintBorder,
        backgroundColor: Colors.white,
        dividerFraction: 0.56,
        notchRadius: 11,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  voucher.discountText,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: _teal,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (voucher.customLabel) {
                          'Gratis Terapi' => t(
                            context,
                            'voucherFreeTherapyTitle',
                          ),
                          'Gratis Ongkir' => t(
                            context,
                            'voucherFreeShippingTitle',
                          ),
                          _ => t(context, 'voucherDiscountTitle'),
                        },
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t(context, voucher.subtitleKey()),
                        style: const TextStyle(
                          fontSize: 11,
                          color: _ink3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _mintPill,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    t(context, 'rewardStatusActiveBadge'),
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: _teal,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(context, 'voucherValidUntilLabel'),
                        style: const TextStyle(fontSize: 11, color: _ink3),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        validUntilFormatted,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        t(context, 'voucherMaxDiscountLabel'),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 11, color: _ink3),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        runSpacing: 2,
                        children: [
                          Text(
                            voucher.maxDiscountLabel,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                          ),
                          Text(
                            t(context, 'voucherTncApplyNote'),
                            style: const TextStyle(fontSize: 9.5, color: _ink3),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemainingUsesCard(BuildContext context) {
    final total = voucher.totalCount.clamp(1, 999);
    final used = voucher.usedCount.clamp(0, total);
    final remaining = voucher.remainingCount.clamp(0, total);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _mintBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _mintBorder),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  t(context, 'voucherRemainingUsesLabel'),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _teal,
                  ),
                ),
              ),
              Text(
                t(context, 'voucherRemainingOfTotal')
                    .replaceFirst('{rem}', '$remaining')
                    .replaceFirst('{total}', '$total'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: used.toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, animatedUsed, _) => Row(
              children: List.generate(total, (index) {
                final segmentProgress = (animatedUsed - index).clamp(0.0, 1.0);
                return Expanded(
                  child: Container(
                    height: 6,
                    margin: EdgeInsets.only(right: index == total - 1 ? 0 : 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5EEEC),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: segmentProgress,
                        child: Container(
                          decoration: BoxDecoration(
                            color: _teal,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t(context, 'voucherUsedTimesCount').replaceFirst('{used}', '$used'),
            style: const TextStyle(fontSize: 11.5, color: _ink2),
          ),
        ],
      ),
    );
  }

  Widget _numberedStep(int index, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$index. ',
          style: const TextStyle(fontSize: 12.5, color: _ink2, height: 1.45),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12.5, color: _ink2, height: 1.45),
          ),
        ),
      ],
    );
  }

  Widget _bulletItem(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '• ',
          style: TextStyle(fontSize: 12.5, color: _ink2, height: 1.45),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12.5, color: _ink2, height: 1.45),
          ),
        ),
      ],
    );
  }
}

class _HorizontalTicketCardPainter extends CustomPainter {
  const _HorizontalTicketCardPainter({
    required this.borderColor,
    required this.backgroundColor,
    required this.dividerFraction,
    required this.notchRadius,
  });

  final Color borderColor;
  final Color backgroundColor;
  final double dividerFraction;
  final double notchRadius;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 16.0;
    final ny = size.height * dividerFraction;
    final nr = notchRadius;

    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(size.width - r, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, ny - nr)
      ..arcToPoint(
        Offset(size.width, ny + nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(size.width, size.height - r)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width - r,
        size.height,
      )
      ..lineTo(r, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - r)
      ..lineTo(0, ny + nr)
      ..arcToPoint(
        Offset(0, ny - nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();

    canvas.drawShadow(path, const Color(0x18000000), 6, false);
    canvas.drawPath(
      path,
      Paint()
        ..color = backgroundColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final dashPaint = Paint()
      ..color = borderColor
      ..strokeWidth = 1.2;
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    var x = nr + 6;
    final maxX = size.width - nr - 6;
    while (x < maxX) {
      final end = (x + dashWidth).clamp(0.0, maxX);
      canvas.drawLine(Offset(x, ny), Offset(end, ny), dashPaint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _HorizontalTicketCardPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.backgroundColor != backgroundColor;
}
