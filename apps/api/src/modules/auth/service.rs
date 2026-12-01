use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

use crate::{
    http::error::AppError,
    modules::{
        auth::{
            config::AuthConfig,
            dto::{
                AuthResponse, LoginRequest, RecoverPasswordRequest, RecoveryCodesResponse,
                RegisterRequest, UserResponse,
            },
            password::{hash_password, validate_password, verify_password},
            token::{
                generate_recovery_codes, hash_recovery_code, hash_refresh_token,
                issue_access_token, issue_refresh_token, normalize_recovery_code,
            },
            validation::{normalize_display_name, normalize_email},
        },
        database_error, is_unique_violation,
    },
};

#[derive(Debug, sqlx::FromRow)]
struct UserRecord {
    id: Uuid,
    email: String,
    display_name: String,
    created_at: DateTime<Utc>,
}

impl From<UserRecord> for UserResponse {
    fn from(user: UserRecord) -> Self {
        Self {
            id: user.id,
            email: user.email,
            display_name: user.display_name,
            created_at: user.created_at,
        }
    }
}

#[derive(Debug)]
pub struct AuthSession {
    pub user: UserResponse,
    pub access_token: String,
    pub access_expires_in: i64,
    pub refresh_token: String,
    pub refresh_expires_at: DateTime<Utc>,
}

impl From<AuthSession> for AuthResponse {
    fn from(session: AuthSession) -> Self {
        Self {
            user: session.user,
            token_type: "Bearer",
            access_token: session.access_token,
            access_expires_in: session.access_expires_in,
            refresh_token: session.refresh_token,
            refresh_expires_at: session.refresh_expires_at,
        }
    }
}

#[derive(Debug, sqlx::FromRow)]
struct RefreshSessionRecord {
    session_id: Uuid,
    user_id: Uuid,
    family_id: Uuid,
    expires_at: DateTime<Utc>,
    revoked_at: Option<DateTime<Utc>>,
    email: String,
    display_name: String,
    user_created_at: DateTime<Utc>,
}

pub async fn register(
    pool: &PgPool,
    config: &AuthConfig,
    input: RegisterRequest,
) -> Result<AuthSession, AppError> {
    let email = normalize_email(&input.email)?;
    let display_name = normalize_display_name(&input.display_name)?;
    validate_password(&input.password)?;

    let password_hash = hash_password(&input.password)?;
    let refresh = issue_refresh_token(config)?;
    let refresh_hash = hash_refresh_token(&refresh.token);
    let family_id = Uuid::new_v4();

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin registration transaction", error))?;

    let user = match sqlx::query_as::<_, UserRecord>(
        r#"
        INSERT INTO users (email, display_name, password_hash)
        VALUES ($1, $2, $3)
        RETURNING id, email, display_name, created_at
        "#,
    )
    .bind(&email)
    .bind(&display_name)
    .bind(&password_hash)
    .fetch_one(&mut *tx)
    .await
    {
        Ok(user) => user,
        Err(error) if is_unique_violation(&error) => {
            return Err(AppError::conflict(
                "email_in_use",
                "An account with this email already exists.",
            ));
        }
        Err(error) => return Err(database_error("insert user", error)),
    };

    let session_id = insert_session(
        &mut tx,
        user.id,
        family_id,
        &refresh_hash,
        refresh.expires_at,
    )
    .await?;

    let access = issue_access_token(config, user.id, session_id)?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit registration transaction", error))?;

    Ok(AuthSession {
        user: user.into(),
        access_token: access.token,
        access_expires_in: access.expires_in,
        refresh_token: refresh.token,
        refresh_expires_at: refresh.expires_at,
    })
}

pub async fn login(
    pool: &PgPool,
    config: &AuthConfig,
    input: LoginRequest,
) -> Result<AuthSession, AppError> {
    let email = normalize_email(&input.email)?;

    let stored = sqlx::query_as::<_, (Uuid, String, String, DateTime<Utc>, String)>(
        r#"
        SELECT id, email, display_name, created_at, password_hash
        FROM users
        WHERE email = $1
        "#,
    )
    .bind(&email)
    .fetch_optional(pool)
    .await
    .map_err(|error| database_error("load user for login", error))?;

    let Some((id, email, display_name, created_at, password_hash)) = stored else {
        return Err(invalid_credentials());
    };

    if !verify_password(&input.password, &password_hash) {
        return Err(invalid_credentials());
    }

    let refresh = issue_refresh_token(config)?;
    let refresh_hash = hash_refresh_token(&refresh.token);
    let family_id = Uuid::new_v4();

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin login transaction", error))?;

    let session_id =
        insert_session(&mut tx, id, family_id, &refresh_hash, refresh.expires_at).await?;
    let access = issue_access_token(config, id, session_id)?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit login transaction", error))?;

    Ok(AuthSession {
        user: UserResponse {
            id,
            email,
            display_name,
            created_at,
        },
        access_token: access.token,
        access_expires_in: access.expires_in,
        refresh_token: refresh.token,
        refresh_expires_at: refresh.expires_at,
    })
}

pub async fn refresh(
    pool: &PgPool,
    config: &AuthConfig,
    refresh_token: &str,
) -> Result<AuthSession, AppError> {
    if refresh_token.is_empty() {
        return Err(invalid_refresh_token());
    }

    let refresh_hash = hash_refresh_token(refresh_token);
    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin refresh transaction", error))?;

    let session = sqlx::query_as::<_, RefreshSessionRecord>(
        r#"
        SELECT
            s.id AS session_id,
            s.user_id,
            s.family_id,
            s.expires_at,
            s.revoked_at,
            u.email,
            u.display_name,
            u.created_at AS user_created_at
        FROM sessions s
        JOIN users u ON u.id = s.user_id
        WHERE s.refresh_token_hash = $1
        FOR UPDATE OF s
        "#,
    )
    .bind(&refresh_hash)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|error| database_error("load refresh session", error))?;

    let Some(session) = session else {
        return Err(invalid_refresh_token());
    };

    if session.revoked_at.is_some() {
        revoke_family(&mut tx, session.family_id, "refresh_reuse").await?;
        tx.commit()
            .await
            .map_err(|error| database_error("commit refresh reuse revocation", error))?;
        return Err(invalid_refresh_token());
    }

    if session.expires_at <= Utc::now() {
        sqlx::query(
            r#"
            UPDATE sessions
            SET revoked_at = now(), revoked_reason = 'expired'
            WHERE id = $1
            "#,
        )
        .bind(session.session_id)
        .execute(&mut *tx)
        .await
        .map_err(|error| database_error("revoke expired session", error))?;

        tx.commit()
            .await
            .map_err(|error| database_error("commit expired refresh", error))?;
        return Err(invalid_refresh_token());
    }

    let new_refresh = issue_refresh_token(config)?;
    let new_refresh_hash = hash_refresh_token(&new_refresh.token);
    let new_session_id = insert_session(
        &mut tx,
        session.user_id,
        session.family_id,
        &new_refresh_hash,
        new_refresh.expires_at,
    )
    .await?;

    sqlx::query(
        r#"
        UPDATE sessions
        SET
            revoked_at = now(),
            revoked_reason = 'rotated',
            replaced_by_session_id = $1,
            last_used_at = now()
        WHERE id = $2
        "#,
    )
    .bind(new_session_id)
    .bind(session.session_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("rotate refresh session", error))?;

    let access = issue_access_token(config, session.user_id, new_session_id)?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit refresh transaction", error))?;

    Ok(AuthSession {
        user: UserResponse {
            id: session.user_id,
            email: session.email,
            display_name: session.display_name,
            created_at: session.user_created_at,
        },
        access_token: access.token,
        access_expires_in: access.expires_in,
        refresh_token: new_refresh.token,
        refresh_expires_at: new_refresh.expires_at,
    })
}

pub async fn logout(pool: &PgPool, user_id: Uuid, session_id: Uuid) -> Result<(), AppError> {
    sqlx::query(
        r#"
        UPDATE sessions
        SET revoked_at = now(), revoked_reason = 'logout'
        WHERE id = $1 AND user_id = $2 AND revoked_at IS NULL
        "#,
    )
    .bind(session_id)
    .bind(user_id)
    .execute(pool)
    .await
    .map_err(|error| database_error("revoke session", error))?;

    Ok(())
}

pub async fn get_user(pool: &PgPool, user_id: Uuid) -> Result<UserResponse, AppError> {
    let user = sqlx::query_as::<_, UserRecord>(
        "SELECT id, email, display_name, created_at FROM users WHERE id = $1",
    )
    .bind(user_id)
    .fetch_optional(pool)
    .await
    .map_err(|error| database_error("load current user", error))?
    .ok_or_else(|| AppError::unauthorized("invalid_session", "The session is no longer valid."))?;

    Ok(user.into())
}

const RECOVERY_CODE_COUNT: usize = 10;

pub async fn regenerate_recovery_codes(
    pool: &PgPool,
    user_id: Uuid,
) -> Result<RecoveryCodesResponse, AppError> {
    let codes = generate_recovery_codes(RECOVERY_CODE_COUNT)?;
    let hashes: Vec<Vec<u8>> = codes
        .iter()
        .map(|code| hash_recovery_code(&normalize_recovery_code(code)))
        .collect();

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin recovery code transaction", error))?;

    sqlx::query(
        r#"
        UPDATE recovery_codes
        SET revoked_at = now()
        WHERE user_id = $1
          AND used_at IS NULL
          AND revoked_at IS NULL
        "#,
    )
    .bind(user_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("revoke previous recovery codes", error))?;

    for code_hash in hashes {
        sqlx::query(
            r#"
            INSERT INTO recovery_codes (user_id, code_hash)
            VALUES ($1, $2)
            "#,
        )
        .bind(user_id)
        .bind(code_hash)
        .execute(&mut *tx)
        .await
        .map_err(|error| database_error("insert recovery code", error))?;
    }

    tx.commit()
        .await
        .map_err(|error| database_error("commit recovery codes", error))?;

    Ok(RecoveryCodesResponse { codes })
}

pub async fn recover_password(
    pool: &PgPool,
    input: RecoverPasswordRequest,
) -> Result<(), AppError> {
    validate_password(&input.new_password)?;
    let Ok(email) = normalize_email(&input.email) else {
        return Err(invalid_recovery_credentials());
    };
    let normalized_code = normalize_recovery_code(&input.recovery_code);
    if normalized_code.len() != 16 {
        return Err(invalid_recovery_credentials());
    }
    let code_hash = hash_recovery_code(&normalized_code);

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin password recovery transaction", error))?;

    let matched = sqlx::query_as::<_, (Uuid, Uuid)>(
        r#"
        SELECT rc.id, u.id
        FROM recovery_codes rc
        JOIN users u ON u.id = rc.user_id
        WHERE u.email = $1
          AND rc.code_hash = $2
          AND rc.used_at IS NULL
          AND rc.revoked_at IS NULL
        FOR UPDATE OF rc
        "#,
    )
    .bind(&email)
    .bind(&code_hash)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|error| database_error("verify recovery code", error))?;

    let Some((recovery_code_id, user_id)) = matched else {
        return Err(invalid_recovery_credentials());
    };

    let new_hash = hash_password(&input.new_password)?;

    sqlx::query(
        r#"
        UPDATE users
        SET password_hash = $1, updated_at = now()
        WHERE id = $2
        "#,
    )
    .bind(&new_hash)
    .bind(user_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("update recovered password", error))?;

    sqlx::query(
        r#"
        UPDATE recovery_codes
        SET used_at = now()
        WHERE id = $1
        "#,
    )
    .bind(recovery_code_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("mark recovery code used", error))?;

    sqlx::query(
        r#"
        UPDATE sessions
        SET revoked_at = now(), revoked_reason = 'password_recovery'
        WHERE user_id = $1 AND revoked_at IS NULL
        "#,
    )
    .bind(user_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("revoke sessions on recovery", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit password recovery", error))?;

    Ok(())
}

fn invalid_recovery_credentials() -> AppError {
    AppError::unauthorized(
        "invalid_recovery_credentials",
        "Email or recovery code is invalid.",
    )
}

async fn insert_session(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    user_id: Uuid,
    family_id: Uuid,
    refresh_hash: &[u8],
    expires_at: DateTime<Utc>,
) -> Result<Uuid, AppError> {
    let session_id = sqlx::query_scalar::<_, Uuid>(
        r#"
        INSERT INTO sessions (user_id, family_id, refresh_token_hash, expires_at)
        VALUES ($1, $2, $3, $4)
        RETURNING id
        "#,
    )
    .bind(user_id)
    .bind(family_id)
    .bind(refresh_hash)
    .bind(expires_at)
    .fetch_one(&mut **tx)
    .await
    .map_err(|error| database_error("insert session", error))?;

    Ok(session_id)
}

async fn revoke_family(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    family_id: Uuid,
    reason: &str,
) -> Result<(), AppError> {
    sqlx::query(
        r#"
        UPDATE sessions
        SET revoked_at = now(), revoked_reason = $1
        WHERE family_id = $2 AND revoked_at IS NULL
        "#,
    )
    .bind(reason)
    .bind(family_id)
    .execute(&mut **tx)
    .await
    .map_err(|error| database_error("revoke session family", error))?;

    Ok(())
}

fn invalid_credentials() -> AppError {
    AppError::unauthorized("invalid_credentials", "Email or password is incorrect.")
}

fn invalid_refresh_token() -> AppError {
    AppError::unauthorized(
        "invalid_refresh_token",
        "The refresh token is invalid or expired.",
    )
}
