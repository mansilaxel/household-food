use axum::{
    body::Body,
    http::{Request, StatusCode, header},
    response::Response,
};
use household_food_api::{http::router, modules::auth::config::AuthConfig, state::AppState};
use http_body_util::BodyExt;
use sqlx::PgPool;
use tower::ServiceExt;

fn lazy_state() -> AppState {
    let pool = PgPool::connect_lazy("postgres://unused:unused@127.0.0.1:1/unused")
        .expect("lazy test pool URL should be valid");
    AppState::new(pool, AuthConfig::for_tests())
}

async fn json_body(response: Response) -> serde_json::Value {
    let bytes = response
        .into_body()
        .collect()
        .await
        .expect("read response body")
        .to_bytes();
    serde_json::from_slice(&bytes).expect("response body should be JSON")
}

#[tokio::test]
async fn liveness_is_available_without_database() {
    let app = router(lazy_state());

    let response = app
        .oneshot(
            Request::builder()
                .uri("/health/live")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::OK);

    let body = json_body(response).await;
    assert_eq!(body["status"], "ok");
    assert_eq!(body["service"], "household-food-api");
    assert_eq!(body["version"], env!("CARGO_PKG_VERSION"));
}

#[tokio::test]
async fn readiness_fails_closed_when_database_is_unreachable() {
    let app = router(lazy_state());

    let response = app
        .oneshot(
            Request::builder()
                .uri("/health/ready")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::SERVICE_UNAVAILABLE);

    let body = json_body(response).await;
    assert_eq!(body["status"], 503);
    assert_eq!(body["code"], "service_unavailable");
}

#[tokio::test]
async fn unknown_routes_return_problem_json() {
    let app = router(lazy_state());

    let response = app
        .oneshot(
            Request::builder()
                .uri("/missing")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::NOT_FOUND);
    assert_eq!(
        response
            .headers()
            .get(header::CONTENT_TYPE)
            .and_then(|value| value.to_str().ok()),
        Some("application/problem+json")
    );

    let body = json_body(response).await;
    assert_eq!(body["code"], "not_found");
    assert_eq!(body["status"], 404);
}

#[tokio::test]
async fn request_id_is_propagated() {
    let app = router(lazy_state());

    let response = app
        .oneshot(
            Request::builder()
                .uri("/health/live")
                .header("x-request-id", "test-request-id")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::OK);
    assert_eq!(
        response
            .headers()
            .get("x-request-id")
            .and_then(|value| value.to_str().ok()),
        Some("test-request-id")
    );
}
