# Phase 0 Acceptance Criteria

Phase 0 establishes a working foundation. It intentionally contains no product domain.

## Deliverables

### API

- [x] Rust/Axum binary builds on stable Rust, edition 2024.
- [x] Environment configuration is typed and validated at startup.
- [x] PostgreSQL pool connects with configurable size and acquire timeout.
- [x] SQLx migrations run at startup when enabled.
- [x] Initial bootstrap migration exists.
- [x] `GET /health/live` returns liveness without database access.
- [x] `GET /health/ready` verifies PostgreSQL and returns `503` when unavailable.
- [x] Structured logging supports pretty and JSON output.
- [x] Request IDs are accepted or generated and returned.
- [x] Request body size and timeout limits are configured.
- [x] Graceful shutdown handles `SIGINT` and `SIGTERM`.
- [x] Errors use a stable structured JSON shape.
- [x] Integration tests cover liveness, 404, request ID, and database readiness.

### Mobile

- [x] Flutter Android project builds.
- [x] Material 3 theme is configured.
- [x] Riverpod is initialized at the root.
- [x] GoRouter owns navigation.
- [x] A minimal foundation screen renders.
- [x] API base URL is configurable with `--dart-define=API_BASE_URL=...`.
- [x] A widget smoke test passes.
- [x] Debug builds allow cleartext local HTTP; release builds do not.
- [x] Android internet permission is declared for release builds.

### Infrastructure

- [x] Docker Compose starts PostgreSQL and the API.
- [x] Database health check gates API startup.
- [x] API health check uses readiness.
- [x] Only loopback ports are published.
- [x] PostgreSQL data uses a named volume.
- [x] API image runs as a non-root user.
- [x] API container filesystem is read-only with a writable `/tmp`.
- [x] `.env.example` documents required local variables.
- [x] `.dockerignore`, `.gitignore`, and `.editorconfig` exist.

### Quality and documentation

- [x] `cargo fmt --check` passes.
- [x] `cargo clippy --all-targets -- -D warnings` passes.
- [x] Rust tests pass with PostgreSQL.
- [x] `flutter analyze` passes.
- [x] Flutter widget tests pass.
- [x] Debug APK builds.
- [x] README documents setup and commands.
- [x] Decisions, architecture, domain model, ERD, invariants, sync, and security are
  documented.
- [x] CI workflow checks formatting, linting, tests, and Flutter analysis.

## Explicit exclusions

- No authentication tables or endpoints.
- No users, households, recipes, plans, shopping, inventory, or sync tables.
- No mobile API calls or local database.
- No images, email, push notifications, or recommendations.
- No production deployment, TLS, or backup automation.
- No microservices, Redis, Kubernetes, or message broker.

## Verification commands

```bash
cp .env.example .env
make up
curl -fsS http://127.0.0.1:8080/health/live
curl -fsS http://127.0.0.1:8080/health/ready
make check
make apk
```

`make check` requires the development database to be running for `sqlx::test`.

## Definition of done

Phase 0 is done when a fresh checkout can start the local stack, pass all checks, run the
mobile shell, and explain the next phase without relying on undocumented context.
