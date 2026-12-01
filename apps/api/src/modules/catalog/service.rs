use std::collections::{BTreeSet, HashMap};

use serde_json::json;
use sqlx::{Executor, PgPool, Postgres};
use uuid::Uuid;

use crate::{
    http::{error::AppError, locale::Locale},
    modules::{
        audit,
        catalog::dto::{
            CatalogMetadataResponse, CreateLocalIngredientRequest, DietPreferenceDto,
            DietaryProfileResponse, IngredientDto, IngredientListQuery, TaxonomyItemDto, UnitDto,
            UpdateDietaryProfileRequest,
        },
        database_error,
        households::domain::Role,
        is_unique_violation,
    },
};

#[derive(Debug, sqlx::FromRow)]
struct UnitRow {
    code: String,
    dimension: String,
    symbol: String,
    name_en: String,
    name_nl: String,
    name_fr: String,
}

#[derive(Debug, sqlx::FromRow)]
struct TaxonomyRow {
    code: String,
    name_en: String,
    name_nl: String,
    name_fr: String,
}

#[derive(Debug, sqlx::FromRow)]
struct IngredientRow {
    id: Uuid,
    household_id: Option<Uuid>,
    category_code: String,
    default_unit_code: String,
    default_unit_dimension: String,
    name_en: String,
    name_nl: Option<String>,
    name_fr: Option<String>,
}

pub async fn get_metadata(
    pool: &PgPool,
    locale: Locale,
) -> Result<CatalogMetadataResponse, AppError> {
    let unit_rows = sqlx::query_as::<_, UnitRow>(
        r#"
        SELECT code, dimension, symbol, name_en, name_nl, name_fr
        FROM units
        ORDER BY sort_order, code
        "#,
    )
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load units", error))?;

    let allergens = load_taxonomy(pool, "allergens", locale).await?;
    let categories = load_taxonomy(pool, "ingredient_categories", locale).await?;
    let shopping_categories = load_taxonomy(pool, "shopping_categories", locale).await?;
    let cuisines = load_taxonomy(pool, "cuisines", locale).await?;
    let diets = load_taxonomy(pool, "diets", locale).await?;
    let meal_families = load_taxonomy(pool, "meal_families", locale).await?;

    let units = unit_rows
        .into_iter()
        .map(|row| UnitDto {
            code: row.code,
            dimension: row.dimension,
            symbol: row.symbol,
            name: locale
                .pick(&row.name_en, Some(&row.name_nl), Some(&row.name_fr))
                .to_owned(),
        })
        .collect();

    Ok(CatalogMetadataResponse {
        units,
        allergens,
        categories,
        shopping_categories,
        cuisines,
        diets,
        meal_families,
    })
}

async fn load_taxonomy(
    pool: &PgPool,
    table: &'static str,
    locale: Locale,
) -> Result<Vec<TaxonomyItemDto>, AppError> {
    let sql = match table {
        "allergens" => {
            "SELECT code, name_en, name_nl, name_fr FROM allergens ORDER BY sort_order, code"
        }
        "ingredient_categories" => {
            "SELECT code, name_en, name_nl, name_fr FROM ingredient_categories ORDER BY sort_order, code"
        }
        "shopping_categories" => {
            "SELECT code, name_en, name_nl, name_fr FROM shopping_categories ORDER BY sort_order, code"
        }
        "cuisines" => {
            "SELECT code, name_en, name_nl, name_fr FROM cuisines ORDER BY sort_order, code"
        }
        "diets" => "SELECT code, name_en, name_nl, name_fr FROM diets ORDER BY sort_order, code",
        "meal_families" => {
            "SELECT code, name_en, name_nl, name_fr FROM meal_families ORDER BY sort_order, code"
        }
        _ => return Err(AppError::internal()),
    };

    let rows = sqlx::query_as::<_, TaxonomyRow>(sql)
        .fetch_all(pool)
        .await
        .map_err(|error| database_error("load taxonomy", error))?;

    Ok(rows
        .into_iter()
        .map(|row| TaxonomyItemDto {
            code: row.code,
            name: locale
                .pick(&row.name_en, Some(&row.name_nl), Some(&row.name_fr))
                .to_owned(),
        })
        .collect())
}

pub async fn list_ingredients(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    locale: Locale,
    query: IngredientListQuery,
) -> Result<Vec<IngredientDto>, AppError> {
    require_membership(pool, household_id, user_id).await?;

    let search = query
        .q
        .as_deref()
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .map(|value| format!("%{}%", value.to_lowercase()));
    let category = query
        .category
        .as_deref()
        .map(str::trim)
        .filter(|value| !value.is_empty());

    let rows = sqlx::query_as::<_, IngredientRow>(
        r#"
        SELECT
            i.id,
            i.household_id,
            i.category_code,
            i.default_unit_code,
            u.dimension AS default_unit_dimension,
            i.name_en,
            i.name_nl,
            i.name_fr
        FROM ingredients i
        JOIN units u ON u.code = i.default_unit_code
        WHERE (i.household_id IS NULL OR i.household_id = $1)
          AND i.archived_at IS NULL
          AND ($2::text IS NULL OR i.category_code = $2)
          AND (
              $3::text IS NULL
              OR lower(i.name_en) LIKE $3
              OR lower(COALESCE(i.name_nl, '')) LIKE $3
              OR lower(COALESCE(i.name_fr, '')) LIKE $3
          )
        ORDER BY i.household_id NULLS LAST, i.name_en
        LIMIT 250
        "#,
    )
    .bind(household_id)
    .bind(category)
    .bind(search)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("list ingredients", error))?;

    let ids: Vec<Uuid> = rows.iter().map(|row| row.id).collect();
    let allergen_map = load_ingredient_allergens(pool, &ids).await?;

    let mut result: Vec<IngredientDto> = rows
        .into_iter()
        .map(|row| {
            let name = locale
                .pick(&row.name_en, row.name_nl.as_deref(), row.name_fr.as_deref())
                .to_owned();
            let allergens = allergen_map.get(&row.id).cloned().unwrap_or_default();
            IngredientDto {
                id: row.id,
                is_local: row.household_id.is_some(),
                category_code: row.category_code,
                default_unit_code: row.default_unit_code,
                default_unit_dimension: row.default_unit_dimension,
                name,
                allergens,
            }
        })
        .collect();

    result.sort_by(|a, b| {
        b.is_local
            .cmp(&a.is_local)
            .then_with(|| a.name.to_lowercase().cmp(&b.name.to_lowercase()))
    });

    Ok(result)
}

pub async fn create_local_ingredient(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    input: CreateLocalIngredientRequest,
) -> Result<IngredientDto, AppError> {
    let name = input.name.trim();
    if name.is_empty() || name.chars().count() > 120 {
        return Err(AppError::unprocessable(
            "invalid_ingredient_name",
            "Ingredient name must be between 1 and 120 characters.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin ingredient transaction", error))?;

    let role = require_membership(&mut *tx, household_id, user_id).await?;
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "restricted_member",
            "Restricted members cannot create ingredients.",
        ));
    }

    let category_exists = sqlx::query_scalar::<_, bool>(
        "SELECT EXISTS (SELECT 1 FROM ingredient_categories WHERE code = $1)",
    )
    .bind(&input.category_code)
    .fetch_one(&mut *tx)
    .await
    .map_err(|error| database_error("validate ingredient category", error))?;
    if !category_exists {
        return Err(AppError::unprocessable(
            "invalid_category",
            "Select a valid ingredient category.",
        ));
    }

    let unit_dimension =
        sqlx::query_scalar::<_, String>("SELECT dimension FROM units WHERE code = $1")
            .bind(&input.default_unit_code)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|error| database_error("validate ingredient unit", error))?
            .ok_or_else(|| {
                AppError::unprocessable("invalid_unit", "Select a valid unit from the catalog.")
            })?;

    if !matches!(unit_dimension.as_str(), "mass" | "volume" | "count") {
        return Err(AppError::unprocessable(
            "invalid_unit_dimension",
            "Ingredient units must be mass, volume, or count.",
        ));
    }

    let unique_allergens: Vec<String> = input
        .allergens
        .into_iter()
        .collect::<BTreeSet<_>>()
        .into_iter()
        .collect();

    validate_allergen_codes(&mut *tx, &unique_allergens).await?;

    let ingredient_id = match sqlx::query_scalar::<_, Uuid>(
        r#"
        INSERT INTO ingredients (
            household_id,
            category_code,
            default_unit_code,
            name_en,
            created_by_user_id
        )
        VALUES ($1, $2, $3, $4, $5)
        RETURNING id
        "#,
    )
    .bind(household_id)
    .bind(&input.category_code)
    .bind(&input.default_unit_code)
    .bind(name)
    .bind(user_id)
    .fetch_one(&mut *tx)
    .await
    {
        Ok(id) => id,
        Err(error) if is_unique_violation(&error) => {
            return Err(AppError::conflict(
                "ingredient_exists",
                "A local ingredient with this name already exists in this household.",
            ));
        }
        Err(error) => return Err(database_error("insert local ingredient", error)),
    };

    for allergen in &unique_allergens {
        sqlx::query(
            "INSERT INTO ingredient_allergens (ingredient_id, allergen_code) VALUES ($1, $2)",
        )
        .bind(ingredient_id)
        .bind(allergen)
        .execute(&mut *tx)
        .await
        .map_err(|error| database_error("insert ingredient allergen", error))?;
    }

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "ingredient",
        Some(ingredient_id),
        "ingredient.created",
        json!({ "name": name, "category_code": input.category_code }),
    )
    .await
    .map_err(|error| database_error("audit ingredient creation", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit local ingredient", error))?;

    Ok(IngredientDto {
        id: ingredient_id,
        is_local: true,
        category_code: input.category_code,
        default_unit_code: input.default_unit_code,
        default_unit_dimension: unit_dimension,
        name: name.to_owned(),
        allergens: unique_allergens,
    })
}

pub async fn get_dietary_profile(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
) -> Result<DietaryProfileResponse, AppError> {
    require_membership(pool, household_id, user_id).await?;

    let member_allergens = sqlx::query_scalar::<_, String>(
        r#"
        SELECT allergen_code
        FROM member_allergens
        WHERE household_id = $1 AND user_id = $2
        ORDER BY allergen_code
        "#,
    )
    .bind(household_id)
    .bind(user_id)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load member allergens", error))?;

    let diet_rows = sqlx::query_as::<_, (String, bool)>(
        r#"
        SELECT diet_code, is_hard
        FROM member_diet_preferences
        WHERE household_id = $1 AND user_id = $2
        ORDER BY diet_code
        "#,
    )
    .bind(household_id)
    .bind(user_id)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load member diets", error))?;

    let household_allergens = load_household_allergens(pool, household_id).await?;

    Ok(DietaryProfileResponse {
        member_allergens,
        member_diets: diet_rows
            .into_iter()
            .map(|(diet_code, is_hard)| DietPreferenceDto { diet_code, is_hard })
            .collect(),
        household_allergens,
    })
}

pub async fn update_dietary_profile(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    input: UpdateDietaryProfileRequest,
) -> Result<DietaryProfileResponse, AppError> {
    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin dietary profile transaction", error))?;

    require_membership(&mut *tx, household_id, user_id).await?;

    let unique_allergens: Vec<String> = input
        .allergens
        .into_iter()
        .collect::<BTreeSet<_>>()
        .into_iter()
        .collect();
    validate_allergen_codes(&mut *tx, &unique_allergens).await?;

    let mut diet_map: HashMap<String, bool> = HashMap::new();
    for pref in input.diets {
        diet_map.insert(pref.diet_code, pref.is_hard);
    }
    let diet_codes: Vec<String> = diet_map.keys().cloned().collect();
    validate_diet_codes(&mut *tx, &diet_codes).await?;

    sqlx::query("DELETE FROM member_allergens WHERE household_id = $1 AND user_id = $2")
        .bind(household_id)
        .bind(user_id)
        .execute(&mut *tx)
        .await
        .map_err(|error| database_error("clear member allergens", error))?;

    for allergen in &unique_allergens {
        sqlx::query(
            r#"
            INSERT INTO member_allergens (household_id, user_id, allergen_code)
            VALUES ($1, $2, $3)
            "#,
        )
        .bind(household_id)
        .bind(user_id)
        .bind(allergen)
        .execute(&mut *tx)
        .await
        .map_err(|error| database_error("insert member allergen", error))?;
    }

    sqlx::query("DELETE FROM member_diet_preferences WHERE household_id = $1 AND user_id = $2")
        .bind(household_id)
        .bind(user_id)
        .execute(&mut *tx)
        .await
        .map_err(|error| database_error("clear member diets", error))?;

    let mut sorted_diets: Vec<(String, bool)> = diet_map.into_iter().collect();
    sorted_diets.sort_by(|a, b| a.0.cmp(&b.0));

    for (diet_code, is_hard) in &sorted_diets {
        sqlx::query(
            r#"
            INSERT INTO member_diet_preferences (household_id, user_id, diet_code, is_hard)
            VALUES ($1, $2, $3, $4)
            "#,
        )
        .bind(household_id)
        .bind(user_id)
        .bind(diet_code)
        .bind(is_hard)
        .execute(&mut *tx)
        .await
        .map_err(|error| database_error("insert member diet", error))?;
    }

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "dietary_profile",
        Some(user_id),
        "dietary_profile.updated",
        json!({ "allergen_count": unique_allergens.len(), "diet_count": sorted_diets.len() }),
    )
    .await
    .map_err(|error| database_error("audit dietary profile update", error))?;

    let household_allergens = load_household_allergens(&mut *tx, household_id).await?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit dietary profile", error))?;

    Ok(DietaryProfileResponse {
        member_allergens: unique_allergens,
        member_diets: sorted_diets
            .into_iter()
            .map(|(diet_code, is_hard)| DietPreferenceDto { diet_code, is_hard })
            .collect(),
        household_allergens,
    })
}

pub async fn load_household_allergens<'e, E>(
    executor: E,
    household_id: Uuid,
) -> Result<Vec<String>, AppError>
where
    E: Executor<'e, Database = Postgres>,
{
    sqlx::query_scalar::<_, String>(
        r#"
        SELECT DISTINCT ma.allergen_code
        FROM member_allergens ma
        JOIN household_memberships hm
          ON hm.household_id = ma.household_id
         AND hm.user_id = ma.user_id
         AND hm.status = 'active'
        WHERE ma.household_id = $1
        ORDER BY ma.allergen_code
        "#,
    )
    .bind(household_id)
    .fetch_all(executor)
    .await
    .map_err(|error| database_error("load household allergens", error))
}

pub async fn require_membership<'e, E>(
    executor: E,
    household_id: Uuid,
    user_id: Uuid,
) -> Result<Role, AppError>
where
    E: Executor<'e, Database = Postgres>,
{
    let role_str = sqlx::query_scalar::<_, String>(
        r#"
        SELECT role
        FROM household_memberships
        WHERE household_id = $1
          AND user_id = $2
          AND status = 'active'
        "#,
    )
    .bind(household_id)
    .bind(user_id)
    .fetch_optional(executor)
    .await
    .map_err(|error| database_error("verify household membership", error))?
    .ok_or_else(|| AppError::not_found("Household not found."))?;

    Role::parse(&role_str).ok_or_else(AppError::internal)
}

pub async fn validate_allergen_codes<'e, E>(executor: E, codes: &[String]) -> Result<(), AppError>
where
    E: Executor<'e, Database = Postgres>,
{
    if codes.is_empty() {
        return Ok(());
    }
    let count = sqlx::query_scalar::<_, i64>("SELECT COUNT(*) FROM allergens WHERE code = ANY($1)")
        .bind(codes)
        .fetch_one(executor)
        .await
        .map_err(|error| database_error("validate allergen codes", error))?;

    if usize::try_from(count).unwrap_or(0) != codes.len() {
        return Err(AppError::unprocessable(
            "invalid_allergen",
            "One or more allergen codes are not in the EU-14 catalog.",
        ));
    }
    Ok(())
}

pub async fn validate_diet_codes<'e, E>(executor: E, codes: &[String]) -> Result<(), AppError>
where
    E: Executor<'e, Database = Postgres>,
{
    if codes.is_empty() {
        return Ok(());
    }
    let count = sqlx::query_scalar::<_, i64>("SELECT COUNT(*) FROM diets WHERE code = ANY($1)")
        .bind(codes)
        .fetch_one(executor)
        .await
        .map_err(|error| database_error("validate diet codes", error))?;

    if usize::try_from(count).unwrap_or(0) != codes.len() {
        return Err(AppError::unprocessable(
            "invalid_diet",
            "One or more diet codes are invalid.",
        ));
    }
    Ok(())
}

async fn load_ingredient_allergens(
    pool: &PgPool,
    ids: &[Uuid],
) -> Result<HashMap<Uuid, Vec<String>>, AppError> {
    if ids.is_empty() {
        return Ok(HashMap::new());
    }
    let rows = sqlx::query_as::<_, (Uuid, String)>(
        r#"
        SELECT ingredient_id, allergen_code
        FROM ingredient_allergens
        WHERE ingredient_id = ANY($1)
        ORDER BY allergen_code
        "#,
    )
    .bind(ids)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("load ingredient allergens", error))?;

    let mut map: HashMap<Uuid, Vec<String>> = HashMap::new();
    for (id, code) in rows {
        map.entry(id).or_default().push(code);
    }
    Ok(map)
}
