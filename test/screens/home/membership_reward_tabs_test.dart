import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/config/feature_flags.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/screens/home/history_screen.dart';
import 'package:kedotaapp/screens/home/home_screen.dart';
import 'package:kedotaapp/screens/home/main_screen.dart';
import 'package:kedotaapp/screens/home/membership_benefit_detail_screen.dart';
import 'package:kedotaapp/screens/home/membership_payment_screen.dart';
import 'package:kedotaapp/screens/home/membership_payment_success_screen.dart';
import 'package:kedotaapp/screens/home/membership_screen.dart';
import 'package:kedotaapp/screens/home/reward_screen.dart';
import 'package:kedotaapp/screens/home/settings_screen.dart';
import 'package:kedotaapp/screens/home/voucher_detail_screen.dart';
import 'package:kedotaapp/services/membership_service.dart';
import 'package:kedotaapp/services/reward_service.dart';
import 'package:kedotaapp/widgets/custom_bottom_sheet.dart';
import 'package:kedotaapp/widgets/payment_methods_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({'app_language': 'id'});
    try {
      await Supabase.initialize(
        url: 'https://dummy.supabase.co',
        publishableKey: 'dummy-anon-key',
      );
    } catch (_) {}
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_language': 'id'});
    await loadSavedLanguage();
  });

  void useViewport(
    WidgetTester tester,
    Size size, {
    double dpr = 1.0,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Widget wrap(Widget child) => AppLanguageScope(
    notifier: appLanguageNotifier,
    child: MaterialApp(home: child),
  );

  testWidgets(
    'Release 1 toggles hide Membership and Reward tabs while preserving Beranda, Janji Temu, and Profil',
    (tester) async {
      AppFeatureFlags.setTestOverrides(
        membershipEnabled: false,
        rewardEnabled: false,
      );
      addTearDown(AppFeatureFlags.resetTestOverrides);
      useViewport(tester, const Size(1080, 2400), dpr: 2.0);

      expect(AppFeatureFlags.membershipEnabled, isFalse);
      expect(AppFeatureFlags.rewardEnabled, isFalse);

      await tester.pumpWidget(wrap(const MainScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Janji Temu'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
      expect(find.text('Membership'), findsNothing);
      expect(find.text('Reward'), findsNothing);
      expect(find.byType(HomeBody), findsOneWidget);

      await tester.tap(find.text('Janji Temu'));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryBody), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsBody), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          const MainScreen(
            key: ValueKey('rel1-appt-init'),
            initialIndex: MainScreen.tabAppointment,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HistoryBody), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          const MainScreen(
            key: ValueKey('rel1-profile-init'),
            initialIndex: MainScreen.tabProfile,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SettingsBody), findsOneWidget);

      // Hidden initialIndex safely falls back to HomeBody.
      await tester.pumpWidget(
        wrap(
          const MainScreen(
            key: ValueKey('rel1-hidden-fallback'),
            initialIndex: MainScreen.tabMembership,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomeBody), findsOneWidget);
    },
  );

  testWidgets('MainScreen renders all 5 bottom navigation tabs and switches cleanly', (
    tester,
  ) async {
    AppFeatureFlags.resetTestOverrides();
    expect(AppFeatureFlags.membershipEnabled, isTrue);
    expect(AppFeatureFlags.rewardEnabled, isTrue);
    useViewport(tester, const Size(1080, 2400), dpr: 2.0);

    await tester.pumpWidget(wrap(const MainScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Membership'), findsOneWidget);
    expect(find.text('Janji Temu'), findsOneWidget);
    expect(find.text('Reward'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    expect(find.byType(HomeBody), findsOneWidget);

    await tester.tap(find.text('Membership'));
    await tester.pumpAndSettle();
    expect(find.byType(MembershipBody), findsOneWidget);

    await tester.tap(find.text('Janji Temu'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryBody), findsOneWidget);

    await tester.tap(find.text('Reward'));
    await tester.pumpAndSettle();
    expect(find.byType(RewardBody), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsBody), findsOneWidget);
  });

  testWidgets('5-tab bottom bar renders cleanly on 360px phone with English labels', (
    tester,
  ) async {
    AppFeatureFlags.setTestOverrides(
      membershipEnabled: true,
      rewardEnabled: true,
    );
    addTearDown(AppFeatureFlags.resetTestOverrides);
    useViewport(tester, const Size(360, 800));
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    await loadSavedLanguage();

    await tester.pumpWidget(
      wrap(const MainScreen(initialIndex: MainScreen.tabAppointment)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Membership'), findsOneWidget);
    expect(find.text('Appointment'), findsOneWidget);
    expect(find.text('Reward'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.byType(HistoryBody), findsOneWidget);

    await tester.tap(find.text('Membership'));
    await tester.pumpAndSettle();
    expect(find.byType(MembershipBody), findsOneWidget);

    await tester.tap(find.text('Reward'));
    await tester.pumpAndSettle();
    expect(find.byType(RewardBody), findsOneWidget);
  });

  testWidgets(
    'MembershipBody Early State navigates Detail Benefit -> Payment -> Other Payment -> Success -> Active State & Detail Voucher Sisa Penggunaan',
    (tester) async {
      useViewport(tester, const Size(420, 920));

      var isMember = false;
      String? purchasedMethod;
      var redirectedToHome = false;

      Map<String, dynamic> buildPayload() => {
        'is_active': isMember,
        'member_name': 'Han',
        'saved_this_month': isMember ? 200000 : 0,
        'savings_progress_percent': isMember ? 50 : 0,
        'plan': {
          'code': 'kedota_care_vip',
          'name': 'Kedota Care VIP',
          'subtitle': 'Satu membership untuk layanan Home Care maupun Klinik',
          'price_amount': 399000,
          'tax_percent': 11,
          'tax_amount': 43890,
          'total_amount': 442890,
          'duration_days': 60,
          'potential_monthly_savings': 400000,
        },
        'active_membership': isMember
            ? {
                'id': 'm-1',
                'plan_code': 'kedota_care_vip',
                'status': 'active',
                'payment_method': purchasedMethod ?? 'qris',
                'base_price': 399000,
                'tax_amount': 43890,
                'total_amount': 442890,
                'starts_at': '2026-11-26',
                'valid_until': '2027-01-25',
                'current_cycle': 1,
              }
            : null,
        'benefits': isMember
            ? [
                {
                  'user_voucher_id': 'uv-free',
                  'voucher_id': 'v-free',
                  'code': 'KDTMBR_FREE',
                  'category': 'therapy',
                  'discount_percent': 100,
                  'max_discount_amount': 300000,
                  'min_therapy_count': 1,
                  'max_therapy_count': 1,
                  'custom_label': 'Gratis Terapi',
                  'points_cost': 1,
                  'valid_until': '2026-12-26',
                  'status': 'active',
                  'source': 'membership',
                  'used_count': 0,
                  'total_count': 1,
                  'remaining_count': 1,
                },
                {
                  'user_voucher_id': 'uv-15',
                  'voucher_id': 'v-15',
                  'code': 'KDTMBR_DISC15',
                  'category': 'therapy',
                  'discount_percent': 15,
                  'max_discount_amount': 50000,
                  'min_therapy_count': 1,
                  'points_cost': 1,
                  'valid_until': '2026-12-26',
                  'status': 'active',
                  'source': 'membership',
                  'used_count': 2,
                  'total_count': 5,
                  'remaining_count': 3,
                },
              ]
            : const [],
      };

      final fakeMembershipService = MembershipService(
        rpcOverride: (fnName, {params}) async {
          if (fnName == 'get_membership_summary') {
            return buildPayload();
          }
          if (fnName == 'purchase_kedota_membership') {
            purchasedMethod = params?['p_payment_method']?.toString();
            isMember = true;
            return buildPayload();
          }
          return null;
        },
      );

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: MembershipBody(
              membershipService: fakeMembershipService,
              onSuccessRedirectCompleted: () => redirectedToHome = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Clean tab header (no back button) + Early State content
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.text('Membership'), findsOneWidget);
      expect(find.text('Kedota Care VIP'), findsOneWidget);
      expect(find.text('Potensi Hemat Hingga'), findsOneWidget);
      expect(find.text('Rp400.000/bulan'), findsOneWidget);
      expect(find.text('Gratis Janji Temu'), findsOneWidget);
      expect(find.text('Gratis Ongkir'), findsOneWidget);
      expect(find.text('Voucher Diskon 15%'), findsOneWidget);
      expect(find.text('Reward Eksklusif'), findsOneWidget);
      expect(find.text('Hanya Rp399.000'), findsOneWidget);

      // 1. Open Detail Benefit
      await tester.tap(find.text('Lihat Detail'));
      await tester.pumpAndSettle();
      expect(find.byType(MembershipBenefitDetailScreen), findsOneWidget);
      expect(find.text('Detail Benefit'), findsOneWidget);
      expect(find.text('Akses Reward Eksklusif'), findsOneWidget);
      expect(find.text('Penukaran Voucher Sebesar 25%'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      // 2. Tap Beli Membership -> Metode Pembayaran -> Metode Pembayaran Lainnya
      await tester.tap(find.text('Beli Membership'));
      await tester.pumpAndSettle();
      expect(find.byType(MembershipPaymentScreen), findsOneWidget);
      expect(find.text('Rincian Pesanan'), findsOneWidget);
      expect(find.text('Rp43.890'), findsOneWidget);
      expect(find.text('Total Harga Rp442.890'), findsOneWidget);

      await tester.tap(find.text('Metode Pembayaran Lainnya'));
      await tester.pumpAndSettle();
      expect(find.byType(OtherPaymentMethodsPickerScreen), findsOneWidget);
      expect(find.text('OVO'), findsOneWidget);
      expect(find.text('BCA'), findsOneWidget);

      await tester.tap(find.text('OVO'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beli Membership'));
      await tester.pumpAndSettle();

      // 3. Payment Success screen + 3s redirect callback
      expect(purchasedMethod, 'ovo');
      expect(find.byType(MembershipPaymentSuccessScreen), findsOneWidget);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
      expect(
        find.text('Akun anda berhasil menjadi membership Kedota Care VIP'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
      expect(redirectedToHome, isTrue);

      // 4. Render Active State in a fresh MaterialApp tree with savings + benefits + Sisa Penggunaan
      await tester.pumpWidget(
        AppLanguageScope(
          key: const ValueKey('membership-active-app'),
          notifier: appLanguageNotifier,
          child: MaterialApp(
            key: const ValueKey('membership-active-nav'),
            home: Scaffold(
              body: MembershipBody(membershipService: fakeMembershipService),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.text('25 Januari 2027'), findsOneWidget);
      final activeUntilRect = tester.getRect(find.text('Aktif Hingga'));
      final validDateRect = tester.getRect(find.text('25 Januari 2027'));
      final renewedMonthlyRect = tester.getRect(
        find.text('Diperbarui tiap bulan'),
      );
      expect(activeUntilRect.left, closeTo(37, 2));
      expect(validDateRect.right, closeTo(383, 2));
      expect(renewedMonthlyRect.right, closeTo(400, 2));
      expect(find.text('Kamu Sudah Menghemat Bulan Ini Sebesar'), findsOneWidget);
      expect(find.text('Rp200.000'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Max. terapi 1x'), findsOneWidget);
      expect(find.text('15%'), findsOneWidget);

      // Open Detail Voucher for Diskon 15% and verify Sisa Penggunaan card
      await tester.tap(find.text('15%'));
      await tester.pumpAndSettle();
      expect(find.byType(VoucherDetailScreen), findsOneWidget);
      expect(find.text('Sisa Penggunaan'), findsOneWidget);
      expect(find.text('3 dari 5'), findsOneWidget);
      expect(find.text('2 kali sudah terpakai'), findsOneWidget);
    },
  );

  testWidgets(
    'RewardBody matches Figma tabs, switches to Penukaran Voucher, redeems via RPC, and opens Detail Voucher',
    (tester) async {
      useViewport(tester, const Size(420, 920));

      var pointsBalance = 150;
      var v1Quota = 3;
      final ownedVouchers = <Map<String, dynamic>>[
        {
          'user_voucher_id': 'uv-1',
          'voucher_id': 'v-1',
          'code': 'KDTV15',
          'category': 'therapy',
          'discount_percent': 15,
          'max_discount_amount': 50000,
          'min_therapy_count': 1,
          'valid_until': '2026-12-31',
          'points_cost': 100,
          'status': 'active',
        },
        {
          'user_voucher_id': 'uv-2',
          'voucher_id': 'v-1',
          'code': 'KDTV15',
          'category': 'therapy',
          'discount_percent': 15,
          'max_discount_amount': 50000,
          'min_therapy_count': 1,
          'valid_until': '2026-12-31',
          'points_cost': 100,
          'status': 'active',
        },
      ];

      final fakeService = RewardService(
        rpcOverride: (fnName, {params}) async {
          if (fnName == 'get_reward_summary') {
            return {
              'points_balance': pointsBalance,
              'completed_sessions': 0,
              'tier': 'bronze',
              'next_tier': 'silver',
              'sessions_to_next_tier': 2,
              'tier_valid_until': '2027-01-10',
              'catalog': [
                {
                  'voucher_id': 'v-1',
                  'code': 'KDTV15',
                  'category': 'therapy',
                  'discount_percent': 15,
                  'max_discount_amount': 50000,
                  'min_therapy_count': 1,
                  'valid_until': '2026-12-31',
                  'points_cost': 100,
                  'remaining_quota': v1Quota,
                },
                {
                  'voucher_id': 'v-2',
                  'code': 'KDTV20',
                  'category': 'therapy',
                  'discount_percent': 20,
                  'max_discount_amount': 75000,
                  'min_therapy_count': 2,
                  'valid_until': '2027-01-31',
                  'points_cost': 200,
                  'remaining_quota': 3,
                },
                {
                  'voucher_id': 'v-ship',
                  'code': 'KDTONGKIR',
                  'category': 'shipping',
                  'discount_percent': 100,
                  'max_discount_amount': 35000,
                  'min_therapy_count': 1,
                  'valid_until': '2027-01-31',
                  'points_cost': 150,
                  'remaining_quota': 3,
                },
                {
                  'voucher_id': 'v-mem',
                  'code': 'KDTMBR50',
                  'category': 'membership',
                  'discount_percent': 50,
                  'max_discount_amount': 50000,
                  'min_therapy_count': 1,
                  'valid_until': '2027-02-28',
                  'points_cost': 100,
                  'remaining_quota': 3,
                },
              ],
              'owned_vouchers': List<Map<String, dynamic>>.from(ownedVouchers),
            };
          }
          if (fnName == 'redeem_reward_voucher') {
            expect(params?['p_voucher_id'], 'v-1');
            pointsBalance -= 100;
            v1Quota -= 1;
            ownedVouchers.add({
              'user_voucher_id': 'uv-3',
              'voucher_id': 'v-1',
              'code': 'KDTV15',
              'category': 'therapy',
              'discount_percent': 15,
              'max_discount_amount': 50000,
              'min_therapy_count': 1,
              'valid_until': '2026-12-31',
              'points_cost': 100,
              'status': 'active',
            });
            return {
              'user_voucher_id': 'uv-3',
              'points_balance': pointsBalance,
            };
          }
          return null;
        },
      );

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: RewardBody(rewardService: fakeService),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tab header matches sibling tabs (title only, no back button)
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.text('Reward'), findsOneWidget);

      // Bronze starter banner with 150 points
      expect(find.text('Bronze'), findsOneWidget);
      expect(find.text('Aktif'), findsOneWidget);
      expect(find.text('150 points'), findsOneWidget);

      // Own voucher segment has 2 sub-tabs (Voucher Terapi, Voucher Ongkir)
      expect(find.text('Voucher Saya'), findsOneWidget);
      expect(find.text('Penukaran Voucher'), findsOneWidget);
      expect(find.text('Voucher Terapi'), findsOneWidget);
      expect(find.text('Voucher Ongkir'), findsOneWidget);
      expect(find.text('Membership'), findsNothing);
      expect(find.text('Pakai'), findsNWidgets(2));

      // Switch to Penukaran Voucher -> shows 3 sub-tabs including Membership
      await tester.tap(find.text('Penukaran Voucher'));
      await tester.pumpAndSettle();
      expect(find.text('Membership'), findsOneWidget);
      expect(find.text('Tersisa: 3'), findsNWidgets(2));

      // Tap Tukar 100 Point on the first voucher
      await tester.tap(find.text('Tukar\n100 Point').first);
      await tester.pumpAndSettle();
      expect(find.text('Tukar Voucher'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(CustomBottomSheet),
          matching: find.text('Tukar'),
        ),
      );
      await tester.pumpAndSettle();

      // Points deducted: 150 - 100 = 50 points, stock decremented 3 -> 2 on v-1
      expect(find.text('50 points'), findsOneWidget);
      expect(find.text('Tersisa: 2'), findsOneWidget);

      // Switch back to Voucher Saya -> now has 3 therapy vouchers (2 starter + 1 redeemed)
      await tester.tap(find.text('Voucher Saya'));
      await tester.pumpAndSettle();
      expect(find.text('Pakai'), findsNWidgets(3));
      await tester.tap(find.text('15%').first);
      await tester.pumpAndSettle();

      expect(find.byType(VoucherDetailScreen), findsOneWidget);
      expect(find.text('Detail Voucher'), findsOneWidget);
      expect(find.text('Voucher Diskon'), findsOneWidget);
      expect(find.text('Berlaku Hingga'), findsOneWidget);
      expect(find.text('Maks. Potongan'), findsOneWidget);
      expect(find.text('Cara Menggunakan Voucher'), findsOneWidget);
      expect(find.text('Syarat & Ketentuan'), findsOneWidget);
    },
  );

  testWidgets(
    'RewardBody shows Membership tab in Voucher Saya for active members and displays redeemed membership voucher',
    (tester) async {
      useViewport(tester, const Size(420, 920));

      var pointsBalance = 200;
      var mbrQuota = 2;
      final ownedVouchers = <Map<String, dynamic>>[];

      final memberService = RewardService(
        rpcOverride: (fnName, {params}) async {
          if (fnName == 'get_reward_summary') {
            return {
              'points_balance': pointsBalance,
              'completed_sessions': 2,
              'tier': 'silver',
              'next_tier': 'gold',
              'sessions_to_next_tier': 3,
              'tier_valid_until': '2027-01-10',
              'has_active_membership': true,
              'catalog': [
                {
                  'id': 'v-mem-50',
                  'code': 'KDTMBR50',
                  'category': 'membership',
                  'discount_percent': 50,
                  'max_discount_amount': 75000,
                  'min_therapy_count': 1,
                  'requires_membership': true,
                  'valid_until': '2027-02-28',
                  'points_cost': 150,
                  'remaining_quota': mbrQuota,
                },
              ],
              'owned_vouchers': List<Map<String, dynamic>>.from(ownedVouchers),
            };
          }
          if (fnName == 'redeem_reward_voucher') {
            expect(params?['p_voucher_id'], 'v-mem-50');
            pointsBalance -= 150;
            mbrQuota -= 1;
            ownedVouchers.add({
              'user_voucher_id': 'uv-mem-1',
              'voucher_id': 'v-mem-50',
              'code': 'KDTMBR50',
              'category': 'membership',
              'discount_percent': 50,
              'max_discount_amount': 75000,
              'min_therapy_count': 1,
              'requires_membership': true,
              'valid_until': '2027-02-28',
              'points_cost': 150,
              'status': 'active',
            });
            return {
              'user_voucher_id': 'uv-mem-1',
              'points_balance': pointsBalance,
            };
          }
          return null;
        },
      );

      await tester.pumpWidget(
        wrap(Scaffold(body: RewardBody(rewardService: memberService))),
      );
      await tester.pumpAndSettle();

      // Active member sees Membership sub-tab even inside Voucher Saya.
      expect(find.text('Membership'), findsOneWidget);

      // Switch to Penukaran Voucher -> Membership and redeem KDTMBR50.
      await tester.tap(find.text('Penukaran Voucher'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Membership'));
      await tester.pumpAndSettle();
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Khusus VIP'), findsOneWidget);

      await tester.tap(find.text('Tukar\n150 Point'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(CustomBottomSheet),
          matching: find.text('Tukar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('50 points'), findsOneWidget);

      // Switch back to Voucher Saya -> Membership tab displays KDTMBR50!
      await tester.tap(find.text('Voucher Saya'));
      await tester.pumpAndSettle();
      expect(find.text('Membership'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Pakai'), findsOneWidget);
    },
  );

  testWidgets(
    'RewardBody still displays membership-exclusive catalog vouchers to non-members and redirects to Membership tab',
    (tester) async {
      useViewport(tester, const Size(420, 920));

      var redeemCalls = 0;
      var redirectedToMembership = 0;

      final nonMemberService = RewardService(
        rpcOverride: (fnName, {params}) async {
          if (fnName == 'get_reward_summary') {
            return {
              'points_balance': 300,
              'completed_sessions': 0,
              'tier': 'bronze',
              'next_tier': 'silver',
              'sessions_to_next_tier': 2,
              'tier_valid_until': '2027-01-10',
              'has_active_membership': false,
              'catalog': [
                {
                  'id': 'v-vip-25',
                  'code': 'KDTVIP_DISC25',
                  'category': 'therapy',
                  'discount_percent': 25,
                  'max_discount_amount': 100000,
                  'min_therapy_count': 1,
                  'requires_membership': true,
                  'valid_until': '2027-06-30',
                  'points_cost': 120,
                  'remaining_quota': 4,
                },
                {
                  'id': 'v-mem-50',
                  'code': 'KDTMBR50',
                  'category': 'membership',
                  'discount_percent': 50,
                  'max_discount_amount': 75000,
                  'min_therapy_count': 1,
                  'requires_membership': true,
                  'valid_until': '2027-02-28',
                  'points_cost': 150,
                  'remaining_quota': 2,
                },
              ],
              'owned_vouchers': const [],
            };
          }
          if (fnName == 'redeem_reward_voucher') {
            redeemCalls += 1;
          }
          return null;
        },
      );

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: RewardBody(
              rewardService: nonMemberService,
              onNavigateToMembershipTab: () => redirectedToMembership += 1,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Non-member does NOT see Membership sub-tab inside Voucher Saya.
      expect(find.text('Voucher Saya'), findsOneWidget);
      expect(find.text('Membership'), findsNothing);

      // Penukaran Voucher STILL shows VIP therapy + Membership vouchers with VIP badge.
      await tester.tap(find.text('Penukaran Voucher'));
      await tester.pumpAndSettle();
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('Khusus VIP'), findsOneWidget);

      await tester.tap(find.text('Tukar\n120 Point'));
      await tester.pumpAndSettle();
      expect(find.text('Khusus Member VIP'), findsOneWidget);
      await tester.tap(find.text('Aktifkan Membership'));
      await tester.pumpAndSettle();

      expect(redeemCalls, 0);
      expect(redirectedToMembership, 1);

      // Detail screen on Membership tab voucher also shows Aktifkan Membership CTA.
      await tester.tap(find.text('Membership'));
      await tester.pumpAndSettle();
      expect(find.text('50%'), findsOneWidget);
      await tester.tap(find.text('50%'));
      await tester.pumpAndSettle();
      expect(find.byType(VoucherDetailScreen), findsOneWidget);
      expect(find.text('Aktifkan Membership'), findsOneWidget);

      await tester.tap(find.text('Aktifkan Membership'));
      await tester.pumpAndSettle();
      expect(redeemCalls, 0);
      expect(redirectedToMembership, 2);
      expect(find.byType(VoucherDetailScreen), findsNothing);
    },
  );
}
