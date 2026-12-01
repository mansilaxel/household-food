use chrono::{DateTime, Utc};
use jsonwebtoken::{Algorithm, DecodingKey, EncodingKey, Header, Validation, decode, encode};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use uuid::Uuid;

use crate::{http::error::AppError, modules::auth::config::AuthConfig};

const ISSUER: &str = "household-food-api";
const AUDIENCE: &str = "household-food-mobile";
const REFRESH_TOKEN_BYTES: usize = 32;
const RECOVERY_CODE_ALPHABET: &[u8] = b"23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
const RECOVERY_CODE_CHARS: usize = 16;

#[derive(Debug, Serialize, Deserialize)]
pub struct AccessTokenClaims {
    pub sub: String,
    pub sid: String,
    pub iss: String,
    pub aud: String,
    pub iat: usize,
    pub exp: usize,
}

pub struct IssuedAccessToken {
    pub token: String,
    pub expires_in: i64,
}

pub struct IssuedRefreshToken {
    pub token: String,
    pub expires_at: DateTime<Utc>,
}

pub fn issue_access_token(
    config: &AuthConfig,
    user_id: Uuid,
    session_id: Uuid,
) -> Result<IssuedAccessToken, AppError> {
    let now = Utc::now();
    let expires_in = config.access_ttl_secs();
    let exp = now
        .timestamp()
        .checked_add(expires_in)
        .and_then(|value| usize::try_from(value).ok())
        .ok_or_else(|| {
            tracing::error!("access token expiry is out of range");
            AppError::internal()
        })?;
    let iat = usize::try_from(now.timestamp()).map_err(|_| {
        tracing::error!("access token issued-at is out of range");
        AppError::internal()
    })?;

    let claims = AccessTokenClaims {
        sub: user_id.to_string(),
        sid: session_id.to_string(),
        iss: ISSUER.to_owned(),
        aud: AUDIENCE.to_owned(),
        iat,
        exp,
    };

    let token = encode(
        &Header::default(),
        &claims,
        &EncodingKey::from_secret(config.jwt_secret()),
    )
    .map_err(|error| {
        tracing::error!(%error, "access token encoding failed");
        AppError::internal()
    })?;

    Ok(IssuedAccessToken { token, expires_in })
}

pub fn decode_access_token(
    config: &AuthConfig,
    token: &str,
) -> Result<AccessTokenClaims, AppError> {
    let mut validation = Validation::new(Algorithm::HS256);
    validation.set_issuer(&[ISSUER]);
    validation.set_audience(&[AUDIENCE]);
    validation.set_required_spec_claims(&["exp", "iat", "iss", "aud", "sub"]);
    validation.leeway = 5;

    decode::<AccessTokenClaims>(
        token,
        &DecodingKey::from_secret(config.jwt_secret()),
        &validation,
    )
    .map(|data| data.claims)
    .map_err(|_| {
        AppError::unauthorized(
            "invalid_access_token",
            "The access token is invalid or expired.",
        )
    })
}

pub fn issue_refresh_token(config: &AuthConfig) -> Result<IssuedRefreshToken, AppError> {
    Ok(IssuedRefreshToken {
        token: random_token()?,
        expires_at: Utc::now()
            .checked_add_signed(chrono::Duration::seconds(config.refresh_ttl_secs()))
            .ok_or_else(|| {
                tracing::error!("refresh token expiry is out of range");
                AppError::internal()
            })?,
    })
}

pub fn hash_refresh_token(token: &str) -> Vec<u8> {
    Sha256::digest(token.as_bytes()).to_vec()
}

pub fn random_token() -> Result<String, AppError> {
    let mut bytes = [0_u8; REFRESH_TOKEN_BYTES];
    getrandom::getrandom(&mut bytes).map_err(|error| {
        tracing::error!(%error, "secure random generation failed");
        AppError::internal()
    })?;
    Ok(hex::encode(bytes))
}

pub fn generate_recovery_codes(count: usize) -> Result<Vec<String>, AppError> {
    let mut codes = Vec::with_capacity(count);
    let mut bytes = [0_u8; RECOVERY_CODE_CHARS];

    for _ in 0..count {
        getrandom::getrandom(&mut bytes).map_err(|error| {
            tracing::error!(%error, "secure random generation failed");
            AppError::internal()
        })?;

        let mut raw = String::with_capacity(RECOVERY_CODE_CHARS + 3);
        for (idx, byte) in bytes.iter().enumerate() {
            if idx > 0 && idx % 4 == 0 {
                raw.push('-');
            }
            let ch = RECOVERY_CODE_ALPHABET[usize::from(*byte) % RECOVERY_CODE_ALPHABET.len()];
            raw.push(char::from(ch));
        }
        codes.push(raw);
    }

    Ok(codes)
}

pub fn normalize_recovery_code(code: &str) -> String {
    code.chars()
        .filter(|ch| ch.is_ascii_alphanumeric())
        .map(|ch| ch.to_ascii_uppercase())
        .collect()
}

pub fn hash_recovery_code(normalized: &str) -> Vec<u8> {
    let mut hasher = Sha256::new();
    hasher.update(b"flourish:recovery-code:v1:");
    hasher.update(normalized.as_bytes());
    hasher.finalize().to_vec()
}
