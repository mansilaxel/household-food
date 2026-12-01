use crate::http::error::AppError;

pub mod audit;
pub mod auth;
pub mod catalog;
pub mod households;
pub mod planning;
pub mod recipes;
pub mod shopping;

pub fn database_error(context: &'static str, error: sqlx::Error) -> AppError {
    tracing::error!(%error, context, "database operation failed");
    AppError::internal()
}

pub fn is_unique_violation(error: &sqlx::Error) -> bool {
    matches!(
        error,
        sqlx::Error::Database(database_error)
            if database_error.code().as_deref() == Some("23505")
    )
}
