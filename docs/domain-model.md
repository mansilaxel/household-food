# Conceptual Domain Model

This document defines the shared language and business rules before implementation. It
is deliberately broader than Phase 0. Phase 0 contains no domain tables.

## 1. Glossary

| Term | Meaning |
|---|---|
| User | An authenticated person. A user may belong to multiple households. |
| Household | The tenant and sharing boundary. All shared data belongs to one household. |
| Membership | The role of a user in a household. |
| Owner | The single transferable household member with full control. |
| Member | A household member who can edit shared cooking content. |
| Restricted | A household member with read/limited participation rights. |
| Invitation | A time-limited, single-use link/QR grant to join a household. |
| Recipe | A stable household-owned recipe identity. |
| Recipe version | An immutable snapshot of a recipe's ingredients and steps. |
| Ingredient | A canonical food item used in recipes, shopping, and inventory. |
| Unit | A controlled measurement unit with a dimension. |
| Allergen | One of the EU-14 allergens. A safety classification. |
| Dietary restriction | A member's hard medical or ethical exclusion. |
| Dietary preference | A soft preference used for ranking, not hard exclusion. |
| Cuisine | A cultural/regional food category, such as Italian or Belgian. |
| Meal family | The role of a meal, such as breakfast, lunch, dinner, or snack. |
| Recipe tag | Household or curated non-safety metadata. |
| Meal plan | A dated collection of planned meals, usually a week. |
| Planned meal | A flexible slot on a date, optionally containing a recipe. |
| Prepared meal | A record that a planned or ad-hoc meal was actually cooked. |
| Leftover | An available portion of a prepared meal stored for later. |
| Inventory batch | A quantity of an ingredient at a location with optional dates. |
| Inventory transaction | An append-only change to an inventory batch or ingredient stock. |
| Shopping list | The household's active list of things to buy. |
| Tracking mode | The household's chosen depth: `plan_only`, `cook`, or `optimizer`. |
| Sync operation | An idempotent client mutation submitted to the server. |
| Change log | An ordered server record of household changes used for sync. |

## 2. Bounded contexts

```mermaid
flowchart TB
  Identity[Identity and access]
  Household[Household and membership]
  Catalog[Food catalog]
  Recipes[Recipes]
  Planning[Meal planning and history]
  Shopping[Shopping]
  Inventory[Inventory and waste]
  Recommendations[Recommendations]
  Sync[Offline sync]
  Audit[Audit]

  Identity --> Household
  Household --> Recipes
  Household --> Planning
  Household --> Shopping
  Household --> Inventory
  Catalog --> Recipes
  Catalog --> Shopping
  Catalog --> Inventory
  Recipes --> Planning
  Planning --> Shopping
  Planning --> Inventory
  Inventory --> Recommendations
  Recipes --> Recommendations
  Planning --> Recommendations
  Household --> Recommendations
  Sync --> Shopping
  Audit --> Household
```

Modules may read another module's public read model through its service. They must not
write another module's tables directly.

## 3. Identity and access

### User

- Stable UUID.
- Unique normalized email.
- Password hash using Argon2id.
- Display name.
- Status: `active`, `disabled`.
- Email verification is a future flag/state, not required in the first release.
- Timestamps in UTC.

### Session

- Opaque refresh token hash, never the raw token.
- Device label, creation time, last-used time, expiry, revocation time.
- Access tokens are short-lived and not stored server-side.
- Rotation and reuse detection are required.

### Recovery code

- Belongs to one user.
- High-entropy code shown once.
- Stored as a keyed hash.
- Single-use; use is recorded.
- Regeneration invalidates all previous codes.
- Successful recovery revokes all sessions.

### Authorization model

- A request is authenticated before household access is resolved.
- A user may access a household only through an active membership.
- Roles are `owner`, `member`, `restricted`.
- Authorization is enforced in services and reinforced in scoped SQL.
- Client-provided household IDs are never proof of access.

## 4. Household and membership

### Household

- UUID, display name, optional description.
- Default timezone, locale, measurement system, week start, currency.
- Tracking mode: `plan_only`, `cook`, `optimizer`.
- Exactly one active owner.
- Archived households are read-only pending deletion/export policy.

### Membership

- `(household_id, user_id)` unique among active memberships.
- Role: `owner`, `member`, `restricted`.
- Joined, invited-by, last-active, and removal metadata.
- A removed member loses access immediately; historical audit references remain.

### Invitation

- High-entropy token stored hashed.
- Household, invited email/name (optional), role, created-by, expiry.
- Status: `pending`, `accepted`, `revoked`, `expired`.
- Single use. Cannot grant `owner`.
- Accepting an invitation creates a membership atomically.

### Household settings

- One row per household.
- Timezone, locale, measurement system, week start, currency.
- Tracking mode.
- Optional preferences such as default servings.
- Settings are validated enums/codes, not unvalidated free-form JSON.

## 5. Food catalog

### Ingredient

- Canonical name, optional plural/display name.
- Category: produce, dairy, meat, fish, bakery, pantry, frozen, beverage, other.
- Default unit.
- Optional notes, aliases, and localized names.
- `is_whole_food` or processing metadata only if useful for recommendation.
- Ingredients are global curated data plus household-private additions where needed.

### Ingredient alias and localization

- Separate from the ingredient so search and translation do not corrupt the canonical
  name.
- Unique normalized alias within a locale.
- Household-private aliases must not leak across households.

### Unit

- Controlled catalog, not free text.
- Dimensions: mass, volume, count, time, temperature.
- Base unit per dimension (for example gram, millilitre, piece).
- Conversion factor within the dimension.
- Display symbols and localization.
- No arbitrary cross-dimension conversion.

### Allergen

- EU-14 list, stable codes:
  cereals containing gluten, crustaceans, eggs, fish, peanuts, soybeans, milk,
  nuts, celery, mustard, sesame, sulphites, lupin, molluscs.
- Ingredient-to-allergen relation.
- Explicit “may contain” is separate from “contains”.
- Allergen safety overrides preferences and recommendations.

### Taxonomy axes

Keep these separate:

- `ingredient_category`
- `cuisine`
- `meal_family`
- `dietary_tag` (soft compatibility, such as vegetarian)
- `recipe_tag` (non-safety metadata)
- `allergen`
- `member_dietary_restriction` (hard exclusion)

Do not use one generic tag table for safety and discovery metadata.

## 6. Recipes

### Recipe

- Household-owned stable identity.
- Title, description, default servings, prep/cook time.
- Current version pointer.
- Status: `active`, `archived`.
- Created/updated audit metadata.
- Optional cuisine, meal families, dietary tags, and tags through explicit relations.

### Recipe version

- Immutable snapshot.
- Version number per recipe.
- Ingredients with quantity, unit, ingredient, preparation note, optional flag.
- Ordered steps.
- Serving count for the version.
- Allergen summary derived from ingredients at version creation.
- Explicit “may contain” declarations.
- Once referenced by a prepared meal, it cannot be hard-deleted.

### Recipe ingredient

- Recipe version, ingredient, decimal quantity, unit, optional flag, note.
- Quantity must be positive; zero is represented by omission or an explicit optional
  “to taste” model, not by a zero quantity.
- Unit must be compatible with the ingredient's default dimension where applicable.

### Editing rules

- Editing a recipe creates a new version.
- The current-version pointer changes atomically.
- Historical versions remain readable.
- Recipe metadata edits that do not affect ingredients/steps may be versioned too, for
  a simple and auditable model.
- No per-meal recipe snapshot is needed; the meal references the immutable version.

## 7. Meal planning and history

### Meal plan

- Household-owned date range, typically a week.
- Timezone and week start come from household settings.
- May be regenerated from routines later.
- A planned meal belongs to exactly one meal plan.

### Planned meal

- Date, optional meal family, optional recipe version, optional free-text title.
- Servings.
- Notes.
- Status: `planned`, `cooking`, `cooked`, `skipped`, `cancelled`.
- Ordering within a day may be explicit, but the model must tolerate meals without a
  family.
- A planned meal may be ad hoc (title only) or recipe-based.

### State machine

```text
planned --start--> cooking --finish--> cooked
planned ---------------------------> skipped
planned ---------------------------> cancelled
cooking ---------------------------> cancelled
```

Rules:

- Only `planned` can become `cooking`.
- Only `cooking` or `planned` can become `cooked` (allow quick “mark cooked”).
- `skipped` and `cancelled` are terminal for that occurrence.
- Marking cooked creates exactly one prepared meal, idempotently.
- Corrections are audit events; do not silently rewrite historical timestamps.

### Prepared meal

- Created when a planned or ad-hoc meal is cooked.
- References the recipe version used, or captures a title for ad-hoc meals.
- Actual cooked date/time, actual servings, eater(s) optional.
- Consumption can be recorded incrementally.
- Can produce leftover portions and inventory consumption transactions.

### Leftover

- Belongs to a prepared meal.
- Portions or quantity plus unit.
- Storage location (fridge, freezer, pantry).
- Stored-at, use-by/best-before, status: `available`, `consumed`, `frozen`,
  `discarded`.
- Actions: eat, freeze, discard, adjust.
- Leftovers are part of the `cook` tracking mode and above.

### Routine (later)

- A reusable pattern that generates planned meals.
- Not a separate meal type.
- Generation is idempotent and does not overwrite manual edits silently.

## 8. Shopping

### Shopping list

- At most one active list per household.
- Status: `active`, `completed`, `archived`.
- Created-by, completed-by, timestamps.
- A completed list is retained for history.

### Shopping item

- List, display name or ingredient reference.
- Decimal quantity and unit where known.
- Source: `manual`, `recipe`, `meal_plan`, `low_stock`.
- Source reference for generated items.
- Checked state, checked-by, note.
- Soft-removed or deleted according to sync policy.
- Generated items are idempotent per source and list.

### Behavior

- Adding a recipe to a plan can offer to add missing ingredients.
- Regenerating a shopping list must preview changes.
- “Subtract pantry” is explicit and never silently discards requested quantities.
- Checked items can be unchecked before completion.
- Completing a list archives it and starts a fresh active list when needed.
- Offline editing is supported in Phase 4.

## 9. Inventory and waste

Inventory is optional. The domain supports it from the start, but only `optimizer`
households see full batch tracking.

### Inventory location

- Household-defined or default locations: pantry, fridge, freezer, other.
- Name and ordering.

### Inventory batch

- Ingredient, quantity, unit, location.
- Acquired-at, best-before, use-by.
- Source: manual, shopping, prepared meal, adjustment.
- Status: `available`, `depleted`, `discarded`.
- Quantity may be zero only when depleted; otherwise positive.
- Expiry dates are dates, not timestamps, unless a precise time is genuinely needed.

### Inventory transaction

Append-only ledger:

- Batch or ingredient stock.
- Type: `add`, `consume`, `waste`, `freeze`, `transfer`, `adjust`.
- Quantity delta and resulting quantity.
- Actor, timestamp, reason/note.
- Recipe/prepared-meal reference where applicable.

Rules:

- The ledger is the audit trail.
- Consumption and waste cannot exceed available quantity without an explicit
  adjustment.
- Corrections are new transactions, not edits to old ones.
- A batch's current quantity is consistent with its transactions.

### Staples (cook mode)

- A household-curated subset of common ingredients with status `have`, `low`, or `out`.
- No quantity, expiry, or transaction ledger.
- Used as a low-confidence signal for “what can I cook?” and shopping suggestions.
- One-tap updates; never presented as exact stock.
- Separate from inventory batches so `cook` households do not need precision.
- Optimizer households may keep staples as a fast overview, but batches remain the
  authoritative quantity source.

### Tracking modes

| Mode | Enabled behavior |
|---|---|
| `plan_only` | Recipes, meal plans, shopping. No inventory. |
| `cook` | + prepared meals, leftovers, quick staple status. |
| `optimizer` | + inventory batches, expiry, FEFO, waste stats, budget. |

Switching modes preserves data. Recommendations must not assume inventory is complete.

## 10. Ratings and recommendations

### Rating

- User, recipe, score (small fixed scale), optional note.
- One active rating per user per recipe, editable.
- Ratings from a household member are visible according to household policy.

### Recommendation signals

- Household ratings and history.
- Member hard restrictions and soft preferences.
- Cuisine and meal-family preferences.
- Available/expiring inventory, when fresh.
- Planned-meal variety and repetition.
- Preparation time and servings.

Rules:

- Hard allergen/dietary exclusions are filters, not negative scores.
- Stale inventory is ignored or heavily discounted.
- Recommendations explain the main signals in plain language.
- Missing data must not break results.

## 11. Audit and sync support

### Audit event

- Household, actor, entity type/id, action, timestamp.
- Safe structured summary; no secrets.
- Written in the same transaction as the mutation.
- Read-only through the API; not user-editable.

### Sync operation

- Client-generated operation ID for idempotency.
- Household, device/client ID, entity type/id, base version, operation type, payload.
- Server receive time and result: `applied`, `duplicate`, `conflict`, `rejected`.

### Change log

- Monotonic server sequence per household.
- Entity type/id, operation, changed fields or full row, tombstone flag.
- Supports incremental pull with a cursor.
- Retention must exceed the maximum plausible offline period.

## 12. Cross-cutting invariants

See [invariants.md](invariants.md) for the enforceable rule list.

## 13. Explicit non-goals for the first release

- Calorie/macro tracking.
- Grocery price comparison or store integration.
- Social feeds or public recipe sharing.
- Meal delivery ordering.
- Barcode scanning and receipt import.
- Image uploads.
- Multi-tenant organizations beyond households.
- Offline editing of recipes or meal plans.
- Recommendations based on medical diagnosis.
