# Invariants

These rules must hold for every successful transaction. They are implementation
requirements, not suggestions. Database constraints are preferred where they are
practical; service-level checks are still required for clear errors and for rules that
span rows.

## Tenant and authorization

- **TEN-1** Every household-scoped row has a non-null `household_id` except global
  catalog rows.
- **TEN-2** A user can access a household only through an active membership.
- **TEN-3** Every read and mutation of shared data includes a household predicate in the
  SQL, not only a post-fetch check.
- **TEN-4** A client-supplied household ID is never proof of access.
- **TEN-5** Removing a membership immediately prevents further access and sync.
- **TEN-6** Cross-household references are rejected by foreign keys or explicit
  validation. A recipe ingredient cannot reference another household's private
  ingredient; a planned meal cannot reference another household's recipe version.

## Ownership and membership

- **OWN-1** Each active household has exactly one `owner`.
- **OWN-2** The owner cannot be removed, demoted, or leave without transferring
  ownership atomically.
- **OWN-3** An invitation cannot grant `owner`.
- **OWN-4** `(household_id, user_id)` is unique among active memberships.
- **OWN-5** Accepting an invitation creates the membership and marks the invitation
  accepted in one transaction.
- **OWN-6** An invitation is single-use, expiring, and revocable.

## Authentication and recovery

- **AUTH-1** Passwords are hashed with Argon2id and never logged or returned.
- **AUTH-2** Refresh tokens are stored only as hashes.
- **AUTH-3** Refresh tokens rotate; reuse of an old token is detected and revokes the
  session family.
- **AUTH-4** Access tokens are short-lived and validated for signature, expiry, and
  required claims.
- **AUTH-5** Recovery codes are high-entropy, stored as hashes, single-use, and
  rate-limited.
- **AUTH-6** Successful recovery revokes all sessions for the user.
- **AUTH-7** Regenerating recovery codes invalidates all previous codes.
- **AUTH-8** Authentication errors do not reveal whether an email exists.

## Recipes

- **REC-1** A recipe version is immutable after creation.
- **REC-2** `recipe.current_version_id` references a version owned by the same recipe.
- **REC-3** Recipe quantities are positive decimals; units are compatible with the
  ingredient dimension.
- **REC-4** A recipe version's derived allergen summary matches its ingredient
  allergen relations at creation time.
- **REC-5** “Contains” and “may contain” are stored separately.
- **REC-6** A version referenced by a prepared meal cannot be hard-deleted.
- **REC-7** Editing a recipe creates a new version and updates the current pointer in
  one transaction.
- **REC-8** Allergen and dietary safety classifications are not stored as generic
  free-text recipe tags.

## Meal planning and prepared meals

- **PLAN-1** A planned meal belongs to a meal plan in the same household.
- **PLAN-2** A planned meal references a recipe version from the same household, or has
  an explicit free-text title.
- **PLAN-3** Status transitions are limited to:
  - `planned -> cooking`
  - `planned -> cooked`
  - `cooking -> cooked`
  - `planned -> skipped`
  - `planned -> cancelled`
  - `cooking -> cancelled`
- **PLAN-4** `skipped` and `cancelled` are terminal.
- **PLAN-5** Marking a planned meal cooked creates at most one prepared meal, even under
  retries.
- **PLAN-6** A prepared meal records the recipe version used, or a title for an ad-hoc
  meal.
- **PLAN-7** Historical prepared meals are not silently rewritten by recipe edits.

## Shopping

- **SHOP-1** A household has at most one `active` shopping list.
- **SHOP-2** A shopping item belongs to a list in the same household.
- **SHOP-3** Generated shopping items record their source and source reference.
- **SHOP-4** Regenerating items is idempotent per source and list; it does not duplicate
  unchecked items.
- **SHOP-5** Manual notes survive regeneration unless the user explicitly removes them.
- **SHOP-6** “Subtract pantry” is explicit and previewed; it never silently changes a
  requested quantity.
- **SHOP-7** Completing a list is transactional and records who completed it.

## Inventory

- **INV-1** Inventory is optional; no core flow may require it.
- **INV-2** Batch quantities are non-negative decimals. A zero quantity means depleted,
  not available.
- **INV-3** Consumption and waste cannot exceed available quantity without an explicit
  adjustment transaction.
- **INV-4** Inventory transactions are append-only.
- **INV-5** Current batch quantity is consistent with its transaction ledger.
- **INV-6** `use_by` and `best_before` are dates, not timestamps, unless a precise time
  is explicitly needed.
- **INV-7** Inventory-derived suggestions surface freshness and never present stale data
  as certain.
- **INV-8** Switching tracking mode never deletes data.

## Staples

- **STAPLE-1** A household has at most one status row per ingredient.
- **STAPLE-2** Staple status is one of `have`, `low`, or `out`; it carries no quantity or
  expiry.
- **STAPLE-3** Staple status is a low-confidence signal and is never used as an allergen
  or safety source.

## Units

- **UNIT-1** Quantities use `NUMERIC`, never binary floating point.
- **UNIT-2** Conversion is allowed only within the same dimension.
- **UNIT-3** Unit codes are from the controlled catalog; free-text units are not written
  to quantity-bearing rows.
- **UNIT-4** Display units do not change stored units silently.

## Dietary and allergens

- **DIET-1** A hard dietary restriction or declared allergen excludes conflicting
  recipes from recommended results.
- **DIET-2** Soft preferences may affect ordering, never safety filtering.
- **DIET-3** Allergen warnings are visibly separated from preferences.
- **DIET-4** The UI displays the medical-advice disclaimer; the app does not claim to
  replace label reading.

## Sync

- **SYNC-1** A sync operation is idempotent by `operation_id`.
- **SYNC-2** A client may not apply operations for a household it can no longer access.
- **SYNC-3** Server change sequences are monotonic per household and usable as a cursor.
- **SYNC-4** Tombstones are retained longer than the maximum supported offline window.
- **SYNC-5** A conflict returns the authoritative server row and a stable conflict code.
- **SYNC-6** Local mutation and outbox insertion are atomic on the client.
- **SYNC-7** Pull is incremental; clients do not need to download the full household on
  every sync.

## Audit, privacy, and operations

- **AUD-1** Mutations to shared household data create an audit event in the same
  transaction.
- **AUD-2** Audit events are append-only and not user-editable.
- **PRIV-1** Logs never contain passwords, raw tokens, recovery codes, invitation
  tokens, or full sensitive request bodies.
- **PRIV-2** Error responses do not expose SQL, stack traces, internal paths, or secrets.
- **PRIV-3** PII is limited to what the product needs.
- **OPS-1** Health endpoints do not require authentication and do not expose secrets.
- **OPS-2** Readiness fails closed when the database is unavailable.
- **OPS-3** Database and API ports are not publicly exposed in the development stack.

## Data consistency

- **DATA-1** Timestamps are stored in UTC as `timestamptz`.
- **DATA-2** Money, if introduced, is stored in minor units plus currency, not floating
  point.
- **DATA-3** Soft deletion is used only where restoration is a real requirement.
- **DATA-4** Unique constraints account for soft-deleted rows through partial indexes.
- **DATA-5** Every foreign key has an explicit delete policy: restrict, cascade, or set
  null. Cascades are not used for audit or shared history.
