-- Phase 1: users, sessions, households, memberships, invitations, audit.

CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email TEXT NOT NULL,
    display_name TEXT NOT NULL,
    password_hash TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT users_email_normalized CHECK (email = lower(email)),
    CONSTRAINT users_email_length CHECK (char_length(email) BETWEEN 3 AND 254),
    CONSTRAINT users_display_name_length
        CHECK (char_length(btrim(display_name)) BETWEEN 1 AND 80)
);

CREATE UNIQUE INDEX users_email_key ON users (email);

CREATE TABLE sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    family_id UUID NOT NULL,
    refresh_token_hash BYTEA NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_used_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ,
    revoked_reason TEXT,
    replaced_by_session_id UUID REFERENCES sessions (id) ON DELETE SET NULL
);

CREATE UNIQUE INDEX sessions_refresh_token_hash_key
    ON sessions (refresh_token_hash);
CREATE INDEX sessions_user_id_idx ON sessions (user_id);
CREATE INDEX sessions_family_id_idx ON sessions (family_id);

CREATE TABLE households (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    timezone TEXT NOT NULL DEFAULT 'UTC',
    tracking_mode TEXT NOT NULL DEFAULT 'plan_only',
    allow_member_invites BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT households_name_length CHECK (char_length(btrim(name)) BETWEEN 1 AND 100),
    CONSTRAINT households_timezone_length CHECK (char_length(timezone) BETWEEN 1 AND 64),
    CONSTRAINT households_tracking_mode_valid
        CHECK (tracking_mode IN ('plan_only', 'cook', 'optimizer'))
);

CREATE TABLE household_memberships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    role TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'active',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    removed_at TIMESTAMPTZ,
    CONSTRAINT household_memberships_role_valid
        CHECK (role IN ('owner', 'member', 'restricted')),
    CONSTRAINT household_memberships_status_valid
        CHECK (status IN ('active', 'removed')),
    CONSTRAINT household_memberships_removed_at_matches_status
        CHECK ((status = 'removed') = (removed_at IS NOT NULL))
);

CREATE UNIQUE INDEX household_memberships_active_user_key
    ON household_memberships (household_id, user_id)
    WHERE status = 'active';
CREATE UNIQUE INDEX household_memberships_one_owner_key
    ON household_memberships (household_id)
    WHERE status = 'active' AND role = 'owner';
CREATE INDEX household_memberships_user_id_idx
    ON household_memberships (user_id)
    WHERE status = 'active';

CREATE TABLE household_invitations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    invited_by_user_id UUID NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    token_hash BYTEA NOT NULL,
    role TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    accepted_at TIMESTAMPTZ,
    accepted_by_user_id UUID REFERENCES users (id) ON DELETE RESTRICT,
    revoked_at TIMESTAMPTZ,
    CONSTRAINT household_invitations_role_valid
        CHECK (role IN ('member', 'restricted')),
    CONSTRAINT household_invitations_expiry_after_creation
        CHECK (expires_at > created_at)
);

CREATE UNIQUE INDEX household_invitations_token_hash_key
    ON household_invitations (token_hash);
CREATE INDEX household_invitations_household_id_idx
    ON household_invitations (household_id);

CREATE TABLE audit_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE RESTRICT,
    actor_user_id UUID NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    entity_type TEXT NOT NULL,
    entity_id UUID,
    action TEXT NOT NULL,
    summary JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX audit_events_household_created_idx
    ON audit_events (household_id, created_at);

CREATE FUNCTION reject_audit_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'audit_events is append-only';
END;
$$;

CREATE TRIGGER audit_events_append_only
BEFORE UPDATE OR DELETE ON audit_events
FOR EACH ROW
EXECUTE FUNCTION reject_audit_mutation();

UPDATE app_metadata
SET value = '1', updated_at = now()
WHERE key = 'schema_phase';
