import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/screens/home/settings_screen.dart';
import 'package:kedotaapp/screens/home/support_info_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://dummy.supabase.co',
      publishableKey: 'dummy-anon-key',
    );
  });

  Widget wrap(Widget child, {AppLanguage lang = AppLanguage.id}) {
    appLanguageNotifier.value = lang;
    return AppLanguageScope(
      notifier: appLanguageNotifier,
      child: MaterialApp(
        routes: {
          '/': (_) => const Scaffold(body: Text('RootRoute')),
          '/settings': (_) => Scaffold(body: child),
        },
        initialRoute: '/settings',
      ),
    );
  }

  group('SettingsBody account deletion', () {
    testWidgets('confirms and clears local session on account deletion', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'user_phone': '+6281234567890',
        'app_locked': true,
        'biometric_pin_enabled_+6281234567890': true,
      });

      var deleted = false;
      await tester.pumpWidget(
        wrap(
          SettingsBody(
            onDeleteAccount: () async {
              deleted = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final deleteItem = find.text('Hapus Akun');
      expect(deleteItem, findsOneWidget);

      await tester.ensureVisible(deleteItem);
      await tester.tap(deleteItem);
      await tester.pumpAndSettle();

      expect(find.text('Hapus Akun Permanen?'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Hapus Akun'));
      await tester.pumpAndSettle();

      expect(deleted, isTrue);
      expect(find.text('RootRoute'), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_phone'), isNull);
      expect(prefs.getBool('app_locked'), isFalse);
      expect(
        prefs.getBool('biometric_pin_enabled_+6281234567890'),
        isNull,
      );
    });

    testWidgets('stays on settings and shows error if deletion fails', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'user_phone': '+6281234567890',
      });

      await tester.pumpWidget(
        wrap(
          SettingsBody(
            onDeleteAccount: () async {
              throw Exception('backend unavailable');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final deleteItem = find.text('Hapus Akun');
      await tester.ensureVisible(deleteItem);
      await tester.tap(deleteItem);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Hapus Akun'));
      await tester.pumpAndSettle();

      expect(find.text('RootRoute'), findsNothing);
      expect(
        find.text('Gagal menghapus akun saat ini. Silakan coba lagi nanti.'),
        findsOneWidget,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_phone'), '+6281234567890');
    });
  });

  group('Legal documents completeness', () {
    testWidgets('Privacy and Terms contain no draft placeholders in ID or EN', (
      tester,
    ) async {
      for (final lang in [AppLanguage.id, AppLanguage.en]) {
        appLanguageNotifier.value = lang;
        await tester.pumpWidget(
          AppLanguageScope(
            notifier: appLanguageNotifier,
            child: const MaterialApp(home: TermsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final termsContext = tester.element(find.byType(TermsScreen));
        final termsIntro = t(termsContext, 'termsIntro');
        expect(termsIntro, isNot(contains('[')));
        expect(termsIntro, contains('Kedota Physiotherapy'));

        await tester.pumpWidget(
          AppLanguageScope(
            notifier: appLanguageNotifier,
            child: const MaterialApp(home: PrivacyScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final privacyContext = tester.element(find.byType(PrivacyScreen));
        final privacy6 = t(privacyContext, 'privacyBody6');
        final privacy7 = t(privacyContext, 'privacyBody7');
        expect(privacy6, isNot(contains('[')));
        expect(privacy6, contains('info@kedota.com'));
        expect(privacy7.toLowerCase(), isNot(contains('working draft')));
        expect(privacy7.toLowerCase(), isNot(contains('draf kerja')));
        expect(find.textContaining('03/12/2026'), findsOneWidget);
      }
    });
  });
}
