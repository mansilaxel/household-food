import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/shopping_models.dart';

class ShoppingRepository {
  ShoppingRepository(this._api);

  final ApiClient _api;

  Future<ShoppingListData> getActiveList(
    String accessToken,
    String householdId,
  ) async {
    final body = await _api.get(
      '/api/v1/households/$householdId/shopping-list',
      accessToken: accessToken,
    );
    return ShoppingListData.fromJson(body as Map<String, dynamic>);
  }

  Future<List<ShoppingSuggestion>> suggestItems(
    String accessToken,
    String householdId,
    String query,
  ) async {
    final encoded = Uri.encodeQueryComponent(query);
    final body = await _api.get(
      '/api/v1/households/$householdId/shopping-list/suggestions?q=$encoded',
      accessToken: accessToken,
    );
    return (body as List<dynamic>)
        .map((e) => ShoppingSuggestion.fromJson(e as Map<String, dynamic>))
        .toList();
  }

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
    final body = await _api.post(
      '/api/v1/households/$householdId/shopping-list/items',
      accessToken: accessToken,
      body: {
        'ingredient_id': ?ingredientId,
        'display_name': ?displayName,
        'category_code': ?categoryCode,
        'quantity': ?quantity,
        'unit_code': ?unitCode,
        if (note.isNotEmpty) 'note': note,
      },
    );
    return ShoppingItem.fromJson(body as Map<String, dynamic>);
  }

  Future<ShoppingItem> setChecked(
    String accessToken,
    String householdId,
    String itemId,
    bool isChecked,
  ) async {
    final body = await _api.patch(
      '/api/v1/households/$householdId/shopping-list/items/$itemId',
      accessToken: accessToken,
      body: {'is_checked': isChecked},
    );
    return ShoppingItem.fromJson(body as Map<String, dynamic>);
  }

  Future<ShoppingItem> updateCategory(
    String accessToken,
    String householdId,
    String itemId,
    String categoryCode,
  ) async {
    final body = await _api.patch(
      '/api/v1/households/$householdId/shopping-list/items/$itemId',
      accessToken: accessToken,
      body: {'category_code': categoryCode},
    );
    return ShoppingItem.fromJson(body as Map<String, dynamic>);
  }

  Future<void> deleteItem(
    String accessToken,
    String householdId,
    String itemId,
  ) async {
    await _api.delete(
      '/api/v1/households/$householdId/shopping-list/items/$itemId',
      accessToken: accessToken,
    );
  }

  Future<GenerateShoppingResult> generateFromMealPlan(
    String accessToken,
    String householdId, {
    required String from,
    required String to,
    required bool preview,
  }) async {
    final body = await _api.post(
      '/api/v1/households/$householdId/shopping-list/generate',
      accessToken: accessToken,
      body: {'from': from, 'to': to, 'preview': preview},
    );
    return GenerateShoppingResult.fromJson(body as Map<String, dynamic>);
  }

  Future<ShoppingListData> completeList(
    String accessToken,
    String householdId,
  ) async {
    final body = await _api.post(
      '/api/v1/households/$householdId/shopping-list/complete',
      accessToken: accessToken,
    );
    return ShoppingListData.fromJson(body as Map<String, dynamic>);
  }
}

final shoppingRepositoryProvider = Provider<ShoppingRepository>(
  (ref) => ShoppingRepository(ref.watch(apiClientProvider)),
);
