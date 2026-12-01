#![forbid(unsafe_code)]

use anyhow::Context;
use household_food_api::{
    config::Config, http, modules::auth::config::AuthConfig, state, telemetry,
};
use tokio::net::TcpListener;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    dotenvy::dotenv().ok();

    let config = Config::from_env()?;
    telemetry::init(&config)?;

    tracing::info!(
        service = "household-food-api",
        version = env!("CARGO_PKG_VERSION"),
        environment = %config.app_env,
        "starting api"
    );

    let auth = AuthConfig::from_env()?;
    let pool = state::connect_database(&config).await?;

    if config.run_migrations {
        tracing::info!("running database migrations");
        sqlx::migrate!("./migrations")
            .run(&pool)
            .await
            .context("run database migrations")?;
        tracing::info!("database migrations complete");
    }

    let app = http::router(state::AppState::new(pool, auth));
    let listener = TcpListener::bind(config.bind_addr)
        .await
        .with_context(|| format!("bind API listener to {}", config.bind_addr))?;

    tracing::info!(address = %listener.local_addr()?, "api listening");

    axum::serve(listener, app)
        .with_graceful_shutdown(shutdown_signal())
        .await
        .context("serve api")?;

    tracing::info!("api stopped");
    Ok(())
}

async fn shutdown_signal() {
    #[cfg(unix)]
    {
        let mut terminate =
            tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate())
                .expect("install SIGTERM handler");

        tokio::select! {
            result = tokio::signal::ctrl_c() => {
                if let Err(error) = result {
                    tracing::error!(%error, "failed to listen for Ctrl-C");
                }
            }
            _ = terminate.recv() => {}
        }
    }

    #[cfg(not(unix))]
    {
        if let Err(error) = tokio::signal::ctrl_c().await {
            tracing::error!(%error, "failed to listen for Ctrl-C");
        }
    }

    tracing::info!("shutdown signal received");
}
