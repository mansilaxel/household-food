# Security Model

This document covers the initial security design. It is a living document; every
security-sensitive feature needs tests and a review before release.

## 1. Assets

- User credentials and sessions.
- Household membership and roles.
- Recipes, plans, shopping lists, inventory, and meal history.
- Invitation and recovery tokens.
- Audit history.
- Backups and production secrets.

## 2. Trust boundaries

```mermaid
flowchart LR
  Device[Untrusted mobile device] -->|TLS, bearer token| Apache[Apache TLS termination]
  Apache --> API[API container]
  API --> DB[(PostgreSQL)]
  Operator[Operator shell] -->|secrets, backups| Host[Host]
```

- The mobile device is not trusted to enforce authorization or business rules.
- Apache is the public entry point in production.
- The API is not exposed directly in production.
- PostgreSQL is never publicly exposed.
- The operator host is trusted but should use least privilege.

## 3. Threats and controls

### Tenant isolation failures (IDOR)

Risk: a user reads or modifies another household's data by guessing or reusing IDs.

Controls:

- Resolve authenticated membership before any household operation.
- Include `household_id` in every shared-data SQL predicate.
- Use foreign keys and composite constraints to prevent cross-household references.
- Return `404`/`403` without leaking existence.
- Add cross-tenant negative tests for every module.
- Do not trust client-supplied role or household ownership claims.

### Credential attacks

Risk: password stuffing, brute force, credential reuse.

Controls:

- Argon2id password hashing with tuned parameters.
- Rate-limit login, registration, recovery, and invitation acceptance by IP and
  account identifier.
- Generic authentication errors that do not reveal whether an email exists.
- No password in logs, analytics, or error details.
- Optional later: breached-password checks, MFA, email verification.

### Session theft and replay

Risk: stolen refresh token grants long-term access.

Controls:

- Short-lived access tokens.
- Opaque refresh tokens stored only as hashes.
- Refresh rotation and reuse detection; revoke the session family on reuse.
- Device/session listing and revocation.
- Secure storage on mobile.
- Revoke all sessions after password reset/recovery.

### Invitation abuse

Risk: leaked or guessed invitation links join a household.

Controls:

- At least 128 bits of entropy.
- Store only a hash.
- Single-use, expiring, revocable.
- Role is capped below owner.
- Accepting requires an authenticated account.
- Rate-limit attempts.
- Do not put secrets in QR payloads beyond the one-time token.

### Recovery abuse

Risk: recovery codes are guessed or reused.

Controls:

- High-entropy codes, shown once.
- Keyed hash at rest.
- Single-use and rate-limited.
- Regeneration invalidates old codes.
- Recovery revokes all sessions and is audited.

### Offline device compromise

Risk: a stolen device exposes cached household data and queued operations.

Controls:

- Use platform secure storage for refresh/access tokens.
- Keep local cache minimal and clear it on logout/revocation.
- Do not cache recovery codes or invitation secrets.
- Consider database encryption later; do not claim it before it exists.
- Remote session revocation, not remote wipe, is the initial guarantee.

### Injection

Risk: SQL injection, header injection, stored markup injection.

Controls:

- SQLx bound parameters, no string-built SQL.
- Validate and normalize input at the boundary.
- JSON responses with correct content types.
- Escape/encode user content in Flutter widgets.
- Never render raw HTML.
- Bound query parameters and body sizes.

### Denial of service

Risk: expensive generation, large payloads, connection exhaustion, slow clients.

Controls:

- Request body limits (1 MiB initial).
- Request timeouts.
- Bounded pagination and sync batches.
- Database pool limits and acquire timeouts.
- Rate limits on auth, recovery, invitations, and generation.
- Reverse-proxy rate limits if needed.
- Avoid unbounded `IN` lists and regex queries from user input.

### Secret leakage

Risk: secrets in repository, logs, errors, or images.

Controls:

- `.env` is ignored; `.env.example` contains placeholders only.
- Production secrets injected by the host environment or a root-owned file.
- Logs redact authorization headers, cookies, passwords, tokens, and codes.
- Error responses use stable codes, not internal errors.
- CI secret scanning and dependency review later.

### Supply chain

Risk: compromised dependencies or base images.

Controls:

- Commit `Cargo.lock` and `pubspec.lock`.
- Pin Docker base image versions intentionally.
- Run `cargo audit` and dependency review in CI when available.
- Review new dependencies before adding.
- Prefer maintained, widely used crates/packages.
- Do not run containers as root; use read-only filesystems where practical.

### Backup exposure

Risk: stolen database backups expose all household data.

Controls:

- Encrypt backups at rest and in transit.
- Restrict backup destination access.
- Test restore procedures.
- Do not store backups in the repository.
- Define retention and deletion.
- Consider per-household export/delete before production.

### Logging and privacy

Risk: sensitive data in logs or analytics.

Controls:

- Never log request bodies for auth, recovery, or invitations.
- Redact tokens and cookies.
- Log request ID, method, path, status, latency, and safe error code.
- Avoid logging email addresses unless operationally necessary.
- Define audit retention and access.

## 4. Authentication design

Initial production design:

- Email/password registration and login.
- Argon2id password hashing.
- Short-lived signed access token (15 minutes suggested).
- Opaque refresh token (30 days suggested), hashed at rest, rotated on every use.
- Refresh-token reuse detection and session-family revocation.
- Recovery codes for password reset while email delivery is undecided.
- No MFA in the first release.
- No mandatory email verification in the first release.

Open items:

- Access-token signing algorithm and key rotation.
- Exact refresh lifetime and idle timeout.
- Whether invitations require a verified email.
- Email provider for later verification/reset.

Web later:

- Prefer `HttpOnly`, `Secure`, `SameSite` cookies for refresh tokens.
- Use CSRF protection for cookie-authenticated state changes.
- Do not store long-lived tokens in browser local storage.

## 5. Authorization design

- `owner`: full control; exactly one per household.
- `member`: edit shared cooking data; invite only if policy permits.
- `restricted`: read shared data, check shopping items, rate/suggest; no shared edits.

Enforcement:

- Service layer checks the resolved membership and role.
- Repository queries include household scope.
- Database constraints protect cross-household references.
- Sync operations re-check membership on every batch and pull.
- Revoked membership invalidates cached authorization immediately.

## 6. API hardening

- HTTPS only in production; HSTS at Apache.
- JSON content type enforcement for JSON endpoints.
- Request body limit and timeout.
- No wildcard CORS. Add allow-listed origins only when a web client exists.
- Security headers at the reverse proxy: HSTS, `X-Content-Type-Options`,
  `Referrer-Policy`, and a restrictive Content Security Policy for any web UI.
- Do not expose server version details unnecessarily.
- Validate all path/query/body data.
- Use stable error codes; do not leak internal details.
- Add idempotency keys to retryable creates and all sync operations.
- Do not trust `X-Forwarded-*` unless the proxy is configured and trusted.

## 7. Database security

- Dedicated application role, not a superuser.
- Separate migration role if production operations require it.
- No public network exposure.
- TLS for remote database connections if the database is not on the same host.
- Least-privilege access to backups.
- Parameterized queries only.
- Row-level security is not required initially, but the schema must keep household
  scoping explicit; it can be added later if it materially reduces risk.

## 8. Mobile security

- Store tokens in platform secure storage, never plain preferences.
- Do not log tokens or sensitive request bodies.
- Clear household cache and tokens on logout/revocation.
- Use HTTPS in production; cleartext HTTP only in debug builds.
- Treat deep links and QR invitation tokens as untrusted input.
- Validate invitation token format and expiry server-side.
- Do not cache recovery codes.
- Consider screenshot protection for sensitive screens later, but do not rely on it.

## 9. Audit and monitoring

- Audit shared-data mutations with actor, action, entity, and timestamp.
- Alert on repeated auth failures, recovery attempts, invitation failures, and sync
  authorization errors.
- Monitor readiness, error rate, latency, and database saturation.
- Keep audit and application logs separate from user content where possible.
- Define retention before production.

## 10. Privacy and data lifecycle

- Collect only the email, display name, and content needed for the product.
- Provide household export and account deletion before public production.
- Define what happens to shared recipes/audit when a user leaves.
- Avoid third-party analytics by default.
- No sale or advertising use of household data.
- Document backup retention and deletion.
- Follow applicable GDPR obligations for EU users.

## 11. Security checklist before production

- [ ] Cross-tenant tests pass for every module.
- [ ] Password, session, recovery, and invitation flows reviewed.
- [ ] Rate limits configured and tested.
- [ ] TLS, HSTS, and security headers configured at Apache.
- [ ] Database not publicly exposed.
- [ ] Secrets not present in repository, images, or logs.
- [ ] Backups encrypted and restore tested.
- [ ] Dependency audit clean or accepted.
- [ ] Error responses contain no internal details.
- [ ] Logs redact credentials and tokens.
- [ ] Account export/deletion policy implemented.
- [ ] Incident response and contact path defined.
