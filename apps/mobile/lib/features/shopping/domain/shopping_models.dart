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

class ShoppingSuggestion {
  const ShoppingSuggestion({
    required this.displayName,
    required this.ingredientId,
    required this.categoryCode,
    required this.categoryName,
    required this.defaultUnitCode,
  });

  factory ShoppingSuggestion.fromJson(Map<String, dynamic> json) {
    return ShoppingSuggestion(
      displayName: json['display_name'] as String,
      ingredientId: json['ingredient_id'] as String?,
      categoryCode: json['category_code'] as String,
      categoryName: json['category_name'] as String,
      defaultUnitCode: json['default_unit_code'] as String?,
    );
  }

  final String displayName;
  final String? ingredientId;
  final String categoryCode;
  final String categoryName;
  final String? defaultUnitCode;
}

class ParsedShoppingInput {
  const ParsedShoppingInput({required this.term, this.quantity, this.unitCode});

  final String term;
  final String? quantity;
  final String? unitCode;
}

const _unitAliases = <String, String>{
  'mg': 'mg',
  'g': 'g',
  'gr': 'g',
  'gram': 'g',
  'kg': 'kg',
  'kilo': 'kg',
  'ml': 'ml',
  'cl': 'cl',
  'dl': 'dl',
  'l': 'l',
  'liter': 'l',
  'litre': 'l',
  'pcs': 'pcs',
  'pc': 'pcs',
  'x': 'pcs',
  'st': 'pcs',
  'stuks': 'pcs',
  'stuk': 'pcs',
  'can': 'can',
  'cans': 'can',
  'blik': 'can',
  'bunch': 'bunch',
  'bosje': 'bunch',
  'slice': 'slice',
  'slices': 'slice',
  'clove': 'clove',
  'cloves': 'clove',
  'tsp': 'tsp',
  'tbsp': 'tbsp',
  'cup': 'cup',
  'cups': 'cup',
};

final _leadingQtyUnitPattern = RegExp(
  r'^\s*(\d+(?:[.,]\d+)?)\s*([a-zA-Z]+)?\s+(.+)$',
);

ParsedShoppingInput parseShoppingInput(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return const ParsedShoppingInput(term: '');
  }

  final match = _leadingQtyUnitPattern.firstMatch(trimmed);
  if (match == null) {
    return ParsedShoppingInput(term: trimmed);
  }

  final qtyRaw = match.group(1)!.replaceAll(',', '.');
  final parsedQty = double.tryParse(qtyRaw);
  if (parsedQty == null || parsedQty <= 0) {
    return ParsedShoppingInput(term: trimmed);
  }

  final maybeUnit = match.group(2)?.toLowerCase();
  final rest = match.group(3)!.trim();

  if (maybeUnit != null) {
    final mapped = _unitAliases[maybeUnit];
    if (mapped != null) {
      return ParsedShoppingInput(
        term: rest,
        quantity: qtyRaw,
        unitCode: mapped,
      );
    }
    // Unknown word right after number (e.g. "4 kip" where "kip" isn't a unit):
    // treat the number as count quantity and keep the full phrase as term.
    return ParsedShoppingInput(
      term: '${match.group(2)!} $rest'.trim(),
      quantity: qtyRaw,
      unitCode: 'pcs',
    );
  }

  return ParsedShoppingInput(term: rest, quantity: qtyRaw, unitCode: 'pcs');
}
