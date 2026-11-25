import 'dart:async';
import 'package:flutter/material.dart';

import '../../l10n/app_language.dart';
import 'main_screen.dart';

const _teal = Color(0xFF00A79D);
const _successGreen = Color(0xFF28B463);
const _ink2 = Color(0xFF475569);

/// Confirmation screen shown after purchasing Kedota Care VIP Membership,
/// animating the badge entrance and redirecting to Home after a 3-second countdown.
class MembershipPaymentSuccessScreen extends StatefulWidget {
  const MembershipPaymentSuccessScreen({
    super.key,
    this.redirectSeconds = 3,
    this.onRedirectCompleted,
  });

  final int redirectSeconds;
  final VoidCallback? onRedirectCompleted;

  @override
  State<MembershipPaymentSuccessScreen> createState() =>
      _MembershipPaymentSuccessScreenState();
}

class _MembershipPaymentSuccessScreenState
    extends State<MembershipPaymentSuccessScreen>
    with SingleTickerProviderStateMixin {
  late int _secondsRemaining;
  Timer? _timer;

  late AnimationController _animCtrl;
  late Animation<double> _haloScale;
  late Animation<double> _badgeScale;
  late Animation<double> _textFade;
  late Animation<Offset> _textSlide;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();

    _haloScale = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOutBack),
    );
    _badgeScale = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.14, 0.82, curve: Curves.elasticOut),
    );
    _textFade = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.32, 0.85, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animCtrl,
        curve: const Interval(0.32, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    _secondsRemaining = widget.redirectSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        _finishRedirect();
      } else {
        setState(() => _secondsRemaining -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animCtrl.dispose();
    super.dispose();
  }

  void _finishRedirect() {
    if (!mounted) return;
    if (widget.onRedirectCompleted != null) {
      widget.onRedirectCompleted!();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 24,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ScaleTransition(
                            scale: _haloScale,
                            child: Container(
                              width: 96,
                              height: 96,
                              decoration: BoxDecoration(
                                color: _successGreen.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: ScaleTransition(
                                scale: _badgeScale,
                                child: Container(
                                  width: 68,
                                  height: 68,
                                  decoration: const BoxDecoration(
                                    color: _successGreen,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 38,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          FadeTransition(
                            opacity: _textFade,
                            child: SlideTransition(
                              position: _textSlide,
                              child: Column(
                                children: [
                                  Text(
                                    t(context, 'membershipPaymentSuccessTitle'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: _teal,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    t(
                                      context,
                                      'membershipPaymentSuccessSubtitle',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: _ink2,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: FadeTransition(
                  opacity: _textFade,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Text.rich(
                      key: ValueKey(_secondsRemaining),
                      TextSpan(
                        style: const TextStyle(fontSize: 12.5, color: _ink2),
                        children: [
                          TextSpan(
                            text: t(context, 'membershipRedirectPrefix'),
                          ),
                          TextSpan(
                            text: t(context, 'membershipRedirectSeconds')
                                .replaceFirst('{sec}', '$_secondsRemaining'),
                            style: const TextStyle(
                              color: _teal,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
