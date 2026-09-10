# Amendment 01 — Clean Architecture for mobile and backend (rev 2)

- Status: **approved** (2026-09-10). The owner approved rev 2 in conversation ("do all of these one by one"), with the three recommended defaults:
  1. the seven review changes fold into this amendment rather than a separate amendment-02;
  2. the backend integration outbox is built in Task 5, together with the ingest path it changes;
  3. the Flutter UI packages are split now, before any screen exists.
- Amends: `plan.md` rev 2 §3.1 (package boundaries) and §6 (backend modules); `phase-0-plan.md` Tasks 5, 6, 7, 8, 10, 11, 12, 13.
- Follow-ups: `plan.md` rev 3 and Task 6b in `phase-0-plan.md` land with this approval. ADR-0010 is written in Task 12.
- Rev 2 adds seven changes to rev 1, from the owner's architecture review on 2026-09-10. They are marked **(rev 2)** below:
  1. typed events and identifiers (§3.5);
  2. the case aggregate as a decider (§3.6);
  3. version-pinned ports, with agronomy rules split from copy (§3.3);
  4. a read side for screens (§3.7);
  5. integration events through a transactional outbox (§4.3);
  6. two module shapes on the backend (§4.1);
  7. UI packages that make the presentation rules a compile error (§3.1, §3.8).

## 1. Why now

Fasol Doctor is a long-lived, multi-team product, not a single pilot app:
- a second app (the field-worker console) will reuse the same packages (plan §3.1);
- more crops, more organisations than BRAC, more reviewers;
- four toolchains share frozen contracts across teams;
- the ML model will be swapped repeatedly, and its runtime may be replaced by native code (ADR-0002).

Rev 2 of the plan already points dependencies in the right direction: `fd_domain` is pure Dart, adapters depend on it, and backend modules talk through `service.py`. It is missing three parts of standard Clean Architecture:
1. an **application (use-case) layer** between the UI and the adapters;
2. **ports owned by the inner layers**, implemented by adapters;
3. **layers inside each backend module**.

Adding them now is cheap, because the code they shape is not written yet: screens (Phase 1), `fd_data` (Task 10) and the sync service (Task 5).

## 2. The dependency rule

Source-code dependencies point inward only. An inner layer never names anything in an outer layer: no framework, database, HTTP client or Flutter.

```
┌───────────────────────────────────────────────────────────────┐
│ Frameworks & drivers  Flutter, Riverpod, drift, http, LiteRT  │
│                       FastAPI, SQLAlchemy, arq, S3, SMS, FCM  │
│  ┌─────────────────────────────────────────────────────────┐  │
│  │ Interface adapters  screens + notifiers, repositories,  │  │
│  │                     gateways, routers, API schemas      │  │
│  │  ┌───────────────────────────────────────────────────┐  │  │
│  │  │ Application  use cases + ports (interfaces)       │  │  │
│  │  │  ┌─────────────────────────────────────────────┐  │  │  │
│  │  │  │ Domain  entities, value objects, policies   │  │  │  │
│  │  │  └─────────────────────────────────────────────┘  │  │  │
│  │  └───────────────────────────────────────────────────┘  │  │
│  └─────────────────────────────────────────────────────────┘  │
└───────────────────────────────────────────────────────────────┘
```

The application layer declares ports in the language of the domain. Adapters implement them. The **composition root** is the only place that knows which adapter backs which port.

## 3. Mobile (Dart workspace)

### 3.1 Layers and packages

| Layer | Package | Contains | May depend on | Must not |
|---|---|---|---|---|
| Domain | `fd_domain` (exists) | typed events + envelope, identifiers, the case decider, value objects (`ConfidenceBand`, `Calibration`, `CaseRules`), domain services and policies (`DecisionPolicy`, ordering, follow-up, dosing, urgency), domain errors | allowlist only: `crypto`, `meta`, `collection` | import Flutter, `dart:io`, `dart:isolate`, any plugin or IO package |
| Application | **`fd_application` (new)** | use cases, ports, query ports, use-case outcomes | `fd_domain` + the same allowlist | import Flutter, `dart:io`, drift, http or any adapter package |
| Adapters | `fd_data`, `fd_content`, `fd_inference`, `fd_inference_litert` | port implementations: drift event store + outbox + projector, HTTP sync gateway, tus, pack install/verify and YAML → domain translation, `PlaceholderModel`, LiteRT runner, frame-quality math | `fd_application`, `fd_domain`, their own IO libraries | depend on each other at runtime; hold business rules; be imported by `fd_domain` or `fd_application` |
| Presentation | **`fd_farmer_ui` (new, rev 2)** → `lib/features/<feature>/presentation/` | widgets; Riverpod notifiers that call use cases and expose immutable UI state | `fd_application`, `fd_domain`, `fd_ui_kit`, Flutter, Riverpod | depend on an adapter package (a compile error, see §3.8); hold business rules |
| UI kit | **`fd_ui_kit` (new, rev 2)** | `SpokenScreen`, `SpokenText`, band pictures, the component set | Flutter | depend on any `fd_*` adapter or on `fd_application` |
| Composition root | `farmer_app` → `lib/main.dart` + `lib/bootstrap/` only | Riverpod providers binding each port to its adapter; flavors; platform setup | everything | contain screens or logic beyond wiring |

The console app is a second presentation package and composition root over the same `fd_application` and `fd_ui_kit`. That reuse is the main payoff of this amendment.

### 3.2 Organise by feature inside each layer

Each package is split by bounded context, not by technical type:

```
fd_domain/lib/src/{events,cases,evidence,decision,follow_up,dosing,consent}/
fd_application/lib/src/<context>/ports/       abstract interface classes
fd_application/lib/src/<context>/use_cases/   one class per use case, one public call()
   contexts: cases, diagnosis, sync, content, follow_up, profiles
fd_farmer_ui/lib/features/{capture,result,history,escalation,follow_up,settings}/presentation/
```

`fd_domain/lib/src/events/` holds the contract envelope, which is shared kernel (§3.5). The `cases` context holds the decider.

When a context gets its own team, it can move into its own package pair (for example `fd_escalation_domain` + `fd_escalation_application`) without touching any other context.

### 3.3 Ports and use cases

Only real IO or replaceable boundaries get a port. Pure domain services (`DecisionPolicy`, ordering, the decider) stay concrete classes.

**Version pinning is part of the port signature (rev 2).** A case pins its `content_version` and `model_version` at `case_opened` (plan §3.2). Ports that serve agronomy or a model are therefore keyed by version. There is no "active pack" lookup on the decision path, so a use case cannot apply a newer pack to an older case by accident. Agronomy rules and UI copy are separate ports: rules drive decisions, copy drives screens.

| Port (in `fd_application`) | Implemented by | First needed |
|---|---|---|
| `CaseEventStore`: read a case's events; `append(drafts)` assigns `device_seq` and writes the events and their outbox rows in **one transaction** | `fd_data` (drift); in-memory fake from Task 6b | Task 6b (fake), Phase 1 (drift) |
| `AgronomyRules`: `activeVersion` for a new case; `forVersion(contentVersion)` → domain `CaseRules`, later also `EvidencePolicy` and treatment templates | `fd_content` (translates pack YAML into domain value objects) | Task 6b (port), Phase 1 (adapter) |
| `DiagnosisModel` + `ModelInput`: score one image, raw scores only | `fd_inference` (`PlaceholderModel`), later `fd_inference_litert` | Task 8 |
| `ModelRegistry`: `activeVersion` for a new case; `forVersion(modelVersion)` → `InstalledModel` (the `DiagnosisModel` + the `Calibration` shipped in the same model pack) | a model-pack loader in `fd_inference` (Phase 1); `InMemoryModelRegistry` in tests | Task 10 (its first caller, `DiagnoseEvidence`) |
| `SyncGateway`: push a batch, return accepted and rejected; a batch that fails as a whole is a `SyncFailure` | `fd_data` `SyncPushClient` | Task 10 |
| `EventOutbox`: pending events oldest first; `markAccepted` records `server_seq`; `deadLetter` removes permanent rejections so they never block the outbox (plan §4.3) | `fd_data` (drift, together with `CaseEventStore`) | Task 10 (in-memory), Phase 1 (drift) |
| `Catalogue`: text and audio key lookup — **presentation only**, never read by a use case | `fd_content` | Phase 1 |
| `CaseQueries` (read side, §3.7) | `fd_data` (drift read-model tables) | Phase 1 |
| `ReminderScheduler`: schedule and cancel local notifications | `farmer_app` (flutter_local_notifications) | Phase 2 |
| `Clock`, `IdGenerator` | `fd_data` defaults; fakes in tests | Task 6b |

| Use case | Does | First needed |
|---|---|---|
| `HandleCaseCommand` | load the case's events → decode → replay → `decide` → append the new events, pinned to the case's `content_version` | Task 6b |
| `DiagnoseEvidence` | score with the pinned `DiagnosisModel`, decide with `DecisionPolicy`, append `evidence_added` + `inference_recorded` | Task 10 (exit test) |
| `PushPendingEvents` | read unsynced events, push through `SyncGateway`, record each `server_seq` | Task 10 |
| `ApplyPulledEvents` | order pulled server events, store unknown types raw, re-project | Phase 1 (needs the pull contract) |
| `RebuildReminders`, `InstallContentPack` | as named | Phases 1–2 |

### 3.4 Rules that keep the layers honest

- **Errors.** Use cases return sealed outcome types, for example `sealed class CaseOutcome` with `CaseUpdated`, `CaseCommandRejected` and `ContentPackMissing`. Adapters catch their own exceptions (drift, http, platform) and translate them into port-level failures. No framework exception crosses into the application or domain layer.
- **Mapping.** Adapters own the mapping between storage or wire formats and entities (drift rows, HTTP JSON, pack YAML).
  - **One recorded exception:** the case-event envelope (`CaseEvent.fromJson` / `toEnvelopeJson`) stays in `fd_domain`. The payload hash is a domain invariant defined over that exact shape by contract v1 (ADR-0005).
- **State.** Riverpod lives only in `fd_farmer_ui` and `farmer_app`.
- **Transactions.** Writing an event and its outbox row atomically (plan §3.2) is a guarantee of the `CaseEventStore` port. So is `device_seq` allocation, which happens inside the same transaction. Use cases never see a database transaction.

### 3.5 Typed events and identifiers (rev 2)

The Task 6 envelope carries `type` as a `String`, the payload as `Map<String, Object?>`, and every identifier as a `String`. Rules written against it would parse maps and could pass a `caseId` where a `profileId` belongs.

- **Identifiers** are Dart extension types over `String`: `EventId`, `CaseId`, `ProfileId`, `OrganizationId`, `DeviceId`. They cost nothing at runtime and are still `String`s on the wire, but mixing them up is a compile error.
- **`CaseEventType`** is an enum with the contract's wire names and who authors each type (device or server). `CaseEvent` accepts device-authored types only, as before. An unknown wire name is a `FormatException`.
- **The envelope is unchanged** and stays the shared-kernel contract shape, hash included.
- **Typed payloads** sit on top: `sealed class CasePayload`, one subclass per event type whose payload is frozen in `contracts/`. Today that is `CaseOpened` and `EvidenceAdded`. Every other type decodes to `UntypedPayload` until the task that emits it freezes its payload schema, as an additive contract change, and adds its subclass.
- **`EventCodec`** decodes an envelope into a typed payload. It runs the per-type upcasters, keyed by `(type, schema_version)`, up to the version this app understands (plan §4.2). A `schema_version` newer than the app is a `FormatException`, which `ApplyPulledEvents` turns into "store raw, re-project after upgrade". Upcasting never touches the stored envelope or its hash.
- **Python:** `shared/domain/ids.py` gets `NewType` identifiers over `UUID` in Task 5, which is the first backend code that handles them (`DeviceContext`).

### 3.6 The case aggregate as a decider (rev 2)

Case state is a projection of its events (plan §3.2), but something has to enforce the case rules when events are written. Otherwise they would drift into use cases. `fd_domain/lib/src/cases/` holds a pure decider:

```dart
CaseState evolve(CaseState state, CasePayload event);                  // projection step
CaseState replay(Iterable<CasePayload> events);                        // fold of evolve
CaseDecision decide(CaseCommand command, CaseState state);             // CaseAccepted(events) | CaseRejected(reason)
```

A use case loads the events, replays them, calls `decide`, and appends the result. It contains no rules.

Rules the decider enforces from Task 6b:

| Rule | Source |
|---|---|
| A case opens once; every other command needs an open case | plan §3.2 |
| Nothing is appended after `case_closed` | plan §3.2 (append-only lifecycle) |
| At most **3** extra evidence asks; a pack may lower the cap, never raise it (`CaseRules`) | global constraints, PRD §10.5 |

Rules added by the task that freezes the payload they read:

| Rule | Needs | When |
|---|---|---|
| The second out-of-scope result in a case routes to a human | `inference_recorded` payload | Phase 2 |
| A "worse" outcome escalates immediately at top priority | `outcome_recorded` payload | Phase 2 |
| Consent withdrawal wins | `consent_*` payloads | Phase 1 model, Phase 3 UI |

`evidence_requested` and `case_closed` get typed payloads in Task 6b (`EvidenceRequested(evidenceType)`, `CaseClosed()`), because the decider needs them. They are **provisional**: their payload schemas are frozen in `contracts/events/v1/` as an additive change before the first device build that emits them (Phase 1).

Tests read as given / when / then: given these past events, when this command, expect these new events or this rejection.

### 3.7 Read side (rev 2)

Screens don't rebuild aggregates. Home ranking, khata history and "My escalated cases" read from **read-model tables** through query ports (`CaseQueries`, `HomeFeedQuery`).

- The drift projector in `fd_data` updates the read-model tables **inside the same transaction** that appends the event. It reuses the domain `evolve`, so the projection logic exists once.
- A `projection_version` bump rebuilds the tables from the event log (plan §4.2).
- Writes go through `decide`; reads go through queries.
- This lands in Phase 1 together with drift and the pull contract. No query port is written before a screen uses it.

### 3.8 UI packages (rev 2)

In rev 1, `farmer_app` was both the presentation layer and the composition root. Because the root depends on every adapter, only a lint script would have stopped a screen from importing `fd_data`. Rev 2 splits it:

- `fd_farmer_ui` holds the screens and notifiers. Its `pubspec.yaml` lists no adapter package, so an adapter import fails to compile.
- `fd_ui_kit` holds the component set that the console will reuse.
- `farmer_app` shrinks to `main.dart` and `bootstrap/`.

Both packages are created empty in Task 6b. The first screens land in Phase 1.

## 4. Backend (FastAPI modular monolith)

### 4.1 Modules first, layers inside, two shapes (rev 2)

The modules in plan §6 become bounded contexts. Shared technical code lives in `shared/`.

Not every module has rules worth four layers. Rev 2 uses two shapes, and import-linter enforces both:

| Shape | Modules | Layers |
|---|---|---|
| **Rich** | `cases`, `escalation`, `consent`, `aggregation`, `identity` | `domain` / `application` / `infrastructure` / `api` |
| **Simple** | `directory`, `content`, `media`, `notification`, `share` | `api` / `service` / `repository` |

A simple module becomes rich when real business rules appear in it. That change is reviewed like a port change (§6).

```
backend/src/fasol_api/
  main.py                   composition root: create_app() wires adapters to ports
  shared/
    domain/                 identifiers (Task 5), common value objects, base errors
    infrastructure/         settings.py, db.py (engine, org_session), clock, sentry
    messaging/              integration-event outbox + dispatcher (Task 5, §4.3)
  cases/                    rich: events, sync ingest, projections
    domain/                 ordering.py, events.py (pure Python dataclasses)
    application/            ports.py (typing.Protocol), ingest_events.py (use case), dto.py
    infrastructure/         sql_case_event_repository.py, unit_of_work.py
    api/                    sync_router.py, schemas.py (pydantic, mirrors contracts/*/v1)
  identity/                 rich: enrolment, tokens, staff sessions; Phase 0: dev device_context
  consent/ escalation/ aggregation/        rich
  directory/ content/ media/ notification/ share/   simple
```

Rich-module layer rules:

| Layer | Contains | May import | Must not import |
|---|---|---|---|
| `domain` | entities, value objects, domain services, domain errors | stdlib, `shared.domain` | pydantic, FastAPI, SQLAlchemy, any outer layer |
| `application` | use cases; ports as `typing.Protocol`; commands and results as dataclasses; the `UnitOfWork` port | its own `domain`, `shared.domain`, other modules' `application` public API | FastAPI, SQLAlchemy, pydantic, any `infrastructure` or `api` |
| `infrastructure` | SQLAlchemy repositories and unit of work, arq jobs, S3 / SMS / FCM clients | its own `application` + `domain`, `shared.infrastructure` | any `api` |
| `api` | FastAPI routers, pydantic request/response schemas, auth dependencies | its own `application`, `shared` | any `infrastructure` (wiring happens in `main.py`) |

- **Cross-module rule.** This replaces plan §6's "only through each module's `service.py`". A module never imports another module's domain internals, infrastructure or tables, and never joins across schemas. A *query* goes through the other module's `application` public API. A *side effect* goes through an integration event (§4.3).
- **Tenancy.** The `api` layer turns credentials into a principal: a device or a staff member, with organisation and union scope. The use case receives the principal explicitly. The `UnitOfWork` adapter opens `org_session` for that organisation. Row-level security remains the last line of defence, not the only one.

### 4.2 Already-committed code

No behaviour changes. Three files move, in Task 6b:

| Before | After |
|---|---|
| `fasol_api/settings.py` | `fasol_api/shared/infrastructure/settings.py` |
| `fasol_api/db.py` | `fasol_api/shared/infrastructure/db.py` |
| `fasol_api/cases/ordering.py` | `fasol_api/cases/domain/ordering.py` |

The imports in `main.py`, `alembic/env.py` and the tests update, and the tests move to mirrored paths. The Task 6 Dart envelope code stays in `fd_domain/lib/src/events/`; §3.5 retypes it.

### 4.3 Integration events through a transactional outbox (rev 2)

Several flows fan out across modules. `consent_withdrawn` alone must crypto-shred media, drop the profile from rollups and revoke dataset rows (plan §6.2). `escalation_raised` must create an inbox item. With direct calls, `consent` would depend on `media`, `aggregation` and the ML registry. With events, each of those modules subscribes and `consent` depends on none of them.

Built in **Task 5**, because Task 5 creates the ingest transaction that writes to the outbox:

- **Table** `messaging.outbox`: `id bigint identity`, `organization_id uuid`, `topic text`, `payload jsonb`, `occurred_at timestamptz`, `dispatched_at timestamptz null`. Forced RLS on `organization_id`, the same as `cases.case_events`.
- **Write.** A use case records integration events through a `UnitOfWork` port. The SQL adapter inserts them in the **same transaction** as the change that caused them. No event is published for a rolled-back change, and none is lost for a committed one.
- **Dispatch.** An arq job reads undispatched rows in `id` order, calls the subscribers registered in `main.py`, and marks each row dispatched. It runs as a separate `fasol_worker` role with its own RLS policy on `messaging.outbox` only. Each subscriber opens its own `org_session` for the row's organisation.
  - *As built in Task 5:* the dispatcher is the plain function `dispatch_pending` in `shared/messaging/dispatcher.py`, which handles one transaction per row. The arq job that calls it is added in Phase 1, together with the worker process.
- **Delivery is at least once.** Subscribers are idempotent, keyed by the outbox `id`.
- **Payload privacy.** Payloads carry identifiers and versions only, never farmer personal data, voice or images.
- **Phase 0 scope.** Task 5 ships the table, the port, the SQL adapter and the dispatcher with a test subscriber. The first real subscribers arrive with escalation and consent (Phases 1–2).

This is also the seam for the arch doc's stage-2 split (arch doc §10): Inference and Aggregation can move out as services that consume the same events.

## 5. Tests per layer

| Layer | Test type | Needs |
|---|---|---|
| Domain | pure unit tests, decider given/when/then tests, contract fixtures | nothing; runs in milliseconds |
| Application | use-case tests against in-memory fakes of every port | no database or network |
| Adapters | integration tests: drift in-memory DB, real Postgres, HTTP against the local backend | CI services |
| Presentation | widget and golden tests with fake use cases | Linux goldens in CI |
| End to end | the Phase 0 exit test (Task 10); later on-device aeroplane-mode tests | CI and nightly |

Each port gets one shared **contract test suite** that both its fake and its real adapter must pass, so the fakes can't drift from reality. The suites are written with the first real adapter of each port (Phase 1 for `CaseEventStore`), in a test-only package, so `fd_application` never depends on `package:test`.

The in-memory stand-ins themselves live in `package:fd_application/testing.dart` (since Task 10). They are plain Dart and need no `package:test`, so other packages' tests can reuse them; the Phase 0 exit test in `fd_data` does. `fd_application.dart` doesn't export that library, and production code never imports it.

## 6. Enforcement in CI

Rules that aren't checked get broken. Task 11 adds an `architecture` job to `ci.yml`, included in the required `ci-ok` check.

- **Python.** `import-linter` contracts in `backend/pyproject.toml`, added in Task 6b and run with `uv run lint-imports`:
  - a *layers* contract over every rich module (`api | infrastructure` → `application` → `domain`), with `api` and `infrastructure` independent of each other;
  - a *forbidden* contract so no `domain` or `application` layer imports FastAPI, SQLAlchemy or pydantic;
  - a *forbidden* contract so `shared` never imports a module;
  - a *layers* contract over every simple module (`api` → `service` → `repository`), added with the first simple module;
  - an *independence* contract between modules, added with the second module. The allowed crossings are `application` public APIs, `shared.messaging`, and `identity.api.device_context`. That last one is the auth dependency every router uses; since Task 5, `cases.api` imports it.
- **Dart.** Package dependencies already make most violations compile errors (§3.8). `mobile/tool/check_layers.dart`, added in Task 6b, checks what pubspec can't:
  - `fd_domain` and `fd_application` depend only on the allowlist (plus `fd_domain` for `fd_application`);
  - no file under their `lib/` imports `dart:io`, `dart:isolate`, `dart:ui`, `package:flutter` or an adapter package;
  - `fd_farmer_ui` and `fd_ui_kit` don't depend on an adapter package, and `fd_ui_kit` doesn't depend on `fd_application`;
  - adapter packages don't depend on each other at runtime (dev dependencies are allowed, as in Task 10);
  - no package depends on an app.
- **Review.** `CODEOWNERS` assigns `fd_application/**/ports/`, `backend/**/application/ports.py`, `backend/src/fasol_api/shared/messaging/` and the import-linter configuration to `@ORG/tech-lead`, because a port or boundary change is an architecture change.

## 7. Deliberately not doing

- No interfaces for pure domain services such as `DecisionPolicy` or the decider. There is nothing to swap, so an interface is noise.
- No generic `Repository<T>` base classes, no DI container library, and no mediator or bus library on mobile. Riverpod handles wiring on mobile; `main.py` plus FastAPI `Depends` handles it on the backend.
- No separate DTO for contract-shaped data that already equals the entity (see the envelope exception in §3.4).
- No event sourcing outside `cases`. Other modules keep plain tables.
- No message broker. The Postgres outbox plus arq is enough until arch doc stage 2.
- No per-context packages until a context has its own team.
- No port without a consumer. Query ports, `Catalogue` and `ModelRegistry` land with the first code that calls them.

## 8. Changes to the approved plan

| Item | Change | Cost |
|---|---|---|
| `plan.md` §3.1 | the layer table in §3.1 above replaces the package table; adds `fd_application`, `fd_farmer_ui`, `fd_ui_kit` | doc only |
| `plan.md` §6 | modules first, two shapes, cross-module queries through `application`, side effects through the outbox | doc only |
| **New Task 6b** | create `fd_application`, `fd_farmer_ui`, `fd_ui_kit`; typed identifiers, `CaseEventType`, typed payloads and `EventCodec` (§3.5); the case decider (§3.6); `CaseEventStore`, `AgronomyRules`, `Clock`, `IdGenerator` ports and `HandleCaseCommand` with in-memory fakes; move the three backend files; import-linter; `tool/check_layers.dart` | about 1½ days |
| Task 5 | files land in `cases/{domain,application,infrastructure,api}`, `identity/api/device_context.py` and `shared/domain/ids.py`; add the outbox (§4.3) and use-case tests with fakes next to the Postgres tests | about ½ day more |
| Task 6 | its interface list is superseded by §3.5 (typed identifiers and `CaseEventType`; `deviceEventTypes` removed) | done in 6b |
| Task 7 | unchanged: it is already domain code. `EvidenceAdded.evidenceType` and `EvidenceRequested.evidenceType` move from `String` to `EvidenceType` | minutes |
| Task 8 | declare `DiagnosisModel` and `ModelInput` in `fd_application`; `PlaceholderModel` in `fd_inference` implements `DiagnosisModel`. `ModelRegistry` moves to Task 10, where it is first called (§7) | small |
| Task 10 | `SyncPushClient` implements `SyncGateway`; the exit test drives `HandleCaseCommand`, `DiagnoseEvidence` and `PushPendingEvents` with the real adapters (adapters may be dev dependencies of the test) | small |
| Task 11 | add the `architecture` CI job (`uv run lint-imports`, `fvm dart run tool/check_layers.dart`) | 1–2 hours |
| Task 12 | add ADR-0010, recording this amendment | minutes |
| Task 13 | add the CODEOWNERS rows in §6 | minutes |

Timeline impact: about two days inside Phase 0 (weeks 1–2). Phases 1–4 keep their scope, and Phase 1 screens are built against use cases and query ports from the start.

## 9. Owner decisions (resolved 2026-09-10)

1. Amendment approved, including the rev 2 changes.
2. The package names `fd_application`, `fd_farmer_ui` and `fd_ui_kit` are confirmed.
3. The backend layout is modules first, layers inside, in the two shapes of §4.1.
4. The outbox is built in Task 5; the UI packages are split in Task 6b.
