use std::collections::{BTreeSet, HashMap, HashSet};

use chrono::{DateTime, Datelike, Duration, NaiveDate, Utc};
use rust_decimal::Decimal;
use serde_json::json;
use sqlx::{PgPool, Postgres, Transaction};
use uuid::Uuid;

use crate::{
    http::error::AppError,
    modules::{
        audit,
        catalog::service::{load_household_allergens, require_membership},
        database_error,
        households::domain::Role,
        planning::dto::{
            CreatePlannedMealRequest, LeftoverResponse, MealPlanQuery, MealPlanResponse,
            PlannedMealResponse, UpdateLeftoverRequest, UpdatePlannedMealRequest,
        },
    },
};

#[derive(Debug, sqlx::FromRow)]
struct PlannedMealRow {
    id: Uuid,
    meal_plan_id: Uuid,
    meal_date: NaiveDate,
    meal_family_code: Option<String>,
    recipe_id: Option<Uuid>,
    recipe_version_id: Option<Uuid>,
    recipe_version_number: Option<i32>,
    recipe_title: Option<String>,
    title: Option<String>,
    servings: i32,
    notes: String,
    status: String,
    sort_order: i32,
    prepared_meal_id: Option<Uuid>,
    created_at: DateTime<Utc>,
    updated_at: DateTime<Utc>,
}

#[derive(Debug, sqlx::FromRow)]
struct LeftoverRow {
    id: Uuid,
    prepared_meal_id: Uuid,
    title: String,
    portions: Decimal,
    storage_location: String,
    use_by: Option<NaiveDate>,
    status: String,
    cooked_at: DateTime<Utc>,
    updated_at: DateTime<Utc>,
}

fn week_bounds(date: NaiveDate) -> (NaiveDate, NaiveDate) {
    let days_from_mon = i64::from(date.weekday().num_days_from_monday());
    let start = date - Duration::days(days_from_mon);
    let end = start + Duration::days(6);
    (start, end)
}

fn ensure_can_edit(role: Role) -> Result<(), AppError> {
    if role == Role::Restricted {
        return Err(AppError::forbidden(
            "insufficient_role",
            "Restricted members cannot modify meal plans or leftovers.",
        ));
    }
    Ok(())
}

fn validate_transition(current: &str, target: &str) -> Result<(), AppError> {
    if current == target {
        return Ok(());
    }
    let allowed = matches!(
        (current, target),
        ("planned", "cooking" | "cooked" | "skipped" | "cancelled")
            | ("cooking", "cooked" | "cancelled")
    );
    if !allowed {
        return Err(AppError::conflict(
            "invalid_state_transition",
            format!("Cannot transition meal from '{current}' to '{target}'."),
        ));
    }
    Ok(())
}

async fn validate_meal_family(
    tx: &mut Transaction<'_, Postgres>,
    code: Option<&str>,
) -> Result<Option<String>, AppError> {
    let Some(raw) = code.map(str::trim).filter(|v| !v.is_empty()) else {
        return Ok(None);
    };
    let exists =
        sqlx::query_scalar::<_, bool>("SELECT EXISTS(SELECT 1 FROM meal_families WHERE code = $1)")
            .bind(raw)
            .fetch_one(&mut **tx)
            .await
            .map_err(|e| database_error("validate meal family", e))?;
    if !exists {
        return Err(AppError::unprocessable(
            "meal_family_code",
            "Unknown meal family code.",
        ));
    }
    Ok(Some(raw.to_string()))
}

async fn ensure_meal_plan(
    tx: &mut Transaction<'_, Postgres>,
    household_id: Uuid,
    user_id: Uuid,
    date: NaiveDate,
) -> Result<Uuid, AppError> {
    let (start, end) = week_bounds(date);
    let plan_id = sqlx::query_scalar::<_, Uuid>(
        r#"
        INSERT INTO meal_plans (household_id, start_date, end_date, created_by_user_id)
        VALUES ($1, $2, $3, $4)
        ON CONFLICT (household_id, start_date, end_date)
        DO UPDATE SET updated_at = meal_plans.updated_at
        RETURNING id
        "#,
    )
    .bind(household_id)
    .bind(start)
    .bind(end)
    .bind(user_id)
    .fetch_one(&mut **tx)
    .await
    .map_err(|e| database_error("upsert meal plan", e))?;

    Ok(plan_id)
}

async fn load_version_allergens(
    pool: &PgPool,
    version_ids: &[Uuid],
) -> Result<HashMap<Uuid, BTreeSet<String>>, AppError> {
    if version_ids.is_empty() {
        return Ok(HashMap::new());
    }
    let rows = sqlx::query_as::<_, (Uuid, String)>(
        r#"
        SELECT recipe_version_id, allergen_code
        FROM recipe_version_allergens
        WHERE recipe_version_id = ANY($1)
        "#,
    )
    .bind(version_ids)
    .fetch_all(pool)
    .await
    .map_err(|e| database_error("load planned meal allergens", e))?;

    let mut map: HashMap<Uuid, BTreeSet<String>> = HashMap::new();
    for (vid, code) in rows {
        map.entry(vid).or_default().insert(code);
    }
    Ok(map)
}

fn map_meal_row(
    row: PlannedMealRow,
    version_allergens: &HashMap<Uuid, BTreeSet<String>>,
    household_allergens: &HashSet<String>,
) -> PlannedMealResponse {
    let conflicting: Vec<String> = row
        .recipe_version_id
        .and_then(|vid| version_allergens.get(&vid))
        .map(|set| {
            set.iter()
                .filter(|code| household_allergens.contains(*code))
                .cloned()
                .collect()
        })
        .unwrap_or_default();
    let has_allergen_conflict = !conflicting.is_empty();
    let effective_title = row
        .title
        .filter(|t| !t.trim().is_empty())
        .or(row.recipe_title)
        .unwrap_or_default();

    PlannedMealResponse {
        id: row.id,
        meal_plan_id: row.meal_plan_id,
        meal_date: row.meal_date,
        meal_family_code: row.meal_family_code,
        recipe_id: row.recipe_id,
        recipe_version_id: row.recipe_version_id,
        recipe_version_number: row.recipe_version_number,
        title: effective_title,
        servings: row.servings,
        notes: row.notes,
        status: row.status,
        sort_order: row.sort_order,
        prepared_meal_id: row.prepared_meal_id,
        conflicting_allergens: conflicting,
        has_allergen_conflict,
        created_at: row.created_at,
        updated_at: row.updated_at,
    }
}

async fn load_single_planned_meal(
    pool: &PgPool,
    household_id: Uuid,
    meal_id: Uuid,
) -> Result<PlannedMealResponse, AppError> {
    let row = sqlx::query_as::<_, PlannedMealRow>(
        r#"
        SELECT
            pm.id,
            pm.meal_plan_id,
            pm.meal_date,
            pm.meal_family_code,
            rv.recipe_id,
            pm.recipe_version_id,
            rv.version_number AS recipe_version_number,
            rv.title AS recipe_title,
            pm.title,
            pm.servings,
            pm.notes,
            pm.status,
            pm.sort_order,
            prep.id AS prepared_meal_id,
            pm.created_at,
            pm.updated_at
        FROM planned_meals pm
        LEFT JOIN recipe_versions rv ON rv.id = pm.recipe_version_id
        LEFT JOIN prepared_meals prep ON prep.planned_meal_id = pm.id
        WHERE pm.household_id = $1 AND pm.id = $2
        "#,
    )
    .bind(household_id)
    .bind(meal_id)
    .fetch_optional(pool)
    .await
    .map_err(|e| database_error("load planned meal", e))?
    .ok_or_else(|| AppError::not_found("Planned meal was not found."))?;

    let version_ids: Vec<Uuid> = row.recipe_version_id.into_iter().collect();
    let version_allergens = load_version_allergens(pool, &version_ids).await?;
    let household_allergens: HashSet<String> = load_household_allergens(pool, household_id)
        .await?
        .into_iter()
        .collect();

    Ok(map_meal_row(row, &version_allergens, &household_allergens))
}

pub async fn get_meal_plan(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    query: MealPlanQuery,
) -> Result<MealPlanResponse, AppError> {
    require_membership(pool, household_id, user_id).await?;

    let today = Utc::now().date_naive();
    let (default_from, default_to) = week_bounds(today);
    let from = query.from.unwrap_or(default_from);
    let to = query.to.unwrap_or(default_to);

    if to < from {
        return Err(AppError::unprocessable(
            "to",
            "End date must be on or after start date.",
        ));
    }
    if (to - from).num_days() > 62 {
        return Err(AppError::unprocessable(
            "to",
            "Date range cannot exceed 62 days.",
        ));
    }

    let rows = sqlx::query_as::<_, PlannedMealRow>(
        r#"
        SELECT
            pm.id,
            pm.meal_plan_id,
            pm.meal_date,
            pm.meal_family_code,
            rv.recipe_id,
            pm.recipe_version_id,
            rv.version_number AS recipe_version_number,
            rv.title AS recipe_title,
            pm.title,
            pm.servings,
            pm.notes,
            pm.status,
            pm.sort_order,
            prep.id AS prepared_meal_id,
            pm.created_at,
            pm.updated_at
        FROM planned_meals pm
        LEFT JOIN recipe_versions rv ON rv.id = pm.recipe_version_id
        LEFT JOIN prepared_meals prep ON prep.planned_meal_id = pm.id
        WHERE pm.household_id = $1
          AND pm.meal_date BETWEEN $2 AND $3
        ORDER BY pm.meal_date ASC, pm.sort_order ASC, pm.created_at ASC
        "#,
    )
    .bind(household_id)
    .bind(from)
    .bind(to)
    .fetch_all(pool)
    .await
    .map_err(|e| database_error("list planned meals", e))?;

    let version_ids: Vec<Uuid> = rows.iter().filter_map(|r| r.recipe_version_id).collect();
    let version_allergens = load_version_allergens(pool, &version_ids).await?;
    let household_allergens: HashSet<String> = load_household_allergens(pool, household_id)
        .await?
        .into_iter()
        .collect();

    let meals = rows
        .into_iter()
        .map(|row| map_meal_row(row, &version_allergens, &household_allergens))
        .collect();

    Ok(MealPlanResponse { from, to, meals })
}

pub async fn create_planned_meal(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    input: CreatePlannedMealRequest,
) -> Result<PlannedMealResponse, AppError> {
    let role = require_membership(pool, household_id, user_id).await?;
    ensure_can_edit(role)?;

    let notes = input.notes.trim().to_string();
    if notes.chars().count() > 500 {
        return Err(AppError::unprocessable(
            "notes",
            "Notes must be at most 500 characters.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin create planned meal", e))?;

    let meal_family_code = validate_meal_family(&mut tx, input.meal_family_code.as_deref()).await?;

    let (recipe_version_id, default_servings, fallback_title) =
        if let Some(recipe_id) = input.recipe_id {
            let row = sqlx::query_as::<_, (Uuid, i32, String)>(
                r#"
                SELECT rv.id, rv.servings, rv.title
                FROM recipes r
                JOIN recipe_versions rv ON rv.id = r.current_version_id
                WHERE r.id = $1 AND r.household_id = $2 AND r.archived_at IS NULL
                "#,
            )
            .bind(recipe_id)
            .bind(household_id)
            .fetch_optional(&mut *tx)
            .await
            .map_err(|e| database_error("lookup recipe for planned meal", e))?
            .ok_or_else(|| AppError::not_found("Recipe was not found in this household."))?;
            (Some(row.0), row.1, Some(row.2))
        } else {
            (None, 2, None)
        };

    let explicit_title = input
        .title
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty())
        .map(ToString::to_string);

    if let Some(ref t) = explicit_title
        && t.chars().count() > 160
    {
        return Err(AppError::unprocessable(
            "title",
            "Title must be at most 160 characters.",
        ));
    }

    if recipe_version_id.is_none() && explicit_title.is_none() {
        return Err(AppError::unprocessable(
            "title",
            "Provide either a recipe or a meal title.",
        ));
    }

    let servings = input.servings.unwrap_or(default_servings);
    if !(1..=100).contains(&servings) {
        return Err(AppError::unprocessable(
            "servings",
            "Servings must be between 1 and 100.",
        ));
    }

    let meal_plan_id = ensure_meal_plan(&mut tx, household_id, user_id, input.meal_date).await?;

    let meal_id = sqlx::query_scalar::<_, Uuid>(
        r#"
        INSERT INTO planned_meals (
            household_id,
            meal_plan_id,
            meal_date,
            meal_family_code,
            recipe_version_id,
            title,
            servings,
            notes,
            created_by_user_id
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
        RETURNING id
        "#,
    )
    .bind(household_id)
    .bind(meal_plan_id)
    .bind(input.meal_date)
    .bind(&meal_family_code)
    .bind(recipe_version_id)
    .bind(&explicit_title)
    .bind(servings)
    .bind(&notes)
    .bind(user_id)
    .fetch_one(&mut *tx)
    .await
    .map_err(|e| database_error("insert planned meal", e))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "planned_meal",
        Some(meal_id),
        "created",
        json!({
            "meal_date": input.meal_date,
            "recipe_version_id": recipe_version_id,
            "title": explicit_title.or(fallback_title),
            "servings": servings,
        }),
    )
    .await
    .map_err(|e| database_error("audit planned meal created", e))?;

    tx.commit()
        .await
        .map_err(|e| database_error("commit create planned meal", e))?;

    load_single_planned_meal(pool, household_id, meal_id).await
}

pub async fn update_planned_meal(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    meal_id: Uuid,
    input: UpdatePlannedMealRequest,
) -> Result<PlannedMealResponse, AppError> {
    let role = require_membership(pool, household_id, user_id).await?;
    ensure_can_edit(role)?;

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin update planned meal", e))?;

    #[derive(sqlx::FromRow)]
    struct ExistingMeal {
        meal_plan_id: Uuid,
        meal_date: NaiveDate,
        meal_family_code: Option<String>,
        recipe_version_id: Option<Uuid>,
        recipe_title: Option<String>,
        title: Option<String>,
        servings: i32,
        notes: String,
        status: String,
    }

    let existing = sqlx::query_as::<_, ExistingMeal>(
        r#"
        SELECT
            pm.meal_plan_id,
            pm.meal_date,
            pm.meal_family_code,
            pm.recipe_version_id,
            rv.title AS recipe_title,
            pm.title,
            pm.servings,
            pm.notes,
            pm.status
        FROM planned_meals pm
        LEFT JOIN recipe_versions rv ON rv.id = pm.recipe_version_id
        WHERE pm.household_id = $1 AND pm.id = $2
        FOR UPDATE OF pm
        "#,
    )
    .bind(household_id)
    .bind(meal_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|e| database_error("lock planned meal", e))?
    .ok_or_else(|| AppError::not_found("Planned meal was not found."))?;

    let target_status = input
        .status
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty())
        .unwrap_or(&existing.status);

    if !matches!(
        target_status,
        "planned" | "cooking" | "cooked" | "skipped" | "cancelled"
    ) {
        return Err(AppError::unprocessable(
            "status",
            "Status must be planned, cooking, cooked, skipped, or cancelled.",
        ));
    }

    validate_transition(&existing.status, target_status)?;

    let new_date = input.meal_date.unwrap_or(existing.meal_date);
    let new_plan_id = if new_date != existing.meal_date {
        ensure_meal_plan(&mut tx, household_id, user_id, new_date).await?
    } else {
        existing.meal_plan_id
    };

    let new_family = match input.meal_family_code {
        Some(inner) => validate_meal_family(&mut tx, inner.as_deref()).await?,
        None => existing.meal_family_code,
    };

    let new_title = match input.title {
        Some(raw) => {
            let trimmed = raw.trim();
            if trimmed.is_empty() {
                if existing.recipe_version_id.is_none() {
                    return Err(AppError::unprocessable(
                        "title",
                        "Title cannot be empty for an ad-hoc meal.",
                    ));
                }
                None
            } else if trimmed.chars().count() > 160 {
                return Err(AppError::unprocessable(
                    "title",
                    "Title must be at most 160 characters.",
                ));
            } else {
                Some(trimmed.to_string())
            }
        }
        None => existing.title,
    };

    let new_servings = input.servings.unwrap_or(existing.servings);
    if !(1..=100).contains(&new_servings) {
        return Err(AppError::unprocessable(
            "servings",
            "Servings must be between 1 and 100.",
        ));
    }

    let new_notes = match input.notes {
        Some(raw) => {
            let trimmed = raw.trim().to_string();
            if trimmed.chars().count() > 500 {
                return Err(AppError::unprocessable(
                    "notes",
                    "Notes must be at most 500 characters.",
                ));
            }
            trimmed
        }
        None => existing.notes,
    };

    sqlx::query(
        r#"
        UPDATE planned_meals
        SET meal_plan_id = $1,
            meal_date = $2,
            meal_family_code = $3,
            title = $4,
            servings = $5,
            notes = $6,
            status = $7,
            updated_at = now()
        WHERE household_id = $8 AND id = $9
        "#,
    )
    .bind(new_plan_id)
    .bind(new_date)
    .bind(&new_family)
    .bind(&new_title)
    .bind(new_servings)
    .bind(&new_notes)
    .bind(target_status)
    .bind(household_id)
    .bind(meal_id)
    .execute(&mut *tx)
    .await
    .map_err(|e| database_error("update planned meal", e))?;

    // PLAN-5: Marking cooked creates at most one prepared_meals row, idempotently.
    let mut created_leftover_id: Option<Uuid> = None;
    if target_status == "cooked" {
        let prepared_title = new_title
            .clone()
            .or(existing.recipe_title)
            .unwrap_or_else(|| "Meal".to_string());

        let inserted_prepared_id = sqlx::query_scalar::<_, Uuid>(
            r#"
            INSERT INTO prepared_meals (
                household_id,
                planned_meal_id,
                recipe_version_id,
                title,
                servings,
                cooked_by_user_id
            )
            VALUES ($1, $2, $3, $4, $5, $6)
            ON CONFLICT (planned_meal_id) DO NOTHING
            RETURNING id
            "#,
        )
        .bind(household_id)
        .bind(meal_id)
        .bind(existing.recipe_version_id)
        .bind(&prepared_title)
        .bind(new_servings)
        .bind(user_id)
        .fetch_optional(&mut *tx)
        .await
        .map_err(|e| database_error("insert prepared meal", e))?;

        let prepared_id = match inserted_prepared_id {
            Some(id) => id,
            None => sqlx::query_scalar::<_, Uuid>(
                "SELECT id FROM prepared_meals WHERE planned_meal_id = $1",
            )
            .bind(meal_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| database_error("fetch existing prepared meal", e))?,
        };

        if let Some(portions) = input.leftover_portions {
            if portions <= Decimal::ZERO {
                return Err(AppError::unprocessable(
                    "leftover_portions",
                    "Leftover portions must be greater than zero.",
                ));
            }
            let storage = input
                .leftover_storage_location
                .as_deref()
                .map(str::trim)
                .filter(|v| !v.is_empty())
                .unwrap_or("fridge");
            if !matches!(storage, "fridge" | "freezer" | "pantry") {
                return Err(AppError::unprocessable(
                    "leftover_storage_location",
                    "Storage location must be fridge, freezer, or pantry.",
                ));
            }
            let initial_status = if storage == "freezer" {
                "frozen"
            } else {
                "available"
            };
            let lid = sqlx::query_scalar::<_, Uuid>(
                r#"
                INSERT INTO leftovers (
                    household_id,
                    prepared_meal_id,
                    portions,
                    storage_location,
                    use_by,
                    status
                )
                VALUES ($1, $2, $3, $4, $5, $6)
                RETURNING id
                "#,
            )
            .bind(household_id)
            .bind(prepared_id)
            .bind(portions)
            .bind(storage)
            .bind(input.leftover_use_by)
            .bind(initial_status)
            .fetch_one(&mut *tx)
            .await
            .map_err(|e| database_error("insert leftover", e))?;
            created_leftover_id = Some(lid);
        }
    }

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "planned_meal",
        Some(meal_id),
        if target_status != existing.status {
            "status_changed"
        } else {
            "updated"
        },
        json!({
            "from_status": existing.status,
            "to_status": target_status,
            "leftover_id": created_leftover_id,
        }),
    )
    .await
    .map_err(|e| database_error("audit planned meal updated", e))?;

    tx.commit()
        .await
        .map_err(|e| database_error("commit update planned meal", e))?;

    load_single_planned_meal(pool, household_id, meal_id).await
}

pub async fn delete_planned_meal(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    meal_id: Uuid,
) -> Result<(), AppError> {
    let role = require_membership(pool, household_id, user_id).await?;
    ensure_can_edit(role)?;

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin delete planned meal", e))?;

    let status = sqlx::query_scalar::<_, String>(
        "SELECT status FROM planned_meals WHERE household_id = $1 AND id = $2 FOR UPDATE",
    )
    .bind(household_id)
    .bind(meal_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|e| database_error("lock planned meal for delete", e))?
    .ok_or_else(|| AppError::not_found("Planned meal was not found."))?;

    if status == "cooked" {
        return Err(AppError::conflict(
            "cannot_delete_cooked_meal",
            "Cooked meals cannot be deleted because they belong to meal history.",
        ));
    }

    sqlx::query("DELETE FROM planned_meals WHERE household_id = $1 AND id = $2")
        .bind(household_id)
        .bind(meal_id)
        .execute(&mut *tx)
        .await
        .map_err(|e| database_error("delete planned meal", e))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "planned_meal",
        Some(meal_id),
        "deleted",
        json!({ "status": status }),
    )
    .await
    .map_err(|e| database_error("audit planned meal deleted", e))?;

    tx.commit()
        .await
        .map_err(|e| database_error("commit delete planned meal", e))?;

    Ok(())
}

pub async fn list_leftovers(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
) -> Result<Vec<LeftoverResponse>, AppError> {
    require_membership(pool, household_id, user_id).await?;

    let rows = sqlx::query_as::<_, LeftoverRow>(
        r#"
        SELECT
            l.id,
            l.prepared_meal_id,
            pm.title,
            l.portions,
            l.storage_location,
            l.use_by,
            l.status,
            pm.cooked_at,
            l.updated_at
        FROM leftovers l
        JOIN prepared_meals pm ON pm.id = l.prepared_meal_id
        WHERE l.household_id = $1
          AND l.status IN ('available', 'frozen')
        ORDER BY l.use_by ASC NULLS LAST, pm.cooked_at DESC
        "#,
    )
    .bind(household_id)
    .fetch_all(pool)
    .await
    .map_err(|e| database_error("list leftovers", e))?;

    Ok(rows
        .into_iter()
        .map(|r| LeftoverResponse {
            id: r.id,
            prepared_meal_id: r.prepared_meal_id,
            title: r.title,
            portions: r.portions,
            storage_location: r.storage_location,
            use_by: r.use_by,
            status: r.status,
            cooked_at: r.cooked_at,
            updated_at: r.updated_at,
        })
        .collect())
}

pub async fn update_leftover(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    leftover_id: Uuid,
    input: UpdateLeftoverRequest,
) -> Result<LeftoverResponse, AppError> {
    let role = require_membership(pool, household_id, user_id).await?;
    ensure_can_edit(role)?;

    let mut tx = pool
        .begin()
        .await
        .map_err(|e| database_error("begin update leftover", e))?;

    #[derive(sqlx::FromRow)]
    struct ExistingLeftover {
        portions: Decimal,
        storage_location: String,
        use_by: Option<NaiveDate>,
        status: String,
    }

    let existing = sqlx::query_as::<_, ExistingLeftover>(
        r#"
        SELECT portions, storage_location, use_by, status
        FROM leftovers
        WHERE household_id = $1 AND id = $2
        FOR UPDATE
        "#,
    )
    .bind(household_id)
    .bind(leftover_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|e| database_error("lock leftover", e))?
    .ok_or_else(|| AppError::not_found("Leftover was not found."))?;

    let new_portions = input.portions.unwrap_or(existing.portions);
    if new_portions <= Decimal::ZERO {
        return Err(AppError::unprocessable(
            "portions",
            "Portions must be greater than zero.",
        ));
    }

    let new_storage = input
        .storage_location
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty())
        .unwrap_or(&existing.storage_location);
    if !matches!(new_storage, "fridge" | "freezer" | "pantry") {
        return Err(AppError::unprocessable(
            "storage_location",
            "Storage location must be fridge, freezer, or pantry.",
        ));
    }

    let new_status = input
        .status
        .as_deref()
        .map(str::trim)
        .filter(|v| !v.is_empty())
        .unwrap_or(&existing.status);
    if !matches!(
        new_status,
        "available" | "consumed" | "frozen" | "discarded"
    ) {
        return Err(AppError::unprocessable(
            "status",
            "Status must be available, consumed, frozen, or discarded.",
        ));
    }

    let new_use_by = match input.use_by {
        Some(v) => v,
        None => existing.use_by,
    };

    sqlx::query(
        r#"
        UPDATE leftovers
        SET portions = $1,
            storage_location = $2,
            use_by = $3,
            status = $4,
            updated_at = now()
        WHERE household_id = $5 AND id = $6
        "#,
    )
    .bind(new_portions)
    .bind(new_storage)
    .bind(new_use_by)
    .bind(new_status)
    .bind(household_id)
    .bind(leftover_id)
    .execute(&mut *tx)
    .await
    .map_err(|e| database_error("update leftover", e))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "leftover",
        Some(leftover_id),
        "updated",
        json!({
            "status": new_status,
            "storage_location": new_storage,
            "portions": new_portions,
        }),
    )
    .await
    .map_err(|e| database_error("audit leftover updated", e))?;

    let row = sqlx::query_as::<_, LeftoverRow>(
        r#"
        SELECT
            l.id,
            l.prepared_meal_id,
            pm.title,
            l.portions,
            l.storage_location,
            l.use_by,
            l.status,
            pm.cooked_at,
            l.updated_at
        FROM leftovers l
        JOIN prepared_meals pm ON pm.id = l.prepared_meal_id
        WHERE l.household_id = $1 AND l.id = $2
        "#,
    )
    .bind(household_id)
    .bind(leftover_id)
    .fetch_one(&mut *tx)
    .await
    .map_err(|e| database_error("reload leftover", e))?;

    tx.commit()
        .await
        .map_err(|e| database_error("commit update leftover", e))?;

    Ok(LeftoverResponse {
        id: row.id,
        prepared_meal_id: row.prepared_meal_id,
        title: row.title,
        portions: row.portions,
        storage_location: row.storage_location,
        use_by: row.use_by,
        status: row.status,
        cooked_at: row.cooked_at,
        updated_at: row.updated_at,
    })
}
