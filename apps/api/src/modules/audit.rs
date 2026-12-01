use serde_json::Value;
use sqlx::{Executor, Postgres};
use uuid::Uuid;

pub async fn record<'e, E>(
    executor: E,
    household_id: Uuid,
    actor_user_id: Uuid,
    entity_type: &str,
    entity_id: Option<Uuid>,
    action: &str,
    summary: Value,
) -> Result<(), sqlx::Error>
where
    E: Executor<'e, Database = Postgres>,
{
    sqlx::query(
        r#"
        INSERT INTO audit_events (
            household_id,
            actor_user_id,
            entity_type,
            entity_id,
            action,
            summary
        )
        VALUES ($1, $2, $3, $4, $5, $6)
        "#,
    )
    .bind(household_id)
    .bind(actor_user_id)
    .bind(entity_type)
    .bind(entity_id)
    .bind(action)
    .bind(summary)
    .execute(executor)
    .await?;

    Ok(())
}
