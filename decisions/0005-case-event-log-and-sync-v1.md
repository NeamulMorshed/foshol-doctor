# 0005 — Case event log and sync protocol v1

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) §3.2, §4.2–4.3

## Context

The app must work with zero network, on shared phones with skewed clocks, over connections that drop and retry. A case collects evidence, human overrides and outcomes over weeks, and nothing may overwrite that history (`raw/fasol-doctor-architecture-and-build-plan.md` §5–§6).

## Decision

- **Append-only events.** A case is a list of `CaseEvent`s with client-generated UUIDs. Case state is a projection of those events.
- **Ordering.** Server sequence numbers (`server_seq`) come first, then device sequence numbers (`device_seq`), then `event_id`. `device_time` is never used for ordering. The rule is a shared fixture (`contracts/fixtures/v1/ordering/merge.json`) that both the Dart and the Python tests run.
- **Idempotent push.** `POST /v1/sync/push` compares the payload hash:

  | Situation | Result |
  |---|---|
  | New event | accepted |
  | Same id, same hash | accepted as a duplicate, with its original `server_seq` |
  | Same id, different hash | `conflict`, permanent |
  | New id reusing a `(device_id, device_seq)` pair | `seq_conflict`, permanent |
  | Another organisation's or device's event | `forbidden`, permanent |
  | An event for a profile another device already claimed | `profile_claimed`, retryable (amended 2026-09-12) |

- **Direction.** Server-authored events are never pushed back from a device.
- **Consent** is append-only, and withdrawal wins regardless of timestamps.
- **A claimed profile is transient, not forbidden.** Until Phase 2 handover moves a claim, a second device's events for that profile can't be accepted, but they aren't wrong either. They come back as `profile_claimed`, retryable, so the device keeps them and they go through once the claim moves. Before this amendment they were `forbidden` and dead-lettered, and a lost or reinstalled phone lost them for good (Phase 1a final review; owner decision 2026-09-12).

## Consequences

- Projections can be rebuilt from the log at any time. A `projection_version` bump triggers a rebuild.
- The app's database role can `SELECT` and `INSERT` events, but not `UPDATE` or `DELETE` them. Forced row-level security scopes it to one organisation (migration `0001`).
- **Rejections don't block sync.** Permanent rejections go to a device-side dead-letter list, so one bad record never holds up the outbox. Retryable rejections stay in the outbox but wait 6 hours before they're pushed again, so they never crowd newer events out of a batch. The `EventOutbox` port has existed since Task 10; the drift adapter arrives in Phase 1.
- **As built:** the push endpoint and ingest are Task 5. Each accepted event also writes one integration event to the backend outbox in the same transaction ([ADR-0010](0010-clean-architecture.md)).
- **Phase 2b:** ten more payloads are frozen (contracts README). Follow-up reminders are a projection of `follow_up_scheduled`, `outcome_recorded` and `case_closed`, read with `CaseEventStore.eventsOfTypes`, which filters `case_events` on `json_extract(envelope, '$.type')`: schema v1 needed no new column (phase-2b decision P2b-16).
