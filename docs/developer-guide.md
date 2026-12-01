# Developer Guide

This guide explains how to set up, run, test, and build **Flourish** locally on a new
developer machine.

## 1. Prerequisites

Install the following tools:

- **Git**
- **Docker** + **Docker Compose** (v2+)
- **Rust** (pinned via `rust-toolchain.toml` — `rustup` installs the exact toolchain automatically, including `rustfmt` and `clippy`)
- **Flutter** (3.50+ / Dart 3.14+)
- **Android SDK** (API 35/36, platform-tools with `adb`, build-tools, and JDK 17+ for Gradle)
- **Make** (optional convenience wrapper around all commands below)

Verify your environment:

```bash
rustc --version
cargo --version
flutter doctor
docker compose version
```

> **Linux / WSL2 note:** Make sure your user is in the `docker` group (`sudo usermod -aG docker "$USER"`, then open a new shell or run `newgrp docker`).

---

## 2. First-Time Setup

1. Clone the repository and enter the project root:

```bash
git clone <repo-url> household-food
cd household-food
```

2. Create your local `.env` from the template:

```bash
make env
# or: cp .env.example .env
```

3. Edit `.env` and set a local `AUTH_JWT_SECRET` (at least 32 characters) and local `POSTGRES_PASSWORD`:

```bash
# Example generator (do not commit .env):
openssl rand -hex 32
```

`.env` is git-ignored; never commit real secrets.

---

## 3. Running the Backend (PostgreSQL + Rust API)

### Option A: Everything in Docker (recommended)

```bash
make up          # builds API image, starts PostgreSQL + API, runs migrations
make ps          # check container health
make logs        # tail structured JSON logs
make down        # stop containers (keeps PostgreSQL volume)
make clean       # stop containers AND delete PostgreSQL volume (fresh DB)
```

Verify health:

```bash
curl http://127.0.0.1:8080/health/live
curl http://127.0.0.1:8080/health/ready
```

Both PostgreSQL (`127.0.0.1:5432`) and the API (`127.0.0.1:8080`) bind to loopback only.

### Option B: PostgreSQL in Docker, API on Host (fast Rust iteration)

```bash
make api         # starts db, waits until healthy, runs `cargo run` with pretty logs
```

---

## 4. Running the Mobile App (Flutter / Android)

Install dependencies:

```bash
cd apps/mobile
flutter pub get
```

### Android Emulator

`10.0.2.2` is the emulator alias for your host's `127.0.0.1`:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

### Physical Android Device (USB)

1. Enable **Developer options** and **USB debugging** on the phone.
2. Connect via USB and accept the authorization prompt.
3. Forward port `8080` so the phone's `127.0.0.1:8080` reaches your local API:

```bash
adb devices -l
adb reverse tcp:8080 tcp:8080
cd apps/mobile
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080
```

### Physical Android Device from WSL2 (Wireless Debugging, no USB passthrough needed)

1. On the phone (Android 11+, same Wi-Fi): **Settings → Developer options → Wireless debugging → Pair device with pairing code**.
2. Pair once using the **popup** IP, port, and 6-digit code:

```bash
adb pair <PHONE_IP>:<PAIRING_PORT>
```

3. Connect using the **main Wireless debugging screen** IP and port:

```bash
adb connect <PHONE_IP>:<DEBUG_PORT>
adb devices -l
adb reverse tcp:8080 tcp:8080
```

4. Run with hot reload, or build & install a debug APK:

```bash
cd apps/mobile
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080

# Or install a debug APK directly:
flutter build apk --debug --dart-define=API_BASE_URL=http://127.0.0.1:8080
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

> **Note:** Debug builds allow cleartext `http://` for local development (`android/app/src/debug/AndroidManifest.xml`). Release builds require HTTPS.

---

## 5. Testing, Formatting & Linting

Run the full quality gate (same checks as `.github/workflows/ci.yml`):

```bash
make check
```

Individual commands:

```bash
make fmt          # format Rust (cargo fmt) and Dart (dart format)
make fmt-check    # verify formatting without modifying files
make lint         # cargo clippy --all-targets -- -D warnings + flutter analyze
make test-api     # starts PostgreSQL and runs all Rust unit + SQLx integration tests
make test-mobile  # runs all Flutter widget & UI state tests
make test         # runs both API and mobile tests
```

Run a single test file:

```bash
# Rust integration test (requires PostgreSQL running + .env loaded)
cd apps/api && cargo test --test auth_households

# Flutter UI test
cd apps/mobile && flutter test test/household_ui_test.dart
```

---

## 6. Building & Publishing Artifacts

### Mobile (Android)

**Debug APK** (sideload / local testing):

```bash
cd apps/mobile
flutter build apk --debug --dart-define=API_BASE_URL=http://127.0.0.1:8080
# Output: apps/mobile/build/app/outputs/flutter-apk/app-debug.apk
```

**Release APK** (direct distribution / self-hosted install):

```bash
cd apps/mobile
flutter build apk --release --dart-define=API_BASE_URL=https://api.your-domain.example
# Output: apps/mobile/build/app/outputs/flutter-apk/app-release.apk
```

**Release App Bundle (AAB)** (Google Play Store):

```bash
cd apps/mobile
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.your-domain.example
# Output: apps/mobile/build/app/outputs/bundle/release/app-release.aab
```

> Release signing requires a keystore configured in `apps/mobile/android/key.properties` (git-ignored) and referenced from `android/app/build.gradle.kts`. Never commit keystores or signing passwords.

### Backend (Docker Image)

Build the production-ready multi-stage API image:

```bash
docker build -f infrastructure/docker/Dockerfile.api -t flourish-api:latest .
```

The container runs as a non-root user on a read-only root filesystem, executes SQLx
migrations on startup when `RUN_MIGRATIONS=true`, logs JSON to stdout, and shuts down
gracefully on `SIGTERM`.

Production deployment (Docker Compose + PostgreSQL + Apache TLS reverse proxy +
encrypted backups) is planned for Phase 6.

---

## 7. Quick Reference (`Makefile`)

| Command | Purpose |
|---|---|
| `make env` | Create `.env` from `.env.example` if missing |
| `make up` | Build and start PostgreSQL + API containers |
| `make db-up` | Start PostgreSQL only |
| `make down` | Stop containers, preserve DB volume |
| `make clean` | Stop containers and wipe DB volume |
| `make logs` | Follow container logs |
| `make ps` | Show container health/status |
| `make api` | Run API locally on host against Docker PostgreSQL |
| `make fmt` / `make fmt-check` | Format / check Rust and Dart |
| `make lint` | Clippy (`-D warnings`) + `flutter analyze` |
| `make test` | Run Rust + Flutter tests |
| `make check` | `fmt-check` + `lint` + `test` |
| `make apk` | Build debug Android APK |
