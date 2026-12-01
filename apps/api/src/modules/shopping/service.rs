use std::collections::{BTreeMap, HashSet};

use chrono::{DateTime, Utc};
use rust_decimal::Decimal;
use serde_json::json;
use sqlx::{PgPool, Postgres, Transaction};
use uuid::Uuid;

use crate::{
    http::{error::AppError, locale::Locale},
    modules::{
        audit,
        catalog::service::require_membership,
        database_error,
        households::domain::Role,
        is_unique_violation,
        shopping::dto::{
            CreateShoppingItemRequest, GenerateShoppingListRequest, GenerateShoppingListResponse,
            GeneratedItemPreview, ShoppingItemResponse, ShoppingListResponse,
            ShoppingSuggestionDto, UpdateShoppingItemRequest,
        },
    },
};

#[derive(Debug, sqlx::FromRow)]
struct ShoppingListRow {
    id: Uuid,
    status: String,
    created_at: DateTime<Utc>,
    updated_at: DateTime<Utc>,
}

#[derive(Debug, sqlx::FromRow)]
struct ShoppingItemRow {
    id: Uuid,
    shopping_list_id: Uuid,
    ingredient_id: Option<Uuid>,
    display_name: String,
    ing_name_en: Option<String>,
    ing_name_nl: Option<String>,
    ing_name_fr: Option<String>,
    category_code: String,
    cat_name_en: String,
    cat_name_nl: String,
    cat_name_fr: String,
    quantity: Option<Decimal>,
    unit_code: Option<String>,
    unit_symbol: Option<String>,
    source: String,
    source_ref_id: Option<Uuid>,
    is_checked: bool,
    note: String,
    version: i32,
    created_at: DateTime<Utc>,
    updated_at: DateTime<Utc>,
}

fn map_item_row(row: ShoppingItemRow, locale: Locale) -> ShoppingItemResponse {
    let display_name = match row.ing_name_en.as_deref() {
        Some(en) => locale
            .pick(en, row.ing_name_nl.as_deref(), row.ing_name_fr.as_deref())
            .to_string(),
        None => row.display_name,
    };
    let category_name = locale
        .pick(
            &row.cat_name_en,
            Some(&row.cat_name_nl),
            Some(&row.cat_name_fr),
        )
        .to_string();

    ShoppingItemResponse {
        id: row.id,
        shopping_list_id: row.shopping_list_id,
        ingredient_id: row.ingredient_id,
        display_name,
        category_code: row.category_code,
        category_name,
        quantity: row.quantity.map(|q| q.normalize()),
        unit_code: row.unit_code,
        unit_symbol: row.unit_symbol,
        source: row.source,
        source_ref_id: row.source_ref_id,
        is_checked: row.is_checked,
        note: row.note,
        version: row.version,
        created_at: row.created_at,
        updated_at: row.updated_at,
    }
}

async fn ensure_active_list(
    tx: &mut Transaction<'_, Postgres>,
    household_id: Uuid,
    user_id: Uuid,
) -> Result<ShoppingListRow, AppError> {
    if let Some(existing) = sqlx::query_as::<_, ShoppingListRow>(
        r#"
        SELECT id, status, created_at, updated_at
        FROM shopping_lists
        WHERE household_id = $1 AND status = 'active'
        "#,
    )
    .bind(household_id)
    .fetch_optional(&mut **tx)
    .await
    .map_err(|e| database_error("fetch active shopping list", e))?
    {
        return Ok(existing);
    }

    let inserted = sqlx::query_as::<_, ShoppingListRow>(
        r#"
        INSERT INTO shopping_lists (household_id, status, created_by_user_id)
        VALUES ($1, 'active', $2)
        RETURNING id, status, created_at, updated_at
        "#,
    )
    .bind(household_id)
    .bind(user_id)
    .fetch_one(&mut **tx)
    .await;

    match inserted {
        Ok(row) => Ok(row),
        Err(err) if is_unique_violation(&err) => sqlx::query_as::<_, ShoppingListRow>(
            r#"
            SELECT id, status, created_at, updated_at
            FROM shopping_lists
            WHERE household_id = $1 AND status = 'active'
            "#,
        )
        .bind(household_id)
        .fetch_one(&mut **tx)
        .await
        .map_err(|e| database_error("fetch active shopping list after conflict", e)),
        Err(err) => Err(database_error("create active shopping list", err)),
    }
}

async fn load_list_items(
    pool: &PgPool,
    household_id: Uuid,
    list_id: Uuid,
    locale: Locale,
) -> Result<Vec<ShoppingItemResponse>, AppError> {
    let rows = sqlx::query_as::<_, ShoppingItemRow>(
        r#"
        SELECT
            si.id,
            si.shopping_list_id,
            si.ingredient_id,
            si.display_name,
            i.name_en AS ing_name_en,
            i.name_nl AS ing_name_nl,
            i.name_fr AS ing_name_fr,
            si.category_code,
            ic.name_en AS cat_name_en,
            ic.name_nl AS cat_name_nl,
            ic.name_fr AS cat_name_fr,
            si.quantity,
            si.unit_code,
            u.symbol AS unit_symbol,
            si.source,
            si.source_ref_id,
            si.is_checked,
            si.note,
            si.version,
            si.created_at,
            si.updated_at
        FROM shopping_list_items si
        JOIN shopping_categories ic ON ic.code = si.category_code
        LEFT JOIN ingredients i ON i.id = si.ingredient_id
        LEFT JOIN units u ON u.code = si.unit_code
        WHERE si.household_id = $1
          AND si.shopping_list_id = $2
          AND si.deleted_at IS NULL
        ORDER BY si.is_checked ASC, ic.sort_order ASC, si.display_name ASC, si.created_at ASC
        "#,
    )
    .bind(household_id)
    .bind(list_id)
    .fetch_all(pool)
    .await
    .map_err(|e| database_error("load shopping list items", e))?;

    Ok(rows
        .into_iter()
        .map(|row| map_item_row(row, locale))
        .collect())
}

async fn load_single_item(
    pool: &PgPool,
    household_id: Uuid,
    item_id: Uuid,
    locale: Locale,
) -> Result<ShoppingItemResponse, AppError> {
    let row = sqlx::query_as::<_, ShoppingItemRow>(
        r#"
        SELECT
            si.id,
            si.shopping_list_id,
            si.ingredient_id,
            si.display_name,
            i.name_en AS ing_name_en,
            i.name_nl AS ing_name_nl,
            i.name_fr AS ing_name_fr,
            si.category_code,
            ic.name_en AS cat_name_en,
            ic.name_nl AS cat_name_nl,
            ic.name_fr AS cat_name_fr,
            si.quantity,
            si.unit_code,
            u.symbol AS unit_symbol,
            si.source,
            si.source_ref_id,
            si.is_checked,
            si.note,
            si.version,
            si.created_at,
            si.updated_at
        FROM shopping_list_items si
        JOIN shopping_categories ic ON ic.code = si.category_code
        LEFT JOIN ingredients i ON i.id = si.ingredient_id
        LEFT JOIN units u ON u.code = si.unit_code
        WHERE si.household_id = $1
          AND si.id = $2
          AND si.deleted_at IS NULL
        "#,
    )
    .bind(household_id)
    .bind(item_id)
    .fetch_optional(pool)
    .await
    .map_err(|e| database_error("load shopping item", e))?
    .ok_or_else(|| AppError::not_found("Shopping item was not found."))?;

    Ok(map_item_row(row, locale))
}

fn capitalize_first(value: &str) -> String {
    let mut chars = value.chars();
    match chars.next() {
        None => String::new(),
        Some(first) => first.to_uppercase().collect::<String>() + chars.as_str(),
    }
}

pub async fn suggest_items(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    locale: Locale,
    raw_query: Option<&str>,
) -> Result<Vec<ShoppingSuggestionDto>, AppError> {
    require_membership(pool, household_id, user_id).await?;

    let q = raw_query.map(normalize_term).unwrap_or_default();
    if q.is_empty() {
        return Ok(Vec::new());
    }
    let contains = format!("%{q}%");
    let prefix = format!("{q}%");

    let mut results = Vec::new();
    let mut seen: HashSet<String> = HashSet::new();

    // 1. Household learned defaults.
    #[derive(sqlx::FromRow)]
    struct DefaultRow {
        normalized_name: String,
        category_code: String,
        cat_en: String,
        cat_nl: String,
        cat_fr: String,
    }
    let defaults = sqlx::query_as::<_, DefaultRow>(
        r#"
        SELECT
            d.normalized_name,
            sc.code AS category_code,
            sc.name_en AS cat_en,
            sc.name_nl AS cat_nl,
            sc.name_fr AS cat_fr
        FROM household_shopping_item_defaults d
        JOIN shopping_categories sc ON sc.code = d.shopping_category_code
        WHERE d.household_id = $1 AND d.normalized_name LIKE $2
        ORDER BY (d.normalized_name LIKE $3) DESC, d.updated_at DESC
        LIMIT 8
        "#,
    )
    .bind(household_id)
    .bind(&contains)
    .bind(&prefix)
    .fetch_all(pool)
    .await
    .map_err(|e| database_error("suggest household shopping defaults", e))?;

    for row in defaults {
        if seen.insert(row.normalized_name.clone()) {
            results.push(ShoppingSuggestionDto {
                display_name: capitalize_first(&row.normalized_name),
                ingredient_id: None,
                category_code: row.category_code,
                category_name: locale
                    .pick(&row.cat_en, Some(&row.cat_nl), Some(&row.cat_fr))
                    .to_string(),
                default_unit_code: None,
            });
        }
    }

    // 2. Global + household local ingredients (search across EN/NL/FR, return localized name).
    #[derive(sqlx::FromRow)]
    struct IngSuggestRow {
        id: Uuid,
        name_en: String,
        name_nl: Option<String>,
        name_fr: Option<String>,
        default_unit_code: String,
        category_code: String,
        cat_en: String,
        cat_nl: String,
        cat_fr: String,
    }
    let ingredients = sqlx::query_as::<_, IngSuggestRow>(
        r#"
        SELECT
            i.id,
            i.name_en,
            i.name_nl,
            i.name_fr,
            i.default_unit_code,
            sc.code AS category_code,
            sc.name_en AS cat_en,
            sc.name_nl AS cat_nl,
            sc.name_fr AS cat_fr
        FROM ingredients i
        JOIN ingredient_categories ic ON ic.code = i.category_code
        JOIN shopping_categories sc ON sc.code = ic.shopping_category_code
        WHERE (i.household_id IS NULL OR i.household_id = $1)
          AND i.archived_at IS NULL
          AND (
              lower(i.name_en) LIKE $2
              OR lower(COALESCE(i.name_nl, '')) LIKE $2
              OR lower(COALESCE(i.name_fr, '')) LIKE $2
          )
        ORDER BY
            (lower(i.name_en) LIKE $3
             OR lower(COALESCE(i.name_nl, '')) LIKE $3
             OR lower(COALESCE(i.name_fr, '')) LIKE $3) DESC,
            (i.household_id IS NOT NULL) DESC,
            i.name_en ASC
        LIMIT 10
        "#,
    )
    .bind(household_id)
    .bind(&contains)
    .bind(&prefix)
    .fetch_all(pool)
    .await
    .map_err(|e| database_error("suggest ingredients for shopping", e))?;

    for row in ingredients {
        let display_name = locale
            .pick(&row.name_en, row.name_nl.as_deref(), row.name_fr.as_deref())
            .to_string();
        if seen.insert(display_name.to_lowercase()) {
            results.push(ShoppingSuggestionDto {
                display_name,
                ingredient_id: Some(row.id),
                category_code: row.category_code,
                category_name: locale
                    .pick(&row.cat_en, Some(&row.cat_nl), Some(&row.cat_fr))
                    .to_string(),
                default_unit_code: Some(row.default_unit_code),
            });
        }
    }

    // 3. Global curated shopping hints (non-food & everyday supermarket terms).
    #[derive(sqlx::FromRow)]
    struct HintRow {
        normalized_term: String,
        category_code: String,
        cat_en: String,
        cat_nl: String,
        cat_fr: String,
    }
    let hints = sqlx::query_as::<_, HintRow>(
        r#"
        SELECT
            h.normalized_term,
            sc.code AS category_code,
            sc.name_en AS cat_en,
            sc.name_nl AS cat_nl,
            sc.name_fr AS cat_fr
        FROM shopping_item_hints h
        JOIN shopping_categories sc ON sc.code = h.shopping_category_code
        WHERE h.normalized_term LIKE $1
        ORDER BY (h.normalized_term LIKE $2) DESC, h.normalized_term ASC
        LIMIT 10
        "#,
    )
    .bind(&contains)
    .bind(&prefix)
    .fetch_all(pool)
    .await
    .map_err(|e| database_error("suggest shopping hints", e))?;

    for row in hints {
        if seen.insert(row.normalized_term.clone()) {
            results.push(ShoppingSuggestionDto {
                display_name: capitalize_first(&row.normalized_term),
                ingredient_id: None,
                category_code: row.category_code,
                category_name: locale
                    .pick(&row.cat_en, Some(&row.cat_nl), Some(&row.cat_fr))
                    .to_string(),
                default_unit_code: None,
            });
        }
    }

    results.truncate(15);
    Ok(results)
}

pub async fn get_active_list(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    locale: Locale,
) -> Result<ShoppingListResponse, AppError> {
    require_membership(pool, household_id, user_id).await?;

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin get active shopping list", e))?;
    let list = ensure_active_list(&mut tx, household_id, user_id).await?;
    tx.commit()
        .await
        .map_err(|e| database_error("commit get active shopping list", e))?;

    let items = load_list_items(pool, household_id, list.id, locale).await?;

    Ok(ShoppingListResponse {
        id: list.id,
        status: list.status,
        items,
        created_at: list.created_at,
        updated_at: list.updated_at,
    })
}

fn normalize_term(raw: &str) -> String {
    raw.split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
        .to_lowercase()
}

fn candidate_terms(normalized: &str) -> Vec<String> {
    let mut terms = vec![normalized.to_string()];
    if normalized.len() > 3 && normalized.ends_with('s') {
        terms.push(normalized[..normalized.len() - 1].to_string());
    }
    if normalized.len() > 4 && normalized.ends_with("en") {
        terms.push(normalized[..normalized.len() - 2].to_string());
    }
    terms
}

async fn save_household_category_default(
    tx: &mut Transaction<'_, Postgres>,
    household_id: Uuid,
    display_name: &str,
    category_code: &str,
) -> Result<(), AppError> {
    let normalized = normalize_term(display_name);
    if normalized.is_empty() {
        return Ok(());
    }
    sqlx::query(
        r#"
        INSERT INTO household_shopping_item_defaults (
            household_id,
            normalized_name,
            shopping_category_code
        )
        VALUES ($1, $2, $3)
        ON CONFLICT (household_id, normalized_name)
        DO UPDATE SET
            shopping_category_code = EXCLUDED.shopping_category_code,
            updated_at = now()
        "#,
    )
    .bind(household_id)
    .bind(&normalized)
    .bind(category_code)
    .execute(&mut **tx)
    .await
    .map_err(|e| database_error("save household shopping category default", e))?;
    Ok(())
}

async fn resolve_manual_category(
    tx: &mut Transaction<'_, Postgres>,
    household_id: Uuid,
    display_name: &str,
) -> Result<String, AppError> {
    let normalized = normalize_term(display_name);
    if normalized.is_empty() {
        return Ok("other".to_string());
    }
    let candidates = candidate_terms(&normalized);

    // Layer 1: Household learned memory (exact match first).
    if let Some(code) = sqlx::query_scalar::<_, String>(
        r#"
        SELECT shopping_category_code
        FROM household_shopping_item_defaults
        WHERE household_id = $1 AND normalized_name = ANY($2)
        LIMIT 1
        "#,
    )
    .bind(household_id)
    .bind(&candidates)
    .fetch_optional(&mut **tx)
    .await
    .map_err(|e| database_error("lookup household shopping default", e))?
    {
        return Ok(code);
    }

    // Layer 2: Global curated shopping hints (EN/NL/FR, food + non-food).
    if let Some(code) = sqlx::query_scalar::<_, String>(
        r#"
        SELECT shopping_category_code
        FROM shopping_item_hints
        WHERE normalized_term = ANY($1)
        LIMIT 1
        "#,
    )
    .bind(&candidates)
    .fetch_optional(&mut **tx)
    .await
    .map_err(|e| database_error("lookup global shopping hint", e))?
    {
        return Ok(code);
    }

    // Layer 3: Soft match against ingredient catalog (EN/NL/FR) -> mapped aisle.
    if let Some(code) = sqlx::query_scalar::<_, String>(
        r#"
        SELECT ic.shopping_category_code
        FROM ingredients i
        JOIN ingredient_categories ic ON ic.code = i.category_code
        WHERE (i.household_id IS NULL OR i.household_id = $1)
          AND i.archived_at IS NULL
          AND (
              lower(i.name_en) = ANY($2)
              OR lower(COALESCE(i.name_nl, '')) = ANY($2)
              OR lower(COALESCE(i.name_fr, '')) = ANY($2)
          )
        ORDER BY (i.household_id IS NOT NULL) DESC
        LIMIT 1
        "#,
    )
    .bind(household_id)
    .bind(&candidates)
    .fetch_optional(&mut **tx)
    .await
    .map_err(|e| database_error("lookup ingredient category hint", e))?
    {
        return Ok(code);
    }

    Ok("other".to_string())
}

pub async fn create_item(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    locale: Locale,
    input: CreateShoppingItemRequest,
) -> Result<ShoppingItemResponse, AppError> {
    let role = require_membership(pool, household_id, user_id).await?;
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "insufficient_role",
            "Restricted members cannot add shopping list items.",
        ));
    }

    if let Some(qty) = input.quantity
        && qty <= Decimal::ZERO
    {
        return Err(AppError::unprocessable(
            "invalid_quantity",
            "Quantity must be greater than zero.",
        ));
    }

    let note = input.note.trim().to_string();
    if note.chars().count() > 250 {
        return Err(AppError::unprocessable(
            "invalid_note",
            "Note must be at most 250 characters.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin create shopping item", e))?;

    let list = ensure_active_list(&mut tx, household_id, user_id).await?;

    let (ingredient_id, display_name, default_category) = if let Some(ing_id) = input.ingredient_id
    {
        let ing = sqlx::query_as::<_, (String, String)>(
            r#"
            SELECT i.name_en, ic.shopping_category_code
            FROM ingredients i
            JOIN ingredient_categories ic ON ic.code = i.category_code
            WHERE i.id = $1 AND (i.household_id IS NULL OR i.household_id = $2)
            "#,
        )
        .bind(ing_id)
        .bind(household_id)
        .fetch_optional(&mut *tx)
        .await
        .map_err(|e| database_error("lookup shopping ingredient", e))?
        .ok_or_else(|| {
            AppError::unprocessable(
                "invalid_ingredient",
                "Ingredient is not available in this household.",
            )
        })?;
        (Some(ing_id), ing.0, ing.1)
    } else {
        let name = input
            .display_name
            .as_deref()
            .map(str::trim)
            .filter(|v| !v.is_empty())
            .ok_or_else(|| {
                AppError::unprocessable(
                    "invalid_display_name",
                    "Provide an ingredient or item name.",
                )
            })?;
        if name.chars().count() > 160 {
            return Err(AppError::unprocessable(
                "invalid_display_name",
                "Item name must be at most 160 characters.",
            ));
        }
        let resolved = if input
            .category_code
            .as_deref()
            .map(str::trim)
            .filter(|v| !v.is_empty())
            .is_some()
        {
            "other".to_string()
        } else {
            resolve_manual_category(&mut tx, household_id, name).await?
        };
        (None, name.to_string(), resolved)
    };

    let explicit_category = input
        .category_code
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty());

    let category_code = explicit_category.unwrap_or(&default_category).to_string();

    let cat_exists = sqlx::query_scalar::<_, bool>(
        "SELECT EXISTS(SELECT 1 FROM shopping_categories WHERE code = $1)",
    )
    .bind(&category_code)
    .fetch_one(&mut *tx)
    .await
    .map_err(|e| database_error("validate shopping category", e))?;
    if !cat_exists {
        return Err(AppError::unprocessable(
            "invalid_category",
            "Unknown shopping category code.",
        ));
    }

    if explicit_category.is_some() && ingredient_id.is_none() {
        save_household_category_default(&mut tx, household_id, &display_name, &category_code)
            .await?;
    }

    let unit_code = match input
        .unit_code
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty())
    {
        Some(code) => {
            let exists =
                sqlx::query_scalar::<_, bool>("SELECT EXISTS(SELECT 1 FROM units WHERE code = $1)")
                    .bind(code)
                    .fetch_one(&mut *tx)
                    .await
                    .map_err(|e| database_error("validate shopping unit", e))?;
            if !exists {
                return Err(AppError::unprocessable(
                    "invalid_unit",
                    "Unknown unit code.",
                ));
            }
            Some(code.to_string())
        }
        None => None,
    };

    let item_id = sqlx::query_scalar::<_, Uuid>(
        r#"
        INSERT INTO shopping_list_items (
            household_id,
            shopping_list_id,
            ingredient_id,
            display_name,
            category_code,
            quantity,
            unit_code,
            source,
            note
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, 'manual', $8)
        RETURNING id
        "#,
    )
    .bind(household_id)
    .bind(list.id)
    .bind(ingredient_id)
    .bind(&display_name)
    .bind(&category_code)
    .bind(input.quantity)
    .bind(&unit_code)
    .bind(&note)
    .fetch_one(&mut *tx)
    .await
    .map_err(|e| database_error("insert shopping item", e))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "shopping_list_item",
        Some(item_id),
        "created",
        json!({ "display_name": display_name, "source": "manual" }),
    )
    .await
    .map_err(|e| database_error("audit shopping item created", e))?;

    tx.commit()
        .await
        .map_err(|e| database_error("commit create shopping item", e))?;

    load_single_item(pool, household_id, item_id, locale).await
}

pub async fn update_item(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    item_id: Uuid,
    locale: Locale,
    input: UpdateShoppingItemRequest,
) -> Result<ShoppingItemResponse, AppError> {
    let role = require_membership(pool, household_id, user_id).await?;

    let edits_content = input.display_name.is_some()
        || input.category_code.is_some()
        || input.quantity.is_some()
        || input.unit_code.is_some()
        || input.note.is_some();

    // D-003: Restricted members may check/uncheck shopping items, but cannot edit content.
    if role == Role::Restricted && edits_content {
        return Err(AppError::forbidden(
            "insufficient_role",
            "Restricted members can only check or uncheck shopping items.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin update shopping item", e))?;

    #[derive(sqlx::FromRow)]
    struct ExistingItem {
        display_name: String,
        category_code: String,
        quantity: Option<Decimal>,
        unit_code: Option<String>,
        is_checked: bool,
        note: String,
    }

    let existing = sqlx::query_as::<_, ExistingItem>(
        r#"
        SELECT display_name, category_code, quantity, unit_code, is_checked, note
        FROM shopping_list_items
        WHERE household_id = $1 AND id = $2 AND deleted_at IS NULL
        FOR UPDATE
        "#,
    )
    .bind(household_id)
    .bind(item_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|e| database_error("lock shopping item", e))?
    .ok_or_else(|| AppError::not_found("Shopping item was not found."))?;

    let new_name = match input.display_name {
        Some(raw) => {
            let trimmed = raw.trim();
            if trimmed.is_empty() || trimmed.chars().count() > 160 {
                return Err(AppError::unprocessable(
                    "invalid_display_name",
                    "Item name must be between 1 and 160 characters.",
                ));
            }
            trimmed.to_string()
        }
        None => existing.display_name,
    };

    let category_changed = input.category_code.is_some();
    let new_category = match input.category_code {
        Some(raw) => {
            let trimmed = raw.trim();
            let exists = sqlx::query_scalar::<_, bool>(
                "SELECT EXISTS(SELECT 1 FROM shopping_categories WHERE code = $1)",
            )
            .bind(trimmed)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| database_error("validate shopping category", e))?;
            if !exists {
                return Err(AppError::unprocessable(
                    "invalid_category",
                    "Unknown shopping category code.",
                ));
            }
            trimmed.to_string()
        }
        None => existing.category_code,
    };

    if category_changed {
        save_household_category_default(&mut tx, household_id, &new_name, &new_category).await?;
    }

    let new_quantity = match input.quantity {
        Some(Some(qty)) => {
            if qty <= Decimal::ZERO {
                return Err(AppError::unprocessable(
                    "invalid_quantity",
                    "Quantity must be greater than zero.",
                ));
            }
            Some(qty)
        }
        Some(None) => None,
        None => existing.quantity,
    };

    let new_unit = match input.unit_code {
        Some(Some(raw)) => {
            let trimmed = raw.trim();
            if trimmed.is_empty() {
                None
            } else {
                let exists = sqlx::query_scalar::<_, bool>(
                    "SELECT EXISTS(SELECT 1 FROM units WHERE code = $1)",
                )
                .bind(trimmed)
                .fetch_one(&mut *tx)
                .await
                .map_err(|e| database_error("validate shopping unit", e))?;
                if !exists {
                    return Err(AppError::unprocessable(
                        "invalid_unit",
                        "Unknown unit code.",
                    ));
                }
                Some(trimmed.to_string())
            }
        }
        Some(None) => None,
        None => existing.unit_code,
    };

    let new_note = match input.note {
        Some(raw) => {
            let trimmed = raw.trim().to_string();
            if trimmed.chars().count() > 250 {
                return Err(AppError::unprocessable(
                    "invalid_note",
                    "Note must be at most 250 characters.",
                ));
            }
            trimmed
        }
        None => existing.note,
    };

    let new_checked = input.is_checked.unwrap_or(existing.is_checked);
    let checked_by = if new_checked { Some(user_id) } else { None };
    let checked_at = if new_checked { Some(Utc::now()) } else { None };

    sqlx::query(
        r#"
        UPDATE shopping_list_items
        SET display_name = $1,
            category_code = $2,
            quantity = $3,
            unit_code = $4,
            is_checked = $5,
            checked_by_user_id = $6,
            checked_at = $7,
            note = $8,
            version = version + 1,
            updated_at = now()
        WHERE household_id = $9 AND id = $10
        "#,
    )
    .bind(&new_name)
    .bind(&new_category)
    .bind(new_quantity)
    .bind(&new_unit)
    .bind(new_checked)
    .bind(checked_by)
    .bind(checked_at)
    .bind(&new_note)
    .bind(household_id)
    .bind(item_id)
    .execute(&mut *tx)
    .await
    .map_err(|e| database_error("update shopping item", e))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "shopping_list_item",
        Some(item_id),
        "updated",
        json!({ "is_checked": new_checked }),
    )
    .await
    .map_err(|e| database_error("audit shopping item updated", e))?;

    tx.commit()
        .await
        .map_err(|e| database_error("commit update shopping item", e))?;

    load_single_item(pool, household_id, item_id, locale).await
}

pub async fn delete_item(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    item_id: Uuid,
) -> Result<(), AppError> {
    let role = require_membership(pool, household_id, user_id).await?;
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "insufficient_role",
            "Restricted members cannot delete shopping list items.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin delete shopping item", e))?;

    let rows = sqlx::query(
        r#"
        UPDATE shopping_list_items
        SET deleted_at = now(),
            version = version + 1,
            updated_at = now()
        WHERE household_id = $1 AND id = $2 AND deleted_at IS NULL
        "#,
    )
    .bind(household_id)
    .bind(item_id)
    .execute(&mut *tx)
    .await
    .map_err(|e| database_error("soft delete shopping item", e))?
    .rows_affected();

    if rows == 0 {
        return Err(AppError::not_found("Shopping item was not found."));
    }

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "shopping_list_item",
        Some(item_id),
        "deleted",
        json!({}),
    )
    .await
    .map_err(|e| database_error("audit shopping item deleted", e))?;

    tx.commit()
        .await
        .map_err(|e| database_error("commit delete shopping item", e))?;

    Ok(())
}

#[derive(Debug, sqlx::FromRow)]
struct SourceIngredientRow {
    ingredient_id: Uuid,
    name_en: String,
    name_nl: Option<String>,
    name_fr: Option<String>,
    category_code: String,
    cat_name_en: String,
    cat_name_nl: String,
    cat_name_fr: String,
    quantity: Decimal,
    unit_code: String,
    unit_symbol: String,
    unit_dimension: String,
    unit_base_factor: Decimal,
    recipe_servings: i32,
    target_servings: i32,
}

struct AggregatedLine {
    ingredient_id: Uuid,
    name_en: String,
    display_name: String,
    category_code: String,
    category_name: String,
    dimension: String,
    unit_code: String,
    unit_symbol: String,
    base_total: Decimal,
    source_key: String,
}

fn normalize_display_amount(line: &AggregatedLine) -> (Decimal, String, String) {
    let thousand = Decimal::from(1000);
    match line.dimension.as_str() {
        "mass" => {
            if line.base_total >= thousand {
                (
                    (line.base_total / thousand).round_dp(3).normalize(),
                    "kg".to_string(),
                    "kg".to_string(),
                )
            } else {
                (
                    line.base_total.round_dp(3).normalize(),
                    "g".to_string(),
                    "g".to_string(),
                )
            }
        }
        "volume" => {
            if line.base_total >= thousand {
                (
                    (line.base_total / thousand).round_dp(3).normalize(),
                    "l".to_string(),
                    "L".to_string(),
                )
            } else {
                (
                    line.base_total.round_dp(3).normalize(),
                    "ml".to_string(),
                    "ml".to_string(),
                )
            }
        }
        _ => (
            line.base_total.round_dp(3).normalize(),
            line.unit_code.clone(),
            line.unit_symbol.clone(),
        ),
    }
}

pub async fn generate(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    locale: Locale,
    input: GenerateShoppingListRequest,
) -> Result<GenerateShoppingListResponse, AppError> {
    let role = require_membership(pool, household_id, user_id).await?;
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "insufficient_role",
            "Restricted members cannot generate shopping list items.",
        ));
    }

    let (source, source_ref_id, rows): (&str, Option<Uuid>, Vec<SourceIngredientRow>) =
        if let Some(recipe_id) = input.recipe_id {
            let target_servings = input.servings.unwrap_or(0);
            if input.servings.is_some() && !(1..=100).contains(&target_servings) {
                return Err(AppError::unprocessable(
                    "invalid_servings",
                    "Servings must be between 1 and 100.",
                ));
            }
            let exists = sqlx::query_scalar::<_, bool>(
                "SELECT EXISTS(SELECT 1 FROM recipes WHERE id = $1 AND household_id = $2 AND archived_at IS NULL)",
            )
            .bind(recipe_id)
            .bind(household_id)
            .fetch_one(pool)
            .await
            .map_err(|e| database_error("check recipe for shopping generate", e))?;
            if !exists {
                return Err(AppError::not_found(
                    "Recipe was not found in this household.",
                ));
            }

            let rows = sqlx::query_as::<_, SourceIngredientRow>(
                r#"
                SELECT
                    rvi.ingredient_id,
                    i.name_en,
                    i.name_nl,
                    i.name_fr,
                    sc.code AS category_code,
                    sc.name_en AS cat_name_en,
                    sc.name_nl AS cat_name_nl,
                    sc.name_fr AS cat_name_fr,
                    rvi.quantity,
                    rvi.unit_code,
                    u.symbol AS unit_symbol,
                    u.dimension AS unit_dimension,
                    u.base_factor AS unit_base_factor,
                    rv.servings AS recipe_servings,
                    CASE WHEN $3 > 0 THEN $3 ELSE rv.servings END AS target_servings
                FROM recipes r
                JOIN recipe_versions rv ON rv.id = r.current_version_id
                JOIN recipe_version_ingredients rvi ON rvi.recipe_version_id = rv.id
                JOIN ingredients i ON i.id = rvi.ingredient_id
                JOIN ingredient_categories ic ON ic.code = i.category_code
                JOIN shopping_categories sc ON sc.code = ic.shopping_category_code
                JOIN units u ON u.code = rvi.unit_code
                WHERE r.id = $1 AND r.household_id = $2
                ORDER BY sc.sort_order ASC, i.name_en ASC
                "#,
            )
            .bind(recipe_id)
            .bind(household_id)
            .bind(target_servings)
            .fetch_all(pool)
            .await
            .map_err(|e| database_error("load recipe ingredients for shopping", e))?;

            ("recipe", Some(recipe_id), rows)
        } else {
            let from = input.from.ok_or_else(|| {
                AppError::unprocessable(
                    "invalid_range",
                    "Provide either recipe_id or both from and to dates.",
                )
            })?;
            let to = input.to.ok_or_else(|| {
                AppError::unprocessable(
                    "invalid_range",
                    "Provide either recipe_id or both from and to dates.",
                )
            })?;
            if to < from || (to - from).num_days() > 62 {
                return Err(AppError::unprocessable(
                    "invalid_range",
                    "Date range must be between 0 and 62 days.",
                ));
            }

            let rows = sqlx::query_as::<_, SourceIngredientRow>(
                r#"
                SELECT
                    rvi.ingredient_id,
                    i.name_en,
                    i.name_nl,
                    i.name_fr,
                    sc.code AS category_code,
                    sc.name_en AS cat_name_en,
                    sc.name_nl AS cat_name_nl,
                    sc.name_fr AS cat_name_fr,
                    rvi.quantity,
                    rvi.unit_code,
                    u.symbol AS unit_symbol,
                    u.dimension AS unit_dimension,
                    u.base_factor AS unit_base_factor,
                    rv.servings AS recipe_servings,
                    pm.servings AS target_servings
                FROM planned_meals pm
                JOIN recipe_versions rv ON rv.id = pm.recipe_version_id
                JOIN recipe_version_ingredients rvi ON rvi.recipe_version_id = rv.id
                JOIN ingredients i ON i.id = rvi.ingredient_id
                JOIN ingredient_categories ic ON ic.code = i.category_code
                JOIN shopping_categories sc ON sc.code = ic.shopping_category_code
                JOIN units u ON u.code = rvi.unit_code
                WHERE pm.household_id = $1
                  AND pm.meal_date BETWEEN $2 AND $3
                  AND pm.status IN ('planned', 'cooking')
                ORDER BY sc.sort_order ASC, i.name_en ASC
                "#,
            )
            .bind(household_id)
            .bind(from)
            .bind(to)
            .fetch_all(pool)
            .await
            .map_err(|e| database_error("load meal plan ingredients for shopping", e))?;

            ("meal_plan", None, rows)
        };

    // Aggregate by (ingredient_id, compatible dimension or count unit_code) per D-010.
    let mut aggregated: BTreeMap<(Uuid, String), AggregatedLine> = BTreeMap::new();
    for row in rows {
        let scale = Decimal::from(row.target_servings) / Decimal::from(row.recipe_servings.max(1));
        let scaled = row.quantity * scale;
        let bucket = if matches!(row.unit_dimension.as_str(), "mass" | "volume") {
            row.unit_dimension.clone()
        } else {
            format!("{}:{}", row.unit_dimension, row.unit_code)
        };
        let add_base = if matches!(row.unit_dimension.as_str(), "mass" | "volume") {
            scaled * row.unit_base_factor
        } else {
            scaled
        };

        let source_key = match source_ref_id {
            Some(rid) => format!("{source}:{rid}:{}:{bucket}", row.ingredient_id),
            None => format!("{source}:{}:{bucket}", row.ingredient_id),
        };

        aggregated
            .entry((row.ingredient_id, bucket))
            .and_modify(|existing| {
                existing.base_total += add_base;
            })
            .or_insert_with(|| AggregatedLine {
                ingredient_id: row.ingredient_id,
                display_name: locale
                    .pick(&row.name_en, row.name_nl.as_deref(), row.name_fr.as_deref())
                    .to_string(),
                name_en: row.name_en,
                category_code: row.category_code,
                category_name: locale
                    .pick(
                        &row.cat_name_en,
                        Some(&row.cat_name_nl),
                        Some(&row.cat_name_fr),
                    )
                    .to_string(),
                dimension: row.unit_dimension,
                unit_code: row.unit_code,
                unit_symbol: row.unit_symbol,
                base_total: add_base,
                source_key,
            });
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin shopping generate", e))?;
    let list = ensure_active_list(&mut tx, household_id, user_id).await?;

    let existing_keys: HashSet<String> = sqlx::query_scalar::<_, String>(
        r#"
        SELECT source_key
        FROM shopping_list_items
        WHERE shopping_list_id = $1 AND source_key IS NOT NULL AND deleted_at IS NULL
        "#,
    )
    .bind(list.id)
    .fetch_all(&mut *tx)
    .await
    .map_err(|e| database_error("load existing shopping source keys", e))?
    .into_iter()
    .collect();

    let mut previews = Vec::with_capacity(aggregated.len());
    for line in aggregated.values() {
        let (qty, unit_code, unit_symbol) = normalize_display_amount(line);
        let action = if existing_keys.contains(&line.source_key) {
            "update"
        } else {
            "add"
        };

        if !input.preview {
            // SHOP-4 & SHOP-5: Idempotent upsert by (shopping_list_id, source_key), preserving note.
            sqlx::query(
                r#"
                INSERT INTO shopping_list_items (
                    household_id,
                    shopping_list_id,
                    ingredient_id,
                    display_name,
                    category_code,
                    quantity,
                    unit_code,
                    source,
                    source_ref_id,
                    source_key
                )
                VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
                ON CONFLICT (shopping_list_id, source_key)
                    WHERE source_key IS NOT NULL AND deleted_at IS NULL
                DO UPDATE SET
                    quantity = EXCLUDED.quantity,
                    unit_code = EXCLUDED.unit_code,
                    version = shopping_list_items.version + 1,
                    updated_at = now()
                "#,
            )
            .bind(household_id)
            .bind(list.id)
            .bind(line.ingredient_id)
            .bind(&line.name_en)
            .bind(&line.category_code)
            .bind(qty)
            .bind(&unit_code)
            .bind(source)
            .bind(source_ref_id)
            .bind(&line.source_key)
            .execute(&mut *tx)
            .await
            .map_err(|e| database_error("upsert generated shopping item", e))?;
        }

        previews.push(GeneratedItemPreview {
            ingredient_id: line.ingredient_id,
            display_name: line.display_name.clone(),
            category_code: line.category_code.clone(),
            category_name: line.category_name.clone(),
            quantity: qty,
            unit_code,
            unit_symbol,
            action: action.to_string(),
        });
    }

    if !input.preview {
        audit::record(
            &mut *tx,
            household_id,
            user_id,
            "shopping_list",
            Some(list.id),
            "generated",
            json!({
                "source": source,
                "source_ref_id": source_ref_id,
                "item_count": previews.len(),
            }),
        )
        .await
        .map_err(|e| database_error("audit shopping list generated", e))?;
    }

    tx.commit()
        .await
        .map_err(|e| database_error("commit shopping generate", e))?;

    let updated_list = if input.preview {
        None
    } else {
        let items = load_list_items(pool, household_id, list.id, locale).await?;
        Some(ShoppingListResponse {
            id: list.id,
            status: list.status,
            items,
            created_at: list.created_at,
            updated_at: list.updated_at,
        })
    };

    Ok(GenerateShoppingListResponse {
        preview: input.preview,
        items: previews,
        list: updated_list,
    })
}

pub async fn complete_list(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    locale: Locale,
) -> Result<ShoppingListResponse, AppError> {
    let role = require_membership(pool, household_id, user_id).await?;
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "insufficient_role",
            "Restricted members cannot complete the shopping list.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin complete shopping list", e))?;

    let active = ensure_active_list(&mut tx, household_id, user_id).await?;

    sqlx::query(
        r#"
        UPDATE shopping_lists
        SET status = 'completed',
            completed_by_user_id = $1,
            completed_at = now(),
            updated_at = now()
        WHERE household_id = $2 AND id = $3 AND status = 'active'
        "#,
    )
    .bind(user_id)
    .bind(household_id)
    .bind(active.id)
    .execute(&mut *tx)
    .await
    .map_err(|e| database_error("complete shopping list", e))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "shopping_list",
        Some(active.id),
        "completed",
        json!({}),
    )
    .await
    .map_err(|e| database_error("audit shopping list completed", e))?;

    let next_list = ensure_active_list(&mut tx, household_id, user_id).await?;

    tx.commit()
        .await
        .map_err(|e| database_error("commit complete shopping list", e))?;

    let items = load_list_items(pool, household_id, next_list.id, locale).await?;
    Ok(ShoppingListResponse {
        id: next_list.id,
        status: next_list.status,
        items,
        created_at: next_list.created_at,
        updated_at: next_list.updated_at,
    })
}
