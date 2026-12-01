import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/recipe_models.dart';

class RecipeRepository {
  const RecipeRepository(this._api);

  final ApiClient _api;

  Future<CatalogMetadata> getMetadata(String accessToken) async {
    final body = await _api.get(
      '/api/v1/catalog/metadata',
      accessToken: accessToken,
    );
    return CatalogMetadata.fromJson(body as Map<String, dynamic>);
  }

  Future<List<IngredientItem>> listIngredients(
    String accessToken,
    String householdId, {
    String? query,
    String? category,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (category != null && category.trim().isNotEmpty) {
      params['category'] = category.trim();
    }
    final qs = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    final body = await _api.get(
      '/api/v1/households/$householdId/ingredients$qs',
      accessToken: accessToken,
    );
    return (body as List<dynamic>)
        .map((e) => IngredientItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<IngredientItem> createLocalIngredient(
    String accessToken,
    String householdId, {
    required String name,
    required String categoryCode,
    required String defaultUnitCode,
    required List<String> allergens,
  }) async {
    final body = await _api.post(
      '/api/v1/households/$householdId/ingredients',
      accessToken: accessToken,
      body: {
        'name': name,
        'category_code': categoryCode,
        'default_unit_code': defaultUnitCode,
        'allergens': allergens,
      },
    );
    return IngredientItem.fromJson(body as Map<String, dynamic>);
  }

  Future<DietaryProfile> getDietaryProfile(
    String accessToken,
    String householdId,
  ) async {
    final body = await _api.get(
      '/api/v1/households/$householdId/dietary-profile',
      accessToken: accessToken,
    );
    return DietaryProfile.fromJson(body as Map<String, dynamic>);
  }

  Future<DietaryProfile> updateDietaryProfile(
    String accessToken,
    String householdId, {
    required List<String> allergens,
    required List<DietPreference> diets,
  }) async {
    final body = await _api.put(
      '/api/v1/households/$householdId/dietary-profile',
      accessToken: accessToken,
      body: {
        'allergens': allergens,
        'diets': diets.map((d) => d.toJson()).toList(),
      },
    );
    return DietaryProfile.fromJson(body as Map<String, dynamic>);
  }

  Future<List<RecipeSummary>> listRecipes(
    String accessToken,
    String householdId, {
    String? query,
    bool safeOnly = false,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (safeOnly) {
      params['safe_only'] = 'true';
    }
    final qs = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    final body = await _api.get(
      '/api/v1/households/$householdId/recipes$qs',
      accessToken: accessToken,
    );
    return (body as List<dynamic>)
        .map((e) => RecipeSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<RecipeDetail> getRecipe(
    String accessToken,
    String householdId,
    String recipeId,
  ) async {
    final body = await _api.get(
      '/api/v1/households/$householdId/recipes/$recipeId',
      accessToken: accessToken,
    );
    return RecipeDetail.fromJson(body as Map<String, dynamic>);
  }

  Future<RecipeDetail> createRecipe(
    String accessToken,
    String householdId,
    Map<String, dynamic> payload,
  ) async {
    final body = await _api.post(
      '/api/v1/households/$householdId/recipes',
      accessToken: accessToken,
      body: payload,
    );
    return RecipeDetail.fromJson(body as Map<String, dynamic>);
  }

  Future<RecipeDetail> updateRecipe(
    String accessToken,
    String householdId,
    String recipeId,
    Map<String, dynamic> payload,
  ) async {
    final body = await _api.put(
      '/api/v1/households/$householdId/recipes/$recipeId',
      accessToken: accessToken,
      body: payload,
    );
    return RecipeDetail.fromJson(body as Map<String, dynamic>);
  }

  Future<void> archiveRecipe(
    String accessToken,
    String householdId,
    String recipeId,
  ) async {
    await _api.delete(
      '/api/v1/households/$householdId/recipes/$recipeId',
      accessToken: accessToken,
    );
  }
}

final recipeRepositoryProvider = Provider<RecipeRepository>(
  (ref) => RecipeRepository(ref.watch(apiClientProvider)),
);
