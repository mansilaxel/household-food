# Offline Sync Contract

Version 1 scope: **the active shopping list only**. Recipes and meal plans are cached
read-only. Editing recipes or plans offline is explicitly out of scope until a later
decision.

This contract is written before implementation so the server change log, client outbox,
and conflict behavior are designed together.

## 1. Goals

- Shopping list edits work without connectivity.
- Retries never duplicate items or apply an operation twice.
- A client can catch up incrementally without downloading the whole household.
- Conflicts are explicit, deterministic, and explainable.
- Sync respects household membership and revocation.

## 2. Non-goals for v1

- Offline recipe or meal-plan editing.
- Real-time collaboration or presence.
- File/image sync.
- Cross-device ordering guarantees for drag-and-drop reordering.
- Merging two different item names into one automatically.

## 3. Client state

Each device keeps:

```text
local_shopping_list
local_shopping_item
pending_operation
sync_cursor
sync_metadata
```

### Pending operation

```text
operation_id       UUID, generated on the client, unique forever per device
household_id       UUID
client_id          UUID, stable per installation
entity_type        "shopping_list_item" | "shopping_list"
entity_id          UUID
operation          "create" | "update" | "delete"
base_version       integer or null for create
payload            JSON object
client_timestamp   RFC 3339 UTC
attempts           integer
last_error         text or null
```

Rules:

- A local row change and its outbox operation are written in one local transaction.
- Operations are pushed in creation order per entity.
- The client may batch multiple operations, but the server applies the batch in order.
- `operation_id` is retained for idempotency. It is not reused after success.

## 4. Server state

```text
sync_operation
  operation_id (unique)
  household_id
  user_id
  client_id
  entity_type
  entity_id
  operation
  base_version
  payload
  result
  received_at

change_log
  sequence (monotonic per household)
  household_id
  entity_type
  entity_id
  operation
  payload
  tombstone
  changed_at
```

A successful mutation and its change-log row are written in the same database
transaction.

`sync_operation` retention must be at least as long as the maximum supported offline
window. Expired operation IDs can be pruned after that window, but not sooner.

## 5. Operation envelope

Batch push:

```http
POST /api/v1/sync/operations
Authorization: Bearer <access-token>
Content-Type: application/json

{
  "client_id": "0f3e...",
  "operations": [
    {
      "operation_id": "a1b2...",
      "household_id": "7c9d...",
      "entity_type": "shopping_list_item",
      "entity_id": "d4e5...",
      "operation": "update",
      "base_version": 3,
      "payload": {
        "checked": true
      },
      "client_timestamp": "2026-11-30T20:00:00Z"
    }
  ]
}
```

Response:

```json
{
  "results": [
    {
      "operation_id": "a1b2...",
      "result": "applied",
      "entity": {
        "id": "d4e5...",
        "version": 4,
        "checked": true
      },
      "server_sequence": 1042
    }
  ],
  "next_cursor": 1042
}
```

Result values:

| Result | Meaning |
|---|---|
| `applied` | Operation applied; returned entity is authoritative. |
| `duplicate` | Operation ID already processed; return the original/current result. |
| `conflict` | Base version or rule conflict; returned entity and conflict code explain it. |
| `rejected` | Validation, authorization, or membership failure; do not retry blindly. |

Conflict codes are stable, for example:

```text
stale_version
item_deleted
list_completed
invalid_quantity
invalid_unit
forbidden
household_access_revoked
```

## 6. Pull

```http
GET /api/v1/sync/changes?household_id=<uuid>&since=<sequence>&limit=200
Authorization: Bearer <access-token>
```

Response:

```json
{
  "changes": [
    {
      "sequence": 1042,
      "entity_type": "shopping_list_item",
      "entity_id": "d4e5...",
      "operation": "update",
      "tombstone": false,
      "payload": {
        "id": "d4e5...",
        "shopping_list_id": "aa11...",
        "name": "Oat milk",
        "quantity": 2,
        "unit": "l",
        "checked": true,
        "version": 4
      }
    }
  ],
  "next_cursor": 1042,
  "has_more": false
}
```

Rules:

- `since` is exclusive; the first sync uses `0`.
- The server returns at most `limit` changes, ordered by `sequence`.
- Deletions are returned as tombstones with the entity ID and deletion version.
- If the requested cursor is older than retained history, return `410 Gone` with a
  stable `sync_cursor_expired` code so the client can perform a full refresh.
- The client applies changes and advances its cursor in one local transaction.

## 7. Conflict policy

### Create

- The client generates the entity UUID.
- The operation is idempotent by `operation_id`.
- If the same entity ID already exists in the household, return the existing row as
  `duplicate` or `conflict` depending on whether it was created by the same operation.
- If the entity ID belongs to another household, reject without leaking the row.

### Update

- The server compares `base_version` with the current entity version.
- If equal, apply and increment version.
- If stale, return `conflict` with the current authoritative entity.
- Field-level merging is not performed in v1. The client presents the server row and
  lets the user reapply intentional changes.
- Exceptions that are safe as last-write-wins:
  - `checked` state on a shopping item.
  - `note` text, where losing an offline note is acceptable if shown as a conflict.

Even for these exceptions, the server increments version and records the operation.

### Delete

- Delete is a tombstone for sync.
- A delete with a stale base version still deletes if the entity exists, unless the
  newer version is itself a tombstone. This makes “I removed it offline” reliable.
- The client removes the local row after the server confirms.

### Completed list

- If the list was completed on another device, edits to items return
  `list_completed` conflict.
- The client switches to the new active list after a full pull.

### Reordering

- Drag-and-drop ordering is not guaranteed offline in v1.
- If ordering is added, use a server-ordered position with explicit conflict handling;
  do not rely on array indexes.

## 8. Authorization and revocation

- Every operation and change pull is scoped to an authenticated active membership.
- A revoked member receives `household_access_revoked`.
- The client must stop retrying and clear cached household data after revocation.
- An operation for a household the user cannot access is rejected without revealing
  whether the entity exists.

## 9. Limits and validation

- Maximum 100 operations per batch.
- Maximum request body 1 MiB.
- Maximum 500 changes per pull; default 200.
- `operation_id` and `client_id` are UUIDs.
- `client_timestamp` is informational only; the server orders by its own sequence.
- Quantities must be positive decimals within the supported precision.
- Units must be valid catalog codes and dimension-compatible where applicable.
- Free-text name length and note length are bounded.

## 10. Idempotency and retries

- The client retries network failures and `5xx` responses with exponential backoff and
  jitter.
- `409 conflict` and `422 validation` are not retried automatically.
- `401` triggers token refresh; if refresh fails, the client stops and requires login.
- `403 household_access_revoked` stops sync and clears household cache.
- `410 sync_cursor_expired` triggers a full household refresh.
- The server returns the same result for a repeated `operation_id`.

## 11. Client application order

1. Pull remote changes first, or push first?
   - Default: push pending operations, then pull changes.
   - If the server returns conflicts, apply the authoritative rows before continuing.
2. Apply pulled changes in sequence order.
3. Advance the cursor only after the local transaction commits.
4. Re-render from the local database stream.

Do not depend on clock synchronization between devices.

## 12. Testing matrix

At minimum:

| Scenario | Expected |
|---|---|
| Same create submitted twice | One item; second result `duplicate` |
| Two devices check the same item | Deterministic final state; both converge |
| Offline edit, item deleted remotely | `item_deleted` conflict; row removed |
| Offline add, list completed remotely | `list_completed`; item not added to archived list |
| Quantity changed on both devices | `stale_version` conflict with server row |
| Cursor older than retention | `410 sync_cursor_expired`; full refresh |
| Membership revoked during sync | `403 household_access_revoked`; cache cleared |
| Operation for another household | Rejected without data leakage |
| Malformed unit or quantity | `422`; no partial apply |
| Batch with one invalid operation | Defined atomicity: reject batch or apply valid prefix; v1 applies in order and reports per-operation results |

## 13. Open questions

- Whether v1 should apply a batch atomically or per operation. Recommended: per
  operation with ordered results, so one bad item does not block the rest.
- Whether `checked` should be last-write-wins or versioned. Recommended: LWW for user
  convenience, still recorded and auditable.
- Maximum offline retention window and therefore tombstone retention. Recommended:
  at least 90 days.
- Whether shopping list completion should also create inventory transactions. That is a
  later integration, not part of offline v1.
