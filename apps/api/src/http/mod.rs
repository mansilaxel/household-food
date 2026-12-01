use std::time::Duration;

use axum::{
    Router,
    body::Body,
    http::{Request, StatusCode, header::HeaderName},
};
use tower::ServiceBuilder;
use tower_http::{
    limit::RequestBodyLimitLayer,
    request_id::{MakeRequestUuid, PropagateRequestIdLayer, SetRequestIdLayer},
    timeout::TimeoutLayer,
    trace::{DefaultOnRequest, DefaultOnResponse, TraceLayer},
};
use tracing::Level;

use crate::{modules, state::AppState};

pub mod error;
pub mod extract;
pub mod health;
pub mod locale;
pub mod rate_limit;

const REQUEST_TIMEOUT: Duration = Duration::from_secs(30);
const MAX_BODY_BYTES: usize = 1024 * 1024;

pub fn router(state: AppState) -> Router {
    let request_id_header = HeaderName::from_static("x-request-id");
    let span_request_id_header = request_id_header.clone();

    let trace = TraceLayer::new_for_http()
        .make_span_with(move |request: &Request<Body>| {
            let request_id = request
                .headers()
                .get(&span_request_id_header)
                .and_then(|value| value.to_str().ok())
                .unwrap_or("-");

            tracing::info_span!(
                "http_request",
                request_id = %request_id,
                method = %request.method(),
                path = %request.uri().path(),
            )
        })
        .on_request(DefaultOnRequest::new().level(Level::INFO))
        .on_response(DefaultOnResponse::new().level(Level::INFO));

    let api = Router::new()
        .merge(modules::auth::http::routes())
        .merge(modules::households::http::routes())
        .merge(modules::catalog::http::routes())
        .merge(modules::recipes::http::routes())
        .merge(modules::planning::http::routes())
        .merge(modules::shopping::http::routes());

    Router::new()
        .merge(health::routes())
        .nest("/api/v1", api)
        .fallback(not_found)
        .with_state(state)
        .layer(
            ServiceBuilder::new()
                .layer(SetRequestIdLayer::new(
                    request_id_header.clone(),
                    MakeRequestUuid,
                ))
                .layer(trace)
                .layer(PropagateRequestIdLayer::new(request_id_header))
                .layer(TimeoutLayer::with_status_code(
                    StatusCode::REQUEST_TIMEOUT,
                    REQUEST_TIMEOUT,
                ))
                .layer(RequestBodyLimitLayer::new(MAX_BODY_BYTES)),
        )
}

async fn not_found() -> error::AppError {
    error::AppError::not_found("The requested resource does not exist.")
}
