import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/screens/home/appointment_detail_screen.dart';
import 'package:kedotaapp/screens/home/history_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Expired paid appointment renders Contact Support button with visible text', (tester) async {
    // Past appointment (more than 24 hours ago)
    final pastDate = DateTime.now().subtract(const Duration(days: 3));
    final dateStr = '${pastDate.year}-${pastDate.month.toString().padLeft(2, '0')}-${pastDate.day.toString().padLeft(2, '0')}';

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

    // Simulate device with 48px bottom system inset (e.g. Android 15 edge-to-edge gesture bar)
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          padding: EdgeInsets.only(bottom: 48),
          viewPadding: EdgeInsets.only(bottom: 48),
        ),
        child: MaterialApp(
          home: AppointmentDetailScreen(item: item),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify the contact customer service button label is present and visible
    final contactButtonText = find.text('Hubungi CS');
    final contactSupportText = find.text('Contact Support');
    final buttonFinder = find.byWidgetPredicate(
      (w) => w is Text && (w.data == 'Hubungi CS' || w.data == 'Contact Support'),
    );

    expect(buttonFinder, findsOneWidget);

    // Verify the button has adequate height (not squished to 8px)
    final buttonSize = tester.getSize(buttonFinder);
    expect(buttonSize.height, greaterThan(10));
  });
}
