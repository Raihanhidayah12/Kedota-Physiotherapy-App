import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/screens/home/point_history_screen.dart';
import 'package:kedotaapp/screens/home/reward_screen.dart';
import 'package:kedotaapp/services/reward_service.dart';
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

  testWidgets(
    'RewardBody opens PointHistoryScreen cleanly and filters point events',
    (tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeService = RewardService(
        rpcOverride: (fnName, {params}) async {
          if (fnName == 'get_reward_summary') {
            return {
              'points_balance': 330,
              'completed_sessions': 6,
              'tier': 'gold',
              'next_tier': 'platinum',
              'sessions_to_next_tier': 2,
              'tier_valid_until': '2027-01-10',
              'catalog': const [],
              'owned_vouchers': const [],
            };
          }
          if (fnName == 'get_reward_point_history') {
            return [
              {
                'id': 'ev-3',
                'event_type': 'voucher_redeemed',
                'reference_key': 'redeem:uv-vip',
                'points_delta': -120,
                'description': 'Redeemed KDTVIP_DISC25',
                'created_at': '2026-11-25T19:44:45Z',
              },
              {
                'id': 'ev-2',
                'event_type': 'session_completed',
                'reference_key': 'appt:304d8281',
                'points_delta': 50,
                'description': 'Completed session EMR-1010-82716382',
                'created_at': '2026-11-25T17:44:40Z',
              },
              {
                'id': 'ev-1',
                'event_type': 'welcome_bonus',
                'reference_key': 'welcome',
                'points_delta': 150,
                'description': 'Welcome Loyalty Bonus',
                'created_at': '2026-11-25T17:44:40Z',
              },
            ];
          }
          return null;
        },
      );

      await tester.pumpWidget(
        AppLanguageScope(
          notifier: appLanguageNotifier,
          child: MaterialApp(
            home: Scaffold(body: RewardBody(rewardService: fakeService)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Riwayat Poin'), findsOneWidget);
      await tester.tap(find.text('Riwayat Poin'));
      await tester.pumpAndSettle();

      expect(find.byType(PointHistoryScreen), findsOneWidget);
      expect(find.text('Total Poin Saat Ini'), findsOneWidget);
      expect(find.text('330 points'), findsOneWidget);
      expect(find.text('+200'), findsOneWidget);
      expect(find.text('-120'), findsNWidgets(2));

      expect(find.text('Penukaran Voucher'), findsOneWidget);
      expect(find.textContaining('KDTVIP_DISC25'), findsOneWidget);
      expect(find.text('Sesi Terapi Selesai'), findsOneWidget);
      expect(find.textContaining('EMR-1010-82716382'), findsOneWidget);
      expect(find.text('Bonus Selamat Datang'), findsOneWidget);

      // Filter Poin Masuk -> hides voucher redemption
      await tester.tap(find.text('Poin Masuk').last);
      await tester.pumpAndSettle();
      expect(find.text('Penukaran Voucher'), findsNothing);
      expect(find.text('Sesi Terapi Selesai'), findsOneWidget);
      expect(find.text('Bonus Selamat Datang'), findsOneWidget);

      // Filter Terpakai -> shows only voucher redemption
      await tester.tap(find.text('Terpakai').last);
      await tester.pumpAndSettle();
      expect(find.text('Penukaran Voucher'), findsOneWidget);
      expect(find.text('Sesi Terapi Selesai'), findsNothing);
    },
  );
}
