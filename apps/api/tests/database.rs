use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use household_food_api::{http::router, modules::auth::config::AuthConfig, state::AppState};
use sqlx::PgPool;
use tower::ServiceExt;

#[sqlx::test(migrations = "./migrations")]
async fn migrations_and_readiness_work(pool: PgPool) {
    let phase: String =
        sqlx::query_scalar("SELECT value FROM app_metadata WHERE key = 'schema_phase'")
            .fetch_one(&pool)
            .await
            .expect("bootstrap migration should create and populate app_metadata");

    assert_eq!(phase, "2");

    let app = router(AppState::new(pool, AuthConfig::for_tests()));
    let response = app
        .oneshot(
            Request::builder()
                .uri("/health/ready")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::OK);
}
