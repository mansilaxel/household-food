use std::{env, sync::Arc};

use anyhow::{Context, bail};

const MIN_SECRET_LEN: usize = 32;
const DEFAULT_ACCESS_TTL_SECS: i64 = 15 * 60;
const DEFAULT_REFRESH_TTL_SECS: i64 = 30 * 24 * 60 * 60;

#[derive(Clone)]
pub struct AuthConfig {
    jwt_secret: Arc<[u8]>,
    access_ttl_secs: i64,
    refresh_ttl_secs: i64,
}

impl AuthConfig {
    pub fn from_env() -> anyhow::Result<Self> {
        let secret = env::var("AUTH_JWT_SECRET").context("AUTH_JWT_SECRET is required")?;
        if secret.len() < MIN_SECRET_LEN {
            bail!("AUTH_JWT_SECRET must be at least {MIN_SECRET_LEN} bytes");
        }

        let access_ttl_secs = parse_env("AUTH_ACCESS_TOKEN_TTL_SECS", DEFAULT_ACCESS_TTL_SECS)?;
        if !(60..=86_400).contains(&access_ttl_secs) {
            bail!("AUTH_ACCESS_TOKEN_TTL_SECS must be between 60 and 86400");
        }

        let refresh_ttl_secs = parse_env("AUTH_REFRESH_TOKEN_TTL_SECS", DEFAULT_REFRESH_TTL_SECS)?;
        if !(3_600..=31_536_000).contains(&refresh_ttl_secs) {
            bail!("AUTH_REFRESH_TOKEN_TTL_SECS must be between 3600 and 31536000");
        }

        Ok(Self {
            jwt_secret: Arc::from(secret.into_bytes()),
            access_ttl_secs,
            refresh_ttl_secs,
        })
    }

    #[doc(hidden)]
    pub fn for_tests() -> Self {
        Self {
            jwt_secret: Arc::from(b"test-only-secret-that-is-long-enough-for-hs256".as_slice()),
            access_ttl_secs: DEFAULT_ACCESS_TTL_SECS,
            refresh_ttl_secs: DEFAULT_REFRESH_TTL_SECS,
        }
    }

    pub fn jwt_secret(&self) -> &[u8] {
        &self.jwt_secret
    }

    pub fn access_ttl_secs(&self) -> i64 {
        self.access_ttl_secs
    }

    pub fn refresh_ttl_secs(&self) -> i64 {
        self.refresh_ttl_secs
    }
}

fn parse_env<T>(key: &str, default: T) -> anyhow::Result<T>
where
    T: std::str::FromStr,
    T::Err: std::error::Error + Send + Sync + 'static,
{
    match env::var(key) {
        Ok(value) => value.parse::<T>().with_context(|| format!("invalid {key}")),
        Err(env::VarError::NotPresent) => Ok(default),
        Err(error) => Err(anyhow::Error::new(error).context(format!("could not read {key}"))),
    }
}
