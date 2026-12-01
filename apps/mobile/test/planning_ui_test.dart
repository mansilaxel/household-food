import 'package:flutter_test/flutter_test.dart';
import 'package:household_food/features/household/domain/household_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets(
    'plans a meal on the Plan tab, marks it cooked with leftovers, and consumes leftover',
    (tester) async {
      usePhoneViewport(tester);
      const householdId = '00000000-0000-0000-0000-000000000001';
      final householdRepo = FakeHouseholdRepository(
        households: const [
          Household(
            id: householdId,
            name: 'Home',
            timezone: 'Europe/Brussels',
            trackingMode: 'cook',
            allowMemberInvites: false,
            role: 'owner',
            createdAt: '2026-11-30T22:00:00Z',
          ),
        ],
      );
      final planningRepo = FakePlanningRepository();

      await tester.pumpWidget(
        buildTestApp(
          authRepo: FakeAuthRepository(initialSession: testSession),
          householdRepo: householdRepo,
          planningRepo: planningRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Plan tab in NavigationBar.
      await tester.tap(find.text('Plan'));
      await tester.pumpAndSettle();
      expect(find.text('No meals planned this week'), findsOneWidget);

      // Add an ad-hoc planned meal.
      await tester.tap(find.text('Plan a meal'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Meal name'),
        'Lasagna',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(find.text('Lasagna'), findsOneWidget);
      expect(find.text('2 servings · Planned'), findsOneWidget);

      // Mark cooked and record 2 leftover portions in fridge.
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark cooked'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Leftover portions (optional)'),
        '2',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Mark cooked'));
      await tester.pumpAndSettle();

      expect(find.text('Leftovers'), findsOneWidget);
      expect(find.text('2 portions'), findsOneWidget);
      expect(find.text('2 servings · Cooked'), findsOneWidget);

      // Mark leftover as eaten.
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eaten'));
      await tester.pumpAndSettle();

      expect(find.text('Leftovers'), findsNothing);
    },
  );
}
