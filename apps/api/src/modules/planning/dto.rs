use chrono::{DateTime, NaiveDate, Utc};
use rust_decimal::Decimal;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Debug, Deserialize)]
pub struct MealPlanQuery {
    pub from: Option<NaiveDate>,
    pub to: Option<NaiveDate>,
}

#[derive(Debug, Serialize)]
pub struct MealPlanResponse {
    pub from: NaiveDate,
    pub to: NaiveDate,
    pub meals: Vec<PlannedMealResponse>,
}

#[derive(Debug, Serialize)]
pub struct PlannedMealResponse {
    pub id: Uuid,
    pub meal_plan_id: Uuid,
    pub meal_date: NaiveDate,
    pub meal_family_code: Option<String>,
    pub recipe_id: Option<Uuid>,
    pub recipe_version_id: Option<Uuid>,
    pub recipe_version_number: Option<i32>,
    pub title: String,
    pub servings: i32,
    pub notes: String,
    pub status: String,
    pub sort_order: i32,
    pub prepared_meal_id: Option<Uuid>,
    pub conflicting_allergens: Vec<String>,
    pub has_allergen_conflict: bool,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct CreatePlannedMealRequest {
    pub meal_date: NaiveDate,
    #[serde(default)]
    pub meal_family_code: Option<String>,
    #[serde(default)]
    pub recipe_id: Option<Uuid>,
    #[serde(default)]
    pub title: Option<String>,
    pub servings: Option<i32>,
    #[serde(default)]
    pub notes: String,
}

#[derive(Debug, Deserialize)]
pub struct UpdatePlannedMealRequest {
    #[serde(default)]
    pub meal_date: Option<NaiveDate>,
    #[serde(default)]
    pub meal_family_code: Option<Option<String>>,
    #[serde(default)]
    pub title: Option<String>,
    #[serde(default)]
    pub servings: Option<i32>,
    #[serde(default)]
    pub notes: Option<String>,
    #[serde(default)]
    pub status: Option<String>,
    #[serde(default)]
    pub leftover_portions: Option<Decimal>,
    #[serde(default)]
    pub leftover_storage_location: Option<String>,
    #[serde(default)]
    pub leftover_use_by: Option<NaiveDate>,
}

#[derive(Debug, Serialize)]
pub struct LeftoverResponse {
    pub id: Uuid,
    pub prepared_meal_id: Uuid,
    pub title: String,
    pub portions: Decimal,
    pub storage_location: String,
    pub use_by: Option<NaiveDate>,
    pub status: String,
    pub cooked_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct UpdateLeftoverRequest {
    #[serde(default)]
    pub portions: Option<Decimal>,
    #[serde(default)]
    pub storage_location: Option<String>,
    #[serde(default)]
    pub use_by: Option<Option<NaiveDate>>,
    #[serde(default)]
    pub status: Option<String>,
}
