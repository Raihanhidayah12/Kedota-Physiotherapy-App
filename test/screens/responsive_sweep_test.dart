import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/models/chat_message.dart';
import 'package:kedotaapp/screens/auth/forgot_pin_screen.dart';
import 'package:kedotaapp/screens/auth/sign_in_screen.dart';
import 'package:kedotaapp/screens/errors/no_internet_screen.dart';
import 'package:kedotaapp/screens/errors/server_down_screen.dart';
import 'package:kedotaapp/screens/home/ai_chat_screen.dart';
import 'package:kedotaapp/screens/home/edit_profile_screen.dart';
import 'package:kedotaapp/screens/home/history_screen.dart';
import 'package:kedotaapp/screens/home/main_screen.dart';
import 'package:kedotaapp/screens/home/membership_benefit_detail_screen.dart';
import 'package:kedotaapp/screens/home/membership_payment_screen.dart';
import 'package:kedotaapp/screens/home/membership_payment_success_screen.dart';
import 'package:kedotaapp/screens/home/membership_screen.dart';
import 'package:kedotaapp/screens/home/point_history_screen.dart';
import 'package:kedotaapp/screens/home/reservation_flow_screen.dart';
import 'package:kedotaapp/screens/home/reward_screen.dart';
import 'package:kedotaapp/screens/home/settings_screen.dart';
import 'package:kedotaapp/screens/home/support_info_screens.dart';
import 'package:kedotaapp/screens/home/voucher_detail_screen.dart';
import 'package:kedotaapp/screens/onboarding/onboarding_screen.dart';
import 'package:kedotaapp/services/ai_chat_service.dart';
import 'package:kedotaapp/services/membership_service.dart';
import 'package:kedotaapp/services/reward_service.dart';
import 'package:kedotaapp/widgets/payment_methods_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeChatService extends AiChatService {
  @override
  Future<String?> latestConversationId() async => 'conv-1';

  @override
  Future<List<ChatMessage>> loadHistory(
    String conversationId, {
    int limit = 50,
  }) async => [
    ChatMessage(
      id: 1,
      localId: 'm1',
      role: ChatRole.assistant,
      content: 'Selamat Datang di Kedota Care! Ada yang ingin ditanyakan?',
      createdAt: DateTime(2026, 11, 26, 9, 45),
    ),
    ChatMessage(
      id: 2,
      localId: 'm2',
      role: ChatRole.user,
      content: 'Apa saja yang diperlukan untuk membuat janji temu?',
      createdAt: DateTime(2026, 11, 26, 9, 46),
    ),
  ];
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dotenv.testLoad(fileInput: 'SUPABASE_URL=https://dummy.supabase.co\n');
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

  MembershipService buildFakeMembership({required bool isActive}) =>
      MembershipService(
        rpcOverride: (fnName, {params}) async {
          if (fnName == 'get_membership_summary') {
            return {
              'is_active': isActive,
              'member_name': 'Pasien Kedota Sangat Panjang Namanya',
              'saved_this_month': isActive ? 200000 : 0,
              'savings_progress_percent': isActive ? 95 : 0,
              'plan': {
                'code': 'kedota_care_vip',
                'name': 'Kedota Care VIP',
                'subtitle':
                    'Satu membership untuk layanan Home Care maupun Klinik',
                'price_amount': 399000,
                'tax_percent': 11,
                'tax_amount': 43890,
                'total_amount': 442890,
                'duration_days': 60,
                'potential_monthly_savings': 400000,
              },
              'active_membership': isActive
                  ? {
                      'id': 'm-1',
                      'plan_code': 'kedota_care_vip',
                      'status': 'active',
                      'payment_method': 'qris',
                      'base_price': 399000,
                      'tax_amount': 43890,
                      'total_amount': 442890,
                      'starts_at': '2026-11-26',
                      'valid_until': '2027-01-24',
                      'current_cycle': 1,
                    }
                  : null,
              'benefits': isActive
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
                        'valid_until': '2027-06-30',
                        'points_cost': 0,
                        'status': 'active',
                        'source': 'membership',
                        'used_count': 1,
                        'total_count': 5,
                        'remaining_count': 4,
                      },
                      {
                        'user_voucher_id': 'uv-disc15',
                        'voucher_id': 'v-disc15',
                        'code': 'KDTMBR_DISC15',
                        'category': 'therapy',
                        'discount_percent': 15,
                        'max_discount_amount': 50000,
                        'min_therapy_count': 1,
                        'valid_until': '2027-06-30',
                        'points_cost': 0,
                        'status': 'active',
                        'source': 'membership',
                        'used_count': 2,
                        'total_count': 5,
                        'remaining_count': 3,
                      },
                    ]
                  : const [],
            };
          }
          return null;
        },
      );

  RewardService buildFakeReward() => RewardService(
    rpcOverride: (fnName, {params}) async {
      if (fnName == 'get_reward_summary') {
        return {
          'points_balance': 450,
          'completed_sessions': 6,
          'tier': 'gold',
          'next_tier': 'platinum',
          'sessions_to_next_tier': 2,
          'tier_valid_until': '2027-01-10',
          'catalog': [
            {
              'id': 'v-cat',
              'code': 'KDTV25',
              'category': 'therapy',
              'discount_percent': 25,
              'max_discount_amount': 50000,
              'min_therapy_count': 1,
              'valid_until': '2027-06-30',
              'points_cost': 120,
              'remaining_quota': 4,
            },
          ],
          'owned_vouchers': [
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
              'valid_until': '2027-06-30',
              'points_cost': 0,
              'status': 'active',
              'used_count': 0,
              'total_count': 1,
              'remaining_count': 1,
            },
            {
              'user_voucher_id': 'uv-15',
              'voucher_id': 'v-15',
              'code': 'KDTV15',
              'category': 'therapy',
              'discount_percent': 15,
              'max_discount_amount': 50000,
              'min_therapy_count': 1,
              'valid_until': '2027-06-30',
              'points_cost': 100,
              'status': 'active',
              'used_count': 2,
              'total_count': 5,
              'remaining_count': 3,
            },
          ],
        };
      }
      if (fnName == 'get_reward_point_history') {
        return [
          {
            'id': 'ev-1',
            'event_type': 'session_completed',
            'reference_key': 'appt:1',
            'points_delta': 50,
            'description': 'Completed session EMR-1010-82716382',
            'created_at': '2026-11-25T17:44:40Z',
          },
          {
            'id': 'ev-2',
            'event_type': 'voucher_redeemed',
            'reference_key': 'redeem:1',
            'points_delta': -120,
            'description': 'Redeemed KDTVIP_DISC25',
            'created_at': '2026-11-25T19:44:45Z',
          },
        ];
      }
      return null;
    },
  );

  testWidgets('Sweep all screens across narrow, scaled, and tablet viewports', (
    tester,
  ) async {
    final configs = [
      (name: '320x568@1.0x', size: const Size(320, 568), scale: 1.0),
      (name: '360x640@1.3x', size: const Size(360, 640), scale: 1.3),
      (name: '640x360@1.0x', size: const Size(640, 360), scale: 1.0),
      (name: '800x1100@1.0x', size: const Size(800, 1100), scale: 1.0),
    ];

    final sampleVoucher = const RewardVoucher(
      userVoucherId: 'uv-15',
      voucherId: 'v-15',
      code: 'KDTV15',
      category: 'therapy',
      discountPercent: 15,
      maxDiscountAmount: 50000,
      minTherapyCount: 1,
      validUntilIso: '2027-06-30',
      pointsCost: 100,
      usedCount: 2,
      totalCount: 5,
      remainingCount: 3,
    );

    const plan = MembershipPlanInfo(
      code: 'kedota_care_vip',
      name: 'Kedota Care VIP',
      subtitle: 'Satu membership untuk layanan Home Care maupun Klinik',
      priceAmount: 399000,
      taxPercent: 11,
      taxAmount: 43890,
      totalAmount: 442890,
      durationDays: 60,
      potentialMonthlySavings: 400000,
    );

    final issues = <String>[];
    final previousOnError = FlutterError.onError;

    for (final cfg in configs) {
      tester.view.physicalSize = cfg.size;
      tester.view.devicePixelRatio = 1.0;

      final screens = <(String, Widget Function())>[
        ('SignInScreen', () => const SignInScreen()),
        ('ForgotPinScreen', () => const ForgotPinScreen()),
        ('OnboardingScreen', () => const OnboardingScreen()),
        ('NoInternetScreen', () => NoInternetScreen(onRetry: () async => true)),
        ('ServerDownScreen', () => ServerDownScreen(onRetry: () async => true)),
        (
          'EditProfileScreen',
          () => const EditProfileScreen(requireCompleteProfile: false),
        ),
        ('MainScreen_Home', () => const MainScreen(initialIndex: 0)),
        (
          'MainScreen_History',
          () => const MainScreen(initialIndex: MainScreen.tabAppointment),
        ),
        (
          'MainScreen_Profile',
          () => const MainScreen(initialIndex: MainScreen.tabProfile),
        ),
        (
          'MembershipBody_Early',
          () => Scaffold(
            body: MembershipBody(
              membershipService: buildFakeMembership(isActive: false),
            ),
          ),
        ),
        (
          'MembershipBody_Active',
          () => Scaffold(
            body: MembershipBody(
              membershipService: buildFakeMembership(isActive: true),
            ),
          ),
        ),
        (
          'MembershipBenefitDetailScreen',
          () => const MembershipBenefitDetailScreen(),
        ),
        (
          'MembershipPaymentScreen',
          () => MembershipPaymentScreen(
            plan: plan,
            membershipService: buildFakeMembership(isActive: false),
          ),
        ),
        (
          'MembershipPaymentSuccessScreen',
          () => MembershipPaymentSuccessScreen(onRedirectCompleted: () {}),
        ),
        (
          'RewardBody',
          () => Scaffold(body: RewardBody(rewardService: buildFakeReward())),
        ),
        (
          'VoucherDetailScreen_Owned',
          () => VoucherDetailScreen(voucher: sampleVoucher, isOwned: true),
        ),
        (
          'VoucherDetailScreen_Redeem',
          () => VoucherDetailScreen(
            voucher: sampleVoucher,
            isOwned: false,
            canRedeem: true,
            onRedeem: () async {},
          ),
        ),
        (
          'PointHistoryScreen',
          () => PointHistoryScreen(
            initialBalance: 450,
            rewardService: buildFakeReward(),
          ),
        ),
        ('HistoryBody', () => const Scaffold(body: HistoryBody())),
        ('SettingsBody', () => const Scaffold(body: SettingsBody())),
        (
          'SupportScreen',
          () => SupportScreen(
            chatService: _FakeChatService(),
            skipChatConsent: true,
          ),
        ),
        (
          'AiChatScreen',
          () => AiChatScreen(
            service: _FakeChatService(),
            skipConsent: true,
          ),
        ),
        (
          'ReservationFlow_Step0',
          () => ReservationFlowScreen(rewardService: buildFakeReward()),
        ),
        (
          'ReservationFlow_Step1',
          () => ReservationFlowScreen(
            initialStepOverride: 1,
            rewardService: buildFakeReward(),
          ),
        ),
        (
          'ReservationFlow_Step2',
          () => ReservationFlowScreen(
            initialServiceType: 'Home Care',
            initialClinic: 'Home Care Malang',
            initialAddress: 'Jl. Raya Permata Jingga No.29, Malang',
            initialStepOverride: 2,
            rewardService: buildFakeReward(),
          ),
        ),
        (
          'ReservationFlow_Step3',
          () => ReservationFlowScreen(
            initialServiceType: 'Home Care',
            initialClinic: 'Home Care Malang',
            initialAddress: 'Jl. Raya Permata Jingga No.29, Malang',
            initialSessionCount: 3,
            initialStepOverride: 3,
            rewardService: buildFakeReward(),
          ),
        ),
        (
          'OtherPaymentMethodsPickerScreen',
          () => OtherPaymentMethodsPickerScreen(
            initialMethod: 'qris',
            footerPrimaryText: 'Total Biaya Rp 685.000',
            footerSecondaryText: '*Belum Termasuk PPN/Biaya Admin',
            actionButtonText: 'Bayar Sekarang',
            onConfirmAction: (_, _) async {},
          ),
        ),
      ];

      for (final (label, builder) in screens) {
        SharedPreferences.setMockInitialValues({'app_language': 'id'});
        final captured = <FlutterErrorDetails>[];
        try {
          FlutterError.onError = (details) {
            captured.add(details);
          };

          await tester.pumpWidget(
            AppLanguageScope(
              notifier: appLanguageNotifier,
              child: MaterialApp(
                builder: (ctx, child) => MediaQuery(
                  data: MediaQuery.of(ctx).copyWith(
                    textScaler: TextScaler.linear(cfg.scale),
                  ),
                  child: child!,
                ),
                home: builder(),
              ),
            ),
          );
          for (var k = 0; k < 12; k++) {
            await tester.pump(const Duration(milliseconds: 100));
          }

        for (final details in captured) {
          final full = details.toString();
          if (full.contains('overflowed') || full.contains('Render')) {
            final lines = full.split('\n');
            final relevantLines = lines
                .where(
                  (l) =>
                      l.contains('overflowed') ||
                      l.contains('relevant error-causing') ||
                      l.contains('package:kedotaapp/') ||
                      l.contains('constraints') ||
                      l.contains('RenderFlex') ||
                      l.contains('creator:') ||
                      l.contains('RenderObject'),
                )
                .take(10)
                .map((l) => l.trim())
                .join(' || ');
            issues.add('[${cfg.name}] $label -> $relevantLines');
          }
        }
          // Tear down timers safely between screens
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 5));
        } finally {
          FlutterError.onError = previousOnError;
        }
      }
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();

    if (issues.isNotEmpty) {
      debugPrint('=== RESPONSIVE ISSUES FOUND (${issues.length}) ===');
      for (final issue in issues) {
        debugPrint(issue);
      }
    }
    expect(issues, isEmpty, reason: issues.join('\n'));
  });

  testWidgets(
    'MembershipPaymentSuccessScreen stays dead-center on phone and tablet widths',
    (tester) async {
      for (final size in [const Size(412, 915), const Size(800, 1100)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          AppLanguageScope(
            notifier: appLanguageNotifier,
            child: MaterialApp(
              home: MembershipPaymentSuccessScreen(
                key: ValueKey('success-${size.width}'),
                onRedirectCompleted: () {},
              ),
            ),
          ),
        );
        for (var k = 0; k < 9; k++) {
          await tester.pump(const Duration(milliseconds: 95));
        }

        final expectedMidX = size.width / 2;
        expect(
          tester.getCenter(find.byIcon(Icons.check_rounded)).dx,
          closeTo(expectedMidX, 1.5),
        );
        expect(
          tester.getCenter(find.text('Pembayaran Berhasil')).dx,
          closeTo(expectedMidX, 1.5),
        );
        expect(
          tester
              .getCenter(
                find.text('Akun anda berhasil menjadi membership Kedota Care VIP'),
              )
              .dx,
          closeTo(expectedMidX, 1.5),
        );
        expect(
          tester
              .getCenter(
                find.textContaining('Anda akan diarahkan ke Beranda', findRichText: true),
              )
              .dx,
          closeTo(expectedMidX, 1.5),
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
