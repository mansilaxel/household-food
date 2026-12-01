class UnitItem {
  const UnitItem({
    required this.code,
    required this.dimension,
    required this.symbol,
    required this.name,
  });

  factory UnitItem.fromJson(Map<String, dynamic> json) {
    return UnitItem(
      code: json['code'] as String,
      dimension: json['dimension'] as String,
      symbol: json['symbol'] as String,
      name: json['name'] as String,
    );
  }

  final String code;
  final String dimension;
  final String symbol;
  final String name;
}

class TaxonomyItem {
  const TaxonomyItem({required this.code, required this.name});

  factory TaxonomyItem.fromJson(Map<String, dynamic> json) {
    return TaxonomyItem(
      code: json['code'] as String,
      name: json['name'] as String,
    );
  }

  final String code;
  final String name;
}

class CatalogMetadata {
  const CatalogMetadata({
    required this.units,
    required this.allergens,
    required this.categories,
    this.shoppingCategories = const [],
    required this.cuisines,
    required this.diets,
    required this.mealFamilies,
  });

  factory CatalogMetadata.fromJson(Map<String, dynamic> json) {
    List<TaxonomyItem> parseTax(String key) => (json[key] as List<dynamic>)
        .map((e) => TaxonomyItem.fromJson(e as Map<String, dynamic>))
        .toList();

    final categories = parseTax('categories');
    final shoppingCategories = json['shopping_categories'] != null
        ? parseTax('shopping_categories')
        : categories;

    return CatalogMetadata(
      units: (json['units'] as List<dynamic>)
          .map((e) => UnitItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      allergens: parseTax('allergens'),
      categories: categories,
      shoppingCategories: shoppingCategories,
      cuisines: parseTax('cuisines'),
      diets: parseTax('diets'),
      mealFamilies: parseTax('meal_families'),
    );
  }

  final List<UnitItem> units;
  final List<TaxonomyItem> allergens;
  final List<TaxonomyItem> categories;
  final List<TaxonomyItem> shoppingCategories;
  final List<TaxonomyItem> cuisines;
  final List<TaxonomyItem> diets;
  final List<TaxonomyItem> mealFamilies;

  String allergenName(String code) => allergens
      .firstWhere(
        (a) => a.code == code,
        orElse: () => TaxonomyItem(code: code, name: code),
      )
      .name;

  String? cuisineName(String? code) {
    if (code == null) return null;
    return cuisines
        .firstWhere(
          (c) => c.code == code,
          orElse: () => TaxonomyItem(code: code, name: code),
        )
        .name;
  }

  String? mealFamilyName(String? code) {
    if (code == null) return null;
    return mealFamilies
        .firstWhere(
          (m) => m.code == code,
          orElse: () => TaxonomyItem(code: code, name: code),
        )
        .name;
  }

  List<UnitItem> unitsForDimension(String dimension) =>
      units.where((u) => u.dimension == dimension).toList();
}

class IngredientItem {
  const IngredientItem({
    required this.id,
    required this.isLocal,
    required this.categoryCode,
    required this.defaultUnitCode,
    required this.defaultUnitDimension,
    required this.name,
    required this.allergens,
  });

  factory IngredientItem.fromJson(Map<String, dynamic> json) {
    return IngredientItem(
      id: json['id'] as String,
      isLocal: json['is_local'] as bool,
      categoryCode: json['category_code'] as String,
      defaultUnitCode: json['default_unit_code'] as String,
      defaultUnitDimension: json['default_unit_dimension'] as String,
      name: json['name'] as String,
      allergens: (json['allergens'] as List<dynamic>).cast<String>(),
    );
  }

  final String id;
  final bool isLocal;
  final String categoryCode;
  final String defaultUnitCode;
  final String defaultUnitDimension;
  final String name;
  final List<String> allergens;
}

class DietPreference {
  const DietPreference({required this.dietCode, required this.isHard});

  factory DietPreference.fromJson(Map<String, dynamic> json) {
    return DietPreference(
      dietCode: json['diet_code'] as String,
      isHard: json['is_hard'] as bool,
    );
  }

  final String dietCode;
  final bool isHard;

  Map<String, dynamic> toJson() => {'diet_code': dietCode, 'is_hard': isHard};
}

class DietaryProfile {
  const DietaryProfile({
    required this.memberAllergens,
    required this.memberDiets,
    required this.householdAllergens,
  });

  factory DietaryProfile.fromJson(Map<String, dynamic> json) {
    return DietaryProfile(
      memberAllergens: (json['member_allergens'] as List<dynamic>)
          .cast<String>(),
      memberDiets: (json['member_diets'] as List<dynamic>)
          .map((e) => DietPreference.fromJson(e as Map<String, dynamic>))
          .toList(),
      householdAllergens: (json['household_allergens'] as List<dynamic>)
          .cast<String>(),
    );
  }

  final List<String> memberAllergens;
  final List<DietPreference> memberDiets;
  final List<String> householdAllergens;
}

class RecipeSummary {
  const RecipeSummary({
    required this.id,
    required this.currentVersionId,
    required this.versionNumber,
    required this.title,
    required this.description,
    required this.servings,
    required this.prepMinutes,
    required this.cookMinutes,
    required this.cuisineCode,
    required this.mealFamilyCode,
    required this.diets,
    required this.tags,
    required this.derivedAllergens,
    required this.mayContainAllergens,
    required this.conflictingAllergens,
    required this.hasAllergenConflict,
  });

  factory RecipeSummary.fromJson(Map<String, dynamic> json) {
    return RecipeSummary(
      id: json['id'] as String,
      currentVersionId: json['current_version_id'] as String,
      versionNumber: json['version_number'] as int,
      title: json['title'] as String,
      description: json['description'] as String,
      servings: json['servings'] as int,
      prepMinutes: json['prep_minutes'] as int?,
      cookMinutes: json['cook_minutes'] as int?,
      cuisineCode: json['cuisine_code'] as String?,
      mealFamilyCode: json['meal_family_code'] as String?,
      diets: (json['diets'] as List<dynamic>).cast<String>(),
      tags: (json['tags'] as List<dynamic>).cast<String>(),
      derivedAllergens: (json['derived_allergens'] as List<dynamic>)
          .cast<String>(),
      mayContainAllergens: (json['may_contain_allergens'] as List<dynamic>)
          .cast<String>(),
      conflictingAllergens: (json['conflicting_allergens'] as List<dynamic>)
          .cast<String>(),
      hasAllergenConflict: json['has_allergen_conflict'] as bool,
    );
  }

  final String id;
  final String currentVersionId;
  final int versionNumber;
  final String title;
  final String description;
  final int servings;
  final int? prepMinutes;
  final int? cookMinutes;
  final String? cuisineCode;
  final String? mealFamilyCode;
  final List<String> diets;
  final List<String> tags;
  final List<String> derivedAllergens;
  final List<String> mayContainAllergens;
  final List<String> conflictingAllergens;
  final bool hasAllergenConflict;

  int? get totalMinutes {
    if (prepMinutes == null && cookMinutes == null) return null;
    return (prepMinutes ?? 0) + (cookMinutes ?? 0);
  }
}

class RecipeIngredientLine {
  const RecipeIngredientLine({
    required this.id,
    required this.ingredientId,
    required this.ingredientName,
    required this.isLocalIngredient,
    required this.quantity,
    required this.unitCode,
    required this.unitSymbol,
    required this.preparationNote,
    required this.allergens,
  });

  factory RecipeIngredientLine.fromJson(Map<String, dynamic> json) {
    return RecipeIngredientLine(
      id: json['id'] as String,
      ingredientId: json['ingredient_id'] as String,
      ingredientName: json['ingredient_name'] as String,
      isLocalIngredient: json['is_local_ingredient'] as bool,
      quantity: json['quantity'].toString(),
      unitCode: json['unit_code'] as String,
      unitSymbol: json['unit_symbol'] as String,
      preparationNote: json['preparation_note'] as String,
      allergens: (json['allergens'] as List<dynamic>).cast<String>(),
    );
  }

  final String id;
  final String ingredientId;
  final String ingredientName;
  final bool isLocalIngredient;
  final String quantity;
  final String unitCode;
  final String unitSymbol;
  final String preparationNote;
  final List<String> allergens;
}

class RecipeStep {
  const RecipeStep({required this.stepNumber, required this.instruction});

  factory RecipeStep.fromJson(Map<String, dynamic> json) {
    return RecipeStep(
      stepNumber: json['step_number'] as int,
      instruction: json['instruction'] as String,
    );
  }

  final int stepNumber;
  final String instruction;
}

class RecipeDetail {
  const RecipeDetail({
    required this.id,
    required this.currentVersionId,
    required this.versionNumber,
    required this.title,
    required this.description,
    required this.servings,
    required this.prepMinutes,
    required this.cookMinutes,
    required this.cuisineCode,
    required this.mealFamilyCode,
    required this.notes,
    required this.ingredients,
    required this.steps,
    required this.diets,
    required this.tags,
    required this.derivedAllergens,
    required this.mayContainAllergens,
    required this.conflictingAllergens,
    required this.hasAllergenConflict,
  });

  factory RecipeDetail.fromJson(Map<String, dynamic> json) {
    return RecipeDetail(
      id: json['id'] as String,
      currentVersionId: json['current_version_id'] as String,
      versionNumber: json['version_number'] as int,
      title: json['title'] as String,
      description: json['description'] as String,
      servings: json['servings'] as int,
      prepMinutes: json['prep_minutes'] as int?,
      cookMinutes: json['cook_minutes'] as int?,
      cuisineCode: json['cuisine_code'] as String?,
      mealFamilyCode: json['meal_family_code'] as String?,
      notes: json['notes'] as String,
      ingredients: (json['ingredients'] as List<dynamic>)
          .map((e) => RecipeIngredientLine.fromJson(e as Map<String, dynamic>))
          .toList(),
      steps: (json['steps'] as List<dynamic>)
          .map((e) => RecipeStep.fromJson(e as Map<String, dynamic>))
          .toList(),
      diets: (json['diets'] as List<dynamic>).cast<String>(),
      tags: (json['tags'] as List<dynamic>).cast<String>(),
      derivedAllergens: (json['derived_allergens'] as List<dynamic>)
          .cast<String>(),
      mayContainAllergens: (json['may_contain_allergens'] as List<dynamic>)
          .cast<String>(),
      conflictingAllergens: (json['conflicting_allergens'] as List<dynamic>)
          .cast<String>(),
      hasAllergenConflict: json['has_allergen_conflict'] as bool,
    );
  }

  final String id;
  final String currentVersionId;
  final int versionNumber;
  final String title;
  final String description;
  final int servings;
  final int? prepMinutes;
  final int? cookMinutes;
  final String? cuisineCode;
  final String? mealFamilyCode;
  final String notes;
  final List<RecipeIngredientLine> ingredients;
  final List<RecipeStep> steps;
  final List<String> diets;
  final List<String> tags;
  final List<String> derivedAllergens;
  final List<String> mayContainAllergens;
  final List<String> conflictingAllergens;
  final bool hasAllergenConflict;
}
