use std::{env, net::SocketAddr, str::FromStr};

use anyhow::{Context, bail};

#[derive(Clone, Debug)]
pub struct Config {
    pub app_env: String,
    pub bind_addr: SocketAddr,
    pub database_url: String,
    pub database_max_connections: u32,
    pub database_acquire_timeout_secs: u64,
    pub run_migrations: bool,
    pub log_format: LogFormat,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum LogFormat {
    Pretty,
    Json,
}

impl LogFormat {
    fn parse(value: &str) -> anyhow::Result<Self> {
        match value.trim().to_ascii_lowercase().as_str() {
            "pretty" => Ok(Self::Pretty),
            "json" => Ok(Self::Json),
            _ => bail!("LOG_FORMAT must be 'pretty' or 'json'"),
        }
    }
}

impl Config {
    pub fn from_env() -> anyhow::Result<Self> {
        let app_env = env::var("APP_ENV").unwrap_or_else(|_| "development".to_owned());

        let bind_addr_raw = env::var("BIND_ADDR").unwrap_or_else(|_| "0.0.0.0:8080".to_owned());
        let bind_addr = SocketAddr::from_str(&bind_addr_raw)
            .with_context(|| format!("invalid BIND_ADDR: {bind_addr_raw}"))?;

        let database_url = env::var("DATABASE_URL").context("DATABASE_URL is required")?;
        if database_url.trim().is_empty() {
            bail!("DATABASE_URL must not be empty");
        }

        let database_max_connections = parse_env("DATABASE_MAX_CONNECTIONS", 10_u32)?;
        if database_max_connections == 0 {
            bail!("DATABASE_MAX_CONNECTIONS must be at least 1");
        }

        let database_acquire_timeout_secs = parse_env("DATABASE_ACQUIRE_TIMEOUT_SECS", 5_u64)?;
        if database_acquire_timeout_secs == 0 {
            bail!("DATABASE_ACQUIRE_TIMEOUT_SECS must be at least 1");
        }

        let run_migrations = parse_env("RUN_MIGRATIONS", true)?;

        let log_format =
            LogFormat::parse(&env::var("LOG_FORMAT").unwrap_or_else(|_| "pretty".to_owned()))?;

        Ok(Self {
            app_env,
            bind_addr,
            database_url,
            database_max_connections,
            database_acquire_timeout_secs,
            run_migrations,
            log_format,
        })
    }
}

fn parse_env<T>(key: &str, default: T) -> anyhow::Result<T>
where
    T: FromStr,
    T::Err: std::error::Error + Send + Sync + 'static,
{
    match env::var(key) {
        Ok(value) => value.parse::<T>().with_context(|| format!("invalid {key}")),
        Err(env::VarError::NotPresent) => Ok(default),
        Err(error) => Err(anyhow::Error::new(error).context(format!("could not read {key}"))),
    }
}
