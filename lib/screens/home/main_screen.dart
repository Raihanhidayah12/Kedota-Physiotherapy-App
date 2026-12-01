import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/feature_flags.dart';
import '../../l10n/app_language.dart';
import '../../services/notification_service.dart';
import '../../services/supabase_auth_service.dart';
import '../../widgets/kedota_crown_icon.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'membership_screen.dart';
import 'edit_profile_screen.dart';
import 'reward_screen.dart';
import 'settings_screen.dart';

/// Shell utama aplikasi dengan bottom navigation.
class MainScreen extends StatefulWidget {
  static const int tabHome = 0;
  static const int tabMembership = 1;
  static const int tabAppointment = 2;
  static const int tabReward = 3;
  static const int tabProfile = 4;

  const MainScreen({
    super.key,
    this.initialIndex = tabHome,
    this.initialHistoryFilter = 0,
  });

  /// 0 = Beranda, 1 = Membership, 2 = Janji Temu, 3 = Reward, 4 = Profil
  final int initialIndex;
  final int initialHistoryFilter;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _currentIndex;
  bool _showProfileNotice = false;
  bool _isCheckingProfile = false;

  @override
  void initState() {
    super.initState();
    final requested = widget.initialIndex.clamp(
      MainScreen.tabHome,
      MainScreen.tabProfile,
    );
    _currentIndex = _tabs.any((tab) => tab.id == requested)
        ? requested
        : MainScreen.tabHome;
    appLanguageNotifier.addListener(_handleLanguageChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestNotificationPermission();
      _syncAppointmentReminders();
      _checkProfileForHomeNotice();
    });
  }

  void _handleLanguageChanged() {
    if (mounted) _syncAppointmentReminders();
  }

  @override
  void dispose() {
    appLanguageNotifier.removeListener(_handleLanguageChanged);
    super.dispose();
  }

  Future<void> _checkProfileForHomeNotice() async {
    if (_isCheckingProfile) return;
    _isCheckingProfile = true;
    try {
      final service = SupabaseAuthService();
      final user = service.client.auth.currentUser;
      if (user == null) return;
      final prefs = await SharedPreferences.getInstance();
      final dismissedKey = 'profile_notice_dismissed_${user.id}';
      if (prefs.getBool(dismissedKey) ?? false) return;

      // Once a user has made an appointment, the onboarding reminder is no
      // longer relevant, including on later logins.
      final appointments = await service.client
          .from('appointments')
          .select('id')
          .eq('booker_id', user.id)
          .limit(1);
      if ((appointments as List).isNotEmpty) return;

      final profile = await service.checkUserProfileExists();
      final nik = profile?['nik']?.toString().trim() ?? '';
      final address = profile?['address']?.toString().trim() ?? '';
      if (!mounted ||
          profile == null ||
          (RegExp(r'^\d{16}$').hasMatch(nik) && address.isNotEmpty)) {
        return;
      }
      setState(() => _showProfileNotice = true);
    } catch (error) {
      debugPrint('Home profile notice check failed: $error');
    } finally {
      _isCheckingProfile = false;
    }
  }

  Future<void> _openProfileFromHomeNotice() async {
    setState(() => _showProfileNotice = false);
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const EditProfileScreen()));
    if (mounted) _checkProfileForHomeNotice();
  }

  Future<void> _syncAppointmentReminders() async {
    final service = SupabaseAuthService();
    final user = service.client.auth.currentUser;
    if (user == null) return;
    try {
      final expiredTitle = t(context, 'expiredAppointmentTitle');
      final expiredBody = t(context, 'expiredAppointmentBody');
      final dpForfeitedTitle = t(context, 'depositForfeitedTitle');
      final dpForfeitedBody = t(context, 'depositForfeitedNotifBody');
      final reviewTitle = t(context, 'reviewPromptTitle');
      final reviewBodyTemplate = t(context, 'reviewPromptBody');
      final otwTitle = t(context, 'therapistOnTheWayTitle');
      final otwBodyTemplate = t(context, 'therapistOnTheWayBody');
      final arrivedTitle = t(context, 'therapistArrivedTitle');
      final arrivedBodyTemplate = t(context, 'therapistArrivedBody');
      final followUpTitle = t(context, 'followUpReminderTitle');
      final followUpBody = t(context, 'followUpReminderBody');
      final rotatingTips = List.generate(
        7,
        (i) => {
          'title': t(context, 'weeklyHealthTipTitle_$i'),
          'body': t(context, 'weeklyHealthTipBody_$i'),
        },
      );
      final now = DateTime.now();
      final rowsBeforeExpire = await service.client
          .from('appointments')
          .select(
            'id, appointment_date, appointment_time, appointment_status, payment_plan, payment_status',
          )
          .eq('booker_id', user.id)
          .eq('appointment_status', 'upcoming');
      final expiredCandidates = (rowsBeforeExpire as List)
          .cast<Map<String, dynamic>>()
          .where((row) {
            final scheduled = DateTime.tryParse(
              '${row['appointment_date']} ${row['appointment_time']}',
            );
            return scheduled != null &&
                !scheduled.add(const Duration(minutes: 15)).isAfter(now);
          })
          .toList();
      await service.expireOverdueAppointments();
      final prefs = await SharedPreferences.getInstance();
      final notifiedExpired =
          prefs.getStringList('expired_notifications_sent')?.toSet() ?? {};
      final notifiedDpForfeited =
          prefs.getStringList('dp_forfeited_notifications_sent')?.toSet() ?? {};
      for (final row in expiredCandidates) {
        final id = row['id']?.toString() ?? '';
        if (id.isEmpty) continue;

        final isDepositForfeited =
            row['payment_plan']?.toString() == 'deposit' &&
            row['payment_status']?.toString() != 'paid';

        if (isDepositForfeited) {
          // Kirim notif DP Hangus — payload dp_forfeited: buka detail, bukan payment
          if (!notifiedDpForfeited.contains(id)) {
            await NotificationService().showNotification(
              id: DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
              title: dpForfeitedTitle,
              body: dpForfeitedBody,
              payload: 'dp_forfeited:$id',
            );
            notifiedDpForfeited.add(id);
          }
        } else {
          // Notif expired biasa
          if (!notifiedExpired.contains(id)) {
            await NotificationService().showNotification(
              id: DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
              title: expiredTitle,
              body: expiredBody,
              payload: 'expired:$id',
            );
            notifiedExpired.add(id);
          }
        }
      }
      await prefs.setStringList(
        'expired_notifications_sent',
        notifiedExpired.toList(),
      );
      await prefs.setStringList(
        'dp_forfeited_notifications_sent',
        notifiedDpForfeited.toList(),
      );
      await NotificationService().cancelAllAppointmentReminders();
      final rows = await service.client
          .from('appointments')
          .select('id, appointment_date, appointment_time, appointment_status')
          .eq('booker_id', user.id)
          .eq('appointment_status', 'upcoming');
      if (!mounted) return;
      final reminderTitle = t(context, 'appointmentReminderTitle');
      final reminderBody = t(context, 'appointmentReminderBody');
      for (final row in (rows as List).cast<Map<String, dynamic>>()) {
        await NotificationService().scheduleAppointmentReminder(
          appointmentId: row['id'].toString(),
          date: row['appointment_date'].toString(),
          time: row['appointment_time'].toString(),
          title: reminderTitle,
          body: reminderBody.replaceFirst(
            '{time}',
            row['appointment_time'].toString(),
          ),
        );
        await NotificationService().scheduleExpirationNotice(
          appointmentId: row['id'].toString(),
          date: row['appointment_date'].toString(),
          time: row['appointment_time'].toString(),
          title: expiredTitle,
          body: expiredBody,
        );
      }

      // 1. Sync notifikasi review / rating untuk sesi completed
      final completedRows = await service.client
          .from('appointments')
          .select('id, therapist_name, appointment_date, appointment_status')
          .eq('booker_id', user.id)
          .eq('appointment_status', 'completed')
          .order('appointment_date', ascending: false)
          .limit(5);

      final notifiedReviews =
          prefs.getStringList('review_notifications_sent')?.toSet() ?? {};

      for (final row in (completedRows as List).cast<Map<String, dynamic>>()) {
        final id = row['id']?.toString() ?? '';
        if (id.isEmpty || notifiedReviews.contains(id)) continue;
        final therapist = row['therapist_name']?.toString() ?? 'Terapis Kedota';
        await NotificationService().showReviewPromptNotification(
          appointmentId: id,
          therapistName: therapist,
          title: reviewTitle,
          body: reviewBodyTemplate.replaceFirst('{therapist}', therapist),
        );
        notifiedReviews.add(id);
      }
      await prefs.setStringList('review_notifications_sent', notifiedReviews.toList());

      // 2. Tracking Terapis Home Care (on_the_way & arrived)
      final activeTrackingRows = await service.client
          .from('appointments')
          .select('id, therapist_name, appointment_status')
          .eq('booker_id', user.id)
          .inFilter('appointment_status', ['on_the_way', 'arrived']);

      final notifiedTracking =
          prefs.getStringList('therapist_tracking_sent')?.toSet() ?? {};

      for (final row in (activeTrackingRows as List).cast<Map<String, dynamic>>()) {
        final id = row['id']?.toString() ?? '';
        final status = row['appointment_status']?.toString();
        final therapist = row['therapist_name']?.toString() ?? 'Terapis Kedota';
        if (id.isEmpty) continue;

        if (status == 'on_the_way' && !notifiedTracking.contains('$id:otw')) {
          await NotificationService().showTherapistOnTheWayNotification(
            appointmentId: id,
            therapistName: therapist,
            title: otwTitle,
            body: otwBodyTemplate.replaceFirst('{therapist}', therapist),
          );
          notifiedTracking.add('$id:otw');
        } else if (status == 'arrived' && !notifiedTracking.contains('$id:arrived')) {
          await NotificationService().showTherapistArrivedNotification(
            appointmentId: id,
            therapistName: therapist,
            title: arrivedTitle,
            body: arrivedBodyTemplate.replaceFirst('{therapist}', therapist),
          );
          notifiedTracking.add('$id:arrived');
        }
      }
      await prefs.setStringList('therapist_tracking_sent', notifiedTracking.toList());

      // 3. Follow-up reminder jika tidak ada appointment upcoming aktif
      if ((rows as List).isEmpty && (completedRows as List).isNotEmpty) {
        final latest = (completedRows as List).first as Map<String, dynamic>;
        final latestDateStr = latest['appointment_date']?.toString();
        final latestId = latest['id']?.toString() ?? '';
        if (latestDateStr != null && latestId.isNotEmpty) {
          final lastDate = DateTime.tryParse(latestDateStr);
          if (lastDate != null) {
            final daysPassed = DateTime.now().difference(lastDate).inDays;
            final followUpSent = prefs.getBool('followup_sent_$latestId') ?? false;
            if (daysPassed >= 3 && daysPassed <= 14 && !followUpSent) {
              await NotificationService().showFollowUpReminderNotification(
                title: followUpTitle,
                body: followUpBody,
              );
              await prefs.setBool('followup_sent_$latestId', true);
            }
          }
        }
      }

      // 4. Jadwalkan Tips Edukasi Fisioterapi Berkala (Rotasi 7 topik tips berbeda)
      await NotificationService().scheduleRotatingHealthTip(
        tips: rotatingTips,
      );
    } catch (error, stackTrace) {
      debugPrint('Startup appointment reminder sync failed: $error');
      debugPrintStack(
        label: 'Appointment reminder sync stack trace',
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _requestNotificationPermission() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('notification_permission_prompted') ?? false) return;
    await Permission.notification.request();
    await prefs.setBool('notification_permission_prompted', true);
  }

  static const _teal = Color(0xFF00A79D);
  static const _grey = Color(0xFFB0BEC5);

  List<_TabSpec> get _tabs => [
    const _TabSpec(
      id: MainScreen.tabHome,
      icon: Icons.home_rounded,
      labelKey: 'tabBeranda',
    ),
    if (AppFeatureFlags.membershipEnabled)
      const _TabSpec(
        id: MainScreen.tabMembership,
        useCrown: true,
        labelKey: 'tabMembership',
      ),
    const _TabSpec(
      id: MainScreen.tabAppointment,
      icon: Icons.edit_calendar_rounded,
      labelKey: 'tabJanjiTemu',
    ),
    if (AppFeatureFlags.rewardEnabled)
      const _TabSpec(
        id: MainScreen.tabReward,
        icon: Icons.workspace_premium_rounded,
        labelKey: 'tabReward',
      ),
    const _TabSpec(
      id: MainScreen.tabProfile,
      icon: Icons.account_circle_rounded,
      labelKey: 'tabProfil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                Expanded(child: _buildCurrentTab()),
                _buildBottomNav(),
              ],
            ),
          ),
          if (_showProfileNotice) _buildProfileNoticeOverlay(),
        ],
      ),
    );
  }

  Widget _buildProfileNoticeOverlay() => Positioned.fill(
    child: Material(
      color: const Color(0x990E2C2F),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x45000000),
                    blurRadius: 28,
                    offset: Offset(0, 12),
                  ),
                ],
                border: Border.all(color: Color(0xFFE6EEEE), width: 1),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                      onPressed: _dismissProfileNotice,
                      icon: const Icon(Icons.close_rounded),
                      color: const Color(0xFF607D80),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4D8),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFFFE3A1),
                        width: 5,
                      ),
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFE59D2A),
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F7F5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      t(context, 'profileRequiredBadge'),
                      style: TextStyle(
                        color: _teal,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    t(context, 'incompleteProfileTitle'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF0E2C2F),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t(context, 'profileRequiredMessage'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF3D6065),
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _openProfileFromHomeNotice,
                      style: FilledButton.styleFrom(
                        backgroundColor: _teal,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(t(context, 'profileRequiredAction')),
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

  Future<void> _dismissProfileNotice() async {
    final user = SupabaseAuthService().client.auth.currentUser;
    if (user != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('profile_notice_dismissed_${user.id}', true);
    }
    if (mounted) setState(() => _showProfileNotice = false);
  }

  Widget _buildCurrentTab() {
    final child = switch (_currentIndex) {
      MainScreen.tabHome => const HomeBody(),
      MainScreen.tabMembership => const MembershipBody(),
      MainScreen.tabAppointment => HistoryBody(
        initialFilterIndex: widget.initialHistoryFilter,
      ),
      MainScreen.tabReward => RewardBody(
        onNavigateToMembershipTab: () =>
            setState(() => _currentIndex = MainScreen.tabMembership),
      ),
      _ => const SettingsBody(),
    };
    return _AnimatedTab(key: ValueKey(_currentIndex), child: child);
  }

  Widget _buildBottomNav() {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    const navHeight = 64.0;

    return SizedBox(
      height: navHeight + (bottomPad > 0 ? bottomPad : 12),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad > 0 ? bottomPad : 12),
        child: Container(
          height: navHeight,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x18000000),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: _tabs.map((tab) {
                final active = tab.id == _currentIndex;
                final color = active ? _teal : _grey;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _currentIndex = tab.id),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Indicator garis teal di atas saat aktif
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          height: 3,
                          width: active ? 28 : 0,
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: _teal,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        if (tab.useCrown)
                          KedotaCrownIcon(color: color, size: 22)
                        else
                          Icon(tab.icon, size: 22, color: color),
                        const SizedBox(height: 3),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              t(context, tab.labelKey),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: color,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec({
    required this.id,
    this.icon,
    this.useCrown = false,
    required this.labelKey,
  });

  final int id;
  final IconData? icon;
  final bool useCrown;
  final String labelKey;
}

// ── Wrapper animasi tab ───────────────────────────────────────────────────────

class _AnimatedTab extends StatefulWidget {
  final Widget child;
  const _AnimatedTab({super.key, required this.child});

  @override
  State<_AnimatedTab> createState() => _AnimatedTabState();
}

class _AnimatedTabState extends State<_AnimatedTab>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: SlideTransition(position: _slide, child: widget.child),
  );
}
