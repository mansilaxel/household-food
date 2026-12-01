// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appName => 'Flourish';

  @override
  String get signIn => 'Connexion';

  @override
  String get createAccount => 'Créer un compte';

  @override
  String get signInSubtitle =>
      'Connectez-vous pour planifier vos repas et faire vos courses ensemble.';

  @override
  String get createAccountSubtitle =>
      'Créez votre compte pour démarrer un foyer.';

  @override
  String get displayName => 'Nom affiché';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Mot de passe';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get passwordHelper => 'Au moins 12 caractères.';

  @override
  String get pleaseWait => 'Veuillez patienter...';

  @override
  String get resetPasswordWithCode =>
      'Réinitialiser avec un code de récupération';

  @override
  String get resetPasswordTitle => 'Réinitialiser le mot de passe';

  @override
  String get resetPasswordDesc =>
      'Entrez l\'un de vos codes de récupération à usage unique. Toutes les sessions actives seront déconnectées.';

  @override
  String get recoveryCode => 'Code de récupération';

  @override
  String get resetting => 'Réinitialisation...';

  @override
  String get passwordResetSuccess =>
      'Mot de passe réinitialisé. Connectez-vous avec votre nouveau mot de passe.';

  @override
  String serverLabel(String url) {
    return 'Serveur : $url';
  }

  @override
  String get householdsTitle => 'Foyers';

  @override
  String get newHousehold => 'Nouveau foyer';

  @override
  String get newHouseholdSubtitle =>
      'Donnez un nom au foyer ou au groupe avec qui vous cuisinez.';

  @override
  String get householdName => 'Nom du foyer';

  @override
  String get createHousehold => 'Créer le foyer';

  @override
  String get joinHouseholdTitle => 'Rejoindre un foyer';

  @override
  String get joinHouseholdSubtitle =>
      'Collez le lien ou le jeton d\'invitation partagé avec vous.';

  @override
  String get inviteLinkOrToken => 'Lien ou jeton d\'invitation';

  @override
  String get joinHousehold => 'Rejoindre le foyer';

  @override
  String get joinWithInvite => 'Rejoindre avec une invitation';

  @override
  String get noHouseholdYet => 'Aucun foyer pour le moment';

  @override
  String get noHouseholdHint =>
      'Créez un foyer ou rejoignez-en un avec un lien d\'invitation.';

  @override
  String get cancel => 'Annuler';

  @override
  String get retry => 'Réessayer';

  @override
  String get save => 'Enregistrer';

  @override
  String get saveSettings => 'Enregistrer les paramètres';

  @override
  String get saving => 'Enregistrement...';

  @override
  String get accountAndSecurity => 'Compte & Sécurité';

  @override
  String get language => 'Langue';

  @override
  String get systemDefault => 'Langue du système';

  @override
  String get recoveryCodes => 'Codes de récupération';

  @override
  String get recoveryCodesDesc =>
      'Utilisez un code à usage unique pour réinitialiser votre mot de passe. Les codes ne sont affichés qu\'une fois ; en régénérer annule les précédents.';

  @override
  String get generateRecoveryCodes => 'Générer des codes de récupération';

  @override
  String get regenerateRecoveryCodes => 'Régénérer les codes';

  @override
  String get copyAllCodes => 'Copier tous les codes';

  @override
  String get codesCopied => 'Codes copiés dans le presse-papiers';

  @override
  String get signOut => 'Déconnexion';

  @override
  String get tabRecipes => 'Recettes';

  @override
  String get tabMembers => 'Membres';

  @override
  String get tabInvites => 'Invitations';

  @override
  String get tabSettings => 'Paramètres';

  @override
  String get timezone => 'Fuseau horaire';

  @override
  String get householdTimezone => 'Fuseau horaire du foyer';

  @override
  String get filterTimezones => 'Filtrer les fuseaux horaires';

  @override
  String get deviceTimezone => 'Fuseau de l\'appareil';

  @override
  String get trackingMode => 'Mode de suivi';

  @override
  String get modePlan => 'Plan';

  @override
  String get modeCook => 'Cuisine';

  @override
  String get modeOptimizer => 'Optimiseur';

  @override
  String get allowMemberInvites => 'Autoriser les membres à inviter';

  @override
  String get allowMemberInvitesSubtitle =>
      'Les membres peuvent créer des liens d\'invitation.';

  @override
  String get ownerOnlySettings =>
      'Seul le propriétaire peut modifier les paramètres.';

  @override
  String get ownerOnlyInvites =>
      'Seul le propriétaire peut inviter des membres.';

  @override
  String get settingsSaved => 'Paramètres enregistrés';

  @override
  String get recipesSearchHint => 'Rechercher des recettes';

  @override
  String get safeForHousehold => 'Sûr pour le foyer';

  @override
  String get newRecipe => 'Nouvelle recette';

  @override
  String get editRecipe => 'Modifier la recette';

  @override
  String get noRecipesYet => 'Aucune recette';

  @override
  String get noRecipesHint =>
      'Ajoutez votre première recette pour démarrer le livre de cuisine du foyer.';

  @override
  String get allergensAndDiet => 'Allergènes & Régimes';

  @override
  String get allergenDisclaimer =>
      'Les alertes allergènes sont informatives et ne remplacent pas un avis médical ni la lecture des étiquettes.';

  @override
  String get containsAllergens => 'Contient (dérivé)';

  @override
  String get mayContainAllergens => 'Peut contenir';

  @override
  String allergenConflictWarning(String allergens) {
    return 'Conflit avec les allergènes du foyer : $allergens';
  }

  @override
  String servingsLabel(int count) {
    return '$count portions';
  }

  @override
  String versionBadge(int version) {
    return 'v$version';
  }

  @override
  String get ingredientsSection => 'Ingrédients';

  @override
  String get stepsSection => 'Étapes';

  @override
  String get addIngredient => 'Ajouter un ingrédient';

  @override
  String get addStep => 'Ajouter une étape';

  @override
  String get recipeTitle => 'Titre de la recette';

  @override
  String get descriptionOptional => 'Description (optionnel)';

  @override
  String get servings => 'Portions';

  @override
  String get prepMinutes => 'Prép. (min)';

  @override
  String get cookMinutes => 'Cuisson (min)';

  @override
  String get cuisine => 'Cuisine';

  @override
  String get mealFamily => 'Type de repas';

  @override
  String get pickIngredient => 'Choisir un ingrédient';

  @override
  String get searchIngredients => 'Rechercher des ingrédients';

  @override
  String get addLocalIngredient => 'Ajouter un ingrédient local';

  @override
  String get localBadge => 'Local';

  @override
  String get quantity => 'Quantité';

  @override
  String get unit => 'Unité';

  @override
  String get myAllergensTitle => 'Mes allergènes stricts (UE-14)';

  @override
  String get myAllergensDesc =>
      'Les recettes contenant ces allergènes sont signalées et exclues lorsque le filtre sûr est actif.';

  @override
  String get myDietsTitle => 'Préférences alimentaires';

  @override
  String householdAllergensSummary(String allergens) {
    return 'Allergènes actifs du foyer : $allergens';
  }

  @override
  String get dietaryProfileSaved => 'Profil alimentaire enregistré';

  @override
  String get archiveRecipe => 'Archiver la recette';

  @override
  String get recipeArchived => 'Recette archivée';

  @override
  String get recipeSaved => 'Recette enregistrée';

  @override
  String get householdAndSettings => 'Foyer & Paramètres';

  @override
  String get householdSection => 'Foyer';

  @override
  String get appAndAccountSection => 'Application & Compte';

  @override
  String get switchHousehold => 'Changer de foyer';

  @override
  String get switchOrAddHousehold => 'Changer ou ajouter un foyer';

  @override
  String get householdSettings => 'Paramètres du foyer';

  @override
  String get onboardingTitle => 'Configurez votre foyer';

  @override
  String get onboardingSubtitle =>
      'Créez un foyer pour vos recettes et repas, ou rejoignez-en un avec un lien d\'invitation.';

  @override
  String get errorNetwork =>
      'Impossible de joindre le serveur. Vérifiez votre connexion.';

  @override
  String get errorTimeout => 'Le serveur a mis trop de temps à répondre.';

  @override
  String get errorInvalidResponse =>
      'Le serveur a renvoyé une réponse invalide.';

  @override
  String get errorStartupTitle => 'Impossible de démarrer l\'application.';

  @override
  String get errorStartupSubtitle => 'Vérifiez votre connexion et réessayez.';

  @override
  String get errorLoadHousehold => 'Impossible de charger votre foyer.';

  @override
  String get errorGeneric => 'Une erreur s\'est produite. Veuillez réessayer.';

  @override
  String get filters => 'Filtres';

  @override
  String get safeBadge => 'Sûr';

  @override
  String get allergenWarningBadge => 'Allergènes';

  @override
  String get allergenInfoTitle => 'Informations sur les allergènes';

  @override
  String get noAllergensDetected =>
      'Aucun allergène UE-14 détecté dans cette recette.';

  @override
  String get derivedAllergensHint =>
      'Détecté automatiquement à partir de vos ingrédients.';

  @override
  String get noDerivedAllergens =>
      'Aucun allergène détecté dans les ingrédients.';

  @override
  String get mayContainHint =>
      'Optionnel — uniquement pour d\'éventuelles traces ou contaminations croisées non listées ci-dessus.';

  @override
  String get close => 'Fermer';

  @override
  String get done => 'Terminé';

  @override
  String get tabPlan => 'Planning';

  @override
  String get tabShopping => 'Courses';

  @override
  String get addPlannedMeal => 'Planifier un repas';

  @override
  String get planThisMeal => 'Planifier ce repas';

  @override
  String get pickRecipeOptional => 'Recette (optionnel)';

  @override
  String get adHocMealTitle => 'Nom du repas';

  @override
  String get mealDate => 'Date';

  @override
  String get notesOptional => 'Notes (optionnel)';

  @override
  String get noMealsPlanned => 'Aucun repas planifié cette semaine';

  @override
  String get noMealsPlannedHint =>
      'Ajoutez une recette ou un repas rapide pour planifier votre semaine.';

  @override
  String get statusPlanned => 'Planifié';

  @override
  String get statusCooking => 'En cours';

  @override
  String get statusCooked => 'Cuisiné';

  @override
  String get statusSkipped => 'Passé';

  @override
  String get statusCancelled => 'Annulé';

  @override
  String get startCooking => 'Commencer';

  @override
  String get markCooked => 'Marquer cuisiné';

  @override
  String get skipMeal => 'Passer';

  @override
  String get cancelMeal => 'Annuler';

  @override
  String get deleteMeal => 'Supprimer';

  @override
  String get saveLeftoversPrompt => 'Des restes à suivre ?';

  @override
  String get leftoverPortionsOptional => 'Portions restantes (optionnel)';

  @override
  String get storageFridge => 'Frigo';

  @override
  String get storageFreezer => 'Congélateur';

  @override
  String get storagePantry => 'Garde-manger';

  @override
  String get leftoversTitle => 'Restes';

  @override
  String get leftoverEat => 'Mangé';

  @override
  String get leftoverFreeze => 'Congeler';

  @override
  String get leftoverDiscard => 'Jeter';

  @override
  String portionsLabel(String count) {
    return '$count portions';
  }

  @override
  String get generateShoppingList => 'Générer la liste de courses';

  @override
  String get shoppingEmptyTitle => 'La liste de courses est vide';

  @override
  String get shoppingEmptyHint =>
      'Ajoutez des articles ou générez-les depuis votre planning.';

  @override
  String get addShoppingItemHint => 'Ajouter un article...';

  @override
  String get addItem => 'Ajouter';

  @override
  String get completeShoppingList => 'Terminer la liste';

  @override
  String get completeShoppingConfirm =>
      'Archiver cette liste de courses et en démarrer une nouvelle ?';

  @override
  String get shoppingListCompleted => 'Liste de courses terminée';

  @override
  String get generatePreviewTitle => 'Ajouter depuis le planning';

  @override
  String get generatePreviewEmpty =>
      'Aucune recette planifiée avec ingrédients cette semaine.';

  @override
  String get generateApply => 'Ajouter à la liste';

  @override
  String get generatedItemsAdded => 'Liste mise à jour depuis le planning';

  @override
  String get sourceManual => 'Manuel';

  @override
  String get sourceMealPlan => 'Planning';

  @override
  String get sourceRecipe => 'Recette';

  @override
  String get actionAdd => 'Nouveau';

  @override
  String get actionUpdate => 'Mise à jour';

  @override
  String get changeCategory => 'Changer de rayon';

  @override
  String get chooseCategory => 'Choisir un rayon';

  @override
  String get addShoppingItem => 'Ajouter un article';

  @override
  String get aisleAuto => 'Rayon (auto)';

  @override
  String get quantityOptional => 'Quantité (optionnel)';
}
