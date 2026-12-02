import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/phone_validator.dart';
import '../utils/rest_crypto_interceptor.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'supabase_api_client.dart';
import 'client_error_log_service.dart';
import '../utils/booking_code.dart';

String get _supabasePublishableKey {
  final envKey = dotenv.isInitialized ? dotenv.env['SUPABASE_ANON_KEY'] : null;
  if (envKey != null && envKey.trim().isNotEmpty) {
    return envKey.trim();
  }
  return const String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_UgW9oHNC_Fzc7fUEFyecoQ_DUUqM25k',
  );
}

class SupabaseAuthService {
  SupabaseAuthService({
    @visibleForTesting this._client,
    Dio? updatePinDio,
    @visibleForTesting this._rpcOverride,
  }) : _updatePinDio = updatePinDio == null
           ? null
           : createRestCryptoDio(dio: updatePinDio);

  SupabaseClient? _client;
  Dio? _updatePinDio;
  final Future<dynamic> Function(String fnName, {Map<String, dynamic>? params})?
  _rpcOverride;

  Dio get _encryptedUpdatePinDio => _updatePinDio ??= createRestCryptoDio();

  User? get _currentUserOrNull =>
      (_rpcOverride != null && _client == null) ? null : client.auth.currentUser;

  String get _sessionOrPublishableToken =>
      (_rpcOverride != null && _client == null)
          ? _supabasePublishableKey
          : (client.auth.currentSession?.accessToken ?? _supabasePublishableKey);

  Future<dynamic> _callRpc(String fnName, {Map<String, dynamic>? params}) {
    if (_rpcOverride != null) {
      return _rpcOverride(fnName, params: params);
    }
    return client.rpc(fnName, params: params);
  }

  SupabaseClient get client {
    if (_client != null) {
      return _client!;
    }

    try {
      return _client = Supabase.instance.client;
    } catch (_) {
      throw Exception('Supabase is not initialized.');
    }
  }

  Future<void> expireOverdueAppointments() async {
    if (client.auth.currentUser == null) return;
    try {
      await client.rpc('expire_overdue_appointments');
    } catch (error) {
      debugPrint('Expire overdue appointments failed: $error');
      _errorLog.logIfUnknownServerError(
        error,
        method: 'POST',
        path: '/rest/v1/rpc/expire_overdue_appointments',
      );
    }
    await backfillEmrBookingCodes();
  }

  Future<void> persistEmrBookingCode({
    required String appointmentId,
    String? storedCode,
  }) async {
    if (appointmentId.isEmpty || !isLegacyKdtBookingCode(storedCode)) return;
    try {
      await client
          .from('appointments')
          .update({'booking_code': appointmentBookingCode(appointmentId)})
          .eq('id', appointmentId);
    } catch (error) {
      debugPrint('Persist EMR booking code failed: $error');
    }
  }

  Future<void> backfillEmrBookingCodes() async {
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      final rows = await client
          .from('appointments')
          .select('id, booking_code')
          .eq('booker_id', user.id);
      for (final raw in rows as List) {
        final row = raw as Map<String, dynamic>;
        await persistEmrBookingCode(
          appointmentId: row['id']?.toString() ?? '',
          storedCode: row['booking_code']?.toString(),
        );
      }
    } catch (error) {
      debugPrint('Backfill EMR booking codes failed: $error');
    }
  }

  // ---------------------------------------------------------------------------
  // 5xx logging helpers for Supabase client calls (auth, postgrest, storage).
  // These are fire-and-forget — they never throw or block callers.
  // ---------------------------------------------------------------------------

  // Lazily-constructed log service — const so no allocation cost.
  static const _errorLog = ClientErrorLogService();

  void _logSupabaseError(
    Object error, {
    required String method,
    required String path,
  }) {
    if (error is AuthException) {
      _errorLog.logIfAuthServerError(
        error,
        operation: path,
      );
    } else if (error is PostgrestException) {
      _errorLog.logIfPostgrestServerError(
        error,
        method: method,
        path: path,
      );
    } else {
      _errorLog.logIfUnknownServerError(
        error,
        method: method,
        path: path,
      );
    }
  }

  SupabaseApiClient get apiClient {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) {
          final statusCode = error.response?.statusCode;
          if (statusCode != null && statusCode >= 500 && statusCode <= 599) {
            debugPrint(
              'Client received server error: $statusCode ${error.requestOptions.method} ${error.requestOptions.path}',
            );
            unawaited(
              const ClientErrorLogService().sendServerError(
                method: error.requestOptions.method,
                path: error.requestOptions.path,
                statusCode: statusCode,
                message: error.message,
              ),
            );
          }
          handler.next(error);
        },
      ),
    );
    dio.interceptors.add(RestCryptoInterceptor());
    dio.options.headers['apikey'] = _supabasePublishableKey;
    dio.options.headers['Content-Type'] = 'application/json';
    return SupabaseApiClient(dio, baseUrl: '$_supabaseUrl/rest/v1');
  }

  String get _supabaseUrl {
    final envUrl = dotenv.isInitialized ? dotenv.env['SUPABASE_URL'] : null;
    final raw = (envUrl != null && envUrl.trim().isNotEmpty)
        ? envUrl
        : const String.fromEnvironment(
            'SUPABASE_URL',
            defaultValue: 'https://wwmctqhbqpsbkyxkeaqv.supabase.co',
          );
    return raw.trim().replaceFirst(RegExp(r'/+$'), '');
  }

  String buildEmailFromPhone(String phone) {
    final normalized = phone.replaceAll(RegExp(r'\D'), '');
    return '$normalized@kedota.local';
  }

  /// Format DateTime ke "YYYY-MM-DD" tanpa konversi timezone
  /// Menggunakan year/month/day langsung dari local DateTime untuk menghindari
  /// masalah timezone saat menyimpan ke database
  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String resolveAuthEmail(String phone, {String? suppliedEmail}) {
    final trimmedEmail = suppliedEmail?.trim() ?? '';
    if (trimmedEmail.isNotEmpty &&
        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmedEmail)) {
      return trimmedEmail;
    }
    return buildEmailFromPhone(phone);
  }

  String hashPin(String pin) {
    final bytes = utf8.encode(pin);
    final digest = crypto.sha256.convert(bytes);
    return digest.toString();
  }

  String hashPinLegacy(String pin) {
    final bytes = utf8.encode(pin);
    var hash = 0x811c9dc5;
    for (final byte in bytes) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  String _formatSupabaseError(Object error) {
    if (error is AuthException) {
      // Handle specific auth errors
      if (error.message.contains('User already registered')) {
        return 'Email atau nomor telepon sudah terdaftar. Silakan login.';
      }
      if (error.message.contains('Invalid email')) {
        return 'Format email tidak valid. Silakan gunakan email yang valid.';
      }
      if (error.message.contains('Email rate limit exceeded') ||
          error.message.contains('rate limit')) {
        return 'Terlalu banyak percobaan. Silakan tunggu beberapa menit dan coba lagi.';
      }
      if (error.message.contains('already been registered') ||
          error.message.contains('already registered')) {
        return 'Akun dengan email ini sudah terdaftar. Silakan login atau gunakan email lain.';
      }
      return error.message;
    }

    final message = error.toString();
    if (message.contains('Database error saving new user')) {
      return 'Gagal membuat akun. Silakan coba lagi atau hubungi support.';
    }
    if (message.contains('Email address') && message.contains('is invalid')) {
      return 'Format email tidak valid. Silakan gunakan email yang benar.';
    }
    if (message.contains('rate limit')) {
      return 'Terlalu banyak percobaan. Silakan tunggu beberapa menit dan coba lagi.';
    }

    return message;
  }

  Future<String> _resolveAccessToken({String? email, String? password}) async {
    final session = client.auth.currentSession;
    if (session?.accessToken != null && session!.accessToken.isNotEmpty) {
      return session.accessToken;
    }

    if (email != null && password != null) {
      final signInResponse = await client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      return signInResponse.session?.accessToken ?? '';
    }

    return '';
  }

  Future<void> _persistProfile({
    required String userId,
    required Map<String, dynamic> profileData,
    bool isUpdate = false,
    String? email,
    String? password,
  }) async {
    final accessToken = await _resolveAccessToken(
      email: email,
      password: password,
    );

    try {
      if (isUpdate) {
        await apiClient.updateProfile(
          id: 'eq.$userId',
          apiKey: _supabasePublishableKey,
          authorization: accessToken.isNotEmpty
              ? 'Bearer $accessToken'
              : 'Bearer $_supabasePublishableKey',
          body: profileData,
        );
      } else {
        await apiClient.createProfile(
          apiKey: _supabasePublishableKey,
          authorization: accessToken.isNotEmpty
              ? 'Bearer $accessToken'
              : 'Bearer $_supabasePublishableKey',
          body: profileData,
        );
      }
    } on DioException catch (error, stackTrace) {
      debugPrint('Retrofit profile request failed: $error');
      debugPrint(stackTrace.toString());
      throw Exception('Unable to sync profile to Supabase.');
    } catch (error, stackTrace) {
      debugPrint('Unexpected profile request error: $error');
      debugPrint(stackTrace.toString());
      throw Exception('Unable to sync profile to Supabase.');
    }
  }

  Future<AuthResult> signUpWithPhone({
    required String phone,
    required String pin,
    required String fullName,
    required String email,
    required DateTime birthDate,
    required String gender,
  }) async {
    final normalizedPhone = PhoneValidator.normalizePhoneNumber(phone);
    final authEmail = resolveAuthEmail(phone, suppliedEmail: email);

    try {
      final response = await client.auth.signUp(
        email: authEmail,
        password: pin,
        data: {
          'phone': normalizedPhone,
          'full_name': fullName,
          'signup_method': 'phone',
        },
      );

      final user = response.user;
      if (user == null) {
        throw Exception('Unable to create Supabase account.');
      }

      await _persistProfile(
        userId: user.id,
        email: authEmail,
        password: pin,
        profileData: {
          'id': user.id,
          'phone': normalizedPhone,
          'full_name': fullName,
          'email': email.isNotEmpty ? email : authEmail,
          'auth_email': authEmail,
          'birth_date': _formatDate(birthDate),
          'gender': gender,
          'signup_method': 'phone',
          'pin_hash': hashPin(pin),
          'is_profile_complete': true,
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      );

      return AuthResult(userId: user.id, email: authEmail, supabaseUser: user);
    } catch (error, stackTrace) {
      debugPrint('Supabase signUp failed: $error');
      _logSupabaseError(error, method: 'POST', path: '/auth/v1/signup');
      debugPrint(stackTrace.toString());
      throw Exception(_formatSupabaseError(error));
    }
  }

  Future<AuthResult> signInWithPhone({
    required String phone,
    required String pin,
  }) async {
    try {
      final normalizedPhone = PhoneValidator.normalizePhoneNumber(phone);
      debugPrint(
        'signInWithPhone: raw phone=$phone normalizedPhone=$normalizedPhone',
      );

      // Verify PIN server-side without reading profile PII pre-login.
      final rawResolve = await _callRpc(
        'resolve_login_auth_email',
        params: {
          'p_phone': phone,
          'p_pin_hash': hashPin(pin),
          'p_legacy_pin_hash': hashPinLegacy(pin),
        },
      );
      final resolved = rawResolve is Map
          ? Map<String, dynamic>.from(rawResolve)
          : const <String, dynamic>{};

      if (resolved['found'] != true) {
        throw Exception('phoneNotRegisteredOrIncomplete');
      }
      if (resolved['has_pin'] != true || resolved['matched'] != true) {
        throw Exception('Invalid PIN');
      }

      final rawEmails = (resolved['auth_emails'] as List?) ?? const [];
      final authEmailCandidates = <String>{
        for (final item in rawEmails)
          if (item != null && item.toString().trim().isNotEmpty)
            item.toString().trim(),
        buildEmailFromPhone(phone),
      }.toList();

      debugPrint(
        'signInWithPhone: normalizedPhone=$normalizedPhone authEmailCandidates=${authEmailCandidates.length}',
      );

      User? user;
      String? usedEmail;
      Object? lastSignInError;

      for (final candidate in authEmailCandidates) {
        try {
          final response = await client.auth.signInWithPassword(
            email: candidate,
            password: pin,
          );
          if (response.user != null) {
            user = response.user;
            usedEmail = candidate;
            break;
          }
        } catch (error) {
          lastSignInError = error;
        }
      }

      if (user == null) {
        throw Exception(lastSignInError?.toString() ?? 'Invalid phone or PIN.');
      }

      // Update last login timestamp
      await _persistProfile(
        userId: user.id,
        email: usedEmail ?? buildEmailFromPhone(phone),
        password: pin,
        isUpdate: true,
        profileData: {
          'last_login_at': DateTime.now().toUtc().toIso8601String(),
        },
      );

      return AuthResult(
        userId: user.id,
        email: usedEmail ?? buildEmailFromPhone(phone),
        supabaseUser: user,
      );
    } catch (error, stackTrace) {
      debugPrint('Supabase signIn failed: $error');
      _logSupabaseError(error, method: 'POST', path: '/auth/v1/token');
      debugPrint(stackTrace.toString());
      throw Exception(_formatSupabaseError(error));
    }
  }

  String get _googleIosClientId {
    final envKey = dotenv.isInitialized
        ? dotenv.env['GOOGLE_IOS_CLIENT_ID']
        : null;
    if (envKey != null && envKey.trim().isNotEmpty) {
      return envKey.trim();
    }
    return const String.fromEnvironment('GOOGLE_IOS_CLIENT_ID').trim();
  }

  Future<void> signInWithGoogle({String? redirectTo}) async {
    try {
      final isAndroid =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
      final iosClientId = isIos ? _googleIosClientId : '';

      // On iOS, google_sign_in requires an iOS OAuth client ID (GIDClientID in
      // Info.plist or clientId here); without it, skip straight to Supabase OAuth
      // so the native SDK does not throw an NSInvalidArgumentException.
      if (isAndroid || (isIos && iosClientId.isNotEmpty)) {
        try {
          const webClientId =
              '1070539718443-c8ukpkb6cde0h401nkc0j7v1g03err91.apps.googleusercontent.com';
          final googleSignIn = GoogleSignIn(
            clientId: isIos ? iosClientId : null,
            serverClientId: webClientId,
          );
          // Sign out dulu agar dialog pilih akun selalu muncul
          await googleSignIn.signOut();
          final googleUser = await googleSignIn.signIn();
          if (googleUser == null) {
            // User cancelled native picker
            return;
          }

          final googleAuth = await googleUser.authentication;
          final idToken = googleAuth.idToken;
          final accessToken = googleAuth.accessToken;

          if (idToken != null) {
            await client.auth.signInWithIdToken(
              provider: OAuthProvider.google,
              idToken: idToken,
              accessToken: accessToken,
            );
            return;
          }
        } catch (nativeError) {
          debugPrint(
            'Native Google Sign-In failed, falling back to OAuth Web: $nativeError',
          );
        }
      }

      // Web or fallback platform OAuth flow
      await client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectTo,
      );
    } catch (error, stackTrace) {
      debugPrint('Supabase Google signIn failed: $error');
      debugPrint(stackTrace.toString());
      throw Exception(_formatSupabaseError(error));
    }
  }

  Future<void> signInWithApple({String? redirectTo}) async {
    try {
      await client.auth.signInWithOAuth(
        OAuthProvider.apple,
        redirectTo: redirectTo,
      );
    } catch (error, stackTrace) {
      debugPrint('Supabase Apple signIn failed: $error');
      debugPrint(stackTrace.toString());
      throw Exception(_formatSupabaseError(error));
    }
  }

  Future<AuthResult> completeSocialProfile({
    required String phone,
    required String pin,
    required String fullName,
    required String email,
    required DateTime birthDate,
    required String gender,
    required String provider,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) {
        throw Exception('No active social session found.');
      }

      final normalizedPhone = phone.trim().isNotEmpty
          ? PhoneValidator.normalizePhoneNumber(phone)
          : null;

      // Attempt to update the user's password if allowed for this provider session
      try {
        await client.auth.updateUser(UserAttributes(password: pin));
      } catch (authErr) {
        debugPrint(
          'Notice: Auth password update optional for social session: $authErr',
        );
      }

      final metadata = user.userMetadata ?? <String, dynamic>{};
      final profilePhotoUrl = _firstNonEmptyString([
        metadata['avatar_url'],
        metadata['picture'],
        metadata['photo_url'],
      ]);
      final profilePayload = {
        'id': user.id,
        'phone': normalizedPhone,
        'full_name': fullName,
        'email': user.email ?? email,
        'auth_email': user.email ?? email,
        'birth_date': _formatDate(birthDate),
        'gender': gender,
        'signup_method': provider,
        'pin_hash': hashPin(pin),
        'medical_code': await _generateUniqueMedicalCode(),
        'profile_photo_url': profilePhotoUrl,
        'is_profile_complete': true,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      try {
        await client.from('profiles').upsert(profilePayload);
      } catch (upsertErr) {
        debugPrint('Upsert error, falling back to _persistProfile: $upsertErr');
        _logSupabaseError(upsertErr, method: 'POST', path: '/rest/v1/profiles');
        await _persistProfile(
          userId: user.id,
          email: user.email ?? email,
          password: pin,
          isUpdate: true,
          profileData: profilePayload,
        );
      }

      return AuthResult(
        userId: user.id,
        email: user.email ?? email,
        supabaseUser: user,
      );
    } catch (error, stackTrace) {
      debugPrint('Supabase completeSocialProfile failed: $error');
      _logSupabaseError(error, method: 'POST', path: '/auth/v1/user');
      debugPrint(stackTrace.toString());
      throw Exception(_formatSupabaseError(error));
    }
  }

  /// Upload foto profil dari bytes (hasil image_picker) ke Supabase Storage.
  /// Mengembalikan URL publik foto yang baru di-upload.
  Future<String> uploadProfilePhoto({
    required List<int> imageBytes,
    required String contentType, // e.g. 'image/jpeg'
  }) async {
    final user = client.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    final ext = contentType.contains('png') ? 'png' : 'jpg';
    final photoPath = '${user.id}/profile.$ext';

    try {
      await client.storage
          .from('profile-photos')
          .uploadBinary(
            photoPath,
            Uint8List.fromList(imageBytes),
            fileOptions: FileOptions(contentType: contentType, upsert: true),
          );
    } catch (storageErr) {
      _logSupabaseError(
        storageErr,
        method: 'POST',
        path: '/storage/v1/object/profile-photos/$photoPath',
      );
      rethrow;
    }

    final publicUrl = client.storage
        .from('profile-photos')
        .getPublicUrl(photoPath);

    // Tambahkan cache-buster agar UI langsung refresh
    final bustedUrl = '$publicUrl?t=${DateTime.now().millisecondsSinceEpoch}';

    try {
      await client
          .from('profiles')
          .update({
            'profile_photo_url': bustedUrl,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', user.id);
    } catch (updateErr) {
      _logSupabaseError(updateErr, method: 'PATCH', path: '/rest/v1/profiles');
      rethrow;
    }

    return bustedUrl;
  }

  Future<void> syncProfilePhotoFromAuth() async {
    final user = client.auth.currentUser;
    if (user == null) return;

    final metadata = user.userMetadata ?? <String, dynamic>{};
    final profilePhotoUrl = _firstNonEmptyString([
      metadata['avatar_url'],
      metadata['picture'],
      metadata['photo_url'],
    ]);
    if (profilePhotoUrl == null || _isGoogleHostedPhoto(profilePhotoUrl)) {
      return;
    }

    try {
      final imageResponse = await Dio().get<List<int>>(
        profilePhotoUrl,
        options: Options(responseType: ResponseType.bytes),
      );
      final imageBytes = imageResponse.data;
      if (imageBytes == null || imageBytes.isEmpty) return;

      final photoPath = '${user.id}/profile.jpg';
      await client.storage
          .from('profile-photos')
          .uploadBinary(
            photoPath,
            Uint8List.fromList(imageBytes),
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );
      final storedPhotoUrl = client.storage
          .from('profile-photos')
          .getPublicUrl(photoPath);
      await client
          .from('profiles')
          .update({
            'profile_photo_url': storedPhotoUrl,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', user.id);
    } catch (error) {
      debugPrint('Profile photo sync failed: $error');
      _logSupabaseError(
        error,
        method: 'POST',
        path: '/storage/v1/object/profile-photos',
      );
    }
  }

  String? _firstNonEmptyString(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  bool _isGoogleHostedPhoto(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    return host == 'googleusercontent.com' ||
        host.endsWith('.googleusercontent.com');
  }

  /// Create profile for phone sign up (after OTP verification).
  ///
  /// Uses the user's real email as the Supabase auth identity so that
  /// a later Google sign-in with the same email can be linked to this account
  /// via manual linking.  "Confirm email" must be disabled in the Supabase
  /// dashboard (Authentication → Sign in / Providers) for this to work without
  /// hitting the email send rate limit.
  ///
  /// Falls back to a generated `phone@kedota.local` email only when the user
  /// did not supply a valid email address.
  Future<AuthResult> createPhoneProfile({
    required String phone,
    required String fullName,
    required String email,
    required DateTime birthDate,
    required String gender,
    required String pin,
  }) async {
    final normalizedPhone = PhoneValidator.normalizePhoneNumber(phone);

    // Use the real email as auth identity so Google linking works later.
    // Fall back to generated email only if user didn't provide a valid one.
    final hasRealEmail = email.trim().isNotEmpty && _isValidEmail(email.trim());
    final authEmail = hasRealEmail ? email.trim() : buildEmailFromPhone(phone);
    final displayEmail = hasRealEmail ? email.trim() : null;

    // --- Step 1: try to sign in — the user may already have a partial auth record ---
    try {
      final signInResponse = await client.auth.signInWithPassword(
        email: authEmail,
        password: pin,
      );
      final existingUser = signInResponse.user;
      if (existingUser != null) {
        // Auth user exists; upsert the profile and return.
        debugPrint(
          'createPhoneProfile: existing auth user found, upserting profile',
        );
        await _upsertPhoneProfile(
          userId: existingUser.id,
          authEmail: authEmail,
          displayEmail: displayEmail,
          normalizedPhone: normalizedPhone,
          fullName: fullName,
          birthDate: birthDate,
          gender: gender,
          pin: pin,
        );
        return AuthResult(
          userId: existingUser.id,
          email: authEmail,
          supabaseUser: existingUser,
        );
      }
    } on AuthException catch (signInErr) {
      // Expected for new users — "Invalid login credentials" means no account yet.
      // Any other error (e.g. network) is ignored so we fall through to signUp.
      debugPrint('createPhoneProfile: signIn pre-check: ${signInErr.message}');
    } catch (_) {
      // Non-auth error — continue to signUp.
    }

    // --- Step 2: sign up (creates the Supabase Auth user) ---
    try {
      final response = await client.auth.signUp(
        email: authEmail,
        password: pin,
        data: {
          'phone': normalizedPhone,
          'full_name': fullName,
          'signup_method': 'phone',
        },
        emailRedirectTo: null,
      );

      final user = response.user;
      if (user == null) {
        throw Exception('Unable to create Supabase account.');
      }

      // Ensure we have an active session before upserting the profile.
      // Some Supabase setups may not automatically persist the session after sign-up.
      if (client.auth.currentSession == null) {
        await client.auth.signInWithPassword(email: authEmail, password: pin);
      }

      await _upsertPhoneProfile(
        userId: user.id,
        authEmail: authEmail,
        displayEmail: displayEmail,
        normalizedPhone: normalizedPhone,
        fullName: fullName,
        birthDate: birthDate,
        gender: gender,
        pin: pin,
      );

      return AuthResult(userId: user.id, email: authEmail, supabaseUser: user);
    } on AuthException catch (authError) {
      debugPrint('createPhoneProfile signUp error: $authError');

      if (authError.message.toLowerCase().contains('rate limit') ||
          authError.statusCode == '429') {
        // Surface immediately — do NOT retry.
        throw Exception(
          'Terlalu banyak percobaan pendaftaran. Silakan tunggu beberapa menit dan coba lagi.',
        );
      }

      if (authError.message.contains('already registered') ||
          authError.message.contains('User already registered')) {
        // Race condition: account was created between our signIn check and signUp.
        // Try signing in one more time.
        try {
          final retrySignIn = await client.auth.signInWithPassword(
            email: authEmail,
            password: pin,
          );
          final retryUser = retrySignIn.user;
          if (retryUser != null) {
            await _upsertPhoneProfile(
              userId: retryUser.id,
              authEmail: authEmail,
              displayEmail: displayEmail,
              normalizedPhone: normalizedPhone,
              fullName: fullName,
              birthDate: birthDate,
              gender: gender,
              pin: pin,
            );
            return AuthResult(
              userId: retryUser.id,
              email: authEmail,
              supabaseUser: retryUser,
            );
          }
        } catch (retryErr) {
          debugPrint('createPhoneProfile retry signIn failed: $retryErr');
        }
      }

      throw Exception(_formatSupabaseError(authError));
    } catch (error, stackTrace) {
      debugPrint('Supabase createPhoneProfile failed: $error');
      _logSupabaseError(error, method: 'POST', path: '/auth/v1/signup');
      debugPrint(stackTrace.toString());
      throw Exception(_formatSupabaseError(error));
    }
  }

  /// Generates a unique KDT-XXXXXXXXXXXX medical code
  String _generateMedicalCode() {
    const alphabet = '0123456789ABCDEF';
    final random = Random.secure();
    final suffix = List.generate(
      12,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
    return 'KDT-$suffix';
  }

  Future<String> _generateUniqueMedicalCode() async {
    for (var attempt = 0; attempt < 20; attempt++) {
      final candidate = _generateMedicalCode();
      try {
        final available = await _callRpc(
          'is_medical_code_available',
          params: {'p_code': candidate},
        );
        if (available == true) return candidate;
      } catch (_) {
        return candidate;
      }
    }
    return _generateMedicalCode();
  }

  /// Upserts a phone-signup profile row. Used by [createPhoneProfile].
  Future<void> _upsertPhoneProfile({
    required String userId,
    required String authEmail,
    required String? displayEmail,
    required String normalizedPhone,
    required String fullName,
    required DateTime birthDate,
    required String gender,
    required String pin,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final medicalCode = await _generateUniqueMedicalCode();
    try {
      await client.from('profiles').upsert({
        'id': userId,
        'phone': normalizedPhone,
        'full_name': fullName,
        'email': displayEmail,
        'auth_email': authEmail,
        'birth_date': _formatDate(birthDate),
        'gender': gender,
        'signup_method': 'phone',
        'pin_hash': hashPin(pin),
        'medical_code': medicalCode,
        'is_profile_complete': true,
        'created_at': now,
        'updated_at': now,
      });
    } catch (upsertErr) {
      debugPrint(
        '_upsertPhoneProfile upsert failed, trying _persistProfile: $upsertErr',
      );
      _logSupabaseError(upsertErr, method: 'POST', path: '/rest/v1/profiles');
      await _persistProfile(
        userId: userId,
        email: authEmail,
        password: pin,
        profileData: {
          'id': userId,
          'phone': normalizedPhone,
          'full_name': fullName,
          'email': displayEmail,
          'auth_email': authEmail,
          'birth_date': _formatDate(birthDate),
          'gender': gender,
          'signup_method': 'phone',
          'pin_hash': hashPin(pin),
          'medical_code': medicalCode,
          'is_profile_complete': true,
          'created_at': now,
          'updated_at': now,
        },
      );
    }
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,4}$').hasMatch(email);
  }

  /// Check if email already exists in profiles table (via secure RPC).
  Future<bool> checkEmailExists(String email) async {
    if (email.trim().isEmpty) return false;

    try {
      final res = await _callRpc(
        'is_email_registered',
        params: {'p_email': email.trim()},
      );
      return res == true;
    } catch (e) {
      debugPrint('Error checking email: $e');
      _logSupabaseError(e, method: 'POST', path: '/rest/v1/rpc/is_email_registered');
      return false; // On error, allow user to proceed (will catch on signup)
    }
  }

  /// Checks whether the signed-in Google user already has an own profile or a
  /// phone-registered profile matching their verified Google email, and syncs
  /// `email_verified = true` server-side.
  Future<Map<String, dynamic>?> lookupOwnGoogleLinkedProfile() async {
    try {
      final res = await _callRpc('lookup_own_google_linked_profile');
      if (res is Map) {
        final map = Map<String, dynamic>.from(res);
        if (map['found'] == true) {
          return map;
        }
      }
      return null;
    } catch (e) {
      debugPrint('Error looking up Google linked profile: $e');
      _logSupabaseError(
        e,
        method: 'POST',
        path: '/rest/v1/rpc/lookup_own_google_linked_profile',
      );
      return null;
    }
  }

  /// Fetches booked HH:MM time slots for a date & clinic/service via secure RPC.
  Future<Set<String>> getBookedAppointmentTimes({
    required String dateIso,
    required String serviceType,
    required String clinicName,
    String? excludeAppointmentId,
  }) async {
    final res = await _callRpc(
      'get_booked_appointment_times',
      params: {
        'p_date': dateIso,
        'p_service_type': serviceType,
        'p_clinic_name': clinicName,
        'p_exclude_appointment_id': excludeAppointmentId,
      },
    );
    if (res is List) {
      return res
          .map((e) => e?.toString().trim() ?? '')
          .where((s) => s.length >= 5)
          .map((s) => s.substring(0, 5))
          .toSet();
    }
    return {};
  }

  /// Checks whether a candidate booking slot is available via secure RPC.
  Future<bool> isAppointmentTimeAvailable({
    required String dateIso,
    required String time,
    required String serviceType,
    required String clinicName,
    String? excludeAppointmentId,
  }) async {
    final res = await _callRpc(
      'is_appointment_time_available',
      params: {
        'p_date': dateIso,
        'p_time': time,
        'p_service_type': serviceType,
        'p_clinic_name': clinicName,
        'p_exclude_appointment_id': excludeAppointmentId,
      },
    );
    return res == true;
  }

  Future<Map<String, dynamic>?> checkUserProfileExists() async {
    try {
      final user = client.auth.currentUser;
      if (user == null) {
        return null;
      }

      final response = await client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (response != null) {
        // Auto-generate medical_code if missing
        final existingCode = (response['medical_code'] ?? '').toString().trim();
        if (existingCode.isEmpty) {
          final newCode = await _generateUniqueMedicalCode();
          await client
              .from('profiles')
              .update({'medical_code': newCode})
              .eq('id', user.id);
          return {...response, 'medical_code': newCode};
        }
        return response;
      }

      final authEmail = user.email?.trim() ?? '';
      if (authEmail.isEmpty) {
        return null;
      }

      final authEmailProfile = await client
          .from('profiles')
          .select()
          .eq('auth_email', authEmail)
          .maybeSingle();
      if (authEmailProfile != null) {
        return authEmailProfile;
      }

      return await client
          .from('profiles')
          .select()
          .eq('email', authEmail)
          .maybeSingle();
    } catch (error, stackTrace) {
      debugPrint('Error checking profile existence: $error');
      _logSupabaseError(error, method: 'GET', path: '/rest/v1/profiles');
      debugPrint(stackTrace.toString());
      return null;
    }
  }

  Future<Map<String, dynamic>> _checkPhoneAccountStatusRaw(String phone) async {
    final res = await _callRpc(
      'check_phone_account_status',
      params: {'p_phone': phone},
    );
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return const {'is_registered': false};
  }

  /// Check account status including dormant check (>60 days inactive or
  /// deactivated status) via secure server-side RPC (zero PII leakage).
  Future<AccountCheckResult> checkAccountStatus(String phone) async {
    try {
      final row = await _checkPhoneAccountStatusRaw(phone);
      if (row['is_registered'] != true) {
        return AccountCheckResult(isRegistered: false);
      }

      return AccountCheckResult(
        isRegistered: true,
        isDormant: row['is_dormant'] == true,
        hasPinHash: row['has_pin_hash'] == true,
        email: row['masked_email']?.toString(),
        phone: phone,
        status: row['status']?.toString(),
      );
    } catch (error, stackTrace) {
      debugPrint('Error checking account status: $error');
      _logSupabaseError(
        error,
        method: 'POST',
        path: '/rest/v1/rpc/check_phone_account_status',
      );
      debugPrint(stackTrace.toString());
      return AccountCheckResult(isRegistered: false);
    }
  }

  /// Check if a phone number is already registered to another user.
  Future<bool> checkPhoneExists(String phone) async {
    try {
      final row = await _checkPhoneAccountStatusRaw(phone);
      if (row['is_registered'] != true) return false;
      if (row['is_own'] == true) return false;
      return true;
    } catch (error) {
      debugPrint('Error checking phone existence: $error');
      _logSupabaseError(
        error,
        method: 'POST',
        path: '/rest/v1/rpc/check_phone_account_status',
      );
      return false; // Fail safe
    }
  }

  /// Verify user's birth date server-side for Forgot PIN without exposing PII.
  Future<bool> verifyBirthDate({
    required String phone,
    required DateTime birthDate,
  }) async {
    try {
      final res = await _callRpc(
        'verify_profile_birth_date',
        params: {
          'p_phone': phone,
          'p_birth_date': _formatDate(birthDate),
        },
      );
      return res == true;
    } catch (e) {
      debugPrint('Error verifying birth date: $e');
      rethrow;
    }
  }

  /// URL Supabase Edge Function untuk update PIN.
  /// Semua operasi yang butuh service-role key (update profiles + sync auth
  /// password) dilakukan di server — Flutter hanya kirim JWT + PIN hash.
  String get _updatePinFunctionUrl {
    final envUrl = dotenv.isInitialized ? dotenv.env['SUPABASE_URL'] : null;
    final url = (envUrl != null && envUrl.trim().isNotEmpty)
        ? envUrl.trim()
        : const String.fromEnvironment(
            'SUPABASE_URL',
            defaultValue: 'https://wwmctqhbqpsbkyxkeaqv.supabase.co',
          );
    return '$url/functions/v1/update-pin';
  }

  /// Update PIN user via authenticated direct update or encrypted Edge Function.
  Future<bool> updateUserPin({
    required String phone,
    required String newPin,
    bool allowSamePin = false,
    DateTime? birthDate,
  }) async {
    try {
      final newPinHash = hashPin(newPin);
      final currentUser = _currentUserOrNull;

      // Signed-in users update their own profile directly via owner RLS.
      if (currentUser != null) {
        final ownProfile = await client
            .from('profiles')
            .select('id, pin_hash')
            .eq('id', currentUser.id)
            .maybeSingle();

        if (ownProfile != null) {
          final oldPinHash = (ownProfile['pin_hash'] ?? '').toString();
          if (!allowSamePin && newPinHash == oldPinHash) {
            throw Exception('sameAsOldPin');
          }

          try {
            await client
                .from('profiles')
                .update({
                  'pin_hash': newPinHash,
                  'updated_at': DateTime.now().toIso8601String(),
                })
                .eq('id', currentUser.id);
          } catch (updateErr) {
            _logSupabaseError(
              updateErr,
              method: 'PATCH',
              path: '/rest/v1/profiles',
            );
            rethrow;
          }

          try {
            await client.auth.updateUser(UserAttributes(password: newPin));
            debugPrint('updateUserPin: direct session update successful');
          } catch (authErr) {
            debugPrint(
              'updateUserPin: direct auth password sync notice: $authErr',
            );
            _logSupabaseError(authErr, method: 'PUT', path: '/auth/v1/user');
          }
          return true;
        }
      }

      debugPrint('updateUserPin: calling encrypted Edge Function');

      final token = _sessionOrPublishableToken;

      final response = await _encryptedUpdatePinDio.post(
        _updatePinFunctionUrl,
        data: {
          'phone': phone,
          'new_pin_hash': newPinHash,
          'new_pin': newPin,
          'allow_same_pin': allowSamePin,
          if (birthDate != null) 'birth_date': _formatDate(birthDate),
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'apikey': _supabasePublishableKey,
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200) {
        return true;
      }

      throw Exception(
        'Edge Function returned ${response.statusCode}: ${response.data}',
      );
    } on DioException catch (e, st) {
      debugPrint('updateUserPin DioException: ${e.response?.data}');
      debugPrint(st.toString());
      final detail = e.response?.data?['error'] ?? e.message ?? 'Unknown error';
      if (detail == 'sameAsOldPin') {
        throw Exception('sameAsOldPin');
      }
      if (e.response?.statusCode == 404) {
        return false;
      }
      throw Exception('Unable to update PIN: $detail');
    } catch (error) {
      debugPrint('Error updating user PIN: $error');
      _logSupabaseError(error, method: 'PATCH', path: '/rest/v1/profiles');
      rethrow;
    }
  }

  Future<bool> isPinSameAsOld({
    required String phone,
    required String pin,
  }) async {
    final res = await _callRpc(
      'is_pin_same_as_stored',
      params: {
        'p_phone': phone,
        'p_pin_hash': hashPin(pin),
        'p_legacy_pin_hash': hashPinLegacy(pin),
      },
    );
    return res == true;
  }

  Future<int> newPinCooldownRemaining({required String phone}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _newPinRateLimitKey(phone, 'until');
    final until = prefs.getInt(key) ?? 0;
    final remaining = ((until - DateTime.now().millisecondsSinceEpoch) / 1000)
        .ceil();
    if (remaining <= 0) {
      await prefs.remove(key);
      return 0;
    }
    return remaining;
  }

  Future<int> recordSameAsOldPinAttempt({required String phone}) async {
    final remaining = await newPinCooldownRemaining(phone: phone);
    if (remaining > 0) return remaining;

    final prefs = await SharedPreferences.getInstance();
    final attemptsKey = _newPinRateLimitKey(phone, 'attempts');
    final levelKey = _newPinRateLimitKey(phone, 'level');
    final attempts = (prefs.getInt(attemptsKey) ?? 0) + 1;
    if (attempts < 3) {
      await prefs.setInt(attemptsKey, attempts);
      return 0;
    }

    final level = prefs.getInt(levelKey) ?? 0;
    final duration = 30 * (1 << level);
    await prefs.setInt(attemptsKey, 0);
    await prefs.setInt(levelKey, level + 1);
    await prefs.setInt(
      _newPinRateLimitKey(phone, 'until'),
      DateTime.now().add(Duration(seconds: duration)).millisecondsSinceEpoch,
    );
    return duration;
  }

  String _newPinRateLimitKey(String phone, String suffix) {
    final normalizedPhone = phone.replaceAll(RegExp(r'\D'), '');
    return 'new_pin_rate_limit_${normalizedPhone}_$suffix';
  }

  Future<void> _signInWithCandidates(
    List<String> authEmails,
    String phone,
    String pin,
  ) async {
    final emailCandidates = <String>{
      for (final item in authEmails)
        if (item.trim().isNotEmpty) item.trim(),
      if (phone.trim().isNotEmpty) buildEmailFromPhone(phone),
    };

    Object? lastError;
    for (final email in emailCandidates) {
      try {
        final response = await client.auth.signInWithPassword(
          email: email,
          password: pin,
        );
        if (response.user != null) return;
      } catch (error) {
        lastError = error;
      }
    }

    throw Exception(lastError?.toString() ?? 'Unable to sign in account.');
  }

  /// Verify 6-digit PIN server-side via `resolve_login_auth_email` without
  /// reading profile PII/pin_hash onto the client pre-login.
  Future<bool> verifyPin({required String phone, required String pin}) async {
    try {
      final inputHash = hashPin(pin);
      final legacyHash = hashPinLegacy(pin);
      final rawResolve = await _callRpc(
        'resolve_login_auth_email',
        params: {
          'p_phone': phone,
          'p_pin_hash': inputHash,
          'p_legacy_pin_hash': legacyHash,
        },
      );
      final resolved = rawResolve is Map
          ? Map<String, dynamic>.from(rawResolve)
          : const <String, dynamic>{};

      if (resolved['found'] != true) {
        // Fallback: if phone lookup missed while already signed in, check own row.
        final currentUser = _currentUserOrNull;
        if (currentUser != null) {
          final ownRow = await client
              .from('profiles')
              .select('id, pin_hash')
              .eq('id', currentUser.id)
              .maybeSingle();
          if (ownRow != null) {
            final stored = (ownRow['pin_hash'] ?? '').toString().trim();
            if (stored.isEmpty) {
              throw Exception('PIN not set for this account.');
            }
            if (stored == inputHash || stored == legacyHash) {
              try {
                await client
                    .from('profiles')
                    .update({
                      'last_login_at': DateTime.now().toUtc().toIso8601String(),
                    })
                    .eq('id', currentUser.id);
              } catch (_) {}
              return true;
            }
            return false;
          }
        }
        throw Exception('Profile not found.');
      }

      if (resolved['has_pin'] != true) {
        throw Exception('PIN not set for this account.');
      }

      if (resolved['matched'] != true) {
        return false;
      }

      final activeUser = client.auth.currentUser;
      final profileId = resolved['profile_id']?.toString();
      if (activeUser == null || activeUser.id != profileId) {
        final rawEmails = (resolved['auth_emails'] as List?) ?? const [];
        await _signInWithCandidates(
          [for (final e in rawEmails) e.toString()],
          phone,
          pin,
        );
      }

      await syncProfilePhotoFromAuth();
      final signedInId = client.auth.currentUser?.id ?? profileId;
      if (signedInId != null && signedInId.isNotEmpty) {
        try {
          await client
              .from('profiles')
              .update({
                'last_login_at': DateTime.now().toUtc().toIso8601String(),
              })
              .eq('id', signedInId);
        } catch (_) {}
      }
      return true;
    } catch (e) {
      debugPrint('Error verifying PIN: $e');
      _logSupabaseError(
        e,
        method: 'POST',
        path: '/rest/v1/rpc/resolve_login_auth_email',
      );
      rethrow;
    }
  }

  Future<void> deleteAccount({Dio? dioOverride}) async {
    final session = client.auth.currentSession;
    final accessToken = session?.accessToken;
    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Not logged in');
    }

    final dio = dioOverride ?? Dio();
    const path = '/functions/v1/delete-account';
    try {
      final response = await dio.post<dynamic>(
        '$_supabaseUrl$path',
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
            'apikey': _supabasePublishableKey,
            'Content-Type': 'application/json',
          },
          validateStatus: (_) => true,
        ),
      );
      final statusCode = response.statusCode ?? 500;
      if (statusCode != 200) {
        if (statusCode >= 500 && statusCode <= 599) {
          unawaited(
            _errorLog.sendServerError(
              method: 'POST',
              path: path,
              statusCode: statusCode,
              message: response.data?.toString(),
            ),
          );
        }
        throw Exception('Account deletion failed ($statusCode)');
      }
      await signOut();
    } catch (error) {
      _errorLog.logIfUnknownServerError(error, method: 'POST', path: path);
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await client.auth.signOut();
    } catch (e) {
      debugPrint('Error signing out: $e');
    }
  }
}

class AccountCheckResult {
  AccountCheckResult({
    required this.isRegistered,
    this.isDormant = false,
    this.hasPinHash = false,
    this.email,
    this.phone,
    this.status,
  });

  final bool isRegistered;
  final bool isDormant;
  final bool hasPinHash;
  final String? email;
  final String? phone;
  final String? status;
}

class AuthResult {
  AuthResult({required this.userId, required this.email, this.supabaseUser});

  final String userId;
  final String email;
  final User? supabaseUser;
}
