use std::convert::Infallible;

use axum::{
    extract::FromRequestParts,
    http::{header::ACCEPT_LANGUAGE, request::Parts},
};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Locale {
    #[default]
    En,
    Nl,
    Fr,
}

impl Locale {
    pub fn parse_header(header: &str) -> Self {
        for part in header.split(',') {
            let tag = part
                .split(';')
                .next()
                .unwrap_or("")
                .trim()
                .to_ascii_lowercase();
            let primary = tag.split('-').next().unwrap_or("");
            match primary {
                "nl" => return Self::Nl,
                "fr" => return Self::Fr,
                "en" => return Self::En,
                _ => continue,
            }
        }
        Self::En
    }

    pub fn pick<'a>(self, en: &'a str, nl: Option<&'a str>, fr: Option<&'a str>) -> &'a str {
        match self {
            Self::Nl => nl.filter(|v| !v.is_empty()).unwrap_or(en),
            Self::Fr => fr.filter(|v| !v.is_empty()).unwrap_or(en),
            Self::En => en,
        }
    }
}

impl<S> FromRequestParts<S> for Locale
where
    S: Send + Sync,
{
    type Rejection = Infallible;

    async fn from_request_parts(parts: &mut Parts, _state: &S) -> Result<Self, Self::Rejection> {
        let locale = parts
            .headers
            .get(ACCEPT_LANGUAGE)
            .and_then(|value| value.to_str().ok())
            .map(Self::parse_header)
            .unwrap_or_default();
        Ok(locale)
    }
}
