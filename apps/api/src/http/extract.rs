use std::fmt::Display;

use axum::{
    Json,
    extract::{FromRequest, FromRequestParts, Path, Request},
    http::{StatusCode, request::Parts},
};
use serde::de::DeserializeOwned;

use crate::http::error::AppError;

pub struct ApiJson<T>(pub T);

impl<T, S> FromRequest<S> for ApiJson<T>
where
    T: DeserializeOwned,
    S: Send + Sync,
{
    type Rejection = AppError;

    async fn from_request(req: Request, state: &S) -> Result<Self, Self::Rejection> {
        let Json(value) = Json::<T>::from_request(req, state)
            .await
            .map_err(|rejection| json_rejection(rejection.status(), rejection.body_text()))?;

        Ok(Self(value))
    }
}

pub struct ApiPath<T>(pub T);

impl<T, S> FromRequestParts<S> for ApiPath<T>
where
    T: DeserializeOwned + Send,
    S: Send + Sync,
{
    type Rejection = AppError;

    async fn from_request_parts(parts: &mut Parts, state: &S) -> Result<Self, Self::Rejection> {
        let Path(value) = Path::<T>::from_request_parts(parts, state)
            .await
            .map_err(|_| AppError::bad_request("invalid_path", "The request path is invalid."))?;

        Ok(Self(value))
    }
}

fn json_rejection(status: StatusCode, detail: impl Display) -> AppError {
    if status == StatusCode::UNSUPPORTED_MEDIA_TYPE {
        AppError::bad_request(
            "unsupported_media_type",
            "Content-Type must be application/json.",
        )
    } else {
        AppError::bad_request("invalid_json", format!("Invalid JSON body: {detail}"))
    }
}
