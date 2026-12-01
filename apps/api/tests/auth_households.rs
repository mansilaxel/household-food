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

async fn request(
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

async fn register(app: &Router, email: &str, display_name: &str, password: &str) -> Value {
    let (status, body) = request(
        app,
        Method::POST,
        "/api/v1/auth/register",
        None,
        Some(json!({
            "email": email,
            "display_name": display_name,
            "password": password,
        })),
    )
    .await;

    assert_eq!(status, StatusCode::CREATED, "{body}");
    body
}

async fn create_household(app: &Router, token: &str, name: &str) -> Value {
    let (status, body) = request(
        app,
        Method::POST,
        "/api/v1/households",
        Some(token),
        Some(json!({ "name": name })),
    )
    .await;

    assert_eq!(status, StatusCode::CREATED, "{body}");
    body
}

#[sqlx::test(migrations = "./migrations")]
async fn auth_tokens_rotate_and_reuse_revokes_the_family(pool: PgPool) {
    let app = test_app(pool);

    let registered = register(
        &app,
        "alice@example.com",
        "Alice",
        "correct horse battery staple",
    )
    .await;
    let access = registered["access_token"].as_str().expect("access token");
    let refresh = registered["refresh_token"].as_str().expect("refresh token");

    let (status, me) = request(&app, Method::GET, "/api/v1/me", Some(access), None).await;
    assert_eq!(status, StatusCode::OK, "{me}");
    assert_eq!(me["email"], "alice@example.com");

    let (status, rotated) = request(
        &app,
        Method::POST,
        "/api/v1/auth/refresh",
        None,
        Some(json!({ "refresh_token": refresh })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{rotated}");

    let new_access = rotated["access_token"].as_str().expect("new access token");

    let (status, body) = request(
        &app,
        Method::POST,
        "/api/v1/auth/refresh",
        None,
        Some(json!({ "refresh_token": refresh })),
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    assert_eq!(body["code"], "invalid_refresh_token");

    let (status, body) = request(&app, Method::GET, "/api/v1/me", Some(new_access), None).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    assert_eq!(body["code"], "invalid_session");
}

#[sqlx::test(migrations = "./migrations")]
async fn households_enforce_membership_roles_and_invitations(pool: PgPool) {
    let app = test_app(pool);

    let owner = register(
        &app,
        "owner@example.com",
        "Owner",
        "correct horse battery staple",
    )
    .await;
    let member = register(
        &app,
        "member@example.com",
        "Member",
        "correct horse battery staple",
    )
    .await;
    let restricted = register(
        &app,
        "restricted@example.com",
        "Restricted",
        "correct horse battery staple",
    )
    .await;

    let owner_token = owner["access_token"].as_str().expect("owner token");
    let member_token = member["access_token"].as_str().expect("member token");
    let restricted_token = restricted["access_token"]
        .as_str()
        .expect("restricted token");
    let member_id = member["user"]["id"].as_str().expect("member id");
    let restricted_id = restricted["user"]["id"].as_str().expect("restricted id");

    let household = create_household(&app, owner_token, "Home").await;
    let household_id = household["id"].as_str().expect("household id");
    assert_eq!(household["role"], "owner");
    assert_eq!(household["tracking_mode"], "plan_only");

    let (status, body) = request(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household_id}"),
        Some(member_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND, "{body}");

    let (status, invitation) = request(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household_id}/invitations"),
        Some(owner_token),
        Some(json!({ "role": "member" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{invitation}");
    let invitation_token = invitation["token"].as_str().expect("invitation token");

    let (status, accepted) = request(
        &app,
        Method::POST,
        "/api/v1/invitations/accept",
        Some(member_token),
        Some(json!({ "token": invitation_token })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{accepted}");
    assert_eq!(accepted["household"]["role"], "member");

    let (status, body) = request(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household_id}/invitations"),
        Some(member_token),
        Some(json!({ "role": "restricted" })),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN, "{body}");
    assert_eq!(body["code"], "invite_not_allowed");

    let (status, updated) = request(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household_id}"),
        Some(owner_token),
        Some(json!({ "allow_member_invites": true })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{updated}");

    let (status, invitation) = request(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household_id}/invitations"),
        Some(member_token),
        Some(json!({ "role": "restricted" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{invitation}");

    let (status, accepted) = request(
        &app,
        Method::POST,
        "/api/v1/invitations/accept",
        Some(restricted_token),
        Some(json!({ "token": invitation["token"] })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{accepted}");
    assert_eq!(accepted["member"]["role"], "restricted");

    let (status, body) = request(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household_id}/invitations"),
        Some(restricted_token),
        Some(json!({ "role": "member" })),
    )
    .await;
    assert_eq!(status, StatusCode::FORBIDDEN, "{body}");

    let (status, changed) = request(
        &app,
        Method::PATCH,
        &format!("/api/v1/households/{household_id}/members/{member_id}"),
        Some(owner_token),
        Some(json!({ "role": "restricted" })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{changed}");
    assert_eq!(changed["role"], "restricted");

    let (status, body) = request(
        &app,
        Method::DELETE,
        &format!("/api/v1/households/{household_id}/members/{restricted_id}"),
        Some(owner_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT, "{body}");

    let (status, body) = request(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household_id}"),
        Some(restricted_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND, "{body}");

    let (status, body) = request(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household_id}/ownership"),
        Some(owner_token),
        Some(json!({ "user_id": member_id })),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT, "{body}");

    let (status, body) = request(
        &app,
        Method::DELETE,
        &format!("/api/v1/households/{household_id}/membership"),
        Some(owner_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT, "{body}");

    let (status, body) = request(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household_id}"),
        Some(owner_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NOT_FOUND, "{body}");

    let (status, body) = request(
        &app,
        Method::DELETE,
        &format!("/api/v1/households/{household_id}/membership"),
        Some(member_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT, "{body}");
    assert_eq!(body["code"], "owner_must_transfer");
}

#[sqlx::test(migrations = "./migrations")]
async fn duplicate_registration_and_bad_login_are_safe(pool: PgPool) {
    let app = test_app(pool);

    register(
        &app,
        "duplicate@example.com",
        "First",
        "correct horse battery staple",
    )
    .await;

    let (status, body) = request(
        &app,
        Method::POST,
        "/api/v1/auth/register",
        None,
        Some(json!({
            "email": "DUPLICATE@example.com",
            "display_name": "Second",
            "password": "correct horse battery staple",
        })),
    )
    .await;
    assert_eq!(status, StatusCode::CONFLICT);
    assert_eq!(body["code"], "email_in_use");

    let (status, body) = request(
        &app,
        Method::POST,
        "/api/v1/auth/login",
        None,
        Some(json!({
            "email": "duplicate@example.com",
            "password": "wrong password",
        })),
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED);
    assert_eq!(body["code"], "invalid_credentials");
    assert_eq!(body["detail"], "Email or password is incorrect.");
}

#[sqlx::test(migrations = "./migrations")]
async fn recovery_codes_reset_password_and_revoke_all_sessions(pool: PgPool) {
    let app = test_app(pool);

    let registered = register(
        &app,
        "recover@example.com",
        "Recover",
        "initial password 1234",
    )
    .await;
    let access = registered["access_token"].as_str().expect("access token");

    let (status, first_batch) = request(
        &app,
        Method::POST,
        "/api/v1/auth/recovery-codes/regenerate",
        Some(access),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{first_batch}");
    let first_code = first_batch["codes"][0]
        .as_str()
        .expect("first recovery code")
        .to_owned();

    // Regenerating invalidates previous codes.
    let (status, second_batch) = request(
        &app,
        Method::POST,
        "/api/v1/auth/recovery-codes/regenerate",
        Some(access),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{second_batch}");
    let active_code = second_batch["codes"][0]
        .as_str()
        .expect("second recovery code")
        .to_owned();

    let (status, body) = request(
        &app,
        Method::POST,
        "/api/v1/auth/recover",
        None,
        Some(json!({
            "email": "recover@example.com",
            "recovery_code": first_code,
            "new_password": "new stronger password 99",
        })),
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED, "{body}");
    assert_eq!(body["code"], "invalid_recovery_credentials");

    // Valid code works even without dashes / lowercase.
    let relaxed_code = active_code.replace('-', "").to_ascii_lowercase();
    let (status, body) = request(
        &app,
        Method::POST,
        "/api/v1/auth/recover",
        None,
        Some(json!({
            "email": "RECOVER@example.com",
            "recovery_code": relaxed_code,
            "new_password": "new stronger password 99",
        })),
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT, "{body}");

    // Existing session is immediately revoked.
    let (status, body) = request(&app, Method::GET, "/api/v1/me", Some(access), None).await;
    assert_eq!(status, StatusCode::UNAUTHORIZED, "{body}");
    assert_eq!(body["code"], "invalid_session");

    // Reusing the same recovery code fails.
    let (status, body) = request(
        &app,
        Method::POST,
        "/api/v1/auth/recover",
        None,
        Some(json!({
            "email": "recover@example.com",
            "recovery_code": active_code,
            "new_password": "another password 1234",
        })),
    )
    .await;
    assert_eq!(status, StatusCode::UNAUTHORIZED, "{body}");

    // New password works.
    let (status, login) = request(
        &app,
        Method::POST,
        "/api/v1/auth/login",
        None,
        Some(json!({
            "email": "recover@example.com",
            "password": "new stronger password 99",
        })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{login}");
}

#[sqlx::test(migrations = "./migrations")]
async fn auth_endpoints_enforce_rate_limiting(pool: PgPool) {
    let limiter = household_food_api::http::rate_limit::RateLimiter::new(
        2,
        std::time::Duration::from_secs(60),
    );
    let app = router(AppState::new(pool, AuthConfig::for_tests()).with_rate_limiter(limiter));

    for _ in 0..2 {
        let (status, _) = request(
            &app,
            Method::POST,
            "/api/v1/auth/login",
            None,
            Some(json!({
                "email": "nobody@example.com",
                "password": "wrong password 1234",
            })),
        )
        .await;
        assert_eq!(status, StatusCode::UNAUTHORIZED);
    }

    let (status, body) = request(
        &app,
        Method::POST,
        "/api/v1/auth/login",
        None,
        Some(json!({
            "email": "nobody@example.com",
            "password": "wrong password 1234",
        })),
    )
    .await;
    assert_eq!(status, StatusCode::TOO_MANY_REQUESTS, "{body}");
    assert_eq!(body["code"], "rate_limited");
}

#[sqlx::test(migrations = "./migrations")]
async fn owner_can_list_and_revoke_pending_invitations(pool: PgPool) {
    let app = test_app(pool);
    let owner = register(
        &app,
        "inviter@example.com",
        "Inviter",
        "correct horse battery staple",
    )
    .await;
    let owner_token = owner["access_token"].as_str().expect("owner token");
    let household = create_household(&app, owner_token, "Pantry").await;
    let household_id = household["id"].as_str().expect("household id");

    let (status, created) = request(
        &app,
        Method::POST,
        &format!("/api/v1/households/{household_id}/invitations"),
        Some(owner_token),
        Some(json!({ "role": "member" })),
    )
    .await;
    assert_eq!(status, StatusCode::CREATED, "{created}");
    let invitation_id = created["id"].as_str().expect("invitation id");

    let (status, listed) = request(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household_id}/invitations"),
        Some(owner_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{listed}");
    assert_eq!(listed.as_array().expect("array").len(), 1);
    assert_eq!(listed[0]["id"], invitation_id);

    let (status, _) = request(
        &app,
        Method::DELETE,
        &format!("/api/v1/households/{household_id}/invitations/{invitation_id}"),
        Some(owner_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::NO_CONTENT);

    let (status, listed_after) = request(
        &app,
        Method::GET,
        &format!("/api/v1/households/{household_id}/invitations"),
        Some(owner_token),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK, "{listed_after}");
    assert_eq!(listed_after.as_array().expect("array").len(), 0);
}
