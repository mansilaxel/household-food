# Architecture

## 1. Product context

Household Food is a mobile-first application for a small group of people who share
recipes, meal plans, shopping, and optionally food inventory. It is not a social
network, a commercial delivery platform, or a nutrition tracker.

The primary user value is:

1. Decide what to eat with less friction.
2. Turn a meal plan into a usable shopping list.
3. Know what is already at home when that information is trustworthy.
4. Waste less food without making tracking feel like a second job.

## 2. System context

```mermaid
flowchart LR
  User[Household member] --> Mobile[Flutter Android app]
  Mobile -->|HTTPS JSON /api/v1| API[Rust Axum API]
  Mobile <--> Local[(Drift/SQLite cache)]
  API --> DB[(PostgreSQL)]
  API --> Files[(Future object storage only if images are approved)]
  Admin[Operator] -->|Apache reverse proxy + TLS| API
```

There is no direct database access from the mobile app. The API is the only writer to
PostgreSQL. The mobile local database is a cache and offline work queue, not a second
source of truth for shared household data.

## 3. Architectural principles

- **Modular monolith first.** One deployable API, clear module boundaries, one
  database. No microservices, Redis, or Kubernetes in the initial architecture.
- **Household is the tenant boundary.** Every shared row is scoped to exactly one
  household. Authorization is enforced server-side for every request.
- **Mobile is offline-capable where it matters.** Shopping works offline first; recipes
  and plans are cached read-only until later phases.
- **Safety rules are explicit.** Allergens are hard exclusions, not ranking signals.
- **Optional depth.** Inventory is opt-in through a tracking mode. Core flows never
  depend on it.
- **Immutable history where correctness matters.** Recipe versions and prepared meals
  preserve what was actually used.
- **Small, typed contracts.** REST DTOs, stable error codes, OpenAPI, and generated or
  hand-checked client types.
- **No secrets in the repository.** Local `.env`, production environment injection.

## 4. Repository layout

```text
.
├── apps
│   ├── api
│   │   ├── migrations
│   │   ├── src
│   │   │   ├── config.rs
│   │   │   ├── http
│   │   │   ├── modules
│   │   │   ├── state.rs
│   │   │   └── telemetry.rs
│   │   └── tests
│   └── mobile
│       ├── android
│       ├── lib
│       │   ├── app
│       │   ├── core
│       │   └── features
│       └── test
├── docs
├── infrastructure
│   ├── compose.yaml
│   └── docker
└── README.md
```

## 5. API module structure

The API is organized by business capability, not by technical layer.

```text
src/
├── main.rs                 Process entry point
├── lib.rs                  Library surface for integration tests
├── config.rs               Environment validation
├── telemetry.rs            Structured logging setup
├── state.rs                Shared application state, database pool
├── http/
│   ├── mod.rs              Router composition and middleware
│   ├── error.rs            Problem+JSON error contract
│   └── health.rs           Liveness and readiness
└── modules/                Added in later phases
    ├── auth/
    ├── households/
    ├── recipes/
    ├── planning/
    ├── shopping/
    ├── inventory/
    ├── recommendations/
    ├── sync/
    └── audit/
```

Each module should contain only what it needs:

```text
modules/<name>/
├── mod.rs
├── domain.rs               Entities, value objects, state transitions, rules
├── service.rs              Use cases and transactional boundaries
├── repository.rs           SQLx persistence
├── http.rs                 Routes, extractors, DTO mapping
└── dto.rs                  Request/response types, where not kept in http.rs
```

Rules:

- A module owns its tables. Other modules use its service API, not its repository.
- Shared primitives (IDs, money, units, timestamps, pagination) live in `shared`.
- HTTP handlers do not contain business rules or raw SQL.
- Database transactions are opened in the service layer.
- Authorization checks happen before mutations and are repeated in the repository
  query predicate for tenant-scoped data.
- No module may accept a household ID from the client as proof of access. The
  authenticated membership is resolved first.

## 6. HTTP conventions

- Base path: `/api/v1`.
- JSON request and response bodies, UTF-8.
- Errors: `application/problem+json` with `type`, `title`, `status`, `detail`, `code`,
  and optional field errors.
- IDs: UUID strings.
- Timestamps: RFC 3339 UTC.
- Pagination: cursor-based for lists that can grow; small fixed lists may return all.
- Filtering: explicit query parameters, allow-listed fields.
- Idempotency: required for sync operations and for retryable create operations.
- Authentication: bearer access token for mobile, with refresh rotation. Web cookies
  come later.
- OpenAPI is the contract. Add `utoipa` or equivalent when domain endpoints appear.

Phase 0 exposes only:

```text
GET /health/live
GET /health/ready
```

## 7. Data and transaction rules

- PostgreSQL is the source of truth.
- Every mutation that changes shared state is transactional.
- The tenant predicate is part of the SQL, not only an application check.
- Allergen, ownership, unit, and state-transition rules are enforced in the domain and
  database where practical.
- Prefer database constraints for invariants that must never be violated:
  - foreign keys
  - unique partial indexes
  - `CHECK` constraints for positive quantities and valid statuses
  - `NUMERIC` for quantities
- Use an outbox/change-log table for sync. Do not rely on timestamps alone.

## 8. Flutter structure

```text
lib/
├── main.dart
├── app/
│   ├── app.dart
│   ├── router/
│   └── theme/
├── core/
│   ├── config/
│   ├── database/           Drift setup, later phase
│   ├── network/            API client, auth interceptor, later phase
│   ├── sync/               Outbox and pull engine, later phase
│   └── ui/                 Shared widgets
└── features/
    ├── auth/
    ├── household/
    ├── recipes/
    ├── planning/
    ├── shopping/
    ├── inventory/
    └── settings/
```

Each feature follows a pragmatic three-part split:

```text
features/<name>/
├── data/                   API client, local DAO, repositories
├── domain/                 Models and feature rules
└── presentation/           Screens, widgets, Riverpod providers
```

- Riverpod owns application state and dependency wiring.
- GoRouter owns navigation and deep links.
- Drift owns local persistence. Screens read streams from repositories, not directly
  from the database.
- The network layer is isolated behind a repository so UI code does not know whether a
  result came from cache or the server.
- Offline mutations go through an outbox. Do not fire-and-forget from widgets.

## 9. Offline and sync boundaries

Version 1: shopping list editable offline; recipes and meal plans cached read-only.

- Each local mutation writes the local row and an outbox operation atomically.
- The sync engine pushes operations in order and pulls server changes by a monotonic
  household sequence.
- The server is authoritative for conflicts and returns the resulting row.
- Tombstones are retained long enough for every active client to observe deletion.
- The client stores a last-pulled cursor and a schema version.
- Sync is per household and per authenticated user; membership revocation must stop
  further sync.

See [sync.md](sync.md) for the contract.

## 10. Security architecture

- Household membership is resolved before any household-scoped operation.
- Every repository query includes `household_id` for shared data.
- Passwords use Argon2id.
- Access tokens are short-lived. Refresh tokens are opaque, hashed at rest, rotated,
  and revocable.
- Recovery codes are one-time and hashed.
- Invitation tokens are high-entropy, hashed, expiring, and single-use.
- Rate-limit login, recovery, invitation acceptance, and expensive generation
  endpoints.
- TLS terminates at Apache in production. The API is not exposed directly.
- CORS is denied by default and allow-listed only when a web client exists.
- Request bodies, timeouts, and query limits are bounded.
- Logs never contain passwords, tokens, recovery codes, or full sensitive bodies.

See [security.md](security.md) for the threat model.

## 11. Observability

Phase 0:

- Structured logs with `tracing`.
- JSON logs in containers, pretty logs for local development.
- Request IDs accepted from `x-request-id` or generated.
- Liveness and readiness endpoints.
- Panic-safe HTTP server and graceful shutdown on `SIGINT`/`SIGTERM`.

Later:

- Metrics for request latency, error rate, sync failures, and database pool saturation.
- Optional OpenTelemetry traces. Do not add a backend until deployment needs it.
- Audit events for shared-data mutations.

## 12. Local development topology

```mermaid
flowchart LR
  Dev[Developer] --> Flutter[Flutter app on host/emulator]
  Flutter -->|http://10.0.2.2:8080| API[API container :8080]
  API --> PG[(PostgreSQL container :5432)]
  Dev -->|cargo run| APIHost[API on host :8080]
  APIHost --> PG
```

Only loopback ports are published. The database volume survives `make down` and is
removed by `make clean`.

## 13. Production direction (not implemented in Phase 0)

When deployment begins, the working assumption is:

- One Linux host.
- Docker Compose running PostgreSQL and the API.
- Apache terminating TLS and proxying `/api/` to the API container or loopback port.
- PostgreSQL on a persistent volume, not publicly exposed.
- Encrypted `pg_dump` backups with a tested restore procedure.
- Migrations run explicitly as a release step, not blindly by every replica.
- Secrets injected by the host environment or a root-owned env file.
- No database or API port exposed publicly.

This is a direction, not a committed deployment design. Revisit it before production.

## 14. Open decisions

These do not block Phase 0:

1. Final product name and package identifiers.
2. Email provider for verification and password reset.
3. Whether invitation acceptance requires email verification.
4. Exact recommendation ranking and explainability format.
5. Audit retention period and data export/delete policy.
6. Production host, domain, backup destination, and monitoring.
7. Whether push notifications are in scope after Phase 5.
8. Whether barcode scanning or receipt import is worth the complexity.
9. Recipe photo import provider (Vision LLM vs. on-device OCR) and quota policy (`D-025`).
10. Feature-flag / entitlement model and billing tier boundaries for optional modules
    such as meal kcal/nutrition and photo import (`D-026`).
