use axum::{
    extract::FromRequestParts,
    http::{header::AUTHORIZATION, request::Parts},
};
use uuid::Uuid;

use crate::{
    http::error::AppError,
    modules::{auth::token::decode_access_token, database_error},
    state::AppState,
};

#[derive(Debug, Clone, Copy)]
pub struct AuthUser {
    pub user_id: Uuid,
    pub session_id: Uuid,
}

impl FromRequestParts<AppState> for AuthUser {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let header = parts
            .headers
            .get(AUTHORIZATION)
            .and_then(|value| value.to_str().ok())
            .ok_or_else(unauthorized)?;

        let (_, token) = header
            .split_once(' ')
            .filter(|(scheme, token)| scheme.eq_ignore_ascii_case("bearer") && !token.is_empty())
            .ok_or_else(unauthorized)?;

        let claims = decode_access_token(&state.auth, token)?;
        let user_id = Uuid::parse_str(&claims.sub).map_err(|_| unauthorized())?;
        let session_id = Uuid::parse_str(&claims.sid).map_err(|_| unauthorized())?;

        let active = sqlx::query_scalar::<_, bool>(
            r#"
            SELECT EXISTS (
                SELECT 1
                FROM sessions
                WHERE id = $1
                  AND user_id = $2
                  AND revoked_at IS NULL
                  AND expires_at > now()
            )
            "#,
        )
        .bind(session_id)
        .bind(user_id)
        .fetch_one(&state.pool)
        .await
        .map_err(|error| database_error("validate access session", error))?;

        if !active {
            return Err(AppError::unauthorized(
                "invalid_session",
                "The session is no longer valid.",
            ));
        }

        Ok(Self {
            user_id,
            session_id,
        })
    }
}

fn unauthorized() -> AppError {
    AppError::unauthorized(
        "missing_or_invalid_access_token",
        "A valid bearer access token is required.",
    )
}
