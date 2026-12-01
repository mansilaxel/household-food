use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Debug, Serialize)]
pub struct UnitDto {
    pub code: String,
    pub dimension: String,
    pub symbol: String,
    pub name: String,
}

#[derive(Debug, Serialize)]
pub struct TaxonomyItemDto {
    pub code: String,
    pub name: String,
}

#[derive(Debug, Serialize)]
pub struct CatalogMetadataResponse {
    pub units: Vec<UnitDto>,
    pub allergens: Vec<TaxonomyItemDto>,
    pub categories: Vec<TaxonomyItemDto>,
    pub shopping_categories: Vec<TaxonomyItemDto>,
    pub cuisines: Vec<TaxonomyItemDto>,
    pub diets: Vec<TaxonomyItemDto>,
    pub meal_families: Vec<TaxonomyItemDto>,
}

#[derive(Debug, Serialize)]
pub struct IngredientDto {
    pub id: Uuid,
    pub is_local: bool,
    pub category_code: String,
    pub default_unit_code: String,
    pub default_unit_dimension: String,
    pub name: String,
    pub allergens: Vec<String>,
}

#[derive(Debug, Deserialize)]
pub struct IngredientListQuery {
    pub q: Option<String>,
    pub category: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct CreateLocalIngredientRequest {
    pub name: String,
    pub category_code: String,
    pub default_unit_code: String,
    #[serde(default)]
    pub allergens: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DietPreferenceDto {
    pub diet_code: String,
    pub is_hard: bool,
}

#[derive(Debug, Serialize)]
pub struct DietaryProfileResponse {
    pub member_allergens: Vec<String>,
    pub member_diets: Vec<DietPreferenceDto>,
    pub household_allergens: Vec<String>,
}

#[derive(Debug, Deserialize)]
pub struct UpdateDietaryProfileRequest {
    #[serde(default)]
    pub allergens: Vec<String>,
    #[serde(default)]
    pub diets: Vec<DietPreferenceDto>,
}
