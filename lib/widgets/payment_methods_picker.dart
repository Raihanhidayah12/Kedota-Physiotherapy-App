import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import 'staggered_reveal.dart';

const _teal = Color(0xFF00A79D);
const _mintFill = Color(0xFFE6F7F6);
const _border = Color(0xFFE3EFEF);
const _ink = Color(0xFF0E2C2F);
const _ink2 = Color(0xFF475569);
const _ink3 = Color(0xFF8AA8AC);

class PaymentChannelOption {
  const PaymentChannelOption({
    required this.id,
    required this.label,
    this.assetPath,
  });

  final String id;
  final String label;
  final String? assetPath;
}

class PaymentChannelCatalog {
  PaymentChannelCatalog._();

  static const ewalletOptions = <PaymentChannelOption>[
    PaymentChannelOption(
      id: 'ovo',
      label: 'OVO',
      assetPath: 'assets/payment/ovo.png',
    ),
    PaymentChannelOption(
      id: 'gopay',
      label: 'GoPay',
      assetPath: 'assets/payment/gopay.png',
    ),
    PaymentChannelOption(
      id: 'shopeepay',
      label: 'ShopeePay',
      assetPath: 'assets/payment/Spay.png',
    ),
  ];

  static const bankOptions = <PaymentChannelOption>[
    PaymentChannelOption(
      id: 'bca',
      label: 'BCA',
      assetPath: 'assets/payment/bca.png',
    ),
    PaymentChannelOption(
      id: 'bni',
      label: 'BNI',
      assetPath: 'assets/payment/bni.png',
    ),
    PaymentChannelOption(
      id: 'bri',
      label: 'BRI',
      assetPath: 'assets/payment/bri.png',
    ),
    PaymentChannelOption(
      id: 'permata',
      label: 'PERMATA',
      assetPath: 'assets/payment/permata.png',
    ),
    PaymentChannelOption(
      id: 'mandiri',
      label: 'Mandiri',
      assetPath: 'assets/payment/mandiri.png',
    ),
  ];

  static const cardBrandAssets = <String>[
    'assets/payment/visa logo.png',
    'assets/payment/mastercard logo.png',
    'assets/payment/jcb logo.png',
    'assets/payment/American_Express_Logo logo.png',
  ];

  static const miniPreviewAssets = <String>[
    'assets/payment/ovo.png',
    'assets/payment/gopay.png',
    'assets/payment/Spay.png',
    'assets/payment/bca.png',
    'assets/payment/bni.png',
    'assets/payment/bri.png',
    'assets/payment/permata.png',
    'assets/payment/mandiri.png',
    'assets/payment/visa logo.png',
    'assets/payment/mastercard logo.png',
  ];

  static PaymentChannelOption? findNonQrisOption(String id) {
    for (final option in [...ewalletOptions, ...bankOptions]) {
      if (option.id == id) return option;
    }
    return null;
  }

  static String? selectedNonQrisLabel(BuildContext context, String methodId) {
    if (methodId == 'qris') return null;
    if (methodId == 'card') return t(context, 'membershipCardLabel');
    return findNonQrisOption(methodId)?.label;
  }
}

/// Shared sticky bottom bar showing price + subtext on left and primary CTA on right.
class PaymentStickyFooterBar extends StatelessWidget {
  const PaymentStickyFooterBar({
    super.key,
    required this.primaryText,
    required this.secondaryText,
    required this.buttonText,
    required this.onPressed,
    this.loading = false,
  });

  final String primaryText;
  final String secondaryText;
  final String buttonText;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEAF2F2))),
        boxShadow: [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    primaryText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    secondaryText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: _ink3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.46),
              child: FilledButton(
                onPressed: loading ? null : onPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(buttonText, maxLines: 1),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared QRIS + "Metode Pembayaran Lainnya" card pair for Membership & Reservation.
class InlinePaymentMethodSelector extends StatelessWidget {
  const InlinePaymentMethodSelector({
    super.key,
    required this.selectedMethod,
    required this.onSelectQris,
    required this.onOpenOtherMethods,
    this.qrisAmountLabel,
  });

  final String selectedMethod;
  final VoidCallback onSelectQris;
  final VoidCallback onOpenOtherMethods;
  final String? qrisAmountLabel;

  @override
  Widget build(BuildContext context) {
    final isQris = selectedMethod == 'qris';
    final selectedOtherLabel = PaymentChannelCatalog.selectedNonQrisLabel(
      context,
      selectedMethod,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TactilePressScale(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onSelectQris,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: isQris ? _mintFill : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isQris ? _teal : _border,
                  width: isQris ? 1.6 : 1.1,
                ),
              ),
              child: Row(
                children: [
                  Image.asset(
                    'assets/payment/qris.png',
                    height: 22,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Text(
                      'QRIS',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (qrisAmountLabel != null) ...[
                    Text(
                      qrisAmountLabel!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isQris ? _ink : _ink2,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  AnimatedScale(
                    scale: isQris ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: _teal,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TactilePressScale(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onOpenOtherMethods,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: !isQris ? _mintFill : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: !isQris ? _teal : _border,
                  width: !isQris ? 1.6 : 1.1,
                ),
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
                          t(context, 'membershipOtherMethodsTile'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ),
                      if (selectedOtherLabel != null)
                        Text(
                          selectedOtherLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _teal,
                          ),
                        ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: _ink3,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final asset in PaymentChannelCatalog.miniPreviewAssets)
                        Image.asset(
                          asset,
                          height: 15,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Shared expanded payment channel screen (`Metode Pembayaran Lainnya`).
/// Pops with `selectedMethod` if navigating back, or runs [onConfirmAction].
class OtherPaymentMethodsPickerScreen extends StatefulWidget {
  const OtherPaymentMethodsPickerScreen({
    super.key,
    required this.initialMethod,
    required this.footerPrimaryText,
    required this.footerSecondaryText,
    required this.actionButtonText,
    required this.onConfirmAction,
  });

  final String initialMethod;
  final String footerPrimaryText;
  final String footerSecondaryText;
  final String actionButtonText;
  final Future<void> Function(BuildContext screenContext, String method)
  onConfirmAction;

  @override
  State<OtherPaymentMethodsPickerScreen> createState() =>
      _OtherPaymentMethodsPickerScreenState();
}

class _OtherPaymentMethodsPickerScreenState
    extends State<OtherPaymentMethodsPickerScreen>
    with SingleTickerProviderStateMixin {
  late String _selectedMethod;
  bool _submitting = false;
  late AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _selectedMethod = widget.initialMethod == 'qris'
        ? 'ovo'
        : widget.initialMethod;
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

  Future<void> _handleConfirm() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.onConfirmAction(context, _selectedMethod);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_selectedMethod);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: _ink),
            onPressed: () => Navigator.of(context).pop(_selectedMethod),
          ),
          titleSpacing: 0,
          title: Text(
            t(context, 'membershipOtherPaymentTitle'),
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
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                children: [
                  StaggeredReveal(
                    controller: _animCtrl,
                    index: 0,
                    totalItems: 12,
                    child: Text(
                      t(context, 'membershipSelectAvailableMethod'),
                      style: const TextStyle(fontSize: 12.5, color: _ink2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  StaggeredReveal(
                    controller: _animCtrl,
                    index: 1,
                    totalItems: 12,
                    child: _groupTitle(t(context, 'membershipGroupEwallet')),
                  ),
                  const SizedBox(height: 8),
                  for (
                    var i = 0;
                    i < PaymentChannelCatalog.ewalletOptions.length;
                    i++
                  ) ...[
                    StaggeredReveal(
                      controller: _animCtrl,
                      index: 2 + i,
                      totalItems: 12,
                      child: _buildOptionCard(
                        PaymentChannelCatalog.ewalletOptions[i],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 12),
                  StaggeredReveal(
                    controller: _animCtrl,
                    index: 5,
                    totalItems: 12,
                    child: _groupTitle(
                      t(context, 'membershipGroupBankTransfer'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (
                    var i = 0;
                    i < PaymentChannelCatalog.bankOptions.length;
                    i++
                  ) ...[
                    StaggeredReveal(
                      controller: _animCtrl,
                      index: 6 + i,
                      totalItems: 12,
                      child: _buildOptionCard(
                        PaymentChannelCatalog.bankOptions[i],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 12),
                  StaggeredReveal(
                    controller: _animCtrl,
                    index: 11,
                    totalItems: 12,
                    child: _groupTitle(t(context, 'membershipGroupCard')),
                  ),
                  const SizedBox(height: 8),
                  StaggeredReveal(
                    controller: _animCtrl,
                    index: 11,
                    totalItems: 12,
                    child: _buildCreditCardOption(),
                  ),
                ],
              ),
            ),
            PaymentStickyFooterBar(
              primaryText: widget.footerPrimaryText,
              secondaryText: widget.footerSecondaryText,
              buttonText: widget.actionButtonText,
              loading: _submitting,
              onPressed: _handleConfirm,
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupTitle(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: _ink2,
    ),
  );

  Widget _buildOptionCard(PaymentChannelOption option) {
    final selected = _selectedMethod == option.id;
    return TactilePressScale(
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => setState(() => _selectedMethod = option.id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: selected ? _mintFill : Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? _teal : _border,
              width: selected ? 1.6 : 1.1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x080E2C2F),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              if (option.assetPath != null)
                SizedBox(
                  width: 34,
                  height: 22,
                  child: Image.asset(
                    option.assetPath!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: _teal,
                    ),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  option.label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? _teal : _ink3,
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCreditCardOption() {
    final selected = _selectedMethod == 'card';
    return TactilePressScale(
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => setState(() => _selectedMethod = 'card'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? _mintFill : Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? _teal : _border,
              width: selected ? 1.6 : 1.1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final asset in PaymentChannelCatalog.cardBrandAssets)
                      Image.asset(
                        asset,
                        height: 18,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? _teal : _ink3,
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
