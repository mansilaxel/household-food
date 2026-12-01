// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Flourish';

  @override
  String get signIn => 'Sign in';

  @override
  String get createAccount => 'Create account';

  @override
  String get signInSubtitle => 'Sign in to plan meals and shop together.';

  @override
  String get createAccountSubtitle =>
      'Create your account to start a household.';

  @override
  String get displayName => 'Display name';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get newPassword => 'New password';

  @override
  String get passwordHelper => 'At least 12 characters.';

  @override
  String get pleaseWait => 'Please wait...';

  @override
  String get resetPasswordWithCode => 'Reset password with recovery code';

  @override
  String get resetPasswordTitle => 'Reset password';

  @override
  String get resetPasswordDesc =>
      'Enter one of your one-time recovery codes. All active sessions will be signed out.';

  @override
  String get recoveryCode => 'Recovery code';

  @override
  String get resetting => 'Resetting...';

  @override
  String get passwordResetSuccess =>
      'Password reset. Sign in with your new password.';

  @override
  String serverLabel(String url) {
    return 'Server: $url';
  }

  @override
  String get householdsTitle => 'Households';

  @override
  String get newHousehold => 'New household';

  @override
  String get newHouseholdSubtitle =>
      'Name the home or group you cook and shop with.';

  @override
  String get householdName => 'Household name';

  @override
  String get createHousehold => 'Create household';

  @override
  String get joinHouseholdTitle => 'Join a household';

  @override
  String get joinHouseholdSubtitle =>
      'Paste the invite link or token shared with you.';

  @override
  String get inviteLinkOrToken => 'Invite link or token';

  @override
  String get joinHousehold => 'Join household';

  @override
  String get joinWithInvite => 'Join with invite';

  @override
  String get noHouseholdYet => 'No household yet';

  @override
  String get noHouseholdHint =>
      'Create a household or join one with an invite link.';

  @override
  String get cancel => 'Cancel';

  @override
  String get retry => 'Retry';

  @override
  String get save => 'Save';

  @override
  String get saveSettings => 'Save settings';

  @override
  String get saving => 'Saving...';

  @override
  String get accountAndSecurity => 'Account & Security';

  @override
  String get language => 'Language';

  @override
  String get systemDefault => 'System default';

  @override
  String get recoveryCodes => 'Recovery codes';

  @override
  String get recoveryCodesDesc =>
      'Use a one-time recovery code to reset your password if you forget it. Codes are shown only once, and generating new codes invalidates all previous ones.';

  @override
  String get generateRecoveryCodes => 'Generate recovery codes';

  @override
  String get regenerateRecoveryCodes => 'Regenerate recovery codes';

  @override
  String get copyAllCodes => 'Copy all codes';

  @override
  String get codesCopied => 'Recovery codes copied to clipboard';

  @override
  String get signOut => 'Sign out';

  @override
  String get tabRecipes => 'Recipes';

  @override
  String get tabMembers => 'Members';

  @override
  String get tabInvites => 'Invites';

  @override
  String get tabSettings => 'Settings';

  @override
  String get timezone => 'Timezone';

  @override
  String get householdTimezone => 'Household timezone';

  @override
  String get filterTimezones => 'Filter timezones';

  @override
  String get deviceTimezone => 'Device timezone';

  @override
  String get trackingMode => 'Tracking mode';

  @override
  String get modePlan => 'Plan';

  @override
  String get modeCook => 'Cook';

  @override
  String get modeOptimizer => 'Optimizer';

  @override
  String get allowMemberInvites => 'Allow members to invite';

  @override
  String get allowMemberInvitesSubtitle =>
      'Members can create invite links for new people.';

  @override
  String get ownerOnlySettings =>
      'Only the household owner can change settings.';

  @override
  String get ownerOnlyInvites => 'Only the household owner can invite people.';

  @override
  String get settingsSaved => 'Household settings saved';

  @override
  String get recipesSearchHint => 'Search recipes';

  @override
  String get safeForHousehold => 'Safe for household';

  @override
  String get newRecipe => 'New recipe';

  @override
  String get editRecipe => 'Edit recipe';

  @override
  String get noRecipesYet => 'No recipes yet';

  @override
  String get noRecipesHint =>
      'Add your first household recipe to start building your cookbook.';

  @override
  String get allergensAndDiet => 'Allergens & Diet';

  @override
  String get allergenDisclaimer =>
      'Allergen warnings are informational and do not replace medical advice or checking product labels.';

  @override
  String get containsAllergens => 'Contains (derived)';

  @override
  String get mayContainAllergens => 'May contain';

  @override
  String allergenConflictWarning(String allergens) {
    return 'Conflicts with household allergens: $allergens';
  }

  @override
  String servingsLabel(int count) {
    return '$count servings';
  }

  @override
  String versionBadge(int version) {
    return 'v$version';
  }

  @override
  String get ingredientsSection => 'Ingredients';

  @override
  String get stepsSection => 'Steps';

  @override
  String get addIngredient => 'Add ingredient';

  @override
  String get addStep => 'Add step';

  @override
  String get recipeTitle => 'Recipe title';

  @override
  String get descriptionOptional => 'Description (optional)';

  @override
  String get servings => 'Servings';

  @override
  String get prepMinutes => 'Prep (min)';

  @override
  String get cookMinutes => 'Cook (min)';

  @override
  String get cuisine => 'Cuisine';

  @override
  String get mealFamily => 'Meal type';

  @override
  String get pickIngredient => 'Pick ingredient';

  @override
  String get searchIngredients => 'Search ingredients';

  @override
  String get addLocalIngredient => 'Add local ingredient';

  @override
  String get localBadge => 'Local';

  @override
  String get quantity => 'Quantity';

  @override
  String get unit => 'Unit';

  @override
  String get myAllergensTitle => 'My hard allergens (EU-14)';

  @override
  String get myAllergensDesc =>
      'Recipes containing these allergens are flagged and excluded when safe filtering is on.';

  @override
  String get myDietsTitle => 'Dietary preferences';

  @override
  String householdAllergensSummary(String allergens) {
    return 'Active household allergens: $allergens';
  }

  @override
  String get dietaryProfileSaved => 'Dietary profile saved';

  @override
  String get archiveRecipe => 'Archive recipe';

  @override
  String get recipeArchived => 'Recipe archived';

  @override
  String get recipeSaved => 'Recipe saved';

  @override
  String get householdAndSettings => 'Household & Settings';

  @override
  String get householdSection => 'Household';

  @override
  String get appAndAccountSection => 'App & Account';

  @override
  String get switchHousehold => 'Switch household';

  @override
  String get switchOrAddHousehold => 'Switch or add household';

  @override
  String get householdSettings => 'Household settings';

  @override
  String get onboardingTitle => 'Set up your home';

  @override
  String get onboardingSubtitle =>
      'Create a household for your recipes and meals, or join an existing one with an invite link.';

  @override
  String get errorNetwork => 'Cannot reach the server. Check your connection.';

  @override
  String get errorTimeout => 'The server took too long to respond.';

  @override
  String get errorInvalidResponse => 'The server returned an invalid response.';

  @override
  String get errorStartupTitle => 'Could not start the app.';

  @override
  String get errorStartupSubtitle => 'Check your connection and try again.';

  @override
  String get errorLoadHousehold => 'Could not load your household.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get filters => 'Filters';

  @override
  String get safeBadge => 'Safe';

  @override
  String get allergenWarningBadge => 'Allergens';

  @override
  String get allergenInfoTitle => 'Allergen information';

  @override
  String get noAllergensDetected =>
      'No EU-14 allergens detected in this recipe.';

  @override
  String get derivedAllergensHint =>
      'Automatically detected from your ingredients.';

  @override
  String get noDerivedAllergens => 'None detected from ingredients yet.';

  @override
  String get mayContainHint =>
      'Optional — only for possible traces or cross-contamination not already listed above.';

  @override
  String get close => 'Close';

  @override
  String get done => 'Done';

  @override
  String get tabPlan => 'Plan';

  @override
  String get tabShopping => 'Shopping';

  @override
  String get addPlannedMeal => 'Plan a meal';

  @override
  String get planThisMeal => 'Plan this meal';

  @override
  String get pickRecipeOptional => 'Recipe (optional)';

  @override
  String get adHocMealTitle => 'Meal name';

  @override
  String get mealDate => 'Date';

  @override
  String get notesOptional => 'Notes (optional)';

  @override
  String get noMealsPlanned => 'No meals planned this week';

  @override
  String get noMealsPlannedHint =>
      'Add a recipe or quick meal to start planning your week.';

  @override
  String get statusPlanned => 'Planned';

  @override
  String get statusCooking => 'Cooking';

  @override
  String get statusCooked => 'Cooked';

  @override
  String get statusSkipped => 'Skipped';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get startCooking => 'Start cooking';

  @override
  String get markCooked => 'Mark cooked';

  @override
  String get skipMeal => 'Skip';

  @override
  String get cancelMeal => 'Cancel';

  @override
  String get deleteMeal => 'Delete';

  @override
  String get saveLeftoversPrompt => 'Any leftovers to track?';

  @override
  String get leftoverPortionsOptional => 'Leftover portions (optional)';

  @override
  String get storageFridge => 'Fridge';

  @override
  String get storageFreezer => 'Freezer';

  @override
  String get storagePantry => 'Pantry';

  @override
  String get leftoversTitle => 'Leftovers';

  @override
  String get leftoverEat => 'Eaten';

  @override
  String get leftoverFreeze => 'Freeze';

  @override
  String get leftoverDiscard => 'Discard';

  @override
  String portionsLabel(String count) {
    return '$count portions';
  }

  @override
  String get generateShoppingList => 'Generate shopping list';

  @override
  String get shoppingEmptyTitle => 'Shopping list is empty';

  @override
  String get shoppingEmptyHint =>
      'Add items manually or generate them from your meal plan.';

  @override
  String get addShoppingItemHint => 'Add an item...';

  @override
  String get addItem => 'Add';

  @override
  String get completeShoppingList => 'Complete list';

  @override
  String get completeShoppingConfirm =>
      'Archive this shopping list and start a fresh one?';

  @override
  String get shoppingListCompleted => 'Shopping list completed';

  @override
  String get generatePreviewTitle => 'Add from meal plan';

  @override
  String get generatePreviewEmpty =>
      'No planned recipes with ingredients in this week.';

  @override
  String get generateApply => 'Add to list';

  @override
  String get generatedItemsAdded => 'Shopping list updated from meal plan';

  @override
  String get sourceManual => 'Manual';

  @override
  String get sourceMealPlan => 'Meal plan';

  @override
  String get sourceRecipe => 'Recipe';

  @override
  String get actionAdd => 'New';

  @override
  String get actionUpdate => 'Update';

  @override
  String get changeCategory => 'Change aisle';

  @override
  String get chooseCategory => 'Choose aisle';

  @override
  String get addShoppingItem => 'Add item';

  @override
  String get aisleAuto => 'Aisle (auto)';

  @override
  String get quantityOptional => 'Quantity (optional)';
}
