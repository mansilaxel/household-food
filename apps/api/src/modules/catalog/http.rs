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
        catalog::{
            dto::{
                CatalogMetadataResponse, CreateLocalIngredientRequest, DietaryProfileResponse,
                IngredientDto, IngredientListQuery, UpdateDietaryProfileRequest,
            },
            service,
        },
    },
    state::AppState,
};

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/catalog/metadata", get(get_metadata))
        .route(
            "/households/{id}/ingredients",
            get(list_ingredients).post(create_local_ingredient),
        )
        .route(
            "/households/{id}/dietary-profile",
            get(get_dietary_profile).put(update_dietary_profile),
        )
}

async fn get_metadata(
    State(state): State<AppState>,
    _auth: AuthUser,
    locale: Locale,
) -> Result<Json<CatalogMetadataResponse>, AppError> {
    Ok(Json(service::get_metadata(&state.pool, locale).await?))
}

async fn list_ingredients(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath(household_id): ApiPath<Uuid>,
    Query(query): Query<IngredientListQuery>,
) -> Result<Json<Vec<IngredientDto>>, AppError> {
    Ok(Json(
        service::list_ingredients(&state.pool, auth.user_id, household_id, locale, query).await?,
    ))
}

async fn create_local_ingredient(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<CreateLocalIngredientRequest>,
) -> Result<(StatusCode, Json<IngredientDto>), AppError> {
    let created =
        service::create_local_ingredient(&state.pool, auth.user_id, household_id, input).await?;
    Ok((StatusCode::CREATED, Json(created)))
}

async fn get_dietary_profile(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
) -> Result<Json<DietaryProfileResponse>, AppError> {
    Ok(Json(
        service::get_dietary_profile(&state.pool, auth.user_id, household_id).await?,
    ))
}

async fn update_dietary_profile(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<UpdateDietaryProfileRequest>,
) -> Result<Json<DietaryProfileResponse>, AppError> {
    Ok(Json(
        service::update_dietary_profile(&state.pool, auth.user_id, household_id, input).await?,
    ))
}
