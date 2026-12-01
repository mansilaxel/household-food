import 'package:flutter_test/flutter_test.dart';
import 'package:household_food/features/household/domain/household_models.dart';
import 'package:household_food/features/planning/domain/planning_models.dart';
import 'package:household_food/features/planning/presentation/plan_tab.dart';
import 'package:household_food/features/shopping/domain/shopping_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  test('parseShoppingInput derives quantity and unit cleanly', () {
    final p1 = parseShoppingInput('4 kip');
    expect(p1.quantity, '4');
    expect(p1.unitCode, 'pcs');
    expect(p1.term, 'kip');

    final p2 = parseShoppingInput('500g pasta');
    expect(p2.quantity, '500');
    expect(p2.unitCode, 'g');
    expect(p2.term, 'pasta');

    final p3 = parseShoppingInput('1,5 L melk');
    expect(p3.quantity, '1.5');
    expect(p3.unitCode, 'l');
    expect(p3.term, 'melk');

    final p4 = parseShoppingInput('WC-papier');
    expect(p4.quantity, isNull);
    expect(p4.unitCode, isNull);
    expect(p4.term, 'WC-papier');
  });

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

      // Let the confirmation SnackBar dismiss before tapping the FAB.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Add a manual item via consistent FAB + rapid-add sheet.
      await tester.tap(find.text('Add item'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Paper towels');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add: Paper towels'));
      await tester.pumpAndSettle();

      // Sheet stays open for rapid-adding: type "4 kip" -> pulls up Chicken breast.
      await tester.enterText(find.byType(TextField), '4 kip');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('4 Chicken breast'), findsOneWidget);

      // Tap ... to customize details (e.g. note "fresh"), then Add.
      await tester.tap(find.byIcon(Icons.more_horiz).first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Notes (optional)'),
        'fresh',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();

      // Close rapid-add sheet.
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('Paper towels'), findsOneWidget);
      expect(
        shoppingRepo.items.any((i) => i.quantity == '4' && i.note == 'fresh'),
        isTrue,
      );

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

  testWidgets('reloads shopping list and aisles live when language changes', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final householdRepo = FakeHouseholdRepository(
      households: const [
        Household(
          id: '00000000-0000-0000-0000-000000000001',
          name: 'Home',
          timezone: 'Europe/Brussels',
          trackingMode: 'plan_only',
          allowMemberInvites: false,
          role: 'owner',
          createdAt: '2026-11-30T22:00:00Z',
        ),
      ],
    );
    final shoppingRepo = FakeShoppingRepository();

    await tester.pumpWidget(
      buildTestApp(
        authRepo: FakeAuthRepository(initialSession: testSession),
        householdRepo: householdRepo,
        shoppingRepo: shoppingRepo,
        initialLocaleCode: 'en',
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Shopping'));
    await tester.pumpAndSettle();
    expect(shoppingRepo.getActiveListCalls, 1);

    // Open Settings and switch language to Dutch.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nederlands'));
    await tester.pumpAndSettle();

    // ShoppingTab reloaded immediately in the background with the new locale.
    expect(shoppingRepo.getActiveListCalls, 2);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Boodschappenlijst is leeg'), findsOneWidget);
  });
}
