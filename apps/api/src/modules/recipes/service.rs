use std::collections::{BTreeSet, HashMap, HashSet};

use chrono::{DateTime, Utc};
use rust_decimal::Decimal;
use serde_json::json;
use sqlx::{PgPool, Postgres, Transaction};
use uuid::Uuid;

use crate::{
    http::{error::AppError, locale::Locale},
    modules::{
        audit,
        catalog::service::{
            load_household_allergens, require_membership, validate_allergen_codes,
            validate_diet_codes,
        },
        database_error,
        households::domain::Role,
        recipes::dto::{
            RecipeDetailResponse, RecipeIngredientDto, RecipeListQuery, RecipeStepDto,
            RecipeSummaryResponse, RecipeVersionSummaryDto, UpsertRecipeRequest,
        },
    },
};

#[derive(Debug, sqlx::FromRow)]
struct RecipeHeaderRow {
    id: Uuid,
    current_version_id: Uuid,
    version_number: i32,
    title: String,
    description: String,
    servings: i32,
    prep_minutes: Option<i32>,
    cook_minutes: Option<i32>,
    cuisine_code: Option<String>,
    meal_family_code: Option<String>,
    notes: String,
    created_at: DateTime<Utc>,
    updated_at: DateTime<Utc>,
}

#[derive(Debug, sqlx::FromRow)]
struct RecipeIngredientRow {
    id: Uuid,
    ingredient_id: Uuid,
    household_id: Option<Uuid>,
    name_en: String,
    name_nl: Option<String>,
    name_fr: Option<String>,
    quantity: Decimal,
    unit_code: String,
    unit_symbol: String,
    preparation_note: String,
}

#[derive(Debug, sqlx::FromRow)]
struct VersionSummaryRow {
    id: Uuid,
    version_number: i32,
    title: String,
    servings: i32,
    created_at: DateTime<Utc>,
}

pub async fn list(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    query: RecipeListQuery,
) -> Result<Vec<RecipeSummaryResponse>, AppError> {
    require_membership(pool, household_id, user_id).await?;

    let search = query
        .q
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty())
        .map(|v| format!("%{}%", v.to_lowercase()));
    let cuisine = query
        .cuisine
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty());
    let meal_family = query
        .meal_family
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty());
    let diet = query
        .diet
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty());

    let headers = sqlx::query_as::<_, RecipeHeaderRow>(
        r#"
        SELECT
            r.id,
            v.id AS current_version_id,
            v.version_number,
            v.title,
            v.description,
            v.servings,
            v.prep_minutes,
            v.cook_minutes,
            v.cuisine_code,
            v.meal_family_code,
            v.notes,
            r.created_at,
            r.updated_at
        FROM recipes r
        JOIN recipe_versions v ON v.id = r.current_version_id
        WHERE r.household_id = $1
          AND r.archived_at IS NULL
          AND ($2::text IS NULL OR lower(v.title) LIKE $2 OR lower(v.description) LIKE $2)
          AND ($3::text IS NULL OR v.cuisine_code = $3)
          AND ($4::text IS NULL OR v.meal_family_code = $4)
          AND (
              $5::text IS NULL
              OR EXISTS (
                  SELECT 1 FROM recipe_version_diets d
                  WHERE d.recipe_version_id = v.id AND d.diet_code = $5
              )
          )
        ORDER BY r.updated_at DESC, r.id
        LIMIT 200
        "#,
    )
    .bind(household_id)
    .bind(search)
    .bind(cuisine)
    .bind(meal_family)
    .bind(diet)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("list recipes", error))?;

    let version_ids: Vec<Uuid> = headers.iter().map(|h| h.current_version_id).collect();
    let household_allergens: HashSet<String> = load_household_allergens(pool, household_id)
        .await?
        .into_iter()
        .collect();

    let (diets_map, tags_map, derived_map, may_contain_map) =
        load_version_metadata_batch(pool, &version_ids).await?;

    let mut items = Vec::with_capacity(headers.len());
    for header in headers {
        let vid = header.current_version_id;
        let derived = derived_map.get(&vid).cloned().unwrap_or_default();
        let may_contain = may_contain_map.get(&vid).cloned().unwrap_or_default();
        let conflicts = compute_conflicts(&household_allergens, &derived, &may_contain);
        let has_conflict = !conflicts.is_empty();

        if query.safe_only && has_conflict {
            continue;
        }

        items.push(RecipeSummaryResponse {
            id: header.id,
            current_version_id: vid,
            version_number: header.version_number,
            title: header.title,
            description: header.description,
            servings: header.servings,
            prep_minutes: header.prep_minutes,
            cook_minutes: header.cook_minutes,
            cuisine_code: header.cuisine_code,
            meal_family_code: header.meal_family_code,
            diets: diets_map.get(&vid).cloned().unwrap_or_default(),
            tags: tags_map.get(&vid).cloned().unwrap_or_default(),
            derived_allergens: derived,
            may_contain_allergens: may_contain,
            conflicting_allergens: conflicts,
            has_allergen_conflict: has_conflict,
            updated_at: header.updated_at,
        });
    }

    Ok(items)
}

pub async fn get(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    recipe_id: Uuid,
    locale: Locale,
) -> Result<RecipeDetailResponse, AppError> {
    require_membership(pool, household_id, user_id).await?;
    load_recipe_detail(pool, household_id, recipe_id, locale).await
}

pub async fn list_versions(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    recipe_id: Uuid,
) -> Result<Vec<RecipeVersionSummaryDto>, AppError> {
    require_membership(pool, household_id, user_id).await?;

    let exists = sqlx::query_scalar::<_, bool>(
        "SELECT EXISTS (SELECT 1 FROM recipes WHERE id = $1 AND household_id = $2)",
    )
    .bind(recipe_id)
    .bind(household_id)
    .fetch_one(pool)
    .await
    .map_err(|error| database_error("check recipe existence", error))?;

    if !exists {
        return Err(AppError::not_found("Recipe not found."));
    }

    let rows = sqlx::query_as::<_, VersionSummaryRow>(
        r#"
        SELECT id, version_number, title, servings, created_at
        FROM recipe_versions
        WHERE recipe_id = $1 AND household_id = $2
        ORDER BY version_number DESC
        "#,
    )
    .bind(recipe_id)
    .bind(household_id)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("list recipe versions", error))?;

    Ok(rows
        .into_iter()
        .map(|row| RecipeVersionSummaryDto {
            id: row.id,
            version_number: row.version_number,
            title: row.title,
            servings: row.servings,
            created_at: row.created_at,
        })
        .collect())
}

pub async fn create(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    locale: Locale,
    input: UpsertRecipeRequest,
) -> Result<RecipeDetailResponse, AppError> {
    let validated = validate_upsert_input(input)?;

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin recipe creation transaction", error))?;

    let role = require_membership(&mut *tx, household_id, user_id).await?;
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "restricted_member",
            "Restricted members cannot create recipes.",
        ));
    }

    let recipe_id = sqlx::query_scalar::<_, Uuid>(
        r#"
        INSERT INTO recipes (household_id, created_by_user_id)
        VALUES ($1, $2)
        RETURNING id
        "#,
    )
    .bind(household_id)
    .bind(user_id)
    .fetch_one(&mut *tx)
    .await
    .map_err(|error| database_error("insert recipe", error))?;

    let version_id =
        insert_recipe_version(&mut tx, household_id, recipe_id, user_id, 1, &validated).await?;

    sqlx::query(
        r#"
        UPDATE recipes
        SET current_version_id = $1, updated_at = now()
        WHERE id = $2 AND household_id = $3
        "#,
    )
    .bind(version_id)
    .bind(recipe_id)
    .bind(household_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("set current recipe version", error))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "recipe",
        Some(recipe_id),
        "recipe.created",
        json!({ "title": validated.title, "version_number": 1 }),
    )
    .await
    .map_err(|error| database_error("audit recipe creation", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit recipe creation", error))?;

    load_recipe_detail(pool, household_id, recipe_id, locale).await
}

pub async fn update(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    recipe_id: Uuid,
    locale: Locale,
    input: UpsertRecipeRequest,
) -> Result<RecipeDetailResponse, AppError> {
    let validated = validate_upsert_input(input)?;

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin recipe update transaction", error))?;

    let role = require_membership(&mut *tx, household_id, user_id).await?;
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "restricted_member",
            "Restricted members cannot edit recipes.",
        ));
    }

    let current_version_number = sqlx::query_scalar::<_, i32>(
        r#"
        SELECT COALESCE(MAX(v.version_number), 0)
        FROM recipes r
        LEFT JOIN recipe_versions v ON v.recipe_id = r.id
        WHERE r.id = $1
          AND r.household_id = $2
          AND r.archived_at IS NULL
        GROUP BY r.id
        "#,
    )
    .bind(recipe_id)
    .bind(household_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|error| database_error("load current recipe version", error))?
    .ok_or_else(|| AppError::not_found("Recipe not found."))?;

    let next_version = current_version_number + 1;
    let version_id = insert_recipe_version(
        &mut tx,
        household_id,
        recipe_id,
        user_id,
        next_version,
        &validated,
    )
    .await?;

    sqlx::query(
        r#"
        UPDATE recipes
        SET current_version_id = $1, updated_at = now()
        WHERE id = $2 AND household_id = $3
        "#,
    )
    .bind(version_id)
    .bind(recipe_id)
    .bind(household_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("advance recipe version pointer", error))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "recipe",
        Some(recipe_id),
        "recipe.version_created",
        json!({ "title": validated.title, "version_number": next_version }),
    )
    .await
    .map_err(|error| database_error("audit recipe version", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit recipe update", error))?;

    load_recipe_detail(pool, household_id, recipe_id, locale).await
}

pub async fn archive(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    recipe_id: Uuid,
) -> Result<(), AppError> {
    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin recipe archive transaction", error))?;

    let role = require_membership(&mut *tx, household_id, user_id).await?;
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "restricted_member",
            "Restricted members cannot archive recipes.",
        ));
    }

    let affected = sqlx::query(
        r#"
        UPDATE recipes
        SET archived_at = now(), updated_at = now()
        WHERE id = $1 AND household_id = $2 AND archived_at IS NULL
        "#,
    )
    .bind(recipe_id)
    .bind(household_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("archive recipe", error))?
    .rows_affected();

    if affected == 0 {
        return Err(AppError::not_found("Recipe not found."));
    }

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "recipe",
        Some(recipe_id),
        "recipe.archived",
        json!({}),
    )
    .await
    .map_err(|error| database_error("audit recipe archive", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit recipe archive", error))?;

    Ok(())
}

struct ValidatedRecipe {
    title: String,
    description: String,
    servings: i32,
    prep_minutes: Option<i32>,
    cook_minutes: Option<i32>,
    cuisine_code: Option<String>,
    meal_family_code: Option<String>,
    notes: String,
    ingredients: Vec<ValidatedIngredientLine>,
    steps: Vec<String>,
    diets: Vec<String>,
    tags: Vec<String>,
    may_contain_allergens: Vec<String>,
}

struct ValidatedIngredientLine {
    ingredient_id: Uuid,
    quantity: Decimal,
    unit_code: String,
    preparation_note: String,
}

fn validate_upsert_input(input: UpsertRecipeRequest) -> Result<ValidatedRecipe, AppError> {
    let title = input.title.trim();
    if title.is_empty() || title.chars().count() > 160 {
        return Err(AppError::unprocessable(
            "invalid_recipe_title",
            "Recipe title must be between 1 and 160 characters.",
        ));
    }

    if !(1..=100).contains(&input.servings) {
        return Err(AppError::unprocessable(
            "invalid_servings",
            "Servings must be between 1 and 100.",
        ));
    }

    if input.prep_minutes.is_some_and(|m| m < 0) || input.cook_minutes.is_some_and(|m| m < 0) {
        return Err(AppError::unprocessable(
            "invalid_duration",
            "Prep and cook minutes cannot be negative.",
        ));
    }

    if input.ingredients.is_empty() {
        return Err(AppError::unprocessable(
            "ingredients_required",
            "Add at least one ingredient.",
        ));
    }

    let mut ingredients = Vec::with_capacity(input.ingredients.len());
    for line in input.ingredients {
        if line.quantity <= Decimal::ZERO {
            return Err(AppError::unprocessable(
                "invalid_quantity",
                "Ingredient quantities must be greater than zero.",
            ));
        }
        ingredients.push(ValidatedIngredientLine {
            ingredient_id: line.ingredient_id,
            quantity: line.quantity,
            unit_code: line.unit_code.trim().to_owned(),
            preparation_note: line.preparation_note.trim().to_owned(),
        });
    }

    let steps: Vec<String> = input
        .steps
        .into_iter()
        .map(|s| s.trim().to_owned())
        .filter(|s| !s.is_empty())
        .collect();
    if steps.is_empty() {
        return Err(AppError::unprocessable(
            "steps_required",
            "Add at least one preparation step.",
        ));
    }

    let diets: Vec<String> = input
        .diets
        .into_iter()
        .collect::<BTreeSet<_>>()
        .into_iter()
        .collect();

    let mut tags_set = BTreeSet::new();
    for raw in input.tags {
        let tag = raw.trim().to_lowercase();
        if !tag.is_empty() {
            if tag.chars().count() > 40 {
                return Err(AppError::unprocessable(
                    "invalid_tag",
                    "Tags must be at most 40 characters.",
                ));
            }
            tags_set.insert(tag);
        }
    }

    let may_contain_allergens: Vec<String> = input
        .may_contain_allergens
        .into_iter()
        .collect::<BTreeSet<_>>()
        .into_iter()
        .collect();

    Ok(ValidatedRecipe {
        title: title.to_owned(),
        description: input.description.trim().to_owned(),
        servings: input.servings,
        prep_minutes: input.prep_minutes,
        cook_minutes: input.cook_minutes,
        cuisine_code: input
            .cuisine_code
            .map(|c| c.trim().to_owned())
            .filter(|c| !c.is_empty()),
        meal_family_code: input
            .meal_family_code
            .map(|m| m.trim().to_owned())
            .filter(|m| !m.is_empty()),
        notes: input.notes.trim().to_owned(),
        ingredients,
        steps,
        diets,
        tags: tags_set.into_iter().collect(),
        may_contain_allergens,
    })
}

async fn insert_recipe_version(
    tx: &mut Transaction<'_, Postgres>,
    household_id: Uuid,
    recipe_id: Uuid,
    user_id: Uuid,
    version_number: i32,
    input: &ValidatedRecipe,
) -> Result<Uuid, AppError> {
    if let Some(cuisine) = &input.cuisine_code {
        let ok =
            sqlx::query_scalar::<_, bool>("SELECT EXISTS (SELECT 1 FROM cuisines WHERE code = $1)")
                .bind(cuisine)
                .fetch_one(&mut **tx)
                .await
                .map_err(|error| database_error("validate cuisine", error))?;
        if !ok {
            return Err(AppError::unprocessable(
                "invalid_cuisine",
                "Select a valid cuisine.",
            ));
        }
    }

    if let Some(meal_family) = &input.meal_family_code {
        let ok = sqlx::query_scalar::<_, bool>(
            "SELECT EXISTS (SELECT 1 FROM meal_families WHERE code = $1)",
        )
        .bind(meal_family)
        .fetch_one(&mut **tx)
        .await
        .map_err(|error| database_error("validate meal family", error))?;
        if !ok {
            return Err(AppError::unprocessable(
                "invalid_meal_family",
                "Select a valid meal family.",
            ));
        }
    }

    validate_diet_codes(&mut **tx, &input.diets).await?;
    validate_allergen_codes(&mut **tx, &input.may_contain_allergens).await?;

    // Validate all referenced ingredients belong to global or this household (TEN-6)
    // and check unit dimension compatibility (UNIT-2, REC-3).
    let ing_ids: Vec<Uuid> = input.ingredients.iter().map(|i| i.ingredient_id).collect();
    let ing_rows = sqlx::query_as::<_, (Uuid, String)>(
        r#"
        SELECT i.id, u.dimension
        FROM ingredients i
        JOIN units u ON u.code = i.default_unit_code
        WHERE i.id = ANY($1)
          AND (i.household_id IS NULL OR i.household_id = $2)
          AND i.archived_at IS NULL
        "#,
    )
    .bind(&ing_ids)
    .bind(household_id)
    .fetch_all(&mut **tx)
    .await
    .map_err(|error| database_error("load recipe ingredients", error))?;

    let ing_dim_map: HashMap<Uuid, String> = ing_rows.into_iter().collect();

    let unit_codes: Vec<String> = input
        .ingredients
        .iter()
        .map(|i| i.unit_code.clone())
        .collect();
    let unit_rows = sqlx::query_as::<_, (String, String)>(
        "SELECT code, dimension FROM units WHERE code = ANY($1)",
    )
    .bind(&unit_codes)
    .fetch_all(&mut **tx)
    .await
    .map_err(|error| database_error("load recipe units", error))?;
    let unit_dim_map: HashMap<String, String> = unit_rows.into_iter().collect();

    for line in &input.ingredients {
        let Some(expected_dim) = ing_dim_map.get(&line.ingredient_id) else {
            return Err(AppError::unprocessable(
                "invalid_ingredient",
                "One or more ingredients are unavailable in this household.",
            ));
        };
        let Some(actual_dim) = unit_dim_map.get(&line.unit_code) else {
            return Err(AppError::unprocessable(
                "invalid_unit",
                "One or more unit codes are not in the controlled catalog.",
            ));
        };
        if expected_dim != actual_dim {
            return Err(AppError::unprocessable(
                "incompatible_unit_dimension",
                format!(
                    "Unit '{}' ({actual_dim}) is not compatible with ingredient dimension '{expected_dim}'.",
                    line.unit_code
                ),
            ));
        }
    }

    let version_id = sqlx::query_scalar::<_, Uuid>(
        r#"
        INSERT INTO recipe_versions (
            recipe_id,
            household_id,
            version_number,
            title,
            description,
            servings,
            prep_minutes,
            cook_minutes,
            cuisine_code,
            meal_family_code,
            notes,
            created_by_user_id
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
        RETURNING id
        "#,
    )
    .bind(recipe_id)
    .bind(household_id)
    .bind(version_number)
    .bind(&input.title)
    .bind(&input.description)
    .bind(input.servings)
    .bind(input.prep_minutes)
    .bind(input.cook_minutes)
    .bind(&input.cuisine_code)
    .bind(&input.meal_family_code)
    .bind(&input.notes)
    .bind(user_id)
    .fetch_one(&mut **tx)
    .await
    .map_err(|error| database_error("insert recipe version", error))?;

    for (pos, line) in input.ingredients.iter().enumerate() {
        let position = i32::try_from(pos).unwrap_or(i32::MAX);
        sqlx::query(
            r#"
            INSERT INTO recipe_version_ingredients (
                recipe_version_id,
                position,
                ingredient_id,
                quantity,
                unit_code,
                preparation_note
            )
            VALUES ($1, $2, $3, $4, $5, $6)
            "#,
        )
        .bind(version_id)
        .bind(position)
        .bind(line.ingredient_id)
        .bind(line.quantity)
        .bind(&line.unit_code)
        .bind(&line.preparation_note)
        .execute(&mut **tx)
        .await
        .map_err(|error| database_error("insert recipe ingredient", error))?;
    }

    for (idx, instruction) in input.steps.iter().enumerate() {
        let step_number = i32::try_from(idx + 1).unwrap_or(i32::MAX);
        sqlx::query(
            r#"
            INSERT INTO recipe_version_steps (recipe_version_id, step_number, instruction)
            VALUES ($1, $2, $3)
            "#,
        )
        .bind(version_id)
        .bind(step_number)
        .bind(instruction)
        .execute(&mut **tx)
        .await
        .map_err(|error| database_error("insert recipe step", error))?;
    }

    for diet in &input.diets {
        sqlx::query(
            "INSERT INTO recipe_version_diets (recipe_version_id, diet_code) VALUES ($1, $2)",
        )
        .bind(version_id)
        .bind(diet)
        .execute(&mut **tx)
        .await
        .map_err(|error| database_error("insert recipe diet", error))?;
    }

    for tag in &input.tags {
        sqlx::query("INSERT INTO recipe_version_tags (recipe_version_id, tag) VALUES ($1, $2)")
            .bind(version_id)
            .bind(tag)
            .execute(&mut **tx)
            .await
            .map_err(|error| database_error("insert recipe tag", error))?;
    }

    // Derive allergens directly from the referenced ingredients (REC-4).
    let derived_allergens = sqlx::query_scalar::<_, String>(
        r#"
        SELECT DISTINCT allergen_code
        FROM ingredient_allergens
        WHERE ingredient_id = ANY($1)
        ORDER BY allergen_code
        "#,
    )
    .bind(&ing_ids)
    .fetch_all(&mut **tx)
    .await
    .map_err(|error| database_error("derive recipe allergens", error))?;

    for allergen in derived_allergens {
        sqlx::query(
            r#"
            INSERT INTO recipe_version_allergens (recipe_version_id, allergen_code, source)
            VALUES ($1, $2, 'derived')
            "#,
        )
        .bind(version_id)
        .bind(allergen)
        .execute(&mut **tx)
        .await
        .map_err(|error| database_error("insert derived recipe allergen", error))?;
    }

    // Store explicit "may contain" allergens separately (REC-5).
    for allergen in &input.may_contain_allergens {
        sqlx::query(
            r#"
            INSERT INTO recipe_version_allergens (recipe_version_id, allergen_code, source)
            VALUES ($1, $2, 'may_contain')
            "#,
        )
        .bind(version_id)
        .bind(allergen)
        .execute(&mut **tx)
        .await
        .map_err(|error| database_error("insert may-contain recipe allergen", error))?;
    }

    Ok(version_id)
}

async fn load_recipe_detail(
    pool: &PgPool,
    household_id: Uuid,
    recipe_id: Uuid,
    locale: Locale,
) -> Result<RecipeDetailResponse, AppError> {
    let header = sqlx::query_as::<_, RecipeHeaderRow>(
        r#"
        SELECT
            r.id,
            v.id AS current_version_id,
            v.version_number,
            v.title,
            v.description,
            v.servings,
            v.prep_minutes,
            v.cook_minutes,
            v.cuisine_code,
            v.meal_family_code,
            v.notes,
            r.created_at,
            r.updated_at
        FROM recipes r
        JOIN recipe_versions v ON v.id = r.current_version_id
        WHERE r.id = $1
          AND r.household_id = $2
          AND r.archived_at IS NULL
        "#,
    )
    .bind(recipe_id)
    .bind(household_id)
    .fetch_optional(pool)
    .await
    .map_err(|error| database_error("load recipe detail", error))?
    .ok_or_else(|| AppError::not_found("Recipe not found."))?;

    let vid = header.current_version_id;
    let ing_rows = sqlx::query_as::<_, RecipeIngredientRow>(
        r#"
        SELECT
            rvi.id,
            rvi.ingredient_id,
            i.household_id,
            i.name_en,
            i.name_nl,
            i.name_fr,
            rvi.quantity,
            rvi.unit_code,
            u.symbol AS unit_symbol,
            rvi.preparation_note
        FROM recipe_version_ingredients rvi
        JOIN ingredients i ON i.id = rvi.ingredient_id
        JOIN units u ON u.code = rvi.unit_code
        WHERE rvi.recipe_version_id = $1
        ORDER BY rvi.position
        "#,
    )
    .bind(vid)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load recipe ingredients", error))?;

    let ing_ids: Vec<Uuid> = ing_rows.iter().map(|r| r.ingredient_id).collect();
    let ing_allergen_rows = if ing_ids.is_empty() {
        Vec::new()
    } else {
        sqlx::query_as::<_, (Uuid, String)>(
            r#"
            SELECT ingredient_id, allergen_code
            FROM ingredient_allergens
            WHERE ingredient_id = ANY($1)
            ORDER BY allergen_code
            "#,
        )
        .bind(&ing_ids)
        .fetch_all(pool)
        .await
        .map_err(|error| database_error("load recipe ingredient allergens", error))?
    };

    let mut ing_allergens: HashMap<Uuid, Vec<String>> = HashMap::new();
    for (id, code) in ing_allergen_rows {
        ing_allergens.entry(id).or_default().push(code);
    }

    let ingredients: Vec<RecipeIngredientDto> = ing_rows
        .into_iter()
        .map(|row| RecipeIngredientDto {
            id: row.id,
            ingredient_id: row.ingredient_id,
            ingredient_name: locale
                .pick(&row.name_en, row.name_nl.as_deref(), row.name_fr.as_deref())
                .to_owned(),
            is_local_ingredient: row.household_id.is_some(),
            quantity: row.quantity,
            unit_code: row.unit_code,
            unit_symbol: row.unit_symbol,
            preparation_note: row.preparation_note,
            allergens: ing_allergens
                .get(&row.ingredient_id)
                .cloned()
                .unwrap_or_default(),
        })
        .collect();

    let step_rows = sqlx::query_as::<_, (i32, String)>(
        r#"
        SELECT step_number, instruction
        FROM recipe_version_steps
        WHERE recipe_version_id = $1
        ORDER BY step_number
        "#,
    )
    .bind(vid)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load recipe steps", error))?;

    let steps = step_rows
        .into_iter()
        .map(|(step_number, instruction)| RecipeStepDto {
            step_number,
            instruction,
        })
        .collect();

    let (diets_map, tags_map, derived_map, may_contain_map) =
        load_version_metadata_batch(pool, &[vid]).await?;

    let household_allergens: HashSet<String> = load_household_allergens(pool, household_id)
        .await?
        .into_iter()
        .collect();
    let derived = derived_map.get(&vid).cloned().unwrap_or_default();
    let may_contain = may_contain_map.get(&vid).cloned().unwrap_or_default();
    let conflicts = compute_conflicts(&household_allergens, &derived, &may_contain);

    Ok(RecipeDetailResponse {
        id: header.id,
        current_version_id: vid,
        version_number: header.version_number,
        title: header.title,
        description: header.description,
        servings: header.servings,
        prep_minutes: header.prep_minutes,
        cook_minutes: header.cook_minutes,
        cuisine_code: header.cuisine_code,
        meal_family_code: header.meal_family_code,
        notes: header.notes,
        ingredients,
        steps,
        diets: diets_map.get(&vid).cloned().unwrap_or_default(),
        tags: tags_map.get(&vid).cloned().unwrap_or_default(),
        derived_allergens: derived,
        may_contain_allergens: may_contain,
        has_allergen_conflict: !conflicts.is_empty(),
        conflicting_allergens: conflicts,
        created_at: header.created_at,
        updated_at: header.updated_at,
    })
}

type VersionMetaBatch = (
    HashMap<Uuid, Vec<String>>,
    HashMap<Uuid, Vec<String>>,
    HashMap<Uuid, Vec<String>>,
    HashMap<Uuid, Vec<String>>,
);

async fn load_version_metadata_batch(
    pool: &PgPool,
    version_ids: &[Uuid],
) -> Result<VersionMetaBatch, AppError> {
    if version_ids.is_empty() {
        return Ok((
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
        ));
    }

    let diet_rows = sqlx::query_as::<_, (Uuid, String)>(
        r#"
        SELECT recipe_version_id, diet_code
        FROM recipe_version_diets
        WHERE recipe_version_id = ANY($1)
        ORDER BY diet_code
        "#,
    )
    .bind(version_ids)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load recipe diets", error))?;

    let tag_rows = sqlx::query_as::<_, (Uuid, String)>(
        r#"
        SELECT recipe_version_id, tag
        FROM recipe_version_tags
        WHERE recipe_version_id = ANY($1)
        ORDER BY tag
        "#,
    )
    .bind(version_ids)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load recipe tags", error))?;

    let allergen_rows = sqlx::query_as::<_, (Uuid, String, String)>(
        r#"
        SELECT recipe_version_id, allergen_code, source
        FROM recipe_version_allergens
        WHERE recipe_version_id = ANY($1)
        ORDER BY allergen_code
        "#,
    )
    .bind(version_ids)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load recipe allergens", error))?;

    let mut diets: HashMap<Uuid, Vec<String>> = HashMap::new();
    for (vid, code) in diet_rows {
        diets.entry(vid).or_default().push(code);
    }

    let mut tags: HashMap<Uuid, Vec<String>> = HashMap::new();
    for (vid, tag) in tag_rows {
        tags.entry(vid).or_default().push(tag);
    }

    let mut derived: HashMap<Uuid, Vec<String>> = HashMap::new();
    let mut may_contain: HashMap<Uuid, Vec<String>> = HashMap::new();
    for (vid, code, source) in allergen_rows {
        if source == "derived" {
            derived.entry(vid).or_default().push(code);
        } else {
            may_contain.entry(vid).or_default().push(code);
        }
    }

    Ok((diets, tags, derived, may_contain))
}

fn compute_conflicts(
    household_allergens: &HashSet<String>,
    derived: &[String],
    may_contain: &[String],
) -> Vec<String> {
    let mut set = BTreeSet::new();
    for code in derived.iter().chain(may_contain.iter()) {
        if household_allergens.contains(code) {
            set.insert(code.clone());
        }
    }
    set.into_iter().collect()
}
