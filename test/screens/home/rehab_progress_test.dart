import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/screens/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'https://dummy.supabase.co',
        anonKey: 'dummy-anon-key',
      );
    } catch (_) {}
  });

  Widget buildTestWidget() {
    return const MaterialApp(
      home: Scaffold(
        body: HomeBody(),
      ),
    );
  }

  testWidgets('Rehab progress card renders, opens dropdown, and switches metrics', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    // Scroll down to ensure progress section is rendered
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();

    // Verify Rehab Progress header is present
    final rehabHeaderFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          (widget.data == 'Rehabilitation Progress' ||
              widget.data == 'Progress Rehabilitasi'),
    );
    expect(rehabHeaderFinder, findsOneWidget);

    // Find the PopupMenuButton
    final popupFinder = find.byType(PopupMenuButton<int>);
    expect(popupFinder, findsOneWidget);

    // Tap to open popup menu
    await tester.tap(popupFinder);
    await tester.pumpAndSettle();

    // Verify all 4 metrics appear in popup menu
    expect(
      find.byWidgetPredicate((w) => w is Text && (w.data == 'ROM')),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data == 'Muscle Strength (MMT)' ||
                w.data == 'Kekuatan Otot (MMT)'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) => w is Text && (w.data == 'ODI')),
      findsOneWidget,
    );

    // Tap ROM to select it
    final romItemFinder = find.byWidgetPredicate(
      (w) => w is Text && w.data == 'ROM',
    ).last;
    await tester.tap(romItemFinder);
    await tester.pumpAndSettle();

    // Verify dropdown button now displays ROM
    expect(
      find.descendant(of: popupFinder, matching: find.text('ROM')),
      findsOneWidget,
    );
  });
}
