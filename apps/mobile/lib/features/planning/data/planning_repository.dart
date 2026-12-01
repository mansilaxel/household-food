import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/planning_models.dart';

class PlanningRepository {
  PlanningRepository(this._api);

  final ApiClient _api;

  Future<MealPlanWeek> getMealPlan(
    String accessToken,
    String householdId, {
    required String from,
    required String to,
  }) async {
    final body = await _api.get(
      '/api/v1/households/$householdId/meal-plan?from=$from&to=$to',
      accessToken: accessToken,
    );
    return MealPlanWeek.fromJson(body as Map<String, dynamic>);
  }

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
    final body = await _api.post(
      '/api/v1/households/$householdId/planned-meals',
      accessToken: accessToken,
      body: {
        'meal_date': mealDate,
        'meal_family_code': ?mealFamilyCode,
        'recipe_id': ?recipeId,
        'title': ?title,
        'servings': ?servings,
        if (notes.isNotEmpty) 'notes': notes,
      },
    );
    return PlannedMeal.fromJson(body as Map<String, dynamic>);
  }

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
    final body = await _api.patch(
      '/api/v1/households/$householdId/planned-meals/$mealId',
      accessToken: accessToken,
      body: {
        'status': ?status,
        'servings': ?servings,
        'notes': ?notes,
        'leftover_portions': ?leftoverPortions,
        'leftover_storage_location': ?leftoverStorageLocation,
        'leftover_use_by': ?leftoverUseBy,
      },
    );
    return PlannedMeal.fromJson(body as Map<String, dynamic>);
  }

  Future<void> deletePlannedMeal(
    String accessToken,
    String householdId,
    String mealId,
  ) async {
    await _api.delete(
      '/api/v1/households/$householdId/planned-meals/$mealId',
      accessToken: accessToken,
    );
  }

  Future<List<LeftoverItem>> listLeftovers(
    String accessToken,
    String householdId,
  ) async {
    final body = await _api.get(
      '/api/v1/households/$householdId/leftovers',
      accessToken: accessToken,
    );
    return (body as List<dynamic>)
        .map((e) => LeftoverItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<LeftoverItem> updateLeftover(
    String accessToken,
    String householdId,
    String leftoverId, {
    String? status,
    String? storageLocation,
  }) async {
    final body = await _api.patch(
      '/api/v1/households/$householdId/leftovers/$leftoverId',
      accessToken: accessToken,
      body: {'status': ?status, 'storage_location': ?storageLocation},
    );
    return LeftoverItem.fromJson(body as Map<String, dynamic>);
  }
}

final planningRepositoryProvider = Provider<PlanningRepository>(
  (ref) => PlanningRepository(ref.watch(apiClientProvider)),
);
