// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class AppLocalizationsNl extends AppLocalizations {
  AppLocalizationsNl([String locale = 'nl']) : super(locale);

  @override
  String get appName => 'Flourish';

  @override
  String get signIn => 'Aanmelden';

  @override
  String get createAccount => 'Account aanmaken';

  @override
  String get signInSubtitle =>
      'Meld je aan om maaltijden te plannen en samen boodschappen te doen.';

  @override
  String get createAccountSubtitle =>
      'Maak een account aan om een huishouden te starten.';

  @override
  String get displayName => 'Weergavenaam';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Wachtwoord';

  @override
  String get newPassword => 'Nieuw wachtwoord';

  @override
  String get passwordHelper => 'Minstens 12 tekens.';

  @override
  String get pleaseWait => 'Even geduld...';

  @override
  String get resetPasswordWithCode => 'Wachtwoord herstellen met herstelcode';

  @override
  String get resetPasswordTitle => 'Wachtwoord herstellen';

  @override
  String get resetPasswordDesc =>
      'Voer een van je eenmalige herstelcodes in. Alle actieve sessies worden afgemeld.';

  @override
  String get recoveryCode => 'Herstelcode';

  @override
  String get resetting => 'Herstellen...';

  @override
  String get passwordResetSuccess =>
      'Wachtwoord hersteld. Meld je aan met je nieuwe wachtwoord.';

  @override
  String serverLabel(String url) {
    return 'Server: $url';
  }

  @override
  String get householdsTitle => 'Huishoudens';

  @override
  String get newHousehold => 'Nieuw huishouden';

  @override
  String get newHouseholdSubtitle =>
      'Geef het huishouden of de groep een naam.';

  @override
  String get householdName => 'Naam van huishouden';

  @override
  String get createHousehold => 'Huishouden aanmaken';

  @override
  String get joinHouseholdTitle => 'Lid worden van huishouden';

  @override
  String get joinHouseholdSubtitle =>
      'Plak de uitnodigingslink of code die met je gedeeld is.';

  @override
  String get inviteLinkOrToken => 'Uitnodigingslink of code';

  @override
  String get joinHousehold => 'Lid worden';

  @override
  String get joinWithInvite => 'Deelnemen met uitnodiging';

  @override
  String get noHouseholdYet => 'Nog geen huishouden';

  @override
  String get noHouseholdHint =>
      'Maak een huishouden aan of neem deel met een uitnodigingslink.';

  @override
  String get cancel => 'Annuleren';

  @override
  String get retry => 'Opnieuw proberen';

  @override
  String get save => 'Opslaan';

  @override
  String get saveSettings => 'Instellingen opslaan';

  @override
  String get saving => 'Opslaan...';

  @override
  String get accountAndSecurity => 'Account & Beveiliging';

  @override
  String get language => 'Taal';

  @override
  String get systemDefault => 'Systeemstandaard';

  @override
  String get recoveryCodes => 'Herstelcodes';

  @override
  String get recoveryCodesDesc =>
      'Gebruik een eenmalige herstelcode om je wachtwoord te herstellen. Codes worden één keer getoond; nieuwe codes maken alle vorige ongeldig.';

  @override
  String get generateRecoveryCodes => 'Herstelcodes genereren';

  @override
  String get regenerateRecoveryCodes => 'Herstelcodes opnieuw genereren';

  @override
  String get copyAllCodes => 'Alle codes kopiëren';

  @override
  String get codesCopied => 'Herstelcodes gekopieerd naar klembord';

  @override
  String get signOut => 'Afmelden';

  @override
  String get tabRecipes => 'Recepten';

  @override
  String get tabMembers => 'Leden';

  @override
  String get tabInvites => 'Uitnodigingen';

  @override
  String get tabSettings => 'Instellingen';

  @override
  String get timezone => 'Tijdzone';

  @override
  String get householdTimezone => 'Tijdzone van huishouden';

  @override
  String get filterTimezones => 'Tijdzones filteren';

  @override
  String get deviceTimezone => 'Apparaattijdzone';

  @override
  String get trackingMode => 'Opvolgmodus';

  @override
  String get modePlan => 'Plannen';

  @override
  String get modeCook => 'Koken';

  @override
  String get modeOptimizer => 'Optimaliseren';

  @override
  String get allowMemberInvites => 'Leden mogen uitnodigen';

  @override
  String get allowMemberInvitesSubtitle =>
      'Leden kunnen uitnodigingslinks aanmaken voor nieuwe personen.';

  @override
  String get ownerOnlySettings =>
      'Alleen de eigenaar kan instellingen wijzigen.';

  @override
  String get ownerOnlyInvites => 'Alleen de eigenaar kan personen uitnodigen.';

  @override
  String get settingsSaved => 'Instellingen opgeslagen';

  @override
  String get recipesSearchHint => 'Recepten zoeken';

  @override
  String get safeForHousehold => 'Veilig voor huishouden';

  @override
  String get newRecipe => 'Nieuw recept';

  @override
  String get editRecipe => 'Recept bewerken';

  @override
  String get noRecipesYet => 'Nog geen recepten';

  @override
  String get noRecipesHint =>
      'Voeg je eerste recept toe om het kookboek van je huishouden op te bouwen.';

  @override
  String get allergensAndDiet => 'Allergenen & Dieet';

  @override
  String get allergenDisclaimer =>
      'Allergeenwaarschuwingen zijn informatief en vervangen geen medisch advies of het lezen van etiketten.';

  @override
  String get containsAllergens => 'Bevat (afgeleid)';

  @override
  String get mayContainAllergens => 'Kan sporen bevatten van';

  @override
  String allergenConflictWarning(String allergens) {
    return 'Conflict met huishoudallergenen: $allergens';
  }

  @override
  String servingsLabel(int count) {
    return '$count porties';
  }

  @override
  String versionBadge(int version) {
    return 'v$version';
  }

  @override
  String get ingredientsSection => 'Ingrediënten';

  @override
  String get stepsSection => 'Stappen';

  @override
  String get addIngredient => 'Ingrediënt toevoegen';

  @override
  String get addStep => 'Stap toevoegen';

  @override
  String get recipeTitle => 'Titel van recept';

  @override
  String get descriptionOptional => 'Beschrijving (optioneel)';

  @override
  String get servings => 'Porties';

  @override
  String get prepMinutes => 'Voorbereiding (min)';

  @override
  String get cookMinutes => 'Kooktijd (min)';

  @override
  String get cuisine => 'Keuken';

  @override
  String get mealFamily => 'Maaltijdtype';

  @override
  String get pickIngredient => 'Ingrediënt kiezen';

  @override
  String get searchIngredients => 'Ingrediënten zoeken';

  @override
  String get addLocalIngredient => 'Lokaal ingrediënt toevoegen';

  @override
  String get localBadge => 'Lokaal';

  @override
  String get quantity => 'Hoeveelheid';

  @override
  String get unit => 'Eenheid';

  @override
  String get myAllergensTitle => 'Mijn harde allergenen (EU-14)';

  @override
  String get myAllergensDesc =>
      'Recepten met deze allergenen worden gemarkeerd en uitgesloten bij veilig filteren.';

  @override
  String get myDietsTitle => 'Dieetvoorkeuren';

  @override
  String householdAllergensSummary(String allergens) {
    return 'Actieve huishoudallergenen: $allergens';
  }

  @override
  String get dietaryProfileSaved => 'Dieetprofiel opgeslagen';

  @override
  String get archiveRecipe => 'Recept archiveren';

  @override
  String get recipeArchived => 'Recept gearchiveerd';

  @override
  String get recipeSaved => 'Recept opgeslagen';

  @override
  String get householdAndSettings => 'Huishouden & Instellingen';

  @override
  String get householdSection => 'Huishouden';

  @override
  String get appAndAccountSection => 'App & Account';

  @override
  String get switchHousehold => 'Wissel van huishouden';

  @override
  String get switchOrAddHousehold => 'Wissel of voeg huishouden toe';

  @override
  String get householdSettings => 'Huishoudinstellingen';

  @override
  String get onboardingTitle => 'Stel je huishouden in';

  @override
  String get onboardingSubtitle =>
      'Maak een huishouden aan voor je recepten en maaltijden, of sluit je aan met een uitnodigingslink.';

  @override
  String get errorNetwork =>
      'Kan de server niet bereiken. Controleer je verbinding.';

  @override
  String get errorTimeout => 'De server reageerde te traag.';

  @override
  String get errorInvalidResponse => 'De server gaf een ongeldig antwoord.';

  @override
  String get errorStartupTitle => 'Kan de app niet starten.';

  @override
  String get errorStartupSubtitle =>
      'Controleer je verbinding en probeer opnieuw.';

  @override
  String get errorLoadHousehold => 'Kan je huishouden niet laden.';

  @override
  String get errorGeneric => 'Er is iets misgegaan. Probeer het opnieuw.';

  @override
  String get filters => 'Filters';

  @override
  String get safeBadge => 'Veilig';

  @override
  String get allergenWarningBadge => 'Allergenen';

  @override
  String get allergenInfoTitle => 'Allergeeninformatie';

  @override
  String get noAllergensDetected =>
      'Geen EU-14 allergenen gevonden in dit recept.';

  @override
  String get derivedAllergensHint =>
      'Automatisch afgeleid uit je ingrediënten.';

  @override
  String get noDerivedAllergens => 'Nog geen allergenen uit ingrediënten.';

  @override
  String get mayContainHint =>
      'Optioneel — alleen voor mogelijke sporen of kruisbesmetting die hierboven niet staan.';

  @override
  String get close => 'Sluiten';

  @override
  String get done => 'Klaar';

  @override
  String get tabPlan => 'Planning';

  @override
  String get tabShopping => 'Boodschappen';

  @override
  String get addPlannedMeal => 'Maaltijd plannen';

  @override
  String get planThisMeal => 'Plan deze maaltijd';

  @override
  String get pickRecipeOptional => 'Recept (optioneel)';

  @override
  String get adHocMealTitle => 'Naam van maaltijd';

  @override
  String get mealDate => 'Datum';

  @override
  String get notesOptional => 'Notities (optioneel)';

  @override
  String get noMealsPlanned => 'Geen maaltijden gepland deze week';

  @override
  String get noMealsPlannedHint =>
      'Voeg een recept of snelle maaltijd toe om je week te plannen.';

  @override
  String get statusPlanned => 'Gepland';

  @override
  String get statusCooking => 'Aan het koken';

  @override
  String get statusCooked => 'Gekookt';

  @override
  String get statusSkipped => 'Overgeslagen';

  @override
  String get statusCancelled => 'Geannuleerd';

  @override
  String get startCooking => 'Start met koken';

  @override
  String get markCooked => 'Markeer als gekookt';

  @override
  String get skipMeal => 'Overslaan';

  @override
  String get cancelMeal => 'Annuleren';

  @override
  String get deleteMeal => 'Verwijderen';

  @override
  String get saveLeftoversPrompt => 'Restjes om bij te houden?';

  @override
  String get leftoverPortionsOptional => 'Aantal porties restjes (optioneel)';

  @override
  String get storageFridge => 'Koelkast';

  @override
  String get storageFreezer => 'Vriezer';

  @override
  String get storagePantry => 'Voorraadkast';

  @override
  String get leftoversTitle => 'Restjes';

  @override
  String get leftoverEat => 'Opgegeten';

  @override
  String get leftoverFreeze => 'Invriezen';

  @override
  String get leftoverDiscard => 'Weggooien';

  @override
  String portionsLabel(String count) {
    return '$count porties';
  }

  @override
  String get generateShoppingList => 'Boodschappenlijst maken';

  @override
  String get shoppingEmptyTitle => 'Boodschappenlijst is leeg';

  @override
  String get shoppingEmptyHint =>
      'Voeg items toe of genereer ze vanuit je weekplanning.';

  @override
  String get addShoppingItemHint => 'Item toevoegen...';

  @override
  String get addItem => 'Toevoegen';

  @override
  String get completeShoppingList => 'Lijst afronden';

  @override
  String get completeShoppingConfirm =>
      'Deze boodschappenlijst archiveren en een nieuwe starten?';

  @override
  String get shoppingListCompleted => 'Boodschappenlijst afgerond';

  @override
  String get generatePreviewTitle => 'Toevoegen vanuit weekplanning';

  @override
  String get generatePreviewEmpty =>
      'Geen geplande recepten met ingrediënten in deze week.';

  @override
  String get generateApply => 'Toevoegen aan lijst';

  @override
  String get generatedItemsAdded =>
      'Boodschappenlijst bijgewerkt vanuit weekplanning';

  @override
  String get sourceManual => 'Handmatig';

  @override
  String get sourceMealPlan => 'Weekplanning';

  @override
  String get sourceRecipe => 'Recept';

  @override
  String get actionAdd => 'Nieuw';

  @override
  String get actionUpdate => 'Bijwerken';

  @override
  String get changeCategory => 'Afdeling wijzigen';

  @override
  String get chooseCategory => 'Kies afdeling';

  @override
  String get addShoppingItem => 'Item toevoegen';

  @override
  String get aisleAuto => 'Afdeling (automatisch)';

  @override
  String get quantityOptional => 'Hoeveelheid (optioneel)';
}
