use chrono::{DateTime, Duration, Utc};
use serde_json::json;
use sqlx::{Executor, PgPool, Postgres};
use uuid::Uuid;

use crate::{
    http::error::AppError,
    modules::{
        audit,
        auth::{token::hash_refresh_token, validation::normalize_household_name},
        database_error,
        households::{
            domain::{Role, TrackingMode},
            dto::{
                AcceptInvitationResponse, CreateHouseholdRequest, CreateInvitationRequest,
                HouseholdResponse, InvitationResponse, MemberResponse, PendingInvitationResponse,
                UpdateHouseholdRequest,
            },
        },
    },
};

const INVITATION_TTL_DAYS: i64 = 7;

#[derive(Debug, sqlx::FromRow)]
struct HouseholdRecord {
    id: Uuid,
    name: String,
    timezone: String,
    tracking_mode: String,
    allow_member_invites: bool,
    role: String,
    created_at: DateTime<Utc>,
    updated_at: DateTime<Utc>,
}

#[derive(Debug, sqlx::FromRow)]
struct MembershipRecord {
    id: Uuid,
    role: String,
}

#[derive(Debug, sqlx::FromRow)]
struct MemberRecord {
    user_id: Uuid,
    email: String,
    display_name: String,
    role: String,
    joined_at: DateTime<Utc>,
}

#[derive(Debug, sqlx::FromRow)]
struct InvitationRecord {
    id: Uuid,
    household_id: Uuid,
    role: String,
    expires_at: DateTime<Utc>,
    accepted_at: Option<DateTime<Utc>>,
    revoked_at: Option<DateTime<Utc>>,
}

#[derive(Debug, sqlx::FromRow)]
struct PendingInvitationRecord {
    id: Uuid,
    role: String,
    created_at: DateTime<Utc>,
    expires_at: DateTime<Utc>,
}

pub async fn list(pool: &PgPool, user_id: Uuid) -> Result<Vec<HouseholdResponse>, AppError> {
    let rows = sqlx::query_as::<_, HouseholdRecord>(
        r#"
        SELECT
            h.id,
            h.name,
            h.timezone,
            h.tracking_mode,
            h.allow_member_invites,
            m.role,
            h.created_at,
            h.updated_at
        FROM households h
        JOIN household_memberships m
          ON m.household_id = h.id
         AND m.user_id = $1
         AND m.status = 'active'
        ORDER BY h.created_at, h.id
        "#,
    )
    .bind(user_id)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("list households", error))?;

    rows.into_iter().map(household_from_record).collect()
}

pub async fn create(
    pool: &PgPool,
    user_id: Uuid,
    input: CreateHouseholdRequest,
) -> Result<HouseholdResponse, AppError> {
    let name = normalize_household_name(&input.name)?;
    let timezone = normalize_timezone(input.timezone.as_deref().unwrap_or("UTC"))?;
    let tracking_mode = input.tracking_mode.unwrap_or(TrackingMode::PlanOnly);

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin household transaction", error))?;

    let record = sqlx::query_as::<_, HouseholdRecord>(
        r#"
        INSERT INTO households (name, timezone, tracking_mode)
        VALUES ($1, $2, $3)
        RETURNING
            id,
            name,
            timezone,
            tracking_mode,
            allow_member_invites,
            'owner'::text AS role,
            created_at,
            updated_at
        "#,
    )
    .bind(&name)
    .bind(&timezone)
    .bind(tracking_mode.as_str())
    .fetch_one(&mut *tx)
    .await
    .map_err(|error| database_error("insert household", error))?;

    sqlx::query(
        r#"
        INSERT INTO household_memberships (household_id, user_id, role)
        VALUES ($1, $2, 'owner')
        "#,
    )
    .bind(record.id)
    .bind(user_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("insert owner membership", error))?;

    audit::record(
        &mut *tx,
        record.id,
        user_id,
        "household",
        Some(record.id),
        "household.created",
        json!({ "name": record.name }),
    )
    .await
    .map_err(|error| database_error("audit household creation", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit household transaction", error))?;

    household_from_record(record)
}

pub async fn get(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
) -> Result<HouseholdResponse, AppError> {
    let record = sqlx::query_as::<_, HouseholdRecord>(
        r#"
        SELECT
            h.id,
            h.name,
            h.timezone,
            h.tracking_mode,
            h.allow_member_invites,
            m.role,
            h.created_at,
            h.updated_at
        FROM households h
        JOIN household_memberships m
          ON m.household_id = h.id
         AND m.user_id = $1
         AND m.status = 'active'
        WHERE h.id = $2
        "#,
    )
    .bind(user_id)
    .bind(household_id)
    .fetch_optional(pool)
    .await
    .map_err(|error| database_error("load household", error))?
    .ok_or_else(household_not_found)?;

    household_from_record(record)
}

pub async fn update(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    input: UpdateHouseholdRequest,
) -> Result<HouseholdResponse, AppError> {
    let name = input
        .name
        .as_deref()
        .map(normalize_household_name)
        .transpose()?;
    let timezone = input
        .timezone
        .as_deref()
        .map(normalize_timezone)
        .transpose()?;

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin household update transaction", error))?;

    let membership = active_membership(&mut *tx, household_id, user_id).await?;
    require_owner(&membership)?;

    let record = sqlx::query_as::<_, HouseholdRecord>(
        r#"
        UPDATE households
        SET
            name = COALESCE($1, name),
            timezone = COALESCE($2, timezone),
            tracking_mode = COALESCE($3, tracking_mode),
            allow_member_invites = COALESCE($4, allow_member_invites),
            updated_at = now()
        WHERE id = $5
        RETURNING
            id,
            name,
            timezone,
            tracking_mode,
            allow_member_invites,
            'owner'::text AS role,
            created_at,
            updated_at
        "#,
    )
    .bind(name)
    .bind(timezone)
    .bind(input.tracking_mode.map(TrackingMode::as_str))
    .bind(input.allow_member_invites)
    .bind(household_id)
    .fetch_one(&mut *tx)
    .await
    .map_err(|error| database_error("update household", error))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "household",
        Some(household_id),
        "household.updated",
        json!({
            "name": record.name,
            "timezone": record.timezone,
            "tracking_mode": record.tracking_mode,
            "allow_member_invites": record.allow_member_invites,
        }),
    )
    .await
    .map_err(|error| database_error("audit household update", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit household update", error))?;

    household_from_record(record)
}

pub async fn list_members(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
) -> Result<Vec<MemberResponse>, AppError> {
    active_membership(pool, household_id, user_id).await?;

    let rows = sqlx::query_as::<_, MemberRecord>(
        r#"
        SELECT
            u.id AS user_id,
            u.email,
            u.display_name,
            m.role,
            m.created_at AS joined_at
        FROM household_memberships m
        JOIN users u ON u.id = m.user_id
        WHERE m.household_id = $1
          AND m.status = 'active'
        ORDER BY
            CASE m.role
                WHEN 'owner' THEN 0
                WHEN 'member' THEN 1
                ELSE 2
            END,
            u.display_name,
            u.id
        "#,
    )
    .bind(household_id)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("list household members", error))?;

    rows.into_iter().map(member_from_record).collect()
}

pub async fn list_invitations(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
) -> Result<Vec<PendingInvitationResponse>, AppError> {
    let membership = active_membership(pool, household_id, user_id).await?;
    let role = parse_role(&membership.role)?;
    let allow_member_invites =
        sqlx::query_scalar::<_, bool>("SELECT allow_member_invites FROM households WHERE id = $1")
            .bind(household_id)
            .fetch_one(pool)
            .await
            .map_err(|error| database_error("load household invite policy", error))?;

    match role {
        Role::Owner => {}
        Role::Member if allow_member_invites => {}
        _ => {
            return Err(AppError::forbidden(
                "invite_not_allowed",
                "You do not have permission to view invitations.",
            ));
        }
    }

    let rows = sqlx::query_as::<_, PendingInvitationRecord>(
        r#"
        SELECT id, role, created_at, expires_at
        FROM household_invitations
        WHERE household_id = $1
          AND accepted_at IS NULL
          AND revoked_at IS NULL
          AND expires_at > now()
        ORDER BY created_at DESC, id
        "#,
    )
    .bind(household_id)
    .fetch_all(pool)
    .await
    .map_err(|error| database_error("list pending invitations", error))?;

    rows.into_iter()
        .map(|row| {
            Ok(PendingInvitationResponse {
                id: row.id,
                role: parse_role(&row.role)?,
                created_at: row.created_at,
                expires_at: row.expires_at,
            })
        })
        .collect()
}

pub async fn create_invitation(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    input: CreateInvitationRequest,
) -> Result<InvitationResponse, AppError> {
    if input.role.is_owner() {
        return Err(AppError::unprocessable(
            "owner_invitation_not_allowed",
            "Ownership cannot be granted through an invitation.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin invitation transaction", error))?;

    let membership = active_membership(&mut *tx, household_id, user_id).await?;
    let role = parse_role(&membership.role)?;

    let allow_member_invites =
        sqlx::query_scalar::<_, bool>("SELECT allow_member_invites FROM households WHERE id = $1")
            .bind(household_id)
            .fetch_one(&mut *tx)
            .await
            .map_err(|error| database_error("load household invite policy", error))?;

    match role {
        Role::Owner => {}
        Role::Member if allow_member_invites => {}
        Role::Member => {
            return Err(AppError::forbidden(
                "invite_not_allowed",
                "Only the owner can invite members in this household.",
            ));
        }
        Role::Restricted => {
            return Err(AppError::forbidden(
                "invite_not_allowed",
                "Restricted members cannot invite people.",
            ));
        }
    }

    let token = crate::modules::auth::token::random_token()?;
    let token_hash = hash_refresh_token(&token);
    let expires_at = Utc::now() + Duration::days(INVITATION_TTL_DAYS);

    let invitation = sqlx::query_as::<_, InvitationRecord>(
        r#"
        INSERT INTO household_invitations (
            household_id,
            invited_by_user_id,
            token_hash,
            role,
            expires_at
        )
        VALUES ($1, $2, $3, $4, $5)
        RETURNING
            id,
            household_id,
            role,
            expires_at,
            accepted_at,
            revoked_at
        "#,
    )
    .bind(household_id)
    .bind(user_id)
    .bind(&token_hash)
    .bind(input.role.as_str())
    .bind(expires_at)
    .fetch_one(&mut *tx)
    .await
    .map_err(|error| database_error("insert invitation", error))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "invitation",
        Some(invitation.id),
        "invitation.created",
        json!({ "role": invitation.role, "expires_at": invitation.expires_at }),
    )
    .await
    .map_err(|error| database_error("audit invitation creation", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit invitation transaction", error))?;

    Ok(InvitationResponse {
        id: invitation.id,
        token,
        role: input.role,
        expires_at: invitation.expires_at,
    })
}

pub async fn revoke_invitation(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    invitation_id: Uuid,
) -> Result<(), AppError> {
    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin invitation revoke transaction", error))?;

    let membership = active_membership(&mut *tx, household_id, user_id).await?;
    require_owner(&membership)?;

    let affected = sqlx::query(
        r#"
        UPDATE household_invitations
        SET revoked_at = now()
        WHERE id = $1
          AND household_id = $2
          AND accepted_at IS NULL
          AND revoked_at IS NULL
        "#,
    )
    .bind(invitation_id)
    .bind(household_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("revoke invitation", error))?
    .rows_affected();

    if affected == 0 {
        return Err(AppError::not_found(
            "Invitation does not exist or cannot be revoked.",
        ));
    }

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "invitation",
        Some(invitation_id),
        "invitation.revoked",
        json!({}),
    )
    .await
    .map_err(|error| database_error("audit invitation revocation", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit invitation revoke", error))?;

    Ok(())
}

pub async fn accept_invitation(
    pool: &PgPool,
    user_id: Uuid,
    token: &str,
) -> Result<AcceptInvitationResponse, AppError> {
    if token.is_empty() {
        return Err(invitation_not_found());
    }

    let token_hash = hash_refresh_token(token);
    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin invitation accept transaction", error))?;

    let invitation = sqlx::query_as::<_, InvitationRecord>(
        r#"
        SELECT
            id,
            household_id,
            role,
            expires_at,
            accepted_at,
            revoked_at
        FROM household_invitations
        WHERE token_hash = $1
        FOR UPDATE
        "#,
    )
    .bind(&token_hash)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|error| database_error("load invitation", error))?
    .ok_or_else(invitation_not_found)?;

    if invitation.accepted_at.is_some()
        || invitation.revoked_at.is_some()
        || invitation.expires_at <= Utc::now()
    {
        return Err(invitation_not_found());
    }

    let already_member = sqlx::query_scalar::<_, bool>(
        r#"
        SELECT EXISTS (
            SELECT 1
            FROM household_memberships
            WHERE household_id = $1
              AND user_id = $2
              AND status = 'active'
        )
        "#,
    )
    .bind(invitation.household_id)
    .bind(user_id)
    .fetch_one(&mut *tx)
    .await
    .map_err(|error| database_error("check existing membership", error))?;

    if already_member {
        return Err(AppError::conflict(
            "already_member",
            "You are already a member of this household.",
        ));
    }

    sqlx::query(
        r#"
        INSERT INTO household_memberships (household_id, user_id, role)
        VALUES ($1, $2, $3)
        "#,
    )
    .bind(invitation.household_id)
    .bind(user_id)
    .bind(&invitation.role)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("insert invited membership", error))?;

    sqlx::query(
        r#"
        UPDATE household_invitations
        SET accepted_at = now(), accepted_by_user_id = $1
        WHERE id = $2
        "#,
    )
    .bind(user_id)
    .bind(invitation.id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("mark invitation accepted", error))?;

    audit::record(
        &mut *tx,
        invitation.household_id,
        user_id,
        "invitation",
        Some(invitation.id),
        "invitation.accepted",
        json!({ "role": invitation.role }),
    )
    .await
    .map_err(|error| database_error("audit invitation acceptance", error))?;

    let household = load_household_for_user(&mut *tx, user_id, invitation.household_id).await?;
    let member = load_member(&mut *tx, invitation.household_id, user_id).await?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit invitation accept", error))?;

    Ok(AcceptInvitationResponse {
        household: household_from_record(household)?,
        member: member_from_record(member)?,
    })
}

pub async fn change_member_role(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    target_user_id: Uuid,
    role: Role,
) -> Result<MemberResponse, AppError> {
    if role.is_owner() {
        return Err(AppError::unprocessable(
            "use_ownership_transfer",
            "Use the ownership transfer endpoint to grant ownership.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin role change transaction", error))?;

    let membership = active_membership(&mut *tx, household_id, user_id).await?;
    require_owner(&membership)?;

    let target_role = sqlx::query_scalar::<_, String>(
        r#"
        SELECT role
        FROM household_memberships
        WHERE household_id = $1
          AND user_id = $2
          AND status = 'active'
        FOR UPDATE
        "#,
    )
    .bind(household_id)
    .bind(target_user_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|error| database_error("load target membership", error))?
    .ok_or_else(member_not_found)?;

    if parse_role(&target_role)?.is_owner() {
        return Err(AppError::conflict(
            "cannot_change_owner",
            "Transfer ownership before changing the owner's role.",
        ));
    }

    sqlx::query(
        r#"
        UPDATE household_memberships
        SET role = $1, updated_at = now()
        WHERE household_id = $2
          AND user_id = $3
          AND status = 'active'
        "#,
    )
    .bind(role.as_str())
    .bind(household_id)
    .bind(target_user_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("update member role", error))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "membership",
        Some(target_user_id),
        "membership.role_changed",
        json!({ "role": role.as_str() }),
    )
    .await
    .map_err(|error| database_error("audit role change", error))?;

    let member = load_member(&mut *tx, household_id, target_user_id).await?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit role change", error))?;

    member_from_record(member)
}

pub async fn remove_member(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    target_user_id: Uuid,
) -> Result<(), AppError> {
    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin member removal transaction", error))?;

    let membership = active_membership(&mut *tx, household_id, user_id).await?;
    require_owner(&membership)?;

    if user_id == target_user_id {
        return Err(AppError::conflict(
            "cannot_remove_owner",
            "Transfer ownership before leaving the household.",
        ));
    }

    let target_role = sqlx::query_scalar::<_, String>(
        r#"
        SELECT role
        FROM household_memberships
        WHERE household_id = $1
          AND user_id = $2
          AND status = 'active'
        FOR UPDATE
        "#,
    )
    .bind(household_id)
    .bind(target_user_id)
    .fetch_optional(&mut *tx)
    .await
    .map_err(|error| database_error("load target membership", error))?
    .ok_or_else(member_not_found)?;

    if parse_role(&target_role)?.is_owner() {
        return Err(AppError::conflict(
            "cannot_remove_owner",
            "The owner cannot be removed without transferring ownership.",
        ));
    }

    sqlx::query(
        r#"
        UPDATE household_memberships
        SET status = 'removed', removed_at = now(), updated_at = now()
        WHERE household_id = $1
          AND user_id = $2
          AND status = 'active'
        "#,
    )
    .bind(household_id)
    .bind(target_user_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("remove membership", error))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "membership",
        Some(target_user_id),
        "membership.removed",
        json!({}),
    )
    .await
    .map_err(|error| database_error("audit member removal", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit member removal", error))?;

    Ok(())
}

pub async fn leave(pool: &PgPool, user_id: Uuid, household_id: Uuid) -> Result<(), AppError> {
    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin leave transaction", error))?;

    let membership = active_membership(&mut *tx, household_id, user_id).await?;
    if parse_role(&membership.role)?.is_owner() {
        return Err(AppError::conflict(
            "owner_must_transfer",
            "Transfer ownership before leaving the household.",
        ));
    }

    sqlx::query(
        r#"
        UPDATE household_memberships
        SET status = 'removed', removed_at = now(), updated_at = now()
        WHERE id = $1
        "#,
    )
    .bind(membership.id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("leave household", error))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "membership",
        Some(user_id),
        "membership.left",
        json!({}),
    )
    .await
    .map_err(|error| database_error("audit leave household", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit leave household", error))?;

    Ok(())
}

pub async fn transfer_ownership(
    pool: &PgPool,
    user_id: Uuid,
    household_id: Uuid,
    target_user_id: Uuid,
) -> Result<(), AppError> {
    if user_id == target_user_id {
        return Err(AppError::unprocessable(
            "already_owner",
            "You already own this household.",
        ));
    }

    let mut tx = pool
        .begin()
        .await
        .map_err(|error| database_error("begin ownership transfer transaction", error))?;

    let membership = active_membership(&mut *tx, household_id, user_id).await?;
    require_owner(&membership)?;

    let target_exists = sqlx::query_scalar::<_, bool>(
        r#"
        SELECT EXISTS (
            SELECT 1
            FROM household_memberships
            WHERE household_id = $1
              AND user_id = $2
              AND status = 'active'
        )
        "#,
    )
    .bind(household_id)
    .bind(target_user_id)
    .fetch_one(&mut *tx)
    .await
    .map_err(|error| database_error("check target member", error))?;

    if !target_exists {
        return Err(member_not_found());
    }

    sqlx::query(
        r#"
        UPDATE household_memberships
        SET role = 'member', updated_at = now()
        WHERE id = $1
        "#,
    )
    .bind(membership.id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("demote previous owner", error))?;

    sqlx::query(
        r#"
        UPDATE household_memberships
        SET role = 'owner', updated_at = now()
        WHERE household_id = $1
          AND user_id = $2
          AND status = 'active'
        "#,
    )
    .bind(household_id)
    .bind(target_user_id)
    .execute(&mut *tx)
    .await
    .map_err(|error| database_error("promote new owner", error))?;

    audit::record(
        &mut *tx,
        household_id,
        user_id,
        "household",
        Some(household_id),
        "ownership.transferred",
        json!({ "new_owner_user_id": target_user_id }),
    )
    .await
    .map_err(|error| database_error("audit ownership transfer", error))?;

    tx.commit()
        .await
        .map_err(|error| database_error("commit ownership transfer", error))?;

    Ok(())
}

async fn active_membership<'e, E>(
    executor: E,
    household_id: Uuid,
    user_id: Uuid,
) -> Result<MembershipRecord, AppError>
where
    E: Executor<'e, Database = Postgres>,
{
    let record = sqlx::query_as::<_, MembershipRecord>(
        r#"
        SELECT id, role
        FROM household_memberships
        WHERE household_id = $1
          AND user_id = $2
          AND status = 'active'
        "#,
    )
    .bind(household_id)
    .bind(user_id)
    .fetch_optional(executor)
    .await
    .map_err(|error| database_error("load active membership", error))?
    .ok_or_else(household_not_found)?;

    Ok(record)
}

async fn load_household_for_user<'e, E>(
    executor: E,
    user_id: Uuid,
    household_id: Uuid,
) -> Result<HouseholdRecord, AppError>
where
    E: Executor<'e, Database = Postgres>,
{
    sqlx::query_as::<_, HouseholdRecord>(
        r#"
        SELECT
            h.id,
            h.name,
            h.timezone,
            h.tracking_mode,
            h.allow_member_invites,
            m.role,
            h.created_at,
            h.updated_at
        FROM households h
        JOIN household_memberships m
          ON m.household_id = h.id
         AND m.user_id = $1
         AND m.status = 'active'
        WHERE h.id = $2
        "#,
    )
    .bind(user_id)
    .bind(household_id)
    .fetch_optional(executor)
    .await
    .map_err(|error| database_error("load household for user", error))?
    .ok_or_else(household_not_found)
}

async fn load_member<'e, E>(
    executor: E,
    household_id: Uuid,
    target_user_id: Uuid,
) -> Result<MemberRecord, AppError>
where
    E: Executor<'e, Database = Postgres>,
{
    sqlx::query_as::<_, MemberRecord>(
        r#"
        SELECT
            u.id AS user_id,
            u.email,
            u.display_name,
            m.role,
            m.created_at AS joined_at
        FROM household_memberships m
        JOIN users u ON u.id = m.user_id
        WHERE m.household_id = $1
          AND m.user_id = $2
          AND m.status = 'active'
        "#,
    )
    .bind(household_id)
    .bind(target_user_id)
    .fetch_optional(executor)
    .await
    .map_err(|error| database_error("load household member", error))?
    .ok_or_else(member_not_found)
}

fn require_owner(membership: &MembershipRecord) -> Result<(), AppError> {
    if parse_role(&membership.role)?.is_owner() {
        Ok(())
    } else {
        Err(AppError::forbidden(
            "owner_required",
            "Only the household owner can perform this action.",
        ))
    }
}

fn household_from_record(record: HouseholdRecord) -> Result<HouseholdResponse, AppError> {
    Ok(HouseholdResponse {
        id: record.id,
        name: record.name,
        timezone: record.timezone,
        tracking_mode: parse_tracking_mode(&record.tracking_mode)?,
        allow_member_invites: record.allow_member_invites,
        role: parse_role(&record.role)?,
        created_at: record.created_at,
        updated_at: record.updated_at,
    })
}

fn member_from_record(record: MemberRecord) -> Result<MemberResponse, AppError> {
    Ok(MemberResponse {
        user_id: record.user_id,
        email: record.email,
        display_name: record.display_name,
        role: parse_role(&record.role)?,
        joined_at: record.joined_at,
    })
}

fn parse_role(value: &str) -> Result<Role, AppError> {
    Role::parse(value).ok_or_else(|| {
        tracing::error!(value, "database contains an invalid membership role");
        AppError::internal()
    })
}

fn parse_tracking_mode(value: &str) -> Result<TrackingMode, AppError> {
    TrackingMode::parse(value).ok_or_else(|| {
        tracing::error!(value, "database contains an invalid tracking mode");
        AppError::internal()
    })
}

fn normalize_timezone(value: &str) -> Result<String, AppError> {
    let timezone = value.trim();
    if timezone.is_empty() {
        return Err(AppError::unprocessable(
            "invalid_timezone",
            "Timezone must be a valid IANA timezone.",
        ));
    }
    timezone.parse::<chrono_tz::Tz>().map_err(|_| {
        AppError::unprocessable(
            "invalid_timezone",
            "Timezone must be a valid IANA timezone.",
        )
    })?;
    Ok(timezone.to_owned())
}

fn household_not_found() -> AppError {
    AppError::not_found("Household not found.")
}

fn member_not_found() -> AppError {
    AppError::not_found("Household member not found.")
}

fn invitation_not_found() -> AppError {
    AppError::not_found("Invitation is invalid or expired.")
}
