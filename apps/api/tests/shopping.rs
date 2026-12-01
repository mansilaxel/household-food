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
async fn shopping_list_generation_scales_aggregates_preserves_notes_and_completes(pool: PgPool) {
    let app = test_app(pool);
    let owner = register_user(&app, "shopper@example.com", "Shopper").await;
    let household = create_household(&app, &owner, "Home").await;

    // Look up Milk (volume) and Flour (mass).
    let (_, milk_list) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/ingredients?q=milk"),
        Some(&owner),
        None,
    )
    .await;
    let milk_id = milk_list.as_array().unwrap()[0]["id"].as_str().unwrap();

    // Create recipe: 2 servings uses 600 ml Milk.
    let (status, recipe) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/recipes"),
        Some(&owner),
        Some(json!({
            "title": "Pancakes",
            "servings": 2,
            "ingredients": [{ "ingredient_id": milk_id, "quantity": "600", "unit_code": "ml" }],
            "steps": ["Mix and cook."]
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let recipe_id = recipe["id"].as_str().unwrap();

    // Plan it twice in the week: 2 servings (600 ml) + 4 servings (1200 ml) => 1800 ml => 1.8 L!
    for (date, servings) in [("2026-12-07", 2), ("2026-12-09", 4)] {
        let (status, _) = send(
            &app,
            Method::POST,
            &format!("/api/v1/households/{household}/planned-meals"),
            Some(&owner),
            Some(json!({
                "meal_date": date,
                "recipe_id": recipe_id,
                "servings": servings
            })),
        )
        .await;
        assert_eq!(status, StatusCode::CREATED);
    }

    // Preview generation does not persist items.
    let (status, preview) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/generate"),
        Some(&owner),
        Some(json!({
            "from": "2026-12-07",
            "to": "2026-12-13",
            "preview": true
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(preview["preview"], true);
    assert_eq!(preview["items"][0]["quantity"], "1.8");
    assert_eq!(preview["items"][0]["unit_code"], "l");
    assert_eq!(preview["items"][0]["action"], "add");

    let (_, empty_list) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/shopping-list"),
        Some(&owner),
        None,
    )
    .await;
    assert!(empty_list["items"].as_array().unwrap().is_empty());

    // Apply generation.
    let (status, generated) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/generate"),
        Some(&owner),
        Some(json!({
            "from": "2026-12-07",
            "to": "2026-12-13",
            "preview": false
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let items = generated["list"]["items"].as_array().unwrap();
    assert_eq!(items.len(), 1);
    let milk_item_id = items[0]["id"].as_str().unwrap();
    assert_eq!(items[0]["source"], "meal_plan");
    assert_eq!(items[0]["quantity"], "1.8");
    assert_eq!(items[0]["unit_code"], "l");

    // Add a manual note to the generated item; regenerating MUST preserve the note and not duplicate (SHOP-4, SHOP-5).
    let (status, _) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/shopping-list/items/{milk_item_id}"),
        Some(&owner),
        Some(json!({ "note": "Whole milk organic" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    let (status, regenerated) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/generate"),
        Some(&owner),
        Some(json!({
            "from": "2026-12-07",
            "to": "2026-12-13",
            "preview": false
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let regen_items = regenerated["list"]["items"].as_array().unwrap();
    assert_eq!(regen_items.len(), 1);
    assert_eq!(regen_items[0]["note"], "Whole milk organic");
    assert_eq!(regenerated["items"][0]["action"], "update");

    // Add a manual item, then complete the list -> returns fresh empty active list (SHOP-1, SHOP-7).
    let (status, manual) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/items"),
        Some(&owner),
        Some(json!({ "display_name": "Paper towels", "note": "2-pack" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(manual["source"], "manual");

    let old_list_id = regenerated["list"]["id"].as_str().unwrap().to_string();
    let (status, next_list) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/complete"),
        Some(&owner),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_ne!(next_list["id"].as_str().unwrap(), old_list_id);
    assert!(next_list["items"].as_array().unwrap().is_empty());
}

#[sqlx::test(migrations = "./migrations")]
async fn restricted_member_can_check_items_but_cannot_edit_or_complete(pool: PgPool) {
    let app = test_app(pool);
    let owner = register_user(&app, "sowner@example.com", "Owner").await;
    let restricted = register_user(&app, "srestricted@example.com", "Restricted").await;
    let household = create_household(&app, &owner, "Home").await;

    let (_, invite) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/invitations"),
        Some(&owner),
        Some(json!({ "role": "restricted" })),
    )
    .await;
    let (status, _) = send(
        &app,
        Method::POST,
        "/api/v1/invitations/accept",
        Some(&restricted),
        Some(json!({ "token": invite["token"].as_str().unwrap() })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    // Owner adds an item.
    let (status, item) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/items"),
        Some(&owner),
        Some(json!({ "display_name": "Coffee beans" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    let item_id = item["id"].as_str().unwrap();

    // Restricted CAN check/uncheck (D-003).
    let (status, checked) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/shopping-list/items/{item_id}"),
        Some(&restricted),
        Some(json!({ "is_checked": true })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(checked["is_checked"], true);

    // Restricted CANNOT edit item name, add, delete, or complete.
    let (status, _) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/shopping-list/items/{item_id}"),
        Some(&restricted),
        Some(json!({ "display_name": "Tea" })),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);

    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/items"),
        Some(&restricted),
        Some(json!({ "display_name": "Snacks" })),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);

    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/complete"),
        Some(&restricted),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN);
}

#[sqlx::test(migrations = "./migrations")]
async fn manual_items_auto_categorize_via_hints_ingredients_and_household_learning(pool: PgPool) {
    let app = test_app(pool);
    let owner = register_user(&app, "catowner@example.com", "Owner").await;
    let household = create_household(&app, &owner, "Home").await;

    // Non-food hint in Dutch ("WC-papier") -> household_cleaning.
    let (status, wc) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/items"),
        Some(&owner),
        Some(json!({ "display_name": "WC-papier" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(wc["category_code"], "household_cleaning");

    // Soft ingredient match in French ("Tomates") -> produce (mapped from vegetables).
    let (status, tomatoes) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/items"),
        Some(&owner),
        Some(json!({ "display_name": "Tomates" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(tomatoes["category_code"], "produce");
    assert!(tomatoes["ingredient_id"].is_null());

    // Unknown local brand ("Speculoos Spread") starts in other, then user moves it to baking.
    let (status, spread) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/items"),
        Some(&owner),
        Some(json!({ "display_name": "Speculoos Spread" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(spread["category_code"], "other");
    let spread_id = spread["id"].as_str().unwrap();

    let (status, moved) = send(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household}/shopping-list/items/{spread_id}"),
        Some(&owner),
        Some(json!({ "category_code": "baking" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(moved["category_code"], "baking");

    // Complete list, then re-add "speculoos spread" -> household memory puts it straight in baking!
    let (status, _) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/complete"),
        Some(&owner),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);

    let (status, learned) = send(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household}/shopping-list/items"),
        Some(&owner),
        Some(json!({ "display_name": "speculoos spread" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(learned["category_code"], "baking");

    // Suggestions merge household defaults, ingredients ("kip" -> chicken), and hints ("wc").
    let (status, kip) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/shopping-list/suggestions?q=kip"),
        Some(&owner),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    let kip_arr = kip.as_array().unwrap();
    assert!(!kip_arr.is_empty());
    assert!(kip_arr.iter().any(|s| s["category_code"] == "meat_poultry"));

    let (status, wc_sugg) = send(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household}/shopping-list/suggestions?q=wc"),
        Some(&owner),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert!(
        wc_sugg
            .as_array()
            .unwrap()
            .iter()
            .any(|s| s["category_code"] == "household_cleaning")
    );
}
