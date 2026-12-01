import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_nl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
    Locale('nl'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Flourish'**
  String get appName;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @signInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to plan meals and shop together.'**
  String get signInSubtitle;

  /// No description provided for @createAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account to start a household.'**
  String get createAccountSubtitle;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @passwordHelper.
  ///
  /// In en, this message translates to:
  /// **'At least 12 characters.'**
  String get passwordHelper;

  /// No description provided for @pleaseWait.
  ///
  /// In en, this message translates to:
  /// **'Please wait...'**
  String get pleaseWait;

  /// No description provided for @resetPasswordWithCode.
  ///
  /// In en, this message translates to:
  /// **'Reset password with recovery code'**
  String get resetPasswordWithCode;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPasswordTitle;

  /// No description provided for @resetPasswordDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter one of your one-time recovery codes. All active sessions will be signed out.'**
  String get resetPasswordDesc;

  /// No description provided for @recoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get recoveryCode;

  /// No description provided for @resetting.
  ///
  /// In en, this message translates to:
  /// **'Resetting...'**
  String get resetting;

  /// No description provided for @passwordResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password reset. Sign in with your new password.'**
  String get passwordResetSuccess;

  /// No description provided for @serverLabel.
  ///
  /// In en, this message translates to:
  /// **'Server: {url}'**
  String serverLabel(String url);

  /// No description provided for @householdsTitle.
  ///
  /// In en, this message translates to:
  /// **'Households'**
  String get householdsTitle;

  /// No description provided for @newHousehold.
  ///
  /// In en, this message translates to:
  /// **'New household'**
  String get newHousehold;

  /// No description provided for @newHouseholdSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Name the home or group you cook and shop with.'**
  String get newHouseholdSubtitle;

  /// No description provided for @householdName.
  ///
  /// In en, this message translates to:
  /// **'Household name'**
  String get householdName;

  /// No description provided for @createHousehold.
  ///
  /// In en, this message translates to:
  /// **'Create household'**
  String get createHousehold;

  /// No description provided for @joinHouseholdTitle.
  ///
  /// In en, this message translates to:
  /// **'Join a household'**
  String get joinHouseholdTitle;

  /// No description provided for @joinHouseholdSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Paste the invite link or token shared with you.'**
  String get joinHouseholdSubtitle;

  /// No description provided for @inviteLinkOrToken.
  ///
  /// In en, this message translates to:
  /// **'Invite link or token'**
  String get inviteLinkOrToken;

  /// No description provided for @joinHousehold.
  ///
  /// In en, this message translates to:
  /// **'Join household'**
  String get joinHousehold;

  /// No description provided for @joinWithInvite.
  ///
  /// In en, this message translates to:
  /// **'Join with invite'**
  String get joinWithInvite;

  /// No description provided for @noHouseholdYet.
  ///
  /// In en, this message translates to:
  /// **'No household yet'**
  String get noHouseholdYet;

  /// No description provided for @noHouseholdHint.
  ///
  /// In en, this message translates to:
  /// **'Create a household or join one with an invite link.'**
  String get noHouseholdHint;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveSettings.
  ///
  /// In en, this message translates to:
  /// **'Save settings'**
  String get saveSettings;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get saving;

  /// No description provided for @accountAndSecurity.
  ///
  /// In en, this message translates to:
  /// **'Account & Security'**
  String get accountAndSecurity;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @systemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemDefault;

  /// No description provided for @recoveryCodes.
  ///
  /// In en, this message translates to:
  /// **'Recovery codes'**
  String get recoveryCodes;

  /// No description provided for @recoveryCodesDesc.
  ///
  /// In en, this message translates to:
  /// **'Use a one-time recovery code to reset your password if you forget it. Codes are shown only once, and generating new codes invalidates all previous ones.'**
  String get recoveryCodesDesc;

  /// No description provided for @generateRecoveryCodes.
  ///
  /// In en, this message translates to:
  /// **'Generate recovery codes'**
  String get generateRecoveryCodes;

  /// No description provided for @regenerateRecoveryCodes.
  ///
  /// In en, this message translates to:
  /// **'Regenerate recovery codes'**
  String get regenerateRecoveryCodes;

  /// No description provided for @copyAllCodes.
  ///
  /// In en, this message translates to:
  /// **'Copy all codes'**
  String get copyAllCodes;

  /// No description provided for @codesCopied.
  ///
  /// In en, this message translates to:
  /// **'Recovery codes copied to clipboard'**
  String get codesCopied;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @tabRecipes.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get tabRecipes;

  /// No description provided for @tabMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get tabMembers;

  /// No description provided for @tabInvites.
  ///
  /// In en, this message translates to:
  /// **'Invites'**
  String get tabInvites;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @timezone.
  ///
  /// In en, this message translates to:
  /// **'Timezone'**
  String get timezone;

  /// No description provided for @householdTimezone.
  ///
  /// In en, this message translates to:
  /// **'Household timezone'**
  String get householdTimezone;

  /// No description provided for @filterTimezones.
  ///
  /// In en, this message translates to:
  /// **'Filter timezones'**
  String get filterTimezones;

  /// No description provided for @deviceTimezone.
  ///
  /// In en, this message translates to:
  /// **'Device timezone'**
  String get deviceTimezone;

  /// No description provided for @trackingMode.
  ///
  /// In en, this message translates to:
  /// **'Tracking mode'**
  String get trackingMode;

  /// No description provided for @modePlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get modePlan;

  /// No description provided for @modeCook.
  ///
  /// In en, this message translates to:
  /// **'Cook'**
  String get modeCook;

  /// No description provided for @modeOptimizer.
  ///
  /// In en, this message translates to:
  /// **'Optimizer'**
  String get modeOptimizer;

  /// No description provided for @allowMemberInvites.
  ///
  /// In en, this message translates to:
  /// **'Allow members to invite'**
  String get allowMemberInvites;

  /// No description provided for @allowMemberInvitesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Members can create invite links for new people.'**
  String get allowMemberInvitesSubtitle;

  /// No description provided for @ownerOnlySettings.
  ///
  /// In en, this message translates to:
  /// **'Only the household owner can change settings.'**
  String get ownerOnlySettings;

  /// No description provided for @ownerOnlyInvites.
  ///
  /// In en, this message translates to:
  /// **'Only the household owner can invite people.'**
  String get ownerOnlyInvites;

  /// No description provided for @settingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Household settings saved'**
  String get settingsSaved;

  /// No description provided for @recipesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search recipes'**
  String get recipesSearchHint;

  /// No description provided for @safeForHousehold.
  ///
  /// In en, this message translates to:
  /// **'Safe for household'**
  String get safeForHousehold;

  /// No description provided for @newRecipe.
  ///
  /// In en, this message translates to:
  /// **'New recipe'**
  String get newRecipe;

  /// No description provided for @editRecipe.
  ///
  /// In en, this message translates to:
  /// **'Edit recipe'**
  String get editRecipe;

  /// No description provided for @noRecipesYet.
  ///
  /// In en, this message translates to:
  /// **'No recipes yet'**
  String get noRecipesYet;

  /// No description provided for @noRecipesHint.
  ///
  /// In en, this message translates to:
  /// **'Add your first household recipe to start building your cookbook.'**
  String get noRecipesHint;

  /// No description provided for @allergensAndDiet.
  ///
  /// In en, this message translates to:
  /// **'Allergens & Diet'**
  String get allergensAndDiet;

  /// No description provided for @allergenDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Allergen warnings are informational and do not replace medical advice or checking product labels.'**
  String get allergenDisclaimer;

  /// No description provided for @containsAllergens.
  ///
  /// In en, this message translates to:
  /// **'Contains (derived)'**
  String get containsAllergens;

  /// No description provided for @mayContainAllergens.
  ///
  /// In en, this message translates to:
  /// **'May contain'**
  String get mayContainAllergens;

  /// No description provided for @allergenConflictWarning.
  ///
  /// In en, this message translates to:
  /// **'Conflicts with household allergens: {allergens}'**
  String allergenConflictWarning(String allergens);

  /// No description provided for @servingsLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} servings'**
  String servingsLabel(int count);

  /// No description provided for @versionBadge.
  ///
  /// In en, this message translates to:
  /// **'v{version}'**
  String versionBadge(int version);

  /// No description provided for @ingredientsSection.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get ingredientsSection;

  /// No description provided for @stepsSection.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get stepsSection;

  /// No description provided for @addIngredient.
  ///
  /// In en, this message translates to:
  /// **'Add ingredient'**
  String get addIngredient;

  /// No description provided for @addStep.
  ///
  /// In en, this message translates to:
  /// **'Add step'**
  String get addStep;

  /// No description provided for @recipeTitle.
  ///
  /// In en, this message translates to:
  /// **'Recipe title'**
  String get recipeTitle;

  /// No description provided for @descriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get descriptionOptional;

  /// No description provided for @servings.
  ///
  /// In en, this message translates to:
  /// **'Servings'**
  String get servings;

  /// No description provided for @prepMinutes.
  ///
  /// In en, this message translates to:
  /// **'Prep (min)'**
  String get prepMinutes;

  /// No description provided for @cookMinutes.
  ///
  /// In en, this message translates to:
  /// **'Cook (min)'**
  String get cookMinutes;

  /// No description provided for @cuisine.
  ///
  /// In en, this message translates to:
  /// **'Cuisine'**
  String get cuisine;

  /// No description provided for @mealFamily.
  ///
  /// In en, this message translates to:
  /// **'Meal type'**
  String get mealFamily;

  /// No description provided for @pickIngredient.
  ///
  /// In en, this message translates to:
  /// **'Pick ingredient'**
  String get pickIngredient;

  /// No description provided for @searchIngredients.
  ///
  /// In en, this message translates to:
  /// **'Search ingredients'**
  String get searchIngredients;

  /// No description provided for @addLocalIngredient.
  ///
  /// In en, this message translates to:
  /// **'Add local ingredient'**
  String get addLocalIngredient;

  /// No description provided for @localBadge.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get localBadge;

  /// No description provided for @quantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantity;

  /// No description provided for @unit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unit;

  /// No description provided for @myAllergensTitle.
  ///
  /// In en, this message translates to:
  /// **'My hard allergens (EU-14)'**
  String get myAllergensTitle;

  /// No description provided for @myAllergensDesc.
  ///
  /// In en, this message translates to:
  /// **'Recipes containing these allergens are flagged and excluded when safe filtering is on.'**
  String get myAllergensDesc;

  /// No description provided for @myDietsTitle.
  ///
  /// In en, this message translates to:
  /// **'Dietary preferences'**
  String get myDietsTitle;

  /// No description provided for @householdAllergensSummary.
  ///
  /// In en, this message translates to:
  /// **'Active household allergens: {allergens}'**
  String householdAllergensSummary(String allergens);

  /// No description provided for @dietaryProfileSaved.
  ///
  /// In en, this message translates to:
  /// **'Dietary profile saved'**
  String get dietaryProfileSaved;

  /// No description provided for @archiveRecipe.
  ///
  /// In en, this message translates to:
  /// **'Archive recipe'**
  String get archiveRecipe;

  /// No description provided for @recipeArchived.
  ///
  /// In en, this message translates to:
  /// **'Recipe archived'**
  String get recipeArchived;

  /// No description provided for @recipeSaved.
  ///
  /// In en, this message translates to:
  /// **'Recipe saved'**
  String get recipeSaved;

  /// No description provided for @householdAndSettings.
  ///
  /// In en, this message translates to:
  /// **'Household & Settings'**
  String get householdAndSettings;

  /// No description provided for @householdSection.
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get householdSection;

  /// No description provided for @appAndAccountSection.
  ///
  /// In en, this message translates to:
  /// **'App & Account'**
  String get appAndAccountSection;

  /// No description provided for @switchHousehold.
  ///
  /// In en, this message translates to:
  /// **'Switch household'**
  String get switchHousehold;

  /// No description provided for @switchOrAddHousehold.
  ///
  /// In en, this message translates to:
  /// **'Switch or add household'**
  String get switchOrAddHousehold;

  /// No description provided for @householdSettings.
  ///
  /// In en, this message translates to:
  /// **'Household settings'**
  String get householdSettings;

  /// No description provided for @onboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your home'**
  String get onboardingTitle;

  /// No description provided for @onboardingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a household for your recipes and meals, or join an existing one with an invite link.'**
  String get onboardingSubtitle;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Check your connection.'**
  String get errorNetwork;

  /// No description provided for @errorTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to respond.'**
  String get errorTimeout;

  /// No description provided for @errorInvalidResponse.
  ///
  /// In en, this message translates to:
  /// **'The server returned an invalid response.'**
  String get errorInvalidResponse;

  /// No description provided for @errorStartupTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not start the app.'**
  String get errorStartupTitle;

  /// No description provided for @errorStartupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get errorStartupSubtitle;

  /// No description provided for @errorLoadHousehold.
  ///
  /// In en, this message translates to:
  /// **'Could not load your household.'**
  String get errorLoadHousehold;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @safeBadge.
  ///
  /// In en, this message translates to:
  /// **'Safe'**
  String get safeBadge;

  /// No description provided for @allergenWarningBadge.
  ///
  /// In en, this message translates to:
  /// **'Allergens'**
  String get allergenWarningBadge;

  /// No description provided for @allergenInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Allergen information'**
  String get allergenInfoTitle;

  /// No description provided for @noAllergensDetected.
  ///
  /// In en, this message translates to:
  /// **'No EU-14 allergens detected in this recipe.'**
  String get noAllergensDetected;

  /// No description provided for @derivedAllergensHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically detected from your ingredients.'**
  String get derivedAllergensHint;

  /// No description provided for @noDerivedAllergens.
  ///
  /// In en, this message translates to:
  /// **'None detected from ingredients yet.'**
  String get noDerivedAllergens;

  /// No description provided for @mayContainHint.
  ///
  /// In en, this message translates to:
  /// **'Optional — only for possible traces or cross-contamination not already listed above.'**
  String get mayContainHint;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @tabPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get tabPlan;

  /// No description provided for @tabShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get tabShopping;

  /// No description provided for @addPlannedMeal.
  ///
  /// In en, this message translates to:
  /// **'Plan a meal'**
  String get addPlannedMeal;

  /// No description provided for @planThisMeal.
  ///
  /// In en, this message translates to:
  /// **'Plan this meal'**
  String get planThisMeal;

  /// No description provided for @pickRecipeOptional.
  ///
  /// In en, this message translates to:
  /// **'Recipe (optional)'**
  String get pickRecipeOptional;

  /// No description provided for @adHocMealTitle.
  ///
  /// In en, this message translates to:
  /// **'Meal name'**
  String get adHocMealTitle;

  /// No description provided for @mealDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get mealDate;

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesOptional;

  /// No description provided for @noMealsPlanned.
  ///
  /// In en, this message translates to:
  /// **'No meals planned this week'**
  String get noMealsPlanned;

  /// No description provided for @noMealsPlannedHint.
  ///
  /// In en, this message translates to:
  /// **'Add a recipe or quick meal to start planning your week.'**
  String get noMealsPlannedHint;

  /// No description provided for @statusPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get statusPlanned;

  /// No description provided for @statusCooking.
  ///
  /// In en, this message translates to:
  /// **'Cooking'**
  String get statusCooking;

  /// No description provided for @statusCooked.
  ///
  /// In en, this message translates to:
  /// **'Cooked'**
  String get statusCooked;

  /// No description provided for @statusSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get statusSkipped;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @startCooking.
  ///
  /// In en, this message translates to:
  /// **'Start cooking'**
  String get startCooking;

  /// No description provided for @markCooked.
  ///
  /// In en, this message translates to:
  /// **'Mark cooked'**
  String get markCooked;

  /// No description provided for @skipMeal.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipMeal;

  /// No description provided for @cancelMeal.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelMeal;

  /// No description provided for @deleteMeal.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteMeal;

  /// No description provided for @saveLeftoversPrompt.
  ///
  /// In en, this message translates to:
  /// **'Any leftovers to track?'**
  String get saveLeftoversPrompt;

  /// No description provided for @leftoverPortionsOptional.
  ///
  /// In en, this message translates to:
  /// **'Leftover portions (optional)'**
  String get leftoverPortionsOptional;

  /// No description provided for @storageFridge.
  ///
  /// In en, this message translates to:
  /// **'Fridge'**
  String get storageFridge;

  /// No description provided for @storageFreezer.
  ///
  /// In en, this message translates to:
  /// **'Freezer'**
  String get storageFreezer;

  /// No description provided for @storagePantry.
  ///
  /// In en, this message translates to:
  /// **'Pantry'**
  String get storagePantry;

  /// No description provided for @leftoversTitle.
  ///
  /// In en, this message translates to:
  /// **'Leftovers'**
  String get leftoversTitle;

  /// No description provided for @leftoverEat.
  ///
  /// In en, this message translates to:
  /// **'Eaten'**
  String get leftoverEat;

  /// No description provided for @leftoverFreeze.
  ///
  /// In en, this message translates to:
  /// **'Freeze'**
  String get leftoverFreeze;

  /// No description provided for @leftoverDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get leftoverDiscard;

  /// No description provided for @portionsLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} portions'**
  String portionsLabel(String count);

  /// No description provided for @generateShoppingList.
  ///
  /// In en, this message translates to:
  /// **'Generate shopping list'**
  String get generateShoppingList;

  /// No description provided for @shoppingEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Shopping list is empty'**
  String get shoppingEmptyTitle;

  /// No description provided for @shoppingEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add items manually or generate them from your meal plan.'**
  String get shoppingEmptyHint;

  /// No description provided for @addShoppingItemHint.
  ///
  /// In en, this message translates to:
  /// **'Add an item...'**
  String get addShoppingItemHint;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addItem;

  /// No description provided for @completeShoppingList.
  ///
  /// In en, this message translates to:
  /// **'Complete list'**
  String get completeShoppingList;

  /// No description provided for @completeShoppingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Archive this shopping list and start a fresh one?'**
  String get completeShoppingConfirm;

  /// No description provided for @shoppingListCompleted.
  ///
  /// In en, this message translates to:
  /// **'Shopping list completed'**
  String get shoppingListCompleted;

  /// No description provided for @generatePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Add from meal plan'**
  String get generatePreviewTitle;

  /// No description provided for @generatePreviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No planned recipes with ingredients in this week.'**
  String get generatePreviewEmpty;

  /// No description provided for @generateApply.
  ///
  /// In en, this message translates to:
  /// **'Add to list'**
  String get generateApply;

  /// No description provided for @generatedItemsAdded.
  ///
  /// In en, this message translates to:
  /// **'Shopping list updated from meal plan'**
  String get generatedItemsAdded;

  /// No description provided for @sourceManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get sourceManual;

  /// No description provided for @sourceMealPlan.
  ///
  /// In en, this message translates to:
  /// **'Meal plan'**
  String get sourceMealPlan;

  /// No description provided for @sourceRecipe.
  ///
  /// In en, this message translates to:
  /// **'Recipe'**
  String get sourceRecipe;

  /// No description provided for @actionAdd.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get actionAdd;

  /// No description provided for @actionUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get actionUpdate;

  /// No description provided for @changeCategory.
  ///
  /// In en, this message translates to:
  /// **'Change aisle'**
  String get changeCategory;

  /// No description provided for @chooseCategory.
  ///
  /// In en, this message translates to:
  /// **'Choose aisle'**
  String get chooseCategory;

  /// No description provided for @addShoppingItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addShoppingItem;

  /// No description provided for @aisleAuto.
  ///
  /// In en, this message translates to:
  /// **'Aisle (auto)'**
  String get aisleAuto;

  /// No description provided for @quantityOptional.
  ///
  /// In en, this message translates to:
  /// **'Quantity (optional)'**
  String get quantityOptional;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr', 'nl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
    case 'nl':
      return AppLocalizationsNl();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
