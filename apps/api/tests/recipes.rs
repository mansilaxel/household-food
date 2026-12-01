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

async fn request_lang(
    app: &Router,
    method: Method,
    uri: &str,
    token: Option<&str>,
    accept_lang: Option<&str>,
    body: Option<Value>,
) -> (StatusCode, Value) {
    let mut builder = Request::builder().method(method).uri(uri);

    if let Some(token) = token {
        builder = builder.header(header::AUTHORIZATION, format!("Bearer {token}"));
    }
    if let Some(lang) = accept_lang {
        builder = builder.header(header::ACCEPT_LANGUAGE, lang);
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

async fn register_and_create_household(app: &Router, email: &str, name: &str) -> (String, String) {
    let (status, auth) = request_lang(
        app,
        Method::POST,
        "/api/v1/auth/register",
        None,
        None,
        Some(json!({
            "email": email,
            "display_name": name,
            "password": "correct horse battery staple",
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{auth}");
    let token = auth["access_token"].as_str().expect("token").to_owned();

    let (status, household) = request_lang(
        app,
        Method::POST,
        "/api/v1/households",
        Some(&token),
        None,
        Some(json!({ "name": format!("{name}'s Home") })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{household}");
    let household_id = household["id"].as_str().expect("household id").to_owned();

    (token, household_id)
}

#[sqlx::test(migrations = "./migrations")]
async fn catalog_is_localized_and_local_ingredients_stay_household_scoped(pool: PgPool) {
    let app = test_app(pool);
    let (token_a, hh_a) = register_and_create_household(&app, "a@example.com", "Alice").await;
    let (token_b, hh_b) = register_and_create_household(&app, "b@example.com", "Bob").await;

    // Metadata localized in Dutch and French.
    let (status, nl_meta) = request_lang(
        &app,
        Method::GET,
        "/api/v1/catalog/metadata",
        Some(&token_a),
        Some("nl-BE,nl;q=0.9"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{nl_meta}");
    let allergens = nl_meta["allergens"].as_array().expect("allergens");
    assert_eq!(allergens.len(), 14);
    assert!(
        allergens
            .iter()
            .any(|a| a["code"] == "milk" && a["name"] == "Melk")
    );

    let (status, fr_meta) = request_lang(
        &app,
        Method::GET,
        "/api/v1/catalog/metadata",
        Some(&token_a),
        Some("fr-FR"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{fr_meta}");
    assert!(
        fr_meta["allergens"]
            .as_array()
            .expect("allergens")
            .iter()
            .any(|a| a["code"] == "eggs" && a["name"] == "Œufs")
    );

    // Search global ingredients in Dutch ("witloof" -> Belgian endive).
    let (status, nl_ings) = request_lang(
        &app,
        Method::GET,
        &format!("/api/v1/households/{hh_a}/ingredients?q=witloof"),
        Some(&token_a),
        Some("nl"),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{nl_ings}");
    assert_eq!(nl_ings[0]["name"], "Witloof");
    assert_eq!(nl_ings[0]["is_local"], false);

    // Create household-local ingredient in household A.
    let (status, local_ing) = request_lang(
        &app,
        Method::POST,
        &format!("/api/v1/households/{hh_a}/ingredients"),
        Some(&token_a),
        None,
        Some(json!({
            "name": "Grandma's Secret Spice",
            "category_code": "herbs_spices",
            "default_unit_code": "g",
            "allergens": ["mustard"],
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{local_ing}");
    assert_eq!(local_ing["is_local"], true);
    let local_ing_id = local_ing["id"].as_str().expect("local ingredient id");

    // Household B must NOT see household A's local ingredient or use it in a recipe (TEN-6).
    let (status, b_ings) = request_lang(
        &app,
        Method::GET,
        &format!("/api/v1/households/{hh_b}/ingredients?q=Grandma"),
        Some(&token_b),
        None,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{b_ings}");
    assert_eq!(b_ings.as_array().expect("array").len(), 0);

    let (status, cross_err) = request_lang(
        &app,
        Method::POST,
        &format!("/api/v1/households/{hh_b}/recipes"),
        Some(&token_b),
        None,
        Some(json!({
            "title": "Stolen Spice",
            "servings": 2,
            "ingredients": [{
                "ingredient_id": local_ing_id,
                "quantity": "10",
                "unit_code": "g",
            }],
            "steps": ["Mix it."],
        })),
    )
    .await;
    assert_eq!(status, StatusCode::UNPROCESSABLE_ENTITY, "{cross_err}");
    assert_eq!(cross_err["code"], "invalid_ingredient");
}

#[sqlx::test(migrations = "./migrations")]
async fn recipes_version_immutably_enforce_units_and_flag_allergen_conflicts(pool: PgPool) {
    let app = test_app(pool);
    let (token, hh_id) = register_and_create_household(&app, "chef@example.com", "Chef").await;

    // Look up global milk and onion IDs.
    let (_, milk_list) = request_lang(
        &app,
        Method::GET,
        &format!("/api/v1/households/{hh_id}/ingredients?q=milk"),
        Some(&token),
        Some("en"),
        None,
    )
    .await;
    let milk_id = milk_list
        .as_array()
        .expect("array")
        .iter()
        .find(|i| i["name"] == "Milk")
        .expect("Milk")["id"]
        .as_str()
        .expect("milk id")
        .to_owned();

    let (_, onion_list) = request_lang(
        &app,
        Method::GET,
        &format!("/api/v1/households/{hh_id}/ingredients?q=onion"),
        Some(&token),
        Some("en"),
        None,
    )
    .await;
    let onion_id = onion_list
        .as_array()
        .expect("array")
        .iter()
        .find(|i| i["name"] == "Onion")
        .expect("Onion")["id"]
        .as_str()
        .expect("onion id")
        .to_owned();

    // Unit dimension mismatch (milk is volume, g is mass) -> 422.
    let (status, bad_unit) = request_lang(
        &app,
        Method::POST,
        &format!("/api/v1/households/{hh_id}/recipes"),
        Some(&token),
        None,
        Some(json!({
            "title": "Bad Unit Soup",
            "servings": 2,
            "ingredients": [{
                "ingredient_id": milk_id,
                "quantity": "200",
                "unit_code": "g",
            }],
            "steps": ["Heat."],
        })),
    )
    .await;
    assert_eq!(status, StatusCode::UNPROCESSABLE_ENTITY, "{bad_unit}");
    assert_eq!(bad_unit["code"], "incompatible_unit_dimension");

    // Create recipe v1 with milk (derived allergen: milk) + explicit may_contain: nuts.
    let (status, created) = request_lang(
        &app,
        Method::POST,
        &format!("/api/v1/households/{hh_id}/recipes"),
        Some(&token),
        Some("nl"),
        Some(json!({
            "title": "Creamy Onion Soup",
            "servings": 4,
            "prep_minutes": 10,
            "cook_minutes": 25,
            "cuisine_code": "french",
            "meal_family_code": "dinner",
            "ingredients": [
                { "ingredient_id": milk_id, "quantity": "250.5", "unit_code": "ml" },
                { "ingredient_id": onion_id, "quantity": "2", "unit_code": "pcs", "preparation_note": "sliced" }
            ],
            "steps": ["Slice onions.", "Simmer with milk."],
            "diets": ["vegetarian"],
            "tags": ["cozy", "weeknight"],
            "may_contain_allergens": ["nuts"],
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{created}");
    assert_eq!(created["version_number"], 1);
    assert_eq!(created["derived_allergens"], json!(["milk"]));
    assert_eq!(created["may_contain_allergens"], json!(["nuts"]));
    assert_eq!(created["ingredients"][0]["ingredient_name"], "Melk");
    assert_eq!(created["has_allergen_conflict"], false);

    let recipe_id = created["id"].as_str().expect("recipe id").to_owned();
    let v1_id = created["current_version_id"]
        .as_str()
        .expect("v1 id")
        .to_owned();

    // Declare milk as a hard allergen for this member.
    let (status, profile) = request_lang(
        &app,
        Method::PUT,
        &format!("/api/v1/households/{hh_id}/dietary-profile"),
        Some(&token),
        None,
        Some(json!({
            "allergens": ["milk"],
            "diets": [{ "diet_code": "vegetarian", "is_hard": false }],
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{profile}");
    assert_eq!(profile["household_allergens"], json!(["milk"]));

    // Listing recipes flags allergen conflict, and safe_only=true excludes it!
    let (status, all_recipes) = request_lang(
        &app,
        Method::GET,
        &format!("/api/v1/households/{hh_id}/recipes"),
        Some(&token),
        None,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{all_recipes}");
    assert_eq!(all_recipes[0]["has_allergen_conflict"], true);
    assert_eq!(all_recipes[0]["conflicting_allergens"], json!(["milk"]));

    let (status, safe_recipes) = request_lang(
        &app,
        Method::GET,
        &format!("/api/v1/households/{hh_id}/recipes?safe_only=true"),
        Some(&token),
        None,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{safe_recipes}");
    assert_eq!(safe_recipes.as_array().expect("array").len(), 0);

    // Editing creates immutable v2 without mutating v1 (REC-1, REC-7).
    let (status, updated) = request_lang(
        &app,
        Method::PUT,
        &format!("/api/v1/households/{hh_id}/recipes/{recipe_id}"),
        Some(&token),
        None,
        Some(json!({
            "title": "Dairy-Free Onion Soup",
            "servings": 4,
            "ingredients": [
                { "ingredient_id": onion_id, "quantity": "3", "unit_code": "pcs" }
            ],
            "steps": ["Caramelize onions.", "Simmer in water."],
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{updated}");
    assert_eq!(updated["version_number"], 2);
    assert_ne!(updated["current_version_id"], v1_id);
    assert_eq!(updated["has_allergen_conflict"], false);

    let (status, versions) = request_lang(
        &app,
        Method::GET,
        &format!("/api/v1/households/{hh_id}/recipes/{recipe_id}/versions"),
        Some(&token),
        None,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{versions}");
    assert_eq!(versions.as_array().expect("versions").len(), 2);
    assert_eq!(versions[0]["version_number"], 2);
    assert_eq!(versions[1]["version_number"], 1);
    assert_eq!(versions[1]["title"], "Creamy Onion Soup");

    // Archive removes it from active list.
    let (status, _) = request_lang(
        &app,
        Method::DELETE,
        &format!("/api/v1/households/{hh_id}/recipes/{recipe_id}"),
        Some(&token),
        None,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);

    let (status, after_archive) = request_lang(
        &app,
        Method::GET,
        &format!("/api/v1/households/{hh_id}/recipes"),
        Some(&token),
        None,
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{after_archive}");
    assert_eq!(after_archive.as_array().expect("array").len(), 0);
}
