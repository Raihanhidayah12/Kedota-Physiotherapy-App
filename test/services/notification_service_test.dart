import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'pref_notif_push': true,
      'pref_notif_reminder': true,
      'pref_notif_promo': true,
    });
  });

  test(
    'scheduleAppointmentReminder and scheduleExpirationNotice do not throw LateInitializationError when tz.local was not initialized by init()',
    () async {
      final future = DateTime.now().add(const Duration(days: 2));
      final dateStr =
          '${future.year}-${future.month.toString().padLeft(2, '0')}-${future.day.toString().padLeft(2, '0')}';

      await expectLater(
        NotificationService().scheduleAppointmentReminder(
          appointmentId: 'appt-tz-test',
          date: dateStr,
          time: '10:00:00',
          title: 'Reminder',
          body: 'Session at 10:00',
        ),
        completes,
      );

      await expectLater(
        NotificationService().scheduleExpirationNotice(
          appointmentId: 'appt-tz-test',
          date: dateStr,
          time: '10:00:00',
          title: 'Expired',
          body: 'Session expired',
        ),
        completes,
      );

      await expectLater(
        NotificationService().scheduleRotatingHealthTip(
          tips: const [
            {'title': 'Tip', 'body': 'Stretch daily'},
          ],
        ),
        completes,
      );
    },
  );
}
