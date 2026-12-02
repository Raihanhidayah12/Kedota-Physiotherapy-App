import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_language.dart';
import '../../services/membership_service.dart';
import '../../services/midtrans_service.dart';
import '../../services/reward_service.dart';
import '../../utils/app_snackbar.dart';
import '../../widgets/payment_methods_picker.dart';
import '../../widgets/staggered_reveal.dart';
import 'membership_payment_success_screen.dart';

const _softCard = Color(0xFFF6FCFB);
const _border = Color(0xFFE3EFEF);
const _ink = Color(0xFF0E2C2F);
const _ink3 = Color(0xFF8AA8AC);

Future<void> _executeMembershipPurchase({
  required BuildContext context,
  required MembershipService membershipService,
  required MembershipPlanInfo plan,
  required String paymentMethod,
  VoidCallback? onSuccessRedirectCompleted,
}) async {
  final charge = await MidtransService().createTransaction(
    referenceType: 'membership',
    referenceId: plan.code,
    paymentMethod: paymentMethod,
    grossAmount: plan.totalAmount,
    itemName: plan.name,
  );

  if (charge.created) {
    final redirectUrl = charge.deeplinkUrl ?? charge.snapRedirectUrl;
    if (redirectUrl != null && redirectUrl.isNotEmpty) {
      await launchUrl(Uri.parse(redirectUrl), mode: LaunchMode.externalApplication);
    }
    if (charge.orderId != null) {
      for (var i = 0; i < 15; i++) {
        await Future<void>.delayed(const Duration(seconds: 3));
        final status = await MidtransService().checkStatus(charge.orderId!);
        if (status?.paid == true) {
          await membershipService.fetchSummary();
          if (!context.mounted) return;
          await Navigator.of(context).pushReplacement(
            buildSmoothRoute(
              MembershipPaymentSuccessScreen(
                onRedirectCompleted: onSuccessRedirectCompleted,
              ),
            ),
          );
          return;
        }
      }
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        t(context, 'midtransWaitingPayment'),
        type: AppSnackBarType.info,
      );
      return;
    }
  }

  await membershipService.purchaseMembership(
    paymentMethod: paymentMethod,
    planCode: plan.code,
  );
  if (!context.mounted) return;
  await Navigator.of(context).pushReplacement(
    buildSmoothRoute(
      MembershipPaymentSuccessScreen(
        onRedirectCompleted: onSuccessRedirectCompleted,
      ),
    ),
  );
}

/// Primary payment confirmation screen (`Metode Pembayaran`) for Membership.
class MembershipPaymentScreen extends StatefulWidget {
  const MembershipPaymentScreen({
    super.key,
    required this.plan,
    this.membershipService = const MembershipService(),
    this.onSuccessRedirectCompleted,
  });

  final MembershipPlanInfo plan;
  final MembershipService membershipService;
  final VoidCallback? onSuccessRedirectCompleted;

  @override
  State<MembershipPaymentScreen> createState() =>
      _MembershipPaymentScreenState();
}

class _MembershipPaymentScreenState extends State<MembershipPaymentScreen>
    with SingleTickerProviderStateMixin {
  String _selectedMethod = 'qris';
  bool _submitting = false;
  late AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _openOtherMethods() async {
    final plan = widget.plan;
    final chosen = await Navigator.of(context).push<String>(
      buildSmoothRoute<String>(
        OtherPaymentMethodsPickerScreen(
          initialMethod: _selectedMethod,
          footerPrimaryText: t(context, 'membershipTotalPriceInline')
              .replaceFirst('{price}', RewardVoucher.formatRupiah(plan.totalAmount)),
          footerSecondaryText: t(
            context,
            'membershipDurationDays',
          ).replaceFirst('{days}', '${plan.durationDays}'),
          actionButtonText: t(context, 'membershipBuyBtn'),
          onConfirmAction: (screenCtx, method) async {
            try {
              await _executeMembershipPurchase(
                context: screenCtx,
                membershipService: widget.membershipService,
                plan: plan,
                paymentMethod: method,
                onSuccessRedirectCompleted: widget.onSuccessRedirectCompleted,
              );
            } catch (error) {
              debugPrint('Failed purchasing membership from other methods: $error');
              if (!screenCtx.mounted) return;
              showAppSnackBar(
                screenCtx,
                t(screenCtx, 'membershipPurchaseError'),
                type: AppSnackBarType.error,
              );
            }
          },
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _selectedMethod = chosen);
    }
  }

  Future<void> _submitPurchase() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await _executeMembershipPurchase(
        context: context,
        membershipService: widget.membershipService,
        plan: widget.plan,
        paymentMethod: _selectedMethod,
        onSuccessRedirectCompleted: widget.onSuccessRedirectCompleted,
      );
    } catch (error) {
      debugPrint('Failed purchasing membership: $error');
      if (!mounted) return;
      showAppSnackBar(
        context,
        t(context, 'membershipPurchaseError'),
        type: AppSnackBarType.error,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;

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
          t(context, 'membershipPaymentTitle'),
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                StaggeredReveal(
                  controller: _animCtrl,
                  index: 0,
                  totalItems: 4,
                  child: Text(
                    t(context, 'membershipOrderSummaryTitle'),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                StaggeredReveal(
                  controller: _animCtrl,
                  index: 1,
                  totalItems: 4,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _softCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _border),
                    ),
                    child: Column(
                      children: [
                        _OrderRow(
                          label: t(context, 'membershipOrderNameLabel'),
                          value: plan.name,
                          boldValue: true,
                        ),
                        const SizedBox(height: 8),
                        _OrderRow(
                          label: t(context, 'membershipOrderPriceLabel'),
                          value: RewardVoucher.formatRupiah(plan.priceAmount),
                        ),
                        const SizedBox(height: 8),
                        _OrderRow(
                          label: t(
                            context,
                            'membershipOrderTaxLabel',
                          ).replaceFirst('{pct}', '${plan.taxPercent}'),
                          value: RewardVoucher.formatRupiah(plan.taxAmount),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                StaggeredReveal(
                  controller: _animCtrl,
                  index: 2,
                  totalItems: 4,
                  child: Text(
                    t(context, 'membershipPaymentTitle'),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                StaggeredReveal(
                  controller: _animCtrl,
                  index: 3,
                  totalItems: 4,
                  child: InlinePaymentMethodSelector(
                    selectedMethod: _selectedMethod,
                    onSelectQris: () => setState(() => _selectedMethod = 'qris'),
                    onOpenOtherMethods: _openOtherMethods,
                  ),
                ),
              ],
            ),
          ),
          PaymentStickyFooterBar(
            primaryText: t(context, 'membershipTotalPriceInline').replaceFirst(
              '{price}',
              RewardVoucher.formatRupiah(plan.totalAmount),
            ),
            secondaryText: t(context, 'membershipDurationDays').replaceFirst(
              '{days}',
              '${plan.durationDays}',
            ),
            buttonText: t(context, 'membershipBuyBtn'),
            loading: _submitting,
            onPressed: _submitPurchase,
          ),
        ],
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.label,
    required this.value,
    this.boldValue = false,
  });

  final String label;
  final String value;
  final bool boldValue;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: const TextStyle(fontSize: 12.5, color: _ink3)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: boldValue ? FontWeight.w700 : FontWeight.w600,
              color: _ink,
            ),
          ),
        ),
      ],
    );
  }
}
