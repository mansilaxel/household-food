class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.shoppingListId,
    required this.ingredientId,
    required this.displayName,
    required this.categoryCode,
    required this.categoryName,
    required this.quantity,
    required this.unitCode,
    required this.unitSymbol,
    required this.source,
    required this.sourceRefId,
    required this.isChecked,
    required this.note,
    required this.version,
  });

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    return ShoppingItem(
      id: json['id'] as String,
      shoppingListId: json['shopping_list_id'] as String,
      ingredientId: json['ingredient_id'] as String?,
      displayName: json['display_name'] as String,
      categoryCode: json['category_code'] as String,
      categoryName: json['category_name'] as String,
      quantity: json['quantity']?.toString(),
      unitCode: json['unit_code'] as String?,
      unitSymbol: json['unit_symbol'] as String?,
      source: json['source'] as String,
      sourceRefId: json['source_ref_id'] as String?,
      isChecked: json['is_checked'] as bool,
      note: (json['note'] as String?) ?? '',
      version: (json['version'] as int?) ?? 1,
    );
  }

  final String id;
  final String shoppingListId;
  final String? ingredientId;
  final String displayName;
  final String categoryCode;
  final String categoryName;
  final String? quantity;
  final String? unitCode;
  final String? unitSymbol;
  final String source;
  final String? sourceRefId;
  final bool isChecked;
  final String note;
  final int version;

  String? get formattedAmount {
    if (quantity == null) return null;
    if (unitSymbol != null && unitSymbol!.isNotEmpty) {
      return '$quantity $unitSymbol';
    }
    return quantity;
  }
}

class ShoppingListData {
  const ShoppingListData({
    required this.id,
    required this.status,
    required this.items,
  });

  factory ShoppingListData.fromJson(Map<String, dynamic> json) {
    return ShoppingListData(
      id: json['id'] as String,
      status: json['status'] as String,
      items: (json['items'] as List<dynamic>)
          .map((e) => ShoppingItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final String id;
  final String status;
  final List<ShoppingItem> items;
}

class GeneratedShoppingPreviewItem {
  const GeneratedShoppingPreviewItem({
    required this.ingredientId,
    required this.displayName,
    required this.categoryCode,
    required this.categoryName,
    required this.quantity,
    required this.unitCode,
    required this.unitSymbol,
    required this.action,
  });

  factory GeneratedShoppingPreviewItem.fromJson(Map<String, dynamic> json) {
    return GeneratedShoppingPreviewItem(
      ingredientId: json['ingredient_id'] as String,
      displayName: json['display_name'] as String,
      categoryCode: json['category_code'] as String,
      categoryName: json['category_name'] as String,
      quantity: json['quantity'].toString(),
      unitCode: json['unit_code'] as String,
      unitSymbol: json['unit_symbol'] as String,
      action: json['action'] as String,
    );
  }

  final String ingredientId;
  final String displayName;
  final String categoryCode;
  final String categoryName;
  final String quantity;
  final String unitCode;
  final String unitSymbol;
  final String action;
}

class GenerateShoppingResult {
  const GenerateShoppingResult({
    required this.preview,
    required this.items,
    required this.list,
  });

  factory GenerateShoppingResult.fromJson(Map<String, dynamic> json) {
    return GenerateShoppingResult(
      preview: json['preview'] as bool,
      items: (json['items'] as List<dynamic>)
          .map(
            (e) => GeneratedShoppingPreviewItem.fromJson(
              e as Map<String, dynamic>,
            ),
          )
          .toList(),
      list: json['list'] == null
          ? null
          : ShoppingListData.fromJson(json['list'] as Map<String, dynamic>),
    );
  }

  final bool preview;
  final List<GeneratedShoppingPreviewItem> items;
  final ShoppingListData? list;
}
