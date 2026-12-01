-- Phase 1b: one-time hashed recovery codes for password reset.

CREATE TABLE recovery_codes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    code_hash BYTEA NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    used_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,
    CONSTRAINT recovery_codes_not_both_used_and_revoked
        CHECK (NOT (used_at IS NOT NULL AND revoked_at IS NOT NULL))
);

CREATE UNIQUE INDEX recovery_codes_code_hash_key
    ON recovery_codes (code_hash);
CREATE INDEX recovery_codes_active_user_idx
    ON recovery_codes (user_id)
    WHERE used_at IS NULL AND revoked_at IS NULL;
