use chrono::{DateTime, NaiveDate, Utc};
use rust_decimal::Decimal;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Debug, Serialize)]
pub struct ShoppingListResponse {
    pub id: Uuid,
    pub status: String,
    pub items: Vec<ShoppingItemResponse>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Serialize)]
pub struct ShoppingItemResponse {
    pub id: Uuid,
    pub shopping_list_id: Uuid,
    pub ingredient_id: Option<Uuid>,
    pub display_name: String,
    pub category_code: String,
    pub category_name: String,
    pub quantity: Option<Decimal>,
    pub unit_code: Option<String>,
    pub unit_symbol: Option<String>,
    pub source: String,
    pub source_ref_id: Option<Uuid>,
    pub is_checked: bool,
    pub note: String,
    pub version: i32,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Debug, Deserialize)]
pub struct CreateShoppingItemRequest {
    #[serde(default)]
    pub ingredient_id: Option<Uuid>,
    #[serde(default)]
    pub display_name: Option<String>,
    #[serde(default)]
    pub category_code: Option<String>,
    #[serde(default)]
    pub quantity: Option<Decimal>,
    #[serde(default)]
    pub unit_code: Option<String>,
    #[serde(default)]
    pub note: String,
}

#[derive(Debug, Deserialize)]
pub struct UpdateShoppingItemRequest {
    #[serde(default)]
    pub display_name: Option<String>,
    #[serde(default)]
    pub category_code: Option<String>,
    #[serde(default)]
    pub quantity: Option<Option<Decimal>>,
    #[serde(default)]
    pub unit_code: Option<Option<String>>,
    #[serde(default)]
    pub is_checked: Option<bool>,
    #[serde(default)]
    pub note: Option<String>,
}

#[derive(Debug, Deserialize)]
pub struct GenerateShoppingListRequest {
    #[serde(default)]
    pub from: Option<NaiveDate>,
    #[serde(default)]
    pub to: Option<NaiveDate>,
    #[serde(default)]
    pub recipe_id: Option<Uuid>,
    #[serde(default)]
    pub servings: Option<i32>,
    #[serde(default)]
    pub preview: bool,
}

#[derive(Debug, Serialize)]
pub struct GeneratedItemPreview {
    pub ingredient_id: Uuid,
    pub display_name: String,
    pub category_code: String,
    pub category_name: String,
    pub quantity: Decimal,
    pub unit_code: String,
    pub unit_symbol: String,
    pub action: String,
}

#[derive(Debug, Deserialize)]
pub struct ShoppingSuggestionQuery {
    #[serde(default)]
    pub q: Option<String>,
}

#[derive(Debug, Serialize)]
pub struct ShoppingSuggestionDto {
    pub display_name: String,
    pub ingredient_id: Option<Uuid>,
    pub category_code: String,
    pub category_name: String,
    pub default_unit_code: Option<String>,
}

#[derive(Debug, Serialize)]
pub struct GenerateShoppingListResponse {
    pub preview: bool,
    pub items: Vec<GeneratedItemPreview>,
    pub list: Option<ShoppingListResponse>,
}
