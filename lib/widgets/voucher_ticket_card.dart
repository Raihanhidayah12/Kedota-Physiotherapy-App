import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../services/reward_service.dart';
import 'staggered_reveal.dart';

const _ticketTeal = Color(0xFF00A79D);
const _ticketMintBg = Color(0xFFF6FCFB);
const _ticketMintPill = Color(0xFFE0F5F3);
const _ticketMintBorder = Color(0xFFD5EEEC);
const _ticketGreyPill = Color(0xFFF1F4F6);
const _ticketInk = Color(0xFF0E2C2F);
const _ticketInk2 = Color(0xFF475569);
const _ticketInk3 = Color(0xFF94A3B8);

/// Shared ticket-shaped voucher card used in both Reward and Membership Active tabs.
class VoucherTicketCard extends StatelessWidget {
  const VoucherTicketCard({
    super.key,
    required this.voucher,
    required this.isOwnedMode,
    required this.onTap,
    required this.onActionTap,
    this.isSelected = false,
    this.actionEnabled = true,
  });

  final RewardVoucher voucher;
  final bool isOwnedMode;
  final VoidCallback onTap;
  final VoidCallback onActionTap;
  final bool isSelected;
  final bool actionEnabled;

  @override
  Widget build(BuildContext context) {
    final lang = AppLanguageScope.current(context);
    final remaining = voucher.remainingQuota;
    final canRedeem = remaining > 0;
    final customLabel = switch (voucher.customLabel) {
      'Gratis Terapi' => t(context, 'voucherFreeTherapyTitle'),
      'Gratis Ongkir' => t(context, 'voucherFreeShippingTitle'),
      _ => voucher.customLabel,
    };
    final customParts = customLabel?.split(' ').where((p) => p.isNotEmpty).toList();
    final isFreeLabel =
        customParts != null &&
        customParts.length >= 2 &&
        voucher.discountPercent == 100;

    return TactilePressScale(
      pressedScale: 0.98,
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          painter: VerticalTicketCardPainter(
            backgroundColor: isSelected
                ? const Color(0xFFDDF5F2)
                : _ticketMintBg,
            borderColor: isSelected ? _ticketTeal : _ticketMintBorder,
            splitXFraction: 0.30,
            notchRadius: 7,
          ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Expanded(
                flex: 30,
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isFreeLabel) ...[
                        Text(
                          customParts.first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _ticketTeal,
                            height: 1.15,
                          ),
                        ),
                        Text(
                          customParts.sublist(1).join(' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _ticketTeal,
                            height: 1.15,
                          ),
                        ),
                      ] else ...[
                        Text(
                          t(context, 'rewardDiscountLabel'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _ticketTeal,
                          ),
                        ),
                        Text(
                          voucher.discountText,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: _ticketTeal,
                            height: 1.15,
                          ),
                        ),
                      ],
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          t(
                            context,
                            'rewardUpToCap',
                          ).replaceFirst('{cap}', voucher.maxDiscountLabel),
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: _ticketInk2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 44,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      voucher.maxTherapyCount != null
                          ? t(context, 'rewardMaxTherapy').replaceFirst(
                              '{count}',
                              '${voucher.maxTherapyCount}',
                            )
                          : t(context, 'rewardMinTherapy').replaceFirst(
                              '{count}',
                              '${voucher.minTherapyCount}',
                            ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _ticketInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isOwnedMode
                          ? t(context, 'rewardValidUntilShort').replaceFirst(
                              '{date}',
                              voucher.formatValidUntil(lang),
                            )
                          : t(
                              context,
                              'rewardRemainingStock',
                            ).replaceFirst('{count}', '$remaining'),
                      style: const TextStyle(fontSize: 10.5, color: _ticketInk2),
                    ),
                    if (!isOwnedMode && voucher.isMembershipExclusive) ...[
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: _ticketMintPill,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.workspace_premium_rounded,
                              size: 11,
                              color: _ticketTeal,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                t(context, 'rewardMembershipExclusiveBadge'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: _ticketTeal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 26,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Material(
                    color: (isOwnedMode ? actionEnabled : canRedeem)
                        ? _ticketMintPill
                        : _ticketGreyPill,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: ((isOwnedMode && actionEnabled) ||
                              (!isOwnedMode && canRedeem))
                          ? onActionTap
                          : null,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isOwnedMode ? 14 : 10,
                          vertical: isOwnedMode ? 7 : 6,
                        ),
                        child: Text(
                          isOwnedMode
                              ? t(context, 'rewardUseAction')
                              : (canRedeem
                                    ? t(context, 'rewardRedeemActionMultiline')
                                          .replaceFirst(
                                            '{pts}',
                                            '${voucher.pointsCost}',
                                          )
                                    : t(context, 'rewardOutOfStock')),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: (isOwnedMode ? actionEnabled : canRedeem)
                                ? _ticketTeal
                                : _ticketInk3,
                          ),
                        ),
                      ),
                    ),
                  ),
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

class VerticalTicketCardPainter extends CustomPainter {
  const VerticalTicketCardPainter({
    required this.backgroundColor,
    required this.borderColor,
    required this.splitXFraction,
    required this.notchRadius,
  });

  final Color backgroundColor;
  final Color borderColor;
  final double splitXFraction;
  final double notchRadius;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 13.0;
    final sx = size.width * splitXFraction;
    final nr = notchRadius;

    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(sx - nr, 0)
      ..arcToPoint(
        Offset(sx + nr, 0),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(size.width - r, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, size.height - r)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width - r,
        size.height,
      )
      ..lineTo(sx + nr, size.height)
      ..arcToPoint(
        Offset(sx - nr, size.height),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(r, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();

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
        ..strokeWidth = 1.1,
    );

    final dashPaint = Paint()
      ..color = borderColor
      ..strokeWidth = 1.1;
    const dashHeight = 4.0;
    const dashSpace = 3.5;
    var y = nr + 4;
    final maxY = size.height - nr - 4;
    while (y < maxY) {
      final end = (y + dashHeight).clamp(0.0, maxY);
      canvas.drawLine(Offset(sx, y), Offset(sx, end), dashPaint);
      y += dashHeight + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant VerticalTicketCardPainter oldDelegate) =>
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.borderColor != borderColor;
}
