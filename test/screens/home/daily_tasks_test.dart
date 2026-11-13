import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kedotaapp/l10n/app_language.dart';
import 'package:kedotaapp/screens/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://dummy.supabase.co',
      anonKey: 'dummy-anon-key',
    );
  });

  tearDown(() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  });

  Widget buildTestWidget() {
    return const MaterialApp(
      home: Scaffold(
        body: HomeBody(),
      ),
    );
  }

  testWidgets('Independent Tasks start empty and can be checked', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    // Checkboxes should initially all be unchecked
    expect(find.byIcon(Icons.check_box_outline_blank), findsNWidgets(4));
    expect(find.byIcon(Icons.check_box_outlined), findsNothing);

    // Tap first task via its subtitle (2 set × 10 kali) which is constant across locales
    final firstTaskFinder = find.text('2 set × 10 kali');
    await tester.ensureVisible(firstTaskFinder);
    await tester.tap(firstTaskFinder);
    await tester.pumpAndSettle();

    // Now 1 is checked, 3 unchecked
    expect(find.byIcon(Icons.check_box_outlined), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNWidgets(3));

    // Verify written to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final today = '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';
    expect(prefs.getString('independent_tasks_date'), equals(today));
    expect(prefs.getStringList('independent_tasks_completed'), equals(['0']));
  });

  testWidgets('Independent Tasks preserve check state on the same day', (tester) async {
    final today = '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';
    SharedPreferences.setMockInitialValues({
      'independent_tasks_date': today,
      'independent_tasks_completed': ['0', '2'],
    });

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    // Tasks 0 and 2 are checked
    expect(find.byIcon(Icons.check_box_outlined), findsNWidgets(2));
    expect(find.byIcon(Icons.check_box_outline_blank), findsNWidgets(2));
  });

  testWidgets('Independent Tasks automatically reset when the day changes', (tester) async {
    // Yesterday's date
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yesterdayStr = '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

    SharedPreferences.setMockInitialValues({
      'independent_tasks_date': yesterdayStr,
      'independent_tasks_completed': ['0', '1', '2'],
    });

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    // Should be automatically reset to 0 checked
    expect(find.byIcon(Icons.check_box_outlined), findsNothing);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNWidgets(4));

    // SharedPreferences date should be updated to today
    final prefs = await SharedPreferences.getInstance();
    final today = '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';
    expect(prefs.getString('independent_tasks_date'), equals(today));
    expect(prefs.getStringList('independent_tasks_completed'), isEmpty);
  });

  testWidgets('Checking all tasks marks all completed and unchecking updates state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    // Check all 4 items by tapping each row
    for (int i = 0; i < 4; i++) {
      final blankCheckboxes = find.byIcon(Icons.check_box_outline_blank);
      await tester.ensureVisible(blankCheckboxes.first);
      await tester.tap(blankCheckboxes.first);
      await tester.pumpAndSettle();
    }

    expect(find.byIcon(Icons.check_box_outlined), findsNWidgets(4));
    expect(find.byIcon(Icons.check_box_outline_blank), findsNothing);

    // Uncheck one item
    final checkedBoxes = find.byIcon(Icons.check_box_outlined);
    await tester.tap(checkedBoxes.first);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.check_box_outlined), findsNWidgets(3));
    expect(find.byIcon(Icons.check_box_outline_blank), findsOneWidget);
  });
}
