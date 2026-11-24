import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

enum AppNetworkStatus {
  online,
  noInternet,
  serverDown,
}

class NetworkStatusService {
  static const int serverFailureThreshold = 2;
  static const int _maxProbeAttemptsPerCheck = 2;

  static final Connectivity _connectivity = Connectivity();

  static final Dio _supabaseDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
      sendTimeout: const Duration(seconds: 8),
      validateStatus: (status) => status != null,
    ),
  );

  static final Dio _publicProbeDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      sendTimeout: const Duration(seconds: 5),
      validateStatus: (status) => status != null,
    ),
  );

  static final ValueNotifier<AppNetworkStatus> statusNotifier =
      ValueNotifier<AppNetworkStatus>(AppNetworkStatus.online);

  static int _consecutiveServerFailures = 0;
  static Future<AppNetworkStatus>? _inFlightCheck;
  static DateTime? _lastVerifyRequestAt;

  @visibleForTesting
  static Duration retryDelay = const Duration(milliseconds: 750);

  @visibleForTesting
  static Duration connectivityConfirmDelay = const Duration(milliseconds: 400);

  @visibleForTesting
  static Future<List<ConnectivityResult>> Function()?
      connectivityCheckerOverride;

  @visibleForTesting
  static Stream<List<ConnectivityResult>>? onConnectivityChangedOverride;

  @visibleForTesting
  static Future<int?> Function(String url, Map<String, String> headers)?
      httpGetStatusOverride;

  @visibleForTesting
  static Future<bool> Function()? publicInternetProbeOverride;

  @visibleForTesting
  static String? supabaseUrlOverride;

  @visibleForTesting
  static String? supabaseAnonKeyOverride;

  static Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      onConnectivityChangedOverride ?? _connectivity.onConnectivityChanged;

  /// True ketika sudah ada 1 indikasi kegagalan ke server namun belum melewati
  /// ambang batas konfirmasi untuk menampilkan layar maintenance.
  static bool get hasPendingServerSuspect =>
      _consecutiveServerFailures > 0 &&
      statusNotifier.value != AppNetworkStatus.serverDown;

  @visibleForTesting
  static void resetForTest() {
    _consecutiveServerFailures = 0;
    _inFlightCheck = null;
    _lastVerifyRequestAt = null;
    statusNotifier.value = AppNetworkStatus.online;
    retryDelay = const Duration(milliseconds: 750);
    connectivityConfirmDelay = const Duration(milliseconds: 400);
    connectivityCheckerOverride = null;
    onConnectivityChangedOverride = null;
    httpGetStatusOverride = null;
    publicInternetProbeOverride = null;
    supabaseUrlOverride = null;
    supabaseAnonKeyOverride = null;
  }

  /// Verifikasi kesehatan server terlebih dahulu saat ada indikasi error 5xx
  /// agar gangguan pada satu request atau timeout sesaat tidak langsung mengunci
  /// UI ke layar maintenance ketika Supabase sebenarnya normal.
  static Future<void> verifyHealthOnError() async {
    final now = DateTime.now();
    if (_lastVerifyRequestAt != null &&
        now.difference(_lastVerifyRequestAt!) < const Duration(seconds: 3)) {
      return;
    }
    _lastVerifyRequestAt = now;
    await checkStatus();
  }

  /// Wrapper kompatibilitas: lakukan verifikasi kesehatan server sebelum
  /// mengubah status ke server down.
  static void reportServerDown() {
    verifyHealthOnError().ignore();
  }

  static void _setStatus(AppNetworkStatus next) {
    if (statusNotifier.value != next) {
      statusNotifier.value = next;
    }
  }

  static String _readSupabaseUrl() {
    if (supabaseUrlOverride != null) return supabaseUrlOverride!.trim();
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['SUPABASE_URL'] ?? '').trim();
  }

  static String _readSupabaseAnonKey() {
    if (supabaseAnonKeyOverride != null) return supabaseAnonKeyOverride!.trim();
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['SUPABASE_ANON_KEY'] ?? '').trim();
  }

  static Future<bool> _isConnectivityNone() async {
    try {
      final connectionTypes = await (connectivityCheckerOverride != null
          ? connectivityCheckerOverride!()
          : _connectivity.checkConnectivity());
      return connectionTypes.isNotEmpty &&
          connectionTypes.every((type) => type == ConnectivityResult.none);
    } catch (_) {
      // Abaikan jika plugin platform connectivity bermasalah, lanjutkan probe HTTP.
      return false;
    }
  }

  /// Cek koneksi internet publik menggunakan endpoint berbasis DNS saja
  /// (tanpa fallback IP mentah seperti 1.1.1.1) supaya gangguan DNS lokal
  /// tidak salah didiagnosis sebagai Server Down.
  static Future<bool> _probePublicInternet() async {
    if (publicInternetProbeOverride != null) {
      return publicInternetProbeOverride!();
    }

    const endpoints = [
      'https://clients3.google.com/generate_204',
      'https://connectivitycheck.gstatic.com/generate_204',
    ];

    for (final url in endpoints) {
      try {
        final statusCode = httpGetStatusOverride != null
            ? await httpGetStatusOverride!(url, const {})
            : (await _publicProbeDio.get<dynamic>(
                url,
                options: Options(
                  responseType: ResponseType.plain,
                  validateStatus: (status) => status == 204 || status == 200,
                ),
              ))
                .statusCode;

        if (statusCode == 204 || statusCode == 200) {
          return true;
        }
      } catch (_) {
        // Lanjut ke endpoint publik berikutnya.
      }
    }
    return false;
  }

  static Future<bool> _probeSupabaseOnce(String baseUrl, String anonKey) async {
    final url = '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/auth/v1/health';
    final headers = <String, String>{
      if (anonKey.isNotEmpty) 'apikey': anonKey,
      if (anonKey.isNotEmpty) 'Authorization': 'Bearer $anonKey',
    };

    try {
      final statusCode = httpGetStatusOverride != null
          ? await httpGetStatusOverride!(url, headers)
          : (await _supabaseDio.get<dynamic>(
              url,
              options: Options(headers: headers),
            ))
              .statusCode;

      return statusCode != null && statusCode < 500;
    } catch (_) {
      return false;
    }
  }

  /// Memeriksa status kesehatan jaringan dan server secara komprehensif
  /// dengan retry otomatis dan ambang batas kegagalan beruntun untuk mencegah false positive.
  static Future<AppNetworkStatus> checkStatus({bool forceFresh = false}) async {
    if (_inFlightCheck != null) {
      if (!forceFresh) return _inFlightCheck!;
      try {
        await _inFlightCheck;
      } catch (_) {}
    }

    final future = _performCheck();
    _inFlightCheck = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightCheck, future)) {
        _inFlightCheck = null;
      }
    }
  }

  static Future<AppNetworkStatus> _performCheck() async {
    if (await _isConnectivityNone()) {
      final shouldConfirm = statusNotifier.value == AppNetworkStatus.online &&
          connectivityConfirmDelay > Duration.zero;
      var stillOffline = true;
      if (shouldConfirm) {
        await Future<void>.delayed(connectivityConfirmDelay);
        stillOffline = await _isConnectivityNone();
      }
      if (stillOffline) {
        _consecutiveServerFailures = 0;
        _setStatus(AppNetworkStatus.noInternet);
        return AppNetworkStatus.noInternet;
      }
    }

    final baseUrl = _readSupabaseUrl();
    if (baseUrl.isEmpty) {
      _consecutiveServerFailures = 0;
      _setStatus(AppNetworkStatus.online);
      return AppNetworkStatus.online;
    }

    final anonKey = _readSupabaseAnonKey();
    var supabaseHealthy = false;
    for (var attempt = 0; attempt < _maxProbeAttemptsPerCheck; attempt++) {
      if (attempt > 0 && retryDelay > Duration.zero) {
        await Future<void>.delayed(retryDelay);
      }
      if (await _probeSupabaseOnce(baseUrl, anonKey)) {
        supabaseHealthy = true;
        break;
      }
    }

    if (supabaseHealthy) {
      _consecutiveServerFailures = 0;
      _setStatus(AppNetworkStatus.online);
      return AppNetworkStatus.online;
    }

    final hasPublicInternet = await _probePublicInternet();
    if (!hasPublicInternet) {
      _consecutiveServerFailures = 0;
      _setStatus(AppNetworkStatus.noInternet);
      return AppNetworkStatus.noInternet;
    }

    _consecutiveServerFailures++;
    final alreadyServerDown =
        statusNotifier.value == AppNetworkStatus.serverDown;
    if (alreadyServerDown ||
        _consecutiveServerFailures >= serverFailureThreshold) {
      _setStatus(AppNetworkStatus.serverDown);
      return AppNetworkStatus.serverDown;
    }

    // Kegagalan tunggal bisa berupa timeout/jitter sementara: biarkan tetap online
    // dan konfirmasi di pengecekan berikutnya sebelum memblokir layar user.
    return AppNetworkStatus.online;
  }

  /// Backward-compatible wrapper
  static Future<bool> hasInternet() async {
    final status = await checkStatus();
    return status == AppNetworkStatus.online;
  }
}
