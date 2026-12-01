class PlannedMeal {
  const PlannedMeal({
    required this.id,
    required this.mealPlanId,
    required this.mealDate,
    required this.mealFamilyCode,
    required this.recipeId,
    required this.recipeVersionId,
    required this.recipeVersionNumber,
    required this.title,
    required this.servings,
    required this.notes,
    required this.status,
    required this.sortOrder,
    required this.preparedMealId,
    required this.conflictingAllergens,
    required this.hasAllergenConflict,
  });

  factory PlannedMeal.fromJson(Map<String, dynamic> json) {
    return PlannedMeal(
      id: json['id'] as String,
      mealPlanId: json['meal_plan_id'] as String,
      mealDate: json['meal_date'] as String,
      mealFamilyCode: json['meal_family_code'] as String?,
      recipeId: json['recipe_id'] as String?,
      recipeVersionId: json['recipe_version_id'] as String?,
      recipeVersionNumber: json['recipe_version_number'] as int?,
      title: json['title'] as String,
      servings: json['servings'] as int,
      notes: (json['notes'] as String?) ?? '',
      status: json['status'] as String,
      sortOrder: (json['sort_order'] as int?) ?? 0,
      preparedMealId: json['prepared_meal_id'] as String?,
      conflictingAllergens:
          ((json['conflicting_allergens'] as List<dynamic>?) ?? const [])
              .cast<String>(),
      hasAllergenConflict: (json['has_allergen_conflict'] as bool?) ?? false,
    );
  }

  final String id;
  final String mealPlanId;
  final String mealDate;
  final String? mealFamilyCode;
  final String? recipeId;
  final String? recipeVersionId;
  final int? recipeVersionNumber;
  final String title;
  final int servings;
  final String notes;
  final String status;
  final int sortOrder;
  final String? preparedMealId;
  final List<String> conflictingAllergens;
  final bool hasAllergenConflict;

  bool get isTerminal => status == 'skipped' || status == 'cancelled';
  bool get isCooked => status == 'cooked';
}

class MealPlanWeek {
  const MealPlanWeek({
    required this.from,
    required this.to,
    required this.meals,
  });

  factory MealPlanWeek.fromJson(Map<String, dynamic> json) {
    return MealPlanWeek(
      from: json['from'] as String,
      to: json['to'] as String,
      meals: (json['meals'] as List<dynamic>)
          .map((e) => PlannedMeal.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final String from;
  final String to;
  final List<PlannedMeal> meals;
}

class LeftoverItem {
  const LeftoverItem({
    required this.id,
    required this.preparedMealId,
    required this.title,
    required this.portions,
    required this.storageLocation,
    required this.useBy,
    required this.status,
  });

  factory LeftoverItem.fromJson(Map<String, dynamic> json) {
    return LeftoverItem(
      id: json['id'] as String,
      preparedMealId: json['prepared_meal_id'] as String,
      title: json['title'] as String,
      portions: json['portions'].toString(),
      storageLocation: json['storage_location'] as String,
      useBy: json['use_by'] as String?,
      status: json['status'] as String,
    );
  }

  final String id;
  final String preparedMealId;
  final String title;
  final String portions;
  final String storageLocation;
  final String? useBy;
  final String status;
}
