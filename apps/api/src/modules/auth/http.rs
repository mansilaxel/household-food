use axum::{
    Json, Router,
    extract::State,
    http::StatusCode,
    routing::{get, post},
};

use crate::{
    http::{error::AppError, extract::ApiJson},
    modules::auth::{
        dto::{
            AuthResponse, LoginRequest, RecoverPasswordRequest, RecoveryCodesResponse,
            RefreshRequest, RegisterRequest, UserResponse,
        },
        extractor::AuthUser,
        service,
    },
    state::AppState,
};

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/auth/register", post(register))
        .route("/auth/login", post(login))
        .route("/auth/refresh", post(refresh))
        .route("/auth/logout", post(logout))
        .route(
            "/auth/recovery-codes/regenerate",
            post(regenerate_recovery_codes),
        )
        .route("/auth/recover", post(recover_password))
        .route("/me", get(me))
}

async fn register(
    State(state): State<AppState>,
    ApiJson(input): ApiJson<RegisterRequest>,
) -> Result<(StatusCode, Json<AuthResponse>), AppError> {
    let key = input.email.trim().to_ascii_lowercase();
    state.rate_limiter.check("auth_register", &key)?;
    let session = service::register(&state.pool, &state.auth, input).await?;
    Ok((StatusCode::CREATED, Json(session.into())))
}

async fn login(
    State(state): State<AppState>,
    ApiJson(input): ApiJson<LoginRequest>,
) -> Result<Json<AuthResponse>, AppError> {
    let key = input.email.trim().to_ascii_lowercase();
    state.rate_limiter.check("auth_login", &key)?;
    let session = service::login(&state.pool, &state.auth, input).await?;
    Ok(Json(session.into()))
}

async fn refresh(
    State(state): State<AppState>,
    ApiJson(input): ApiJson<RefreshRequest>,
) -> Result<Json<AuthResponse>, AppError> {
    let prefix: String = input.refresh_token.chars().take(12).collect();
    state.rate_limiter.check("auth_refresh", &prefix)?;
    let session = service::refresh(&state.pool, &state.auth, &input.refresh_token).await?;
    Ok(Json(session.into()))
}

async fn logout(State(state): State<AppState>, auth: AuthUser) -> Result<StatusCode, AppError> {
    service::logout(&state.pool, auth.user_id, auth.session_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn regenerate_recovery_codes(
    State(state): State<AppState>,
    auth: AuthUser,
) -> Result<Json<RecoveryCodesResponse>, AppError> {
    Ok(Json(
        service::regenerate_recovery_codes(&state.pool, auth.user_id).await?,
    ))
}

async fn recover_password(
    State(state): State<AppState>,
    ApiJson(input): ApiJson<RecoverPasswordRequest>,
) -> Result<StatusCode, AppError> {
    let key = input.email.trim().to_ascii_lowercase();
    state.rate_limiter.check("auth_recover", &key)?;
    service::recover_password(&state.pool, input).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn me(State(state): State<AppState>, auth: AuthUser) -> Result<Json<UserResponse>, AppError> {
    Ok(Json(service::get_user(&state.pool, auth.user_id).await?))
}
