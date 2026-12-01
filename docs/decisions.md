# Decision Log

This file records product and architecture decisions that are binding until explicitly
superseded. Each decision includes the reason and the consequences we accept.

## D-001: Modular monolith, versioned REST API

**Decision:** Build one Rust/Axum application organized by business module, exposing a
versioned REST API under `/api/v1`. Do not introduce microservices, Redis, a message
broker, or Kubernetes at this stage.

**Why:** A household application has a small, highly relational domain. A single
deployable unit keeps transactions, authorization, and operations simple.

**Consequences:** Modules must not reach into each other's internals. Cross-module
work goes through application services. If a module later needs to be extracted, its
HTTP contract and data ownership must already be clear.

## D-002: Technology stack

**Decision:** Flutter/Dart with Material 3, Drift, Riverpod, and GoRouter for mobile;
Rust with Tokio, Axum, SQLx, and PostgreSQL for the API; Docker Compose for local
development.

**Why:** These are stable, open-source tools with strong typing, good offline support,
and no mandatory paid service.

**Consequences:** The API is the source of truth. Mobile may cache data locally but
must not silently diverge from server rules.

## D-003: Roles are owner, member, and restricted

**Decision:** Each household has exactly one transferable `owner`, plus any number of
`member` and `restricted` users. There is no separate `admin` role.

- `owner`: full control, including membership, roles, household settings, and transfer
  of ownership.
- `member`: can edit recipes, meal plans, shopping lists, and inventory; can invite
  users if the owner allows it.
- `restricted`: can view shared content, check shopping items, rate recipes, and make
  suggestions, but cannot edit shared content or settings.

**Why:** Three roles are enough for a household. A fourth role adds permission-matrix
complexity without solving a clear problem.

**Consequences:** Permissions are checked server-side on every operation. The owner
cannot be removed or demoted without transferring ownership first. Invitations cannot
grant ownership.

## D-004: Email/password authentication, no MFA initially

**Decision:** Use email and password authentication. Do not require MFA in the first
release. Do not require email verification at signup. Offer one-time recovery codes
for password reset because an email provider is not yet chosen.

**Why:** This keeps onboarding self-hostable and avoids making account recovery depend
on an undecided external service.

**Consequences:** Passwords must be hashed with Argon2id. Sessions are revocable.
Recovery codes are high-entropy, shown once, stored only as hashes, single-use, and
invalidated when regenerated. Recovering an account revokes all existing sessions.
Email verification and email-based reset can be added later without changing the core
account model.

## D-005: Invitations use a link and QR code first

**Decision:** Invite household members with a high-entropy invitation token delivered
as a shareable link and QR code. Email delivery is a later integration.

**Why:** It works offline from the server's perspective, avoids an email dependency,
and is convenient in person.

**Consequences:** Invitation tokens are stored hashed, expire, are single-use, and can
be revoked. An invitation cannot grant ownership. The inviter must be an owner or an
authorized member.

## D-006: Recipe versions are immutable

**Decision:** A recipe has a stable identity and a current immutable version. Editing a
recipe creates a new version; it does not mutate historical versions.

**Why:** Meal history and prepared meals must be able to show what was actually cooked.
Silent recipe edits make history and allergen records unreliable.

**Consequences:** Recipe lists show the current version. Meal history references the
version used. Version creation is transactional with the current-version pointer. Hard
deletion of a version used by history is forbidden; archive or anonymize instead.

## D-007: Flexible planned-meal slots; routines generate plans

**Decision:** Model planned meals as flexible slots on a date, optionally associated
with a meal family such as breakfast, lunch, dinner, or snack. Do not model routine
meals as a separate meal entity. Routines are reusable templates that generate planned
meals.

**Why:** Households do not eat on a perfect weekly grid. A flexible slot handles
ordinary plans, ad-hoc meals, and later routine generation without parallel models.

**Consequences:** A planned meal may contain a recipe version, a free-text title, or
both. A planned meal has an explicit lifecycle:

```text
planned -> cooking -> cooked
planned -> skipped
planned -> cancelled
```

Only `cooked` creates a prepared-meal record. Corrections are recorded as new audit
events rather than silently erasing history.

## D-008: Offline v1 covers the shopping list only

**Decision:** In the first offline release, the shopping list is editable offline. Meal
plans and recipes are cached read-only. Editing meal plans requires connectivity.

**Why:** Shopping is the highest-value offline workflow and has naturally simple
operations. Offline meal planning would pull recipe versions, units, servings, and
conflict resolution into the first sync implementation.

**Consequences:** The sync engine is designed for the shopping list first but must not
preclude later entities. Recipes and plans may be viewed offline, with a clear
read-only indicator. The sync contract is documented before implementation.

## D-009: Shopping items retain their source

**Decision:** Every shopping-list item records its origin: manual, recipe, meal plan,
or low-stock/inventory. Generated items are idempotent and do not silently duplicate.

**Why:** Users need to understand why an item is on the list. Regenerating a list after
a plan change must not create duplicates or erase manual notes.

**Consequences:** A household has at most one active shopping list. Completed lists are
archived. Checked items retain their source and can be restored. “Subtract pantry”
behavior is explicit and shown before applying.

## D-010: Decimal quantities with dimension-specific units

**Decision:** Store ingredient quantities as decimal values plus a unit code. Convert
only within compatible dimensions (mass, volume, count, time, temperature). Do not
allow arbitrary user-defined conversion factors in the first release.

**Why:** Floating-point quantities and free-text units create incorrect shopping
amounts and unreliable recipe scaling.

**Consequences:** Database columns use `NUMERIC`, not floating point. The unit catalog is
controlled and versioned. Cross-dimension conversion is rejected. Household locale and
measurement system determine display defaults, not storage.

## D-011: EU-14 allergens are hard restrictions

**Decision:** Use the EU-14 allergen taxonomy. A user's or household member's declared
allergen is a hard exclusion, not a scoring preference. Dietary preferences are soft
filters.

**Why:** An allergen mistake can cause serious harm. Safety rules must not be blended
with “I prefer less dairy” ranking.

**Consequences:** Allergen conflicts are enforced and explained. Recipes must show
derived allergen warnings from ingredients, plus a separate explicit “may contain”
field. The UI includes a clear disclaimer that the app does not replace medical advice
or label reading.

## D-012: Taxonomy axes are separate

**Decision:** Keep these concepts separate instead of overloading one tag system:

- Ingredient category
- Cuisine
- Diet compatibility
- Meal family
- Recipe tags
- Allergens
- User dietary restrictions

**Why:** A single free-text tag table cannot enforce allergen safety, filter by cuisine,
and express meal role without ambiguity.

**Consequences:** Some join tables are deliberately separate. Filtering and
recommendation code must use the correct axis. Household-created tags are allowed only
for non-safety metadata.

## D-013: Inventory is optional and progressive

**Decision:** Each household chooses one `tracking_mode`:

- `plan_only`: recipes, meal plans, shopping lists. No inventory.
- `cook`: adds prepared meals, leftovers, and quick staple status.
- `optimizer`: adds full inventory batches, expiry, FEFO, waste statistics, and budget.

The domain model supports full inventory from the start, but the UI exposes it only
when the household opts in.

**Why:** Full pantry tracking has poor long-term adoption. Low-friction leftovers and
shopping workflows are more valuable to most households. Optional depth serves both
types of users without forcing precision on everyone.

**Consequences:** Core flows never depend on inventory. Inventory-derived suggestions
must show freshness confidence and must not present stale data as fact. Switching modes
does not delete data. Prepared meals and leftovers are implemented before full batch
inventory.

## D-014: No images in the initial product

**Decision:** Do not add recipe images, avatars, or image upload/storage in the first
release.

**Why:** Images add storage, moderation, backup, bandwidth, and privacy complexity
before the core workflow is proven.

**Consequences:** No image columns or upload endpoints are created now. The API may
return a future-compatible placeholder field only if it does not imply storage. Adding
images later is a deliberate migration.

## D-015: Production deployment is deferred

**Decision:** Do not choose or build the production deployment during Phase 0. The local
development environment uses Docker Compose. When deployment begins, prefer a single
Linux host running Compose behind the existing Apache reverse proxy, with PostgreSQL on
a persistent volume and encrypted, restore-tested backups.

**Why:** Deployment decisions are easier after the API and mobile app have a working
shape. Apache is already familiar to the operator, so adding Caddy would add a service
without a clear benefit.

**Consequences:** No production Compose file, TLS configuration, or backup automation is
committed yet. Production secrets never live in the repository. HTTPS terminates at
Apache. Database ports are never exposed publicly.

## D-016: UUID identifiers, UTC timestamps, explicit deletion policy

**Decision:** Use UUID primary keys generated by the application or database. Store
timestamps in UTC as `timestamptz`. Use soft deletion only for user-restorable content;
use hard deletion for short-lived operational records where appropriate.

**Why:** UUIDs support offline-created identifiers and avoid exposing sequential counts.
UTC avoids timezone ambiguity. A blanket soft-delete rule leaks data and complicates
uniqueness.

**Consequences:** Unique constraints use partial indexes where soft-deleted rows must
not block re-creation. API timestamps are RFC 3339 UTC. Client display converts to the
household timezone.

## D-017: Stable error contract

**Decision:** API errors use `application/problem+json` (RFC 9457) with a stable
machine-readable `code`, human-readable `detail`, HTTP status, and field errors where
applicable. Return `x-request-id` in the response header for support.

**Why:** Mobile clients need stable branching behavior and users need useful messages.

**Consequences:** Error codes are treated as API contracts. Do not leak SQL errors,
stack traces, secrets, or internal paths. Validation errors identify fields without
exposing sensitive values.

## D-018: Audit mutable shared data

**Decision:** Mutating operations on shared household data create audit events with
actor, household, entity, action, timestamp, and a safe summary. Audit events are not
user-editable.

**Why:** Households share control. Members need accountability and the ability to
understand changes.

**Consequences:** Audit writes participate in the same transaction as the mutation.
Audit payloads avoid secrets and sensitive free text where possible. Retention policy
is decided before production.

## D-019: Recovery codes are one-time and hashed

**Decision:** Generate a set of high-entropy recovery codes, show them once, store only
keyed hashes, and invalidate each code after use. Regenerating codes invalidates all
previous codes. Successful recovery revokes all sessions.

**Why:** This provides account recovery without an email provider and limits the damage
from a database read.

**Consequences:** Codes are rate-limited and single-use. A used code cannot be reused
even if the new password is later changed. Recovery events are audited.

## D-020: Recommendations treat inventory as optional evidence

**Decision:** Recommendations may use ratings, meal history, expiring inventory, and
household preferences. Inventory is an optional signal, never a prerequisite. Stale
inventory is down-weighted or ignored.

**Why:** Most households will not maintain perfect quantities. The app must remain
useful when inventory is empty or old.

**Consequences:** Recommendation responses can explain which signals were used and how
fresh they are. Missing inventory does not break the feature. Safety restrictions
always override optimization.

## D-021: Testing is layered and CI-enforced

**Decision:** Use Rust unit/integration tests, PostgreSQL-backed `sqlx::test` tests,
Flutter widget tests, and later Flutter integration tests. Formatting and linting are
required in CI.

**Why:** Tenant isolation, sync conflicts, and allergen rules are too important to rely
on manual testing.

**Consequences:** Tests requiring PostgreSQL use a dedicated test database. CI uses a
service container. Security-sensitive modules require negative tests and cross-tenant
tests.

## D-022: Observability starts with structured logs and health checks

**Decision:** Phase 0 provides JSON-capable structured logs, request IDs, liveness, and
readiness. Metrics and distributed tracing are deferred.

**Why:** These basics make local development and early deployments debuggable without
adding an observability stack.

**Consequences:** Logs must never contain passwords, tokens, recovery codes, or full
request bodies. Correlation IDs propagate in responses. A metrics/tracing backend is a
later decision.

## D-023: Localization in English, Dutch, and French

**Decision:** Support English (`en`), Dutch (`nl`), and French (`fr`) across both the
mobile app and seeded backend catalogs.

- Mobile UI strings use Flutter `flutter_localizations` + `intl` + ARB files
  (`app_en.arb`, `app_nl.arb`, `app_fr.arb`) with compile-time `AppLocalizations`.
  The app defaults to the device locale (falling back to `en`) and offers an optional
  in-app language override.
- Backend seeded catalogs (units, EU-14 allergens, categories, cuisines, diets, meal
  families, and global standard ingredients) store canonical codes plus `en`, `nl`, and
  `fr` labels, resolved via the `Accept-Language` header with `en` fallback.
- API errors continue to return stable machine-readable `code`s (`D-017`), which the
  mobile app maps to localized messages.
- User-entered content (household names, local ingredients, recipes) stays in the
  language entered by the user.

**Why:** Supporting `en`, `nl`, and `fr` cleanly from Phase 2 avoids retrofitting
hundreds of hardcoded strings later and makes seeded ingredients and allergen warnings
immediately understandable in each language.

**Consequences:** New mobile UI strings must be added to all three ARB files. Backend
catalog queries accept a resolved locale and search across localized labels.

## D-024: Curated global ingredient library; local ingredients stay local

**Decision:** Seed a practical global library of standard everyday ingredients (~120–150
items) with categories, compatible unit dimensions, EU-14 allergen links, and
`en`/`nl`/`fr` names. Household-created ingredients have a non-null `household_id` and
remain strictly private to that household; they are never promoted or shared globally.

**Why:** A practical standard library removes friction when entering recipes while
keeping the catalog maintainable. Keeping custom ingredients strictly local avoids
moderation, deduplication, and tenant-leakage risks.

**Consequences:** Ingredient queries return global rows (`household_id IS NULL`) unioned
with the authenticated household's own rows. Cross-household ingredient references are
rejected (`TEN-6`).

## D-025: Recipe import from photo is a draft pre-filler (deferred)

**Decision:** When recipe photo import (cookbook page, screenshot, handwritten note) is
added in a later phase, it must work as a **draft pre-filler** into the existing recipe
editor rather than auto-saving recipes. The uploaded image is processed transiently in
memory and discarded immediately — preserving `D-014` (no image storage).

**Why:** Manual recipe entry has high friction, and a vision LLM (or OCR + parser) can
extract title, servings, times, ingredients, units, and steps in one pass. Keeping a
human review step protects unit normalization (`D-010`) and allergen safety (`D-011`).

**Consequences:**
- Extracted ingredient names are fuzzy-matched against global + household local
  ingredients; unmatched lines are highlighted for the user to pick or create locally.
- Extracted units must map to the controlled unit catalog and compatible dimensions.
- Allergen safety is never delegated to the parser/LLM; derived allergens are still
  computed from matched ingredients and reviewed by the user before saving.
- Provider choice (cloud Vision LLM vs. on-device OCR) and rate/quota limits are decided
  when the feature is scheduled, and may be gated as an optional/paid capability (`D-026`).

## D-026: Optional features, toggles, and future paid entitlements

**Decision:** Core household workflows (recipes, meal planning, shopping lists, allergen
safety) remain always-on. Optional or potentially paid capabilities (for example:
nutrition/kcal per meal, AI/photo recipe import, advanced optimizer/waste analytics)
must be designed as **additive, toggleable modules** gated by server-resolved household
or user entitlements and preferences.

**Why:** Different households want different levels of complexity (some do not want
calorie counts shown at all), and future monetization or cost-bearing features (such as
AI photo parsing) require clean server-side gating without refactoring core tables or
breaking core flows.

**Consequences:**
- Core domain tables and endpoints must never depend on optional modules being enabled.
- Optional feature data lives in nullable columns or dedicated extension tables (e.g.,
  nutrition metadata), never interleaved as mandatory fields in core payloads.
- Entitlements / feature flags are evaluated server-side (and exposed to the mobile
  client as a small capability map so the UI hides disabled features cleanly) — never
  trusted from client-only state alone.
- Users/households can also disable optional UI features they do not want (such as
  kcal display), independent of billing tier.

## Superseding decisions

To supersede a decision, add a new entry with a new ID that explicitly names the old
decision, the reason for the change, and the migration impact. Do not rewrite history
silently.
