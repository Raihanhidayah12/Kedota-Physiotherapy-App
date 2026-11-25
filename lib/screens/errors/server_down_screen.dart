import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../l10n/app_language.dart';

class ServerDownScreen extends StatefulWidget {
  const ServerDownScreen({super.key, required this.onRetry});

  final Future<bool> Function() onRetry;

  @override
  State<ServerDownScreen> createState() => _ServerDownScreenState();
}

class _ServerDownScreenState extends State<ServerDownScreen> {
  bool _isChecking = false;

  Future<void> _checkServer() async {
    if (_isChecking) return;
    HapticFeedback.mediumImpact();
    setState(() => _isChecking = true);
    final stopwatch = Stopwatch()..start();
    try {
      await widget.onRetry();
    } finally {
      // Pastikan ada jeda animasi loading minimal 1.2 detik agar terasa proses pengecekannya
      final elapsed = stopwatch.elapsedMilliseconds;
      if (elapsed < 1200) {
        await Future.delayed(Duration(milliseconds: 1200 - elapsed));
      }
      if (mounted) setState(() => _isChecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFF3FAF9),
              Colors.white,
              Color(0xFFF8FAFC),
            ],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final screenWidth = constraints.maxWidth;
              final screenHeight = constraints.maxHeight;
              final isLandscape = screenWidth > screenHeight;
              final isSmall = screenHeight < 620;

              // Gambar diskalakan secara responsif agar tidak pernah memicu overflow
              final maxImageHeight = isLandscape
                  ? (screenHeight * 0.28).clamp(80.0, 130.0)
                  : isSmall
                      ? (screenHeight * 0.26).clamp(110.0, 160.0)
                      : (screenHeight * 0.32).clamp(160.0, 240.0);

              final hPadding = (screenWidth * 0.06).clamp(18.0, 32.0);

              return RefreshIndicator(
                onRefresh: _checkServer,
                color: const Color(0xFF00A79D),
                backgroundColor: Colors.white,
                displacement: 32,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: screenHeight),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: hPadding,
                        vertical: isSmall ? 14 : 20,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // ── STATUS BADGE DI ATAS ─────────────────────────────
                                Align(
                                  alignment: Alignment.center,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF2F2),
                                      borderRadius: BorderRadius.circular(30),
                                      border: Border.all(
                                        color: const Color(0xFFFECACA),
                                        width: 1,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFEF4444)
                                              .withValues(alpha: 0.08),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Dot berdenyut halus
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFEF4444),
                                            shape: BoxShape.circle,
                                          ),
                                        )
                                            .animate(
                                              onPlay: (controller) =>
                                                  controller.repeat(reverse: true),
                                            )
                                            .scale(
                                              begin: const Offset(0.75, 0.75),
                                              end: const Offset(1.3, 1.3),
                                              duration: 800.ms,
                                            ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            t(context, 'serverStatusBadge'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFFDC2626),
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                    .animate()
                                    .fade(duration: 400.ms)
                                    .slideY(begin: -0.2, curve: Curves.easeOutCubic),

                                // ── KONTEN TENGAH (ILUSTRASI & PESAN) ─────────────────
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: isSmall ? 10 : 20,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Ilustrasi dengan ambient soft glow di latar belakang
                                      Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Container(
                                            width: maxImageHeight * 1.15,
                                            height: maxImageHeight * 1.15,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: RadialGradient(
                                                colors: [
                                                  const Color(0xFF00A79D)
                                                      .withValues(alpha: 0.09),
                                                  const Color(0xFF00A79D)
                                                      .withValues(alpha: 0.02),
                                                  Colors.transparent,
                                                ],
                                                stops: const [0.2, 0.65, 1.0],
                                              ),
                                            ),
                                          ),
                                          Image.asset(
                                            'assets/image/eror.png',
                                            height: maxImageHeight,
                                            fit: BoxFit.contain,
                                          )
                                              .animate(
                                                onPlay: (controller) =>
                                                    controller.repeat(reverse: true),
                                              )
                                              .moveY(
                                                begin: -6,
                                                end: 6,
                                                duration: 2400.ms,
                                                curve: Curves.easeInOut,
                                              )
                                              .scale(
                                                begin: const Offset(0.99, 0.99),
                                                end: const Offset(1.01, 1.01),
                                                duration: 2400.ms,
                                                curve: Curves.easeInOut,
                                              ),
                                        ],
                                      ),

                                      SizedBox(height: isSmall ? 14 : 22),

                                      // Judul
                                      Text(
                                        t(context, 'serverDownTitle'),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: const Color(0xFF0E2C2F),
                                          fontSize: isSmall ? 18 : 21,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.3,
                                        ),
                                      )
                                          .animate()
                                          .fade(duration: 400.ms)
                                          .slideY(begin: 0.1, curve: Curves.easeOutCubic),

                                      const SizedBox(height: 8),

                                      // Subtitle penjelasan
                                      Text(
                                        t(context, 'serverDownSubtitle'),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: const Color(0xFF475569),
                                          fontSize: isSmall ? 13 : 14,
                                          height: 1.48,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      )
                                          .animate()
                                          .fade(delay: 100.ms, duration: 400.ms)
                                          .slideY(begin: 0.1, curve: Curves.easeOutCubic),

                                      SizedBox(height: isSmall ? 12 : 16),

                                      // Kartu Info / Tips modern
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(
                                            color: const Color(0xFFE2E8F0),
                                            width: 1,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.03),
                                              blurRadius: 10,
                                              offset: const Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF00A79D)
                                                    .withValues(alpha: 0.1),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.bolt_rounded,
                                                size: 16,
                                                color: Color(0xFF00A79D),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                t(context, 'serverDownTip'),
                                                style: const TextStyle(
                                                  color: Color(0xFF64748B),
                                                  fontSize: 12,
                                                  height: 1.45,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                          .animate()
                                          .fade(delay: 200.ms, duration: 400.ms)
                                          .slideY(begin: 0.1, curve: Curves.easeOutCubic),

                                      const SizedBox(height: 12),

                                      // Petunjuk tarik ke bawah (Pull to refresh)
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.arrow_downward_rounded,
                                            size: 13,
                                            color: Colors.grey.shade400,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              t(context, 'pullToRefreshHint'),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: Colors.grey.shade500,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                          .animate()
                                          .fade(delay: 300.ms, duration: 400.ms),
                                    ],
                                  ),
                                ),

                                // ── TOMBOL AKSI REFRESH DI BAWAH ──────────────────────
                                Padding(
                                  padding: EdgeInsets.only(top: isSmall ? 8 : 14),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minWidth: double.infinity,
                                      minHeight: isSmall ? 48 : 52,
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFF00A79D),
                                            Color(0xFF00897B),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        boxShadow: _isChecking
                                            ? []
                                            : [
                                                BoxShadow(
                                                  color: const Color(0xFF00A79D)
                                                      .withValues(alpha: 0.28),
                                                  blurRadius: 16,
                                                  offset: const Offset(0, 6),
                                                ),
                                              ],
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: _isChecking ? null : _checkServer,
                                          borderRadius: BorderRadius.circular(16),
                                          splashColor: Colors.white24,
                                          highlightColor: Colors.white10,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 12,
                                            ),
                                            child: Center(
                                              child: AnimatedSwitcher(
                                                duration: const Duration(milliseconds: 200),
                                                child: FittedBox(
                                                  key: ValueKey(_isChecking ? 'loading' : 'idle'),
                                                  fit: BoxFit.scaleDown,
                                                  child: _isChecking
                                                      ? Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            const SizedBox(
                                                              width: 18,
                                                              height: 18,
                                                              child: CircularProgressIndicator(
                                                                strokeWidth: 2.2,
                                                                color: Colors.white,
                                                              ),
                                                            ),
                                                            const SizedBox(width: 10),
                                                            Text(
                                                              t(context, 'checkingConnection'),
                                                              style: const TextStyle(
                                                                color: Colors.white,
                                                                fontSize: 14,
                                                                fontWeight: FontWeight.w600,
                                                              ),
                                                            ),
                                                          ],
                                                        )
                                                      : Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            const Icon(
                                                              Icons.refresh_rounded,
                                                              color: Colors.white,
                                                              size: 20,
                                                            ),
                                                            const SizedBox(width: 8),
                                                            Text(
                                                              t(context, 'retryConnection'),
                                                              style: const TextStyle(
                                                                color: Colors.white,
                                                                fontSize: 15,
                                                                fontWeight: FontWeight.w700,
                                                                letterSpacing: 0.2,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                ),
                                              ),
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
                    ),
                  ),
              );
            },
          ),
        ),
      ),
    );
  }
}
