# 0010 — Clean Architecture for mobile and backend

- Status: accepted (2026-09-10)
- Source: [amendment-01 rev 2](../proposals/active/farmer-app-mvp/amendment-01-clean-architecture.md); [plan.md](../proposals/active/farmer-app-mvp/plan.md) rev 3 §3.1, §6

## Context

Fasol Doctor is a long-lived, multi-team product. A second app, the field worker console, will reuse the same packages. More crops and organisations will follow. Four toolchains share frozen contracts, and the ML model will be swapped repeatedly (amendment §1).

Plan rev 2 already pointed its dependencies the right way, but it lacked three things: an application (use-case) layer, ports owned by the inner layers, and layers inside each backend module.

## Decision

**The dependency rule.** Source dependencies point inward only: frameworks → adapters → application → domain. Only the composition root knows which adapter backs which port (amendment §2).

**Mobile** (amendment §3):
- **`fd_domain`:** typed events and IDs, the `EventCodec` with its upcasters, the case decider (`CaseDecider`), and `DecisionPolicy`. Pure Dart.
- **`fd_application`:** use cases, and ports that are version-pinned where they affect decisions.
- **Adapters:** `fd_data`, `fd_content` and `fd_inference`.
- **UI packages:** `fd_farmer_ui` for screens and `fd_ui_kit` for shared components. `farmer_app` is only the composition root.

**Backend** (amendment §4):
- **Modules first, with layers inside, in two shapes:**
  - rich modules have domain / application / infrastructure / api;
  - simple modules have api / service / repository.
- **Crossing modules:** a query goes through the other module's `application` API. A side effect goes through an integration event in a transactional outbox (`messaging.outbox`).

**Enforcement** (amendment §6): `import-linter` contracts for the backend and `mobile/tool/check_layers.dart` for mobile. CI's `architecture` job runs both.

## Consequences

**Costs and limits** (amendment §7–§8):
- About two days of work inside Phase 0.
- No port without a caller.
- No event sourcing outside `cases`.
- No message broker; the Postgres outbox plus a worker is enough until architecture-document stage 2.

**As built:**
- **Task 6b:** the layers, the decider and the package split.
- **Task 5:** the backend layout and the outbox. `DeviceContext` lives in `shared/domain`, because a use case receives it. `arq` arrives with the worker process in Phase 1.
- **Task 10:** `ModelRegistry`, `SyncGateway`, `EventOutbox`, `DiagnoseEvidence` and `PushPendingEvents`. The in-memory stand-ins live in `package:fd_application/testing.dart`.
- **Task 11:** the CI `architecture` job.
