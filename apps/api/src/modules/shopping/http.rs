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
        locale::Locale,
    },
    modules::{
        auth::extractor::AuthUser,
        shopping::{
            dto::{
                CreateShoppingItemRequest, GenerateShoppingListRequest,
                GenerateShoppingListResponse, ShoppingItemResponse, ShoppingListResponse,
                ShoppingSuggestionDto, ShoppingSuggestionQuery, UpdateShoppingItemRequest,
            },
            service,
        },
    },
    state::AppState,
};

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/households/{id}/shopping-list", get(get_active_list))
        .route(
            "/households/{id}/shopping-list/suggestions",
            get(suggest_items),
        )
        .route("/households/{id}/shopping-list/items", post(create_item))
        .route(
            "/households/{id}/shopping-list/items/{item_id}",
            patch(update_item).delete(delete_item),
        )
        .route("/households/{id}/shopping-list/generate", post(generate))
        .route(
            "/households/{id}/shopping-list/complete",
            post(complete_list),
        )
}

async fn get_active_list(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath(household_id): ApiPath<Uuid>,
) -> Result<Json<ShoppingListResponse>, AppError> {
    Ok(Json(
        service::get_active_list(&state.pool, auth.user_id, household_id, locale).await?,
    ))
}

async fn suggest_items(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath(household_id): ApiPath<Uuid>,
    Query(query): Query<ShoppingSuggestionQuery>,
) -> Result<Json<Vec<ShoppingSuggestionDto>>, AppError> {
    Ok(Json(
        service::suggest_items(
            &state.pool,
            auth.user_id,
            household_id,
            locale,
            query.q.as_deref(),
        )
        .await?,
    ))
}

async fn create_item(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<CreateShoppingItemRequest>,
) -> Result<(StatusCode, Json<ShoppingItemResponse>), AppError> {
    let created =
        service::create_item(&state.pool, auth.user_id, household_id, locale, input).await?;
    Ok((StatusCode::CREATED, Json(created)))
}

async fn update_item(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath((household_id, item_id)): ApiPath<(Uuid, Uuid)>,
    ApiJson(input): ApiJson<UpdateShoppingItemRequest>,
) -> Result<Json<ShoppingItemResponse>, AppError> {
    Ok(Json(
        service::update_item(
            &state.pool,
            auth.user_id,
            household_id,
            item_id,
            locale,
            input,
        )
        .await?,
    ))
}

async fn delete_item(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, item_id)): ApiPath<(Uuid, Uuid)>,
) -> Result<StatusCode, AppError> {
    service::delete_item(&state.pool, auth.user_id, household_id, item_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn generate(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<GenerateShoppingListRequest>,
) -> Result<Json<GenerateShoppingListResponse>, AppError> {
    Ok(Json(
        service::generate(&state.pool, auth.user_id, household_id, locale, input).await?,
    ))
}

async fn complete_list(
    State(state): State<AppState>,
    auth: AuthUser,
    locale: Locale,
    ApiPath(household_id): ApiPath<Uuid>,
) -> Result<Json<ShoppingListResponse>, AppError> {
    Ok(Json(
        service::complete_list(&state.pool, auth.user_id, household_id, locale).await?,
    ))
}
