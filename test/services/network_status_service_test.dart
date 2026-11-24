import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/screens/errors/no_internet_screen.dart';
import 'package:kedotaapp/screens/errors/server_down_screen.dart';
import 'package:kedotaapp/services/client_error_log_service.dart';
import 'package:kedotaapp/services/network_status_service.dart';
import 'package:kedotaapp/widgets/network_status_guard.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    NetworkStatusService.resetForTest();
    NetworkStatusService.retryDelay = Duration.zero;
    NetworkStatusService.connectivityConfirmDelay = Duration.zero;
    NetworkStatusService.supabaseUrlOverride = 'https://example.supabase.co';
    NetworkStatusService.supabaseAnonKeyOverride = 'test-anon-key';
    NetworkStatusService.connectivityCheckerOverride =
        () async => [ConnectivityResult.wifi];
  });

  tearDown(() {
    NetworkStatusService.resetForTest();
  });

  group('NetworkStatusService', () {
    test('stays online when transient Supabase glitch recovers on retry', () async {
      var supabaseCalls = 0;
      NetworkStatusService.httpGetStatusOverride = (url, headers) async {
        if (url.contains('/auth/v1/health')) {
          supabaseCalls++;
          return supabaseCalls == 1 ? 502 : 200;
        }
        return 204;
      };

      final status = await NetworkStatusService.checkStatus();

      expect(status, AppNetworkStatus.online);
      expect(NetworkStatusService.statusNotifier.value, AppNetworkStatus.online);
      expect(NetworkStatusService.hasPendingServerSuspect, isFalse);
      expect(supabaseCalls, 2);
    });

    test(
      'does not show serverDown on a single failed check round; requires confirmation',
      () async {
        var supabaseStatus = 503;
        NetworkStatusService.httpGetStatusOverride = (url, headers) async {
          if (url.contains('/auth/v1/health')) return supabaseStatus;
          return 204;
        };

        // Round 1 fails (both attempts return 503, public internet returns 204),
        // should stay online with pending suspect flag.
        final first = await NetworkStatusService.checkStatus();
        expect(first, AppNetworkStatus.online);
        expect(
          NetworkStatusService.statusNotifier.value,
          AppNetworkStatus.online,
        );
        expect(NetworkStatusService.hasPendingServerSuspect, isTrue);

        // If Round 2 recovers, pending suspect clears and never showed maintenance.
        supabaseStatus = 200;
        final recovered = await NetworkStatusService.checkStatus();
        expect(recovered, AppNetworkStatus.online);
        expect(NetworkStatusService.hasPendingServerSuspect, isFalse);
      },
    );

    test(
      'transitions to serverDown after 2 consecutive failed check rounds and recovers on 200',
      () async {
        var supabaseStatus = 503;
        NetworkStatusService.httpGetStatusOverride = (url, headers) async {
          if (url.contains('/auth/v1/health')) return supabaseStatus;
          return 204;
        };

        expect(await NetworkStatusService.checkStatus(), AppNetworkStatus.online);
        expect(
          await NetworkStatusService.checkStatus(),
          AppNetworkStatus.serverDown,
        );
        expect(
          NetworkStatusService.statusNotifier.value,
          AppNetworkStatus.serverDown,
        );

        supabaseStatus = 200;
        expect(
          await NetworkStatusService.checkStatus(forceFresh: true),
          AppNetworkStatus.online,
        );
        expect(
          NetworkStatusService.statusNotifier.value,
          AppNetworkStatus.online,
        );
      },
    );

    test(
      'classifies as noInternet when both Supabase and public DNS probes fail',
      () async {
        NetworkStatusService.httpGetStatusOverride = (url, headers) async {
          throw Exception('Failed host lookup');
        };

        final status = await NetworkStatusService.checkStatus();
        expect(status, AppNetworkStatus.noInternet);
        expect(
          NetworkStatusService.statusNotifier.value,
          AppNetworkStatus.noInternet,
        );
        expect(NetworkStatusService.hasPendingServerSuspect, isFalse);
      },
    );

    test(
      'ignores transient ConnectivityResult.none during network handoff',
      () async {
        var calls = 0;
        NetworkStatusService.connectivityConfirmDelay = const Duration(
          milliseconds: 10,
        );
        NetworkStatusService.connectivityCheckerOverride = () async {
          calls++;
          return calls == 1
              ? [ConnectivityResult.none]
              : [ConnectivityResult.mobile];
        };
        NetworkStatusService.httpGetStatusOverride = (url, headers) async => 200;

        final status = await NetworkStatusService.checkStatus();
        expect(status, AppNetworkStatus.online);
        expect(calls, 2);
      },
    );

    test(
      'verifyHealthOnError / reportServerDown does not mark serverDown if health endpoint is 200',
      () async {
        NetworkStatusService.httpGetStatusOverride = (url, headers) async => 200;

        NetworkStatusService.reportServerDown();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(
          NetworkStatusService.statusNotifier.value,
          AppNetworkStatus.online,
        );
      },
    );
  });

  group('ClientErrorLogService', () {
    const logService = ClientErrorLogService();

    test('extractHttpStatus ignores layout/UI/arbitrary numbers 500-599', () {
      expect(
        ClientErrorLogService.extractHttpStatus(
          'A RenderFlex overflowed by 512 pixels on the right.',
        ),
        isNull,
      );
      expect(
        ClientErrorLogService.extractHttpStatus(
          'Failed assertion: line 504 pos 12: isTrue',
        ),
        isNull,
      );
      expect(
        ClientErrorLogService.extractHttpStatus(
          'Invalid value: Only valid value is 0: 505',
        ),
        isNull,
      );
      expect(
        ClientErrorLogService.extractHttpStatus(
          'Appointment status cancelled after 500ms',
        ),
        isNull,
      );
    });

    test('extractHttpStatus detects explicit HTTP 5xx status strings', () {
      expect(
        ClientErrorLogService.extractHttpStatus('HTTP/1.1 502 Bad Gateway'),
        502,
      );
      expect(
        ClientErrorLogService.extractHttpStatus(
          'FunctionException(status: 500, details: internal)',
        ),
        500,
      );
      expect(
        ClientErrorLogService.extractHttpStatus(
          'StorageException(message: err, statusCode: 503)',
        ),
        503,
      );
      expect(
        ClientErrorLogService.extractHttpStatus(
          'Exception: Invalid status code of 504',
        ),
        504,
      );
      expect(
        ClientErrorLogService.extractHttpStatus('{"status_code": 502}'),
        502,
      );
    });

    test(
      'logIfUnknownServerError does not trigger maintenance on RenderFlex overflow',
      () {
        final logged = logService.logIfUnknownServerError(
          FlutterError('A RenderFlex overflowed by 512 pixels on the bottom.'),
          method: 'UNKNOWN',
          path: 'FlutterError.onError',
        );

        expect(logged, isFalse);
        expect(
          NetworkStatusService.statusNotifier.value,
          AppNetworkStatus.online,
        );
      },
    );

    test(
      'logIfPostgrestServerError ignores 5-char Postgres SQLSTATE like 53000',
      () {
        final logged = logService.logIfPostgrestServerError(
          const PostgrestException(
            message: 'insufficient resources',
            code: '53000',
          ),
          method: 'GET',
          path: '/rest/v1/appointments',
        );

        expect(logged, isFalse);
      },
    );
  });

  group('NetworkStatusGuard widget', () {
    testWidgets(
      'shows ServerDownScreen only when confirmed down and recovers on retry',
      (tester) async {
        SharedPreferences.setMockInitialValues({'app_language': 'en'});
        await loadSavedLanguage();

        var supabaseStatus = 200;
        NetworkStatusService.httpGetStatusOverride = (url, headers) async {
          if (url.contains('/auth/v1/health')) return supabaseStatus;
          return 204;
        };

        final connectivityController =
            StreamController<List<ConnectivityResult>>.broadcast();
        NetworkStatusService.onConnectivityChangedOverride =
            connectivityController.stream;

        await tester.pumpWidget(
          AppLanguageScope(
            notifier: appLanguageNotifier,
            child: const MaterialApp(
              home: NetworkStatusGuard(
                child: Scaffold(body: Center(child: Text('App Home'))),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('App Home'), findsOneWidget);
        expect(find.byType(ServerDownScreen), findsNothing);
        expect(find.byType(NoInternetScreen), findsNothing);

        // Simulate sustained server outage across 2 check rounds.
        supabaseStatus = 503;
        await NetworkStatusService.checkStatus();
        await tester.pump();
        // Still online after 1st failure round!
        expect(find.byType(ServerDownScreen), findsNothing);

        await NetworkStatusService.checkStatus();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ServerDownScreen), findsOneWidget);

        // Recover server and tap Try Reconnecting.
        supabaseStatus = 200;
        await tester.ensureVisible(find.text('Try Reconnecting'));
        await tester.tap(find.text('Try Reconnecting'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();

        expect(find.byType(ServerDownScreen), findsNothing);
        expect(find.text('App Home'), findsOneWidget);

        // Clean up widget tree & controller before timers/test ends.
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await connectivityController.close();
      },
    );
  });
}
