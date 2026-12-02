import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_language.dart';
import '../../services/app_lock_service.dart';
import '../../services/screen_security_service.dart';
import '../../services/supabase_auth_service.dart';
import '../../utils/app_snackbar.dart';
import '../../widgets/staggered_reveal.dart';
import 'change_pin_screen.dart';
import 'edit_profile_screen.dart';
import 'notification_preferences_screen.dart';
import 'support_info_screens.dart';

// ─── Palette ──────────────────────────────────────────────────────────────────
const _c700 = Color(0xFF007F78);
const _c500 = Color(0xFF00A79D);
const _c300 = Color(0xFF5ECFC9);
const _c100 = Color(0xFFD4F5F3);
const _bg = Color(0xFFF0F7F7);
const _ink = Color(0xFF0E2C2F);
const _ink3 = Color(0xFF8AA8AC);

// ─── SettingsScreen ───────────────────────────────────────────────────────────
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text(
          t(context, 'settingsTitle'),
          style: const TextStyle(
            color: _ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        backgroundColor: _bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: _ink),
      ),
      body: const SettingsBody(),
    );
  }
}

// ─── SettingsBody ─────────────────────────────────────────────────────────────
class SettingsBody extends StatefulWidget {
  const SettingsBody({super.key, this.onDeleteAccount});

  @visibleForTesting
  final Future<void> Function()? onDeleteAccount;

  @override
  State<SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends State<SettingsBody>
    with
        SingleTickerProviderStateMixin,
        SecureScreenMixin,
        WidgetsBindingObserver {
  String _fullName = '';
  String? _profileImageUrl;
  String _phone = '-';
  String _medicalCode = '-';
  bool _hidePhone = true;
  bool _biometricEnabled = false;
  bool _deletingAccount = false;
  int _changePinCooldownSeconds = 0;
  Timer? _changePinTimer;

  String get _displayPhone {
    if (_phone.isEmpty || _phone == '-') return '-';
    if (!_hidePhone) return _phone;
    if (_phone.length > 6) {
      final prefix = _phone.substring(0, 4);
      final suffix = _phone.length >= 10
          ? _phone.substring(_phone.length - 3)
          : '';
      final masked = (_phone.length - prefix.length - suffix.length).clamp(
        3,
        8,
      );
      return '$prefix${'•' * masked}$suffix';
    }
    return '••••••••';
  }

  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOutCubic));
    _loadProfile();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _changePinTimer?.cancel();
    _fadeCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-enable FLAG_SECURE saat kembali dari system settings
    if (state == AppLifecycleState.resumed) {
      ScreenSecurityService.enable();
    }
  }

  Future<void> _loadProfile() async {
    try {
      final service = SupabaseAuthService();
      final user = service.client.auth.currentUser;
      final profile = await service.checkUserProfileExists();
      final metadata = user?.userMetadata ?? <String, dynamic>{};
      final profileName = profile?['full_name']?.toString().trim() ?? '';
      final metaName = (metadata['full_name'] ?? metadata['name'])
          ?.toString()
          .trim();
      final persistedUrl =
          profile?['profile_photo_url']?.toString().trim() ?? '';
      final imageUrl = persistedUrl.isNotEmpty
          ? persistedUrl
          : _firstNonEmpty([
              profile?['avatar_url'],
              profile?['photo_url'],
              metadata['avatar_url'],
              metadata['picture'],
            ]);
      if (!mounted) return;
      setState(() {
        _fullName = profileName.isNotEmpty
            ? profileName
            : (metaName?.isNotEmpty == true
                  ? metaName!
                  : t(context, 'patientName'));
        _profileImageUrl = imageUrl;
        _phone =
            profile?['phone']?.toString().trim() ??
            metadata['phone']?.toString().trim() ??
            user?.phone ??
            '-';
        _medicalCode = profile?['medical_code']?.toString().trim() ?? '-';
      });
      _loadBiometricPreference();
      final rawPhone =
          profile?['phone']?.toString().trim() ?? user?.phone ?? '';
      _restoreChangePinCooldown(rawPhone);
    } catch (e) {
      debugPrint('Settings profile load error: $e');
    }
  }

  Future<void> _loadBiometricPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('biometric_pin_enabled_$_phone') ?? false;
    if (!mounted) return;
    setState(() {
      _biometricEnabled = enabled;
    });
  }

  Future<void> _toggleBiometric(bool enabled) async {
    if (!enabled) {
      final prefs = await SharedPreferences.getInstance();
      // Hapus data biometric saat disable
      await prefs.remove('biometric_pin_enabled_$_phone');
      await prefs.remove('biometric_pin_$_phone');
      if (mounted) setState(() => _biometricEnabled = false);
      return;
    }

    final auth = LocalAuthentication();

    // Cek apakah device support biometric
    final supported = await auth.isDeviceSupported();
    if (!supported) {
      if (mounted) {
        _showBiometricNotSupportedDialog();
      }
      return;
    }

    // Cek apakah biometric tersedia (hardware + enrolled)
    final canCheck = await auth.canCheckBiometrics;
    if (!canCheck) {
      if (mounted) {
        _showBiometricNotEnrolledDialog();
      }
      return;
    }

    // PENTING: Double check apakah ada biometric yang sudah dienroll
    final availableBiometrics = await auth.getAvailableBiometrics();
    if (availableBiometrics.isEmpty) {
      if (mounted) {
        _showBiometricNotEnrolledDialog();
      }
      return;
    }

    if (!mounted) return;

    // Tampilkan dialog konfirmasi sebelum meminta izin
    final proceed = await _showBiometricPermissionDialog();
    if (!proceed || !mounted) return;
    final biometricReason = t(context, 'biometricReason');

    try {
      // Disable FLAG_SECURE sementara agar system biometric prompt bisa muncul
      await ScreenSecurityService.disable();

      final authenticated = await auth.authenticate(
        localizedReason: biometricReason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );

      // Re-enable setelah authentication selesai
      await ScreenSecurityService.enable();

      if (!authenticated) {
        if (mounted) _snack(t(context, 'biometricSetupFailed'));
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('biometric_pin_enabled_$_phone', true);
      if (mounted) setState(() => _biometricEnabled = true);
    } on PlatformException catch (e) {
      await ScreenSecurityService.enable(); // pastikan re-enable
      if (mounted) {
        final errorMsg = e.message ?? t(context, 'biometricSetupFailed');
        _snack(errorMsg);
      }
    } catch (_) {
      await ScreenSecurityService.enable(); // pastikan re-enable
    }
  }

  Future<bool> _showBiometricPermissionDialog() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                const Icon(Icons.fingerprint_rounded, color: _c500, size: 28),
                const SizedBox(width: 12),
                Text(
                  t(context, 'biometricPermissionTitle'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            content: Text(
              t(context, 'biometricPermissionMessage'),
              style: const TextStyle(fontSize: 14, color: _ink3, height: 1.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  t(context, 'cancel'),
                  style: const TextStyle(
                    color: _ink3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _c500,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  t(context, 'allowBtn'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showBiometricNotSupportedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.orange, size: 28),
            const SizedBox(width: 12),
            Text(
              t(context, 'biometricNotSupportedTitle'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Text(
          t(context, 'biometricNotSupportedMessage'),
          style: const TextStyle(fontSize: 14, color: _ink3, height: 1.5),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: _c500,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              t(context, 'closeBtn'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _showBiometricNotEnrolledDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.orange,
              size: 28,
            ),
            const SizedBox(width: 12),
            Text(
              t(context, 'biometricNotEnrolledTitle'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Text(
          t(context, 'biometricNotEnrolledMessage'),
          style: const TextStyle(fontSize: 14, color: _ink3, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              t(context, 'cancelBtn'),
              style: const TextStyle(color: _ink3, fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              // Disable FLAG_SECURE agar system settings bisa diakses
              await ScreenSecurityService.disable();
              await openAppSettings(); // dari permission_handler
              // FLAG_SECURE akan otomatis re-enable saat kembali ke screen ini
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _c500,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              t(context, 'openSettingsBtn'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _snack(String message) {
    showAppSnackBar(context, message, type: AppSnackBarType.success);
  }

  Future<void> _copyMedicalCode() async {
    await Clipboard.setData(ClipboardData(text: _medicalCode));
    if (mounted) _snack(t(context, 'patientIdCopied'));
  }

  String? _firstNonEmpty(List<dynamic> values) {
    for (final v in values) {
      final s = v?.toString().trim() ?? '';
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  void _handleImageError() {
    if (!mounted || _profileImageUrl == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _profileImageUrl = null);
    });
  }

  void _confirmLogout() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFFFECEB),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.logout_rounded,
                color: Color(0xFFD94F45),
                size: 24,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              t(ctx, 'logoutTitle'),
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t(ctx, 'logoutDesc'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: _ink3, height: 1.5),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _c300),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      t(ctx, 'cancel'),
                      style: const TextStyle(
                        color: _c700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _doLogout();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD94F45),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                    ),
                    child: Text(
                      t(ctx, 'logoutConfirm'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _clearLocalSessionState() async {
    final prefs = await SharedPreferences.getInstance();
    // Hapus biometric hanya saat logout/hapus akun eksplisit.
    final boundPhone = await AppLockService.getBoundPhone();
    final logoutPhone = boundPhone?.trim().isNotEmpty == true
        ? boundPhone!.trim()
        : (_phone == '-' ? '' : _phone.trim());
    await AppLockService.disableBiometricForPhone(logoutPhone);

    // Clear phone number agar tidak ada binding dengan user lain.
    await prefs.remove('user_phone');
    await AppLockService.clearUserPhone();
    await AppLockService.unlock(); // Unlock agar tidak stuck
  }

  Future<void> _doLogout() async {
    try {
      await _clearLocalSessionState();
      await SupabaseAuthService().signOut();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/', (r) => false);
    } catch (e) {
      debugPrint('Logout error: $e');
    }
  }

  void _confirmDeleteAccount() {
    if (_deletingAccount) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFFFECEB),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.delete_forever_rounded,
                color: Color(0xFFD94F45),
                size: 26,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              t(ctx, 'deleteAccountTitle'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t(ctx, 'deleteAccountDesc'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: _ink3, height: 1.5),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _c300),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      t(ctx, 'cancel'),
                      style: const TextStyle(
                        color: _c700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _doDeleteAccount();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD94F45),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                    ),
                    child: Text(
                      t(ctx, 'deleteAccountConfirm'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _doDeleteAccount() async {
    if (_deletingAccount) return;
    setState(() => _deletingAccount = true);
    try {
      final deleter =
          widget.onDeleteAccount ?? () => SupabaseAuthService().deleteAccount();
      await deleter();
      await _clearLocalSessionState();
      if (!mounted) return;
      showAppSnackBar(
        context,
        t(context, 'deleteAccountSuccess'),
        type: AppSnackBarType.success,
      );
      Navigator.of(context).pushNamedAndRemoveUntil('/', (r) => false);
    } catch (e) {
      debugPrint('Delete account error: $e');
      if (!mounted) return;
      showAppSnackBar(
        context,
        t(context, 'deleteAccountFailed'),
        type: AppSnackBarType.error,
      );
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Title "Pengaturan"
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Text(
                t(context, 'settingsTitle'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ),
            _buildProfileHeader(),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Akun ──────────────────────────────────────────────
                  _buildSectionLabel(t(context, 'groupAccount')),
                  _buildCard([
                    _buildItem(
                      icon: Icons.person_outline_rounded,
                      label: t(context, 'menuEditProfile'),
                      onTap: () async {
                        final refreshed = await Navigator.of(context)
                            .push<bool>(
                              MaterialPageRoute(
                                builder: (_) => const EditProfileScreen(),
                              ),
                            );
                        if (refreshed == true && mounted) _loadProfile();
                      },
                    ),
                    _buildDivider(),
                    _buildChangePinItem(),
                    _buildDivider(),
                    _buildDeleteAccountItem(),
                  ]),
                  const SizedBox(height: 24),

                  // ── Preferensi ────────────────────────────────────────
                  _buildSectionLabel(t(context, 'groupPreferences')),
                  _buildCard([
                    _buildItem(
                      icon: Icons.notifications_outlined,
                      label: t(context, 'menuNotification'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const NotificationPreferencesScreen(),
                        ),
                      ),
                    ),
                    _buildDivider(),
                    _buildLanguageItem(),
                  ]),
                  const SizedBox(height: 24),

                  _buildSectionLabel(t(context, 'securitySection')),
                  _buildCard([_buildBiometricItem()]),
                  const SizedBox(height: 24),

                  // ── Dukungan & Tentang ────────────────────────────────
                  _buildSectionLabel(t(context, 'groupSupport')),
                  _buildCard([
                    _buildItem(
                      icon: Icons.help_outline_rounded,
                      label: t(context, 'menuFaq'),
                      onTap: () => Navigator.of(
                        context,
                      ).push(buildSmoothRoute(const FaqScreen())),
                    ),
                    _buildDivider(),
                    _buildItem(
                      icon: Icons.article_outlined,
                      label: t(context, 'menuTerms'),
                      onTap: () => Navigator.of(
                        context,
                      ).push(buildSmoothRoute(const TermsScreen())),
                    ),
                    _buildDivider(),
                    _buildItem(
                      icon: Icons.info_outline_rounded,
                      label: t(context, 'menuPrivacy'),
                      onTap: () => Navigator.of(
                        context,
                      ).push(buildSmoothRoute(const PrivacyScreen())),
                    ),
                    _buildDivider(),
                    _buildItem(
                      icon: Icons.headset_mic_outlined,
                      label: t(context, 'menuCS'),
                      onTap: () => Navigator.of(
                        context,
                      ).push(buildSmoothRoute(const SupportScreen())),
                    ),
                  ]),
                  const SizedBox(height: 24),

                  // ── Keluar ────────────────────────────────────────────
                  _buildLogoutCard(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Profile header ────────────────────────────────────────────────────────
  Widget _buildProfileHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
    child: Row(
      children: [
        CircleAvatar(
          radius: 32,
          backgroundColor: _c100,
          backgroundImage: _profileImageUrl != null
              ? NetworkImage(_profileImageUrl!)
              : null,
          onBackgroundImageError: _profileImageUrl != null
              ? (e, s) => _handleImageError()
              : null,
          child: _profileImageUrl == null
              ? const Icon(Icons.person_rounded, color: _c500, size: 32)
              : null,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _displayPhone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: _ink3,
                        letterSpacing: _hidePhone ? 1.0 : 0.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _hidePhone = !_hidePhone),
                    child: Icon(
                      _hidePhone
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 16,
                      color: _ink3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.badge_outlined, size: 14, color: _c700),
                  const SizedBox(width: 5),
                  Text(
                    '${t(context, 'patientIdLabel')}: ',
                    style: const TextStyle(fontSize: 11, color: _ink3),
                  ),
                  Expanded(
                    child: Text(
                      _medicalCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _c700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _medicalCode == '-' ? null : _copyMedicalCode,
                    tooltip: t(context, 'copyPatientId'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy_outlined, size: 16),
                    color: _c700,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  // ── Section label ─────────────────────────────────────────────────────────
  Widget _buildSectionLabel(String label) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: _ink3,
      ),
    ),
  );

  // ── Card wrapper ──────────────────────────────────────────────────────────
  Widget _buildCard(List<Widget> children) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A000000),
          blurRadius: 10,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Column(children: children),
  );

  Widget _buildDivider() =>
      Divider(height: 1, indent: 52, endIndent: 0, color: _bg);

  // ── Generic menu item ─────────────────────────────────────────────────────
  Widget _buildItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: _c500, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _ink,
              ),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 20, color: _ink3),
        ],
      ),
    ),
  );

  Widget _buildChangePinItem() {
    final isCooldown = _changePinCooldownSeconds > 0;
    return InkWell(
      onTap: isCooldown ? null : _openChangePin,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(
              Icons.password_rounded,
              color: isCooldown ? _ink3 : const Color(0xFFE87A3E),
              size: 22,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(context, 'menuChangePin'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: isCooldown ? _ink3 : _ink,
                    ),
                  ),
                  if (isCooldown || true) // always show subtitle
                    Text(
                      isCooldown
                          ? t(context, 'changePinAvailableIn').replaceAll(
                              '{seconds}',
                              '$_changePinCooldownSeconds',
                            )
                          : t(context, 'menuChangePinSub'),
                      style: TextStyle(
                        fontSize: 12,
                        color: isCooldown
                            ? const Color(0xFFD94F45)
                            : _ink3,
                      ),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: _ink3),
          ],
        ),
      ),
    );
  }

  Future<void> _restoreChangePinCooldown(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return;
    final remaining = await SupabaseAuthService().newPinCooldownRemaining(
      phone: digits,
    );
    if (!mounted) return;
    if (remaining <= 0) {
      _changePinTimer?.cancel();
      if (_changePinCooldownSeconds != 0) {
        setState(() => _changePinCooldownSeconds = 0);
      }
      return;
    }
    setState(() => _changePinCooldownSeconds = remaining);
    var secondsRemaining = remaining;
    _changePinTimer?.cancel();
    _changePinTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (secondsRemaining > 1) {
        secondsRemaining--;
        setState(() => _changePinCooldownSeconds = secondsRemaining);
      } else {
        timer.cancel();
        setState(() => _changePinCooldownSeconds = 0);
      }
    });
  }

  void _openChangePin() {
    final rawPhone = _phone.trim();
    final digits = rawPhone.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) {
      showAppSnackBar(
        context,
        t(context, 'phoneNotFound'),
        type: AppSnackBarType.error,
      );
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => ChangePinScreen(phoneNumber: digits),
          ),
        )
        .then((_) {
          if (mounted) _restoreChangePinCooldown(digits);
        });
  }

  Widget _buildBiometricItem() => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    leading: const Icon(Icons.fingerprint_rounded, color: _c500, size: 22),
    title: Text(
      t(context, 'biometricLogin'),
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: _ink,
      ),
    ),
    subtitle: Text(
      t(context, 'biometricLoginDesc'),
      style: const TextStyle(fontSize: 12, color: _ink3),
    ),
    trailing: Switch.adaptive(
      value: _biometricEnabled,
      activeThumbColor: _c500,
      onChanged: _toggleBiometric,
    ),
  );

  // ── Language selector ─────────────────────────────────────────────────────
  void _showLanguagePicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ValueListenableBuilder<AppLanguagePreference>(
          valueListenable: appLanguagePreferenceNotifier,
          builder: (context, currentPref, _) {
            final isEnSystem = getDeviceLanguage() == AppLanguage.en;

            return Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x18000000),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDDE5E6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _c100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.language_rounded, color: _c700, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        t(ctx, 'selectLanguage'),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Option 1: Ikuti Sistem
                  _buildLanguageOption(
                    title: t(ctx, 'langSystemDefault'),
                    subtitle: '${t(ctx, 'langSystemDefaultSub')} (${isEnSystem ? 'English' : 'Indonesia'})',
                    icon: Icons.smartphone_rounded,
                    isSelected: currentPref == AppLanguagePreference.system,
                    onTap: () {
                      setLanguagePreference(AppLanguagePreference.system);
                      Navigator.pop(ctx);
                    },
                  ),
                  const SizedBox(height: 8),

                  // Option 2: Bahasa Indonesia
                  _buildLanguageOption(
                    title: 'Bahasa Indonesia',
                    subtitle: 'Indonesia (ID)',
                    iconText: '🇮🇩',
                    isSelected: currentPref == AppLanguagePreference.id,
                    onTap: () {
                      setLanguagePreference(AppLanguagePreference.id);
                      Navigator.pop(ctx);
                    },
                  ),
                  const SizedBox(height: 8),

                  // Option 3: English
                  _buildLanguageOption(
                    title: 'English',
                    subtitle: 'English (EN)',
                    iconText: '🇬🇧',
                    isSelected: currentPref == AppLanguagePreference.en,
                    onTap: () {
                      setLanguagePreference(AppLanguagePreference.en);
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLanguageOption({
    required String title,
    required String subtitle,
    IconData? icon,
    String? iconText,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isSelected ? _c100.withValues(alpha: 0.5) : const Color(0xFFF7FAFA),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? _c500 : const Color(0xFFE5EDED),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              if (icon != null)
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isSelected ? _c700 : const Color(0xFFDDE5E6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: isSelected ? Colors.white : _ink3,
                  ),
                )
              else if (iconText != null)
                Text(
                  iconText,
                  style: const TextStyle(fontSize: 22),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? _c700 : _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: isSelected ? _c700.withValues(alpha: 0.8) : _ink3,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: _c700,
                  size: 22,
                )
              else
                Icon(
                  Icons.radio_button_unchecked_rounded,
                  color: _ink3.withValues(alpha: 0.5),
                  size: 22,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageItem() {
    return ValueListenableBuilder<AppLanguagePreference>(
      valueListenable: appLanguagePreferenceNotifier,
      builder: (context, pref, _) {
        final currentLang = AppLanguageScope.current(context);
        String subtitle;
        String badgeText;

        switch (pref) {
          case AppLanguagePreference.system:
            final langName = currentLang == AppLanguage.en ? 'EN' : 'ID';
            subtitle = '${t(context, 'langSystemDefault')} ($langName)';
            badgeText = 'AUTO';
            break;
          case AppLanguagePreference.id:
            subtitle = 'Bahasa Indonesia (ID)';
            badgeText = 'ID';
            break;
          case AppLanguagePreference.en:
            subtitle = 'English (EN)';
            badgeText = 'EN';
            break;
        }

        return InkWell(
          onTap: () => _showLanguagePicker(context),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.language_rounded, color: _c500, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(context, 'languageToggle'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: _ink3,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _c100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _c300),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        badgeText,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _c700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: _c700,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeleteAccountItem() => InkWell(
    onTap: _deletingAccount ? null : _confirmDeleteAccount,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          const Icon(
            Icons.delete_outline_rounded,
            color: Color(0xFFD94F45),
            size: 22,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              t(context, 'menuDeleteAccount'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFFD94F45),
              ),
            ),
          ),
          if (_deletingAccount)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFD94F45),
              ),
            )
          else
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Color(0xFFD94F45),
            ),
        ],
      ),
    ),
  );

  // ── Logout card ───────────────────────────────────────────────────────────
  Widget _buildLogoutCard() => Container(
    decoration: BoxDecoration(
      color: const Color(0xFFFFECEB),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFFFD5D3)),
    ),
    child: InkWell(
      onTap: _confirmLogout,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            const Icon(
              Icons.logout_rounded,
              color: Color(0xFFD94F45),
              size: 22,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                t(context, 'menuLogout'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFD94F45),
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Color(0xFFD94F45),
            ),
          ],
        ),
      ),
    ),
  );
}
