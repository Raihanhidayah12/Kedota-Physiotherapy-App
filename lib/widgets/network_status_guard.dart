import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import '../screens/errors/no_internet_screen.dart';
import '../screens/errors/server_down_screen.dart';
import '../services/network_status_service.dart';

class NetworkStatusGuard extends StatefulWidget {
  const NetworkStatusGuard({super.key, required this.child});

  final Widget child;

  @override
  State<NetworkStatusGuard> createState() => _NetworkStatusGuardState();
}

class _NetworkStatusGuardState extends State<NetworkStatusGuard>
    with WidgetsBindingObserver {
  static const Duration _onlinePollInterval = Duration(seconds: 30);
  static const Duration _suspectConfirmInterval = Duration(seconds: 3);
  static const Duration _recoveryPollInterval = Duration(seconds: 6);
  static const Duration _connectivityDebounceDelay = Duration(
    milliseconds: 700,
  );

  Timer? _timer;
  Timer? _connectivityDebounce;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  AppNetworkStatus _status = AppNetworkStatus.online;
  Future<bool>? _inFlightCheck;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _status = NetworkStatusService.statusNotifier.value;
    NetworkStatusService.statusNotifier.addListener(_onNotifierChanged);

    _connectivitySubscription = NetworkStatusService.onConnectivityChanged
        .listen(
          (_) => _scheduleConnectivityRecheck(),
          onError: (_) => _scheduleConnectivityRecheck(),
        );

    _checkStatus();
  }

  void _onNotifierChanged() {
    final newStatus = NetworkStatusService.statusNotifier.value;
    if (mounted && newStatus != _status) {
      setState(() => _status = newStatus);
    }
    _scheduleNextCheck();
  }

  void _scheduleConnectivityRecheck() {
    if (_disposed) return;
    _connectivityDebounce?.cancel();
    _connectivityDebounce = Timer(_connectivityDebounceDelay, () {
      if (!_disposed && mounted) {
        _checkStatus();
      }
    });
  }

  void _scheduleNextCheck() {
    if (_disposed || !mounted) return;
    _timer?.cancel();
    final Duration delay;
    if (_status != AppNetworkStatus.online) {
      delay = _recoveryPollInterval;
    } else if (NetworkStatusService.hasPendingServerSuspect) {
      delay = _suspectConfirmInterval;
    } else {
      delay = _onlinePollInterval;
    }
    _timer = Timer(delay, () {
      if (!_disposed && mounted) {
        _checkStatus();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkStatus();
  }

  Future<bool> _checkStatus({bool forceFresh = false}) async {
    final existing = _inFlightCheck;
    if (existing != null) {
      if (!forceFresh) return existing;
      try {
        await existing;
      } catch (_) {}
    }

    final future = _runCheck(forceFresh: forceFresh);
    _inFlightCheck = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightCheck, future)) {
        _inFlightCheck = null;
      }
    }
  }

  Future<bool> _runCheck({required bool forceFresh}) async {
    try {
      final currentStatus = await NetworkStatusService.checkStatus(
        forceFresh: forceFresh,
      );
      if (mounted && currentStatus != _status) {
        setState(() => _status = currentStatus);
      }
      return currentStatus == AppNetworkStatus.online;
    } finally {
      _scheduleNextCheck();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _connectivityDebounce?.cancel();
    _connectivitySubscription?.cancel();
    NetworkStatusService.statusNotifier.removeListener(_onNotifierChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_status == AppNetworkStatus.noInternet)
          Positioned.fill(
            child: NoInternetScreen(
              onRetry: () => _checkStatus(forceFresh: true),
            ),
          )
        else if (_status == AppNetworkStatus.serverDown)
          Positioned.fill(
            child: ServerDownScreen(
              onRetry: () => _checkStatus(forceFresh: true),
            ),
          ),
      ],
    );
  }
}
