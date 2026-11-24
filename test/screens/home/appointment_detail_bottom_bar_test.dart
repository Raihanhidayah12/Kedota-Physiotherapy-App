import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/screens/home/appointment_detail_screen.dart';
import 'package:kedotaapp/screens/home/history_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Expired paid appointment renders compact Contact Support button without covering detail content',
    (tester) async {
      // Past appointment (more than 24 hours ago)
      final pastDate = DateTime.now().subtract(const Duration(days: 3));
      final dateStr =
          '${pastDate.year}-${pastDate.month.toString().padLeft(2, '0')}-${pastDate.day.toString().padLeft(2, '0')}';

      final item = AppointmentItem(
        id: 'test-123',
        therapistName: 'Kedota Therapist',
        serviceType: 'Home Care',
        date: dateStr,
        time: '09:00',
        status: AppointmentStatus.batasWaktu,
        paymentStatus: 'paid',
        paymentPlan: 'full',
        clinicalNote:
            'The patient did not attend the scheduled appointment. The session was forfeited.',
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Simulate device with 48px bottom system inset (Android 15 edge-to-edge gesture bar)
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(bottom: 48),
            viewPadding: EdgeInsets.only(bottom: 48),
          ),
          child: MaterialApp(
            home: AppointmentDetailScreen(item: item),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final buttonTextFinder = find.byWidgetPredicate(
        (w) =>
            w is Text && (w.data == 'Hubungi CS' || w.data == 'Contact Support'),
      );
      expect(buttonTextFinder, findsOneWidget);

      final textSize = tester.getSize(buttonTextFinder);
      expect(textSize.height, greaterThan(10));

      // Verify the button container does NOT expand to cover the whole screen.
      final buttonContainerFinder = find
          .ancestor(
            of: buttonTextFinder,
            matching: find.byType(Container),
          )
          .first;
      final buttonRect = tester.getRect(buttonContainerFinder);
      expect(buttonRect.height, greaterThanOrEqualTo(48));
      expect(buttonRect.height, lessThan(120));
      expect(buttonRect.top, greaterThan(600));

      // Verify detail screen scrollable body above the button is clearly visible
      // and not covered by the bottom bar.
      final bodyScrollRect = tester.getRect(find.byType(SingleChildScrollView));
      expect(bodyScrollRect.height, greaterThan(500));
      expect(bodyScrollRect.bottom, lessThanOrEqualTo(buttonRect.top));
      expect(find.text('Kedota Therapist'), findsOneWidget);
    },
  );

  testWidgets(
    'Upcoming appointment with pending payment renders equal-height compact bottom buttons',
    (tester) async {
      final futureDate = DateTime.now().add(const Duration(days: 5));
      final dateStr =
          '${futureDate.year}-${futureDate.month.toString().padLeft(2, '0')}-${futureDate.day.toString().padLeft(2, '0')}';

      final item = AppointmentItem(
        id: 'test-456',
        therapistName: 'Kedota Therapist',
        serviceType: 'Home Care',
        date: dateStr,
        time: '10:00',
        status: AppointmentStatus.mendatang,
        paymentStatus: 'unpaid',
        paymentPlan: 'dp',
        amountDue: 150000,
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: AppointmentDetailScreen(item: item),
        ),
      );
      await tester.pumpAndSettle();

      final rescheduleFinder = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data == 'Ubah Jadwal Janji Temu' ||
                w.data == 'Reschedule Appointment'),
      );
      final payFinder = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data == 'Lunasi Pembayaran' || w.data == 'Pay Balance'),
      );

      expect(rescheduleFinder, findsOneWidget);
      expect(payFinder, findsOneWidget);

      final rescheduleRect = tester.getRect(
        find
            .ancestor(of: rescheduleFinder, matching: find.byType(Container))
            .first,
      );
      final payRect = tester.getRect(
        find.ancestor(of: payFinder, matching: find.byType(Container)).first,
      );

      expect(rescheduleRect.height, greaterThanOrEqualTo(48));
      expect(rescheduleRect.height, lessThan(120));
      expect(payRect.height, equals(rescheduleRect.height));
      expect(rescheduleRect.top, greaterThan(600));
    },
  );
}
