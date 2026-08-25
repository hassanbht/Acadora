---
name: academy-offline-sync
description: The offline-first command/outbox sync protocol between the Academy OS Flutter teacher app (Drift) and the .NET backend — queueing, idempotency, cursors, backoff, and conflict rules. Use this skill whenever touching Drift tables, the local outbox, the /sync endpoints, attendance recording on the client, or anything that must work with no network. Load it before writing any code that saves user input on the device.
---

# Academy OS — Offline Sync

Full spec: `docs/07-OFFLINE-SYNC-SPEC.md`.

## Principle

The device stores **intent (commands)**, not state. The server is the single source of truth.
Never implement two-way field-level last-write-wins on financial or attendance data.

## Client (Drift)

Tables: `LocalSessions`, `LocalStudents`, `LocalAttendance`, `OutboxCommands`, `SyncMeta`.
`enum SyncStatus { local, queued, sending, synced, conflict, failed }` — surface it in the UI (a small chip: «ذخیره شد، در انتظار ارسال»).

Every user write:
```
write to Drift  →  enqueue OutboxCommand  →  return to UI immediately  →  background sync
```

## Command envelope

```json
{ "commandId":"<uuid-v7>", "type":"attendance.finalize", "sessionId":"...",
  "payload":{...}, "clientCreatedAt":"...", "deviceId":"...", "baseVersion":4, "attempts":0 }
```
`commandId` is the idempotency key and is generated once at creation — never regenerated on retry.

## Protocol

```
POST /api/v1/sync/commands  { commands:[...] }  → { results:[{commandId, status, serverState?}] }
GET  /api/v1/sync/pull?cursor=...               → { changes:[...], nextCursor }
```
Push before pull. Statuses: `applied | duplicate | rejected | conflict`.
Backoff: 2s, 8s, 30s, 2m, 10m (capped). Keep failed commands 72h, then surface an actionable error.

## Conflict rules

| Case | Rule |
|---|---|
| Same `commandId` seen again | `duplicate` — harmless, drop locally |
| Session already finalized by someone else | **first finalize wins**; return `conflict` + server state; show the teacher who recorded it and offer a correction flow |
| Session cancelled server-side | `rejected` with reason; clear local draft and inform the user |
| Stale `baseVersion`, no field overlap | apply, warn |

Never silently merge. If in doubt, show the human.

## Server side

- `sync_command_log` stores every `commandId` → replay-safe.
- Ignore `clientCreatedAt` for anything authoritative (clocks lie); use it only for ordering hints and display.
- Validate capability + record-level access on every command, exactly as on the normal endpoints.

## Required tests (must be in CI)

- Airplane mode → record 3 classes → reconnect → all synced, no duplicates
- Kill app mid-send → no duplicate rows
- Device clock shifted +2 days → server unaffected
- Token expires mid-sync → refresh and resume without losing queued commands
- 500 queued commands → UI stays responsive
