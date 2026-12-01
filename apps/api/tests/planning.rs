use axum::{
    Router,
    body::Body,
    http::{Method, Request, StatusCode, header},
};
use household_food_api::{http::router, modules::auth::config::AuthConfig, state::AppState};
use http_body_util::BodyExt;
use serde_json::{Value, json};
use sqlx::PgPool;
use tower::ServiceExt;

fn test_app(pool: PgPool) -> Router {
    router(AppState::new(pool, AuthConfig::for_tests()))
}

async fn send(
    app: &Router,
    method: Method,
    uri: &str,
    token: Option<&str>,
    body: Option<Value>,
) -> (StatusCode, Value) {
    let mut builder = Request::builder().method(method).uri(uri);
    if let Some(token) = token {
        builder = builder.header(header::AUTHORIZATION, format!("Bearer {token}"));
    }
    let body = match body {
        Some(body) => {
            builder = builder.header(header::CONTENT_TYPE, "application/json");
            Body::from(serde_json::to_vec(&body).expect("serialize request body"))
        }
        None => Body::empty(),
    };

    let response = app
        .clone()
        .oneshot(builder.body(body).expect("build request"))
        .await
        .expect("router should respond");

    let status = response.status();
    let bytes = response
        .into_body()
        .collect()
        .await
        .expect("read response body")
        .to_bytes();

    let value = if bytes.is_empty() {
        Value::Null
    } else {
        serde_json::from_slice(&bytes).expect("response body should be JSON")
    };

    (status, value)
}

async fn register_user(app: &Router, email: &str, name: &str) -> String {
    let (status, body) = send(
        app,
        Method::POST,
        "/api/v1/auth/register",
        None,
        Some(json!({
            "email": email,
            "display_name": name,
            "password": "correct horse battery staple"
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    body["access_token"].as_str().unwrap().to_string()
}

async fn create_household(app: &Router, token: &str, name: &str) -> String {
    let (status, body) = send(
        app,
        Method::POST,
        "/api/v1/households",
        Some(token),
        Some(json!({ "name": name, "timezone": "Europe/Brussels" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    body["id"].as_str().unwrap().to_string()
}

#[sqlx::test(migrations = "./migrations")]
async fn meal_plan_lifecycle_leftovers_and_version_pinning(pool: PgPool) {
    let app = test_app(pool.clone());
    let owner = register_user(&app, "planner@example.com", "Owner").await;
    let household = create_household(&app, &owner, "Home").await;

    // Fetch a global ingredient (Eggs) to create a recipe.
    let (status, ingredients) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/ingredients?q=egg"),
        Some(&owner),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let egg_id = ingredients.as_array().unwrap()[0]["id"].as_str().unwrap();

    // Create a recipe v1.
    let (status, recipe_v1) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/recipes"),
        Some(&owner),
        Some(json!({
            "title": "Omelette",
            "servings": 2,
            "ingredients": [{ "ingredient_id": egg_id, "quantity": "3", "unit_code": "pcs" }],
            "steps": ["Whisk and fry."]
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let recipe_id = recipe_v1["id"].as_str().unwrap();
    let v1_id = recipe_v1["current_version_id"].as_str().unwrap();

    // Plan the recipe on Monday 2026-12-07.
    let (status, planned) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/planned-meals"),
        Some(&owner),
        Some(json!({
            "meal_date": "2026-12-07",
            "meal_family_code": "dinner",
            "recipe_id": recipe_id,
            "servings": 4
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let meal_id = planned["id"].as_str().unwrap();
    assert_eq!(planned["recipe_version_id"].as_str().unwrap(), v1_id);
    assert_eq!(planned["title"], "Omelette");
    assert_eq!(planned["status"], "planned");

    // Edit recipe -> v2; planned meal MUST stay pinned to v1 (PLAN-7).
    let (status, recipe_v2) = send(
        &app,
        Method::PUT,
        &format!("/api/v1/households/{household}/recipes/{recipe_id}"),
        Some(&owner),
        Some(json!({
            "title": "Fancy Omelette",
            "servings": 2,
            "ingredients": [{ "ingredient_id": egg_id, "quantity": "4", "unit_code": "pcs" }],
            "steps": ["Whisk gently and fold."]
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_ne!(recipe_v2["current_version_id"].as_str().unwrap(), v1_id);

    // Transition planned -> cooking -> cooked with 2 leftover portions.
    let (status, cooking) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/planned-meals/{meal_id}"),
        Some(&owner),
        Some(json!({ "status": "cooking" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(cooking["status"], "cooking");
    assert!(cooking["prepared_meal_id"].is_null());

    let (status, cooked) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/planned-meals/{meal_id}"),
        Some(&owner),
        Some(json!({
            "status": "cooked",
            "leftover_portions": "2",
            "leftover_storage_location": "fridge",
            "leftover_use_by": "2026-12-09"
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(cooked["status"], "cooked");
    assert_eq!(cooked["recipe_version_id"].as_str().unwrap(), v1_id);
    let prepared_id = cooked["prepared_meal_id"].as_str().unwrap().to_string();

    // Idempotent retry of cooked keeps the same prepared_meal_id (PLAN-5).
    let (status, cooked_again) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/planned-meals/{meal_id}"),
        Some(&owner),
        Some(json!({ "status": "cooked" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(
        cooked_again["prepared_meal_id"].as_str().unwrap(),
        prepared_id
    );

    // Deleting a cooked meal is forbidden (PLAN-7).
    let (status, body) = send(
        &app,
        Method::DELETE,
        &format!("/api/v1/households/{household}/planned-meals/{meal_id}"),
        Some(&owner),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(body["code"], "cannot_delete_cooked_meal");

    // Leftover appears and can be marked consumed.
    let (status, leftovers) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/leftovers"),
        Some(&owner),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(leftovers.as_array().unwrap().len(), 1);
    let leftover_id = leftovers[0]["id"].as_str().unwrap();
    assert_eq!(leftovers[0]["title"], "Omelette");

    let (status, consumed) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/leftovers/{leftover_id}"),
        Some(&owner),
        Some(json!({ "status": "consumed" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(consumed["status"], "consumed");

    // Ad-hoc meal skipped -> terminal (PLAN-4).
    let (status, adhoc) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/planned-meals"),
        Some(&owner),
        Some(json!({
            "meal_date": "2026-12-08",
            "title": "Takeout pizza",
            "servings": 2
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let adhoc_id = adhoc["id"].as_str().unwrap();

    let (status, skipped) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/planned-meals/{adhoc_id}"),
        Some(&owner),
        Some(json!({ "status": "skipped" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(skipped["status"], "skipped");

    let (status, invalid) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/planned-meals/{adhoc_id}"),
        Some(&owner),
        Some(json!({ "status": "cooked" })),
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(invalid["code"], "invalid_state_transition");

    // Fetch meal plan for the week returns both meals.
    let (status, plan) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/meal-plan?from=2026-12-07&to=2026-12-13"),
        Some(&owner),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(plan["meals"].as_array().unwrap().len(), 2);
}

#[sqlx::test(migrations = "./migrations")]
async fn planning_enforces_roles_and_tenant_isolation(pool: PgPool) {
    let app = test_app(pool);
    let owner = register_user(&app, "powner@example.com", "Owner").await;
    let restricted = register_user(&app, "prestricted@example.com", "Restricted").await;
    let outsider = register_user(&app, "poutsider@example.com", "Outsider").await;
    let household = create_household(&app, &owner, "Family").await;

    // Invite restricted member.
    let (status, invite) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/invitations"),
        Some(&owner),
        Some(json!({ "role": "restricted" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let (status, _) = send(
        &app,
        Method::POST,
        "/api/v1/invitations/accept",
        Some(&restricted),
        Some(json!({ "token": invite["token"].as_str().unwrap() })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    // Restricted can view meal plan, cannot create planned meals.
    let (status, _) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/meal-plan"),
        Some(&restricted),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/planned-meals"),
        Some(&restricted),
        Some(json!({ "meal_date": "2026-12-07", "title": "Soup" })),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);

    // Outsider cannot view meal plan (404 to avoid leaking household existence).
    let (status, _) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/meal-plan"),
        Some(&outsider),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND);
}
