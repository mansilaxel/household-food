# Household Food (Flourish)

> Provisional repository name. Package identifiers are not yet final.

A mobile-first household food management and meal planning application covering
recipes, weekly meal planning, shopping lists, leftovers, optional inventory, and
recommendations.

## Status

Phases **0, 1, and 2** are implemented:

- **Phase 0 (Foundation):** Rust/Axum API with typed configuration, structured logging,
  request IDs, timeouts, body limits, graceful shutdown, health endpoints, PostgreSQL
  pool + SQLx migrations, Docker Compose stack, CI, and architecture documentation.
- **Phase 1 (Identity & Households):** Email/password auth (Argon2id), JWT access +
  rotated refresh tokens, one-time recovery codes, rate limiting, audit events,
  households with `owner`/`member`/`restricted` roles, ownership transfer, invitations,
  and Flutter auth/household screens.
- **Phase 2 (Catalogs, Localization & Recipes):** `en`/`nl`/`fr` localization across
  API and mobile, seeded catalogs (units, EU-14 allergens, categories, cuisines, diets,
  meal families, global ingredients), local household ingredients, dietary profiles,
  immutable versioned recipes, and Flutter recipe screens.

Next milestones: **Phase 3** (meal planning & shopping lists), **Phase 4** (offline v1
& sync), **Phase 5** (optional inventory, ratings & recommendations), **Phase 6**
(production deployment).

## Stack

| Area | Choice |
|---|---|
| Mobile | Flutter, Dart, Material 3 |
| Mobile state/navigation | Riverpod, GoRouter |
| Local mobile storage | Drift/SQLite (later phase) |
| API | Rust, Tokio, Axum, SQLx |
| Database | PostgreSQL 16 |
| Architecture | Modular monolith, REST `/api/v1` |
| Local orchestration | Docker Compose |
| Reverse proxy | Apache on the deployment host, when deployment starts |

## Repository layout

```text
apps/
  api/                  Rust/Axum API
  mobile/               Flutter Android application
docs/                   Architecture, domain, ERD, invariants, sync, security
infrastructure/
  docker/               API Dockerfile
  compose.yaml          Local development stack
```

## Prerequisites

- Linux/WSL2 with Docker Engine and Docker Compose v2/v5.
- Rust stable (edition 2024 support).
- Flutter stable with Android SDK.
- `make`, `curl`.
- An Android emulator or physical device for running the mobile app.

If you were just added to the `docker` group, open a new shell or run `newgrp docker`
before using the Compose commands.

## Quick start

```bash
cp .env.example .env
# Edit .env if you want different local credentials.

make up
curl -fsS http://127.0.0.1:8080/health/live
curl -fsS http://127.0.0.1:8080/health/ready
```

The API binds to `127.0.0.1:8080` on the host. PostgreSQL binds to
`127.0.0.1:5432`. Neither is exposed publicly by the development Compose file.

Run the mobile app:

```bash
cd apps/mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

`10.0.2.2` is the Android emulator alias for the host. For a physical device, prefer
`adb reverse tcp:8080 tcp:8080` and use
`--dart-define=API_BASE_URL=http://127.0.0.1:8080`, because the API binds to host
loopback only. A debug manifest allows cleartext HTTP for local development only.

## Local API development without the API container

```bash
cp .env.example .env
make db-up
make api
```

`make api` loads the repository `.env`, starts the API on the host, and connects to the
Compose-managed PostgreSQL instance.

## Commands

| Command | Purpose |
|---|---|
| `make env` | Copy `.env.example` to `.env` if missing |
| `make up` | Build and start PostgreSQL and the API |
| `make db-up` | Start only PostgreSQL |
| `make down` | Stop the stack and keep the database volume |
| `make clean` | Stop the stack and remove the database volume |
| `make logs` | Follow Compose logs |
| `make api` | Run the API on the host |
| `make fmt` | Format Rust and Dart |
| `make fmt-check` | Check formatting |
| `make lint` | Clippy with warnings denied and Flutter analyze |
| `make test` | Rust and Flutter tests; requires PostgreSQL |
| `make test-api` | Rust tests; requires PostgreSQL |
| `make test-mobile` | Flutter widget tests |
| `make check` | Format check, lint, and tests |
| `make apk` | Build a debug Android APK |

## Health endpoints

| Endpoint | Purpose |
|---|---|
| `GET /health/live` | Process liveness; does not touch the database |
| `GET /health/ready` | Readiness; verifies the database with a short timeout |

Both return JSON. Readiness returns `503 Service Unavailable` when PostgreSQL is
unreachable.

## Configuration

Configuration comes from environment variables. See `.env.example` for local
defaults. Important values:

| Variable | Default | Notes |
|---|---|---|
| `APP_ENV` | `development` | Logged at startup |
| `BIND_ADDR` | `0.0.0.0:8080` | API listen address |
| `DATABASE_URL` | required | PostgreSQL URL |
| `DATABASE_MAX_CONNECTIONS` | `10` | Pool size |
| `DATABASE_ACQUIRE_TIMEOUT_SECS` | `5` | Pool acquire timeout |
| `RUN_MIGRATIONS` | `true` | Run SQLx migrations at startup |
| `AUTH_JWT_SECRET` | required | HMAC secret (>= 32 bytes) for access tokens |
| `AUTH_ACCESS_TOKEN_TTL_SECS` | `900` | Access token lifetime in seconds |
| `AUTH_REFRESH_TOKEN_TTL_SECS` | `2592000` | Refresh token lifetime in seconds |
| `RUST_LOG` | informational default | `tracing` filter |
| `LOG_FORMAT` | `pretty` on host, `json` in Compose | `pretty` or `json` |

Never commit `.env`. Local credentials in `.env.example` are placeholders only.

## Testing

```bash
cp .env.example .env
make db-up
make test
```

Rust integration tests use `sqlx::test` and therefore require a reachable PostgreSQL
server via `DATABASE_URL`. The test macro creates isolated test databases.

## Documentation

- [Developer guide](docs/developer-guide.md)
- [Decisions](docs/decisions.md)
- [Architecture](docs/architecture.md)
- [Domain model](docs/domain-model.md)
- [ERD](docs/erd.md)
- [Invariants](docs/invariants.md)
- [Offline sync contract](docs/sync.md)
- [Security model](docs/security.md)
- [Phase 0 acceptance](docs/phase-0.md)

## License

TBD. Do not publish or redistribute until a license is chosen.
