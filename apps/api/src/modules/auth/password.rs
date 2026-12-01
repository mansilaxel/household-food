use argon2::{
    Argon2,
    password_hash::{PasswordHasher, PasswordVerifier, phc::PasswordHash},
};

use crate::http::error::AppError;

pub const MIN_PASSWORD_LEN: usize = 12;
pub const MAX_PASSWORD_LEN: usize = 128;

pub fn validate_password(password: &str) -> Result<(), AppError> {
    let length = password.chars().count();
    if length < MIN_PASSWORD_LEN {
        return Err(AppError::unprocessable(
            "password_too_short",
            format!("Password must be at least {MIN_PASSWORD_LEN} characters."),
        ));
    }
    if length > MAX_PASSWORD_LEN {
        return Err(AppError::unprocessable(
            "password_too_long",
            format!("Password must be at most {MAX_PASSWORD_LEN} characters."),
        ));
    }
    if password.trim().is_empty() {
        return Err(AppError::unprocessable(
            "password_required",
            "Password must not be blank.",
        ));
    }
    Ok(())
}

pub fn hash_password(password: &str) -> Result<String, AppError> {
    Argon2::default()
        .hash_password(password.as_bytes())
        .map(|hash| hash.to_string())
        .map_err(|error| {
            tracing::error!(%error, "password hashing failed");
            AppError::internal()
        })
}

pub fn verify_password(password: &str, password_hash: &str) -> bool {
    let Ok(parsed) = PasswordHash::new(password_hash) else {
        tracing::error!("stored password hash is invalid");
        return false;
    };

    Argon2::default()
        .verify_password(password.as_bytes(), &parsed)
        .is_ok()
}
