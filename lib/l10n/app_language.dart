import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage { en, id }

enum AppLanguagePreference { system, id, en }

// ─── Persistence key ──────────────────────────────────────────────────────────
const _kLangKey = 'app_language';

// ─── Global notifiers ─────────────────────────────────────────────────────────
final appLanguageNotifier = ValueNotifier<AppLanguage>(AppLanguage.id);
final appLanguagePreferenceNotifier =
    ValueNotifier<AppLanguagePreference>(AppLanguagePreference.system);

/// Mendeteksi bahasa dari pengaturan sistem/HP pengguna.
/// Default: Bahasa Indonesia jika bukan bahasa Inggris.
///
/// Detects language from user's device system settings.
/// Defaults to Indonesian if not English.
AppLanguage getDeviceLanguage() {
  try {
    final locales = PlatformDispatcher.instance.locales;
    for (final locale in locales) {
      final code = locale.languageCode.toLowerCase();
      if (code == 'en') return AppLanguage.en;
      if (code == 'id' || code == 'in') return AppLanguage.id;
    }
    final deviceLocale = PlatformDispatcher.instance.locale;
    final code = deviceLocale.languageCode.toLowerCase();
    if (code == 'en') return AppLanguage.en;
    if (code == 'id' || code == 'in') return AppLanguage.id;
  } catch (e) {
    debugPrint('getDeviceLanguage error: $e');
  }
  return AppLanguage.id;
}

/// Load bahasa tersimpan dari SharedPreferences.
/// Pengguna baru (belum pernah memilih bahasa) → otomatis mengikuti sistem HP.
///
/// Load saved language from SharedPreferences.
/// New users (no preference saved yet) → automatically follows phone system.
Future<void> loadSavedLanguage() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kLangKey);

    if (saved == 'en') {
      appLanguagePreferenceNotifier.value = AppLanguagePreference.en;
      appLanguageNotifier.value = AppLanguage.en;
    } else if (saved == 'id') {
      appLanguagePreferenceNotifier.value = AppLanguagePreference.id;
      appLanguageNotifier.value = AppLanguage.id;
    } else {
      // Pengguna baru atau mode 'system'
      appLanguagePreferenceNotifier.value = AppLanguagePreference.system;
      appLanguageNotifier.value = getDeviceLanguage();
    }
  } catch (e) {
    appLanguagePreferenceNotifier.value = AppLanguagePreference.system;
    appLanguageNotifier.value = getDeviceLanguage();
    debugPrint('loadSavedLanguage error: $e');
  }
}

/// Simpan preferensi bahasa pengguna ke SharedPreferences.
/// Save user language preference to SharedPreferences.
Future<void> setLanguagePreference(AppLanguagePreference preference) async {
  appLanguagePreferenceNotifier.value = preference;
  try {
    final prefs = await SharedPreferences.getInstance();
    switch (preference) {
      case AppLanguagePreference.system:
        await prefs.setString(_kLangKey, 'system');
        appLanguageNotifier.value = getDeviceLanguage();
        break;
      case AppLanguagePreference.en:
        await prefs.setString(_kLangKey, 'en');
        appLanguageNotifier.value = AppLanguage.en;
        break;
      case AppLanguagePreference.id:
        await prefs.setString(_kLangKey, 'id');
        appLanguageNotifier.value = AppLanguage.id;
        break;
    }
  } catch (e) {
    debugPrint('setLanguagePreference error: $e');
  }
}

class _SystemLocaleObserver with WidgetsBindingObserver {
  @override
  void didChangeLocales(List<Locale>? locales) {
    // Hanya perbarui bahasa secara otomatis jika user memilih 'Ikuti Sistem'
    if (appLanguagePreferenceNotifier.value == AppLanguagePreference.system) {
      final detected = getDeviceLanguage();
      if (appLanguageNotifier.value != detected) {
        appLanguageNotifier.value = detected;
      }
    }
  }
}

final _systemLocaleObserver = _SystemLocaleObserver();
bool _localeListenerInitialized = false;

/// Daftarkan observer agar perubahan bahasa di pengaturan HP langsung terdeteksi real-time.
/// Register observer so system language changes in device settings update the app in real-time.
void initSystemLocaleListener() {
  if (!_localeListenerInitialized) {
    WidgetsBinding.instance.addObserver(_systemLocaleObserver);
    _localeListenerInitialized = true;
  }
}

// ─── InheritedNotifier scope ──────────────────────────────────────────────────
class AppLanguageScope extends InheritedNotifier<ValueNotifier<AppLanguage>> {
  const AppLanguageScope({
    super.key,
    required ValueNotifier<AppLanguage> notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AppLanguage current(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
            ?.notifier
            ?.value ??
        AppLanguage.id;
  }

  static AppLanguagePreference currentPreference(BuildContext context) {
    return appLanguagePreferenceNotifier.value;
  }

  static void setPreference(BuildContext context, AppLanguagePreference pref) {
    setLanguagePreference(pref);
  }

  /// Toggle bahasa dan langsung simpan ke storage.
  /// Toggle language and immediately persist to storage.
  static void toggle(BuildContext context) {
    final notifier = context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
        ?.notifier;
    if (notifier == null) return;
    final next = notifier.value == AppLanguage.en
        ? AppLanguage.id
        : AppLanguage.en;
    setLanguagePreference(
      next == AppLanguage.en
          ? AppLanguagePreference.en
          : AppLanguagePreference.id,
    );
  }
}

// ─── Helper function ──────────────────────────────────────────────────────────
String t(BuildContext context, String key) {
  final language = AppLanguageScope.current(context);
  return _translations[language]?[key] ??
      _translations[AppLanguage.id]![key] ??
      key;
}

// ─── Translations ─────────────────────────────────────────────────────────────
const _translations = {
  AppLanguage.en: {
    'language': 'Language',
    'skip': 'Skip',
    'back': 'Back',
    'next': 'Next',
    'getStarted': 'Get Started',
    'welcomeTo': 'Pesan Jadwal',
    'kedotaPhysiotherapy': 'Tanpa Ribet!',
    'onboardingWelcomeDesc':
        'Schedule your consultation easily and efficiently, anytime you need it.',
    'recoveryWith': 'Pantau Kesehatan',
    'guidance': 'Lebih Mudah',
    'onboardingRecoveryDesc':
        'Monitor your vital health progress in real-time, right from your phone.',
    'startYour': 'Perawatan Medis',
    'journey': 'Dirumah Anda',
    'onboardingJourneyDesc':
        'Schedule home medical care sessions easily and comfortably.',
    'tagline': 'Your comfort, our care',
    'splashTitle': 'Kedota',
    'splashSubtitle': 'Physiotherapy',
    'splashTagline': 'Your comfort, our care',
    'welcomeToSignIn': 'Welcome To\n',
    'physiotherapyApp': ' Physiotherapy App',
    'signInSubtitle':
        'Please sign in to your account or register now to start your journey with us.',
    'phoneNumber': '8XX-XXXX-XXXX',
    'phoneLabel': 'Phone Number',
    'enterPin': 'Enter 6-digit PIN',
    'continuePhone': 'Continue with Phone Number',
    'orContinueWith': 'or sign in with',
    'continueGoogle': 'Google',
    'continueApple': 'Apple',
    'dontHaveAccount': "Don't have an account? ",
    'signUp': 'Sign Up',
    'signIn': 'Sign In',
    'tryAgainSeconds': 'Try again in {seconds} seconds',
    'accountLocked': 'Account temporarily locked',
    'enterPhoneError': 'Please enter your phone number',
    'validPhoneError': 'Please enter a valid Indonesian phone number',
    'numberNotRegistered':
        'This number is not registered. Please sign up first.',
    'enterSixPinError': 'Please enter a 6-digit PIN',
    'tooManyAttempts': 'Too many failed PIN attempts. {time}.',
    'lockedAlert':
        'Too many failed PIN attempts. Your account is temporarily locked for 5 minutes. A security alert has been sent to {phone}.',
    'wrongPin': 'Wrong PIN. {attempts} attempts remaining.',
    'createAccount': 'Create Account',
    'createAccountSubtitle':
        'Register your account with one modern, secure step.',
    'phoneExample': 'Example: 8XX-XXXX-XXXX',
    'continue': 'Continue',
    'or': 'OR',
    'alreadyHaveAccount': 'Already have an account? ',
    'phoneRequiredPeriod': 'Please enter your phone number.',
    'invalidPhoneFormat': 'Invalid phone number format.',
    'phoneAlreadyRegistered': 'This phone number is already registered.',
    'phoneAlreadyRegisteredDesc':
        'This number is linked to another account. Please use a different number or sign in with the registered account.',
    'signInOrUseAnother':
        'Please sign in to your account or use another number.',
    'useAnotherNumber': 'Use Another Number',
    'socialSignInSuccess':
        '{provider} sign-in successful. Please complete your profile.',
    'fullNameRequired': 'Full name is required.',
    'invalidEmail': 'Invalid email format.',
    'birthDateRequired': 'Birth date is required.',
    'gender': 'Gender',
    'male': 'Male',
    'female': 'Female',
    'cameraPermissionTitle': 'Camera Permission Required',
    'cameraPermissionDesc': 'Allow camera access to take a profile photo.',
    'cameraPermissionSettingsDesc':
        'Camera access is blocked. Enable it in your phone settings.',
    'openSettings': 'Open Settings',
    'notificationDisabledTitle': 'Notifications are blocked in phone settings',
    'notificationDisabledBody':
        'Enable notification permission in phone Settings to receive notifications.',
    'openSettingsShort': 'Open',
    'disableNotificationsTitle': 'Turn Off Notifications?',
    'disableNotificationsBody':
        'To turn off notifications, open phone Settings and disable notifications for this app.',
    'notificationPermissionTitle': 'Notification Permission Required',
    'notificationPermissionBody':
        'Notification permission was denied. Open phone Settings to enable it manually.',
    'painScore': 'Pain Score',
    'painScaleDropdown': 'Pain Scale',
    'painLevel': 'Pain Level',
    'session': 'Session',
    'downloadQr': 'Download QR',
    'qrisDownloadSuccess': 'QR image saved successfully.',
    'qrisDownloadFailed': 'Could not save the QR image. Please try again.',
    'retry': 'Try Again',
    'homeVisitAddress': 'Home visit',
    'onboardingTitle1': 'Book Appointments Easily!',
    'onboardingDesc1': 'Schedule your consultations\nwith ease and efficiency!',
    'onboardingTitle2': 'Track Your Health More Easily',
    'onboardingDesc2': 'Monitor your vital progress\nin real time',
    'onboardingTitle3': 'Medical Care at Your Home',
    'onboardingDesc3': 'Schedule medical care\nat home',
    'notificationTherapyTitle': 'Physiotherapy Appointment Tomorrow',
    'notificationTherapyBody':
        'Do not forget your therapy session tomorrow at 10:00 AM at Central Clinic.',
    'notificationJustNow': 'Just now',
    'notificationMinutesAgo': '{minutes} minutes ago',
    'notificationProfileTitle': 'Profile Updated Successfully',
    'notificationReservationTitle': 'Appointment Reserved',
    'notificationReservationBody':
        '{service} appointment reserved for {date} at {time}.',
    'welcomeNotificationTitle': 'Welcome to Kedota',
    'welcomeNotificationBody':
        'Welcome! New patients get 10% off Klinik reservations in Malang.',
    'notificationScreenTitle': 'Notifications',
    'markNotificationsRead': 'Mark as read',
    'notificationsMarkedRead': 'All notifications have been marked as read',
    'noNotifications': 'No notifications yet.',
    'notificationProfileBody':
        'Your profile data has been successfully updated.',
    'notificationHoursAgo': '{hours} hours ago',
    'notificationPromoTitle': '20% Special Offer',
    'notificationPromoBody':
        'Get 20% off a back therapy package. Valid until the end of the month!',
    'notificationYesterday': 'Yesterday',
    'notificationDaysAgo': '{days} days ago',
    'notificationTestTitle': 'Hello from Kedota!',
    'notificationTestBody': 'This is a sample notification from your app.',
    'otherGender': 'Other',
    'genderRequired': 'Gender is required.',
    'pinEmpty': 'PIN cannot be empty.',
    'pinNumbersOnly': 'PIN can only contain numbers.',
    'pinSixDigits': 'PIN must be 6 digits.',
    'pinMismatch': 'PIN confirmation does not match.',
    'registrationSuccessfulToast': 'Registration successful.',
    'completeProfile': 'Complete Your Profile',
    'completeProfilePhone': 'Please complete your details before continuing.',
    'completeProfileSocial':
        'Your details have been filled automatically. Please review and continue.',
    'completeProfileMessage': 'Please complete your profile to continue.',
    'fullName': 'Full Name',
    'email': 'Email',
    'birthDate': 'Birth Date',
    'createPin': 'Create PIN',
    'createPinDesc':
        'Create a 6-digit PIN to protect your account. This PIN will be used as an additional security layer.',
    'confirmPinDesc': 'Re-enter the 6-digit PIN you just created.',
    'pin': 'PIN',
    'confirmPin': 'Confirm PIN',
    'savePin': 'Save PIN',
    'registrationSuccessful': 'Registration Successful',
    'registrationSuccessDesc':
        'Your account has been created. You will be redirected to the Sign In page.',
    'goToSignIn': 'Go to Sign In',
    'otpInvalid': 'Incorrect OTP code. Please try again.',
    'registerAccountTitle': 'Register Account',
    'registerAccountDesc':
        'Make sure the information below matches your official identity.',
    'cancelRegistrationTitle': 'Cancel Registration?',
    'cancelRegistrationDesc':
        'Are you sure you want to exit? The information you entered will not be saved.',
    'continueRegistration': 'Continue',
    'exitRegistration': 'Exit',
    'pinCreated': 'PIN created: {pin}',
    'verifyEmailTitle': 'Verify Your Email',
    'didntReceiveOtp': 'Didn\'t receive the OTP?',
    'skipBtn': 'Skip',
    'verify': 'Verify',
    'sentCode': 'We sent a 4-digit code to {phone}.',
    'enterOtp': 'Enter OTP',
    'otpExpires': 'OTP expires in {seconds} seconds',
    'otpExpired': 'OTP expired. Please resend OTP.',
    'verifyOtp': 'Verify OTP',
    'enterOtpSentTo': 'Enter the 4-digit OTP code sent to number ',
    'resendIn': 'Resend in ',
    'otpSentTitle': 'OTP Code Sent',
    'otpResent': 'OTP resent successfully.',
    'resendOtp': 'Resend OTP (WhatsApp)',
    'resendOtpSms': 'Send via SMS instead',
    'otpResentSms': 'OTP sent via SMS.',
    'midtransPayInBrowser': 'Open Payment Page',
    'midtransWaitingPayment': 'Waiting for payment confirmation...',
    'sendOtp': 'Send OTP',
    'continueBtn': 'Continue',
    'verifyAndContinue': 'Verify & Continue',
    'emailNotVerifiedYet': 'Please enter the OTP sent to your email first.',
    'forgotPin': 'Forgot PIN',
    'forgotPinDesc': 'Enter your phone number to reset your PIN.',
    'resetPin': 'Reset PIN',
    'pinResetSent': 'PIN reset instructions sent to your phone.',
    'welcome': 'Welcome',
    'unregisteredDialogContent':
        'This phone number is not registered. Would you like to sign up now?',
    'googleAccountNotRegistered':
        'This Google account is not registered. Please sign up first.',
    'googleUnregisteredDialogContent':
        'This Google account is not registered. Would you like to sign up now?',
    'continueSignUp': 'Continue to Sign Up',
    'phoneNotRegisteredOrIncomplete':
        'Phone number not registered or profile incomplete.',
    'wrongPinOrSignInFailed': 'Wrong PIN or Sign in failed.',
    'signInFailedTitle': 'Sign-in Failed',
    'appleSignInFailed': 'Apple Sign-In failed',
    'enterPinDesc': 'Enter your 6-digit PIN.',
    'signedInSuccessfully': 'Signed in successfully',
    'noInternetTitle': 'No Internet Connection',
    'noInternetSubtitle': 'Please check your internet connection',
    'noInternetStatusBadge': 'Connection Lost',
    'checkingConnection': 'Checking connection...',
    'checkConnectionTip':
        'Make sure Wi-Fi or cellular data is active and Airplane Mode is off.',
    'serverDownTitle': 'Server Under Maintenance',
    'serverDownSubtitle':
        'Our servers are currently experiencing issues or undergoing maintenance.',
    'serverDownTip':
        'We are working to resolve this as soon as possible. Please try again in a moment.',
    'serverStatusBadge': 'Technical Issue',
    'pullToRefreshHint': 'Pull down to recheck connection',
    'retryConnection': 'Try Reconnecting',
    'reviewPromptTitle': 'How was your therapy session?',
    'reviewPromptBody':
        'Rate and review your session with {therapist} to help us maintain quality care.',
    'therapistOnTheWayTitle': 'Therapist On The Way',
    'therapistOnTheWayBody':
        'Physiotherapist {therapist} is heading to your location for your Home Care session.',
    'therapistArrivedTitle': 'Therapist Has Arrived',
    'therapistArrivedBody':
        'Physiotherapist {therapist} has arrived at your address.',
    'exerciseNotesTitle': 'New Recovery Guidance',
    'exerciseNotesBody':
        '{therapist} has provided home exercise instructions for your recovery.',
    'followUpReminderTitle': 'Continue Your Recovery',
    'followUpReminderBody':
        'Keep your recovery progress optimal! Schedule your next therapy session today.',
    'securityAlertPinFailedTitle': 'Account Security Alert',
    'securityAlertPinFailedBody':
        'Too many failed PIN attempts detected. Your account has been temporarily locked for security.',
    'securityAlertContactChangedTitle': 'Account Contact Updated',
    'securityAlertContactChangedBody':
        'Your registered contact details have been successfully updated.',
    'weeklyHealthTipTitle': 'Kedota Care: Posture Check',
    'weeklyHealthTipBody':
        'Taking a break? Do a 3-minute neck and shoulder stretch to prevent stiffness and strain.',
    'weeklyHealthTipTitle_0': 'Kedota Care: Posture Check',
    'weeklyHealthTipBody_0':
        'Taking a break? Do a 3-minute neck and shoulder stretch to prevent stiffness and strain.',
    'weeklyHealthTipTitle_1': 'Kedota Care: Lower Back Relief',
    'weeklyHealthTipBody_1':
        'Avoid slouching. Stand up, place your hands on your hips, and gently arch back to ease spine pressure.',
    'weeklyHealthTipTitle_2': 'Kedota Care: Sleep Posture Tip',
    'weeklyHealthTipBody_2':
        'Sleeping on your side? Place a pillow between your knees to keep your spine and pelvis properly aligned.',
    'weeklyHealthTipTitle_3': 'Kedota Care: Desk Ergonomics',
    'weeklyHealthTipBody_3':
        'Every 20 minutes, look at an object 20 feet away for 20 seconds and roll your shoulders backwards.',
    'weeklyHealthTipTitle_4': 'Kedota Care: Safe Lifting Habit',
    'weeklyHealthTipBody_4':
        'Lifting something heavy? Bend your knees and keep your chest upright to protect your lower back.',
    'weeklyHealthTipTitle_5': 'Kedota Care: Wrist & Hand Stretch',
    'weeklyHealthTipBody_5':
        'Typing or scrolling a lot? Extend your arm and gently pull your fingers upward & downward for 15 seconds.',
    'weeklyHealthTipTitle_6': 'Kedota Care: Joint Hydration',
    'weeklyHealthTipBody_6':
        'Drink enough water today! Staying hydrated keeps joint cartilage elastic, lubricated, and moving freely.',
    'otpLimitTitle': 'OTP Request Limit!',
    'otpLimitSubtitle':
        'Please wait {seconds} seconds before requesting another OTP code.',
    'verificationLimitTitle': 'Verification Limit Exceeded',
    'verificationLimitSubtitle':
        'Please wait {seconds} seconds before trying verification again.',
    'pinLimitTitle': 'PIN Request Limit.',
    'pinLimitSubtitle': 'Please wait {seconds} seconds before entering your PIN.',
    'dormantAccountTitle': 'Account Inactive > 60 Days',
    'dormantAccountSubtitle':
        'Your account has been inactive for more than 60 days. For security reasons, OTP will be sent to your registered email.',
    'sentEmailCode': 'We sent a 4-digit code to email {email}.',
    'continueEmail': 'Continue to Email OTP',
    'createNewPin': 'Create New PIN',
    'createNewPinDesc': 'Enter a new 6-digit PIN for your account.',
    'forgotPinTitle': 'Forgot PIN',
    'otpVerificationTitle': 'OTP Verification',
    'infoTitle': 'Information',
    'successTitle': 'Success',
    'termsRequired': 'Please agree to the applicable terms and conditions.',
    'confirmNewPin': 'Confirm New PIN',
    'changePinTitle': 'Change PIN',
    'changePinOldSubtitle': 'Enter your 6-digit old PIN.',
    'changePinNewSubtitle': 'Create a new PIN that is easy to remember.',
    'changePinConfirmSubtitle': 'Confirm the PIN you just created',
    'pinUpdatedSuccessTitle': 'PIN Updated Successfully',
    'pinUpdatedSuccessDesc':
        'Your PIN has been updated. Please sign in using your new PIN.',
    'wait30Seconds': 'Wait {seconds} seconds...',
    'changePinAvailableIn': 'Available again in {seconds} seconds',
    'verifyBirthDateTitle': 'Verify Birth Date',
    'verifyBirthDateDesc':
        'Please select your birth date to verify account identity.',
    'selectBirthDateHint': 'dd/mm/yyyy',
    'selectBirthDateError': 'Please select your birth date first.',
    'birthDateMismatchError':
        'Birth date does not match. Please wait 3 seconds to try again.',
    'confirmPinMismatchError':
        'Confirmation PIN does not match. Please recreate.',
    'sameAsOldPinError': 'New PIN cannot be the same as your old PIN.',
    'sameAsOldPinAttemptError':
        'New PIN cannot be the same as your old PIN. {attempts} attempts remaining.',
    'googleProfileTitle': 'Complete Google Profile',
    'googleProfileDesc':
        'Your Google details have been auto-filled. You can review or edit them and set your 6-digit PIN.',
    'saveAndContinue': 'Save & Continue',
    'googleAccount': 'Google Account',
    'cancel': 'Cancel',
    'continueText': 'Continue',
    'pleaseSignUpFirst': 'Please register your account first.',
    'profileCompletedTitle': 'Profile Completed Successfully',
    'profileCompletedSubtitle': 'Welcome! Your Google account is ready to use.',
    'resetPinFailed': 'Failed to reset PIN. Please try again.',
    'saveProfileFailed': 'Failed to save profile. Please try again.',
    'successfullyLoggedIn': 'You have successfully logged in!',
    'googleVerifiedEnterPin': 'Google verified. Please enter your PIN.',
    'googleSignInFailed': 'Google sign-in failed',
    'phoneVerified': 'Phone Verified',
    'completeYourProfile': 'Complete Your Profile',
    'phoneProfileDesc':
        'Your phone has been verified. Now please complete your profile information.',
    'fullNameExample': 'e.g., John Doe',
    'emailRequired': 'Email is required.',
    'validEmailError': 'Please enter a valid email address.',
    'accountCreatedTitle': 'Account Created Successfully',
    'accountCreatedSubtitle': 'Welcome! Your account is ready to use.',
    'accountCreatedCountdown':
        'Get ready, in %s seconds you will enter your new adventure!',
    'emailAlreadyRegistered':
        'This email is already registered. Please use a different email or sign in.',
    'accountExistsTitle': 'Account Already Exists',
    'accountExistsByPhone':
        'This email is already linked to an account registered via phone number {phone}. Please log in with your phone number first.',

    // ── Home screen ──────────────────────────────────────────────────────
    'greetingMorning': 'Good Morning',
    'greetingAfternoon': 'Good Afternoon',
    'greetingEvening': 'Good Evening',
    'greetingNight': 'Good Night',
    'searchHint': 'Search services or therapists…',
    'upcomingAppointment': 'Upcoming Appointment',
    'seeAll': 'See All',
    'ourServices': 'Our Services',
    'rehabProgress': 'Rehabilitation Progress',
    'noRehabDataYet': 'No Rehabilitation Progress Yet',
    'welcomeGreeting': 'Welcome!',
    'independentTasks': 'Independent Tasks',
    'taskStretch': 'Back Muscle Stretching',
    'taskLatihanOtot': 'Back Muscle Exercise',
    'taskPanggul': 'Pelvic Tilt Exercise',
    'taskJalan': 'Relaxed Walking',
    'detail': 'Detail',
    'popularSearch': 'Popular Searches',
    'noResultFor': 'No results for',
    'serviceCat': 'Service',
    'therapistCat': 'Therapist',
    'tipsCat': 'Tips',
    'homeCare': 'Home Care',
    'homeCareDesc': 'Therapy at your home',
    'promoNewPatientTag': 'NEW PATIENT PROMO',
    'promoNewPatientTitle': '30% Off!',
    'promoNewPatientSubtitle': 'For New Users Only',
    'promoWhatsAppTag': 'FREE SERVICE',
    'promoWhatsAppTitle': 'Free Consultation via\nWhatsApp',
    'promoWhatsAppSubtitle': 'All Branches',
    'promoTickerPackage': 'Promo 2 Sessions Only 185,000',
    'promoTickerConsultation': 'Free Consultation via WhatsApp',
    'promoClaim': 'Claim',
    'klinik': 'Clinic',
    'klinikDesc': 'Visit our physiotherapy clinic',
    'rehab': 'Rehabilitation',
    'rehabDesc': 'Motion recovery program',
    'wellness': 'Wellness',
    'wellnessDesc': 'Wellness & relaxation care',
    'tipsStretch': 'Stretching Before Session',
    'tipsStretchBody': 'Do 10 minutes of stretching for optimal results',
    'tipsWater': 'Drink Enough Water',
    'tipsWaterBody': 'Hydration helps muscle recovery faster',
    'tipsRest': 'Regular Rest',
    'tipsRestBody': '7–8 hours of sleep speeds up rehabilitation',
    'appointmentLabel': 'Home Care · Marvin McKinney',
    'appointmentDate': 'Tuesday, Aug 18 · 11:00 – 12:00',
    'bookNow': 'Book Now',
    'weeklyProgress': 'Weekly Progress',
    'sessions': 'sessions',
    'tipsTitle': 'Tips for Today',

    // ── History screen ───────────────────────────────────────────────────
    'historyTitle': 'History',
    'historySubtitle': 'Your therapy schedule history',
    'refreshHistory': 'Refresh appointment history',
    'filterAll': 'All',
    'filterUpcoming': 'Upcoming',
    'filterDone': 'Done',
    'filterCancelled': 'Cancelled',
    'filterNoShow': 'No Show',
    'sortLabel': 'Sort',
    'sortNewest': 'Newest',
    'sortOldest': 'Oldest',
    'sortByDate': 'By Date',
    'upcomingAppointmentSection': 'Upcoming Appointment',
    'previousHistory': 'Previous History',
    'statusUpcoming': 'Upcoming',
    'statusDone': 'Done',
    'statusExpired': 'Expired',
    'statusCancelled': 'Cancelled',
    'reschedule': 'Reschedule',
    'cancel2': 'Cancel',
    'noAppointments': 'No appointments',
    'filterDate': 'Date',
    'buatJanjiTemu': 'Make Appointment',
    'terapisLabel': 'Therapist:',
    'lihatDetail': 'View Detail',
    'noHistoryLabel': 'No appointment history.',
    'reservationTitle': 'Kedota Appointment',
    'reservationStagePatient': 'Patient Data',
    'reservationStageSchedule': 'Choose Schedule and Service',
    'reservationStageSession': 'Choose Session',
    'reservationStagePayment': 'Payment Method',
    'reservationForWho': 'Who is this reservation for?',
    'reservationForSelf': 'Reserve for Myself',
    'reservationForOther': 'Reserve for Someone Else',
    'reservationPatientData': 'Patient Data',
    'reservationPatientDataDesc': 'Review or edit the patient details.',
    'reservationNik': 'National ID number',
    'reservationMedicalCode': 'Medical Code',
    'reservationFullName': 'Full Name',
    'reservationGender': 'Gender',
    'reservationBirthDate': 'Date of Birth',
    'reservationPhone': 'Phone Number',
    'reservationComplaint': 'Patient Complaint',
    'reservationComplaintHint': 'Describe the complaint',
    'reservationComplaintMinLength':
        'Please describe your complaint in at least 10 characters.',
    'reservationClinic': 'Choose Clinic',
    'therapistDefault': 'Kedota Therapist',
    'openClinicMap': 'Get directions to clinic',
    'reservationService': 'Choose Service',
    'reservationDate': 'Choose Date',
    'reservationTimeUnavailable':
        'This appointment time was just booked. Please choose another time.',
    'reservationTime': 'Choose Time',
    'reservationAddress': 'Address',
    'reservationAddressHint': 'Auto-detected address',
    'reservationHomeCareAddressHint': 'Enter or select the Home Care address',
    'reservationHomeCareLocation': 'Choose Home Care Location',
    'reservationSundayClosed': 'Appointments are not available on Sundays.',
    'reservationMapTitle': 'Choose Location on Map',
    'reservationMapHint': 'Pan and zoom the map to inspect the location.',
    'reservationMapExpand': 'Expand map',
    'reservationCopyAccount': 'Copy account number',
    'reservationCopyShort': 'Copy',
    'reservationAccountCopied': 'Account number copied',
    'reservationAmountCopied': 'Payment amount copied',
    'reservationQrisStep1':
        'Open your banking or e-wallet app and choose Scan QR.',
    'reservationQrisStep2':
        'Scan the QR code shown above and check the payment amount.',
    'reservationQrisStep3':
        'Confirm the payment and keep the successful transaction receipt.',
    'reservationWalletStep1': 'Open the selected e-wallet application.',
    'reservationWalletStep2':
        'Choose Pay or Transfer and enter the amount shown above.',
    'reservationWalletStep3':
        'Confirm with your PIN and keep the payment receipt.',
    'reservationBankMbca': 'Payment via myBCA',
    'reservationBankBniApp': 'Payment via wondr by BNI / BNI Mobile Banking',
    'reservationBankBriApp': 'Payment via BRImo',
    'reservationBankMandiriApp': "Payment via Livin' by Mandiri",
    'reservationBankPermataApp': 'Payment via PermataME / PermataMobile X',
    'reservationBankIbanking': 'Payment via iBanking',
    'reservationBankAtm': 'Payment via ATM',
    'reservationBankStep1':
        'Choose Transfer, then select the bank account or virtual account menu.',
    'reservationBankStep2':
        'Enter the account number above and confirm the payment amount.',
    'reservationBankStep3':
        'Confirm the transaction and save the payment receipt.',
    'reservationCardForm': 'Credit / Debit Card Form',
    'reservationCardInstructions': 'Payment Instructions',
    'reservationCardholderHint': 'NAME AS SHOWN ON CARD',
    'reservationFieldRequired': 'This field is required',
    'reservationCardNumberInvalid': 'Enter a valid card number',
    'reservationCardExpiryInvalid': 'Enter a valid expiry date (MM/YY)',
    'reservationCardExpired': 'This card has expired',
    'reservationCardCvvInvalid': 'Use 3 digits, or 4 digits for American Express',
    'reservationCardStep1': 'Make sure the card number, expiry date, and CVV are correct.',
    'reservationCardStep2': 'Tap “Pay Now” below.',
    'reservationCardStep3': 'You will be redirected to your bank’s OTP page.',
    'reservationCardStep4': 'Enter the OTP sent to you by SMS.',
    'reservationScheduleHint':
        'Choose the closest clinic and available service.',
    'reservationUseCurrentLocation': 'Use Current Location',
    'reservationTherapistAvailability':
        'Agree to availability of female and male therapists',
    'reservationAvailabilityRequired':
        'Please confirm therapist availability before continuing.',
    'locationServiceDisabled': 'Please enable location services first.',
    'locationServiceDisabledTitle': 'Location Services Off',
    'locationServiceDisabledDesc':
        'Please turn on GPS/Location services on your device to automatically find your current location.',
    'locationPermissionTitle': 'Location Permission Required',
    'locationPermissionDesc':
        'Kedota requires location permission to accurately locate your home physiotherapy visit.',
    'locationPermissionDenied': 'Location permission is required to use GPS.',
    'enableGpsBtn': 'Turn On GPS',
    'allowLocationBtn': 'Allow Location',
    'locationPermissionDeniedForeverDesc':
        'Location permission is permanently disabled. Please enable location permission in App Settings.',
    'locationUnavailable': 'Current location is unavailable.',
    'locationBatterySaverWarning':
        'Unable to acquire location. Please ensure GPS is enabled and turn off Battery Saver mode if active, or tap directly on the map to set your location.',
    'reservationTherapistGender': 'Therapist Gender Preference',
    'reservationAnyGender': 'Any',
    'reservationFemale': 'Female',
    'reservationPickPlace': 'Choose Location',
    'reservationPickService': 'Choose Service',
    'reservationPickServiceFirst': 'Choose a location first',
    'reservationPickDateFirst': 'Choose a service first',
    'reservationPickTimeFirst': 'Choose a date first',
    'reservationClinicLocation': 'Clinic Location',
    'reservationMale': 'Male',
    'reservationNext': 'Continue',
    'reservationBack': 'Back',
    'reservationChooseSession': 'Choose Session',
    'reservationSessionUnit': 'Sessions',
    'reservationSessionHint': 'Choose the service you want!',
    'reservationSessionAndPaymentTitle': 'Choose Session & Payment',
    'reservationVoucherReferralLabel': 'Select Voucher / Referral',
    'reservationVoucherReferralHint': 'Enter Referral / Select Voucher',
    'reservationReferralHint': 'Enter Referral Code',
    'reservationReferralInvalid': 'Referral code not found.',
    'reservationReferralOwnCode': 'You cannot use your own referral code.',
    'reservationReferralApplied': 'Referral {code} ({pct}% off)',
    'reservationInlineTotalCost': 'Total Cost {price}',
    'reservationPaymentPlan': 'Payment Type',
    'reservationPaymentPlanFull': 'Full Payment',
    'reservationPaymentPlanDeposit': 'Deposit',
    'paymentPending': 'Unpaid',
    'remainingPayment': 'Remaining Payment',
    'settlePayment': 'Pay Balance',
    'paymentComingSoon': 'Balance payment flow will be available soon.',
    'choosePaymentMethod': 'Choose Payment Method',
    'bankTransfer': 'Bank Transfer',
    'cashPayment': 'Cash Payment at Clinic',
    'confirmPayment': 'Confirm Payment',
    'reservationOrderSummary': 'Order Summary',
    'reservationOrderPatient': 'Patient Name',
    'reservationOrderService': 'Service',
    'reservationOrderSessionCount': 'Session Count',
    'reservationOrderDiscount': 'Discount',
    'reservationOrderPrice': 'Price',
    'reservationTaxAdminDisclaimer': '*Excludes tax and administration fees',
    'reservationPaymentSummary': 'Payment Summary',
    'reservationBasePrice': 'Base Price',
    'reservationTravelFee': 'Travel Fee',
    'reservationTotal': 'Total Payment',
    'reservationDiscount': 'New patient discount',
    'reservationDiscountAmount': 'Discount amount',
    'reservationAmountDue': 'Amount due now',
    'reservationPaymentDeadline':
        '*Payment must be completed within 10 minutes after choosing the payment method.',
    'reservationChoosePayment': 'Choose Payment Method',
    'reservationPaymentCash': 'Cash',
    'reservationPaymentQris': 'QRIS',
    'reservationPaymentWallet': 'E-Wallet',
    'reservationPaymentBank': 'Bank Transfer',
    'reservationPaymentCard': 'Credit Card',
    'reservationPaymentAvailable': 'Available payment methods',
    'reservationPaymentQrisWallet': 'QRIS & E-Wallet',
    'reservationPaymentBankTransfer': 'Bank Transfer',
    'reservationPaymentCardDebit': 'Credit / Debit Card',
    'reservationPaymentInstructionQris': 'QRIS Payment Instructions',
    'reservationPaymentInstructionWallet': 'E-Wallet Payment Instructions',
    'reservationPaymentAmount': 'Total Payment',
    'reservationQrisDescription': 'Scan the QR code below with your favorite e-wallet or mobile banking app to complete payment.',
    'paymentDeadlineBefore': 'Complete the payment before',
    'paymentDeadlineExpired': 'Payment time has expired.',
    'paymentDeadlineRetry': 'Choose a payment method again to continue.',
    'paymentDeadlineRetryButton': 'Choose Payment Method',
    'paymentSuccessAutoUpdate': 'This page will update automatically when payment succeeds.',
    'reservationPaymentInstructionBank': 'Bank Payment Instructions',
    'reservationPaymentInstructionCard': 'Credit / Debit Card Payment Instructions',
    'reservationPayNow': 'Pay Now',
    'reservationVirtualAccount': 'Virtual Account Number',
    'reservationVirtualAccountShort': 'No. Rek/Virtual Account',
    'reservationCardholder': 'Cardholder Name',
    'reservationCardNumber': 'Card Number',
    'reservationCardExpiry': 'Valid Until',
    'reservationCardCvv': 'CVV',
    'reservationPaymentHowTo': 'Payment Instructions',
    'reservationSuccess': 'Reservation Created',
    'reservationSuccessDesc':
        'Your appointment has been saved and is waiting for payment.',
    'reservationSaved': 'Reservation saved',
    'paymentSuccessTitle': 'Payment Successful',
    'paymentSuccessDesc':
        'Your reservation on {date} at {clinic} has been confirmed.',
    'paymentReturningHome':
        'You will be redirected to History in {seconds} seconds',
    'historyDetailTitle': 'History Detail',
    'addToCalendar': 'Add to Calendar',
    'therapyAppointmentCalendarTitle': 'Therapy Appointment',
    'calendarAppointmentDetails': 'Kedota physiotherapy appointment',
    'calendarDateInvalid': 'The appointment date or time is invalid.',
    'calendarOpenFailed': 'Could not open the calendar.',
    'calendarPermissionRequired': 'Calendar permission is required.',
    'calendarUnavailable': 'No writable calendar was found.',
    'calendarAdded': 'Added to calendar. Reminder set for 1 hour before.',
    'patientData': 'Patient Data',
    'detailSection': 'Detail',
    'patientName': 'Kedota Patient',
    'emrCopied': 'EMR copied',
    'bookingCode': 'Booking code',
    'bookingCodeCopied': 'Booking code copied',
    'paymentPendingNotificationTitle': 'Deposit Payment Pending',
    'paymentPendingNotificationBody':
        'Please complete your deposit payment for the appointment on',
    'notificationScheduleUpdatedTitle': 'Schedule Updated',
    'notificationScheduleUpdatedBody':
        'Your appointment schedule has been updated to',
    'patientIdLabel': 'Patient ID',
    'copyPatientId': 'Copy patient ID',
    'patientIdCopied': 'Patient ID copied',
    'patientComplaint': 'Patient Complaint',
    'clinicalNotesAfterSession': 'Post-Session Clinical Notes',
    'quantitativeAssessmentScore': 'Quantitative Assessment Score',
    'notesAfterTherapistInput': '*Will appear after the therapist enters notes',
    'progressMonitoringIndicator': 'Progress Monitoring Indicator',
    'progressAfterTherapistInput':
        '*Will appear after the therapist enters progress',
    'expiredAppointmentTitle': 'Appointment Not Fulfilled',
    'expiredAppointmentBody':
        'This session passed its time limit without the patient attending.',
    'upcomingAppointmentButton': 'Reschedule Appointment',
    'rescheduleAppointmentButton': 'Reschedule',
    'contactCustomerService': 'Contact Support',
    'customerServiceWhatsAppMessage':
        'Hello Kedota, I need help with appointment {bookingCode} on {date} at {time}.',
    'sessionCount': '4 Sessions',
    'patientComplaintBody':
        'I would like to report persistent back pain that continues to interfere with my daily activities. It feels very uncomfortable and makes it difficult for me to move.',
    'therapistLicense': 'License: 19820481/FT-JBT/2021',
    'painScale': 'Pain Scale (VAS)',
    'muscleStrength': 'Muscle Strength (MMT)',
    'improving': 'Improving',
    'recommendationBody':
        'We strongly recommend continuing your therapist\'s advice on light stretching and maintaining good posture. This is important to reduce your back pain. Please return in two weeks for further evaluation.',
    'patientAddress': 'Jl. Melati No. 45, Merjosari, Malang, East Java',
    'wib': 'WIB',
    'sessionCountShort': '4 Sessions',
    'sessionUnit': 'Sessions',
    'clinicalNoteCompleted':
        'The patient showed improved lumbar mobility. Pain decreased from a scale of 7 to 4. Three more sessions are recommended.',
    'clinicalNoteExpired':
        'The patient did not attend the scheduled appointment. The session was forfeited. The patient is advised to reschedule based on therapist availability.',
    'romLabel': 'ROM',
    'odiLabel': 'ODI',
    'scoreUnitTen': '/ 10',
    'scoreUnitOneTwenty': '/ 120',
    'scoreUnitFive': '/ 5',
    'scoreUnitFifty': '/ 50',
    'improvingPercent': 'Improving (%s)',

    // ── Settings screen ──────────────────────────────────────────────────
    'settingsTitle': 'Settings',
    'emailVerified': 'Email Verified',
    'emailNotVerified': 'Verify Email',
    'emailMustVerifyFirst': 'Please verify your current email before changing it.',
    'verifyEmailDesc': 'Verify your email for account security',
    'verifyEmailBtn': 'Verify',
    'emailVerificationSuccessful': 'Email verified successfully',
    'groupAccount': 'Account',
    'groupPreferences': 'Preferences',
    'groupSupport': 'Support & About',
    'groupServices': 'Services',
    'groupInfo': 'Information',
    'groupOther': 'Other',
    'menuEditProfile': 'Account Information',
    'menuEditProfileSub': 'Name, photo, and personal info',
    'menuChangePin': 'Change PIN',
    'menuChangePinSub': 'Update your account security PIN',
    'menuNotification': 'Notifications',
    'menuNotificationSub': 'Manage notification preferences',
    'menuCS': 'Customer Service',
    'menuCSSub': 'Contact our support team',
    'menuAddress': 'My Address',
    'menuAddressSub': 'Manage delivery and service addresses',
    'menuFaq': 'FAQ',
    'menuFaqSub': 'Frequently asked questions',
    'menuTerms': 'Terms & Conditions',
    'menuTermsSub': 'Learn about service terms',
    'menuPrivacy': 'Privacy Policy',
    'menuPrivacySub': 'How we protect your data',
    'menuAbout': 'About App',
    'menuAboutSub': 'v1.0.0 · PT Kedota Health Indonesia',
    'menuLogout': 'Sign Out',
    'menuLogoutSub': 'Sign out of your account',
    'menuDeleteAccount': 'Delete Account',
    'deleteAccountTitle': 'Delete Account Permanently?',
    'deleteAccountDesc':
        'Your profile, therapy history, active vouchers, and chat history will be permanently deleted and cannot be recovered.',
    'deleteAccountConfirm': 'Delete Account',
    'deleteAccountSuccess': 'Your account has been permanently deleted.',
    'deleteAccountFailed':
        'Unable to delete account right now. Please try again later.',
    'aboutAppDesc': 'Physiotherapy App',
    'aboutVersion': 'Version 1.0.0',
    'aboutDesc':
        'Trusted physiotherapy platform to support your recovery and wellness.',
    'aboutFeatureBooking': 'Easy\nBooking',
    'aboutFeatureMonitor': 'Health\nMonitor',
    'aboutFeatureHomeCare': 'Home\nCare',
    'aboutDeveloper': 'Developed by',
    'closeBtn': 'Close',
    'logoutTitle': 'Sign Out?',
    'logoutDesc': 'You will be signed out of your current account.',
    'logoutConfirm': 'Sign Out',
    'comingSoon': 'Coming soon',
    'languageToggle': 'Language',
    'languageToggleSub': 'Switch app language',
    'langSystemDefault': 'Follow System',
    'langSystemDefaultSub': 'Match device language',
    'langIndonesian': 'Bahasa Indonesia',
    'langEnglish': 'English',
    'selectLanguage': 'Select Language',
    'incompleteProfileTitle': 'Complete Your Account Info',
    'incompleteProfileDesc': 'ID number and address are not filled in yet.',
    'incompleteProfileBtn': 'Complete',
    'depositForfeitedTitle': 'Deposit Forfeited',
    'depositForfeitedBody':
        'The deposit you paid has been forfeited because the patient was not present for the scheduled session.',
    'depositForfeitedNotifBody':
        'Your deposit for the appointment has been forfeited due to no-show. Tap to view details.',
    'rescheduleDepositNotice':
        'Rescheduling is available only 24 hours before the appointment. If you do not attend, the deposit will be forfeited.',
    'reschedule24HourError':
        'This appointment can only be rescheduled at least 24 hours before its start time.',
    'noShowRescheduleNotice':
        'Because the appointment was paid in full, you can reschedule it within 24 hours after the session time. After that, please contact support.',
    'noShowRescheduleExpiredNotice':
        'The 24-hour rescheduling period has ended. Please contact support for assistance.',
    'profileRequiredBadge': 'REQUIRED',
    'profileRequiredMessage':
        'Your ID number and address are required to make a reservation.',
    'profileRequiredAction': 'Complete Now',
    'nikRequired': 'ID number is required.',
    'addressRequired': 'Address is required.',
    'profileRequiredFields':
        'Complete your 16-digit ID number and address first.',
    'address': 'Address',
    'addressHint': 'Enter your full address',
    'nik': 'ID Number',
    'nikHint': 'Enter your 16-digit ID number',
    'nikLengthError': 'ID number must be 16 digits',

    // ── Tab navigation ───────────────────────────────────────────────────
    'tabBeranda': 'Home',
    'tabMembership': 'Membership',
    'tabJanjiTemu': 'Appointment',
    'tabReward': 'Reward',
    'tabProfil': 'Profile',

    // ── Membership Screen ────────────────────────────────────────────────
    'membershipTitle': 'Membership',
    'membershipCancelBtn': 'Cancel',
    'membershipVipTitle': 'Kedota Care VIP',
    'membershipVipSubtitle':
        'One membership for both Home Care and Clinic sessions',
    'membershipSavingsBannerLabel': 'Save Up To',
    'membershipPerMonth': '/month',
    'membershipBenefitGridTitle': 'Membership Benefits',
    'membershipViewBenefitDetail': 'View Details',
    'membershipBenefitFreeApptTitle': 'Free Appointment',
    'membershipBenefitFreeApptDesc':
        'Free 1x session for Home Care or Clinic',
    'membershipBenefitFreeShipTitle': 'Free Travel Fee',
    'membershipBenefitFreeShipDesc':
        'Free Home Care therapist travel fee',
    'membershipBenefitDisc15Title': '15% Discount Voucher',
    'membershipBenefitDisc15Desc': 'Usable on all therapy sessions',
    'membershipBenefitRewardTitle': 'Exclusive Rewards',
    'membershipBenefitRewardDesc':
        'Redeem points for bigger discount vouchers',
    'membershipMonthlyRefreshNote':
        'Benefits are renewed monthly to ensure you always get the best value!',
    'membershipOnlyPriceLabel': 'Only {price}',
    'membershipDurationDays': 'For {days} Days',
    'membershipBuyBtn': 'Buy Membership',
    'membershipLoadError': 'Unable to load membership data right now.',
    'membershipPurchaseError': 'Failed to activate membership. Please try again.',
    // Detail Benefit screen
    'membershipDetailBenefitTitle': 'Benefit Details',
    'membershipBenefitSectionTitle': 'Benefits',
    'membershipRenewedMonthlyLabel': 'Renewed every month',
    'membershipDetailDisc15Title': '15% Discount Voucher',
    'membershipDetailCountVouchers': 'Includes {count} vouchers',
    'membershipDetailFreeShipTitle': 'Free Travel Voucher',
    'membershipDetailFreeApptTitle': 'Free Appointment',
    'membershipDetailCountFreeAppt': 'Includes {count}x free appointment',
    'membershipExclusiveSectionTitle': 'Exclusive Reward Access',
    'membershipExclusiveDisc25Title': 'Redeem 25% Off Voucher',
    'membershipExclusiveShipTitle': 'Redeem Free Travel Voucher',
    'membershipExclusiveShipCount': 'Up to {count}x vouchers',
    // Payment screens
    'membershipPaymentTitle': 'Payment Method',
    'membershipOtherPaymentTitle': 'Other Payment Methods',
    'membershipOrderSummaryTitle': 'Order Details',
    'membershipOrderNameLabel': 'Order Name',
    'membershipOrderNameValue': 'Membership Kedota Care VIP',
    'membershipOrderPriceLabel': 'Price',
    'membershipOrderTaxLabel': 'VAT {pct}%',
    'membershipTotalPriceInline': 'Total Price {price}',
    'membershipSelectAvailableMethod': 'Select an available payment method',
    'membershipGroupEwallet': 'E-Wallet',
    'membershipGroupBankTransfer': 'Bank Transfer',
    'membershipGroupCard': 'Credit / Debit Card',
    'membershipCardLabel': 'Credit / Debit Card',
    'membershipOtherMethodsTile': 'Other Payment Methods',
    // Payment Success screen
    'membershipPaymentSuccessTitle': 'Payment Successful',
    'membershipPaymentSuccessSubtitle':
        'Your account is now an active Kedota Care VIP member',
    'membershipRedirectPrefix': 'You will be redirected to Home in ',
    'membershipRedirectSeconds': '{sec} Seconds',
    // Active Membership screen
    'membershipActiveUntilLabel': 'Active Until',
    'membershipDefaultPatientName': 'Kedota Patient',
    'membershipSavedThisMonthLabel': 'You Have Saved This Month',
    'membershipNoActiveBenefits': 'All monthly benefit vouchers have been used.',

    // ── Reward Screen ────────────────────────────────────────────────────
    'rewardTitle': 'Reward',
    'rewardTierBronze': 'Bronze',
    'rewardTierSilver': 'Silver',
    'rewardTierGold': 'Gold',
    'rewardTierPlatinum': 'Platinum',
    'rewardStatusActiveBadge': 'Active',
    'rewardPointsUnit': 'points',
    'rewardNextTierProgress':
        '{count}x more therapy sessions to reach {tier}',
    'rewardMaxTierReached': 'Highest tier unlocked: {tier}',
    'rewardValidUntilShort': 'until {date}',
    'rewardVoucherHeading': 'Voucher',
    'rewardVoucherSubheading':
        'Enjoy exclusive benefits during your active period',
    'rewardTabOwnVoucher': 'My Vouchers',
    'rewardTabRedeemVoucher': 'Redeem Voucher',
    'rewardSubTabTherapy': 'Therapy Voucher',
    'rewardSubTabShipping': 'Travel Voucher',
    'rewardSubTabMembership': 'Membership',
    'rewardDiscountLabel': 'Discount',
    'rewardUpToCap': 'up to {cap}',
    'rewardMinTherapy': 'Min. {count}x therapy',
    'rewardMaxTherapy': 'Max. {count}x therapy',
    'rewardRemainingStock': 'Remaining: {count}',
    'rewardUseAction': 'Use',
    'rewardRedeemActionMultiline': 'Redeem\n{pts} Point',
    'rewardOutOfStock': 'Claimed',
    'rewardNoVouchersYet': 'No Vouchers in This Category',
    'rewardNoVouchersDesc':
        'Collect points from completed sessions and redeem vouchers here.',
    'rewardRedeemBtn': 'Redeem',
    'rewardNeedMorePts': 'Need {pts} more points',
    'rewardInsufficientPointsMsg':
        'You need {pts} more points to redeem this voucher.',
    'rewardConfirmRedeemTitle': 'Redeem Voucher',
    'rewardConfirmRedeemDesc':
        'Use {pts} points to redeem "{title}"?',
    'rewardRedeemSuccess': 'Successfully redeemed {title}! Added to My Vouchers.',
    'rewardMembershipExclusiveBadge': 'VIP Only',
    'rewardMembershipRequiredTitle': 'Membership Required',
    'rewardMembershipRequiredDesc':
        'This voucher is exclusive to Kedota Care VIP members. Activate Membership first in the Membership tab.',
    'rewardGoToMembershipBtn': 'Activate Membership',
    // Point History screen
    'rewardPointHistoryBtn': 'Point History',
    'rewardPointHistoryTitle': 'Point History',
    'rewardPointHistorySubtitle': 'Points earned and redeemed activity',
    'rewardPointCurrentBalance': 'Current Points',
    'rewardPointTotalEarned': 'Earned',
    'rewardPointTotalSpent': 'Redeemed',
    'rewardPointFilterAll': 'All',
    'rewardPointFilterEarned': 'Earned',
    'rewardPointFilterSpent': 'Redeemed',
    'rewardPointEmptyTitle': 'No Point History Yet',
    'rewardPointEmptyDesc':
        'Complete therapy sessions or daily exercises to start collecting points.',
    'rewardPointLoadError': 'Failed to load point history. Try again.',
    'rewardPointEventWelcome': 'Welcome Loyalty Bonus',
    'rewardPointEventSession': 'Completed Therapy Session',
    'rewardPointEventDailyTask': 'Daily Independent Exercise',
    'rewardPointEventRedeem': 'Voucher Redemption',
    'rewardPointEventAdjustment': 'Points Adjustment',
    // Detail Voucher screen
    'voucherDetailTitle': 'Voucher Details',
    'voucherDiscountTitle': 'Discount Voucher',
    'voucherDiscountSubTherapy': 'Instant discount on each therapy session',
    'voucherDiscountSubShipping': 'Instant discount on Home Care travel fee',
    'voucherDiscountSubMembership': 'Exclusive savings for Kedota Membership',
    'voucherValidUntilLabel': 'Valid Until',
    'voucherMaxDiscountLabel': 'Max. Discount',
    'voucherTncApplyNote': '*T&C apply',
    'voucherHowToUseTitle': 'How to Use Voucher',
    'voucherHowToUse1': 'Choose your desired therapy session service',
    'voucherHowToUse2': 'Select the voucher you want to use',
    'voucherHowToUse3': 'Make sure all terms & conditions are met',
    'voucherTncTitle': 'Terms & Conditions',
    'voucherTnc1':
        'Book an appointment and choose at least {count}x therapy session',
    'voucherTncMax':
        'Book an appointment with a maximum of {count}x therapy session',
    'voucherTnc2': 'Cannot be combined with other discount vouchers',
    'voucherRemainingUsesLabel': 'Remaining Uses',
    'voucherRemainingOfTotal': '{rem} of {total}',
    'voucherUsedTimesCount': '{used} times already used',
    'voucherFreeTherapyTitle': 'Free Therapy',
    'voucherFreeShippingTitle': 'Free Shipping',
    'voucherUseNowBtn': 'Use Voucher',
    'voucherCodeLabel': 'Code: {code}',
    'rewardCodeCopied': 'Voucher code {code} copied!',
    'rewardLoadError': 'Unable to load rewards right now.',
    'reservationSelectVoucher': 'Apply Reward Voucher',
    'reservationNoVoucherSelected': 'Tap to select an active voucher',
    'reservationVoucherApplied': 'Voucher {code} ({pct}% off)',
    'reservationVoucherIneligible': 'Not eligible ({rule})',
    'reservationClearVoucher': 'Remove',
    'reservationHomeCareOnly': 'Home Care only',

    // ── Missing keys that exist in ID ──────────────────────────────────
    'enterPhoneNumberTitle': 'Enter Phone Number',
    'emailAlreadyUsedTitle': 'Email Already Registered',
    'emailAlreadyUsedByPhone':
        'This email is already used by an account registered via phone number. Please log in with your phone number.',
    'loginWithPhone': 'Log In with Phone Number',

    // ── Notification preferences ────────────────────────────────────────
    'notifSectionPush': 'Push Notifications',
    'notifSectionEmail': 'Email Notifications',
    'notifPushTitle': 'Allow Notifications',
    'notifPushSubtitle': 'Receive pop-up notifications on your phone screen.',
    'notifReminderTitle': 'Therapy Schedule Reminder',
    'notifReminderSubtitle':
        'Notifications 1 day and 2 hours before your physiotherapy session.',
    'appointmentReminderTitle': 'Therapy Appointment Reminder',
    'appointmentReminderBody': 'Your therapy appointment starts at {time}.',
    'notifPromoTitle': 'Promos & Offers',
    'notifPromoSubtitle': 'Discounts and the latest health service packages.',
    'notifDailyTaskTitle': 'Daily Tasks Reminder',
    'notifDailyTaskSubtitle':
        'Daily reminder if your independent exercise tasks are incomplete.',
    'dailyTaskReminderTitle': 'Daily Exercise Reminder',
    'dailyTaskReminderBody':
        'You have {count} independent tasks remaining today. Take a few minutes to complete them!',
    'fieldRequired': 'Please fill this in',
    'termsAgreement': 'I agree to the applicable terms and conditions.',
    'createPinSubtitle': 'Please create your 6-digit PIN to continue.',
    'confirmPinSubtitle': 'Please re-enter your 6-digit PIN to confirm.',
    'pinMismatchError': 'PIN does not match, please try again.',
    'pasteOtp': 'Paste OTP',
    'otpClipboardPasted': 'OTP {code} automatically pasted from clipboard',
    'verifyDobTitle': 'Verify Date of Birth',
    'newPinCreatedTitle': 'New PIN Successfully Created',
    'newPinRedirectDesc':
        'You will be redirected to the sign in page in 3 seconds to try your new PIN!',
    'tooManyAttemptsTryTomorrow':
        'Too many failed attempts. Please try again tomorrow.',
    'tooManyAttempts3xTryTomorrow':
        'Too many failed attempts (3x). Please try again tomorrow.',
    'otpMustBe6Digits': 'OTP must be 6 digits',
    'otpInvalidOrExpired': 'Invalid or expired OTP. Please resend OTP.',
    'failedToSendOtp': 'Failed to send OTP: {error}',
    'uploadPhotoBtn': 'Upload Photo',
    'photoFormatMax2Mb': 'PNG/JPG max 2MB',
    'notifPermissionBlockedInSettings':
        'Notification permission blocked in phone settings',
    'googleMapsOpenFailed': 'Unable to open Google Maps.',
    'cardNameHint': 'NAME AS PRINTED ON CARD',
    'notifEmailTitle': 'News via Email',
    'notifEmailSubtitle': 'We will send health articles to your email.',

    // ── Edit profile ─────────────────────────────────────────────────────
    'save': 'Save',
    'changePhone': 'Change Phone Number',
    'changeEmail': 'Change Email',
    'currentPhoneLabel': 'Current Phone Number',
    'newPhoneLabel': 'New Phone Number',
    'currentEmailLabel': 'Current Email',
    'newEmailLabel': 'New Email',
    'saveChanges': 'Save Changes',
    'phoneChangedSuccess': 'Phone Number Changed Successfully',
    'emailChangedSuccess': 'Email Changed Successfully',
    'redirectLoginIn': 'You will be redirected to login in {n} seconds',
    'contactChangeWarning':
        'Warning: Phone number can only be changed once per day and you cannot change your email at the same time.',
    'emailChangeWarning': 'Warning: Email can only be changed once per day and you cannot change your phone number at the same time.',
    'emailBlockedPhoneChangedToday': 'Cannot change email today because your phone number was already changed today.',
    'emailChangedTodayLimit': 'Email can only be changed once per day. Try again tomorrow.',
    'phoneChangedTodayLimit': 'Phone number can only be changed once per day. Try again tomorrow.',
    'phoneBlockedEmailChangedToday': 'Cannot change phone number today because your email was already changed today.',
    'changePhoneSecurityNotice':
        'For security, a verification OTP code will be sent to the email registered with this account.',
    'changeEmailSecurityNotice':
        'For security, a verification OTP code will be sent to the phone number registered with this account.',
    'emailRequiredToChangePhone':
        'Your account must have a verified email before you can change your phone number.',
    'phoneRequiredToChangeEmail':
        'Your account must have a registered phone number before you can change your email.',
    'otpSentToPhone': 'Enter the 4-digit OTP code sent to {phone}',
    'otpSentToEmail': 'Enter the 6-digit OTP code sent to {email}',
    'resendOtpIn': 'Resend in {time}',
    'phoneNotMatch': 'Phone number does not match your account.',
    'emailNotMatch': 'Email does not match your account.',
    'phoneAlreadyUsed': 'This phone number is already registered.',
    'emailAlreadyUsed': 'This email is already registered.',
    'otpLimitReached': 'OTP send limit reached (3/day). Try again tomorrow.',
    'otpVerifyLimitReached': 'OTP verification limit reached (3/day). Try again tomorrow.',
    'profileSavedSuccess': 'Profile saved successfully',
    'failedTitle': 'Failed',
    'camera': 'Camera',
    'gallery': 'Gallery',
    'deletePhoto': 'Delete Photo',
    'profilePhotoUpdated': 'Profile photo updated',
    'uploadPhotoFailed': 'Failed to upload photo. Try again.',
    'profilePhotoDeleted': 'Profile photo deleted',
    'personalInfoSection': 'Personal Information',
    'fullNameHint': 'Your full name',
    'contactSection': 'Contact',
    'securitySection': 'Security',
    'biometricLogin': 'Biometric verification',
    'biometricLoginDesc': 'Use fingerprint or Face ID to verify your PIN.',
    'biometricUnavailable':
        'Biometric verification is not available on this device.',
    'biometricSetupFailed': 'Biometric verification was not enabled.',
    'biometricReason': 'Verify your identity to enable biometric verification.',
    'biometricPermissionTitle': 'Enable Biometric',
    'biometricPermissionMessage':
        'This app will request permission to use your biometric authentication (fingerprint or face recognition) for secure login.',
    'biometricNotSupportedTitle': 'Not Supported',
    'biometricNotSupportedMessage':
        'Your device does not support biometric authentication.',
    'biometricNotEnrolledTitle': 'Biometric Not Set Up',
    'biometricNotEnrolledMessage':
        'You need to set up fingerprint or face recognition on your device first. Go to your phone Settings to add biometric authentication.',
    'allowBtn': 'Allow',
    'openSettingsBtn': 'Open Settings',
    'phoneNotFound': 'Phone number not found',
    'sessionExpiredUsePIN': 'Session expired. Please login with your PIN.',
    'appLockedTitle': 'App Locked',
    'appLockedDesc': 'Please re-authenticate to continue',
    'loadErrorTitle': 'Failed to Load Data',
    'loadErrorSubtitle': 'Please refresh the page',
    'verifyPinTitle': 'Verify PIN',
    'enterPinToContinue': 'Enter your PIN to continue',
    'verifyBtn': 'Verify',
    'wrongPinShort': 'Wrong PIN',
    'faqIntro': 'Find answers to common questions about Kedota.',
    'faqQuestion1': 'Is my NIK safe if I enter it in the application?',
    'faqAnswer1':
        'Your NIK is displayed in masked form on the profile page and can only be viewed in full through the "Show" button. It is used for administration and electronic medical records (EMR), and is not shared with third parties beyond service needs.',
    'faqQuestion2':
        'Can I make a reservation for a family member or someone else?',
    'faqAnswer2':
        'Yes. When making a reservation, select "For Someone Else" and enter the patient data manually.',
    'faqQuestion3': 'Is there an additional fee for Home Care services?',
    'faqAnswer3':
        'Yes. Home Care services have an additional fee based on the distance between your address and the nearest clinic. The fee is shown in detail before payment.',
    'faqQuestion4': 'What happens if I do not attend without rescheduling?',
    'faqAnswer4':
        'The reservation will be marked No-show and the down payment that has been paid will be forfeited.',

    'rescheduleSave': 'Save New Schedule',

    'termsHeading': 'Terms and Conditions',
    'lastUpdated': 'Last updated: {date}',
    'termsIntro':
        'These Terms and Conditions govern your use of the Kedota application ("Application") provided by Kedota Physiotherapy ("Kedota", "we", or "us"). By creating an account and using the Application, you ("User") are considered to have read, understood, and agreed to all of the following terms.',
    'termsSection1': 'Using Kedota',
    'termsBody1':
        'Kedota helps you discover and manage physiotherapy services. Please provide accurate account information and use the service responsibly.',
    'termsSection2': 'Appointments',
    'termsBody2':
        'Appointments depend on therapist availability. Please arrive on time and contact support if you need to make a change.',
    'termsSection3': 'Account security',
    'termsBody3':
        'Keep your PIN private. You are responsible for activity performed through your account.',
    'termsSection4': '1.4 Payment Policy',
    'termsBody4':
        'Down payments must be made before a reservation is confirmed. Remaining payments may be completed at the clinic or through available digital payment methods. Applicable payment fees are the User\'s responsibility and are shown before confirmation. Transactions are processed by licensed third-party payment providers.',
    'termsSection5': '1.5 Rescheduling and Cancellation Policy',
    'termsBody5':
        'Rescheduling may be requested no later than one day (24 hours) before the session. Confirmed reservations are non-refundable unless cancelled by Kedota. A missed appointment without timely rescheduling forfeits the down payment. Kedota may cancel or change a schedule in certain circumstances and will provide a full refund or free rescheduling.',
    'termsSection6': '1.6 Limitation of Liability',
    'termsBody6':
        'Kedota provides a platform connecting Patients with Therapist Partners and is not the definitive medical service provider. Therapy results may vary. Kedota is not responsible for losses caused by inaccurate or incomplete User information. In a medical emergency, contact the nearest emergency service and do not rely on the Application for emergency care.',
    'termsSection7': '1.7 Changes to the Terms',
    'termsBody7':
        'Kedota may change these Terms and Conditions at any time. Significant changes will be announced through the Application, and Users may be asked to agree to the updated terms before continuing to use the Application.',
    'termsSection8': '1.8 Governing Law',
    'termsBody8':
        'These Terms and Conditions are governed by the laws of the Republic of Indonesia. Disputes will first be resolved through discussion and, if no agreement is reached, according to applicable Indonesian law.',
    'privacyHeading': 'Privacy Policy',
    'privacyIntro':
        'This Privacy Policy explains how Kedota collects, uses, stores, and protects User personal data in accordance with Law Number 27 of 2022 on Personal Data Protection (PDP Law).',
    'privacySection1': '1.1 Data we collect',
    'privacyBody1': '''Identity Data
Full name, National Identity Number (NIK), date of birth, gender, phone number, and email address.

Health Data
Patient complaints, selected service categories, and notes and assessment results from Therapist Partners, including assessment scores and therapy history. This is specific personal data under the PDP Law and receives special protection.

Location Data
Address and location coordinates selected by the User for Home Care services.

Transaction Data
Reservation history, payment methods, and payment status. Payment card and bank account data are not stored by Kedota and are processed directly by our third-party payment provider.

Technical Data
Device information, application activity logs, and usage data for security and service improvement.''',
    'privacySection2': '1.2 Legal basis and purposes',
    'privacyBody2':
        '''We process your personal data based on your consent when registering and using the Application, and to perform the service contract between you and Kedota. Data is used to:

1. Process reservations, payments, and therapy services.
2. Store and display your therapy history and progress.
3. Send notifications about schedules, payments, and session results.
4. Improve service quality and Application security.
5. Fulfill legal obligations, including medical record keeping.''',
    'privacySection3': '1.3 Data storage and security',
    'privacyBody3':
        '''1. NIK and other sensitive data are masked by default in the Application interface and shown in full only at the User's explicit request.
2. We apply encryption and layered access controls to protect personal data from unauthorized access, alteration, or disclosure.
3. Access to Patient health data is limited to the Therapist Partner handling that Patient and authorized administrative personnel.
4. Data is stored while the User account is active and for a certain period after deactivation as required for legal and operational purposes, before permanent deletion or anonymization.''',
    'privacySection4': '1.4 Sharing data with third parties',
    'privacyBody4':
        'We do not sell your personal data. Data may be shared on a limited basis with payment providers to process transactions, Therapist Partners handling your therapy session to the extent relevant to the service, and authorized authorities when required by law.',
    'privacySection5': '1.5 Your rights as a data subject',
    'privacyBody5':
        'Under the PDP Law, you have the right to access and obtain a copy of your personal data, update or correct inaccurate data through the Application, request deletion or deactivation of your account, withdraw consent for certain processing, and submit objections or complaints about processing of your personal data.',
    'privacySection6': '1.6 Contact',
    'privacyBody6':
        'For questions, data access requests, or privacy complaints, contact us at info@kedota.com or through the Customer Support page in the Kedota Application.',
    'privacySection7': '1.7 Changes to this Privacy Policy',
    'privacyBody7':
        'We may update this Privacy Policy from time to time to reflect changes to our services or applicable regulations. Significant changes will be announced through the Application, and you may be asked to provide consent again before continuing to use the service.',
    'supportHeading': 'Questions or complaints?',
    'supportDesc':
        'Contact us for service questions, data access requests, or privacy complaints.',
    'supportService': 'Service questions',
    'supportServiceDesc': 'Questions about reservations and therapy services',
    'supportDataAccess': 'Data access requests',
    'supportDataAccessDesc': 'Request access to the personal data we store',
    'supportPrivacy': 'Privacy complaints',
    'supportPrivacyDesc': 'Report concerns about personal data processing',
    'supportEmail': 'Data protection email',
    'supportEmailPlaceholder': 'info@kedota.com',
    'supportOtherQuestionsTitle': 'Have other questions?',
    'supportOtherQuestionsDesc': 'Just ask our virtual assistant!',
    'supportStartChatBtn': 'Start Chat',
    'operatingHours': 'Operating hours',
    'weekdayHours': 'Monday - Friday',
    'saturdayHours': 'Saturday',
    'sundayHours': 'Sunday',
    'closed': 'Closed',
    'contact': 'Contact',
    'whatsapp': 'WhatsApp',
    'whatsappOpenFailed': 'Unable to open WhatsApp.',

    // ── Hardcoded string fixes ──────────────────────────────────────────
    // sign_in_screen
    'welcomeAt': 'Welcome to',
    'phoneHint': '8XX-XXXX-XXXX',
    'signInWithGoogle': 'Google',
    'signInWithApple': 'Apple',
    'countryCode': '+62',
    // reservation_flow_screen
    'paymentDeadlineReminder':
        'Complete your payment before the specified deadline.',
    'stepOf': '{current} / {total}',
    'homeCareCity': 'Home Care {city}',
    // ai_chat_screen
    'aiChatTitle': 'Virtual Assistant',
    'aiChatHeaderBrand': 'Kedota Care',
    'aiChatHeaderRole': 'Virtual Assistant',
    'aiChatMenuTitle': 'Virtual Assistant (AI)',
    'aiChatMenuDesc': 'Ask about prices, services, and your schedule, 24/7',
    'aiChatBanner':
        'Answered automatically by AI, not a medical diagnosis. In an emergency, go to the ER right away.',
    'aiChatGreeting': 'Hi! How can I help?',
    'aiChatGreetingDesc':
        'Ask about package prices, branch locations, or your therapy schedule.',
    'aiChatSuggestionPrice': 'How much is a therapy package?',
    'aiChatSuggestionSchedule': 'When is my next session?',
    'aiChatSuggestionLocation': 'Where are the Kedota branches?',
    'aiChatInputHint': 'Type a message',
    'aiChatSend': 'Send',
    'aiChatNewConversation': 'New conversation',
    'aiChatTyping': 'The assistant is typing',
    'aiChatTapToRetry': 'Tap to retry.',
    'aiChatActionBooking': 'Book a Session',
    'aiChatActionWhatsApp': 'Chat with CS on WhatsApp',
    'aiChatWhatsAppPrefill':
        'Hello Kedota, I would like to talk to Customer Service. (from the app)',
    'aiChatWhatsAppFailed': 'WhatsApp could not be opened.',
    'aiChatErrorRateLimited':
        'Too many messages. Try again in {seconds} seconds.',
    'aiChatErrorInProgress':
        'Your previous message is still being answered. Try again shortly.',
    'aiChatErrorTimeout': 'The assistant took too long to answer.',
    'aiChatErrorUnavailable':
        'The assistant is unavailable right now. Try again later or chat with CS on WhatsApp.',
    'aiChatErrorNetwork': 'No internet connection.',
    'aiChatErrorSession': 'Your session has ended. Please sign in again.',
    'aiChatErrorInactive': 'Your account is not active.',
    'aiChatErrorGeneric': 'Message not sent.',
    'aiChatConsentTitle': 'Before you start',
    'aiChatConsentBody':
        'Your questions are processed by a third-party AI service and saved as chat history. Do not send your ID number, bank details, or other sensitive data. AI answers are not a medical diagnosis.',
    'aiChatConsentAccept': 'I Understand',
    // settle_payment_screen
    'currencyPrefix': 'Rp',
    'paymentErrorGeneric': 'Payment failed. Please try again.',
    'paymentGroupQrisEwallet': 'QRIS & E-Wallet',
    'paymentGroupBank': 'Transfer Bank',
    'paymentGroupCard': 'Credit / Debit Card',
    // history_screen
    'defaultTherapistName': 'Kedota Therapist',
    'defaultServiceType': 'Home Care',
    'defaultTime': '- WIB',
    // home_screen therapist specializations
    'specGeneralPhysio': 'Home Care · General Physiotherapy',
    'specPostOpRehab': 'Clinic · Post-Surgery Rehabilitation',
    'specSportsPhysio': 'Home Care · Sports Physiotherapy',
    'specRelaxation': 'Wellness · Relaxation Therapy',
    // edit_profile_screen gender constants
    'genderMaleValue': 'Laki-laki',
    'genderFemaleValue': 'Perempuan',
  },
  AppLanguage.id: {
    'language': 'Bahasa',
    'skip': 'Lewati',
    'back': 'Kembali',
    'next': 'Lanjut',
    'getStarted': 'Masuk',
    'welcomeTo': 'Pesan Jadwal',
    'kedotaPhysiotherapy': 'Tanpa Ribet!',
    'onboardingWelcomeDesc':
        'Atur jadwal konsultasi dengan gampang dan efisien!',
    'recoveryWith': 'Pantau Kesehatan',
    'guidance': 'Lebih Mudah',
    'onboardingRecoveryDesc': 'Monitor perkembangan vital-mu secara real-time.',
    'startYour': 'Perawatan Medis',
    'journey': 'Dirumah Anda',
    'onboardingJourneyDesc':
        'Atur jadwal untuk melakukan perawatan medis dirumah.',
    'tagline': 'Kenyamanan Anda, kepedulian kami',
    'splashTitle': 'Kedota',
    'splashSubtitle': 'Physiotherapy',
    'splashTagline': 'Kenyamanan Anda, kepedulian kami',
    'welcomeToSignIn': 'Selamat datang di\nAplikasi ',
    'physiotherapyApp': ' Physiotherapy',
    'signInSubtitle':
        'Silakan masuk ke akun Anda atau daftar sekarang untuk memulai perjalanan bersama kami.',
    'phoneNumber': '8XX-XXXX-XXXX',
    'phoneLabel': 'No. Telepon',
    'enterPin': 'Masukkan PIN 6 digit',
    'continuePhone': 'Lanjut dengan Nomor Telepon',
    'orContinueWith': 'atau masuk dengan',
    'continueGoogle': 'Google',
    'continueApple': 'Apple',
    'dontHaveAccount': 'Belum punya akun? ',
    'signUp': 'Daftar',
    'signIn': 'Masuk',
    'tryAgainSeconds': 'Coba lagi dalam {seconds} detik',
    'accountLocked': 'Akun terkunci sementara',
    'enterPhoneError': 'Masukkan nomor telepon Anda',
    'validPhoneError': 'Masukkan nomor telepon Indonesia yang valid',
    'numberNotRegistered': 'Nomor ini belum terdaftar. Silakan daftar dulu.',
    'enterSixPinError': 'Masukkan PIN 6 digit',
    'tooManyAttempts': 'Terlalu banyak percobaan PIN gagal. {time}.',
    'lockedAlert':
        'Terlalu banyak percobaan PIN gagal. Akun Anda terkunci sementara selama 5 menit. Peringatan keamanan telah dikirim ke {phone}.',
    'wrongPin': 'PIN salah. Sisa {attempts} percobaan.',
    'createAccount': 'Buat Akun',
    'createAccountSubtitle':
        'Daftarkan akun Anda dengan satu langkah modern dan aman.',
    'phoneExample': 'Contoh: 8XX-XXXX-XXXX',
    'continue': 'Lanjut',
    'or': 'ATAU',
    'alreadyHaveAccount': 'Sudah punya akun? ',
    'phoneRequiredPeriod': 'Masukkan nomor telepon Anda.',
    'invalidPhoneFormat': 'Format nomor telepon tidak valid.',
    'phoneAlreadyRegistered': 'Nomor telepon ini sudah terdaftar.',
    'phoneAlreadyRegisteredDesc':
        'Nomor ini sudah terhubung ke akun lain. Gunakan nomor lain atau masuk dengan akun yang sudah terdaftar.',
    'signInOrUseAnother': 'Silakan masuk ke akun Anda atau gunakan nomor lain.',
    'useAnotherNumber': 'Gunakan Nomor Lain',
    'socialSignInSuccess':
        '{provider} berhasil masuk. Silakan lengkapi profil Anda.',
    'fullNameRequired': 'Nama lengkap wajib diisi.',
    'invalidEmail': 'Format email tidak valid.',
    'birthDateRequired': 'Tanggal lahir wajib diisi.',
    'gender': 'Jenis Kelamin',
    'male': 'Laki-laki',
    'female': 'Perempuan',
    'cameraPermissionTitle': 'Izin Kamera Diperlukan',
    'cameraPermissionDesc': 'Izinkan akses kamera untuk mengambil foto profil.',
    'cameraPermissionSettingsDesc':
        'Akses kamera diblokir. Aktifkan melalui pengaturan HP Anda.',
    'openSettings': 'Buka Pengaturan',
    'notificationDisabledTitle': 'Notifikasi diblokir di pengaturan HP',
    'notificationDisabledBody':
        'Aktifkan izin notifikasi di Pengaturan HP agar notifikasi dapat diterima.',
    'openSettingsShort': 'Buka',
    'disableNotificationsTitle': 'Matikan Notifikasi?',
    'disableNotificationsBody':
        'Untuk mematikan notifikasi, buka Pengaturan HP dan nonaktifkan notifikasi untuk aplikasi ini.',
    'notificationPermissionTitle': 'Izin Notifikasi Diperlukan',
    'notificationPermissionBody':
        'Izin notifikasi ditolak. Buka Pengaturan HP untuk mengaktifkannya secara manual.',
    'painScore': 'Skor Nyeri',
    'painScaleDropdown': 'Skala Nyeri',
    'painLevel': 'Tingkat Kesakitan',
    'session': 'Sesi',
    'downloadQr': 'Unduh QR',
    'qrisDownloadSuccess': 'Gambar QR berhasil disimpan.',
    'qrisDownloadFailed': 'Gambar QR gagal disimpan. Silakan coba lagi.',
    'retry': 'Coba Lagi',
    'homeVisitAddress': 'Kunjungan ke Rumah',
    'onboardingTitle1': 'Optimalkan Pemulihan Gerakmu',
    'onboardingDesc1':
        'Aplikasi Kedota bantu pulihkan fungsi\ngerakmu dengan maksimal.',
    'onboardingTitle2': 'Progres yang Terukur!',
    'onboardingDesc2':
        'Kami pantau progres terapimu dan\nberikan program pemulihan yang tepat.',
    'onboardingTitle3': 'Buat Janji Temu!',
    'onboardingDesc3': 'Atur Janji Temu dengan Gampang dan\nEfisien!',
    'notificationTherapyTitle': 'Jadwal Fisioterapi Besok',
    'notificationTherapyBody':
        'Jangan lupa jadwal sesi terapi Anda besok jam 10:00 WIB di Klinik Pusat.',
    'notificationJustNow': 'Baru saja',
    'notificationMinutesAgo': '{minutes} menit yang lalu',
    'notificationProfileTitle': 'Update Profil Berhasil',
    'notificationReservationTitle': 'Janji Temu Berhasil Dipesan',
    'notificationReservationBody':
        'Janji temu {service} pada {date} pukul {time} berhasil dipesan.',
    'welcomeNotificationTitle': 'Selamat Datang di Kedota',
    'welcomeNotificationBody':
        'Selamat datang! Pasien baru mendapat diskon 10% untuk reservasi Klinik di Malang.',
    'notificationScreenTitle': 'Notifikasi',
    'markNotificationsRead': 'Tandai sudah dibaca',
    'notificationsMarkedRead': 'Semua notifikasi sudah dibaca',
    'noNotifications': 'Belum ada notifikasi.',
    'notificationProfileBody':
        'Data profil Anda telah berhasil diperbarui ke sistem kami.',
    'notificationHoursAgo': '{hours} jam yang lalu',
    'notificationPromoTitle': 'Promo Spesial 20%',
    'notificationPromoBody':
        'Dapatkan diskon 20% untuk paket terapi punggung. Berlaku hingga akhir bulan!',
    'notificationYesterday': 'Kemarin',
    'notificationDaysAgo': '{days} hari yang lalu',
    'notificationTestTitle': 'Halo dari Kedota!',
    'notificationTestBody':
        'Ini adalah contoh notifikasi langsung dari aplikasi Anda.',
    'otherGender': 'Lainnya',
    'genderRequired': 'Jenis kelamin wajib dipilih.',
    'pinEmpty': 'PIN tidak boleh kosong.',
    'pinNumbersOnly': 'PIN hanya boleh berisi angka.',
    'pinSixDigits': 'PIN harus 6 digit.',
    'pinMismatch': 'Konfirmasi PIN tidak cocok.',
    'registrationSuccessfulToast': 'Registrasi berhasil.',
    'completeProfile': 'Lengkapi Profil Anda',
    'completeProfilePhone': 'Lengkapi detail Anda sebelum melanjutkan.',
    'completeProfileSocial':
        'Detail Anda sudah terisi otomatis. Silakan periksa dan lanjutkan.',
    'completeProfileMessage': 'Silakan lengkapi profil Anda untuk melanjutkan.',
    'fullName': 'Nama Lengkap',
    'email': 'Email',
    'birthDate': 'Tanggal Lahir',
    'createPin': 'Buat PIN',
    'createPinDesc':
        'Buat PIN 6 digit untuk melindungi akun Anda. PIN ini akan digunakan sebagai lapisan keamanan tambahan.',
    'confirmPinDesc': 'Masukkan kembali 6 digit PIN yang baru saja Anda buat.',
    'pin': 'PIN',
    'confirmPin': 'Konfirmasi PIN',
    'savePin': 'Simpan PIN',
    'registrationSuccessful': 'Registrasi Berhasil',
    'registrationSuccessDesc':
        'Akun Anda telah dibuat. Anda akan diarahkan ke halaman Masuk.',
    'goToSignIn': 'Ke Halaman Masuk',
    'otpInvalid': 'Kode OTP tidak sesuai silakan coba lagi.',
    'registerAccountTitle': 'Daftar Akun',
    'registerAccountDesc':
        'Pastikan informasi dibawah ini sesuai dengan identitas resmi Anda.',
    'cancelRegistrationTitle': 'Batalkan Pendaftaran?',
    'cancelRegistrationDesc':
        'Apakah Anda yakin ingin keluar? Data yang telah diisi tidak akan tersimpan.',
    'continueRegistration': 'Lanjutkan',
    'exitRegistration': 'Keluar',
    'pinCreated': 'PIN dibuat: {pin}',
    'verifyEmailTitle': 'Verifikasi Email Anda',
    'didntReceiveOtp': 'Tidak menerima OTP?',
    'skipBtn': 'Lewati',
    'verify': 'Verifikasi',
    'sentCode': 'Kami mengirim kode 4 digit ke {phone}.',
    'enterOtp': 'Masukkan OTP',
    'otpExpires': 'OTP kedaluwarsa dalam {seconds} detik',
    'otpExpired': 'OTP kedaluwarsa. Silakan kirim ulang OTP.',
    'verifyOtp': 'Verifikasi OTP',
    'enterOtpSentTo':
        'Masukkan 4 digit kode OTP yang telah dikirimkan ke nomor ',
    'resendIn': 'Kirim Ulang Dalam ',
    'otpSentTitle': 'Kode OTP Dikirim',
    'otpResent': 'OTP berhasil dikirim ulang.',
    'resendOtp': 'Kirim Ulang OTP (WhatsApp)',
    'resendOtpSms': 'Kirim lewat SMS saja',
    'otpResentSms': 'OTP berhasil dikirim via SMS.',
    'midtransPayInBrowser': 'Buka Halaman Pembayaran',
    'midtransWaitingPayment': 'Menunggu konfirmasi pembayaran...',
    'sendOtp': 'Kirim OTP',
    'continueBtn': 'Lanjut',
    'verifyAndContinue': 'Verifikasi & Lanjut',
    'emailNotVerifiedYet': 'Masukkan OTP yang telah dikirim ke email Anda terlebih dahulu.',
    'forgotPin': 'Lupa PIN',
    'enterPhoneNumberTitle': 'Masukkan No. Telepon',
    'forgotPinDesc':
        'Kami akan mengirimkan kode OTP ke nomor Anda untuk verifikasi sebelum membuat PIN baru.',
    'resetPin': 'Reset PIN',
    'pinResetSent': 'Petunjuk reset PIN telah dikirim ke telepon Anda.',
    'welcome': 'Selamat Datang',
    'unregisteredDialogContent':
        'Nomor telepon ini belum terdaftar. Apakah Anda ingin mendaftar sekarang?',
    'googleAccountNotRegistered':
        'Akun Google ini belum terdaftar. Silakan daftar dulu.',
    'googleUnregisteredDialogContent':
        'Akun Google ini belum terdaftar. Apakah Anda ingin mendaftar sekarang?',
    'continueSignUp': 'Lanjut Daftar',
    'phoneNotRegisteredOrIncomplete':
        'Nomor belum terdaftar atau belum melengkapi profil.',
    'wrongPinOrSignInFailed': 'PIN salah atau gagal masuk.',
    'signInFailedTitle': 'Gagal Masuk',
    'appleSignInFailed': 'Apple Sign-In gagal',
    'enterPinDesc': 'Masukkan 6 digit PIN Anda.',
    'signedInSuccessfully': 'Berhasil masuk',
    'noInternetTitle': 'Tidak Ada Koneksi Internet',
    'noInternetSubtitle': 'Tolong Periksa Koneksi Internet Anda',
    'noInternetStatusBadge': 'Koneksi Terputus',
    'checkingConnection': 'Memeriksa koneksi...',
    'checkConnectionTip':
        'Pastikan Wi-Fi atau data seluler Anda aktif dan Mode Pesawat mati.',
    'serverDownTitle': 'Server Sedang Gangguan',
    'serverDownSubtitle':
        'Server kami sedang mengalami kendala teknis atau dalam pemeliharaan.',
    'serverDownTip':
        'Kami sedang berupaya memperbaikinya secepat mungkin. Silakan coba beberapa saat lagi.',
    'serverStatusBadge': 'Gangguan Teknis',
    'pullToRefreshHint': 'Tarik ke bawah untuk memeriksa ulang',
    'retryConnection': 'Coba Hubungkan Kembali',
    'reviewPromptTitle': 'Bagaimana Sesi Terapi Anda?',
    'reviewPromptBody':
        'Beri nilai dan ulasan sesi bersama {therapist} untuk membantu kami menjaga kualitas layanan.',
    'therapistOnTheWayTitle': 'Terapis Menuju ke Lokasi',
    'therapistOnTheWayBody':
        'Fisioterapis {therapist} sedang dalam perjalanan ke lokasi Anda untuk sesi Home Care.',
    'therapistArrivedTitle': 'Terapis Telah Tiba',
    'therapistArrivedBody':
        'Fisioterapis {therapist} sudah sampai di alamat Anda.',
    'exerciseNotesTitle': 'Panduan Pemulihan Baru',
    'exerciseNotesBody':
        '{therapist} telah menambahkan panduan latihan mandiri untuk pemulihan Anda.',
    'followUpReminderTitle': 'Lanjutkan Pemulihan Anda',
    'followUpReminderBody':
        'Jaga perkembangan terapi tetap optimal! Yuk jadwalkan sesi fisioterapi lanjutan Anda.',
    'securityAlertPinFailedTitle': 'Peringatan Keamanan Akun',
    'securityAlertPinFailedBody':
        'Terdeteksi kegagalan PIN berulang kali. Akun Anda telah dikunci sementara demi keamanan.',
    'securityAlertContactChangedTitle': 'Kontak Akun Berhasil Diperbarui',
    'securityAlertContactChangedBody':
        'Kontak terdaftar pada akun Anda baru saja berhasil diperbarui.',
    'weeklyHealthTipTitle': 'Kedota Care: Cek Postur Tubuh',
    'weeklyHealthTipBody':
        'Sudah duduk lama? Lakukan peregangan leher dan bahu selama 3 menit untuk cegah kram dan pegal.',
    'weeklyHealthTipTitle_0': 'Kedota Care: Cek Postur Tubuh',
    'weeklyHealthTipBody_0':
        'Sudah duduk lama? Lakukan peregangan leher dan bahu selama 3 menit untuk cegah kram dan pegal.',
    'weeklyHealthTipTitle_1': 'Kedota Care: Redakan Pinggang Kaku',
    'weeklyHealthTipBody_1':
        'Hindari duduk membungkuk. Berdirilah sejenak, letakkan tangan di pinggang dan dorong panggul perlahan ke depan.',
    'weeklyHealthTipTitle_2': 'Kedota Care: Posisi Tidur Nyaman',
    'weeklyHealthTipBody_2':
        'Jika tidur menyamping, selipkan bantal di antara kedua lutut agar posisi tulang belakang dan pinggul tetap lurus.',
    'weeklyHealthTipTitle_3': 'Kedota Care: Istirahatkan Tubuh & Mata',
    'weeklyHealthTipBody_3':
        'Setiap 20 menit bekerja di depan layar, pandang objek berjarak 6 meter selama 20 detik dan tarik bahu ke belakang.',
    'weeklyHealthTipTitle_4': 'Kedota Care: Cara Angkat Beban Aman',
    'weeklyHealthTipBody_4':
        'Saat mengambil barang berat dari lantai, tekuk lutut Anda dan jaga punggung tetap tegak untuk hindari cedera saraf.',
    'weeklyHealthTipTitle_5': 'Kedota Care: Regangkan Pergelangan Tangan',
    'weeklyHealthTipBody_5':
        'Sering mengetik atau scroll HP? Luruskan tangan ke depan dan tekuk telapak tangan ke atas & bawah selama 15 detik.',
    'weeklyHealthTipTitle_6': 'Kedota Care: Jaga Kelenturan Sendi',
    'weeklyHealthTipBody_6':
        'Jangan lupa cukup minum air putih! Hidrasi yang cukup menjaga bantalan sendi (kartilago) tetap lentur dan sehat.',
    'otpLimitTitle': 'Batas Permintaan OTP!',
    'otpLimitSubtitle':
        'Mohon tunggu {seconds} detik sebelum meminta kode OTP kembali.',
    'verificationLimitTitle': 'Verifikasi Melebihi Batas',
    'verificationLimitSubtitle':
        'Mohon tunggu {seconds} detik untuk verifikasi ulang.',
    'pinLimitTitle': 'Batas Permintaan PIN.',
    'pinLimitSubtitle': 'Mohon tunggu {seconds} detik untuk memasukkan PIN.',
    'dormantAccountTitle': 'Akun Tidak Aktif > 60 Hari',
    'dormantAccountSubtitle':
        'Akun Anda telah tidak aktif lebih dari 60 hari. Demi keamanan, OTP akan dikirimkan ke email terdaftar Anda.',
    'sentEmailCode': 'Kami mengirim kode 4 digit ke email {email}.',
    'continueEmail': 'Lanjut ke OTP Email',
    'createNewPin': 'Buat PIN Baru',
    'createNewPinDesc': 'Masukkan 6 digit PIN baru untuk akun Anda.',
    'forgotPinTitle': 'Lupa PIN',
    'otpVerificationTitle': 'Verifikasi OTP',
    'infoTitle': 'Informasi',
    'successTitle': 'Berhasil',
    'termsRequired': 'Silakan menyetujui syarat dan ketentuan yang berlaku.',
    'confirmNewPin': 'Konfirmasi PIN Baru',
    'changePinTitle': 'Ganti PIN',
    'changePinOldSubtitle': 'Masukkan 6 digit PIN lama anda.',
    'changePinNewSubtitle': 'Buat pin baru yang mudah di ingat.',
    'changePinConfirmSubtitle': 'Konfirmasi pin yang baru saja anda buat',
    'pinUpdatedSuccessTitle': 'PIN Berhasil Diperbarui',
    'pinUpdatedSuccessDesc':
        'PIN Anda telah berhasil diperbarui. Silakan masuk menggunakan PIN baru Anda.',
    'wait30Seconds': 'Tunggu {seconds} detik...',
    'changePinAvailableIn': 'Tersedia lagi dalam {seconds} detik',
    'verifyBirthDateTitle': 'Verifikasi Tanggal Lahir',
    'verifyBirthDateDesc':
        'Silakan pilih tanggal lahir Anda untuk memverifikasi identitas akun.',
    'selectBirthDateHint': 'dd/mm/yyyy',
    'selectBirthDateError': 'Silakan pilih tanggal lahir Anda terlebih dahulu.',
    'birthDateMismatchError':
        'Tanggal lahir tidak sesuai. Silakan tunggu 3 detik untuk mencoba lagi.',
    'confirmPinMismatchError':
        'PIN konfirmasi tidak cocok. Silakan buat ulang.',
    'sameAsOldPinError': 'PIN baru tidak boleh sama dengan PIN lama.',
    'sameAsOldPinAttemptError':
        'PIN tidak boleh sama dengan PIN lama. Sisa {attempts} percobaan.',
    'googleProfileTitle': 'Lengkapi Profil Google',
    'googleProfileDesc':
        'Data akun Google Anda terisi otomatis. Silakan periksa atau ubah, lalu buat PIN 6-digit Anda.',
    'saveAndContinue': 'Simpan & Masuk',
    'googleAccount': 'Akun Google',
    'cancel': 'Batal',
    'continueText': 'Lanjut',
    'pleaseSignUpFirst': 'Silakan melakukan pendaftaran terlebih dahulu.',
    'profileCompletedTitle': 'Profil Berhasil Dilengkapi',
    'profileCompletedSubtitle':
        'Selamat datang! Akun Google Anda telah siap digunakan.',
    'resetPinFailed': 'Gagal mereset PIN. Silakan coba lagi.',
    'saveProfileFailed': 'Gagal menyimpan profil. Silakan coba lagi.',
    'successfullyLoggedIn': 'Anda berhasil login!',
    'googleVerifiedEnterPin': 'Google terverifikasi. Masukkan PIN Anda.',
    'googleSignInFailed': 'Google sign-in gagal',
    'phoneVerified': 'Telepon Terverifikasi',
    'completeYourProfile': 'Lengkapi Profil Anda',
    'phoneProfileDesc':
        'Nomor telepon Anda telah terverifikasi. Sekarang lengkapi informasi profil Anda.',
    'fullNameExample': 'Contoh: Budi Santoso',
    'emailRequired': 'Email wajib diisi.',
    'validEmailError': 'Silakan masukkan alamat email yang valid.',
    'accountCreatedTitle': 'Akun Berhasil Dibuat',
    'accountCreatedSubtitle': 'Selamat datang! Akun Anda telah siap digunakan.',
    'accountCreatedCountdown':
        'Bersiaplah, dalam %s detik Anda akan menuju halaman utama petualangan baru!',
    'emailAlreadyRegistered':
        'Email ini sudah terdaftar. Silakan gunakan email lain atau login.',
    'emailAlreadyUsedTitle': 'Email Sudah Terdaftar',
    'emailAlreadyUsedByPhone':
        'Email ini sudah digunakan untuk akun yang terdaftar via nomor telepon. Silakan login menggunakan nomor telepon Anda.',
    'loginWithPhone': 'Login dengan Nomor Telepon',
    'accountExistsTitle': 'Akun Sudah Ada',
    'accountExistsByPhone':
        'Email ini sudah terhubung dengan akun yang terdaftar via nomor telepon {phone}. Silakan login dengan nomor telepon Anda terlebih dahulu.',

    // ── Home screen ──────────────────────────────────────────────────────
    'greetingMorning': 'Selamat Pagi',
    'greetingAfternoon': 'Selamat Siang',
    'greetingEvening': 'Selamat Sore',
    'greetingNight': 'Selamat Malam',
    'searchHint': 'Cari layanan atau terapis…',
    'upcomingAppointment': 'Janji Temu Mendatang',
    'seeAll': 'Lihat semua',
    'ourServices': 'Layanan Kami',
    'rehabProgress': 'Progress Rehabilitasi',
    'noRehabDataYet': 'Belum Ada Progres Rehabilitasi',
    'welcomeGreeting': 'Selamat Datang!',
    'independentTasks': 'Target & Tugas Mandiri',
    'taskStretch': 'Peregangan Otot Punggung',
    'taskLatihanOtot': 'Latihan Otot Inti',
    'taskPanggul': 'Latihan Kemiringan Panggul',
    'taskJalan': 'Jalan Kaki Santai',
    'detail': 'Detail',
    'popularSearch': 'Pencarian Populer',
    'noResultFor': 'Tidak ada hasil untuk',
    'serviceCat': 'Layanan',
    'therapistCat': 'Terapis',
    'tipsCat': 'Tips',
    'homeCare': 'Home Care',
    'homeCareDesc': 'Terapi di rumah Anda',
    'promoNewPatientTag': 'PROMO PASIEN BARU',
    'promoNewPatientTitle': 'Diskon 30%!',
    'promoNewPatientSubtitle': 'Hanya untuk Pengguna Baru',
    'promoWhatsAppTag': 'LAYANAN GRATIS',
    'promoWhatsAppTitle': 'Konsultasi Gratis via\nWhatsApp',
    'promoWhatsAppSubtitle': 'Semua Cabang',
    'promoTickerPackage': 'Promo 2x Sesi Hanya 185.000',
    'promoTickerConsultation': 'Konsultasi Gratis via WhatsApp',
    'promoClaim': 'Klaim',
    'klinik': 'Klinik',
    'klinikDesc': 'Kunjungi klinik fisioterapi kami',
    'rehab': 'Rehabilitasi',
    'rehabDesc': 'Program pemulihan gerak tubuh',
    'wellness': 'Wellness',
    'wellnessDesc': 'Perawatan kebugaran & relaksasi',
    'tipsStretch': 'Peregangan Sebelum Sesi',
    'tipsStretchBody': 'Lakukan peregangan 10 menit untuk hasil optimal',
    'tipsWater': 'Minum Air yang Cukup',
    'tipsWaterBody': 'Hidrasi membantu pemulihan otot lebih cepat',
    'tipsRest': 'Istirahat Teratur',
    'tipsRestBody': 'Tidur 7–8 jam mempercepat proses rehabilitasi',
    'appointmentLabel': 'Home Care · Marvin McKinney',
    'appointmentDate': 'Selasa, 18 Agu · 11:00 – 12:00',
    'bookNow': 'Pesan Sekarang',
    'weeklyProgress': 'Progress Mingguan',
    'sessions': 'sesi',
    'tipsTitle': 'Tips Hari Ini',

    // ── History screen ───────────────────────────────────────────────────
    'historyTitle': 'Riwayat',
    'historySubtitle': 'Riwayat jadwal terapi Anda',
    'refreshHistory': 'Muat ulang riwayat janji temu',
    'filterAll': 'Semua',
    'filterUpcoming': 'Mendatang',
    'filterDone': 'Selesai',
    'filterCancelled': 'Dibatalkan',
    'filterNoShow': 'Tidak Hadir',
    'sortLabel': 'Urutkan',
    'sortNewest': 'Terbaru',
    'sortOldest': 'Terlama',
    'sortByDate': 'Per Tanggal',
    'upcomingAppointmentSection': 'Janji Temu Mendatang',
    'previousHistory': 'Riwayat Sebelumnya',
    'statusUpcoming': 'Mendatang',
    'statusDone': 'Selesai',
    'statusExpired': 'Batas Waktu',
    'statusCancelled': 'Dibatalkan',
    'reschedule': 'Jadwal Ulang',
    'cancel2': 'Batalkan',
    'noAppointments': 'Tidak ada janji temu',
    'filterDate': 'Tanggal',
    'buatJanjiTemu': 'Buat Janji Temu',
    'terapisLabel': 'Terapis:',
    'lihatDetail': 'Lihat Detail',
    'noHistoryLabel': 'Tidak ada riwayat janji temu.',
    'reservationTitle': 'Janji Temu Kedota',
    'reservationStagePatient': 'Data Diri Pasien',
    'reservationStageSchedule': 'Pilih Jadwal dan Layanan',
    'reservationStageSession': 'Pilih Sesi',
    'reservationStagePayment': 'Metode Pembayaran',
    'reservationForWho': 'Reservasi ini untuk siapa?',
    'reservationForSelf': 'Reservasi Mandiri',
    'reservationForOther': 'Reservasi Orang Lain',
    'reservationPatientData': 'Data Diri Pasien',
    'reservationPatientDataDesc': 'Periksa atau ubah data pasien.',
    'reservationNik': 'Nomor NIK',
    'reservationMedicalCode': 'Kode Nomor Medis',
    'reservationFullName': 'Nama Lengkap',
    'reservationGender': 'Jenis Kelamin',
    'reservationBirthDate': 'Tanggal Lahir',
    'reservationPhone': 'Nomor Telepon',
    'reservationComplaint': 'Keluhan Pasien',
    'reservationComplaintHint': 'Masukkan detail keluhan',
    'reservationComplaintMinLength': 'Jelaskan keluhan minimal 10 karakter.',
    'reservationClinic': 'Pilih Klinik',
    'therapistDefault': 'Terapis Kedota',
    'openClinicMap': 'Arahkan ke Google Maps',
    'reservationService': 'Pilih Layanan',
    'reservationDate': 'Pilih Jadwal',
    'reservationTimeUnavailable':
        'Jam janji temu ini baru saja diambil. Silakan pilih jam lain.',
    'reservationTime': 'Pilih Jam',
    'reservationAddress': 'Alamat',
    'reservationAddressHint': 'Otomatis dari data alamat',
    'reservationHomeCareAddressHint': 'Masukkan atau pilih alamat Home Care',
    'reservationHomeCareLocation': 'Pilih Lokasi Home Care',
    'reservationSundayClosed': 'Reservasi tidak tersedia pada hari Minggu.',
    'reservationMapTitle': 'Pilih Lokasi di Peta',
    'reservationMapHint': 'Geser dan perbesar peta untuk melihat lokasi.',
    'reservationMapExpand': 'Perbesar peta',
    'reservationCopyAccount': 'Salin nomor rekening',
    'reservationCopyShort': 'Salin',
    'reservationAccountCopied': 'Nomor rekening berhasil disalin',
    'reservationAmountCopied': 'Nominal pembayaran berhasil disalin',
    'reservationQrisStep1':
        'Buka aplikasi bank atau e-wallet, lalu pilih Scan QR.',
    'reservationQrisStep2': 'Pindai QR di atas dan periksa nominal pembayaran.',
    'reservationQrisStep3':
        'Konfirmasi pembayaran dan simpan bukti transaksi berhasil.',
    'reservationWalletStep1': 'Buka aplikasi e-wallet yang dipilih.',
    'reservationWalletStep2':
        'Pilih Bayar atau Transfer, lalu masukkan nominal di atas.',
    'reservationWalletStep3':
        'Konfirmasi dengan PIN dan simpan bukti pembayaran.',
    'reservationBankMbca': 'Pembayaran via myBCA',
    'reservationBankBniApp':
        'Pembayaran via wondr by BNI / BNI Mobile Banking',
    'reservationBankBriApp': 'Pembayaran via BRImo',
    'reservationBankMandiriApp': "Pembayaran via Livin' by Mandiri",
    'reservationBankPermataApp':
        'Pembayaran via PermataME / PermataMobile X',
    'reservationBankIbanking': 'Pembayaran via iBanking',
    'reservationBankAtm': 'Pembayaran via ATM',
    'reservationBankStep1':
        'Pilih Transfer, lalu buka menu rekening bank atau virtual account.',
    'reservationBankStep2':
        'Masukkan nomor rekening di atas dan periksa nominal pembayaran.',
    'reservationBankStep3': 'Konfirmasi transaksi dan simpan bukti pembayaran.',
    'reservationCardForm': 'Formulir Kartu Kredit / Debit',
    'reservationCardInstructions': 'Cara Pembayaran',
    'reservationCardholderHint': 'NAMA SESUAI KARTU',
    'reservationFieldRequired': 'Field Wajib Diisi',
    'reservationCardNumberInvalid': 'Masukkan nomor kartu yang valid',
    'reservationCardExpiryInvalid': 'Masukkan masa berlaku yang valid (MM/YY)',
    'reservationCardExpired': 'Kartu sudah kedaluwarsa',
    'reservationCardCvvInvalid':
        'CVV harus 3 digit, atau 4 digit untuk American Express',
    'reservationCardStep1':
        'Pastikan nomor kartu, masa berlaku, dan CVV benar.',
    'reservationCardStep2': 'Klik “Bayar Sekarang” di bawah.',
    'reservationCardStep3':
        'Anda akan diarahkan ke pop-up/halaman OTP bank.',
    'reservationCardStep4': 'Masukkan kode OTP yang dikirim melalui SMS.',
    'reservationScheduleHint':
        'Pilih klinik terdekat dan layanan yang tersedia.',
    'reservationUseCurrentLocation': 'Gunakan Lokasi Terkini',
    'reservationTherapistAvailability':
        'Bersedia Ketersediaan Terapis Wanita Maupun Pria',
    'reservationAvailabilityRequired':
        'Centang ketersediaan terapis sebelum melanjutkan.',
    'locationServiceDisabled': 'Aktifkan layanan lokasi terlebih dahulu.',
    'locationServiceDisabledTitle': 'Layanan Lokasi Nonaktif',
    'locationServiceDisabledDesc':
        'Silakan aktifkan GPS / Lokasi di perangkat Anda untuk menemukan lokasi terkini secara otomatis.',
    'locationPermissionTitle': 'Izin Lokasi Dibutuhkan',
    'locationPermissionDesc':
        'Kedota membutuhkan izin lokasi untuk menentukan titik kunjungan fisioterapi di rumah Anda.',
    'locationPermissionDenied': 'Izin lokasi diperlukan untuk menggunakan GPS.',
    'enableGpsBtn': 'Nyalakan GPS',
    'allowLocationBtn': 'Izinkan Lokasi',
    'locationPermissionDeniedForeverDesc':
        'Izin lokasi dinonaktifkan secara permanen. Silakan aktifkan izin lokasi melalui Pengaturan Aplikasi.',
    'locationUnavailable': 'Lokasi terkini tidak tersedia.',
    'locationBatterySaverWarning':
        'Gagal mendapatkan lokasi. Pastikan GPS aktif dan matikan mode Penghemat Baterai jika sedang aktif, atau pilih titik langsung di peta.',
    'reservationTherapistGender': 'Preferensi Jenis Kelamin Terapis',
    'reservationAnyGender': 'Bebas',
    'reservationFemale': 'Perempuan',
    'reservationPickPlace': 'Pilih Lokasi',
    'reservationPickService': 'Pilih Layanan',
    'reservationPickServiceFirst': 'Pilih lokasi terlebih dahulu',
    'reservationPickDateFirst': 'Pilih layanan terlebih dahulu',
    'reservationPickTimeFirst': 'Pilih tanggal terlebih dahulu',
    'reservationClinicLocation': 'Lokasi Klinik',
    'reservationMale': 'Laki-Laki',
    'reservationNext': 'Lanjut',
    'reservationBack': 'Kembali',
    'reservationChooseSession': 'Pilih Sesi',
    'reservationSessionUnit': 'Sesi',
    'reservationSessionHint': 'Pilih Layanan yang Kamu Mau!',
    'reservationSessionAndPaymentTitle': 'Pilih Sesi & Pembayaran',
    'reservationVoucherReferralLabel': 'Pilih Voucher / Referral',
    'reservationVoucherReferralHint': 'Masukkan Referral / Pilih Voucher',
    'reservationReferralHint': 'Masukkan Kode Referral',
    'reservationReferralInvalid': 'Kode referral tidak ditemukan.',
    'reservationReferralOwnCode': 'Tidak dapat memakai kode referral sendiri.',
    'reservationReferralApplied': 'Referral {code} (Diskon {pct}%)',
    'reservationInlineTotalCost': 'Total Biaya {price}',
    'reservationPaymentPlan': 'Jenis Pembayaran',
    'reservationPaymentPlanFull': 'Lunas',
    'reservationPaymentPlanDeposit': 'DP',
    'paymentPending': 'Belum Lunas',
    'remainingPayment': 'Sisa Pembayaran',
    'settlePayment': 'Lunasi Pembayaran',
    'paymentComingSoon': 'Fitur pelunasan akan segera tersedia.',
    'choosePaymentMethod': 'Pilih Metode Pembayaran',
    'bankTransfer': 'Transfer Bank',
    'cashPayment': 'Pembayaran Tunai di Klinik',
    'confirmPayment': 'Konfirmasi Pembayaran',
    'reservationOrderSummary': 'Rincian Pesanan',
    'reservationOrderPatient': 'Nama Pasien',
    'reservationOrderService': 'Layanan',
    'reservationOrderSessionCount': 'Jumlah Sesi',
    'reservationOrderDiscount': 'Diskon',
    'reservationOrderPrice': 'Harga',
    'reservationTaxAdminDisclaimer': '*Belum Termasuk PPN/Biaya Admin',
    'reservationPaymentSummary': 'Rincian Pembayaran',
    'reservationBasePrice': 'Biaya Sesi',
    'reservationTravelFee': 'Biaya Jarak',
    'reservationTotal': 'Total Biaya',
    'reservationDiscount': 'Diskon pasien baru',
    'reservationDiscountAmount': 'Nominal diskon',
    'reservationAmountDue': 'Total tagihan saat ini',
    'reservationPaymentDeadline':
        '*Maksimal pembayaran dilakukan 10 menit setelah memilih metode pembayaran.',
    'reservationChoosePayment': 'Pilih Metode Pembayaran',
    'reservationPaymentCash': 'Lunas',
    'reservationPaymentQris': 'QRIS',
    'reservationPaymentWallet': 'E-Wallet',
    'reservationPaymentBank': 'Transfer Bank',
    'reservationPaymentCard': 'Kartu Kredit',
    'reservationPaymentAvailable': 'Pilih metode pembayaran yang tersedia',
    'reservationPaymentQrisWallet': 'QRIS & E-Wallet',
    'reservationPaymentBankTransfer': 'Transfer Bank',
    'reservationPaymentCardDebit': 'Kartu Kredit / Debit',
    'reservationPaymentInstructionQris': 'Tata Cara Pembayaran QRIS',
    'reservationPaymentInstructionWallet': 'Tata Cara Pembayaran E - Wallet',
    'reservationPaymentAmount': 'Total Pembayaran',
    'reservationQrisDescription': 'Pindai kode QR di bawah ini menggunakan aplikasi e-wallet atau m-Banking favorit Anda untuk menyelesaikan pembayaran.',
    'paymentDeadlineBefore': 'Selesaikan Pembayaran Sebelum',
    'paymentDeadlineExpired': 'Waktu pembayaran sudah habis.',
    'paymentDeadlineRetry': 'Pilih kembali metode pembayaran untuk melanjutkan.',
    'paymentDeadlineRetryButton': 'Pilih Metode Pembayaran',
    'paymentSuccessAutoUpdate': 'Halaman ini akan otomatis diperbarui begitu pembayaran berhasil.',
    'reservationPaymentInstructionBank': 'Tata Cara Pembayaran Bank',
    'reservationPaymentInstructionCard':
        'Tata Cara Pembayaran Kartu Kredit',
    'reservationPayNow': 'Bayar Sekarang',
    'reservationVirtualAccount': 'Nomor Rekening Virtual',
    'reservationVirtualAccountShort': 'No. Rek/Virtual Account',
    'reservationCardholder': 'Nama Pemilik Kartu',
    'reservationCardNumber': 'Nomor Kartu',
    'reservationCardExpiry': 'Berlaku Hingga',
    'reservationCardCvv': 'CVV',
    'reservationPaymentHowTo': 'Cara Pembayaran',
    'reservationSuccess': 'Reservasi Berhasil Dibuat',
    'reservationSuccessDesc': 'Janji temu tersimpan dan menunggu pembayaran.',
    'reservationSaved': 'Reservasi tersimpan',
    'paymentSuccessTitle': 'Pembayaran Berhasil',
    'paymentSuccessDesc':
        'Reservasi Anda pada {date} di {clinic} sudah terkonfirmasi.',
    'paymentReturningHome':
        'Anda akan diarahkan ke Riwayat dalam {seconds} detik',
    'historyDetailTitle': 'Detail Riwayat',
    'addToCalendar': 'Tambah ke Kalender',
    'therapyAppointmentCalendarTitle': 'Janji Temu Terapi',
    'calendarAppointmentDetails': 'Janji temu fisioterapi Kedota',
    'calendarDateInvalid': 'Tanggal atau waktu janji temu tidak valid.',
    'calendarOpenFailed': 'Kalender tidak dapat dibuka.',
    'calendarPermissionRequired': 'Izin kalender diperlukan.',
    'calendarUnavailable': 'Tidak ada kalender yang dapat ditulis.',
    'calendarAdded':
        'Janji temu ditambahkan. Pengingat diatur 1 jam sebelumnya.',
    'patientData': 'Data Pasien',
    'detailSection': 'Detail',
    'patientName': 'Pasien Kedota',
    'emrCopied': 'EMR disalin',
    'bookingCode': 'Kode pemesanan',
    'bookingCodeCopied': 'Kode pemesanan disalin',
    'paymentPendingNotificationTitle': 'Pembayaran DP Belum Lunas',
    'paymentPendingNotificationBody': 'Silakan lunasi DP untuk janji temu pada',
    'notificationScheduleUpdatedTitle': 'Jadwal Berhasil Diperbarui',
    'notificationScheduleUpdatedBody':
        'Jadwal janji temu Anda telah diperbarui menjadi',
    'patientIdLabel': 'ID Pasien',
    'copyPatientId': 'Salin ID pasien',
    'patientIdCopied': 'ID pasien disalin',
    'patientComplaint': 'Keluhan Pasien',
    'clinicalNotesAfterSession': 'Catatan Klinis Pasca Sesi',
    'quantitativeAssessmentScore': 'Skor Assessment Kuantitatif',
    'notesAfterTherapistInput':
        '*Akan muncul setelah terapis menginput catatan',
    'progressMonitoringIndicator': 'Indikator Pemantauan Progres',
    'progressAfterTherapistInput':
        '*Akan muncul setelah terapis menginput progres',
    'expiredAppointmentTitle': 'Janji Temu Tidak Terpenuhi',
    'expiredAppointmentBody':
        'Sesi ini telah melewati batas waktu tanpa kehadiran pasien.',
    'upcomingAppointmentButton': 'Ubah Jadwal Janji Temu',
    'rescheduleAppointmentButton': 'Jadwal Ulang',
    'contactCustomerService': 'Hubungi CS',
    'customerServiceWhatsAppMessage':
        'Halo Kedota, saya ingin bantuan untuk janji temu {bookingCode} pada {date} pukul {time}.',
    'sessionCount': '4 Sesi',
    'patientComplaintBody':
        'Saya ingin mengeluhkan nyeri punggung yang terus-menerus mengganggu aktivitas sehari-hari saya. Rasanya sangat tidak nyaman dan membuat saya sulit bergerak.',
    'therapistLicense': 'SIPF: 19820481/FT-JBT/2021',
    'painScale': 'Skala Nyeri (VAS)',
    'muscleStrength': 'Kekuatan Otot (MMT)',
    'improving': 'Membaik',
    'recommendationBody':
        'Kami sangat menyarankan Anda untuk terus mengikuti saran dari terapis mengenai peregangan ringan dan menjaga postur tubuh yang baik. Ini penting untuk mengurangi nyeri punggung Anda. Silakan kembali dalam dua minggu untuk evaluasi lebih lanjut.',
    'patientAddress': 'Jl. Melati No. 45, Merjosari, Malang, Jawa Timur',
    'wib': 'WIB',
    'sessionCountShort': '4 Sesi',
    'sessionUnit': 'Sesi',
    'clinicalNoteCompleted':
        'Pasien menunjukkan perbaikan mobilitas lumbar. Nyeri berkurang dari skala 7 menjadi 4. Direkomendasikan lanjut 3 sesi berikutnya.',
    'clinicalNoteExpired':
        'Pasien tidak hadir pada jadwal yang telah ditentukan. Sesi dinyatakan hangus. Pasien disarankan untuk menjadwalkan ulang sesuai ketersediaan terapis.',
    'romLabel': 'ROM',
    'odiLabel': 'ODI',
    'scoreUnitTen': '/ 10',
    'scoreUnitOneTwenty': '/ 120',
    'scoreUnitFive': '/ 5',
    'scoreUnitFifty': '/ 50',
    'improvingPercent': 'Membaik (%s)',

    // ── Settings screen ──────────────────────────────────────────────────
    'settingsTitle': 'Pengaturan',
    'emailVerified': 'Email Terverifikasi',
    'emailNotVerified': 'Verifikasi Email',
    'emailMustVerifyFirst': 'Verifikasi email kamu terlebih dahulu sebelum mengubahnya.',
    'verifyEmailDesc': 'Verifikasi email Anda untuk keamanan akun',
    'verifyEmailBtn': 'Verifikasi',
    'emailVerificationSuccessful': 'Email berhasil diverifikasi',
    'groupAccount': 'Akun',
    'groupPreferences': 'Preferensi',
    'groupSupport': 'Dukungan & Tentang',
    'groupServices': 'Layanan',
    'groupInfo': 'Informasi',
    'groupOther': 'Lainnya',
    'menuEditProfile': 'Informasi Akun',
    'menuEditProfileSub': 'Nama, foto, dan informasi pribadi',
    'menuChangePin': 'Ubah PIN',
    'menuChangePinSub': 'Ganti PIN keamanan akun Anda',
    'menuNotification': 'Notifikasi',
    'menuNotificationSub': 'Atur preferensi notifikasi',
    'menuCS': 'Dukungan Pelanggan',
    'menuCSSub': 'Hubungi tim dukungan kami',
    'menuAddress': 'Alamat Saya',
    'menuAddressSub': 'Kelola alamat pengiriman dan layanan',
    'menuFaq': 'FAQ',
    'menuFaqSub': 'Pertanyaan yang sering ditanyakan',
    'menuTerms': 'Syarat & Ketentuan',
    'menuTermsSub': 'Pelajari syarat penggunaan layanan',
    'menuPrivacy': 'Kebijakan Privasi',
    'menuPrivacySub': 'Cara kami melindungi data Anda',
    'menuAbout': 'Tentang Aplikasi',
    'menuAboutSub': 'v1.0.0 · PT Trifa Axis Global',
    'menuLogout': 'Keluar',
    'menuDeleteAccount': 'Hapus Akun',
    'deleteAccountTitle': 'Hapus Akun Permanen?',
    'deleteAccountDesc':
        'Profil, riwayat terapi, voucher aktif, dan riwayat chat Anda akan dihapus secara permanen dan tidak dapat dipulihkan.',
    'deleteAccountConfirm': 'Hapus Akun',
    'deleteAccountSuccess': 'Akun Anda telah dihapus secara permanen.',
    'deleteAccountFailed':
        'Gagal menghapus akun saat ini. Silakan coba lagi nanti.',
    'menuLogoutSub': 'Keluar dari akun Anda',
    'aboutAppDesc': 'Aplikasi Fisioterapi',
    'aboutVersion': 'Versi 1.0.0',
    'aboutDesc':
        'Platform fisioterapi terpercaya untuk membantu pemulihan dan kesehatan Anda.',
    'aboutFeatureBooking': 'Booking\nMudah',
    'aboutFeatureMonitor': 'Monitor\nKesehatan',
    'aboutFeatureHomeCare': 'Home\nCare',
    'aboutDeveloper': 'Dikembangkan oleh',
    'closeBtn': 'Tutup',
    'logoutTitle': 'Keluar dari Akun?',
    'logoutDesc': 'Anda akan keluar dari akun Anda saat ini.',
    'logoutConfirm': 'Keluar',
    'comingSoon': 'Segera hadir',
    'languageToggle': 'Bahasa',
    'languageToggleSub': 'Ganti bahasa aplikasi',
    'langSystemDefault': 'Ikuti Sistem',
    'langSystemDefaultSub': 'Menyesuaikan bahasa HP',
    'langIndonesian': 'Bahasa Indonesia',
    'langEnglish': 'English',
    'selectLanguage': 'Pilih Bahasa',
    'incompleteProfileTitle': 'Lengkapi Informasi Akun',
    'incompleteProfileDesc': 'NIK dan alamat belum diisi.',
    'incompleteProfileBtn': 'Lengkapi',
    'depositForfeitedTitle': 'DP Hangus',
    'depositForfeitedBody':
        'DP yang Anda bayarkan telah hangus karena pasien tidak hadir pada sesi yang dijadwalkan.',
    'depositForfeitedNotifBody':
        'DP janji temu Anda telah hangus karena tidak hadir. Ketuk untuk melihat detail.',
    'rescheduleDepositNotice':
        'Penjadwalan ulang hanya bisa dilakukan 24 jam sebelum jadwal. Jika Anda tidak hadir, uang muka yang dibayarkan hangus.',
    'reschedule24HourError':
        'Janji temu ini hanya dapat dijadwalkan ulang minimal 24 jam sebelum waktu mulai.',
    'noShowRescheduleNotice':
        'Karena janji temu sudah dibayar lunas, Anda dapat mengubah jadwal dalam 24 jam setelah waktu sesi. Setelah itu, silakan hubungi CS.',
    'noShowRescheduleExpiredNotice':
        'Batas waktu 24 jam untuk mengubah jadwal telah berakhir. Silakan hubungi CS untuk bantuan.',
    'profileRequiredBadge': 'WAJIB DILENGKAPI',
    'profileRequiredMessage':
        'NIK dan alamat diperlukan agar proses reservasi berjalan lebih mudah.',
    'profileRequiredAction': 'Lengkapi Sekarang',
    'nikRequired': 'NIK wajib diisi.',
    'addressRequired': 'Alamat wajib diisi.',
    'profileRequiredFields':
        'Lengkapi NIK 16 digit dan alamat terlebih dahulu.',
    'address': 'Alamat',
    'addressHint': 'Masukkan alamat lengkap',
    'nik': 'NIK',
    'nikHint': 'Masukkan 16 digit NIK',
    'nikLengthError': 'NIK harus 16 digit',

    // ── Tab navigation ───────────────────────────────────────────────────
    'tabBeranda': 'Beranda',
    'tabMembership': 'Membership',
    'tabJanjiTemu': 'Janji Temu',
    'tabReward': 'Reward',
    'tabProfil': 'Profil',

    // ── Membership Screen ────────────────────────────────────────────────
    'membershipTitle': 'Membership',
    'membershipCancelBtn': 'Batal',
    'membershipVipTitle': 'Kedota Care VIP',
    'membershipVipSubtitle':
        'Satu membership untuk layanan Home Care maupun Klinik',
    'membershipSavingsBannerLabel': 'Potensi Hemat Hingga',
    'membershipPerMonth': '/bulan',
    'membershipBenefitGridTitle': 'Benefit Membership',
    'membershipViewBenefitDetail': 'Lihat Detail',
    'membershipBenefitFreeApptTitle': 'Gratis Janji Temu',
    'membershipBenefitFreeApptDesc':
        'Gratis 1x sesi Home Care maupun Klinik',
    'membershipBenefitFreeShipTitle': 'Gratis Ongkir',
    'membershipBenefitFreeShipDesc':
        'Gratis biaya perjalanan untuk Home Care',
    'membershipBenefitDisc15Title': 'Voucher Diskon 15%',
    'membershipBenefitDisc15Desc': 'Dapat digunakan untuk semua sesi',
    'membershipBenefitRewardTitle': 'Reward Eksklusif',
    'membershipBenefitRewardDesc':
        'Penukaran point dengan diskon besar',
    'membershipMonthlyRefreshNote':
        'Manfaat akan diperbarui setiap bulan untuk memastikan Anda selalu mendapatkan manfaat terbaik!',
    'membershipOnlyPriceLabel': 'Hanya {price}',
    'membershipDurationDays': 'Untuk {days} Hari',
    'membershipBuyBtn': 'Beli Membership',
    'membershipLoadError': 'Gagal memuat data membership saat ini.',
    'membershipPurchaseError': 'Gagal mengaktifkan membership. Silakan coba lagi.',
    // Detail Benefit screen
    'membershipDetailBenefitTitle': 'Detail Benefit',
    'membershipBenefitSectionTitle': 'Benefit',
    'membershipRenewedMonthlyLabel': 'Diperbarui tiap bulan',
    'membershipDetailDisc15Title': 'Voucher Diskon 15%',
    'membershipDetailCountVouchers': 'Terdapat {count} voucher',
    'membershipDetailFreeShipTitle': 'Voucher Gratis Ongkir',
    'membershipDetailFreeApptTitle': 'Gratis Janji Temu',
    'membershipDetailCountFreeAppt': 'Terdapat {count}x gratis janji temu',
    'membershipExclusiveSectionTitle': 'Akses Reward Eksklusif',
    'membershipExclusiveDisc25Title': 'Penukaran Voucher Sebesar 25%',
    'membershipExclusiveShipTitle': 'Penukaran Voucher Gratis Ongkir',
    'membershipExclusiveShipCount': 'Sebanyak {count}x voucher',
    // Payment screens
    'membershipPaymentTitle': 'Metode Pembayaran',
    'membershipOtherPaymentTitle': 'Metode Pembayaran Lainnya',
    'membershipOrderSummaryTitle': 'Rincian Pesanan',
    'membershipOrderNameLabel': 'Nama Pesanan',
    'membershipOrderNameValue': 'Membership Kedota Care VIP',
    'membershipOrderPriceLabel': 'Harga',
    'membershipOrderTaxLabel': 'PPN {pct}%',
    'membershipTotalPriceInline': 'Total Harga {price}',
    'membershipSelectAvailableMethod': 'Pilih metode pembayaran yang tersedia',
    'membershipGroupEwallet': 'E-Wallet',
    'membershipGroupBankTransfer': 'Transfer Bank',
    'membershipGroupCard': 'Kartu Kredit / Debit',
    'membershipCardLabel': 'Kartu Kredit / Debit',
    'membershipOtherMethodsTile': 'Metode Pembayaran Lainnya',
    // Payment Success screen
    'membershipPaymentSuccessTitle': 'Pembayaran Berhasil',
    'membershipPaymentSuccessSubtitle':
        'Akun anda berhasil menjadi membership Kedota Care VIP',
    'membershipRedirectPrefix': 'Anda akan diarahkan ke Beranda dalam ',
    'membershipRedirectSeconds': '{sec} Detik',
    // Active Membership screen
    'membershipActiveUntilLabel': 'Aktif Hingga',
    'membershipDefaultPatientName': 'Pasien Kedota',
    'membershipSavedThisMonthLabel': 'Kamu Sudah Menghemat Bulan Ini Sebesar',
    'membershipNoActiveBenefits': 'Semua voucher benefit bulan ini sudah terpakai.',

    // ── Reward Screen ────────────────────────────────────────────────────
    'rewardTitle': 'Reward',
    'rewardTierBronze': 'Bronze',
    'rewardTierSilver': 'Silver',
    'rewardTierGold': 'Gold',
    'rewardTierPlatinum': 'Platinum',
    'rewardStatusActiveBadge': 'Aktif',
    'rewardPointsUnit': 'points',
    'rewardNextTierProgress': '{count}x Terapi lagi untuk naik ke {tier}',
    'rewardMaxTierReached': 'Level tertinggi tercapai: {tier}',
    'rewardValidUntilShort': 's/d {date}',
    'rewardVoucherHeading': 'Voucher',
    'rewardVoucherSubheading':
        'Nikmati berbagai keuntungan eksklusif selama masa aktif',
    'rewardTabOwnVoucher': 'Voucher Saya',
    'rewardTabRedeemVoucher': 'Penukaran Voucher',
    'rewardSubTabTherapy': 'Voucher Terapi',
    'rewardSubTabShipping': 'Voucher Ongkir',
    'rewardSubTabMembership': 'Membership',
    'rewardDiscountLabel': 'Diskon',
    'rewardUpToCap': 's.d {cap}',
    'rewardMinTherapy': 'Min. terapi {count}x',
    'rewardMaxTherapy': 'Max. terapi {count}x',
    'rewardRemainingStock': 'Tersisa: {count}',
    'rewardUseAction': 'Pakai',
    'rewardRedeemActionMultiline': 'Tukar\n{pts} Point',
    'rewardOutOfStock': 'Habis',
    'rewardNoVouchersYet': 'Belum Ada Voucher di Kategori Ini',
    'rewardNoVouchersDesc':
        'Kumpulkan poin dari sesi terapi selesai dan tukarkan voucher Anda.',
    'rewardRedeemBtn': 'Tukar',
    'rewardNeedMorePts': 'Kurang {pts} points',
    'rewardInsufficientPointsMsg':
        'Poin Anda kurang {pts} points untuk menukar voucher ini.',
    'rewardConfirmRedeemTitle': 'Tukar Voucher',
    'rewardConfirmRedeemDesc':
        'Gunakan {pts} points untuk menukar "{title}"?',
    'rewardRedeemSuccess':
        'Berhasil menukar {title}! Voucher masuk ke Voucher Saya.',
    'rewardMembershipExclusiveBadge': 'Khusus VIP',
    'rewardMembershipRequiredTitle': 'Khusus Member VIP',
    'rewardMembershipRequiredDesc':
        'Voucher ini khusus pengguna Kedota Care VIP. Aktifkan membership terlebih dahulu di tab Membership untuk menukarnya.',
    'rewardGoToMembershipBtn': 'Aktifkan Membership',
    // Point History screen
    'rewardPointHistoryBtn': 'Riwayat Poin',
    'rewardPointHistoryTitle': 'Riwayat Poin',
    'rewardPointHistorySubtitle': 'Catatan poin masuk dan terpakai',
    'rewardPointCurrentBalance': 'Total Poin Saat Ini',
    'rewardPointTotalEarned': 'Poin Masuk',
    'rewardPointTotalSpent': 'Terpakai',
    'rewardPointFilterAll': 'Semua',
    'rewardPointFilterEarned': 'Poin Masuk',
    'rewardPointFilterSpent': 'Terpakai',
    'rewardPointEmptyTitle': 'Belum Ada Riwayat Poin',
    'rewardPointEmptyDesc':
        'Selesaikan sesi terapi atau tugas harian untuk mulai mengumpulkan poin.',
    'rewardPointLoadError': 'Gagal memuat riwayat poin. Coba lagi.',
    'rewardPointEventWelcome': 'Bonus Selamat Datang',
    'rewardPointEventSession': 'Sesi Terapi Selesai',
    'rewardPointEventDailyTask': 'Latihan Mandiri Harian',
    'rewardPointEventRedeem': 'Penukaran Voucher',
    'rewardPointEventAdjustment': 'Penyesuaian Poin',
    // Detail Voucher screen
    'voucherDetailTitle': 'Detail Voucher',
    'voucherDiscountTitle': 'Voucher Diskon',
    'voucherDiscountSubTherapy': 'Potongan langsung tiap sesi terapi',
    'voucherDiscountSubShipping': 'Potongan langsung biaya transport Home Care',
    'voucherDiscountSubMembership':
        'Potongan spesial untuk langganan Kedota Membership',
    'voucherValidUntilLabel': 'Berlaku Hingga',
    'voucherMaxDiscountLabel': 'Maks. Potongan',
    'voucherTncApplyNote': '*S&K berlaku',
    'voucherHowToUseTitle': 'Cara Menggunakan Voucher',
    'voucherHowToUse1': 'Pilih layanan sesi terapi yang diinginkan',
    'voucherHowToUse2': 'Pilih voucher untuk digunakan',
    'voucherHowToUse3': 'Pastikan syarat & ketentuan terpenuhi',
    'voucherTncTitle': 'Syarat & Ketentuan',
    'voucherTnc1':
        'Buat janji temu dan pilih layanan sesi terapi minimal {count}x',
    'voucherTncMax':
        'Buat janji temu dan pilih layanan sesi terapi maksimal {count}x',
    'voucherTnc2': 'Tidak dapat digabungkan dengan voucher diskon yang lain',
    'voucherRemainingUsesLabel': 'Sisa Penggunaan',
    'voucherRemainingOfTotal': '{rem} dari {total}',
    'voucherUsedTimesCount': '{used} kali sudah terpakai',
    'voucherFreeTherapyTitle': 'Gratis Terapi',
    'voucherFreeShippingTitle': 'Gratis Ongkir',
    'voucherUseNowBtn': 'Pakai Voucher',
    'voucherCodeLabel': 'Kode: {code}',
    'rewardCodeCopied': 'Kode voucher {code} berhasil disalin!',
    'rewardLoadError': 'Gagal memuat data reward saat ini.',
    'reservationSelectVoucher': 'Gunakan Voucher Reward',
    'reservationNoVoucherSelected': 'Ketuk untuk memilih voucher aktif',
    'reservationVoucherApplied': 'Voucher {code} (Diskon {pct}%)',
    'reservationVoucherIneligible': 'Belum memenuhi syarat ({rule})',
    'reservationClearVoucher': 'Hapus',
    'reservationHomeCareOnly': 'Khusus Home Care',

    // ── Notification preferences ────────────────────────────────────────
    'notifSectionPush': 'Notifikasi Push',
    'notifSectionEmail': 'Notifikasi Email',
    'notifPushTitle': 'Izinkan Notifikasi',
    'notifPushSubtitle': 'Menerima pemberitahuan pop-up di layar HP Anda.',
    'notifReminderTitle': 'Pengingat Jadwal Terapi',
    'notifReminderSubtitle':
        'Notifikasi H-1 dan 2 jam sebelum jadwal fisioterapi Anda.',
    'appointmentReminderTitle': 'Pengingat Janji Temu Terapi',
    'appointmentReminderBody': 'Janji temu terapi Anda dimulai pukul {time}.',
    'notifPromoTitle': 'Promo & Penawaran',
    'notifPromoSubtitle':
        'Informasi diskon dan paket layanan kesehatan terbaru.',
    'notifDailyTaskTitle': 'Pengingat Tugas Mandiri',
    'notifDailyTaskSubtitle':
        'Pengingat harian jika tugas latihan mandiri belum diselesaikan.',
    'dailyTaskReminderTitle': 'Pengingat Latihan Mandiri',
    'dailyTaskReminderBody':
        'Masih ada {count} tugas latihan mandiri yang belum selesai hari ini. Yuk luangkan waktu sebentar!',
    'fieldRequired': 'Isi Terlebih Dahulu',
    'termsAgreement': 'Saya setuju dengan syarat dan ketentuan yang berlaku.',
    'createPinSubtitle':
        'Silakan buat 6 digit PIN Anda terlebih dahulu untuk melanjutkan.',
    'confirmPinSubtitle':
        'Silakan masukkan kembali 6 digit PIN Anda untuk konfirmasi.',
    'pinMismatchError': 'PIN tidak sesuai silakan coba lagi.',
    'pasteOtp': 'Tempel OTP',
    'otpClipboardPasted': 'OTP {code} terinput otomatis dari clipboard',
    'verifyDobTitle': 'Verifikasi Tanggal Lahir',
    'newPinCreatedTitle': 'PIN Baru Berhasil Dibuat',
    'newPinRedirectDesc':
        'Anda akan diarahkan ke halaman login dalam 3 detik untuk mencoba PIN Anda!',
    'tooManyAttemptsTryTomorrow':
        'Terlalu banyak percobaan gagal. Silakan coba lagi besok.',
    'tooManyAttempts3xTryTomorrow':
        'Terlalu banyak percobaan gagal (3x). Silakan coba lagi besok.',
    'otpMustBe6Digits': 'OTP harus 6 digit',
    'otpInvalidOrExpired':
        'OTP tidak valid atau sudah kadaluarsa. Kirim ulang OTP.',
    'failedToSendOtp': 'Gagal mengirim OTP: {error}',
    'uploadPhotoBtn': 'Unggah Foto',
    'photoFormatMax2Mb': 'PNG/JPG maksimal 2MB',
    'notifPermissionBlockedInSettings':
        'Izin notifikasi diblokir di pengaturan HP',
    'googleMapsOpenFailed': 'Google Maps tidak dapat dibuka.',
    'cardNameHint': 'NAMA SESUAI KARTU',
    'notifEmailTitle': 'Update Berita via Email',
    'notifEmailSubtitle':
        'Kami akan mengirimkan artikel kesehatan ke email Anda.',

    // ── Edit profile ─────────────────────────────────────────────────────
    'save': 'Simpan',
    'changePhone': 'Ubah No. Telepon',
    'changeEmail': 'Ubah Email',
    'currentPhoneLabel': 'Nomor Telepon Sebelumnya',
    'newPhoneLabel': 'Nomor Telepon Baru',
    'currentEmailLabel': 'Email Sebelumnya',
    'newEmailLabel': 'Email Baru',
    'saveChanges': 'Simpan Perubahan',
    'phoneChangedSuccess': 'Nomor Telepon Berhasil Diubah',
    'emailChangedSuccess': 'Email Berhasil Diubah',
    'redirectLoginIn': 'Anda akan diarahkan ke halaman login dalam {n} detik',
    'contactChangeWarning':
        'Peringatan: Nomor Telepon hanya bisa diubah 1x sehari dan tidak dapat mengubah email disaat yang sama.',
    'emailChangeWarning': 'Peringatan: Email hanya bisa diubah 1x sehari dan tidak dapat mengubah nomor telepon disaat yang sama.',
    'emailBlockedPhoneChangedToday': 'Tidak dapat mengubah email hari ini karena nomor telepon sudah diubah hari ini.',
    'emailChangedTodayLimit': 'Email hanya bisa diubah 1x sehari. Coba lagi besok.',
    'phoneChangedTodayLimit': 'Nomor telepon hanya bisa diubah 1x sehari. Coba lagi besok.',
    'phoneBlockedEmailChangedToday': 'Tidak dapat mengubah nomor telepon hari ini karena email sudah diubah hari ini.',
    'changePhoneSecurityNotice':
        'Untuk keamanan akun, kode OTP verifikasi akan dikirimkan ke email yang terdaftar pada akun ini.',
    'changeEmailSecurityNotice':
        'Untuk keamanan akun, kode OTP verifikasi akan dikirimkan ke nomor telepon yang terdaftar pada akun ini.',
    'emailRequiredToChangePhone':
        'Akun Anda harus memiliki email yang terverifikasi untuk dapat mengubah nomor telepon.',
    'phoneRequiredToChangeEmail':
        'Akun Anda harus memiliki nomor telepon yang terdaftar untuk dapat mengubah email.',
    'otpSentToPhone': 'Masukkan 4 digit kode OTP yang telah dikirimkan ke nomor {phone}',
    'otpSentToEmail': 'Masukkan 6 digit kode OTP yang telah dikirimkan ke email {email}',
    'resendOtpIn': 'Kirim Ulang Dalam {time}',
    'phoneNotMatch': 'Nomor telepon tidak cocok dengan akun Anda.',
    'emailNotMatch': 'Email tidak cocok dengan akun Anda.',
    'phoneAlreadyUsed': 'Nomor telepon ini sudah terdaftar.',
    'emailAlreadyUsed': 'Email ini sudah terdaftar.',
    'otpLimitReached': 'Batas kirim OTP tercapai (3/hari). Coba lagi besok.',
    'otpVerifyLimitReached': 'Batas verifikasi OTP tercapai (3/hari). Coba lagi besok.',
    'profileSavedSuccess': 'Profil berhasil disimpan',
    'failedTitle': 'Gagal',
    'camera': 'Kamera',
    'gallery': 'Galeri',
    'deletePhoto': 'Hapus Foto',
    'profilePhotoUpdated': 'Foto profil diperbarui',
    'uploadPhotoFailed': 'Gagal upload foto. Coba lagi.',
    'profilePhotoDeleted': 'Foto profil dihapus',
    'personalInfoSection': 'Informasi Pribadi',
    'fullNameHint': 'Nama lengkap Anda',
    'contactSection': 'Kontak',
    'securitySection': 'Keamanan',
    'biometricLogin': 'Verifikasi biometrik',
    'biometricLoginDesc':
        'Gunakan sidik jari atau Face ID untuk verifikasi PIN.',
    'biometricUnavailable':
        'Verifikasi biometrik tidak tersedia di perangkat ini.',
    'biometricSetupFailed': 'Verifikasi biometrik tidak berhasil diaktifkan.',
    'biometricReason':
        'Verifikasi identitas untuk mengaktifkan verifikasi biometrik.',
    'biometricPermissionTitle': 'Aktifkan Biometrik',
    'biometricPermissionMessage':
        'Aplikasi akan meminta izin untuk menggunakan autentikasi biometrik (sidik jari atau pengenalan wajah) untuk login yang aman.',
    'biometricNotSupportedTitle': 'Tidak Didukung',
    'biometricNotSupportedMessage':
        'Perangkat Anda tidak mendukung autentikasi biometrik.',
    'biometricNotEnrolledTitle': 'Biometrik Belum Diatur',
    'biometricNotEnrolledMessage':
        'Anda perlu mengatur sidik jari atau pengenalan wajah di perangkat Anda terlebih dahulu. Buka Pengaturan HP untuk menambahkan autentikasi biometrik.',
    'allowBtn': 'Izinkan',
    'openSettingsBtn': 'Buka Pengaturan',
    'phoneNotFound': 'Nomor telepon tidak ditemukan',
    'sessionExpiredUsePIN': 'Sesi habis. Silakan login dengan PIN Anda.',
    'appLockedTitle': 'Aplikasi Terkunci',
    'appLockedDesc': 'Silakan autentikasi kembali untuk melanjutkan',
    'loadErrorTitle': 'Gagal Memuat Data',
    'loadErrorSubtitle': 'Silahkan refresh halaman',
    'verifyPinTitle': 'Verifikasi PIN',
    'enterPinToContinue': 'Masukkan PIN Anda untuk melanjutkan',
    'verifyBtn': 'Verifikasi',
    'wrongPinShort': 'PIN salah',
    'faqIntro': 'Temukan jawaban untuk pertanyaan umum tentang Kedota.',
    'faqQuestion1': 'Apakah NIK saya aman jika saya masukkan ke aplikasi?',
    'faqAnswer1':
        'NIK Anda ditampilkan dalam bentuk tersamar (masking) di halaman profil dan hanya dapat dilihat lengkap melalui tombol "Tampilkan". Data ini digunakan untuk keperluan administrasi dan rekam medis (EMR), dan tidak dibagikan kepada pihak ketiga di luar kebutuhan layanan.',
    'faqQuestion2':
        'Bisakah saya membuat reservasi untuk anggota keluarga atau orang lain?',
    'faqAnswer2':
        'Bisa. Saat membuat reservasi, Anda dapat memilih "Untuk Orang Lain" dan mengisi data pasien secara manual.',
    'faqQuestion3': 'Apakah ada biaya tambahan untuk layanan Home Care?',
    'faqAnswer3':
        'Ya. Layanan Home Care dikenakan biaya tambahan berdasarkan jarak antara alamat Anda dan klinik terdekat, yang akan ditampilkan secara rinci sebelum Anda melakukan pembayaran.',
    'faqQuestion4':
        'Bagaimana jika saya tidak hadir tanpa melakukan reschedule?',
    'faqAnswer4':
        'Reservasi akan berstatus Tidak Hadir (No-show) dan DP yang telah dibayarkan dianggap hangus.',

    'rescheduleSave': 'Simpan Jadwal Baru',

    'termsHeading': 'Syarat dan Ketentuan',
    'lastUpdated': 'Terakhir diperbarui: {date}',
    'termsIntro':
        'Syarat dan Ketentuan ini mengatur penggunaan aplikasi Kedota ("Aplikasi") yang disediakan oleh Kedota Physiotherapy ("Kedota", "kami"). Dengan membuat akun dan menggunakan Aplikasi, Anda ("Pengguna") dianggap telah membaca, memahami, dan menyetujui seluruh ketentuan berikut.',
    'termsSection1': '1.1 Definisi',
    'termsBody1':
        '''1. "Pasien" adalah individu yang menerima layanan terapi, baik pemilik akun maupun pihak yang direservasikan oleh pemilik akun.
2. "Pemesan" adalah pemilik akun yang melakukan reservasi dan bertanggung jawab atas pembayaran.
3. "Layanan" mencakup layanan terapi di klinik (Offline) maupun kunjungan ke lokasi Pasien (Home Care).
4. "Mitra Terapis" adalah tenaga fisioterapi yang bekerja sama dengan Kedota untuk memberikan Layanan.''',
    'termsSection2': '1.2 Akun Pengguna',
    'termsBody2':
        '''1. Pengguna wajib memberikan data pendaftaran yang benar dan terkini, termasuk NIK untuk keperluan verifikasi dan rekam medis.
2. Pengguna bertanggung jawab menjaga kerahasiaan PIN dan kredensial akunnya. Segala aktivitas yang dilakukan melalui akun Pengguna menjadi tanggung jawab Pengguna, kecuali terbukti terjadi karena kelalaian sistem Kedota.
3. Kedota berhak menangguhkan atau menonaktifkan akun yang terindikasi melakukan penyalahgunaan, termasuk namun tidak terbatas pada percobaan akses tidak sah atau pemberian data identitas palsu.''',
    'termsSection3': '1.3 Reservasi dan Pelaksanaan Layanan',
    'termsBody3':
        '''1. Reservasi dinyatakan sah setelah Pemesan menyelesaikan pembayaran uang muka (DP) sesuai nominal yang ditentukan pada saat reservasi.
2. Slot jadwal yang telah dipilih akan ditahan sementara untuk jangka waktu tertentu guna menyelesaikan pembayaran; apabila melewati batas waktu tersebut tanpa pembayaran, slot akan dilepaskan secara otomatis.
3. Kedota berupaya menyesuaikan preferensi Mitra Terapis (termasuk preferensi gender) sesuai permintaan Pasien, namun tidak menjamin ketersediaan preferensi tersebut pada setiap jadwal.
4. Untuk layanan Home Care, Pasien wajib memastikan ketersediaan dan keamanan lokasi kunjungan bagi Mitra Terapis.''',
    'termsSection4': '1.4 Kebijakan Pembayaran',
    'termsBody4':
        '''1. Pembayaran DP wajib dilakukan sebelum reservasi dinyatakan terkonfirmasi.
2. Sisa pembayaran (pelunasan) dapat diselesaikan secara tunai di lokasi klinik (khusus layanan Offline) atau melalui metode pembayaran digital yang tersedia di Aplikasi.
3. Biaya administrasi atas metode pembayaran tertentu (Virtual Account, kartu kredit) menjadi tanggung jawab Pengguna dan akan ditampilkan secara transparan sebelum konfirmasi pembayaran.
4. Seluruh transaksi pembayaran diproses melalui penyedia jasa pembayaran pihak ketiga yang telah berizin dan diawasi oleh otoritas terkait di Indonesia.''',
    'termsSection5': '1.5 Kebijakan Reschedule dan Pembatalan',
    'termsBody5':
        '''1. Permintaan penjadwalan ulang (reschedule) hanya dapat diajukan paling lambat H-1 (24 jam) sebelum waktu pelaksanaan sesi.
2. Reservasi yang telah dikonfirmasi tidak dapat dibatalkan oleh Pengguna dengan pengembalian dana, kecuali pembatalan dilakukan oleh pihak Kedota.
3. Apabila Pasien tidak hadir pada jadwal yang telah dikonfirmasi tanpa pengajuan reschedule sesuai ketentuan waktu di atas, DP yang telah dibayarkan dinyatakan hangus.
4. Kedota berhak melakukan pembatalan atau perubahan jadwal sepihak dalam keadaan tertentu (misalnya ketidaktersediaan Mitra Terapis), dengan memberikan kompensasi berupa pengembalian dana penuh atau penjadwalan ulang tanpa biaya tambahan kepada Pasien.''',
    'termsSection6': '1.6 Batasan Tanggung Jawab',
    'termsBody6':
        '''1. Kedota menyediakan platform untuk mempertemukan Pasien dengan Mitra Terapis dan tidak bertindak sebagai penyedia layanan medis definitif; hasil terapi dapat bervariasi tergantung kondisi masing-masing Pasien.
2. Kedota tidak bertanggung jawab atas kerugian yang timbul akibat informasi yang tidak akurat atau tidak lengkap yang diberikan oleh Pengguna.
3. Dalam keadaan darurat medis, Pengguna disarankan untuk segera menghubungi layanan gawat darurat terdekat dan tidak mengandalkan Aplikasi sebagai sarana penanganan darurat.''',
    'termsSection7': '1.7 Perubahan Ketentuan',
    'termsBody7':
        'Kedota berhak mengubah Syarat dan Ketentuan ini sewaktu-waktu. Perubahan signifikan akan diinformasikan melalui Aplikasi, dan Pengguna akan diminta menyetujui kembali ketentuan terbaru sebelum melanjutkan penggunaan Aplikasi.',
    'termsSection8': '1.8 Hukum yang Berlaku',
    'termsBody8':
        'Syarat dan Ketentuan ini diatur dan ditafsirkan berdasarkan hukum Republik Indonesia. Segala perselisihan yang timbul akan diselesaikan melalui musyawarah, dan apabila tidak tercapai kesepakatan, akan diselesaikan sesuai ketentuan hukum yang berlaku di Indonesia.',
    'privacyHeading': 'Kebijakan Privasi',
    'privacyIntro':
        'Kebijakan Privasi ini menjelaskan bagaimana Kedota mengumpulkan, menggunakan, menyimpan, dan melindungi data pribadi Pengguna sesuai dengan Undang-Undang Nomor 27 Tahun 2022 tentang Pelindungan Data Pribadi (UU PDP).',
    'privacySection1': '1.1 Data yang Kami Kumpulkan',
    'privacyBody1': '''Data Identitas
Nama lengkap, Nomor Induk Kependudukan (NIK), tanggal lahir, jenis kelamin, nomor telepon, dan alamat email.

Data Kesehatan
Keluhan pasien, kategori layanan yang dipilih, serta catatan dan hasil asesmen dari Mitra Terapis, termasuk skor asesmen dan riwayat terapi. Data ini tergolong data pribadi yang bersifat spesifik sebagaimana diatur dalam UU PDP dan diberikan perlindungan khusus.

Data Lokasi
Alamat dan koordinat lokasi yang dipilih Pengguna untuk keperluan layanan Home Care.

Data Transaksi
Riwayat reservasi, metode dan status pembayaran. Data kartu pembayaran dan rekening tidak disimpan oleh Kedota, melainkan diproses langsung oleh penyedia jasa pembayaran pihak ketiga.

Data Teknis
Informasi perangkat, log aktivitas aplikasi, dan data penggunaan untuk keperluan keamanan dan perbaikan layanan.''',
    'privacySection2': '1.2 Dasar Hukum dan Tujuan Penggunaan Data',
    'privacyBody2':
        '''Kami memproses data pribadi Anda berdasarkan persetujuan yang Anda berikan saat mendaftar dan menggunakan Aplikasi, serta untuk pelaksanaan kontrak layanan antara Anda dan Kedota. Data digunakan untuk:

1. Memproses reservasi, pembayaran, dan pelaksanaan layanan terapi.
2. Menyimpan dan menampilkan riwayat serta progres terapi Anda.
3. Mengirimkan notifikasi terkait jadwal, pembayaran, dan hasil sesi.
4. Meningkatkan kualitas layanan dan keamanan Aplikasi.
5. Memenuhi kewajiban hukum yang berlaku, termasuk pencatatan rekam medis.''',
    'privacySection3': '1.3 Penyimpanan dan Keamanan Data',
    'privacyBody3':
        '''1. Data NIK dan data sensitif lainnya ditampilkan dalam bentuk tersamar (masking) secara default pada antarmuka Aplikasi, dan hanya ditampilkan penuh atas permintaan eksplisit Pengguna.
2. Kami menerapkan enkripsi dan kontrol akses berlapis untuk melindungi data pribadi dari akses, perubahan, atau pengungkapan yang tidak sah.
3. Akses terhadap data kesehatan Pasien dibatasi hanya untuk Mitra Terapis yang menangani Pasien tersebut serta personel administrasi yang berwenang.
4. Data akan disimpan selama akun Pengguna aktif dan dalam jangka waktu tertentu setelah akun dinonaktifkan sesuai kebutuhan hukum dan operasional, sebelum dihapus atau dianonimkan secara permanen.''',
    'privacySection4': '1.4 Pembagian Data kepada Pihak Ketiga',
    'privacyBody4':
        'Kami tidak menjual data pribadi Anda kepada pihak manapun. Data dapat dibagikan secara terbatas kepada penyedia jasa pembayaran untuk memproses transaksi, Mitra Terapis yang menangani sesi terapi Anda sebatas data yang relevan, dan otoritas yang berwenang apabila diwajibkan oleh peraturan perundang-undangan.',
    'privacySection5': '1.5 Hak Anda sebagai Subjek Data',
    'privacyBody5':
        'Sesuai UU PDP, Anda memiliki hak untuk mengakses dan memperoleh salinan data pribadi, memperbarui atau mengoreksi data yang tidak akurat melalui Aplikasi, meminta penghapusan atau penonaktifan akun, menarik persetujuan atas pemrosesan data tertentu, serta mengajukan keberatan atau pengaduan terkait pemrosesan data pribadi Anda.',
    'privacySection6': '1.6 Kontak',
    'privacyBody6':
        'Untuk pertanyaan, permintaan akses data, atau pengaduan terkait privasi, Anda dapat menghubungi kami melalui email info@kedota.com atau halaman Dukungan Pelanggan pada Aplikasi Kedota.',
    'privacySection7': '1.7 Perubahan Kebijakan Privasi',
    'privacyBody7':
        'Kami dapat memperbarui Kebijakan Privasi ini dari waktu ke waktu mengikuti perubahan layanan atau peraturan yang berlaku. Perubahan signifikan akan diinformasikan melalui Aplikasi, dan Anda mungkin diminta memberikan persetujuan ulang sebelum melanjutkan penggunaan layanan.',
    'supportHeading': 'Ada pertanyaan atau pengaduan?',
    'supportDesc':
        'Hubungi kami untuk pertanyaan layanan, permintaan akses data, atau pengaduan privasi.',
    'supportService': 'Pertanyaan layanan',
    'supportServiceDesc': 'Pertanyaan tentang reservasi dan layanan terapi',
    'supportDataAccess': 'Permintaan akses data',
    'supportDataAccessDesc': 'Minta akses ke data pribadi yang kami simpan',
    'supportPrivacy': 'Pengaduan privasi',
    'supportPrivacyDesc': 'Laporkan masalah terkait pemrosesan data pribadi',
    'supportEmail': 'Email Perlindungan Data',
    'supportEmailPlaceholder': 'info@kedota.com',
    'supportOtherQuestionsTitle': 'Memiliki pertanyaan lain?',
    'supportOtherQuestionsDesc': 'Tanyakan saja ke asisten virtual kami!',
    'supportStartChatBtn': 'Mulai Chat',
    'operatingHours': 'Jam Operasional',
    'weekdayHours': 'Senin - Jumat',
    'saturdayHours': 'Sabtu',
    'sundayHours': 'Minggu',
    'closed': 'Tutup',
    'contact': 'Kontak',
    'whatsapp': 'WhatsApp',
    'whatsappOpenFailed': 'Tidak dapat membuka WhatsApp.',

    // ── Hardcoded string fixes ──────────────────────────────────────────
    // sign_in_screen
    'welcomeAt': 'Selamat datang di',
    'phoneHint': '8XX-XXXX-XXXX',
    'signInWithGoogle': 'Google',
    'signInWithApple': 'Apple',
    'countryCode': '+62',
    // reservation_flow_screen
    'paymentDeadlineReminder':
        'Selesaikan pembayaran sebelum batas waktu yang ditentukan.',
    'stepOf': '{current} / {total}',
    'homeCareCity': 'Home Care {city}',
    // ai_chat_screen
    'aiChatTitle': 'Asisten Virtual',
    'aiChatHeaderBrand': 'Kedota Care',
    'aiChatHeaderRole': 'Asisten Virtual',
    'aiChatMenuTitle': 'Asisten Virtual (AI)',
    'aiChatMenuDesc': 'Tanya harga, layanan, dan jadwal Anda, 24 jam',
    'aiChatBanner':
        'Dijawab otomatis oleh AI, bukan diagnosis medis. Untuk keadaan darurat, segera ke IGD.',
    'aiChatGreeting': 'Halo! Ada yang bisa dibantu?',
    'aiChatGreetingDesc':
        'Tanyakan harga paket, lokasi cabang, atau jadwal terapi Anda.',
    'aiChatSuggestionPrice': 'Berapa harga paket terapi?',
    'aiChatSuggestionSchedule': 'Kapan jadwal terapi saya?',
    'aiChatSuggestionLocation': 'Di mana saja cabang Kedota?',
    'aiChatInputHint': 'Ketik Pesan',
    'aiChatSend': 'Kirim',
    'aiChatNewConversation': 'Percakapan baru',
    'aiChatTyping': 'Asisten sedang mengetik',
    'aiChatTapToRetry': 'Ketuk untuk coba lagi.',
    'aiChatActionBooking': 'Buat Reservasi',
    'aiChatActionWhatsApp': 'Chat CS via WhatsApp',
    'aiChatWhatsAppPrefill':
        'Halo Kedota, saya ingin bicara dengan Customer Service. (dari aplikasi)',
    'aiChatWhatsAppFailed': 'WhatsApp tidak dapat dibuka.',
    'aiChatErrorRateLimited':
        'Terlalu banyak pesan. Coba lagi dalam {seconds} detik.',
    'aiChatErrorInProgress':
        'Pesan sebelumnya masih dijawab. Coba lagi sebentar.',
    'aiChatErrorTimeout': 'Asisten terlalu lama menjawab.',
    'aiChatErrorUnavailable':
        'Asisten sedang tidak tersedia. Coba lagi nanti atau chat CS via WhatsApp.',
    'aiChatErrorNetwork': 'Tidak ada koneksi internet.',
    'aiChatErrorSession': 'Sesi Anda berakhir. Silakan masuk kembali.',
    'aiChatErrorInactive': 'Akun Anda tidak aktif.',
    'aiChatErrorGeneric': 'Pesan gagal dikirim.',
    'aiChatConsentTitle': 'Sebelum mulai',
    'aiChatConsentBody':
        'Pertanyaan Anda diproses oleh layanan AI pihak ketiga dan disimpan sebagai riwayat chat. Jangan kirim NIK, data rekening, atau data sensitif lain. Jawaban AI bukan diagnosis medis.',
    'aiChatConsentAccept': 'Saya Mengerti',
    // settle_payment_screen
    'currencyPrefix': 'Rp',
    'paymentErrorGeneric': 'Pembayaran gagal. Silakan coba lagi.',
    'paymentGroupQrisEwallet': 'QRIS & E-Wallet',
    'paymentGroupBank': 'Transfer Bank',
    'paymentGroupCard': 'Kartu Kredit / Debit',
    // history_screen
    'defaultTherapistName': 'Kedota Therapist',
    'defaultServiceType': 'Home Care',
    'defaultTime': '- WIB',
    // home_screen therapist specializations
    'specGeneralPhysio': 'Home Care · Fisioterapi Umum',
    'specPostOpRehab': 'Klinik · Rehabilitasi Pasca Operasi',
    'specSportsPhysio': 'Home Care · Fisioterapi Olahraga',
    'specRelaxation': 'Wellness · Terapi Relaksasi',
    // edit_profile_screen gender constants
    'genderMaleValue': 'Laki-laki',
    'genderFemaleValue': 'Perempuan',
  },
};
