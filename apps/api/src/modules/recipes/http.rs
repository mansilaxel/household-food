use axum::{
    Json, Router,
    extract::{Query, State},
    http::StatusCode,
    routing::get,
};
use uuid::Uuid;

use crate::{
    http::{
        error::AppError,
        extract::{ApiJson, ApiPath},
        locale::Locale,
    },
    modules::{
        auth::extractor::AuthUser,
        recipes::{
            dto::{
                RecipeDetailResponse, RecipeListQuery, RecipeSummaryResponse,
                RecipeVersionSummaryDto, UpsertRecipeRequest,
            },
            service,
        },
    },
    state::AppState,
};

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/households/{id}/recipes", get(list).post(create))
        .route(
            "/households/{id}/recipes/{recipe_id}",
            get(get_one).put(update).delete(archive),
        )
        .route(
            "/households/{id}/recipes/{recipe_id}/versions",
            get(list_versions),
        )
}

async fn list(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
    Query(query): Query<RecipeListQuery>,
) -> Result<Json<Vec<RecipeSummaryResponse>>, AppError> {
    Ok(Json(
        service::list(&state.pool, auth.user_id, household_id, query).await?,
    ))
}

async fn create(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<UpsertRecipeRequest>,
) -> Result<(StatusCode, Json<RecipeDetailResponse>), AppError> {
    let created = service::create(&state.pool, auth.user_id, household_id, locale, input).await?;
    Ok((StatusCode::CREATED, Json(created)))
}

async fn get_one(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath((household_id, recipe_id)): ApiPath<(Uuid, Uuid)>,
) -> Result<Json<RecipeDetailResponse>, AppError> {
    Ok(Json(
        service::get(&state.pool, auth.user_id, household_id, recipe_id, locale).await?,
    ))
}

async fn update(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath((household_id, recipe_id)): ApiPath<(Uuid, Uuid)>,
    ApiJson(input): ApiJson<UpsertRecipeRequest>,
) -> Result<Json<RecipeDetailResponse>, AppError> {
    Ok(Json(
        service::update(
            &state.pool,
            auth.user_id,
            household_id,
            recipe_id,
            locale,
            input,
        )
        .await?,
    ))
}

async fn archive(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, recipe_id)): ApiPath<(Uuid, Uuid)>,
) -> Result<StatusCode, AppError> {
    service::archive(&state.pool, auth.user_id, household_id, recipe_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn list_versions(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, recipe_id)): ApiPath<(Uuid, Uuid)>,
) -> Result<Json<Vec<RecipeVersionSummaryDto>>, AppError> {
    Ok(Json(
        service::list_versions(&state.pool, auth.user_id, household_id, recipe_id).await?,
    ))
}
