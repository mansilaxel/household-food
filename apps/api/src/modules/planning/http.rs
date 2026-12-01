use axum::{
    Json, Router,
    extract::{Query, State},
    http::StatusCode,
    routing::{get, patch, post},
};
use uuid::Uuid;

use crate::{
    http::{
        error::AppError,
        extract::{ApiJson, ApiPath},
    },
    modules::{
        auth::extractor::AuthUser,
        planning::{
            dto::{
                CreatePlannedMealRequest, LeftoverResponse, MealPlanQuery, MealPlanResponse,
                PlannedMealResponse, UpdateLeftoverRequest, UpdatePlannedMealRequest,
            },
            service,
        },
    },
    state::AppState,
};

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/households/{id}/meal-plan", get(get_meal_plan))
        .route("/households/{id}/planned-meals", post(create_planned_meal))
        .route(
            "/households/{id}/planned-meals/{meal_id}",
            patch(update_planned_meal).delete(delete_planned_meal),
        )
        .route("/households/{id}/leftovers", get(list_leftovers))
        .route(
            "/households/{id}/leftovers/{leftover_id}",
            patch(update_leftover),
        )
}

async fn get_meal_plan(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
    Query(query): Query<MealPlanQuery>,
) -> Result<Json<MealPlanResponse>, AppError> {
    Ok(Json(
        service::get_meal_plan(&state.pool, auth.user_id, household_id, query).await?,
    ))
}

async fn create_planned_meal(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<CreatePlannedMealRequest>,
) -> Result<(StatusCode, Json<PlannedMealResponse>), AppError> {
    let created =
        service::create_planned_meal(&state.pool, auth.user_id, household_id, input).await?;
    Ok((StatusCode::CREATED, Json(created)))
}

async fn update_planned_meal(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, meal_id)): ApiPath<(Uuid, Uuid)>,
    ApiJson(input): ApiJson<UpdatePlannedMealRequest>,
) -> Result<Json<PlannedMealResponse>, AppError> {
    Ok(Json(
        service::update_planned_meal(&state.pool, auth.user_id, household_id, meal_id, input)
            .await?,
    ))
}

async fn delete_planned_meal(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, meal_id)): ApiPath<(Uuid, Uuid)>,
) -> Result<StatusCode, AppError> {
    service::delete_planned_meal(&state.pool, auth.user_id, household_id, meal_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn list_leftovers(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
) -> Result<Json<Vec<LeftoverResponse>>, AppError> {
    Ok(Json(
        service::list_leftovers(&state.pool, auth.user_id, household_id).await?,
    ))
}

async fn update_leftover(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, leftover_id)): ApiPath<(Uuid, Uuid)>,
    ApiJson(input): ApiJson<UpdateLeftoverRequest>,
) -> Result<Json<LeftoverResponse>, AppError> {
    Ok(Json(
        service::update_leftover(&state.pool, auth.user_id, household_id, leftover_id, input)
            .await?,
    ))
}
