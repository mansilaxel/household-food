use std::time::Duration;

use axum::{Json, Router, extract::State, routing::get};
use serde::Serialize;

use crate::{http::error::AppError, state::AppState};

const SERVICE_NAME: &str = "household-food-api";
const DATABASE_READINESS_TIMEOUT: Duration = Duration::from_secs(2);

#[derive(Debug, Serialize)]
struct LivenessResponse {
    status: &'static str,
    service: &'static str,
    version: &'static str,
}

#[derive(Debug, Serialize)]
struct ReadinessResponse {
    status: &'static str,
    checks: ReadinessChecks,
}

#[derive(Debug, Serialize)]
struct ReadinessChecks {
    database: &'static str,
}

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/health", get(ready))
        .route("/health/live", get(live))
        .route("/health/ready", get(ready))
}

async fn live() -> Json<LivenessResponse> {
    Json(LivenessResponse {
        status: "ok",
        service: SERVICE_NAME,
        version: env!("CARGO_PKG_VERSION"),
    })
}

async fn ready(State(state): State<AppState>) -> Result<Json<ReadinessResponse>, AppError> {
    let query = sqlx::query_scalar::<_, i32>("SELECT 1").fetch_one(&state.pool);

    match tokio::time::timeout(DATABASE_READINESS_TIMEOUT, query).await {
        Ok(Ok(1)) => Ok(Json(ReadinessResponse {
            status: "ready",
            checks: ReadinessChecks { database: "ok" },
        })),
        Ok(Ok(value)) => {
            tracing::error!(value, "unexpected database readiness result");
            Err(AppError::service_unavailable(
                "database readiness check returned an unexpected result",
            ))
        }
        Ok(Err(error)) => {
            tracing::error!(%error, "database readiness check failed");
            Err(AppError::service_unavailable("database is not ready"))
        }
        Err(_) => {
            tracing::error!("database readiness check timed out");
            Err(AppError::service_unavailable(
                "database readiness check timed out",
            ))
        }
    }
}
