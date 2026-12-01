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

    assert_eq!(phase, "3");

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

#[sqlx::test(migrations = false)]
async fn migration_0006_upgrades_populated_shopping_items_cleanly(pool: PgPool) {
    // Run migrations 1..=5 first, insert a real shopping item using an old
    // ingredient_categories code ('vegetables'), then run migration 6.
    for sql in [
        include_str!("../migrations/0001_bootstrap.sql"),
        include_str!("../migrations/0002_auth_households.sql"),
        include_str!("../migrations/0003_recovery_codes.sql"),
        include_str!("../migrations/0004_phase2_catalogs_recipes.sql"),
        include_str!("../migrations/0005_phase3_planning_shopping.sql"),
    ] {
        sqlx::raw_sql(sql)
            .execute(&pool)
            .await
            .expect("migrations 1..=5 should apply");
    }

    let user_id: uuid::Uuid = sqlx::query_scalar(
        "INSERT INTO users (email, display_name, password_hash) VALUES ('u@example.com', 'U', 'hash') RETURNING id",
    )
    .fetch_one(&pool)
    .await
    .unwrap();

    let household_id: uuid::Uuid = sqlx::query_scalar(
        "INSERT INTO households (name, timezone) VALUES ('Home', 'UTC') RETURNING id",
    )
    .fetch_one(&pool)
    .await
    .unwrap();

    let list_id: uuid::Uuid = sqlx::query_scalar(
        "INSERT INTO shopping_lists (household_id, status, created_by_user_id) VALUES ($1, 'active', $2) RETURNING id",
    )
    .bind(household_id)
    .bind(user_id)
    .fetch_one(&pool)
    .await
    .unwrap();

    sqlx::query(
        "INSERT INTO shopping_list_items (household_id, shopping_list_id, display_name, category_code) VALUES ($1, $2, 'Carrot', 'vegetables')",
    )
    .bind(household_id)
    .bind(list_id)
    .execute(&pool)
    .await
    .unwrap();

    sqlx::raw_sql(include_str!("../migrations/0006_shopping_categories.sql"))
        .execute(&pool)
        .await
        .expect("migration 6 should upgrade populated shopping_list_items");

    let remapped: String = sqlx::query_scalar(
        "SELECT category_code FROM shopping_list_items WHERE shopping_list_id = $1",
    )
    .bind(list_id)
    .fetch_one(&pool)
    .await
    .unwrap();
    assert_eq!(remapped, "produce");
}
