use crate::http::error::AppError;

const MAX_EMAIL_LEN: usize = 254;
const MAX_DISPLAY_NAME_LEN: usize = 80;

pub fn normalize_email(value: &str) -> Result<String, AppError> {
    let email = value.trim().to_ascii_lowercase();
    let valid = email.len() >= 3
        && email.len() <= MAX_EMAIL_LEN
        && email.matches('@').count() == 1
        && !email.starts_with('@')
        && !email.ends_with('@')
        && !email.contains(char::is_whitespace)
        && email
            .rsplit_once('@')
            .is_some_and(|(_, domain)| domain.contains('.'));

    if !valid {
        return Err(AppError::unprocessable(
            "invalid_email",
            "Enter a valid email address.",
        ));
    }

    Ok(email)
}

pub fn normalize_display_name(value: &str) -> Result<String, AppError> {
    let display_name = value.trim();
    if display_name.is_empty() || display_name.chars().count() > MAX_DISPLAY_NAME_LEN {
        return Err(AppError::unprocessable(
            "invalid_display_name",
            format!("Display name must be between 1 and {MAX_DISPLAY_NAME_LEN} characters."),
        ));
    }

    Ok(display_name.to_owned())
}

pub fn normalize_household_name(value: &str) -> Result<String, AppError> {
    let name = value.trim();
    if name.is_empty() || name.chars().count() > 100 {
        return Err(AppError::unprocessable(
            "invalid_household_name",
            "Household name must be between 1 and 100 characters.",
        ));
    }

    Ok(name.to_owned())
}
