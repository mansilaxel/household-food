use chrono::{DateTime, Utc};
use rust_decimal::Decimal;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Debug, Deserialize)]
pub struct RecipeListQuery {
    pub q: Option<String>,
    pub cuisine: Option<String>,
    pub meal_family: Option<String>,
    pub diet: Option<String>,
    #[serde(default)]
    pub safe_only: bool,
}

#[derive(Debug, Deserialize)]
pub struct UpsertRecipeIngredientInput {
    pub ingredient_id: Uuid,
    pub quantity: Decimal,
    pub unit_code: String,
    #[serde(default)]
    pub preparation_note: String,
}

#[derive(Debug, Deserialize)]
pub struct UpsertRecipeRequest {
    pub title: String,
    #[serde(default)]
    pub description: String,
    pub servings: i32,
    pub prep_minutes: Option<i32>,
    pub cook_minutes: Option<i32>,
    pub cuisine_code: Option<String>,
    pub meal_family_code: Option<String>,
    #[serde(default)]
    pub notes: String,
    pub ingredients: Vec<UpsertRecipeIngredientInput>,
    pub steps: Vec<String>,
    #[serde(default)]
    pub diets: Vec<String>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub may_contain_allergens: Vec<String>,
}

#[derive(Debug, Serialize)]
pub struct RecipeSummaryResponse {
    pub id: Uuid,
    pub current_version_id: Uuid,
    pub version_number: i32,
    pub title: String,
    pub description: String,
    pub servings: i32,
    pub prep_minutes: Option<i32>,
    pub cook_minutes: Option<i32>,
    pub cuisine_code: Option<String>,
    pub meal_family_code: Option<String>,
    pub diets: Vec<String>,
    pub tags: Vec<String>,
    pub derived_allergens: Vec<String>,
    pub may_contain_allergens: Vec<String>,
    pub conflicting_allergens: Vec<String>,
    pub has_allergen_conflict: bool,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Serialize)]
pub struct RecipeIngredientDto {
    pub id: Uuid,
    pub ingredient_id: Uuid,
    pub ingredient_name: String,
    pub is_local_ingredient: bool,
    pub quantity: Decimal,
    pub unit_code: String,
    pub unit_symbol: String,
    pub preparation_note: String,
    pub allergens: Vec<String>,
}

#[derive(Debug, Serialize)]
pub struct RecipeStepDto {
    pub step_number: i32,
    pub instruction: String,
}

#[derive(Debug, Serialize)]
pub struct RecipeDetailResponse {
    pub id: Uuid,
    pub current_version_id: Uuid,
    pub version_number: i32,
    pub title: String,
    pub description: String,
    pub servings: i32,
    pub prep_minutes: Option<i32>,
    pub cook_minutes: Option<i32>,
    pub cuisine_code: Option<String>,
    pub meal_family_code: Option<String>,
    pub notes: String,
    pub ingredients: Vec<RecipeIngredientDto>,
    pub steps: Vec<RecipeStepDto>,
    pub diets: Vec<String>,
    pub tags: Vec<String>,
    pub derived_allergens: Vec<String>,
    pub may_contain_allergens: Vec<String>,
    pub conflicting_allergens: Vec<String>,
    pub has_allergen_conflict: bool,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Serialize)]
pub struct RecipeVersionSummaryDto {
    pub id: Uuid,
    pub version_number: i32,
    pub title: String,
    pub servings: i32,
    pub created_at: DateTime<Utc>,
}
