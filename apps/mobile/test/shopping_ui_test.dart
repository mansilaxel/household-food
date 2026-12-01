import 'package:flutter_test/flutter_test.dart';
import 'package:household_food/features/household/domain/household_models.dart';
import 'package:household_food/features/planning/domain/planning_models.dart';
import 'package:household_food/features/planning/presentation/plan_tab.dart';
import 'package:household_food/features/shopping/domain/shopping_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets(
    'generates shopping list from Plan tab preview, adds manual item, checks off, and completes list',
    (tester) async {
      usePhoneViewport(tester);
      const householdId = '00000000-0000-0000-0000-000000000001';
      final monday = formatIsoDate(mondayOfWeek(DateTime.now()));
      final householdRepo = FakeHouseholdRepository(
        households: const [
          Household(
            id: householdId,
            name: 'Home',
            timezone: 'Europe/Brussels',
            trackingMode: 'plan_only',
            allowMemberInvites: false,
            role: 'owner',
            createdAt: '2026-11-30T22:00:00Z',
          ),
        ],
      );
      final planningRepo = FakePlanningRepository(
        meals: [
          PlannedMeal(
            id: 'meal-1',
            mealPlanId: 'plan-1',
            mealDate: monday,
            mealFamilyCode: 'dinner',
            recipeId: 'rec-1',
            recipeVersionId: 'ver-1',
            recipeVersionNumber: 1,
            title: 'Pancakes',
            servings: 4,
            notes: '',
            status: 'planned',
            sortOrder: 0,
            preparedMealId: null,
            conflictingAllergens: const [],
            hasAllergenConflict: false,
          ),
        ],
      );
      final shoppingRepo = FakeShoppingRepository(
        previewItems: const [
          GeneratedShoppingPreviewItem(
            ingredientId: 'ing-milk',
            displayName: 'Milk',
            categoryCode: 'dairy_eggs',
            categoryName: 'Dairy & Eggs',
            quantity: '1.2',
            unitCode: 'l',
            unitSymbol: 'L',
            action: 'add',
          ),
        ],
      );

      await tester.pumpWidget(
        buildTestApp(
          authRepo: FakeAuthRepository(initialSession: testSession),
          householdRepo: householdRepo,
          planningRepo: planningRepo,
          shoppingRepo: shoppingRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Go to Plan tab -> Generate shopping list -> Preview -> Add to list.
      await tester.tap(find.text('Plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate shopping list'));
      await tester.pumpAndSettle();

      expect(find.text('Add from meal plan'), findsOneWidget);
      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('1.2 L · Dairy & Eggs'), findsOneWidget);

      await tester.tap(find.text('Add to list'));
      await tester.pumpAndSettle();

      // Switches automatically to Shopping tab with Milk present.
      expect(find.text('Dairy & Eggs'), findsOneWidget);
      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('1.2 L · Meal plan'), findsOneWidget);

      // Quick-add a manual item.
      await tester.enterText(find.byType(TextField), 'Paper towels');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();

      expect(find.text('Paper towels'), findsOneWidget);
      expect(find.text('Manual'), findsOneWidget);

      // Change aisle of Paper towels to Household & Cleaning.
      await tester.tap(find.byType(PopupMenuButton<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change aisle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Household & Cleaning'));
      await tester.pumpAndSettle();
      expect(find.text('Household & Cleaning'), findsOneWidget);

      // Check off Milk.
      await tester.tap(find.text('Milk'));
      await tester.pumpAndSettle();
      expect(shoppingRepo.items.first.isChecked, isTrue);

      // Complete list -> empties active list.
      await tester.tap(find.text('Complete list'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Complete list'));
      await tester.pumpAndSettle();

      expect(find.text('Shopping list is empty'), findsOneWidget);
    },
  );
}
