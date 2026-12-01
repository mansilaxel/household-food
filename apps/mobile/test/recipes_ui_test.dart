import 'package:flutter_test/flutter_test.dart';
import 'package:household_food/features/household/domain/household_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets(
    'creates a recipe with a local ingredient, flags allergen conflicts, and filters safe recipes',
    (tester) async {
      usePhoneViewport(tester);
      const householdId = '00000000-0000-0000-0000-000000000001';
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
      final recipeRepo = FakeRecipeRepository();

      await tester.pumpWidget(
        buildTestApp(
          authRepo: FakeAuthRepository(initialSession: testSession),
          householdRepo: householdRepo,
          recipeRepo: recipeRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Lands directly on Recipes without a household picker step.
      expect(find.text('No recipes yet'), findsOneWidget);

      // Create a recipe using global Milk + a brand-new local ingredient.
      await tester.tap(find.text('New recipe'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Recipe title'),
        'Creamy Soup',
      );

      await tester.tap(find.text('Add ingredient'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Milk').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add ingredient'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add local ingredient'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet).last,
          matching: find.byType(TextField),
        ),
        'Secret Spice Mix',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet).last,
          matching: find.widgetWithText(FilledButton, 'Save'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Secret Spice Mix'), findsOneWidget);
      expect(find.text('Local'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.widgetWithText(TextFormField, 'Steps 1'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Steps 1'),
        'Simmer everything gently.',
      );

      // Derived allergens update live from ingredients before saving, with no overlap in May contain.
      await tester.scrollUntilVisible(
        find.text('Contains (derived)'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Contains (derived)'), findsOneWidget);
      expect(find.widgetWithText(Chip, 'Milk'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Milk'), findsNothing);

      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();

      expect(find.text('Creamy Soup'), findsOneWidget);
      expect(find.text('Safe'), findsOneWidget);

      // Set Milk as hard allergen in Household -> Allergens & Diet.
      await tester.tap(find.byTooltip('Household'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Allergens & Diet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Milk'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      // Return to Recipes: badge now shows Allergens warning; tapping it shows danger details.
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Allergens'), findsOneWidget);
      await tester.tap(find.text('Allergens'));
      await tester.pumpAndSettle();
      expect(find.text('Allergen information'), findsOneWidget);
      expect(
        find.text('Conflicts with household allergens: Milk'),
        findsOneWidget,
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Open search-bar Filters sheet and toggle Safe for household -> recipe is hard-excluded.
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Safe for household'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Creamy Soup'), findsNothing);
      expect(find.text('No recipes yet'), findsOneWidget);
    },
  );

  testWidgets('switches UI language live between EN, NL, and FR', (
    tester,
  ) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(
      buildTestApp(
        authRepo: FakeAuthRepository(initialSession: testSession),
        initialLocaleCode: 'en',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Set up your home'), findsOneWidget);

    await tester.tap(find.byTooltip('Account & Security'));
    await tester.pumpAndSettle();

    // Switch to Dutch.
    await tester.tap(find.text('Nederlands'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Beveiliging'), findsOneWidget);
    expect(find.text('Herstelcodes'), findsOneWidget);

    // Switch to French.
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(find.text('Compte & Sécurité'), findsOneWidget);
    expect(find.text('Codes de récupération'), findsOneWidget);
  });
}
