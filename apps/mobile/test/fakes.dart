import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:household_food/app/app.dart';
import 'package:household_food/core/config/app_config.dart';
import 'package:household_food/core/config/timezones.dart';
import 'package:household_food/core/l10n/locale_provider.dart';
import 'package:household_food/core/network/api_client.dart';
import 'package:household_food/core/network/api_exception.dart';
import 'package:household_food/features/auth/data/auth_repository.dart';
import 'package:household_food/features/auth/domain/auth_models.dart';
import 'package:household_food/features/household/data/household_repository.dart';
import 'package:household_food/features/household/domain/household_models.dart';
import 'package:household_food/features/household/presentation/household_controller.dart';
import 'package:household_food/features/planning/data/planning_repository.dart';
import 'package:household_food/features/planning/domain/planning_models.dart';
import 'package:household_food/features/recipes/data/recipe_repository.dart';
import 'package:household_food/features/recipes/domain/recipe_models.dart';
import 'package:household_food/features/shopping/data/shopping_repository.dart';
import 'package:household_food/features/shopping/domain/shopping_models.dart';
import 'package:material_ui/material_ui.dart';

const testSession = AuthSession(
  user: AuthUser(
    id: '00000000-0000-0000-0000-000000000010',
    email: 'axel@example.com',
    displayName: 'Axel',
    createdAt: '2026-11-30T22:00:00Z',
  ),
  accessToken: 'test-access-token',
  refreshToken: 'test-refresh-token',
  refreshExpiresAt: '2026-12-30T22:00:00Z',
);

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.initialSession,
    this.restoreCompleter,
    this.failRestore = false,
    this.loginError,
    this.registerError,
    this.recoverError,
  });

  AuthSession? initialSession;
  Completer<AuthSession?>? restoreCompleter;
  bool failRestore;
  ApiException? loginError;
  ApiException? registerError;
  ApiException? recoverError;

  bool loggedOut = false;
  int refreshCount = 0;
  String? lastRecoveredEmail;
  String? lastRecoveredCode;

  @override
  Future<AuthSession?> restore() async {
    if (restoreCompleter != null) {
      return restoreCompleter!.future;
    }
    if (failRestore) {
      throw const ApiException(
        code: 'network_error',
        message: 'Cannot reach the server.',
      );
    }
    return initialSession;
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    if (loginError != null) {
      throw loginError!;
    }
    initialSession = AuthSession(
      user: AuthUser(
        id: testSession.user.id,
        email: email,
        displayName: 'Axel',
        createdAt: testSession.user.createdAt,
      ),
      accessToken: testSession.accessToken,
      refreshToken: testSession.refreshToken,
      refreshExpiresAt: testSession.refreshExpiresAt,
    );
    return initialSession!;
  }

  @override
  Future<AuthSession> register({
    required String email,
    required String displayName,
    required String password,
  }) async {
    if (registerError != null) {
      throw registerError!;
    }
    initialSession = AuthSession(
      user: AuthUser(
        id: testSession.user.id,
        email: email,
        displayName: displayName,
        createdAt: testSession.user.createdAt,
      ),
      accessToken: testSession.accessToken,
      refreshToken: testSession.refreshToken,
      refreshExpiresAt: testSession.refreshExpiresAt,
    );
    return initialSession!;
  }

  @override
  Future<AuthSession> refresh(AuthSession session) async {
    refreshCount += 1;
    final refreshed = AuthSession(
      user: session.user,
      accessToken: 'refreshed-access-token',
      refreshToken: session.refreshToken,
      refreshExpiresAt: session.refreshExpiresAt,
    );
    initialSession = refreshed;
    return refreshed;
  }

  @override
  Future<void> logout(AuthSession session) async {
    loggedOut = true;
    initialSession = null;
  }

  @override
  Future<List<String>> regenerateRecoveryCodes(String accessToken) async {
    return const [
      'AAAA-BBBB-CCCC-DDDD',
      'EEEE-FFFF-2222-3333',
      '4444-5555-6666-7777',
    ];
  }

  @override
  Future<void> recoverPassword({
    required String email,
    required String recoveryCode,
    required String newPassword,
  }) async {
    if (recoverError != null) {
      throw recoverError!;
    }
    lastRecoveredEmail = email;
    lastRecoveredCode = recoveryCode;
  }
}

class FakeHouseholdRepository extends HouseholdRepository {
  FakeHouseholdRepository({
    List<Household>? households,
    Map<String, List<HouseholdMember>>? membersByHousehold,
    Map<String, List<PendingInvitation>>? invitationsByHousehold,
    this.failList = false,
  }) : households = List.of(households ?? const []),
       membersByHousehold = {
         for (final entry in (membersByHousehold ?? const {}).entries)
           entry.key: List.of(entry.value),
       },
       invitationsByHousehold = {
         for (final entry in (invitationsByHousehold ?? const {}).entries)
           entry.key: List.of(entry.value),
       },
       super(ApiClient(baseUrl: Uri.parse('http://localhost:8080')));

  final List<Household> households;
  final Map<String, List<HouseholdMember>> membersByHousehold;
  final Map<String, List<PendingInvitation>> invitationsByHousehold;
  bool failList;
  Completer<List<Household>>? listCompleter;

  int _idSeq = 1;
  String? lastAcceptedToken;
  String? transferredToUserId;
  bool leftHousehold = false;

  @override
  Future<List<Household>> list(String accessToken) async {
    if (listCompleter != null) {
      return listCompleter!.future;
    }
    if (accessToken == 'expired-access-token') {
      throw const ApiException(
        code: 'unauthorized',
        message: 'The access token is invalid.',
        statusCode: 401,
      );
    }
    if (failList) {
      throw const ApiException(
        code: 'network_error',
        message: 'Could not reach API',
      );
    }
    return List.of(households);
  }

  @override
  Future<Household> create(
    String accessToken,
    String name, {
    String? timezone,
  }) async {
    final id = '00000000-0000-0000-0000-00000000000${_idSeq++}';
    final created = Household(
      id: id,
      name: name,
      timezone: timezone ?? 'UTC',
      trackingMode: 'plan_only',
      allowMemberInvites: false,
      role: 'owner',
      createdAt: '2026-11-30T22:00:00Z',
    );
    households.add(created);
    membersByHousehold[id] = [
      HouseholdMember(
        userId: testSession.user.id,
        email: testSession.user.email,
        displayName: testSession.user.displayName,
        role: 'owner',
        joinedAt: '2026-11-30T22:00:00Z',
      ),
    ];
    return created;
  }

  @override
  Future<Household> update(
    String accessToken,
    String householdId, {
    String? name,
    String? timezone,
    String? trackingMode,
    bool? allowMemberInvites,
  }) async {
    final idx = households.indexWhere((h) => h.id == householdId);
    final old = households[idx];
    final updated = Household(
      id: old.id,
      name: name ?? old.name,
      timezone: timezone ?? old.timezone,
      trackingMode: trackingMode ?? old.trackingMode,
      allowMemberInvites: allowMemberInvites ?? old.allowMemberInvites,
      role: old.role,
      createdAt: old.createdAt,
    );
    households[idx] = updated;
    return updated;
  }

  @override
  Future<List<HouseholdMember>> listMembers(
    String accessToken,
    String householdId,
  ) async {
    return List.of(membersByHousehold[householdId] ?? const []);
  }

  @override
  Future<HouseholdMember> changeMemberRole(
    String accessToken,
    String householdId,
    String userId,
    String role,
  ) async {
    final list = membersByHousehold[householdId]!;
    final idx = list.indexWhere((m) => m.userId == userId);
    final old = list[idx];
    final updated = HouseholdMember(
      userId: old.userId,
      email: old.email,
      displayName: old.displayName,
      role: role,
      joinedAt: old.joinedAt,
    );
    list[idx] = updated;
    return updated;
  }

  @override
  Future<void> removeMember(
    String accessToken,
    String householdId,
    String userId,
  ) async {
    membersByHousehold[householdId]?.removeWhere((m) => m.userId == userId);
  }

  @override
  Future<void> leave(String accessToken, String householdId) async {
    leftHousehold = true;
    households.removeWhere((h) => h.id == householdId);
  }

  @override
  Future<void> transferOwnership(
    String accessToken,
    String householdId,
    String targetUserId,
  ) async {
    transferredToUserId = targetUserId;
    final idx = households.indexWhere((h) => h.id == householdId);
    final old = households[idx];
    households[idx] = Household(
      id: old.id,
      name: old.name,
      timezone: old.timezone,
      trackingMode: old.trackingMode,
      allowMemberInvites: old.allowMemberInvites,
      role: 'member',
      createdAt: old.createdAt,
    );
  }

  @override
  Future<List<PendingInvitation>> listInvitations(
    String accessToken,
    String householdId,
  ) async {
    return List.of(invitationsByHousehold[householdId] ?? const []);
  }

  @override
  Future<CreatedInvitation> createInvitation(
    String accessToken,
    String householdId,
    String role,
  ) async {
    final id = 'inv-${_idSeq++}';
    final token = 'secret-token-$id';
    final pending = PendingInvitation(
      id: id,
      role: role,
      createdAt: '2026-11-30T22:00:00Z',
      expiresAt: '2026-12-07T22:00:00Z',
    );
    invitationsByHousehold.putIfAbsent(householdId, () => []).add(pending);
    return CreatedInvitation(
      id: id,
      token: token,
      role: role,
      expiresAt: pending.expiresAt,
    );
  }

  @override
  Future<void> revokeInvitation(
    String accessToken,
    String householdId,
    String invitationId,
  ) async {
    invitationsByHousehold[householdId]?.removeWhere(
      (i) => i.id == invitationId,
    );
  }

  @override
  Future<Household> acceptInvitation(String accessToken, String token) async {
    lastAcceptedToken = token.trim().replaceFirst('flourish://invite/', '');
    final joined = Household(
      id: '00000000-0000-0000-0000-000000000099',
      name: 'Shared Kitchen',
      timezone: 'Europe/Brussels',
      trackingMode: 'cook',
      allowMemberInvites: false,
      role: 'member',
      createdAt: '2026-11-30T22:00:00Z',
    );
    households.add(joined);
    return joined;
  }
}

class FakeLocaleStore implements LocaleStore {
  FakeLocaleStore([this._code]);

  String? _code;

  @override
  Future<String?> read() async => _code;

  @override
  Future<void> write(String? code) async {
    _code = code;
  }
}

class FakeRecipeRepository extends RecipeRepository {
  FakeRecipeRepository({
    List<IngredientItem>? ingredients,
    List<RecipeDetail>? recipes,
    List<String>? householdAllergens,
  }) : ingredients = List.of(
         ingredients ??
             const [
               IngredientItem(
                 id: 'ing-milk',
                 isLocal: false,
                 categoryCode: 'dairy_eggs',
                 defaultUnitCode: 'ml',
                 defaultUnitDimension: 'volume',
                 name: 'Milk',
                 allergens: ['milk'],
               ),
               IngredientItem(
                 id: 'ing-onion',
                 isLocal: false,
                 categoryCode: 'vegetables',
                 defaultUnitCode: 'pcs',
                 defaultUnitDimension: 'count',
                 name: 'Onion',
                 allergens: [],
               ),
             ],
       ),
       recipes = List.of(recipes ?? const []),
       memberAllergens = List.of(householdAllergens ?? const []),
       super(ApiClient(baseUrl: Uri.parse('http://localhost:8080')));

  final List<IngredientItem> ingredients;
  final List<RecipeDetail> recipes;
  final List<String> memberAllergens;
  final List<DietPreference> memberDiets = [];

  int _seq = 1;

  static const sampleMetadata = CatalogMetadata(
    units: [
      UnitItem(code: 'g', dimension: 'mass', symbol: 'g', name: 'gram'),
      UnitItem(
        code: 'ml',
        dimension: 'volume',
        symbol: 'ml',
        name: 'milliliter',
      ),
      UnitItem(code: 'pcs', dimension: 'count', symbol: 'pcs', name: 'piece'),
    ],
    allergens: [
      TaxonomyItem(code: 'milk', name: 'Milk'),
      TaxonomyItem(code: 'gluten', name: 'Gluten'),
      TaxonomyItem(code: 'nuts', name: 'Tree nuts'),
    ],
    categories: [
      TaxonomyItem(code: 'vegetables', name: 'Vegetables'),
      TaxonomyItem(code: 'dairy_eggs', name: 'Dairy & Eggs'),
      TaxonomyItem(code: 'herbs_spices', name: 'Herbs & Spices'),
    ],
    shoppingCategories: [
      TaxonomyItem(code: 'produce', name: 'Produce'),
      TaxonomyItem(code: 'dairy_eggs', name: 'Dairy & Eggs'),
      TaxonomyItem(code: 'household_cleaning', name: 'Household & Cleaning'),
      TaxonomyItem(code: 'other', name: 'Other'),
    ],
    cuisines: [
      TaxonomyItem(code: 'belgian', name: 'Belgian'),
      TaxonomyItem(code: 'italian', name: 'Italian'),
    ],
    diets: [
      TaxonomyItem(code: 'vegetarian', name: 'Vegetarian'),
      TaxonomyItem(code: 'vegan', name: 'Vegan'),
    ],
    mealFamilies: [
      TaxonomyItem(code: 'dinner', name: 'Dinner'),
      TaxonomyItem(code: 'lunch', name: 'Lunch'),
    ],
  );

  @override
  Future<CatalogMetadata> getMetadata(String accessToken) async =>
      sampleMetadata;

  @override
  Future<List<IngredientItem>> listIngredients(
    String accessToken,
    String householdId, {
    String? query,
    String? category,
  }) async {
    final q = (query ?? '').trim().toLowerCase();
    return ingredients
        .where((i) => q.isEmpty || i.name.toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<IngredientItem> createLocalIngredient(
    String accessToken,
    String householdId, {
    required String name,
    required String categoryCode,
    required String defaultUnitCode,
    required List<String> allergens,
  }) async {
    final unit = sampleMetadata.units.firstWhere(
      (u) => u.code == defaultUnitCode,
      orElse: () => sampleMetadata.units.first,
    );
    final created = IngredientItem(
      id: 'local-ing-${_seq++}',
      isLocal: true,
      categoryCode: categoryCode,
      defaultUnitCode: defaultUnitCode,
      defaultUnitDimension: unit.dimension,
      name: name,
      allergens: allergens,
    );
    ingredients.insert(0, created);
    return created;
  }

  @override
  Future<DietaryProfile> getDietaryProfile(
    String accessToken,
    String householdId,
  ) async {
    return DietaryProfile(
      memberAllergens: List.of(memberAllergens),
      memberDiets: List.of(memberDiets),
      householdAllergens: List.of(memberAllergens),
    );
  }

  @override
  Future<DietaryProfile> updateDietaryProfile(
    String accessToken,
    String householdId, {
    required List<String> allergens,
    required List<DietPreference> diets,
  }) async {
    memberAllergens
      ..clear()
      ..addAll(allergens);
    memberDiets
      ..clear()
      ..addAll(diets);
    return getDietaryProfile(accessToken, householdId);
  }

  @override
  Future<List<RecipeSummary>> listRecipes(
    String accessToken,
    String householdId, {
    String? query,
    bool safeOnly = false,
  }) async {
    final q = (query ?? '').trim().toLowerCase();
    final out = <RecipeSummary>[];
    for (final r in recipes) {
      if (q.isNotEmpty && !r.title.toLowerCase().contains(q)) continue;
      final conflicts = {
        ...r.derivedAllergens,
        ...r.mayContainAllergens,
      }.where(memberAllergens.contains).toList();
      if (safeOnly && conflicts.isNotEmpty) continue;
      out.add(
        RecipeSummary(
          id: r.id,
          currentVersionId: r.currentVersionId,
          versionNumber: r.versionNumber,
          title: r.title,
          description: r.description,
          servings: r.servings,
          prepMinutes: r.prepMinutes,
          cookMinutes: r.cookMinutes,
          cuisineCode: r.cuisineCode,
          mealFamilyCode: r.mealFamilyCode,
          diets: r.diets,
          tags: r.tags,
          derivedAllergens: r.derivedAllergens,
          mayContainAllergens: r.mayContainAllergens,
          conflictingAllergens: conflicts,
          hasAllergenConflict: conflicts.isNotEmpty,
        ),
      );
    }
    return out;
  }

  @override
  Future<RecipeDetail> getRecipe(
    String accessToken,
    String householdId,
    String recipeId,
  ) async {
    final r = recipes.firstWhere((e) => e.id == recipeId);
    final conflicts = {
      ...r.derivedAllergens,
      ...r.mayContainAllergens,
    }.where(memberAllergens.contains).toList();
    return RecipeDetail(
      id: r.id,
      currentVersionId: r.currentVersionId,
      versionNumber: r.versionNumber,
      title: r.title,
      description: r.description,
      servings: r.servings,
      prepMinutes: r.prepMinutes,
      cookMinutes: r.cookMinutes,
      cuisineCode: r.cuisineCode,
      mealFamilyCode: r.mealFamilyCode,
      notes: r.notes,
      ingredients: r.ingredients,
      steps: r.steps,
      diets: r.diets,
      tags: r.tags,
      derivedAllergens: r.derivedAllergens,
      mayContainAllergens: r.mayContainAllergens,
      conflictingAllergens: conflicts,
      hasAllergenConflict: conflicts.isNotEmpty,
    );
  }

  @override
  Future<RecipeDetail> createRecipe(
    String accessToken,
    String householdId,
    Map<String, dynamic> payload,
  ) async {
    final id = 'rec-${_seq++}';
    final ingInputs = payload['ingredients'] as List<dynamic>;
    final lines = <RecipeIngredientLine>[];
    final derived = <String>{};
    for (final raw in ingInputs) {
      final map = raw as Map<String, dynamic>;
      final ing = ingredients.firstWhere((i) => i.id == map['ingredient_id']);
      derived.addAll(ing.allergens);
      lines.add(
        RecipeIngredientLine(
          id: 'line-${_seq++}',
          ingredientId: ing.id,
          ingredientName: ing.name,
          isLocalIngredient: ing.isLocal,
          quantity: map['quantity'].toString(),
          unitCode: map['unit_code'] as String,
          unitSymbol: map['unit_code'] as String,
          preparationNote: '',
          allergens: ing.allergens,
        ),
      );
    }
    final stepStrings = (payload['steps'] as List<dynamic>).cast<String>();
    final detail = RecipeDetail(
      id: id,
      currentVersionId: 'ver-$id-1',
      versionNumber: 1,
      title: payload['title'] as String,
      description: (payload['description'] as String?) ?? '',
      servings: payload['servings'] as int,
      prepMinutes: payload['prep_minutes'] as int?,
      cookMinutes: payload['cook_minutes'] as int?,
      cuisineCode: payload['cuisine_code'] as String?,
      mealFamilyCode: payload['meal_family_code'] as String?,
      notes: '',
      ingredients: lines,
      steps: [
        for (var i = 0; i < stepStrings.length; i++)
          RecipeStep(stepNumber: i + 1, instruction: stepStrings[i]),
      ],
      diets: ((payload['diets'] as List<dynamic>?) ?? const []).cast<String>(),
      tags: const [],
      derivedAllergens: derived.toList(),
      mayContainAllergens:
          ((payload['may_contain_allergens'] as List<dynamic>?) ?? const [])
              .cast<String>(),
      conflictingAllergens: const [],
      hasAllergenConflict: false,
    );
    recipes.add(detail);
    return getRecipe(accessToken, householdId, id);
  }

  @override
  Future<void> archiveRecipe(
    String accessToken,
    String householdId,
    String recipeId,
  ) async {
    recipes.removeWhere((r) => r.id == recipeId);
  }
}

void usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

class FakeActiveHouseholdStore implements ActiveHouseholdStore {
  FakeActiveHouseholdStore([this.householdId]);

  String? householdId;

  @override
  Future<String?> read() async => householdId;

  @override
  Future<void> write(String? id) async {
    householdId = id;
  }
}

class FakePlanningRepository extends PlanningRepository {
  FakePlanningRepository({
    List<PlannedMeal>? meals,
    List<LeftoverItem>? leftovers,
  }) : meals = List.of(meals ?? const []),
       leftovers = List.of(leftovers ?? const []),
       super(ApiClient(baseUrl: Uri.parse('http://localhost:8080')));

  final List<PlannedMeal> meals;
  final List<LeftoverItem> leftovers;
  int _seq = 1;

  @override
  Future<MealPlanWeek> getMealPlan(
    String accessToken,
    String householdId, {
    required String from,
    required String to,
  }) async {
    return MealPlanWeek(from: from, to: to, meals: List.of(meals));
  }

  @override
  Future<PlannedMeal> createPlannedMeal(
    String accessToken,
    String householdId, {
    required String mealDate,
    String? mealFamilyCode,
    String? recipeId,
    String? title,
    int? servings,
    String notes = '',
  }) async {
    final created = PlannedMeal(
      id: 'meal-${_seq++}',
      mealPlanId: 'plan-1',
      mealDate: mealDate,
      mealFamilyCode: mealFamilyCode,
      recipeId: recipeId,
      recipeVersionId: recipeId != null ? 'ver-$recipeId' : null,
      recipeVersionNumber: recipeId != null ? 1 : null,
      title: title ?? 'Planned Recipe',
      servings: servings ?? 2,
      notes: notes,
      status: 'planned',
      sortOrder: 0,
      preparedMealId: null,
      conflictingAllergens: const [],
      hasAllergenConflict: false,
    );
    meals.add(created);
    return created;
  }

  @override
  Future<PlannedMeal> updatePlannedMeal(
    String accessToken,
    String householdId,
    String mealId, {
    String? status,
    int? servings,
    String? notes,
    String? leftoverPortions,
    String? leftoverStorageLocation,
    String? leftoverUseBy,
  }) async {
    final idx = meals.indexWhere((m) => m.id == mealId);
    final old = meals[idx];
    final nextStatus = status ?? old.status;
    final preparedId = nextStatus == 'cooked'
        ? (old.preparedMealId ?? 'prep-$mealId')
        : old.preparedMealId;
    final updated = PlannedMeal(
      id: old.id,
      mealPlanId: old.mealPlanId,
      mealDate: old.mealDate,
      mealFamilyCode: old.mealFamilyCode,
      recipeId: old.recipeId,
      recipeVersionId: old.recipeVersionId,
      recipeVersionNumber: old.recipeVersionNumber,
      title: old.title,
      servings: servings ?? old.servings,
      notes: notes ?? old.notes,
      status: nextStatus,
      sortOrder: old.sortOrder,
      preparedMealId: preparedId,
      conflictingAllergens: old.conflictingAllergens,
      hasAllergenConflict: old.hasAllergenConflict,
    );
    meals[idx] = updated;
    if (nextStatus == 'cooked' && leftoverPortions != null) {
      leftovers.add(
        LeftoverItem(
          id: 'left-${_seq++}',
          preparedMealId: preparedId!,
          title: updated.title,
          portions: leftoverPortions,
          storageLocation: leftoverStorageLocation ?? 'fridge',
          useBy: leftoverUseBy,
          status: leftoverStorageLocation == 'freezer' ? 'frozen' : 'available',
        ),
      );
    }
    return updated;
  }

  @override
  Future<void> deletePlannedMeal(
    String accessToken,
    String householdId,
    String mealId,
  ) async {
    meals.removeWhere((m) => m.id == mealId);
  }

  @override
  Future<List<LeftoverItem>> listLeftovers(
    String accessToken,
    String householdId,
  ) async {
    return leftovers
        .where((l) => l.status == 'available' || l.status == 'frozen')
        .toList();
  }

  @override
  Future<LeftoverItem> updateLeftover(
    String accessToken,
    String householdId,
    String leftoverId, {
    String? status,
    String? storageLocation,
  }) async {
    final idx = leftovers.indexWhere((l) => l.id == leftoverId);
    final old = leftovers[idx];
    final updated = LeftoverItem(
      id: old.id,
      preparedMealId: old.preparedMealId,
      title: old.title,
      portions: old.portions,
      storageLocation: storageLocation ?? old.storageLocation,
      useBy: old.useBy,
      status: status ?? old.status,
    );
    leftovers[idx] = updated;
    return updated;
  }
}

class FakeShoppingRepository extends ShoppingRepository {
  FakeShoppingRepository({
    List<ShoppingItem>? items,
    List<GeneratedShoppingPreviewItem>? previewItems,
  }) : items = List.of(items ?? const []),
       previewItems = List.of(previewItems ?? const []),
       super(ApiClient(baseUrl: Uri.parse('http://localhost:8080')));

  final List<ShoppingItem> items;
  final List<GeneratedShoppingPreviewItem> previewItems;
  int _seq = 1;
  int listSeq = 1;
  int getActiveListCalls = 0;

  @override
  Future<ShoppingListData> getActiveList(
    String accessToken,
    String householdId,
  ) async {
    getActiveListCalls += 1;
    return ShoppingListData(
      id: 'list-$listSeq',
      status: 'active',
      items: List.of(items),
    );
  }

  @override
  Future<List<ShoppingSuggestion>> suggestItems(
    String accessToken,
    String householdId,
    String query,
  ) async {
    final q = query.toLowerCase();
    const catalog = [
      ShoppingSuggestion(
        displayName: 'Chicken breast',
        ingredientId: 'ing-chicken',
        categoryCode: 'meat_poultry',
        categoryName: 'Meat & Poultry',
        defaultUnitCode: 'g',
      ),
      ShoppingSuggestion(
        displayName: 'Milk',
        ingredientId: 'ing-milk',
        categoryCode: 'dairy_eggs',
        categoryName: 'Dairy & Eggs',
        defaultUnitCode: 'ml',
      ),
      ShoppingSuggestion(
        displayName: 'WC-papier',
        ingredientId: null,
        categoryCode: 'household_cleaning',
        categoryName: 'Household & Cleaning',
        defaultUnitCode: null,
      ),
    ];
    return catalog
        .where(
          (s) =>
              s.displayName.toLowerCase().contains(q) ||
              (q.contains('kip') && s.displayName == 'Chicken breast'),
        )
        .toList();
  }

  @override
  Future<ShoppingItem> addItem(
    String accessToken,
    String householdId, {
    String? ingredientId,
    String? displayName,
    String? categoryCode,
    String? quantity,
    String? unitCode,
    String note = '',
  }) async {
    final resolvedCode = categoryCode ?? 'other';
    final catName = switch (resolvedCode) {
      'household_cleaning' => 'Household & Cleaning',
      'dairy_eggs' => 'Dairy & Eggs',
      'produce' => 'Produce',
      _ => 'Other',
    };
    final created = ShoppingItem(
      id: 'item-${_seq++}',
      shoppingListId: 'list-$listSeq',
      ingredientId: ingredientId,
      displayName: displayName ?? 'Suggested Ingredient',
      categoryCode: resolvedCode,
      categoryName: catName,
      quantity: quantity,
      unitCode: unitCode,
      unitSymbol: unitCode,
      source: 'manual',
      sourceRefId: null,
      isChecked: false,
      note: note,
      version: 1,
    );
    items.add(created);
    return created;
  }

  @override
  Future<ShoppingItem> setChecked(
    String accessToken,
    String householdId,
    String itemId,
    bool isChecked,
  ) async {
    final idx = items.indexWhere((i) => i.id == itemId);
    final old = items[idx];
    final updated = ShoppingItem(
      id: old.id,
      shoppingListId: old.shoppingListId,
      ingredientId: old.ingredientId,
      displayName: old.displayName,
      categoryCode: old.categoryCode,
      categoryName: old.categoryName,
      quantity: old.quantity,
      unitCode: old.unitCode,
      unitSymbol: old.unitSymbol,
      source: old.source,
      sourceRefId: old.sourceRefId,
      isChecked: isChecked,
      note: old.note,
      version: old.version + 1,
    );
    items[idx] = updated;
    return updated;
  }

  @override
  Future<ShoppingItem> updateCategory(
    String accessToken,
    String householdId,
    String itemId,
    String categoryCode,
  ) async {
    final idx = items.indexWhere((i) => i.id == itemId);
    final old = items[idx];
    final catName = switch (categoryCode) {
      'household_cleaning' => 'Household & Cleaning',
      'dairy_eggs' => 'Dairy & Eggs',
      'produce' => 'Produce',
      _ => 'Other',
    };
    final updated = ShoppingItem(
      id: old.id,
      shoppingListId: old.shoppingListId,
      ingredientId: old.ingredientId,
      displayName: old.displayName,
      categoryCode: categoryCode,
      categoryName: catName,
      quantity: old.quantity,
      unitCode: old.unitCode,
      unitSymbol: old.unitSymbol,
      source: old.source,
      sourceRefId: old.sourceRefId,
      isChecked: old.isChecked,
      note: old.note,
      version: old.version + 1,
    );
    items[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteItem(
    String accessToken,
    String householdId,
    String itemId,
  ) async {
    items.removeWhere((i) => i.id == itemId);
  }

  @override
  Future<GenerateShoppingResult> generateFromMealPlan(
    String accessToken,
    String householdId, {
    required String from,
    required String to,
    required bool preview,
  }) async {
    if (!preview) {
      for (final p in previewItems) {
        items.add(
          ShoppingItem(
            id: 'gen-${_seq++}',
            shoppingListId: 'list-$listSeq',
            ingredientId: p.ingredientId,
            displayName: p.displayName,
            categoryCode: p.categoryCode,
            categoryName: p.categoryName,
            quantity: p.quantity,
            unitCode: p.unitCode,
            unitSymbol: p.unitSymbol,
            source: 'meal_plan',
            sourceRefId: null,
            isChecked: false,
            note: '',
            version: 1,
          ),
        );
      }
    }
    return GenerateShoppingResult(
      preview: preview,
      items: List.of(previewItems),
      list: preview
          ? null
          : ShoppingListData(
              id: 'list-$listSeq',
              status: 'active',
              items: List.of(items),
            ),
    );
  }

  @override
  Future<ShoppingListData> completeList(
    String accessToken,
    String householdId,
  ) async {
    items.clear();
    listSeq += 1;
    return ShoppingListData(
      id: 'list-$listSeq',
      status: 'active',
      items: const [],
    );
  }
}

Widget buildTestApp({
  required FakeAuthRepository authRepo,
  FakeHouseholdRepository? householdRepo,
  FakeRecipeRepository? recipeRepo,
  FakePlanningRepository? planningRepo,
  FakeShoppingRepository? shoppingRepo,
  String deviceTimezone = 'Europe/Brussels',
  String? initialLocaleCode,
  String? initialActiveHouseholdId,
}) {
  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      appConfigProvider.overrideWithValue(
        AppConfig(apiBaseUrl: Uri.parse('http://localhost:8080')),
      ),
      localeStoreProvider.overrideWithValue(FakeLocaleStore(initialLocaleCode)),
      activeHouseholdStoreProvider.overrideWithValue(
        FakeActiveHouseholdStore(initialActiveHouseholdId),
      ),
      deviceTimezoneProvider.overrideWith((ref) async => deviceTimezone),
      authRepositoryProvider.overrideWithValue(authRepo),
      householdRepositoryProvider.overrideWithValue(
        householdRepo ?? FakeHouseholdRepository(),
      ),
      recipeRepositoryProvider.overrideWithValue(
        recipeRepo ?? FakeRecipeRepository(),
      ),
      planningRepositoryProvider.overrideWithValue(
        planningRepo ?? FakePlanningRepository(),
      ),
      shoppingRepositoryProvider.overrideWithValue(
        shoppingRepo ?? FakeShoppingRepository(),
      ),
    ],
    child: const HouseholdFoodApp(),
  );
}
