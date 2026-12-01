SHELL := /bin/bash
COMPOSE := docker compose --env-file .env -f infrastructure/compose.yaml

.DEFAULT_GOAL := help

.PHONY: help env up db-up db-wait down clean logs ps api fmt fmt-check lint test test-api test-mobile check apk phone-install phone-run

help:
	@printf '%s\n' \
		'Household Food development commands:' \
		'  make env        Copy .env.example to .env if missing' \
		'  make up         Build and start PostgreSQL and the API' \
		'  make db-up      Start only PostgreSQL' \
		'  make down       Stop the stack, keep the database volume' \
		'  make clean      Stop the stack and remove the database volume' \
		'  make logs       Follow container logs' \
		'  make ps         Show container status' \
		'  make api        Run the API on the host' \
		'  make fmt        Format Rust and Dart' \
		'  make fmt-check  Check formatting' \
		'  make lint       Clippy and Flutter analyze' \
		'  make test       Run Rust and Flutter tests' \
		'  make test-api   Run Rust tests with PostgreSQL' \
		'  make test-mobile Run Flutter widget tests' \
		'  make check        Format check, lint, and tests' \
		'  make apk          Build a debug Android APK' \
		'  make phone-install Build, adb reverse, install, and launch on connected phone' \
		'  make phone-run    adb reverse and run with hot reload on connected phone'

env:
	@test -f .env || cp .env.example .env
	@echo "Using .env (local credentials only)."

up: env
	$(COMPOSE) up --build -d
	@set -a; . ./.env; set +a; echo "API: http://127.0.0.1:$${API_PORT:-8080}"
	@echo "Run 'make logs' to follow logs."

db-up: env
	$(COMPOSE) up -d db

db-wait: db-up
	@set -a; . ./.env; set +a; \
	until $(COMPOSE) exec -T db pg_isready -U "$$POSTGRES_USER" -d "$$POSTGRES_DB" >/dev/null 2>&1; do \
		sleep 1; \
	done

down: env
	$(COMPOSE) down

clean: env
	$(COMPOSE) down -v --remove-orphans

logs: env
	$(COMPOSE) logs -f --tail=200

ps: env
	$(COMPOSE) ps

api: db-wait
	@set -a; . ./.env; set +a; cd apps/api && cargo run

fmt:
	cd apps/api && cargo fmt --all
	cd apps/mobile && dart format lib test

fmt-check:
	cd apps/api && cargo fmt --all --check
	cd apps/mobile && dart format --output=none --set-exit-if-changed lib test

lint:
	cd apps/api && cargo clippy --all-targets -- -D warnings
	cd apps/mobile && flutter pub get && flutter analyze

test: test-api test-mobile

test-api: db-wait
	@set -a; . ./.env; set +a; cd apps/api && cargo test

test-mobile:
	cd apps/mobile && flutter pub get && flutter test

check: fmt-check lint test

apk:
	cd apps/mobile && flutter build apk --debug

phone-install:
	adb reverse tcp:8080 tcp:8080
	cd apps/mobile && flutter build apk --debug --dart-define=API_BASE_URL=http://127.0.0.1:8080
	adb install -r apps/mobile/build/app/outputs/flutter-apk/app-debug.apk
	adb shell am start -n com.example.household_food/.MainActivity

phone-run:
	adb reverse tcp:8080 tcp:8080
	cd apps/mobile && flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080
