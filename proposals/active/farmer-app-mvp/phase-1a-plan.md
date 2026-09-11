# Phase 1a — Offline data spine: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A case written on the device survives a restart in a local SQLite (drift) store. It then drains to the backend through an enrolled device with rotating tokens, idempotently, with its photo uploaded resumably. Permanent rejections are dead-lettered. The device pulls its profiles' events without getting its own back. Consent is modelled on the device and on the server, and withdrawal wins.

**Architecture:** This is the first half of plan §12 Phase 1 ("`fd_data` first"). The mobile adapters implement ports that `fd_application` already declares (`CaseEventStore`, `EventOutbox`, `SyncGateway`) plus four new ones (`PullGateway`, `PulledEventStore`, `MediaQueue`, `MediaGateway`). The backend grows the `identity` and `cases` modules, adds a rich `consent` module and a simple `media` module. Cross-module effects go through the Phase 0 outbox, now dispatched by an arq worker.

**Tech Stack:**
- **Mobile:** Flutter 3.41.7 / Dart 3.11.5 (fvm), `drift` 2.35.0 (runtime only, no code generation), `sqlite3` 3.5.2 (transitive, bundled by build hooks), `http` 1.6.0, `uuid` 4.6.0, `pointycastle` 4.0.0 (dev only: the exit test's ECDSA signer).
- **Backend:** Python 3.12, FastAPI, SQLAlchemy 2 async, Alembic, `arq` 0.28.0, `cryptography` 50.0.1.
- **Infrastructure:** Postgres 16 + PostGIS, Redis 7, `tusproject/tusd:v2.10.0`, `chrislusf/seaweedfs:4.46` (S3-compatible; both images ship amd64 and arm64).

**Spec:** `proposals/active/farmer-app-mvp/plan.md` (rev 3, approved 2026-09-10) §3.2, §4.2–4.3, §6.1–6.2, §6.5, §12 Phase 1; `amendment-01-clean-architecture.md` (rev 2) §3.3–3.7, §4, §5.

**Phase 1b** (`phase-1b-plan.md`, written after PR #8 merges) covers the rest of plan §12 Phase 1: the `fd_content` runtime, `Catalogue`, `SpokenText`/`SpokenScreen`, the Home shell and bottom nav, first run, guided capture and the quality screen, the provisional result and result core, the silent field record, the backend `content` module, the Android Keystore and secure-storage adapters, WorkManager-driven sync, and the week-6 internal-track release.

## Where Phase 0 stands (2026-09-11)

Phase 0 is **not formally closed**. The owner chose to start Phase 1a anyway and to finish these by 2026-09-12:

| Open item | Blocks 1a? | Blocks 1b? |
|---|---|---|
| PR #8 (T9 content pack), waiting for a second approval | no | **yes**: `fd_content` is built against `contracts/content-pack/v1` |
| T13 (GitHub Team org, rulesets, CODEOWNERS) | no | no (the week-6 internal-track release wants it) |
| T14 spikes S2, S3, S4, S6 | no: 1a runs on `PlaceholderModel`, and sync sits behind ports | S4 decides whether 1b's background sync is WorkManager in Dart or a native Kotlin worker |

## Global Constraints

Inherited from `plan.md` "Global constraints" (every one applies). The ones this phase touches:
- Every core flow completes with **zero network**. Sync is never a gate.
- **Union-level location only.** No GPS, boundary or tenure columns in any schema.
- **Consent per farmer profile, append-only, revocation always wins.**
- Client-generated **UUID** ids, plus `organization_id` and `content_version`/`model_version` on every derived record.
- `CaseEvent` is **append-only**. Case state is a projection of its events.

From `phase-0-plan.md`, unchanged:
- **Flutter** 3.41.7, **Dart** 3.11.5, pinned in `.fvmrc`. Run every Flutter/Dart command through `fvm`.
- **Python** 3.12, managed by uv.
- **Vault rule:** Claude never auto-commits. Each "Commit" step is run by an engineer, or by Claude only after explicit approval in that session.
- **Vault TDD hook:** for `.py` files under `src/`, the test file `tests/<mirrored dirs>/test_<name>.py` must exist before the source file is written. `__init__.py` and `conftest.py` are exempt.
- **Vault secrets hook:** password- and token-style assignments use **quoted** placeholder values. Real secrets never enter the repo.
- **Commits:** Conventional Commits. Scopes: `app`, `domain`, `application`, `inference`, `data`, `content`, `backend`, `contracts`, `ml`, `infra`.
- **Contract JSON:** snake_case keys; RFC 3339 UTC timestamps with milliseconds; canonical payload hash as defined in `contracts/README.md`.
- **Ordering rule:** events with a `server_seq` first, by `server_seq`; then unsynced events by `device_seq`; ties on `event_id`; `device_time` never.

New in Phase 1a:
- **Contracts stay v1.** Every contract change here is additive (a new schema, a new optional field, a new payload schema). Each needs CODEOWNERS review and two approvals (plan §5.3).
- **Device schema v1 stays open until the week-6 internal-track release.** No build has shipped, so tasks edit `FasolDatabase`'s v1 statements in place. From the first release on, every change is a numbered drift migration with a migration test and a free-space check (plan §4.2).
- **Exact pins** for every dependency this phase adds (plan §11): `drift: 2.35.0`, `pointycastle: 4.0.0`, `arq==0.28.0`, `cryptography==50.0.1`, image tags `v2.10.0` and `4.46`.
- **Fail closed outside `local`.** Until Play Integrity is configured (A7, A13), enrolment is refused in every environment except `local`.
- **Token lifetimes:** access token 1 hour, refresh token 90 days, refresh tokens single-use.

## Decisions this plan makes (owner to confirm at approval)

Each is the recommended default. None changes an approved plan decision.

| # | Decision | Why |
|---|---|---|
| P1a-1 | **The device's `organization_id` is a build-time constant** per flavor. Enrolment is refused when the code's organisation differs. | Events are written offline before enrolment (plan §4.3), and the envelope requires `organization_id`. The pilot has one organisation (BRAC). |
| P1a-2 | **Device key: ECDSA P-256 with SHA-256**, DER signatures, SubjectPublicKeyInfo DER public keys. | Android Keystore has P-256 from API 23. Ed25519 needs API 33, above the provisional minSdk 24 (plan §8.4). |
| P1a-3 | **Opaque tokens stored hashed in Postgres**, not JWTs. A refresh signs the refresh token with the device key. A reused refresh token revokes its whole token family. | Revocation takes effect immediately with no key distribution; the lookup cost is irrelevant at pilot scale. |
| P1a-4 | **Consent events use `case_id = profile_id`** (one consent stream per profile). **A withdrawal is final for that profile in the MVP**: a profile is consented only if it has a grant and no withdrawal. | The envelope requires a `case_id`, and the contract already lists the consent types as case events. The rule is order-free, so no timestamp can undo a withdrawal. Re-consent is a Phase 3 UI decision. |
| P1a-5 | **Ingest takes a per-organisation advisory lock** for its transaction. | `server_seq` then commits in order within an organisation, so the pull cursor is a safe high-water mark (plan §4.3). Server-authored events (Phase 2) take the same lock. |
| P1a-6 | **The evidence id is the `evidence_added` event's `event_id`.** The tus pre-create hook sets the upload id to it. | "Resumable upload keyed by evidence id" (plan §4.3) with no contract change. |
| P1a-7 | **SeaweedFS instead of MinIO** for local S3. | MinIO stopped publishing community images after 2025-09-07. Plan §8.3 names SeaweedFS as the alternative. |
| P1a-8 | **drift without code generation.** The adapter writes its own SQL and stores the envelope JSON. | No `build_runner` in CI and no generated files to review; the adapter owns its mapping (amendment-01 §3.4). |
| P1a-9 | **`EventDraft` gains an optional `mediaPath`.** The store queues the file in the same transaction as its event. | A crash between "event written" and "upload queued" would otherwise lose the photo. This is a port change, so it needs tech-lead review (amendment-01 §6). |
| P1a-10 | **Pull never returns the requesting device's own events.** | The device already has them and learns their `server_seq` from the push response. |
| P1a-11 | **A new profile is claimed by the first device that pushes an event for it.** Another device's events for it are `forbidden`. | `device_profiles` membership (plan §4.3) needs a source. Handover (plan §4.3) moves it later. |

## File Structure

```
mobile/
  pubspec.yaml                                         # + packages/fd_port_contracts
  tool/check_layers.dart  test/check_layers_test.dart  # + fd_port_contracts is dev-only
  packages/fd_port_contracts/                          # NEW, test-only (amendment-01 §5)
    lib/fd_port_contracts.dart  lib/src/case_event_store_contract.dart
    test/in_memory_contract_test.dart
  packages/fd_domain/lib/src/consent/consent.dart      # T8
  packages/fd_domain/lib/src/events/{case_payload,event_codec}.dart   # T8: consent payloads
  packages/fd_domain/lib/src/cases/case_decider.dart   # T8: evolve() accepts consent payloads
  packages/fd_application/lib/src/
    cases/ports/case_event_store.dart                  # T12: EventDraft.mediaPath
    cases/pinned_case.dart                             # T12: draft(mediaPath:)
    diagnosis/use_cases/diagnose_evidence.dart         # T12: passes the photo path
    profiles/use_cases/record_consent.dart             # T8
    sync/ports/{pull_gateway,pulled_event_store,media_queue,media_gateway}.dart   # T7, T12
    sync/use_cases/{apply_pulled_events,upload_pending_media,sync_now}.dart       # T7, T12, T13
    testing/in_memory.dart                             # T7, T12: the fakes grow with the ports
  packages/fd_data/lib/src/
    db/{fasol_database,drift_case_event_store}.dart    # T1, T7, T12
    sync/pull_client.dart                              # T7
    media/tus_client.dart                              # T12
    auth/{device_key,credential_store,enrolment_client,auth_session,authenticated_client}.dart  # T13
  packages/fd_data/test/{db,sync,media,auth}/…  test/p1a_exit_test.dart
backend/
  pyproject.toml                                       # arq, cryptography; import-linter contracts
  alembic/versions/{0003_identity,0004_device_profiles,0005_pull_index,0006_consent,0007_media}.py
  src/fasol_api/
    main.py  worker.py  admin_cli.py
    identity/{domain,application,infrastructure,api}/… # T2–T5
    cases/application/{ports,ingest_events,pull_events}.py  cases/api/sync_router.py  # T5, T6, T9
    consent/{domain,application,infrastructure}/…      # T9
    media/{api/hooks_router,service,repository}.py     # T11
  tests/… mirrored
contracts/
  identity/v1/{enrol-request,refresh-request,token-response}.schema.json          # T4
  sync/v1/pull-response.schema.json                                                 # T6
  events/v1/payloads/{consent_granted,consent_withdrawn}.schema.json               # T8
  fixtures/v1/{token-response,pull-response}/{valid,invalid}/…  events/valid/consent_*.json
infra/docker-compose.yml  infra/.env.example  Makefile                             # T10, T11
.github/workflows/ci.yml                                                            # T14
```

## Task order and parallelism

```
Mobile:   T1 ─┬─ T7 ──┐
              ├─ T8 ──┤
              └─ T12 ─┴─ T13 ──┐
                               ├── T14 (Phase 1a exit)
Backend:  T2 ─ T3 ─ T4 ─ T5 ─ T6 ─ T10 ─ T9 ─ T11 ──┘
```

- Two engineers: mobile takes T1, T7, T8, T12, T13; backend takes T2, T3, T4, T5, T6, T10, T9, T11 in that order, because migrations 0003–0007 form one chain. They meet at T14.
- T6 writes the pull contract and T7 reads its fixtures, so T6's contract commit lands first.
- T8's contract commit (consent payload schemas and fixtures) lands before T9.

---

### Task 1: drift event store, outbox and dead-letter, with a shared port contract suite

The first real adapter for `CaseEventStore` and `EventOutbox`. It also creates the port contract suite that amendment-01 §5 asks for: one test suite that both the in-memory fake and the drift adapter must pass, so the fake can't drift from reality.

**Files:**
- Create:
  - `mobile/packages/fd_port_contracts/{pubspec.yaml,analysis_options.yaml}`
  - `mobile/packages/fd_port_contracts/lib/fd_port_contracts.dart`
  - `mobile/packages/fd_port_contracts/lib/src/case_event_store_contract.dart`
  - `mobile/packages/fd_data/lib/src/db/fasol_database.dart`
  - `mobile/packages/fd_data/lib/src/db/drift_case_event_store.dart`
- Modify:
  - `mobile/pubspec.yaml` (workspace member)
  - `mobile/tool/check_layers.dart` (test-only rule)
  - `mobile/packages/fd_data/pubspec.yaml`, `mobile/packages/fd_data/lib/fd_data.dart`
- Test:
  - `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`
  - `mobile/packages/fd_data/test/db/drift_case_event_store_test.dart`
  - `mobile/test/check_layers_test.dart`

**Interfaces:**
- Consumes: `CaseEventStore`, `EventDraft`, `EventOutbox`, `AcceptedEvent`, `RejectedEvent`, `DeviceContext` (`fd_application`); `CaseEvent`, `orderForProjection`, `EventOrderKey` (`fd_domain`); `InMemoryCaseEventStore` (`package:fd_application/testing.dart`).
- Produces:
  - `package:fd_port_contracts/fd_port_contracts.dart`:
    - `typedef StoreUnderTest = ({CaseEventStore store, EventOutbox outbox});`
    - `void caseEventStoreContract(String name, Future<StoreUnderTest> Function() create, {Future<void> Function()? dispose})`
    - `EventDraft contractDraft(CaseId caseId, CasePayload payload)`, constants `contractCaseA`, `contractCaseB`
  - `package:fd_data/fd_data.dart`:
    - `final class FasolDatabase extends GeneratedDatabase` with `FasolDatabase.file(File)`, `FasolDatabase.memory()`
    - `final class DriftCaseEventStore implements CaseEventStore, EventOutbox` with `DriftCaseEventStore(FasolDatabase db, {DateTime Function()? now})`
  - Tables in schema v1: `meta(key, value)`, `case_events(event_id, case_id, device_id, device_seq, server_seq, envelope)`, `outbox(event_id, enqueued_at)`, `dead_letters(event_id, reason, recorded_at)`.

- [ ] **Step 1: Create the `fd_port_contracts` package**

`mobile/packages/fd_port_contracts/pubspec.yaml`:

```yaml
name: fd_port_contracts
description: Contract test suites for fd_application ports (amendment-01 rev 2 §5). Test-only; never a runtime dependency.
version: 0.1.0
publish_to: none
resolution: workspace

environment:
  sdk: ^3.11.0

dependencies:
  fd_application:
    path: ../fd_application
  fd_domain:
    path: ../fd_domain
  test: ^1.25.6

dev_dependencies:
  lints: ^6.0.0
```

```bash
cp mobile/packages/fd_application/analysis_options.yaml mobile/packages/fd_port_contracts/
```

In `mobile/pubspec.yaml`, add `  - packages/fd_port_contracts` to the `workspace:` list, after `packages/fd_farmer_ui`.

- [ ] **Step 2: Write the contract suite** — `mobile/packages/fd_port_contracts/lib/src/case_event_store_contract.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

typedef StoreUnderTest = ({CaseEventStore store, EventOutbox outbox});

const contractCaseA = CaseId('01920000-0000-7000-8000-0000000000c1');
const contractCaseB = CaseId('01920000-0000-7000-8000-0000000000c2');
const _profile = ProfileId('01920000-0000-7000-8000-0000000000f1');
const _device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const _opened = CaseOpened(cropId: 'rice', unionId: 'u1');
const _leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);

var _nextId = 0;

EventDraft contractDraft(CaseId caseId, CasePayload payload) => EventDraft(
  eventId: EventId(
    '01920000-0000-7000-8000-${(++_nextId).toString().padLeft(12, '0')}',
  ),
  caseId: caseId,
  profileId: _profile,
  organizationId: _device.organizationId,
  deviceId: _device.deviceId,
  deviceTime: DateTime.utc(2026, 9, 28, 8),
  contentVersion: 'fixture-rice@0.1.0',
  modelVersion: 'placeholder-0.1.0',
  payload: payload,
);

// Every CaseEventStore + EventOutbox implementation must pass this, the in-memory
// fake included, so the fake can't drift from the real adapter.
void caseEventStoreContract(
  String name,
  Future<StoreUnderTest> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the CaseEventStore + EventOutbox contract', () {
    late CaseEventStore store;
    late EventOutbox outbox;

    setUp(() async {
      final s = await create();
      store = s.store;
      outbox = s.outbox;
    });
    if (dispose != null) tearDown(dispose);

    test('append numbers device_seq from 1, continuing across calls', () async {
      final first = await store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _leaf),
      ]);
      final second = await store.append([contractDraft(contractCaseB, _opened)]);

      expect([for (final e in [...first, ...second]) e.deviceSeq], [1, 2, 3]);
    });

    test('a stored event reads back with the same envelope and hash', () async {
      final [stored] = await store.append([contractDraft(contractCaseA, _opened)]);

      final [read] = await store.eventsFor(contractCaseA);

      expect(read.toEnvelopeJson(), stored.toEnvelopeJson());
    });

    test('eventsFor returns only that case, in device_seq order', () async {
      await store.append([contractDraft(contractCaseA, _opened)]);
      await store.append([contractDraft(contractCaseB, _opened)]);
      await store.append([contractDraft(contractCaseA, _leaf)]);

      final events = await store.eventsFor(contractCaseA);

      expect([for (final e in events) e.deviceSeq], [1, 3]);
      expect(events.every((e) => e.caseId == contractCaseA), isTrue);
    });

    test('appended events are pending, oldest first, up to the limit', () async {
      await store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _leaf),
        contractDraft(contractCaseB, _opened),
      ]);

      final pending = await outbox.pending(limit: 2);

      expect([for (final e in pending) e.deviceSeq], [1, 2]);
    });

    test('accepted events leave the outbox and stay in their case', () async {
      final events = await store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _leaf),
      ]);

      await outbox.markAccepted([
        for (final (i, e) in events.indexed)
          AcceptedEvent(eventId: e.eventId, serverSeq: 40 + i, duplicate: false),
      ]);

      expect(await outbox.pending(limit: 10), isEmpty);
      expect(
        [for (final e in await store.eventsFor(contractCaseA)) e.eventId],
        [for (final e in events) e.eventId],
      );
    });

    test('dead-lettered events leave the outbox and stay in their case', () async {
      final [opened, leaf] = await store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _leaf),
      ]);

      await outbox.deadLetter([
        RejectedEvent(eventId: leaf.eventId, reason: 'conflict', retryable: false),
      ]);

      expect(
        [for (final e in await outbox.pending(limit: 10)) e.eventId],
        [opened.eventId],
      );
      expect(await store.eventsFor(contractCaseA), hasLength(2));
    });
  });
}
```

`mobile/packages/fd_port_contracts/lib/fd_port_contracts.dart`:

```dart
library;

export 'src/case_event_store_contract.dart';
```

- [ ] **Step 3: Run the suite against the in-memory fake** — `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_port_contracts/fd_port_contracts.dart';

void main() {
  caseEventStoreContract('InMemoryCaseEventStore', () async {
    final store = InMemoryCaseEventStore();
    return (store: store, outbox: store);
  });
}
```

Run: `cd mobile && fvm dart pub get && cd packages/fd_port_contracts && fvm dart test`
Expected: 6 tests passed. The fake already behaves this way; this proves the suite itself before the drift adapter exists.

- [ ] **Step 4: Write the failing layer-rule test** — in `mobile/test/check_layers_test.dart`

Add `pkg('fd_port_contracts', deps: {'fd_application', 'fd_domain', 'test'})` to the `intended` list, and add `'fd_port_contracts'` to the `devDeps` of the `fd_data` entry. Then add this test inside `main()`:

```dart
  test('fd_port_contracts is test-only: a runtime dependency is a violation', () {
    expect(
      checkLayers([
        pkg('fd_data', deps: {'fd_domain', 'fd_application', 'fd_port_contracts'}),
      ]),
      ['fd_data depends on test-only fd_port_contracts'],
    );
  });
```

Run: `cd mobile && fvm dart test test/check_layers_test.dart`
Expected: FAIL on the new test (`Expected: [...] Actual: []`).

- [ ] **Step 5: Add the rule** — in `mobile/tool/check_layers.dart`

Below `const apps = {'farmer_app'};` add:

```dart
// Contract suites depend on package:test; nothing may ship them (amendment-01 rev 2 §5).
const testOnly = {'fd_port_contracts'};
```

Inside the `for (final p in packages)` loop in `checkLayers`, after the `apps` check, add:

```dart
    for (final dep in p.dependencies.intersection(testOnly)) {
      violations.add('${p.name} depends on test-only $dep');
    }
```

Run: `cd mobile && fvm dart test test/check_layers_test.dart && fvm dart run tool/check_layers.dart`
Expected: all tests pass; `check_layers: OK`.

- [ ] **Step 6: Add dependencies to `fd_data`**

```bash
cd mobile/packages/fd_data
fvm dart pub add drift:2.35.0 'dev:fd_port_contracts:{"path":"../fd_port_contracts"}'
```

- [ ] **Step 7: Write the failing drift tests** — `mobile/packages/fd_data/test/db/drift_case_event_store_test.dart`

```dart
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_port_contracts/fd_port_contracts.dart';
import 'package:test/test.dart';

const opened = CaseOpened(cropId: 'rice', unionId: 'u1');
const leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);

void main() {
  late FasolDatabase memoryDb;

  caseEventStoreContract('DriftCaseEventStore', () async {
    memoryDb = FasolDatabase.memory();
    final store = DriftCaseEventStore(memoryDb);
    return (store: store, outbox: store);
  }, dispose: () => memoryDb.close());

  group('on a file', () {
    late Directory dir;
    late File file;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('fd_data_db');
      file = File('${dir.path}/fasol.sqlite');
    });
    tearDown(() => dir.delete(recursive: true));

    test('events, device_seq and the outbox survive a close and reopen', () async {
      var db = FasolDatabase.file(file);
      await DriftCaseEventStore(db).append([contractDraft(contractCaseA, opened)]);
      await db.close();

      db = FasolDatabase.file(file);
      final store = DriftCaseEventStore(db);
      final [next] = await store.append([contractDraft(contractCaseA, leaf)]);

      expect(next.deviceSeq, 2);
      expect(await store.eventsFor(contractCaseA), hasLength(2));
      expect(await store.pending(limit: 10), hasLength(2));
      await db.close();
    });

    test('runs in WAL mode with a 5 s busy timeout (plan §3.2)', () async {
      final db = FasolDatabase.file(file);

      final mode = await db.customSelect('PRAGMA journal_mode').getSingle();
      final timeout = await db.customSelect('PRAGMA busy_timeout').getSingle();

      expect(mode.data.values.single, 'wal');
      expect(timeout.data.values.single, 5000);
      await db.close();
    });
  });

  group('in memory', () {
    late FasolDatabase db;
    late DriftCaseEventStore store;

    setUp(() {
      db = FasolDatabase.memory();
      store = DriftCaseEventStore(db, now: () => DateTime.utc(2026, 9, 28, 9));
    });
    tearDown(() => db.close());

    test('a failed append writes nothing and gives back its device_seq', () async {
      final duplicate = contractDraft(contractCaseA, opened);

      await expectLater(
        store.append([contractDraft(contractCaseA, leaf), duplicate, duplicate]),
        throwsA(anything),
      );

      expect(await store.eventsFor(contractCaseA), isEmpty);
      expect(await store.pending(limit: 10), isEmpty);
      final [first] = await store.append([contractDraft(contractCaseA, opened)]);
      expect(first.deviceSeq, 1);
    });

    test('accepted events record their server_seq', () async {
      final [event] = await store.append([contractDraft(contractCaseA, opened)]);

      await store.markAccepted([
        AcceptedEvent(eventId: event.eventId, serverSeq: 41, duplicate: false),
      ]);

      final row = await db
          .customSelect('SELECT server_seq FROM case_events')
          .getSingle();
      expect(row.read<int>('server_seq'), 41);
    });

    test('dead letters keep the reason and time', () async {
      final [event] = await store.append([contractDraft(contractCaseA, opened)]);

      await store.deadLetter([
        RejectedEvent(eventId: event.eventId, reason: 'conflict', retryable: false),
      ]);

      final row = await db
          .customSelect('SELECT event_id, reason, recorded_at FROM dead_letters')
          .getSingle();
      expect(row.read<String>('event_id'), event.eventId);
      expect(row.read<String>('reason'), 'conflict');
      expect(
        row.read<int>('recorded_at'),
        DateTime.utc(2026, 9, 28, 9).millisecondsSinceEpoch,
      );
    });
  });
}
```

- [ ] **Step 8: Run them to make sure they fail**

Run: `cd mobile/packages/fd_data && fvm dart test test/db/`
Expected: compile error `Undefined name 'FasolDatabase'`.

- [ ] **Step 9: Write the database** — `mobile/packages/fd_data/lib/src/db/fasol_database.dart`

```dart
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

// drift without code generation: this adapter owns its SQL and its row mapping
// (amendment-01 rev 2 §3.4). Schema v1 stays open until the week-6 internal release;
// after that every change is a numbered migration.
final class FasolDatabase extends GeneratedDatabase {
  FasolDatabase(super.executor);

  factory FasolDatabase.file(File file) =>
      FasolDatabase(NativeDatabase(file, setup: _configure));

  factory FasolDatabase.memory() =>
      FasolDatabase(NativeDatabase.memory(setup: _configure));

  // Single writer, WAL, and a busy timeout so the sync worker and the UI never fail
  // on a short lock (plan §3.2). In-memory databases ignore WAL.
  static void _configure(dynamic sqlite) {
    sqlite
      ..execute('PRAGMA journal_mode = WAL')
      ..execute('PRAGMA busy_timeout = 5000')
      ..execute('PRAGMA foreign_keys = ON');
  }

  static const _schemaV1 = [
    'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) STRICT',
    '''
    CREATE TABLE case_events (
      event_id   TEXT PRIMARY KEY,
      case_id    TEXT NOT NULL,
      device_id  TEXT NOT NULL,
      device_seq INTEGER NOT NULL,
      server_seq INTEGER UNIQUE,
      envelope   TEXT NOT NULL,
      UNIQUE (device_id, device_seq)
    ) STRICT
    ''',
    'CREATE INDEX case_events_case_id ON case_events (case_id)',
    '''
    CREATE TABLE outbox (
      event_id    TEXT PRIMARY KEY REFERENCES case_events (event_id),
      enqueued_at INTEGER NOT NULL
    ) STRICT
    ''',
    '''
    CREATE TABLE dead_letters (
      event_id    TEXT PRIMARY KEY REFERENCES case_events (event_id),
      reason      TEXT NOT NULL,
      recorded_at INTEGER NOT NULL
    ) STRICT
    ''',
  ];

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      for (final statement in _schemaV1) {
        await customStatement(statement);
      }
    },
  );
}
```

`_configure` takes `dynamic` so `fd_data` doesn't need a direct `sqlite3` dependency; drift passes its `Database`.

- [ ] **Step 10: Write the store** — `mobile/packages/fd_data/lib/src/db/drift_case_event_store.dart`

```dart
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'fasol_database.dart';

// CaseEventStore and its sync outbox in one database, so an event and its outbox row
// commit together (plan §3.2). Rows keep the contract envelope as JSON; the columns
// beside it exist only for lookups and ordering.
final class DriftCaseEventStore implements CaseEventStore, EventOutbox {
  DriftCaseEventStore(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final FasolDatabase _db;
  final DateTime Function() _now;

  @override
  Future<List<CaseEvent>> eventsFor(CaseId caseId) async {
    final rows = await _db
        .customSelect(
          'SELECT envelope, server_seq FROM case_events WHERE case_id = ?',
          variables: [Variable.withString(caseId)],
        )
        .get();
    final events = [
      for (final row in rows)
        (_decode(row.read<String>('envelope')), row.readNullable<int>('server_seq')),
    ];
    return [
      for (final (event, _) in orderForProjection(
        events,
        (e) => EventOrderKey(
          eventId: e.$1.eventId,
          deviceSeq: e.$1.deviceSeq,
          serverSeq: e.$2,
        ),
      ))
        event,
    ];
  }

  @override
  Future<List<CaseEvent>> append(List<EventDraft> drafts) =>
      _db.transaction(() async {
        var seq = await _lastDeviceSeq();
        final events = [for (final d in drafts) d.toEvent(deviceSeq: ++seq)];
        final enqueuedAt = _now().millisecondsSinceEpoch;
        for (final event in events) {
          await _db.customStatement(
            'INSERT INTO case_events (event_id, case_id, device_id, device_seq, envelope) '
            'VALUES (?, ?, ?, ?, ?)',
            [
              event.eventId,
              event.caseId,
              event.deviceId,
              event.deviceSeq,
              jsonEncode(event.toEnvelopeJson()),
            ],
          );
          await _db.customStatement(
            'INSERT INTO outbox (event_id, enqueued_at) VALUES (?, ?)',
            [event.eventId, enqueuedAt],
          );
        }
        await _db.customStatement(
          "INSERT INTO meta (key, value) VALUES ('device_seq', ?) "
          'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
          ['$seq'],
        );
        return events;
      });

  @override
  Future<List<CaseEvent>> pending({required int limit}) async {
    final rows = await _db
        .customSelect(
          'SELECT e.envelope FROM outbox o JOIN case_events e USING (event_id) '
          'ORDER BY e.device_seq LIMIT ?',
          variables: [Variable.withInt(limit)],
        )
        .get();
    return [for (final row in rows) _decode(row.read<String>('envelope'))];
  }

  @override
  Future<void> markAccepted(List<AcceptedEvent> accepted) =>
      _db.transaction(() async {
        for (final a in accepted) {
          await _db.customStatement(
            'UPDATE case_events SET server_seq = ? WHERE event_id = ?',
            [a.serverSeq, a.eventId],
          );
          await _db.customStatement(
            'DELETE FROM outbox WHERE event_id = ?',
            [a.eventId],
          );
        }
      });

  @override
  Future<void> deadLetter(List<RejectedEvent> rejected) =>
      _db.transaction(() async {
        final recordedAt = _now().millisecondsSinceEpoch;
        for (final r in rejected) {
          await _db.customStatement(
            'INSERT INTO dead_letters (event_id, reason, recorded_at) VALUES (?, ?, ?) '
            'ON CONFLICT (event_id) DO NOTHING',
            [r.eventId, r.reason, recordedAt],
          );
          await _db.customStatement(
            'DELETE FROM outbox WHERE event_id = ?',
            [r.eventId],
          );
        }
      });

  Future<int> _lastDeviceSeq() async {
    final row = await _db
        .customSelect("SELECT value FROM meta WHERE key = 'device_seq'")
        .getSingleOrNull();
    return row == null ? 0 : int.parse(row.read<String>('value'));
  }

  static CaseEvent _decode(String envelope) =>
      CaseEvent.fromJson(jsonDecode(envelope) as Map<String, Object?>);
}
```

Replace `mobile/packages/fd_data/lib/fd_data.dart` with:

```dart
library;

export 'src/db/drift_case_event_store.dart';
export 'src/db/fasol_database.dart';
// SyncPushClient implements fd_application's SyncGateway port (amendment-01 rev 2).
export 'src/sync/push_client.dart';
```

- [ ] **Step 11: Run the drift tests**

Run: `cd mobile/packages/fd_data && fvm dart test test/db/`
Expected: 11 tests passed (6 contract + 5 drift). The first run compiles SQLite through the `sqlite3` build hook, which takes about a minute.

- [ ] **Step 12: Run every mobile suite and the layer check, then commit**

Run: `cd mobile && fvm flutter analyze packages apps tool test && fvm dart run tool/check_layers.dart && for p in packages/*; do find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue; (cd "$p" && fvm dart test -x integration) || exit 1; done`
Expected: `No issues found!`, `check_layers: OK`, every package passes.

```bash
git add mobile/pubspec.yaml mobile/tool/check_layers.dart mobile/test/check_layers_test.dart \
  mobile/packages/fd_port_contracts/ mobile/packages/fd_data/
git commit -m "feat(data): drift event store with outbox and dead-letter, and a shared port contract suite"
```

---

### Task 2: identity use cases — enrolment codes, device enrolment, token refresh, authentication

The rules of plan §6.1 as pure application code, tested against in-memory fakes. SQL comes in Task 3 and HTTP in Task 4.

**Files:**
- Create:
  - `backend/src/fasol_api/identity/domain/{__init__,tokens,device}.py`
  - `backend/src/fasol_api/identity/application/{__init__,ports,issue_enrolment_code,enrol_device,refresh_tokens,authenticate_device}.py`
- Test:
  - `backend/tests/identity/domain/test_tokens.py`, `backend/tests/identity/domain/test_device.py`
  - `backend/tests/identity/application/conftest.py` (fakes)
  - `backend/tests/identity/application/test_{issue_enrolment_code,enrol_device,refresh_tokens,authenticate_device}.py`

**Interfaces:**
- Consumes: `DeviceId`, `OrganizationId` (`shared.domain.ids`); `DeviceContext` (`shared.domain.principal`).
- Produces:
  - `identity.domain.tokens`: `TokenKind = Literal["access", "refresh"]`, `ACCESS_TTL = timedelta(hours=1)`, `REFRESH_TTL = timedelta(days=90)`, `sha256_hex(secret: str) -> str`, `new_token() -> str`, `new_enrolment_code() -> str`, `normalise_code(code: str) -> str`, `utcnow() -> datetime`
  - `identity.domain.device`: `Device(device_id, organization_id, public_key_der: bytes, revoked: bool = False)`, `IssuedToken(token_sha256, kind, device_id, organization_id, family_id: UUID, expires_at)`, `TokenPair(organization_id, access_token, access_expires_at, refresh_token, refresh_expires_at)`, `issue_pair(device, family_id, now, access_ttl, refresh_ttl) -> tuple[TokenPair, list[IssuedToken]]`
  - `identity.application.ports`: `ResolvedToken`, `EnrolmentRedemption`, `TokenLookup`, `DeviceRepository`, `TokenRepository`, `EnrolmentCodeRepository`, `IdentityUnitOfWork`, `IdentityUnitOfWorkFactory`, `IntegrityVerifier`, `SignatureVerifier`, `Clock`
  - Use cases (each one public `__call__`): `IssueEnrolmentCode -> IssuedCode`, `EnrolDevice -> TokenPair | EnrolRejected`, `RefreshTokens -> TokenPair | RefreshRejected`, `AuthenticateDevice -> DeviceContext | None`

- [ ] **Step 1: Write the failing domain tests**

`backend/tests/identity/domain/test_tokens.py`:

```python
from fasol_api.identity.domain.tokens import (
    CODE_ALPHABET,
    new_enrolment_code,
    new_token,
    normalise_code,
    sha256_hex,
)


def test_sha256_hex_matches_a_known_vector():
    assert sha256_hex("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"


def test_tokens_carry_at_least_256_bits_and_differ():
    first, second = new_token(), new_token()
    assert len(first) >= 43
    assert first != second


def test_enrolment_codes_avoid_look_alike_characters():
    assert not set("01IOL") & set(CODE_ALPHABET)
    code = new_enrolment_code()
    assert len(code) == 10
    assert set(code) <= set(CODE_ALPHABET)


def test_codes_are_normalised_before_hashing():
    assert normalise_code(" abcd-efgh 23 ") == "ABCDEFGH23"
```

`backend/tests/identity/domain/test_device.py`:

```python
from datetime import UTC, datetime, timedelta
from uuid import uuid4

from fasol_api.identity.domain.device import Device, issue_pair
from fasol_api.identity.domain.tokens import sha256_hex
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

NOW = datetime(2026, 9, 28, 8, tzinfo=UTC)


def test_issue_pair_stores_only_hashes_with_their_lifetimes():
    device = Device(DeviceId(uuid4()), OrganizationId(uuid4()), b"key")
    family = uuid4()

    pair, rows = issue_pair(device, family, NOW, timedelta(hours=1), timedelta(days=90))

    access, refresh = rows
    assert (access.kind, refresh.kind) == ("access", "refresh")
    assert access.token_sha256 == sha256_hex(pair.access_token)
    assert refresh.token_sha256 == sha256_hex(pair.refresh_token)
    assert pair.access_token not in {access.token_sha256, refresh.token_sha256}
    assert (access.expires_at, refresh.expires_at) == (NOW + timedelta(hours=1), NOW + timedelta(days=90))
    assert {access.family_id, refresh.family_id} == {family}
    assert pair.organization_id == device.organization_id
```

- [ ] **Step 2: Run them to make sure they fail**

Run: `cd backend && uv run pytest tests/identity/domain -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.identity.domain'`.

- [ ] **Step 3: Write the domain**

`backend/src/fasol_api/identity/domain/__init__.py`: empty.

`backend/src/fasol_api/identity/domain/tokens.py`:

```python
import hashlib
import secrets
from datetime import UTC, datetime, timedelta
from typing import Literal

TokenKind = Literal["access", "refresh"]

ACCESS_TTL = timedelta(hours=1)
REFRESH_TTL = timedelta(days=90)

# Read aloud and typed from a QR fallback, so no 0/O, 1/I/L.
CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CODE_LENGTH = 10


def sha256_hex(secret: str) -> str:
    return hashlib.sha256(secret.encode()).hexdigest()


def new_token() -> str:
    return secrets.token_urlsafe(32)


def new_enrolment_code() -> str:
    return "".join(secrets.choice(CODE_ALPHABET) for _ in range(CODE_LENGTH))


def normalise_code(code: str) -> str:
    return code.strip().upper().replace("-", "").replace(" ", "")


def utcnow() -> datetime:
    return datetime.now(UTC)
```

`backend/src/fasol_api/identity/domain/device.py`:

```python
from dataclasses import dataclass
from datetime import datetime, timedelta
from uuid import UUID

from fasol_api.identity.domain.tokens import TokenKind, new_token, sha256_hex
from fasol_api.shared.domain.ids import DeviceId, OrganizationId


@dataclass(frozen=True)
class Device:
    device_id: DeviceId
    organization_id: OrganizationId
    public_key_der: bytes
    revoked: bool = False


@dataclass(frozen=True)
class IssuedToken:
    """What the server keeps: a hash, never the token itself."""

    token_sha256: str
    kind: TokenKind
    device_id: DeviceId
    organization_id: OrganizationId
    family_id: UUID
    expires_at: datetime


@dataclass(frozen=True)
class TokenPair:
    """What the device gets, once."""

    organization_id: OrganizationId
    access_token: str
    access_expires_at: datetime
    refresh_token: str
    refresh_expires_at: datetime


def issue_pair(
    device: Device,
    family_id: UUID,
    now: datetime,
    access_ttl: timedelta,
    refresh_ttl: timedelta,
) -> tuple[TokenPair, list[IssuedToken]]:
    access, refresh = new_token(), new_token()
    pair = TokenPair(
        organization_id=device.organization_id,
        access_token=access,
        access_expires_at=now + access_ttl,
        refresh_token=refresh,
        refresh_expires_at=now + refresh_ttl,
    )
    rows = [
        IssuedToken(
            sha256_hex(secret), kind, device.device_id, device.organization_id, family_id, expiry
        )
        for secret, kind, expiry in (
            (access, "access", pair.access_expires_at),
            (refresh, "refresh", pair.refresh_expires_at),
        )
    ]
    return pair, rows
```

Run: `cd backend && uv run pytest tests/identity/domain -q`
Expected: 5 passed.

- [ ] **Step 4: Write the fakes** — `backend/tests/identity/application/conftest.py`

```python
from datetime import UTC, datetime, timedelta

import pytest

from fasol_api.identity.application.enrol_device import EnrolDevice
from fasol_api.identity.application.ports import ResolvedToken
from fasol_api.identity.domain.tokens import normalise_code, sha256_hex


class Clock:
    def __init__(self) -> None:
        self.now = datetime(2026, 9, 28, 8, tzinfo=UTC)

    def __call__(self) -> datetime:
        return self.now

    def advance(self, delta: timedelta) -> None:
        self.now += delta


class FakeCodes:
    """EnrolmentRedemption: code hash -> [organisation, uses left]."""

    def __init__(self) -> None:
        self.codes = {}

    def add(self, code, organization_id, uses=1):
        self.codes[sha256_hex(normalise_code(code))] = [organization_id, uses]

    async def redeem(self, code_sha256):
        entry = self.codes.get(code_sha256)
        if entry is None or entry[1] < 1:
            return None
        entry[1] -= 1
        return entry[0]


class InMemoryIdentity:
    """The identity tables, the TokenLookup and the unit-of-work factory in one."""

    def __init__(self) -> None:
        self.devices = {}
        self.tokens = {}
        self.codes_added = []

    def __call__(self, organization_id):
        return _UnitOfWork(self, organization_id)

    async def resolve(self, token_sha256, kind):
        row = self.tokens.get(token_sha256)
        if row is None or row["token"].kind != kind:
            return None
        token = row["token"]
        return ResolvedToken(
            device_id=token.device_id,
            organization_id=token.organization_id,
            family_id=token.family_id,
            expires_at=token.expires_at,
            used=row["used"],
            revoked=row["revoked"],
            device_revoked=self.devices[token.device_id].revoked,
        )


class _Devices:
    def __init__(self, world, organization_id) -> None:
        self._world, self._org = world, organization_id

    async def get(self, device_id):
        device = self._world.devices.get(device_id)
        return device if device is not None and device.organization_id == self._org else None

    async def add(self, device):
        self._world.devices[device.device_id] = device


class _Tokens:
    def __init__(self, world) -> None:
        self._world = world

    async def add(self, tokens):
        for token in tokens:
            self._world.tokens[token.token_sha256] = {"token": token, "used": False, "revoked": False}

    async def mark_used(self, token_sha256):
        row = self._world.tokens[token_sha256]
        if row["used"]:
            return False
        row["used"] = True
        return True

    async def revoke_family(self, family_id):
        for row in self._world.tokens.values():
            if row["token"].family_id == family_id:
                row["revoked"] = True


class _Codes:
    def __init__(self, world, organization_id) -> None:
        self._world, self._org = world, organization_id

    async def add(self, code_sha256, expires_at, max_uses):
        self._world.codes_added.append((self._org, code_sha256, expires_at, max_uses))


class _UnitOfWork:
    def __init__(self, world, organization_id) -> None:
        self.devices = _Devices(world, organization_id)
        self.tokens = _Tokens(world)
        self.enrolment_codes = _Codes(world, organization_id)

    async def __aenter__(self):
        return self

    async def __aexit__(self, exc_type, exc, tb):
        return None


class FakeIntegrity:
    def __init__(self, ok: bool = True) -> None:
        self.ok = ok

    async def verify(self, integrity_token, device_id):
        return self.ok


class FakeSignatures:
    """A 'P-256 key' starts with P256:, and a valid signature is b'signed:' + message."""

    def is_p256_public_key(self, der):
        return der.startswith(b"P256:")

    def verify(self, public_key_der, message, signature_der):
        return public_key_der.startswith(b"P256:") and signature_der == b"signed:" + message


@pytest.fixture
def clock() -> Clock:
    return Clock()


@pytest.fixture
def world() -> InMemoryIdentity:
    return InMemoryIdentity()


@pytest.fixture
def codes() -> FakeCodes:
    return FakeCodes()


@pytest.fixture
def signatures() -> FakeSignatures:
    return FakeSignatures()


@pytest.fixture
def sign():
    return lambda message: b"signed:" + message.encode()


# Test modules can't import each other under --import-mode=importlib, so helpers are fixtures.
@pytest.fixture
def make_enrol(world, codes, clock, signatures):
    def make(integrity_ok: bool = True) -> EnrolDevice:
        return EnrolDevice(
            codes=codes,
            uow_factory=world,
            integrity=FakeIntegrity(ok=integrity_ok),
            signatures=signatures,
            clock=clock,
        )

    return make
```

- [ ] **Step 5: Write the failing use-case tests**

`backend/tests/identity/application/test_issue_enrolment_code.py`:

```python
from datetime import timedelta
from uuid import uuid4

import pytest

from fasol_api.identity.application.issue_enrolment_code import IssueEnrolmentCode
from fasol_api.identity.domain.tokens import sha256_hex
from fasol_api.shared.domain.ids import OrganizationId


async def test_a_code_is_stored_only_as_its_hash(world, clock):
    org = OrganizationId(uuid4())

    issued = await IssueEnrolmentCode(uow_factory=world, clock=clock)(
        org, valid_for=timedelta(days=30), max_uses=50
    )

    assert world.codes_added == [(org, sha256_hex(issued.code), clock.now + timedelta(days=30), 50)]
    assert issued.expires_at == clock.now + timedelta(days=30)


async def test_a_code_needs_at_least_one_use(world, clock):
    with pytest.raises(ValueError, match="max_uses"):
        await IssueEnrolmentCode(uow_factory=world, clock=clock)(OrganizationId(uuid4()), max_uses=0)
```

`backend/tests/identity/application/test_enrol_device.py`:

```python
from uuid import uuid4

import pytest

from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolCommand, EnrolRejected
from fasol_api.identity.domain.device import TokenPair
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

ORG = OrganizationId(uuid4())
P256_KEY = b"P256:device-key"


@pytest.fixture
def command() -> EnrolCommand:
    return EnrolCommand(
        device_id=DeviceId(uuid4()),
        organization_id=ORG,
        public_key_der=P256_KEY,
        enrolment_code="abcd-efgh-23",
        integrity_token="local-dev",
    )


async def test_a_valid_code_enrols_the_device_and_issues_working_tokens(world, codes, clock, command, make_enrol):
    codes.add("ABCDEFGH23", ORG)

    pair = await make_enrol()(command)

    assert isinstance(pair, TokenPair)
    assert world.devices[command.device_id].public_key_der == P256_KEY
    ctx = await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token)
    assert (ctx.device_id, ctx.organization_id) == (command.device_id, ORG)


@pytest.mark.parametrize(
    ("setup", "reason"),
    [
        ("integrity", "integrity_failed"),
        ("bad_key", "invalid_public_key"),
        ("no_code", "invalid_code"),
        ("other_org", "organization_mismatch"),
    ],
)
async def test_rejections_enrol_nothing(world, codes, command, make_enrol, setup, reason):
    if setup == "bad_key":
        command = EnrolCommand(**{**command.__dict__, "public_key_der": b"RSA:key"})
    if setup != "no_code":
        codes.add("ABCDEFGH23", OrganizationId(uuid4()) if setup == "other_org" else ORG)

    result = await make_enrol(integrity_ok=setup != "integrity")(command)

    assert result == EnrolRejected(reason)
    assert world.devices == {}
    assert world.tokens == {}


async def test_integrity_is_checked_before_a_code_use_is_spent(world, codes, clock, command, make_enrol):
    codes.add("ABCDEFGH23", ORG, uses=1)

    await make_enrol(integrity_ok=False)(command)

    assert isinstance(await make_enrol()(command), TokenPair)


async def test_the_same_device_and_key_may_enrol_again(world, codes, clock, command, make_enrol):
    codes.add("ABCDEFGH23", ORG, uses=2)
    await make_enrol()(command)

    assert isinstance(await make_enrol()(command), TokenPair)


async def test_a_device_id_enrolled_with_another_key_is_refused(world, codes, clock, command, make_enrol):
    codes.add("ABCDEFGH23", ORG, uses=2)
    await make_enrol()(command)
    other_key = EnrolCommand(**{**command.__dict__, "public_key_der": b"P256:other"})

    assert await make_enrol()(other_key) == EnrolRejected("device_taken")
```

`backend/tests/identity/application/test_refresh_tokens.py`:

```python
from datetime import timedelta
from uuid import uuid4

import pytest

from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolCommand
from fasol_api.identity.application.refresh_tokens import RefreshRejected, RefreshTokens
from fasol_api.identity.domain.device import TokenPair
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

ORG = OrganizationId(uuid4())
P256_KEY = b"P256:device-key"


@pytest.fixture
async def enrolled(codes, make_enrol) -> TokenPair:
    codes.add("ABCDEFGH23", ORG)
    return await make_enrol()(
        EnrolCommand(DeviceId(uuid4()), ORG, P256_KEY, "ABCDEFGH23", "local-dev")
    )


@pytest.fixture
def refresh(world, clock, signatures) -> RefreshTokens:
    return RefreshTokens(lookup=world, uow_factory=world, signatures=signatures, clock=clock)


async def test_a_signed_refresh_rotates_both_tokens(world, clock, enrolled, refresh, sign):
    pair = await refresh(enrolled.refresh_token, sign(enrolled.refresh_token))

    assert isinstance(pair, TokenPair)
    assert pair.refresh_token != enrolled.refresh_token
    assert await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token) is not None


async def test_a_bad_signature_is_refused_and_spends_nothing(enrolled, refresh, sign):
    assert await refresh(enrolled.refresh_token, b"forged") == RefreshRejected("bad_signature")
    assert isinstance(await refresh(enrolled.refresh_token, sign(enrolled.refresh_token)), TokenPair)


async def test_reusing_a_refresh_token_revokes_its_whole_family(world, clock, enrolled, refresh, sign):
    rotated = await refresh(enrolled.refresh_token, sign(enrolled.refresh_token))

    replay = await refresh(enrolled.refresh_token, sign(enrolled.refresh_token))

    assert replay == RefreshRejected("reused")
    assert await AuthenticateDevice(lookup=world, clock=clock)(rotated.access_token) is None
    assert await refresh(rotated.refresh_token, sign(rotated.refresh_token)) == RefreshRejected(
        "revoked"
    )


async def test_an_expired_refresh_token_is_refused(clock, enrolled, refresh, sign):
    clock.advance(timedelta(days=91))
    assert await refresh(enrolled.refresh_token, sign(enrolled.refresh_token)) == RefreshRejected(
        "expired"
    )


async def test_an_unknown_or_access_token_is_refused(enrolled, refresh, sign):
    assert await refresh("nope", sign("nope")) == RefreshRejected("unknown")
    assert await refresh(enrolled.access_token, sign(enrolled.access_token)) == RefreshRejected(
        "unknown"
    )
```

`backend/tests/identity/application/test_authenticate_device.py`:

```python
from dataclasses import replace
from datetime import timedelta
from uuid import uuid4

from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolCommand
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

P256_KEY = b"P256:device-key"


async def enrolled(codes, make_enrol):
    org = OrganizationId(uuid4())
    codes.add("ABCDEFGH23", org)
    command = EnrolCommand(DeviceId(uuid4()), org, P256_KEY, "ABCDEFGH23", "local-dev")
    return command.device_id, await make_enrol()(command)


async def test_a_live_access_token_authenticates(world, codes, clock, make_enrol):
    device_id, pair = await enrolled(codes, make_enrol)
    ctx = await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token)
    assert ctx.device_id == device_id


async def test_an_access_token_expires_after_an_hour(world, codes, clock, make_enrol):
    _, pair = await enrolled(codes, make_enrol)
    clock.advance(timedelta(hours=1))
    assert await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token) is None


async def test_a_refresh_token_is_not_an_access_token(world, codes, clock, make_enrol):
    _, pair = await enrolled(codes, make_enrol)
    assert await AuthenticateDevice(lookup=world, clock=clock)(pair.refresh_token) is None


async def test_a_revoked_device_is_refused(world, codes, clock, make_enrol):
    device_id, pair = await enrolled(codes, make_enrol)
    world.devices[device_id] = replace(world.devices[device_id], revoked=True)
    assert await AuthenticateDevice(lookup=world, clock=clock)(pair.access_token) is None
```

- [ ] **Step 6: Run them to make sure they fail**

Run: `cd backend && uv run pytest tests/identity/application -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.identity.application'`.

- [ ] **Step 7: Write the ports** — `backend/src/fasol_api/identity/application/ports.py` (and an empty `__init__.py`)

```python
from collections.abc import Callable, Sequence
from dataclasses import dataclass
from datetime import datetime
from typing import Protocol, Self
from uuid import UUID

from fasol_api.identity.domain.device import Device, IssuedToken
from fasol_api.identity.domain.tokens import TokenKind
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

Clock = Callable[[], datetime]


@dataclass(frozen=True)
class ResolvedToken:
    device_id: DeviceId
    organization_id: OrganizationId
    family_id: UUID
    expires_at: datetime
    used: bool
    revoked: bool
    device_revoked: bool


class EnrolmentRedemption(Protocol):
    """Before authentication, so not organisation-scoped: spends one use of a live code."""

    async def redeem(self, code_sha256: str) -> OrganizationId | None: ...


class TokenLookup(Protocol):
    """Before authentication, so not organisation-scoped."""

    async def resolve(self, token_sha256: str, kind: TokenKind) -> ResolvedToken | None: ...


class DeviceRepository(Protocol):
    async def get(self, device_id: DeviceId) -> Device | None: ...

    async def add(self, device: Device) -> None: ...


class TokenRepository(Protocol):
    async def add(self, tokens: Sequence[IssuedToken]) -> None: ...

    async def mark_used(self, token_sha256: str) -> bool:
        """False when the token was already used: a concurrent refresh got there first."""
        ...

    async def revoke_family(self, family_id: UUID) -> None: ...


class EnrolmentCodeRepository(Protocol):
    async def add(self, code_sha256: str, expires_at: datetime, max_uses: int) -> None: ...


class IdentityUnitOfWork(Protocol):
    """One transaction for one organisation."""

    devices: DeviceRepository
    tokens: TokenRepository
    enrolment_codes: EnrolmentCodeRepository

    async def __aenter__(self) -> Self: ...

    async def __aexit__(self, exc_type, exc, tb) -> None: ...


IdentityUnitOfWorkFactory = Callable[[OrganizationId], IdentityUnitOfWork]


class IntegrityVerifier(Protocol):
    """Play Integrity (plan §6.1). Fails closed until A7/A13 configure it."""

    async def verify(self, integrity_token: str, device_id: DeviceId) -> bool: ...


class SignatureVerifier(Protocol):
    """ECDSA P-256 / SHA-256 over DER, as Android Keystore signs (decision P1a-2)."""

    def is_p256_public_key(self, der: bytes) -> bool: ...

    def verify(self, public_key_der: bytes, message: bytes, signature_der: bytes) -> bool: ...
```

- [ ] **Step 8: Write the use cases**

`backend/src/fasol_api/identity/application/issue_enrolment_code.py`:

```python
from dataclasses import dataclass
from datetime import datetime, timedelta

from fasol_api.identity.application.ports import Clock, IdentityUnitOfWorkFactory
from fasol_api.identity.domain.tokens import new_enrolment_code, sha256_hex, utcnow
from fasol_api.shared.domain.ids import OrganizationId


@dataclass(frozen=True)
class IssuedCode:
    code: str
    expires_at: datetime
    max_uses: int


class IssueEnrolmentCode:
    """A code a field worker shows as a QR at the onboarding visit (plan §6.1)."""

    def __init__(self, *, uow_factory: IdentityUnitOfWorkFactory, clock: Clock = utcnow) -> None:
        self._uow_factory = uow_factory
        self._clock = clock

    async def __call__(
        self,
        organization_id: OrganizationId,
        *,
        valid_for: timedelta = timedelta(days=30),
        max_uses: int = 50,
    ) -> IssuedCode:
        if max_uses < 1:
            raise ValueError("max_uses must be at least 1")
        code = new_enrolment_code()
        expires_at = self._clock() + valid_for
        async with self._uow_factory(organization_id) as uow:
            await uow.enrolment_codes.add(sha256_hex(code), expires_at, max_uses)
        return IssuedCode(code=code, expires_at=expires_at, max_uses=max_uses)
```

`backend/src/fasol_api/identity/application/enrol_device.py`:

```python
from dataclasses import dataclass
from datetime import timedelta
from typing import Literal
from uuid import uuid4

from fasol_api.identity.application.ports import (
    Clock,
    EnrolmentRedemption,
    IdentityUnitOfWorkFactory,
    IntegrityVerifier,
    SignatureVerifier,
)
from fasol_api.identity.domain.device import Device, TokenPair, issue_pair
from fasol_api.identity.domain.tokens import (
    ACCESS_TTL,
    REFRESH_TTL,
    normalise_code,
    sha256_hex,
    utcnow,
)
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

EnrolRejection = Literal[
    "integrity_failed", "invalid_public_key", "invalid_code", "organization_mismatch", "device_taken"
]


@dataclass(frozen=True)
class EnrolCommand:
    device_id: DeviceId
    organization_id: OrganizationId  # the app's build-time organisation (decision P1a-1)
    public_key_der: bytes
    enrolment_code: str
    integrity_token: str


@dataclass(frozen=True)
class EnrolRejected:
    reason: EnrolRejection


class EnrolDevice:
    def __init__(
        self,
        *,
        codes: EnrolmentRedemption,
        uow_factory: IdentityUnitOfWorkFactory,
        integrity: IntegrityVerifier,
        signatures: SignatureVerifier,
        clock: Clock = utcnow,
        access_ttl: timedelta = ACCESS_TTL,
        refresh_ttl: timedelta = REFRESH_TTL,
    ) -> None:
        self._codes = codes
        self._uow_factory = uow_factory
        self._integrity = integrity
        self._signatures = signatures
        self._clock = clock
        self._ttls = (access_ttl, refresh_ttl)

    async def __call__(self, command: EnrolCommand) -> TokenPair | EnrolRejected:
        # Cheap checks first, so a bad request never spends a use of the code.
        if not await self._integrity.verify(command.integrity_token, command.device_id):
            return EnrolRejected("integrity_failed")
        if not self._signatures.is_p256_public_key(command.public_key_der):
            return EnrolRejected("invalid_public_key")
        organization_id = await self._codes.redeem(sha256_hex(normalise_code(command.enrolment_code)))
        if organization_id is None:
            return EnrolRejected("invalid_code")
        if organization_id != command.organization_id:
            return EnrolRejected("organization_mismatch")

        async with self._uow_factory(organization_id) as uow:
            device = await uow.devices.get(command.device_id)
            if device is not None and (
                device.revoked or device.public_key_der != command.public_key_der
            ):
                return EnrolRejected("device_taken")
            if device is None:
                device = Device(command.device_id, organization_id, command.public_key_der)
                await uow.devices.add(device)
            pair, rows = issue_pair(device, uuid4(), self._clock(), *self._ttls)
            await uow.tokens.add(rows)
        return pair
```

`backend/src/fasol_api/identity/application/refresh_tokens.py`:

```python
from dataclasses import dataclass
from datetime import timedelta
from typing import Literal

from fasol_api.identity.application.ports import (
    Clock,
    IdentityUnitOfWorkFactory,
    SignatureVerifier,
    TokenLookup,
)
from fasol_api.identity.domain.device import TokenPair, issue_pair
from fasol_api.identity.domain.tokens import ACCESS_TTL, REFRESH_TTL, sha256_hex, utcnow


@dataclass(frozen=True)
class RefreshRejected:
    reason: Literal["unknown", "revoked", "expired", "bad_signature", "reused"]


class RefreshTokens:
    """Single-use refresh tokens, signed with the device key (decision P1a-3)."""

    def __init__(
        self,
        *,
        lookup: TokenLookup,
        uow_factory: IdentityUnitOfWorkFactory,
        signatures: SignatureVerifier,
        clock: Clock = utcnow,
        access_ttl: timedelta = ACCESS_TTL,
        refresh_ttl: timedelta = REFRESH_TTL,
    ) -> None:
        self._lookup = lookup
        self._uow_factory = uow_factory
        self._signatures = signatures
        self._clock = clock
        self._ttls = (access_ttl, refresh_ttl)

    async def __call__(self, refresh_token: str, signature_der: bytes) -> TokenPair | RefreshRejected:
        now = self._clock()
        token_sha256 = sha256_hex(refresh_token)
        resolved = await self._lookup.resolve(token_sha256, "refresh")
        if resolved is None:
            return RefreshRejected("unknown")
        if resolved.revoked or resolved.device_revoked:
            return RefreshRejected("revoked")
        if resolved.expires_at <= now:
            return RefreshRejected("expired")

        async with self._uow_factory(resolved.organization_id) as uow:
            device = await uow.devices.get(resolved.device_id)
            # Signature before reuse: without the key, nobody can revoke a family.
            if device is None or not self._signatures.verify(
                device.public_key_der, refresh_token.encode(), signature_der
            ):
                return RefreshRejected("bad_signature")
            if resolved.used or not await uow.tokens.mark_used(token_sha256):
                await uow.tokens.revoke_family(resolved.family_id)
                return RefreshRejected("reused")
            pair, rows = issue_pair(device, resolved.family_id, now, *self._ttls)
            await uow.tokens.add(rows)
        return pair
```

`backend/src/fasol_api/identity/application/authenticate_device.py`:

```python
from fasol_api.identity.application.ports import Clock, TokenLookup
from fasol_api.identity.domain.tokens import sha256_hex, utcnow
from fasol_api.shared.domain.principal import DeviceContext


class AuthenticateDevice:
    def __init__(self, *, lookup: TokenLookup, clock: Clock = utcnow) -> None:
        self._lookup = lookup
        self._clock = clock

    async def __call__(self, access_token: str) -> DeviceContext | None:
        resolved = await self._lookup.resolve(sha256_hex(access_token), "access")
        if (
            resolved is None
            or resolved.revoked
            or resolved.device_revoked
            or resolved.expires_at <= self._clock()
        ):
            return None
        return DeviceContext(device_id=resolved.device_id, organization_id=resolved.organization_id)
```

- [ ] **Step 9: Run the identity tests and the layer contracts**

Run: `cd backend && uv run pytest tests/identity -q && uv run ruff format . && uv run ruff check . && uv run lint-imports`
Expected: 27 passed (5 domain, 19 application, and the 3 existing `device_context` tests); ruff clean; import-linter `Contracts: 3 kept, 0 broken`.

- [ ] **Step 10: Commit**

```bash
git add backend/src/fasol_api/identity/domain backend/src/fasol_api/identity/application \
  backend/tests/identity/domain backend/tests/identity/application
git commit -m "feat(backend): identity use cases for enrolment codes, device enrolment, token refresh and auth"
```

---

### Task 3: identity infrastructure — migration 0003, SQL adapters, ECDSA and integrity verifiers

**Files:**
- Create:
  - `backend/alembic/versions/0003_identity.py`
  - `backend/src/fasol_api/identity/infrastructure/{__init__,sql_identity,unit_of_work,signatures,integrity}.py`
- Modify: `backend/pyproject.toml` (`cryptography`)
- Test:
  - `backend/tests/identity/infrastructure/test_{sql_identity,unit_of_work,signatures,integrity}.py`
  - `backend/tests/test_migration.py` (identity tables force RLS)

**Interfaces:**
- Consumes: every port in `identity.application.ports` (Task 2); `org_session` (`shared.infrastructure.db`).
- Produces:
  - `SqlEnrolmentRedemption(factory)` → `EnrolmentRedemption`; `SqlTokenLookup(factory)` → `TokenLookup`
  - `SqlIdentityUnitOfWork(factory, organization_id)` → `IdentityUnitOfWork` (`devices`, `tokens`, `enrolment_codes`)
  - `EcdsaP256Signatures` → `SignatureVerifier`
  - `LocalIntegrityVerifier`, `RejectingIntegrityVerifier` → `IntegrityVerifier`; `LOCAL_INTEGRITY_TOKEN = "local-dev"`
  - Postgres: schema `identity` with `enrolment_codes`, `devices`, `tokens`; functions `identity.redeem_enrolment_code(char(64)) → uuid` and `identity.resolve_token(char(64), text) → TABLE(...)`, both `SECURITY DEFINER`.

- [ ] **Step 1: Add the dependency**

```bash
cd backend && uv add cryptography==50.0.1
```

- [ ] **Step 2: Write the failing verifier tests**

`backend/tests/identity/infrastructure/test_signatures.py`:

```python
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec

from fasol_api.identity.infrastructure.signatures import EcdsaP256Signatures


def _key(curve=None):
    private = ec.generate_private_key(curve or ec.SECP256R1())
    der = private.public_key().public_bytes(
        serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo
    )
    return private, der


def test_a_p256_signature_over_the_message_verifies():
    private, der = _key()
    signature = private.sign(b"refresh-token", ec.ECDSA(hashes.SHA256()))

    assert EcdsaP256Signatures().verify(der, b"refresh-token", signature)


def test_a_tampered_message_or_garbage_signature_fails():
    private, der = _key()
    signature = private.sign(b"refresh-token", ec.ECDSA(hashes.SHA256()))

    assert not EcdsaP256Signatures().verify(der, b"other-token", signature)
    assert not EcdsaP256Signatures().verify(der, b"refresh-token", b"\x30\x00")


def test_only_p256_public_keys_are_accepted():
    _, p256 = _key()
    _, p384 = _key(ec.SECP384R1())

    assert EcdsaP256Signatures().is_p256_public_key(p256)
    assert not EcdsaP256Signatures().is_p256_public_key(p384)
    assert not EcdsaP256Signatures().is_p256_public_key(b"junk")
```

`backend/tests/identity/infrastructure/test_integrity.py`:

```python
from uuid import uuid4

from fasol_api.identity.infrastructure.integrity import (
    LOCAL_INTEGRITY_TOKEN,
    LocalIntegrityVerifier,
    RejectingIntegrityVerifier,
)
from fasol_api.shared.domain.ids import DeviceId


async def test_local_accepts_only_the_fixed_local_token():
    device = DeviceId(uuid4())
    assert await LocalIntegrityVerifier().verify(LOCAL_INTEGRITY_TOKEN, device)
    assert not await LocalIntegrityVerifier().verify("anything-else", device)


async def test_the_rejecting_verifier_fails_closed():
    assert not await RejectingIntegrityVerifier().verify(LOCAL_INTEGRITY_TOKEN, DeviceId(uuid4()))
```

Run: `cd backend && uv run pytest tests/identity/infrastructure/test_signatures.py tests/identity/infrastructure/test_integrity.py -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.identity.infrastructure'`.

- [ ] **Step 3: Write the verifiers** (and an empty `identity/infrastructure/__init__.py`)

`backend/src/fasol_api/identity/infrastructure/signatures.py`:

```python
from cryptography.exceptions import InvalidSignature, UnsupportedAlgorithm
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec


class EcdsaP256Signatures:
    """SHA256withECDSA over P-256, DER-encoded, as Android Keystore signs (decision P1a-2)."""

    def is_p256_public_key(self, der: bytes) -> bool:
        return self._load(der) is not None

    def verify(self, public_key_der: bytes, message: bytes, signature_der: bytes) -> bool:
        key = self._load(public_key_der)
        if key is None:
            return False
        try:
            key.verify(signature_der, message, ec.ECDSA(hashes.SHA256()))
        except (InvalidSignature, ValueError):
            return False
        return True

    @staticmethod
    def _load(der: bytes) -> ec.EllipticCurvePublicKey | None:
        try:
            key = serialization.load_der_public_key(der)
        except (ValueError, UnsupportedAlgorithm):
            return None
        if isinstance(key, ec.EllipticCurvePublicKey) and isinstance(key.curve, ec.SECP256R1):
            return key
        return None
```

`backend/src/fasol_api/identity/infrastructure/integrity.py`:

```python
from fasol_api.shared.domain.ids import DeviceId

LOCAL_INTEGRITY_TOKEN = "local-dev"


class LocalIntegrityVerifier:
    """Wired only when FASOL_ENV=local (main.create_app)."""

    async def verify(self, integrity_token: str, device_id: DeviceId) -> bool:
        return integrity_token == LOCAL_INTEGRITY_TOKEN


class RejectingIntegrityVerifier:
    """Every other environment until Play Integrity is configured (A7, A13): fail closed."""

    async def verify(self, integrity_token: str, device_id: DeviceId) -> bool:
        return False
```

Run the two test files again. Expected: 5 passed.

- [ ] **Step 4: Write the migration** — `backend/alembic/versions/0003_identity.py`

```python
"""identity: enrolment codes, devices and hashed tokens, with forced row-level security

Revision ID: 0003
Revises: 0002

Two lookups happen before the organisation is known (redeeming an enrolment code,
resolving a token), so they are SECURITY DEFINER functions. Their owner must bypass RLS:
locally that is fasol_owner, the image superuser; staging and production provision a
BYPASSRLS owner role.
"""

from alembic import op

revision = "0003"
down_revision = "0002"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute("CREATE SCHEMA identity")
    op.execute(
        """
        CREATE TABLE identity.enrolment_codes (
            code_sha256     char(64) PRIMARY KEY,
            organization_id uuid NOT NULL,
            expires_at      timestamptz NOT NULL,
            max_uses        integer NOT NULL CHECK (max_uses >= 1),
            uses            integer NOT NULL DEFAULT 0,
            created_at      timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute(
        """
        CREATE TABLE identity.devices (
            device_id       uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            public_key      bytea NOT NULL,
            enrolled_at     timestamptz NOT NULL DEFAULT now(),
            revoked_at      timestamptz
        )
        """
    )
    op.execute(
        """
        CREATE TABLE identity.tokens (
            token_sha256    char(64) PRIMARY KEY,
            kind            text NOT NULL CHECK (kind IN ('access', 'refresh')),
            device_id       uuid NOT NULL REFERENCES identity.devices (device_id),
            organization_id uuid NOT NULL,
            family_id       uuid NOT NULL,
            expires_at      timestamptz NOT NULL,
            used_at         timestamptz,
            revoked_at      timestamptz,
            created_at      timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX tokens_family_idx ON identity.tokens (family_id)")
    for table in ("enrolment_codes", "devices", "tokens"):
        op.execute(f"ALTER TABLE identity.{table} ENABLE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE identity.{table} FORCE ROW LEVEL SECURITY")
        op.execute(
            f"CREATE POLICY org_isolation ON identity.{table} "
            f"USING ({_ORG}) WITH CHECK ({_ORG})"
        )

    op.execute(
        """
        CREATE FUNCTION identity.redeem_enrolment_code(p_code_sha256 char(64)) RETURNS uuid
        LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog, identity AS $$
            UPDATE identity.enrolment_codes SET uses = uses + 1
            WHERE code_sha256 = p_code_sha256 AND expires_at > now() AND uses < max_uses
            RETURNING organization_id
        $$
        """
    )
    op.execute(
        """
        CREATE FUNCTION identity.resolve_token(p_token_sha256 char(64), p_kind text)
        RETURNS TABLE (
            device_id uuid, organization_id uuid, family_id uuid, expires_at timestamptz,
            used boolean, revoked boolean, device_revoked boolean
        )
        LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, identity AS $$
            SELECT t.device_id, t.organization_id, t.family_id, t.expires_at,
                   t.used_at IS NOT NULL, t.revoked_at IS NOT NULL, d.revoked_at IS NOT NULL
            FROM identity.tokens t JOIN identity.devices d USING (device_id)
            WHERE t.token_sha256 = p_token_sha256 AND t.kind = p_kind
        $$
        """
    )
    for function in ("redeem_enrolment_code(char)", "resolve_token(char, text)"):
        op.execute(f"REVOKE ALL ON FUNCTION identity.{function} FROM PUBLIC")
        op.execute(f"GRANT EXECUTE ON FUNCTION identity.{function} TO fasol_app")

    op.execute("GRANT USAGE ON SCHEMA identity TO fasol_app")
    op.execute("GRANT INSERT ON identity.enrolment_codes TO fasol_app")
    op.execute("GRANT SELECT, INSERT ON identity.devices TO fasol_app")
    op.execute("GRANT SELECT, INSERT, UPDATE (used_at, revoked_at) ON identity.tokens TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA identity CASCADE")
```

- [ ] **Step 5: Write the failing migration and SQL tests**

Append to `backend/tests/test_migration.py`:

```python
@pytest.mark.parametrize("table", ["enrolment_codes", "devices", "tokens"])
async def test_identity_tables_force_row_level_security(owner_engine, table):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = to_regclass(:name)"
                ),
                {"name": f"identity.{table}"},
            )
        ).one()
    assert tuple(row) == (True, True)
```

`backend/tests/identity/infrastructure/test_sql_identity.py`:

```python
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.identity.domain.device import Device, IssuedToken
from fasol_api.identity.domain.tokens import sha256_hex
from fasol_api.identity.infrastructure.sql_identity import SqlEnrolmentRedemption, SqlTokenLookup
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

pytestmark = pytest.mark.integration

LATER = datetime.now(UTC) + timedelta(days=1)


async def add_code(factory, org, code, *, expires_at=LATER, max_uses=1):
    async with SqlIdentityUnitOfWork(factory, org) as uow:
        await uow.enrolment_codes.add(sha256_hex(code), expires_at, max_uses)


async def add_device(factory, org) -> Device:
    device = Device(DeviceId(uuid4()), org, b"der-public-key")
    async with SqlIdentityUnitOfWork(factory, org) as uow:
        await uow.devices.add(device)
    return device


def token(device, kind="access", family=None, expires_at=LATER) -> IssuedToken:
    return IssuedToken(
        sha256_hex(uuid4().hex), kind, device.device_id, device.organization_id,
        family or uuid4(), expires_at,
    )  # fmt: skip


async def test_a_code_redeems_to_its_organisation_until_its_uses_run_out(session_factory):
    org = OrganizationId(uuid4())
    await add_code(session_factory, org, "CODE-A", max_uses=2)
    redeem = SqlEnrolmentRedemption(session_factory).redeem

    assert [await redeem(sha256_hex("CODE-A")) for _ in range(3)] == [org, org, None]


async def test_expired_and_unknown_codes_redeem_to_nothing(session_factory):
    org = OrganizationId(uuid4())
    await add_code(session_factory, org, "CODE-B", expires_at=datetime.now(UTC) - timedelta(seconds=1))
    redeem = SqlEnrolmentRedemption(session_factory).redeem

    assert await redeem(sha256_hex("CODE-B")) is None
    assert await redeem(sha256_hex("NO-SUCH-CODE")) is None


async def test_a_device_is_visible_only_inside_its_organisation(session_factory):
    org = OrganizationId(uuid4())
    device = await add_device(session_factory, org)

    async with SqlIdentityUnitOfWork(session_factory, org) as uow:
        assert await uow.devices.get(device.device_id) == device
    async with SqlIdentityUnitOfWork(session_factory, OrganizationId(uuid4())) as uow:
        assert await uow.devices.get(device.device_id) is None


async def test_tokens_resolve_by_hash_and_kind_before_authentication(session_factory):
    device = await add_device(session_factory, OrganizationId(uuid4()))
    access = token(device)
    async with SqlIdentityUnitOfWork(session_factory, device.organization_id) as uow:
        await uow.tokens.add([access])
    lookup = SqlTokenLookup(session_factory)

    resolved = await lookup.resolve(access.token_sha256, "access")

    assert (resolved.device_id, resolved.organization_id, resolved.family_id) == (
        device.device_id, device.organization_id, access.family_id,
    )  # fmt: skip
    assert (resolved.used, resolved.revoked, resolved.device_revoked) == (False, False, False)
    assert await lookup.resolve(access.token_sha256, "refresh") is None


async def test_a_token_is_marked_used_once_and_a_family_revokes_together(session_factory):
    device = await add_device(session_factory, OrganizationId(uuid4()))
    family = uuid4()
    refresh, access = token(device, "refresh", family), token(device, "access", family)
    async with SqlIdentityUnitOfWork(session_factory, device.organization_id) as uow:
        await uow.tokens.add([refresh, access])
        assert await uow.tokens.mark_used(refresh.token_sha256) is True
        assert await uow.tokens.mark_used(refresh.token_sha256) is False
        await uow.tokens.revoke_family(family)
    lookup = SqlTokenLookup(session_factory)

    assert (await lookup.resolve(access.token_sha256, "access")).revoked is True
    assert (await lookup.resolve(refresh.token_sha256, "refresh")).used is True


async def test_the_app_role_sees_no_identity_rows_without_an_organisation(session_factory):
    await add_device(session_factory, OrganizationId(uuid4()))
    async with session_factory() as session:
        count = (await session.execute(text("SELECT count(*) FROM identity.devices"))).scalar_one()
    assert count == 0
```

`backend/tests/identity/infrastructure/test_unit_of_work.py`:

```python
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec

from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolCommand, EnrolDevice
from fasol_api.identity.application.issue_enrolment_code import IssueEnrolmentCode
from fasol_api.identity.application.refresh_tokens import RefreshTokens
from fasol_api.identity.domain.device import TokenPair
from fasol_api.identity.infrastructure.integrity import LOCAL_INTEGRITY_TOKEN, LocalIntegrityVerifier
from fasol_api.identity.infrastructure.signatures import EcdsaP256Signatures
from fasol_api.identity.infrastructure.sql_identity import SqlEnrolmentRedemption, SqlTokenLookup
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

pytestmark = pytest.mark.integration


async def test_enrol_refresh_and_authenticate_against_postgres(session_factory):
    org = OrganizationId(uuid4())

    def uow(organization_id):
        return SqlIdentityUnitOfWork(session_factory, organization_id)

    issued = await IssueEnrolmentCode(uow_factory=uow)(org)
    private = ec.generate_private_key(ec.SECP256R1())
    public_der = private.public_key().public_bytes(
        serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo
    )
    device_id = DeviceId(uuid4())

    pair = await EnrolDevice(
        codes=SqlEnrolmentRedemption(session_factory),
        uow_factory=uow,
        integrity=LocalIntegrityVerifier(),
        signatures=EcdsaP256Signatures(),
    )(EnrolCommand(device_id, org, public_der, issued.code, LOCAL_INTEGRITY_TOKEN))
    assert isinstance(pair, TokenPair)

    signature = private.sign(pair.refresh_token.encode(), ec.ECDSA(hashes.SHA256()))
    rotated = await RefreshTokens(
        lookup=SqlTokenLookup(session_factory), uow_factory=uow, signatures=EcdsaP256Signatures()
    )(pair.refresh_token, signature)
    assert isinstance(rotated, TokenPair)

    ctx = await AuthenticateDevice(lookup=SqlTokenLookup(session_factory))(rotated.access_token)
    assert (ctx.device_id, ctx.organization_id) == (device_id, org)
```

- [ ] **Step 6: Run them to make sure they fail**

Run: `make up && make migrate && cd backend && uv run pytest tests/test_migration.py tests/identity/infrastructure -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.identity.infrastructure.sql_identity'`, and the migration test fails until `alembic upgrade head` picks up 0003 (run `make migrate` again after Step 4 if it ran before the file existed).

- [ ] **Step 7: Write the SQL adapters**

`backend/src/fasol_api/identity/infrastructure/sql_identity.py`:

```python
from collections.abc import Sequence
from dataclasses import asdict
from datetime import datetime
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.identity.application.ports import ResolvedToken
from fasol_api.identity.domain.device import Device, IssuedToken
from fasol_api.identity.domain.tokens import TokenKind
from fasol_api.shared.domain.ids import DeviceId, OrganizationId


class SqlEnrolmentRedemption:
    def __init__(self, factory: async_sessionmaker[AsyncSession]) -> None:
        self._factory = factory

    async def redeem(self, code_sha256: str) -> OrganizationId | None:
        async with self._factory() as session, session.begin():
            org = (
                await session.execute(
                    text("SELECT identity.redeem_enrolment_code(:code)"), {"code": code_sha256}
                )
            ).scalar_one()
        return None if org is None else OrganizationId(org)


class SqlTokenLookup:
    def __init__(self, factory: async_sessionmaker[AsyncSession]) -> None:
        self._factory = factory

    async def resolve(self, token_sha256: str, kind: TokenKind) -> ResolvedToken | None:
        async with self._factory() as session:
            row = (
                await session.execute(
                    text("SELECT * FROM identity.resolve_token(:token, :kind)"),
                    {"token": token_sha256, "kind": kind},
                )
            ).one_or_none()
        if row is None:
            return None
        return ResolvedToken(
            device_id=DeviceId(row.device_id),
            organization_id=OrganizationId(row.organization_id),
            family_id=row.family_id,
            expires_at=row.expires_at,
            used=row.used,
            revoked=row.revoked,
            device_revoked=row.device_revoked,
        )


class SqlDeviceRepository:
    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def get(self, device_id: DeviceId) -> Device | None:
        row = (
            await self._session.execute(
                text(
                    "SELECT device_id, organization_id, public_key, "
                    "revoked_at IS NOT NULL AS revoked "
                    "FROM identity.devices WHERE device_id = :id"
                ),
                {"id": device_id},
            )
        ).one_or_none()
        if row is None:
            return None
        return Device(
            DeviceId(row.device_id), OrganizationId(row.organization_id), bytes(row.public_key),
            row.revoked,
        )  # fmt: skip

    async def add(self, device: Device) -> None:
        await self._session.execute(
            text(
                "INSERT INTO identity.devices (device_id, organization_id, public_key) "
                "VALUES (:device_id, :organization_id, :public_key)"
            ),
            {
                "device_id": device.device_id,
                "organization_id": device.organization_id,
                "public_key": device.public_key_der,
            },
        )


class SqlTokenRepository:
    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def add(self, tokens: Sequence[IssuedToken]) -> None:
        await self._session.execute(
            text(
                "INSERT INTO identity.tokens "
                "(token_sha256, kind, device_id, organization_id, family_id, expires_at) "
                "VALUES (:token_sha256, :kind, :device_id, :organization_id, :family_id, "
                ":expires_at)"
            ),
            [asdict(t) for t in tokens],
        )

    async def mark_used(self, token_sha256: str) -> bool:
        row = (
            await self._session.execute(
                text(
                    "UPDATE identity.tokens SET used_at = now() "
                    "WHERE token_sha256 = :token AND used_at IS NULL RETURNING 1"
                ),
                {"token": token_sha256},
            )
        ).scalar_one_or_none()
        return row is not None

    async def revoke_family(self, family_id: UUID) -> None:
        await self._session.execute(
            text(
                "UPDATE identity.tokens SET revoked_at = now() "
                "WHERE family_id = :family AND revoked_at IS NULL"
            ),
            {"family": family_id},
        )


class SqlEnrolmentCodeRepository:
    def __init__(self, session: AsyncSession, organization_id: OrganizationId) -> None:
        self._session = session
        self._organization_id = organization_id

    async def add(self, code_sha256: str, expires_at: datetime, max_uses: int) -> None:
        await self._session.execute(
            text(
                "INSERT INTO identity.enrolment_codes "
                "(code_sha256, organization_id, expires_at, max_uses) "
                "VALUES (:code, :org, :expires_at, :max_uses)"
            ),
            {
                "code": code_sha256,
                "org": self._organization_id,
                "expires_at": expires_at,
                "max_uses": max_uses,
            },
        )
```

`backend/src/fasol_api/identity/infrastructure/unit_of_work.py`:

```python
from contextlib import AsyncExitStack
from typing import Self

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.identity.infrastructure.sql_identity import (
    SqlDeviceRepository,
    SqlEnrolmentCodeRepository,
    SqlTokenRepository,
)
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session


class SqlIdentityUnitOfWork:
    """One organisation-scoped transaction over the identity tables."""

    def __init__(
        self, factory: async_sessionmaker[AsyncSession], organization_id: OrganizationId
    ) -> None:
        self._factory = factory
        self._organization_id = organization_id
        self._stack = AsyncExitStack()

    async def __aenter__(self) -> Self:
        session = await self._stack.enter_async_context(
            org_session(self._factory, self._organization_id)
        )
        self.devices = SqlDeviceRepository(session)
        self.tokens = SqlTokenRepository(session)
        self.enrolment_codes = SqlEnrolmentCodeRepository(session, self._organization_id)
        return self

    async def __aexit__(self, exc_type, exc, tb) -> None:
        # Commits on a clean exit and rolls back on an exception, which then propagates.
        await self._stack.__aexit__(exc_type, exc, tb)
```

- [ ] **Step 8: Run the identity suite, ruff and the layer contracts**

Run: `cd backend && uv run pytest tests/test_migration.py tests/identity -q && uv run ruff format . && uv run ruff check . && uv run lint-imports`
Expected: all pass (identity: 27 from Task 2, plus 5 verifier, 6 SQL and 1 end-to-end); `Contracts: 3 kept, 0 broken`.

Then prove the migration is reversible: `uv run alembic downgrade -1 && uv run alembic upgrade head`. Expected: no errors.

- [ ] **Step 9: Commit**

```bash
git add backend/pyproject.toml backend/uv.lock backend/alembic/versions/0003_identity.py \
  backend/src/fasol_api/identity/infrastructure backend/tests/identity/infrastructure \
  backend/tests/test_migration.py
git commit -m "feat(backend): identity tables with forced RLS, SQL adapters and ECDSA device-key verification"
```

---

### Task 4: identity API — enrolment and refresh endpoints, bearer auth, contracts, enrolment-code CLI

**Files:**
- Create:
  - `contracts/identity/v1/{enrol-request,refresh-request,token-response}.schema.json`
  - `contracts/fixtures/v1/token-response/valid/issued.json`, `contracts/fixtures/v1/token-response/invalid/missing_refresh_token.json`
  - `backend/src/fasol_api/identity/api/{schemas,device_router}.py`
  - `backend/src/fasol_api/admin_cli.py`
- Modify:
  - `backend/src/fasol_api/identity/api/device_context.py` (bearer tokens)
  - `backend/src/fasol_api/main.py` (wire identity)
  - `backend/pyproject.toml` (`fasol-enrolment-code` script; `admin_cli` in the shared-forbidden contract)
  - `backend/tests/contracts/test_fixtures.py`, `contracts/openapi.json` (regenerated), `Makefile`
- Test:
  - `backend/tests/identity/api/{conftest,test_schemas,test_device_router,test_enrol_outside_local}.py`
  - `backend/tests/identity/api/test_device_context.py` (rewritten)
  - `backend/tests/test_admin_cli.py`

**Interfaces:**
- Consumes: `EnrolDevice`, `RefreshTokens`, `AuthenticateDevice`, `IssueEnrolmentCode` (Task 2); every `Sql*` adapter and verifier (Task 3).
- Produces:
  - `POST /v1/devices/enrol` — body `enrol-request` → 200 `token-response`; 403 with `detail` = an `EnrolRejection` reason.
  - `POST /v1/auth/refresh` — body `refresh-request` → 200 `token-response`; 401 with `detail` = a `RefreshRejected` reason.
  - `device_context` accepts `Authorization: Bearer <access token>` in every environment; the `X-Dev-*` headers still work in `local` only.
  - `app.state.enrol_device`, `app.state.refresh_tokens`, `app.state.authenticate_device` (a callable `str -> Awaitable[DeviceContext | None]`).
  - CLI: `uv run fasol-enrolment-code --organization-id <uuid> [--days 30] [--max-uses 50]` prints one code on stdout; `make enrolment-code ORG=<uuid>`.

- [ ] **Step 1: Write the contract schemas and fixtures**

`contracts/identity/v1/enrol-request.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:identity:v1:enrol-request",
  "title": "POST /v1/devices/enrol request, v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["device_id", "organization_id", "public_key", "enrolment_code", "integrity_token"],
  "properties": {
    "device_id": { "type": "string", "format": "uuid" },
    "organization_id": {
      "type": "string", "format": "uuid",
      "description": "The app's build-time organisation; must match the enrolment code's."
    },
    "public_key": {
      "type": "string", "contentEncoding": "base64", "minLength": 1,
      "description": "ECDSA P-256 SubjectPublicKeyInfo, DER, base64."
    },
    "enrolment_code": { "type": "string", "minLength": 4, "maxLength": 32 },
    "integrity_token": { "type": "string", "minLength": 1, "maxLength": 8192 }
  }
}
```

`contracts/identity/v1/refresh-request.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:identity:v1:refresh-request",
  "title": "POST /v1/auth/refresh request, v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["refresh_token", "signature"],
  "properties": {
    "refresh_token": { "type": "string", "minLength": 20, "maxLength": 200 },
    "signature": {
      "type": "string", "contentEncoding": "base64", "minLength": 1,
      "description": "SHA256withECDSA over the UTF-8 refresh token by the device key, DER, base64."
    }
  }
}
```

`contracts/identity/v1/token-response.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:identity:v1:token-response",
  "title": "POST /v1/devices/enrol and POST /v1/auth/refresh response, v1",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "organization_id", "access_token", "access_expires_at", "refresh_token", "refresh_expires_at"
  ],
  "properties": {
    "organization_id": { "type": "string", "format": "uuid" },
    "access_token": { "type": "string", "minLength": 43 },
    "access_expires_at": { "type": "string", "format": "date-time" },
    "refresh_token": { "type": "string", "minLength": 43 },
    "refresh_expires_at": { "type": "string", "format": "date-time" }
  }
}
```

`contracts/fixtures/v1/token-response/valid/issued.json`:

```json
{
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "access_token": "fixture-access-0000000000000000000000000000000",
  "access_expires_at": "2026-09-28T09:00:00.000Z",
  "refresh_token": "fixture-refresh-000000000000000000000000000000",
  "refresh_expires_at": "2026-12-27T08:00:00.000Z"
}
```

`contracts/fixtures/v1/token-response/invalid/missing_refresh_token.json`:

```json
{
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "access_token": "fixture-access-0000000000000000000000000000000",
  "access_expires_at": "2026-09-28T09:00:00.000Z",
  "refresh_expires_at": "2026-12-27T08:00:00.000Z"
}
```

In `backend/tests/contracts/test_fixtures.py`, add `"token-response": CONTRACTS / "identity/v1/token-response.schema.json",` to `SCHEMAS`, and add:

```python
@pytest.mark.parametrize("name", ["enrol-request", "refresh-request"])
def test_identity_request_schemas_are_well_formed(name):
    _validator(CONTRACTS / f"identity/v1/{name}.schema.json")
```

Run: `cd backend && uv run pytest tests/contracts -q`
Expected: all pass, including the 2 new token-response fixtures.

- [ ] **Step 2: Write the failing API tests**

`backend/tests/identity/api/conftest.py`:

```python
import asyncio
import base64
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.identity.application.issue_enrolment_code import IssueEnrolmentCode
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.settings import Settings


class DeviceKey:
    def __init__(self) -> None:
        self._private = ec.generate_private_key(ec.SECP256R1())
        self.device_id = uuid4()
        self.public_b64 = base64.b64encode(
            self._private.public_key().public_bytes(
                serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo
            )
        ).decode()

    def sign_b64(self, message: str) -> str:
        return base64.b64encode(
            self._private.sign(message.encode(), ec.ECDSA(hashes.SHA256()))
        ).decode()


@pytest.fixture
def device_key() -> DeviceKey:
    return DeviceKey()


@pytest.fixture
def issue_code():
    """Sync, because TestClient tests are sync: its own engine on its own loop."""

    def issue(organization_id, max_uses: int = 5) -> str:
        async def run() -> str:
            engine = create_async_engine(Settings(_env_file=None).database_url)
            try:
                factory = async_sessionmaker(engine, expire_on_commit=False)
                issued = await IssueEnrolmentCode(
                    uow_factory=lambda org: SqlIdentityUnitOfWork(factory, org)
                )(OrganizationId(organization_id), max_uses=max_uses)
                return issued.code
            finally:
                await engine.dispose()

        return asyncio.run(run())

    return issue
```

`backend/tests/identity/api/test_schemas.py`:

```python
import base64
from uuid import uuid4

import pytest
from pydantic import ValidationError

from fasol_api.identity.api.schemas import EnrolRequest, RefreshRequest


def test_the_public_key_arrives_as_base64_and_parses_to_bytes():
    body = EnrolRequest.model_validate(
        {
            "device_id": str(uuid4()),
            "organization_id": str(uuid4()),
            "public_key": base64.b64encode(b"der").decode(),
            "enrolment_code": "ABCDEFGH23",
            "integrity_token": "local-dev",
        }
    )
    assert body.public_key == b"der"


def test_unknown_fields_are_rejected():
    with pytest.raises(ValidationError):
        RefreshRequest.model_validate(
            {"refresh_token": "x" * 43, "signature": "AA==", "device_id": str(uuid4())}
        )
```

`backend/tests/identity/api/test_device_router.py`:

```python
import json
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient
from jsonschema import Draft202012Validator

from fasol_api.main import create_app

pytestmark = pytest.mark.integration

CONTRACTS = Path(__file__).resolve().parents[4] / "contracts"
TOKENS = Draft202012Validator(
    json.loads((CONTRACTS / "identity/v1/token-response.schema.json").read_text())
)
EVENT = json.loads((CONTRACTS / "fixtures/v1/events/valid/case_opened.json").read_text())


def enrol(client, key, org, code):
    return client.post(
        "/v1/devices/enrol",
        json={
            "device_id": str(key.device_id),
            "organization_id": str(org),
            "public_key": key.public_b64,
            "enrolment_code": code,
            "integrity_token": "local-dev",
        },
    )


def test_an_enrolled_device_pushes_with_its_bearer_token(device_key, issue_code):
    org = uuid4()
    with TestClient(create_app()) as client:
        tokens = enrol(client, device_key, org, issue_code(org)).json()
        TOKENS.validate(tokens)
        # A fresh profile per run: from Task 5, a profile belongs to the first device that pushes it.
        event = EVENT | {
            "event_id": str(uuid4()),
            "profile_id": str(uuid4()),
            "device_id": str(device_key.device_id),
            "organization_id": str(org),
        }
        pushed = client.post(
            "/v1/sync/push",
            json={"device_id": str(device_key.device_id), "events": [event]},
            headers={"Authorization": f"Bearer {tokens['access_token']}"},
        )
    assert pushed.status_code == 200
    assert pushed.json()["accepted"][0]["duplicate"] is False


def test_a_signed_refresh_rotates_and_a_replay_is_refused(device_key, issue_code):
    org = uuid4()
    with TestClient(create_app()) as client:
        tokens = enrol(client, device_key, org, issue_code(org)).json()
        body = {
            "refresh_token": tokens["refresh_token"],
            "signature": device_key.sign_b64(tokens["refresh_token"]),
        }
        rotated = client.post("/v1/auth/refresh", json=body)
        replay = client.post("/v1/auth/refresh", json=body)
    assert rotated.status_code == 200
    TOKENS.validate(rotated.json())
    assert (replay.status_code, replay.json()["detail"]) == (401, "reused")


def test_a_wrong_code_or_organisation_is_refused(device_key, issue_code):
    org = uuid4()
    code = issue_code(org)
    with TestClient(create_app()) as client:
        wrong_code = enrol(client, device_key, org, "NOSUCHCODE")
        wrong_org = enrol(client, device_key, uuid4(), code)
    assert (wrong_code.status_code, wrong_code.json()["detail"]) == (403, "invalid_code")
    assert (wrong_org.status_code, wrong_org.json()["detail"]) == (403, "organization_mismatch")


def test_an_unknown_bearer_token_is_unauthorised():
    with TestClient(create_app()) as client:
        response = client.post(
            "/v1/sync/push",
            json={"device_id": str(uuid4()), "events": [EVENT]},
            headers={"Authorization": "Bearer not-a-token"},
        )
    assert response.status_code == 401
    assert response.headers["www-authenticate"] == "Bearer"
```

`backend/tests/identity/api/test_enrol_outside_local.py`:

```python
from uuid import uuid4

from fastapi.testclient import TestClient

from fasol_api.main import create_app
from fasol_api.shared.infrastructure.settings import Settings


def test_enrolment_fails_closed_until_play_integrity_is_configured():
    app = create_app(Settings(_env_file=None, env="staging"))
    with TestClient(app) as client:
        response = client.post(
            "/v1/devices/enrol",
            json={
                "device_id": str(uuid4()),
                "organization_id": str(uuid4()),
                "public_key": "AA==",
                "enrolment_code": "ABCDEFGH23",
                "integrity_token": "local-dev",
            },
        )
    assert (response.status_code, response.json()["detail"]) == (403, "integrity_failed")
```

Replace `backend/tests/identity/api/test_device_context.py` with:

```python
from typing import Annotated
from uuid import uuid4

from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

from fasol_api.identity.api.device_context import device_context
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.infrastructure.settings import Settings, get_settings

KNOWN = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))


async def authenticate(token: str) -> DeviceContext | None:
    return KNOWN if token == "good-token" else None


def _client(env: str) -> TestClient:
    app = FastAPI()
    app.state.authenticate_device = authenticate

    @app.get("/who")
    def who(ctx: Annotated[DeviceContext, Depends(device_context)]) -> dict[str, str]:
        return {"device": str(ctx.device_id), "org": str(ctx.organization_id)}

    app.dependency_overrides[get_settings] = lambda: Settings(_env_file=None, env=env)
    return TestClient(app)


def test_a_valid_bearer_token_authenticates_in_any_environment():
    for env in ("local", "staging"):
        response = _client(env).get("/who", headers={"Authorization": "Bearer good-token"})
        assert response.json() == {"device": str(KNOWN.device_id), "org": str(KNOWN.organization_id)}


def test_a_bad_bearer_token_or_scheme_is_unauthorised():
    for header in ("Bearer bad-token", "Basic good-token", "Bearer"):
        response = _client("local").get("/who", headers={"Authorization": header})
        assert response.status_code == 401
        assert response.headers["www-authenticate"] == "Bearer"


def test_local_environment_accepts_dev_headers():
    device, org = uuid4(), uuid4()
    headers = {"X-Dev-Device-Id": str(device), "X-Dev-Org-Id": str(org)}
    response = _client("local").get("/who", headers=headers)
    assert response.status_code == 200
    assert response.json() == {"device": str(device), "org": str(org)}


def test_missing_credentials_are_unauthorised():
    assert _client("local").get("/who").status_code == 401


def test_non_local_environment_refuses_dev_headers():
    headers = {"X-Dev-Device-Id": str(uuid4()), "X-Dev-Org-Id": str(uuid4())}
    assert _client("staging").get("/who", headers=headers).status_code == 401
```

`backend/tests/test_admin_cli.py`:

```python
import asyncio
from uuid import uuid4

import pytest
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.admin_cli import main
from fasol_api.identity.domain.tokens import CODE_ALPHABET, sha256_hex
from fasol_api.identity.infrastructure.sql_identity import SqlEnrolmentRedemption
from fasol_api.shared.infrastructure.settings import Settings

pytestmark = pytest.mark.integration


def test_the_cli_prints_one_code_that_redeems_to_its_organisation(capsys):
    org = uuid4()

    main(["--organization-id", str(org), "--max-uses", "1"])

    code = capsys.readouterr().out.strip()
    assert len(code) == 10 and set(code) <= set(CODE_ALPHABET)

    async def redeem():
        engine = create_async_engine(Settings(_env_file=None).database_url)
        try:
            factory = async_sessionmaker(engine, expire_on_commit=False)
            return await SqlEnrolmentRedemption(factory).redeem(sha256_hex(code))
        finally:
            await engine.dispose()

    assert asyncio.run(redeem()) == org
```

- [ ] **Step 3: Run them to make sure they fail**

Run: `cd backend && uv run pytest tests/identity/api tests/test_admin_cli.py -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.identity.api.schemas'` (and `fasol_api.admin_cli`).

- [ ] **Step 4: Write the schemas and router**

`backend/src/fasol_api/identity/api/schemas.py`:

```python
from datetime import UTC, datetime
from uuid import UUID

from pydantic import AwareDatetime, Base64Bytes, BaseModel, ConfigDict, Field, field_serializer


class EnrolRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    device_id: UUID
    organization_id: UUID
    public_key: Base64Bytes
    enrolment_code: str = Field(min_length=4, max_length=32)
    integrity_token: str = Field(min_length=1, max_length=8192)


class RefreshRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    refresh_token: str = Field(min_length=20, max_length=200)
    signature: Base64Bytes


class TokenResponse(BaseModel):
    organization_id: UUID
    access_token: str
    access_expires_at: AwareDatetime
    refresh_token: str
    refresh_expires_at: AwareDatetime

    # Contract timestamps: RFC 3339 UTC with milliseconds.
    @field_serializer("access_expires_at", "refresh_expires_at")
    def _millis(self, value: datetime) -> str:
        return value.astimezone(UTC).isoformat(timespec="milliseconds").replace("+00:00", "Z")
```

`backend/src/fasol_api/identity/api/device_router.py`:

```python
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Request, status

from fasol_api.identity.api.schemas import EnrolRequest, RefreshRequest, TokenResponse
from fasol_api.identity.application.enrol_device import EnrolCommand, EnrolDevice, EnrolRejected
from fasol_api.identity.application.refresh_tokens import RefreshRejected, RefreshTokens
from fasol_api.identity.domain.device import TokenPair
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

router = APIRouter(prefix="/v1", tags=["identity"])


# Wired in main.create_app, the composition root.
def get_enrol_device(request: Request) -> EnrolDevice:
    return request.app.state.enrol_device


def get_refresh_tokens(request: Request) -> RefreshTokens:
    return request.app.state.refresh_tokens


@router.post("/devices/enrol", response_model=TokenResponse)
async def enrol(
    body: EnrolRequest, use_case: Annotated[EnrolDevice, Depends(get_enrol_device)]
) -> TokenResponse:
    result = await use_case(
        EnrolCommand(
            device_id=DeviceId(body.device_id),
            organization_id=OrganizationId(body.organization_id),
            public_key_der=body.public_key,
            enrolment_code=body.enrolment_code,
            integrity_token=body.integrity_token,
        )
    )
    if isinstance(result, EnrolRejected):
        raise HTTPException(status.HTTP_403_FORBIDDEN, result.reason)
    return _tokens(result)


@router.post("/auth/refresh", response_model=TokenResponse)
async def refresh(
    body: RefreshRequest, use_case: Annotated[RefreshTokens, Depends(get_refresh_tokens)]
) -> TokenResponse:
    result = await use_case(body.refresh_token, body.signature)
    if isinstance(result, RefreshRejected):
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED, result.reason, headers={"WWW-Authenticate": "Bearer"}
        )
    return _tokens(result)


def _tokens(pair: TokenPair) -> TokenResponse:
    return TokenResponse(
        organization_id=pair.organization_id,
        access_token=pair.access_token,
        access_expires_at=pair.access_expires_at,
        refresh_token=pair.refresh_token,
        refresh_expires_at=pair.refresh_expires_at,
    )
```

- [ ] **Step 5: Accept bearer tokens** — replace `backend/src/fasol_api/identity/api/device_context.py`

```python
from typing import Annotated
from uuid import UUID

from fastapi import Depends, Header, HTTPException, Request, status

from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.infrastructure.settings import Settings, get_settings


def _unauthorised(detail: str) -> HTTPException:
    return HTTPException(
        status.HTTP_401_UNAUTHORIZED, detail, headers={"WWW-Authenticate": "Bearer"}
    )


async def device_context(
    request: Request,
    settings: Annotated[Settings, Depends(get_settings)],
    authorization: Annotated[str | None, Header()] = None,
    x_dev_device_id: Annotated[UUID | None, Header()] = None,
    x_dev_org_id: Annotated[UUID | None, Header()] = None,
) -> DeviceContext:
    if authorization is not None:
        scheme, _, token = authorization.partition(" ")
        ctx = None
        if scheme.lower() == "bearer" and token:
            ctx = await request.app.state.authenticate_device(token)
        if ctx is None:
            raise _unauthorised("invalid or expired access token")
        return ctx
    # Local-only stand-in, kept so local tools and the Phase 0 exit test run without enrolment.
    if settings.env == "local" and x_dev_device_id is not None and x_dev_org_id is not None:
        return DeviceContext(
            device_id=DeviceId(x_dev_device_id), organization_id=OrganizationId(x_dev_org_id)
        )
    raise _unauthorised("device enrolment required")
```

- [ ] **Step 6: Wire identity in the composition root** — replace `backend/src/fasol_api/main.py`

```python
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

import sentry_sdk
from fastapi import FastAPI
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.cases.api.sync_router import router as sync_router
from fasol_api.cases.application.ingest_events import IngestEvents
from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork
from fasol_api.identity.api.device_router import router as device_router
from fasol_api.identity.application.authenticate_device import AuthenticateDevice
from fasol_api.identity.application.enrol_device import EnrolDevice
from fasol_api.identity.application.refresh_tokens import RefreshTokens
from fasol_api.identity.infrastructure.integrity import (
    LocalIntegrityVerifier,
    RejectingIntegrityVerifier,
)
from fasol_api.identity.infrastructure.signatures import EcdsaP256Signatures
from fasol_api.identity.infrastructure.sql_identity import SqlEnrolmentRedemption, SqlTokenLookup
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.infrastructure.settings import Settings, get_settings


def create_app(settings: Settings | None = None) -> FastAPI:
    # Composition root: the only place that knows which adapter backs which port.
    settings = settings or get_settings()
    if settings.sentry_dsn:
        sentry_sdk.init(dsn=settings.sentry_dsn, environment=settings.env)
    engine = create_async_engine(settings.database_url)
    session_factory = async_sessionmaker(engine, expire_on_commit=False)

    @asynccontextmanager
    async def lifespan(_: FastAPI) -> AsyncIterator[None]:
        yield
        await engine.dispose()

    app = FastAPI(title="Fasol Doctor API", version="0.1.0", lifespan=lifespan)
    app.state.session_factory = session_factory
    app.state.ingest_events = IngestEvents(
        uow_factory=lambda organization_id: SqlUnitOfWork(session_factory, organization_id)
    )

    def identity_uow(organization_id):
        return SqlIdentityUnitOfWork(session_factory, organization_id)

    signatures = EcdsaP256Signatures()
    token_lookup = SqlTokenLookup(session_factory)
    # Fail closed: only local accepts the fixed integrity token (A7, A13 configure Play).
    integrity = LocalIntegrityVerifier() if settings.env == "local" else RejectingIntegrityVerifier()
    app.state.enrol_device = EnrolDevice(
        codes=SqlEnrolmentRedemption(session_factory),
        uow_factory=identity_uow,
        integrity=integrity,
        signatures=signatures,
    )
    app.state.refresh_tokens = RefreshTokens(
        lookup=token_lookup, uow_factory=identity_uow, signatures=signatures
    )
    app.state.authenticate_device = AuthenticateDevice(lookup=token_lookup)

    app.include_router(sync_router)
    app.include_router(device_router)

    @app.get("/healthz")
    async def healthz() -> dict[str, str]:
        return {"status": "ok"}

    return app


app = create_app()
```

- [ ] **Step 7: Write the CLI** — `backend/src/fasol_api/admin_cli.py`

```python
import argparse
import asyncio
from datetime import timedelta
from uuid import UUID

from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.identity.application.issue_enrolment_code import IssueEnrolmentCode, IssuedCode
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.settings import get_settings


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(
        prog="fasol-enrolment-code", description="Issue a device enrolment code (plan §6.1)."
    )
    parser.add_argument("--organization-id", type=UUID, required=True)
    parser.add_argument("--days", type=int, default=30)
    parser.add_argument("--max-uses", type=int, default=50)
    args = parser.parse_args(argv)
    issued = asyncio.run(_issue(OrganizationId(args.organization_id), args.days, args.max_uses))
    # stdout carries the code only, so scripts and CI can capture it.
    print(issued.code)


async def _issue(organization_id: OrganizationId, days: int, max_uses: int) -> IssuedCode:
    engine = create_async_engine(get_settings().database_url)
    try:
        factory = async_sessionmaker(engine, expire_on_commit=False)
        return await IssueEnrolmentCode(
            uow_factory=lambda org: SqlIdentityUnitOfWork(factory, org)
        )(organization_id, valid_for=timedelta(days=days), max_uses=max_uses)
    finally:
        await engine.dispose()
```

In `backend/pyproject.toml`:
- under `[project.scripts]`, add `fasol-enrolment-code = "fasol_api.admin_cli:main"`;
- in the "shared never imports a module or the composition root" contract, extend `forbidden_modules` to `["fasol_api.cases", "fasol_api.identity", "fasol_api.main", "fasol_api.admin_cli"]`.

Then `cd backend && uv sync` so the new script is installed.

Append to the `Makefile` (and add `enrolment-code` to `.PHONY`):

```make
# Usage: make enrolment-code ORG=<organisation uuid>
enrolment-code:
	cd backend && uv run fasol-enrolment-code --organization-id $(ORG)
```

- [ ] **Step 8: Run the backend suite, regenerate the OpenAPI contract, check layers**

Run: `make up && make migrate && cd backend && uv run pytest -q && uv run fasol-openapi > ../contracts/openapi.json && uv run ruff format . && uv run ruff check . && uv run lint-imports`
Expected: all pass; `contracts/openapi.json` now lists `/v1/devices/enrol` and `/v1/auth/refresh`; `Contracts: 3 kept, 0 broken`.

Then, by hand: `make enrolment-code ORG=01920000-0000-7000-8000-0000000000a1` prints one 10-character code.

- [ ] **Step 9: Commit** (contracts need two approvals)

```bash
git add contracts/identity contracts/fixtures/v1/token-response contracts/openapi.json Makefile \
  backend/pyproject.toml backend/uv.lock backend/src/fasol_api/main.py backend/src/fasol_api/admin_cli.py \
  backend/src/fasol_api/identity/api backend/tests/identity/api backend/tests/test_admin_cli.py \
  backend/tests/contracts/test_fixtures.py
git commit -m "feat(backend): device enrolment and token refresh endpoints with bearer auth"
```

---

### Task 5: `device_profiles` membership, checked on every push

Plan §4.3: "every record is checked against `device_profiles` membership". A new profile is claimed by the first device that pushes it (decision P1a-11). `cases` never imports `identity`: it declares a `ProfileAccess` port, and `main.py` wires identity's public API into it.

**Files:**
- Create:
  - `backend/alembic/versions/0004_device_profiles.py`
  - `backend/src/fasol_api/identity/application/profile_memberships.py`
- Modify:
  - `backend/src/fasol_api/identity/application/ports.py` (`ProfileRepository`; `IdentityUnitOfWork.profiles`)
  - `backend/src/fasol_api/identity/infrastructure/{sql_identity,unit_of_work}.py`
  - `backend/src/fasol_api/cases/application/{ports,ingest_events}.py`
  - `backend/src/fasol_api/main.py`, `backend/pyproject.toml` (independence contract)
- Test:
  - `backend/tests/identity/application/{conftest,test_profile_memberships}.py`
  - `backend/tests/identity/infrastructure/test_sql_identity.py`
  - `backend/tests/cases/application/{conftest,test_ingest_events}.py`
  - `backend/tests/cases/api/test_sync_router.py`, `backend/tests/test_migration.py`

**Interfaces:**
- Consumes: `IdentityUnitOfWorkFactory`, `SqlIdentityUnitOfWork` (Tasks 2–3); `IngestEvents`, `UnitOfWorkFactory` (Phase 0 Task 5).
- Produces:
  - `identity.application.ports.ProfileRepository`: `claim(profile_id, device_id) -> DeviceId | None` (the owner; `None` when another organisation owns it), `of_device(device_id) -> list[ProfileId]`
  - `identity.application.profile_memberships.ProfileMemberships(uow_factory=)`: `claim_or_verify(principal, profile_id) -> bool`, `profiles_of(principal) -> list[ProfileId]`
  - `cases.application.ports.ProfileAccess` (Protocol with the same two methods)
  - `IngestEvents(uow_factory=, profiles=)`: an event whose profile belongs to another device is rejected `forbidden` (permanent)
  - Postgres: `identity.device_profiles(profile_id PK, organization_id, device_id, claimed_at)`, RLS forced

- [ ] **Step 1: Write the failing membership tests**

In `backend/tests/identity/application/conftest.py`:
- in `InMemoryIdentity.__init__`, add `self.profiles = {}`;
- in `_UnitOfWork.__init__`, add `self.profiles = _Profiles(world, organization_id)`;
- add this class above `_UnitOfWork`:

```python
class _Profiles:
    def __init__(self, world, organization_id) -> None:
        self._world, self._org = world, organization_id

    async def claim(self, profile_id, device_id):
        org, owner = self._world.profiles.setdefault(profile_id, (self._org, device_id))
        return owner if org == self._org else None

    async def of_device(self, device_id):
        return [
            profile
            for profile, (org, owner) in self._world.profiles.items()
            if org == self._org and owner == device_id
        ]
```

`backend/tests/identity/application/test_profile_memberships.py`:

```python
from uuid import uuid4

from fasol_api.identity.application.profile_memberships import ProfileMemberships
from fasol_api.shared.domain.ids import DeviceId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext


def device_in(org: OrganizationId) -> DeviceContext:
    return DeviceContext(device_id=DeviceId(uuid4()), organization_id=org)


async def test_the_first_device_to_push_a_profile_owns_it(world):
    org = OrganizationId(uuid4())
    first, second = device_in(org), device_in(org)
    profile = ProfileId(uuid4())
    memberships = ProfileMemberships(uow_factory=world)

    assert await memberships.claim_or_verify(first, profile) is True
    assert await memberships.claim_or_verify(first, profile) is True
    assert await memberships.claim_or_verify(second, profile) is False
    assert await memberships.profiles_of(first) == [profile]
    assert await memberships.profiles_of(second) == []


async def test_a_profile_owned_in_another_organisation_is_never_claimable(world):
    profile = ProfileId(uuid4())
    memberships = ProfileMemberships(uow_factory=world)
    await memberships.claim_or_verify(device_in(OrganizationId(uuid4())), profile)

    assert await memberships.claim_or_verify(device_in(OrganizationId(uuid4())), profile) is False
```

Append to `backend/tests/identity/infrastructure/test_sql_identity.py` (and add `ProfileId` to its `fasol_api.shared.domain.ids` import):

```python
async def test_a_profile_is_claimed_once_and_listed_for_its_owner(session_factory):
    org = OrganizationId(uuid4())
    first, second = DeviceId(uuid4()), DeviceId(uuid4())
    profile = ProfileId(uuid4())

    async with SqlIdentityUnitOfWork(session_factory, org) as uow:
        assert await uow.profiles.claim(profile, first) == first
        assert await uow.profiles.claim(profile, second) == first
        assert await uow.profiles.of_device(first) == [profile]
    async with SqlIdentityUnitOfWork(session_factory, OrganizationId(uuid4())) as uow:
        assert await uow.profiles.claim(profile, second) is None
```

In `backend/tests/test_migration.py`, change the identity parametrize list to `["enrolment_codes", "devices", "tokens", "device_profiles"]`.

Run: `cd backend && uv run pytest tests/identity tests/test_migration.py -q`
Expected: FAIL: `ModuleNotFoundError: No module named 'fasol_api.identity.application.profile_memberships'`.

- [ ] **Step 2: Add the port, the use case, the migration and the SQL adapter**

In `backend/src/fasol_api/identity/application/ports.py`, change the ids import to `from fasol_api.shared.domain.ids import DeviceId, OrganizationId, ProfileId`, add `profiles: ProfileRepository` to `IdentityUnitOfWork`, and add above it:

```python
class ProfileRepository(Protocol):
    async def claim(self, profile_id: ProfileId, device_id: DeviceId) -> DeviceId | None:
        """Claim an unowned profile for the device and return its owner.

        None when another organisation owns the profile.
        """
        ...

    async def of_device(self, device_id: DeviceId) -> list[ProfileId]: ...
```

`backend/src/fasol_api/identity/application/profile_memberships.py`:

```python
from fasol_api.identity.application.ports import IdentityUnitOfWorkFactory
from fasol_api.shared.domain.ids import ProfileId
from fasol_api.shared.domain.principal import DeviceContext


class ProfileMemberships:
    """identity's public API for device_profiles membership (plan §4.3).

    Other modules reach it only through their own ports, wired in main.
    """

    def __init__(self, *, uow_factory: IdentityUnitOfWorkFactory) -> None:
        self._uow_factory = uow_factory

    async def claim_or_verify(self, principal: DeviceContext, profile_id: ProfileId) -> bool:
        async with self._uow_factory(principal.organization_id) as uow:
            owner = await uow.profiles.claim(profile_id, principal.device_id)
        return owner == principal.device_id

    async def profiles_of(self, principal: DeviceContext) -> list[ProfileId]:
        async with self._uow_factory(principal.organization_id) as uow:
            return await uow.profiles.of_device(principal.device_id)
```

`backend/alembic/versions/0004_device_profiles.py`:

```python
"""identity.device_profiles: which device may write for which farmer profile

Revision ID: 0004
Revises: 0003

No foreign key to identity.devices: local dev-header devices (the Phase 0 exit test) are
never enrolled.
"""

from alembic import op

revision = "0004"
down_revision = "0003"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute(
        """
        CREATE TABLE identity.device_profiles (
            profile_id      uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            device_id       uuid NOT NULL,
            claimed_at      timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX device_profiles_device_idx ON identity.device_profiles (device_id)")
    op.execute("ALTER TABLE identity.device_profiles ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE identity.device_profiles FORCE ROW LEVEL SECURITY")
    op.execute(
        f"CREATE POLICY org_isolation ON identity.device_profiles USING ({_ORG}) WITH CHECK ({_ORG})"
    )
    op.execute("GRANT SELECT, INSERT ON identity.device_profiles TO fasol_app")


def downgrade() -> None:
    op.execute("DROP TABLE identity.device_profiles")
```

Append to `backend/src/fasol_api/identity/infrastructure/sql_identity.py` (and add `ProfileId` to its ids import):

```python
class SqlProfileRepository:
    def __init__(self, session: AsyncSession, organization_id: OrganizationId) -> None:
        self._session = session
        self._organization_id = organization_id

    async def claim(self, profile_id: ProfileId, device_id: DeviceId) -> DeviceId | None:
        # The unique index sees every organisation's rows, RLS hides them from the SELECT:
        # a profile owned elsewhere is neither claimed nor returned.
        await self._session.execute(
            text(
                "INSERT INTO identity.device_profiles (profile_id, organization_id, device_id) "
                "VALUES (:profile, :org, :device) ON CONFLICT (profile_id) DO NOTHING"
            ),
            {"profile": profile_id, "org": self._organization_id, "device": device_id},
        )
        owner = (
            await self._session.execute(
                text("SELECT device_id FROM identity.device_profiles WHERE profile_id = :profile"),
                {"profile": profile_id},
            )
        ).scalar_one_or_none()
        return None if owner is None else DeviceId(owner)

    async def of_device(self, device_id: DeviceId) -> list[ProfileId]:
        rows = (
            await self._session.execute(
                text(
                    "SELECT profile_id FROM identity.device_profiles "
                    "WHERE device_id = :device ORDER BY claimed_at, profile_id"
                ),
                {"device": device_id},
            )
        ).scalars()
        return [ProfileId(row) for row in rows]
```

In `backend/src/fasol_api/identity/infrastructure/unit_of_work.py`, import `SqlProfileRepository` and add to `__aenter__`:

```python
        self.profiles = SqlProfileRepository(session, self._organization_id)
```

Run: `make migrate && cd backend && uv run pytest tests/identity tests/test_migration.py -q`
Expected: all pass.

- [ ] **Step 3: Write the failing ingest tests**

In `backend/tests/cases/application/conftest.py`, replace the `ingest` fixture with:

```python
class FakeProfiles:
    """ProfileAccess: the first device to push a profile owns it."""

    def __init__(self) -> None:
        self.owners = {}

    async def claim_or_verify(self, principal, profile_id):
        return self.owners.setdefault(profile_id, principal.device_id) == principal.device_id

    async def profiles_of(self, principal):
        return [p for p, owner in self.owners.items() if owner == principal.device_id]


@pytest.fixture
def profiles() -> FakeProfiles:
    return FakeProfiles()


@pytest.fixture
def ingest(uow, profiles) -> IngestEvents:
    return IngestEvents(uow_factory=uow, profiles=profiles)
```

Append to `backend/tests/cases/application/test_ingest_events.py`:

```python
async def test_pushing_a_new_profile_claims_it_for_the_device(
    ingest, profiles, principal, make_record
):
    event = make_record(1)
    await ingest(principal, [event])
    assert profiles.owners[event.profile_id] == principal.device_id


async def test_a_profile_owned_by_another_device_is_forbidden(
    ingest, profiles, uow, principal, make_record
):
    event = make_record(1)
    profiles.owners[event.profile_id] = DeviceId(uuid4())

    result = await ingest(principal, [event])

    assert [(r.reason, r.retryable) for r in result.rejected] == [("forbidden", False)]
    assert uow.case_events.rows == {}
```

In `backend/tests/cases/api/test_sync_router.py`, replace `_event_for` and add a test:

```python
def _event_for(device, org, profile=None) -> dict:
    # A fresh profile by default: a profile belongs to the first device that pushes it.
    return EVENT | {
        "event_id": str(uuid4()),
        "profile_id": str(profile or uuid4()),
        "device_id": str(device),
        "organization_id": str(org),
    }


def test_a_second_device_cannot_push_for_a_profile_the_first_owns():
    org, profile, first, second = uuid4(), uuid4(), uuid4(), uuid4()
    with TestClient(create_app()) as client:
        for device in (first, second):
            response = client.post(
                "/v1/sync/push",
                json={"device_id": str(device), "events": [_event_for(device, org, profile)]},
                headers=_headers(device, org),
            )
    assert response.json()["rejected"][0]["reason"] == "forbidden"
```

Run: `cd backend && uv run pytest tests/cases -q`
Expected: FAIL: `TypeError: IngestEvents.__init__() got an unexpected keyword argument 'profiles'`.

- [ ] **Step 4: Add the port and check membership in ingest**

In `backend/src/fasol_api/cases/application/ports.py`, change the imports to include `Sequence`, `ProfileId` and `DeviceContext`, and add:

```python
class ProfileAccess(Protocol):
    """device_profiles membership (plan §4.3). identity implements it; main wires it."""

    async def claim_or_verify(self, principal: DeviceContext, profile_id: ProfileId) -> bool: ...

    async def profiles_of(self, principal: DeviceContext) -> Sequence[ProfileId]: ...
```

with these imports at the top of the file:

```python
from collections.abc import Callable, Sequence
from dataclasses import dataclass
from typing import Protocol, Self, runtime_checkable

from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.shared.domain.ids import EventId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.messaging.events import IntegrationEvent
```

In `backend/src/fasol_api/cases/application/ingest_events.py`, change the ports import to `from fasol_api.cases.application.ports import ProfileAccess, UnitOfWork, UnitOfWorkFactory`, add `ProfileId` to the ids import, and replace `IngestEvents` and `_ingest_one` with:

```python
class IngestEvents:
    """Idempotent ingest of device-authored case events (plan §4.3)."""

    def __init__(self, uow_factory: UnitOfWorkFactory, profiles: ProfileAccess) -> None:
        self._uow_factory = uow_factory
        self._profiles = profiles

    async def __call__(
        self, principal: DeviceContext, events: Sequence[CaseEventRecord]
    ) -> IngestResult:
        result = IngestResult()
        allowed = await self._allowed_profiles(principal, events)
        async with self._uow_factory(principal.organization_id) as uow:
            for event in events:
                await _ingest_one(uow, principal, event, allowed, result)
        return result

    async def _allowed_profiles(
        self, principal: DeviceContext, events: Sequence[CaseEventRecord]
    ) -> set[ProfileId]:
        # Claims commit in identity's own transaction; a claim that outlives a failed
        # ingest is harmless, because the same device retries the same profile.
        checked: set[ProfileId] = set()
        allowed: set[ProfileId] = set()
        for event in events:
            if event.pushed_by(principal) and event.profile_id not in checked:
                checked.add(event.profile_id)
                if await self._profiles.claim_or_verify(principal, event.profile_id):
                    allowed.add(event.profile_id)
        return allowed


async def _ingest_one(
    uow: UnitOfWork,
    principal: DeviceContext,
    event: CaseEventRecord,
    allowed: set[ProfileId],
    result: IngestResult,
) -> None:
    if not event.pushed_by(principal) or event.profile_id not in allowed:
        result.rejected.append(RejectedEvent(event.event_id, "forbidden"))
        return

    server_seq = await uow.case_events.insert(event)
    if server_seq is not None:
        result.accepted.append(AcceptedEvent(event.event_id, server_seq, duplicate=False))
        await uow.publish(_accepted(event, server_seq))
        return

    existing = await uow.case_events.find(event.event_id)
    if existing is None:
        result.rejected.append(RejectedEvent(event.event_id, "seq_conflict"))
    elif existing.payload_sha256 == event.payload_sha256:
        result.accepted.append(AcceptedEvent(event.event_id, existing.server_seq, duplicate=True))
    else:
        result.rejected.append(RejectedEvent(event.event_id, "conflict"))
```

- [ ] **Step 5: Wire it** — in `backend/src/fasol_api/main.py`

Add `from fasol_api.identity.application.profile_memberships import ProfileMemberships`, and replace:

```python
    app.state.session_factory = session_factory
    app.state.ingest_events = IngestEvents(
        uow_factory=lambda organization_id: SqlUnitOfWork(session_factory, organization_id)
    )

    def identity_uow(organization_id):
        return SqlIdentityUnitOfWork(session_factory, organization_id)
```

with:

```python
    app.state.session_factory = session_factory

    def identity_uow(organization_id):
        return SqlIdentityUnitOfWork(session_factory, organization_id)

    # cases reaches identity only through its own ProfileAccess port (amendment-01 rev 2 §4.1).
    profiles = ProfileMemberships(uow_factory=identity_uow)
    app.state.ingest_events = IngestEvents(
        uow_factory=lambda organization_id: SqlUnitOfWork(session_factory, organization_id),
        profiles=profiles,
    )
```

Add the module-independence contract to `backend/pyproject.toml` (amendment-01 §6: "added with the second module"):

```toml
[[tool.importlinter.contracts]]
name = "Modules are independent; they cross only through the auth dependency and ports wired in main"
type = "independence"
# Add each new module here when it is created.
modules = ["fasol_api.cases", "fasol_api.identity"]
ignore_imports = ["fasol_api.cases.api.sync_router -> fasol_api.identity.api.device_context"]
```

- [ ] **Step 6: Run the backend suite and the layer contracts**

Run: `make migrate && cd backend && uv run pytest -q && uv run ruff format . && uv run ruff check . && uv run lint-imports`
Expected: all pass, including the Phase 0 sync-router tests; `Contracts: 4 kept, 0 broken`.

- [ ] **Step 7: Commit** (`backend/alembic/` needs two approvals)

```bash
git add backend/alembic/versions/0004_device_profiles.py backend/pyproject.toml \
  backend/src/fasol_api/main.py backend/src/fasol_api/identity backend/src/fasol_api/cases/application \
  backend/tests/identity backend/tests/cases backend/tests/test_migration.py
git commit -m "feat(backend): device_profiles membership, claimed on first push and checked on every push"
```

---

### Task 6: `GET /v1/sync/pull` with a safe high-water-mark cursor

Plan §4.3: "the cursor is a per-organisation `server_seq` with a safe high-water mark (only committed sequences); returns `server_time`". Ingest now takes a per-organisation advisory lock (decision P1a-5), so within one organisation `server_seq` values become visible in order and "everything after my cursor" never skips a row that commits later. Pull returns the events of the device's profiles that other devices wrote (decision P1a-10). In Phase 1a that means after a profile handover; from Phase 2 it also carries server-authored events (an additive contract change then).

**Files:**
- Create:
  - `contracts/sync/v1/pull-response.schema.json`
  - `contracts/fixtures/v1/pull-response/valid/{one_event,empty}.json`, `contracts/fixtures/v1/pull-response/invalid/missing_next_cursor.json`
  - `backend/alembic/versions/0005_pull_index.py`
  - `backend/src/fasol_api/cases/application/pull_events.py`
- Modify:
  - `backend/src/fasol_api/cases/application/{ports,ingest_events}.py`
  - `backend/src/fasol_api/cases/infrastructure/{sql_case_event_repository,unit_of_work}.py`
  - `backend/src/fasol_api/cases/api/{schemas,sync_router}.py`, `backend/src/fasol_api/main.py`
  - `backend/tests/contracts/test_fixtures.py`, `contracts/openapi.json` (regenerated)
- Test:
  - `backend/tests/cases/application/{conftest,test_ingest_events,test_pull_events}.py`
  - `backend/tests/cases/infrastructure/{test_sql_case_event_repository,test_unit_of_work}.py`
  - `backend/tests/cases/api/test_sync_router.py`

**Interfaces:**
- Consumes: `ProfileAccess.profiles_of` (Task 5); `CaseEventRecord`, `SqlUnitOfWork` (Phase 0 Task 5).
- Produces:
  - `cases.application.ports.PulledRecord(record: CaseEventRecord, server_seq: int, received_at: datetime)`
  - `CaseEventRepository.page(*, after: int, profile_ids: Sequence[ProfileId], exclude_device: DeviceId, limit: int) -> list[PulledRecord]`
  - `UnitOfWork.lock_organisation() -> None`
  - `cases.application.pull_events`: `PullPage(events, next_cursor, has_more, server_time)`, `PullEvents(uow_factory=, profiles=, clock=)` with `__call__(principal, *, cursor: int, limit: int) -> PullPage`
  - `GET /v1/sync/pull?cursor=<int ≥ 0>&limit=<1..500, default 200>` → `pull-response`
  - `contracts/sync/v1/pull-response.schema.json`: `{events: [envelope + server_seq + received_at], next_cursor, has_more, server_time}`

- [ ] **Step 1: Write the contract and its fixtures**

`contracts/sync/v1/pull-response.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:sync:v1:pull-response",
  "title": "GET /v1/sync/pull response, v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["events", "next_cursor", "has_more", "server_time"],
  "properties": {
    "events": {
      "type": "array",
      "maxItems": 500,
      "items": {
        "type": "object",
        "description": "A device-authored envelope (events/v1/event-envelope.schema.json) plus server_seq and received_at, in server_seq order.",
        "required": ["event_id", "type", "server_seq", "received_at"],
        "properties": {
          "server_seq": { "type": "integer", "minimum": 1 },
          "received_at": { "type": "string", "format": "date-time" }
        }
      }
    },
    "next_cursor": {
      "type": "integer", "minimum": 0,
      "description": "Pass back as ?cursor=. Equal to the request cursor when there is nothing new."
    },
    "has_more": { "type": "boolean" },
    "server_time": {
      "type": "string", "format": "date-time",
      "description": "For clock-offset correction on the device (plan §4.3)."
    }
  }
}
```

`contracts/fixtures/v1/pull-response/valid/one_event.json` (the `case_opened` event fixture plus the two server fields):

```json
{
  "events": [
    {
      "event_id": "01920000-0000-7000-8000-000000000001",
      "case_id": "01920000-0000-7000-8000-0000000000c1",
      "profile_id": "01920000-0000-7000-8000-0000000000f1",
      "organization_id": "01920000-0000-7000-8000-0000000000a1",
      "device_id": "01920000-0000-7000-8000-0000000000d1",
      "device_seq": 1,
      "type": "case_opened",
      "schema_version": 1,
      "device_time": "2026-09-10T08:00:00.000Z",
      "content_version": "fixture-rice@0.1.0",
      "payload": { "crop_id": "rice", "union_id": "fixture-union" },
      "payload_sha256": "baf27153e160b346a8f97d85aefc093c7da298ac00feccd98a090bc8e8f3b9f2",
      "server_seq": 42,
      "received_at": "2026-09-10T08:00:05.000Z"
    }
  ],
  "next_cursor": 42,
  "has_more": false,
  "server_time": "2026-09-28T08:00:00.000Z"
}
```

`contracts/fixtures/v1/pull-response/valid/empty.json`:

```json
{ "events": [], "next_cursor": 42, "has_more": false, "server_time": "2026-09-28T08:00:00.000Z" }
```

`contracts/fixtures/v1/pull-response/invalid/missing_next_cursor.json`:

```json
{ "events": [], "has_more": false, "server_time": "2026-09-28T08:00:00.000Z" }
```

In `backend/tests/contracts/test_fixtures.py`, add `"pull-response": CONTRACTS / "sync/v1/pull-response.schema.json",` to `SCHEMAS`.

Run: `cd backend && uv run pytest tests/contracts -q`
Expected: all pass. Commit this step on its own so Task 7 can start from the fixtures:

```bash
git add contracts/sync/v1/pull-response.schema.json contracts/fixtures/v1/pull-response backend/tests/contracts/test_fixtures.py
git commit -m "feat(contracts): sync pull response v1"
```

- [ ] **Step 2: Write the failing use-case tests**

In `backend/tests/cases/application/conftest.py`:
- add `from datetime import UTC, datetime` and `from fasol_api.cases.application.ports import PulledRecord` (next to the `StoredEvent` import);
- add `RECEIVED_AT = datetime(2026, 9, 28, 8, tzinfo=UTC)` below the imports;
- add this method to `InMemoryCaseEventRepository`:

```python
    async def page(self, *, after, profile_ids, exclude_device, limit):
        rows = sorted(
            (
                (seq, event)
                for event, seq in self.rows.values()
                if seq > after and event.profile_id in profile_ids and event.device_id != exclude_device
            ),
            key=lambda row: row[0],
        )
        return [PulledRecord(event, seq, RECEIVED_AT) for seq, event in rows[:limit]]
```

- in `InMemoryUnitOfWork.__init__` add `self.locks = 0`, and add:

```python
    async def lock_organisation(self):
        self.locks += 1
```

Append to `backend/tests/cases/application/test_ingest_events.py`:

```python
async def test_ingest_holds_the_organisation_write_lock(ingest, uow, principal, make_record):
    await ingest(principal, [make_record(1)])
    assert uow.locks == 1
```

`backend/tests/cases/application/test_pull_events.py`:

```python
from dataclasses import replace
from datetime import UTC, datetime
from uuid import uuid4

import pytest

from fasol_api.cases.application.pull_events import PullEvents
from fasol_api.shared.domain.ids import DeviceId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext

NOW = datetime(2026, 9, 28, 8, tzinfo=UTC)


@pytest.fixture
def pull(uow, profiles) -> PullEvents:
    return PullEvents(uow_factory=uow, profiles=profiles, clock=lambda: NOW)


@pytest.fixture
def other_device(principal) -> DeviceContext:
    return DeviceContext(device_id=DeviceId(uuid4()), organization_id=principal.organization_id)


async def pushed_for(ingest, principal, make_record, profile, count):
    records = [replace(make_record(n), profile_id=profile) for n in range(1, count + 1)]
    result = await ingest(principal, records)
    return [a.server_seq for a in result.accepted]


async def test_a_new_owner_gets_the_profiles_events_in_server_seq_order(
    ingest, pull, profiles, principal, other_device, make_record
):
    profile = ProfileId(uuid4())
    seqs = await pushed_for(ingest, principal, make_record, profile, 3)
    profiles.owners[profile] = other_device.device_id  # a handover

    page = await pull(other_device, cursor=0, limit=200)

    assert [e.server_seq for e in page.events] == seqs
    assert (page.next_cursor, page.has_more, page.server_time) == (seqs[-1], False, NOW)


async def test_a_device_never_gets_its_own_events_back(
    ingest, pull, principal, make_record
):
    await pushed_for(ingest, principal, make_record, ProfileId(uuid4()), 2)

    page = await pull(principal, cursor=0, limit=200)

    assert (page.events, page.next_cursor, page.has_more) == ([], 0, False)


async def test_pages_by_limit_and_resumes_after_the_cursor(
    ingest, pull, profiles, principal, other_device, make_record
):
    profile = ProfileId(uuid4())
    seqs = await pushed_for(ingest, principal, make_record, profile, 3)
    profiles.owners[profile] = other_device.device_id

    first = await pull(other_device, cursor=0, limit=2)
    second = await pull(other_device, cursor=first.next_cursor, limit=2)

    assert ([e.server_seq for e in first.events], first.has_more) == (seqs[:2], True)
    assert ([e.server_seq for e in second.events], second.has_more) == (seqs[2:], False)


async def test_a_device_without_profiles_gets_nothing(pull, other_device):
    page = await pull(other_device, cursor=7, limit=200)
    assert (page.events, page.next_cursor) == ([], 7)
```

Run: `cd backend && uv run pytest tests/cases/application -q`
Expected: FAIL: `test_pull_events.py` errors with `ModuleNotFoundError: No module named 'fasol_api.cases.application.pull_events'`, and `test_ingest_holds_the_organisation_write_lock` fails with `assert 0 == 1`.

- [ ] **Step 3: Extend the ports, lock in ingest, write the use case**

In `backend/src/fasol_api/cases/application/ports.py`, add `from datetime import datetime`, extend the ids import to `DeviceId, EventId, OrganizationId, ProfileId`, and add:

```python
@dataclass(frozen=True)
class PulledRecord:
    record: CaseEventRecord
    server_seq: int
    received_at: datetime
```

Add to `CaseEventRepository`:

```python
    async def page(
        self,
        *,
        after: int,
        profile_ids: Sequence[ProfileId],
        exclude_device: DeviceId,
        limit: int,
    ) -> list[PulledRecord]:
        """These profiles' events with server_seq > after, not written by exclude_device,
        in server_seq order."""
        ...
```

Add to `UnitOfWork`:

```python
    async def lock_organisation(self) -> None:
        """Hold the organisation's write lock until commit, so server_seq values commit in
        order and a pull cursor is a safe high-water mark (decision P1a-5). Every writer of
        case events takes it, server-authored ones included (Phase 2)."""
        ...
```

In `backend/src/fasol_api/cases/application/ingest_events.py`, make the first statement inside `async with self._uow_factory(principal.organization_id) as uow:` be:

```python
            await uow.lock_organisation()
```

`backend/src/fasol_api/cases/application/pull_events.py`:

```python
from collections.abc import Callable
from dataclasses import dataclass
from datetime import UTC, datetime

from fasol_api.cases.application.ports import ProfileAccess, PulledRecord, UnitOfWorkFactory
from fasol_api.shared.domain.principal import DeviceContext


@dataclass(frozen=True)
class PullPage:
    events: list[PulledRecord]
    next_cursor: int
    has_more: bool
    server_time: datetime


def _utcnow() -> datetime:
    return datetime.now(UTC)


class PullEvents:
    """The device's profiles' events written elsewhere, after its cursor (plan §4.3)."""

    def __init__(
        self,
        *,
        uow_factory: UnitOfWorkFactory,
        profiles: ProfileAccess,
        clock: Callable[[], datetime] = _utcnow,
    ) -> None:
        self._uow_factory = uow_factory
        self._profiles = profiles
        self._clock = clock

    async def __call__(self, principal: DeviceContext, *, cursor: int, limit: int) -> PullPage:
        profile_ids = list(await self._profiles.profiles_of(principal))
        rows: list[PulledRecord] = []
        if profile_ids:
            async with self._uow_factory(principal.organization_id) as uow:
                rows = await uow.case_events.page(
                    after=cursor,
                    profile_ids=profile_ids,
                    exclude_device=principal.device_id,
                    limit=limit + 1,
                )
        events = rows[:limit]
        return PullPage(
            events=events,
            next_cursor=events[-1].server_seq if events else cursor,
            has_more=len(rows) > limit,
            server_time=self._clock(),
        )
```

Run: `cd backend && uv run pytest tests/cases/application -q`
Expected: all pass.

- [ ] **Step 4: Write the failing SQL tests**

Append to `backend/tests/cases/infrastructure/test_unit_of_work.py` (add `from sqlalchemy import text` and `from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork` if they aren't imported yet):

```python
async def test_the_ingest_lock_blocks_a_second_writer_in_the_same_organisation(
    session_factory, principal
):
    org = str(principal.organization_id)
    async with SqlUnitOfWork(session_factory, principal.organization_id) as uow:
        await uow.lock_organisation()
        async with session_factory() as other, other.begin():
            acquired = (
                await other.execute(
                    text("SELECT pg_try_advisory_xact_lock(hashtextextended(:org, 0))"),
                    {"org": org},
                )
            ).scalar_one()
    assert acquired is False
```

Append to `backend/tests/cases/infrastructure/test_sql_case_event_repository.py` (add `from dataclasses import replace`, `from uuid import uuid4`, `from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork` and `from fasol_api.shared.domain.ids import DeviceId, ProfileId` if they aren't imported yet):

```python
async def test_page_returns_one_profiles_events_from_other_devices_in_order(
    session_factory, principal, make_record
):
    profile, other_profile = ProfileId(uuid4()), ProfileId(uuid4())
    other_device = DeviceId(uuid4())
    wanted = [replace(make_record(n), profile_id=profile) for n in (1, 2)]
    unwanted = [
        replace(make_record(3), profile_id=other_profile),
        replace(make_record(1, device=other_device), profile_id=profile),
    ]
    async with SqlUnitOfWork(session_factory, principal.organization_id) as uow:
        seqs = [await uow.case_events.insert(r) for r in [*wanted, *unwanted]]

    async with SqlUnitOfWork(session_factory, principal.organization_id) as uow:
        page = await uow.case_events.page(
            after=seqs[0] - 1, profile_ids=[profile], exclude_device=other_device, limit=10
        )

    assert [p.record.event_id for p in page] == [r.event_id for r in wanted]
    assert [p.server_seq for p in page] == seqs[:2]
    assert page[0].record.payload == {"crop_id": "rice"}
    assert page[0].received_at.tzinfo is not None
```

Run: `cd backend && uv run pytest tests/cases/infrastructure -q`
Expected: FAIL with `AttributeError: 'SqlUnitOfWork' object has no attribute 'lock_organisation'` and `... 'SqlCaseEventRepository' object has no attribute 'page'`.

- [ ] **Step 5: Implement them, plus the index**

In `backend/src/fasol_api/cases/infrastructure/unit_of_work.py`, add `from sqlalchemy import text` and:

```python
    async def lock_organisation(self) -> None:
        await self._session.execute(
            text("SELECT pg_advisory_xact_lock(hashtextextended(:org, 0))"),
            {"org": str(self._organization_id)},
        )
```

In `backend/src/fasol_api/cases/infrastructure/sql_case_event_repository.py`, extend the imports:

```python
import json
from collections.abc import Sequence
from dataclasses import asdict

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from fasol_api.cases.application.ports import PulledRecord, StoredEvent
from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.shared.domain.ids import CaseId, DeviceId, EventId, OrganizationId, ProfileId
```

add the query below `_FIND`:

```python
# payload::text: without a declared type the asyncpg dialect hands jsonb back as a string.
_PAGE = text(
    """
    SELECT event_id, organization_id, device_id, device_seq, case_id, profile_id, type,
           schema_version, device_time, content_version, model_version, payload::text AS payload,
           payload_sha256, server_seq, received_at
    FROM cases.case_events
    WHERE server_seq > :after
      AND profile_id = ANY(CAST(:profiles AS uuid[]))
      AND device_id <> :device
    ORDER BY server_seq
    LIMIT :limit
    """
)
```

and this method to `SqlCaseEventRepository`:

```python
    async def page(
        self,
        *,
        after: int,
        profile_ids: Sequence[ProfileId],
        exclude_device: DeviceId,
        limit: int,
    ) -> list[PulledRecord]:
        rows = await self._session.execute(
            _PAGE,
            {"after": after, "profiles": list(profile_ids), "device": exclude_device, "limit": limit},
        )
        return [
            PulledRecord(
                record=CaseEventRecord(
                    event_id=EventId(row.event_id),
                    case_id=CaseId(row.case_id),
                    profile_id=ProfileId(row.profile_id),
                    organization_id=OrganizationId(row.organization_id),
                    device_id=DeviceId(row.device_id),
                    device_seq=row.device_seq,
                    type=row.type,
                    schema_version=row.schema_version,
                    device_time=row.device_time,
                    content_version=row.content_version,
                    model_version=row.model_version,
                    payload=json.loads(row.payload),
                    payload_sha256=row.payload_sha256,
                ),
                server_seq=row.server_seq,
                received_at=row.received_at,
            )
            for row in rows
        ]
```

`backend/alembic/versions/0005_pull_index.py`:

```python
"""cases.case_events: index for pull (profile, server_seq)

Revision ID: 0005
Revises: 0004
"""

from alembic import op

revision = "0005"
down_revision = "0004"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        "CREATE INDEX case_events_profile_seq_idx ON cases.case_events (profile_id, server_seq)"
    )


def downgrade() -> None:
    op.execute("DROP INDEX cases.case_events_profile_seq_idx")
```

Run: `make migrate && cd backend && uv run pytest tests/cases -q`
Expected: all pass.

- [ ] **Step 6: Write the failing endpoint test** — append to `backend/tests/cases/api/test_sync_router.py`

Add the imports `import asyncio`, `from sqlalchemy import text`, `from sqlalchemy.ext.asyncio import create_async_engine` and `from fasol_api.shared.infrastructure.settings import Settings`, plus these module-level helpers and test:

```python
PULL_SCHEMA = json.loads((CONTRACTS / "sync/v1/pull-response.schema.json").read_text())


def _hand_over(profile, device) -> None:
    """What the Phase 2 handover code will do: move a profile to another device."""

    async def run() -> None:
        engine = create_async_engine(Settings(_env_file=None).migration_database_url)
        try:
            async with engine.begin() as conn:
                await conn.execute(
                    text("UPDATE identity.device_profiles SET device_id = :d WHERE profile_id = :p"),
                    {"d": device, "p": profile},
                )
        finally:
            await engine.dispose()

    asyncio.run(run())


def test_pull_gives_a_new_owner_the_old_devices_events_and_never_echoes_them():
    org, profile, first, second = uuid4(), uuid4(), uuid4(), uuid4()
    with TestClient(create_app()) as client:
        pushed = client.post(
            "/v1/sync/push",
            json={"device_id": str(first), "events": [_event_for(first, org, profile)]},
            headers=_headers(first, org),
        )
        seq = pushed.json()["accepted"][0]["server_seq"]
        own = client.get("/v1/sync/pull", params={"cursor": seq - 1}, headers=_headers(first, org))
        _hand_over(profile, second)
        handed = client.get(
            "/v1/sync/pull", params={"cursor": seq - 1}, headers=_headers(second, org)
        )

    assert own.json()["events"] == []
    body = handed.json()
    Draft202012Validator(PULL_SCHEMA).validate(body)
    assert [e["server_seq"] for e in body["events"]] == [seq]
    assert (body["next_cursor"], body["has_more"]) == (seq, False)
    assert body["events"][0]["payload_sha256"] == EVENT["payload_sha256"]


def test_pull_rejects_a_limit_above_500():
    device, org = uuid4(), uuid4()
    with TestClient(create_app()) as client:
        response = client.get("/v1/sync/pull", params={"limit": 501}, headers=_headers(device, org))
    assert response.status_code == 422
```

Run: `cd backend && uv run pytest tests/cases/api -q`
Expected: FAIL with `404 != 200` style errors: the route doesn't exist yet.

- [ ] **Step 7: Add the endpoint**

In `backend/src/fasol_api/cases/api/schemas.py`, add `from datetime import UTC, datetime`, add `field_serializer` to the pydantic import, and append:

```python
def _millis(value: datetime) -> str:
    return value.astimezone(UTC).isoformat(timespec="milliseconds").replace("+00:00", "Z")


class PulledEvent(EventEnvelope):
    server_seq: int = Field(ge=1)
    received_at: AwareDatetime

    # Contract timestamps: RFC 3339 UTC with milliseconds.
    @field_serializer("device_time", "received_at")
    def _times(self, value: datetime) -> str:
        return _millis(value)


class PullResponse(BaseModel):
    events: list[PulledEvent]
    next_cursor: int = Field(ge=0)
    has_more: bool
    server_time: AwareDatetime

    @field_serializer("server_time")
    def _time(self, value: datetime) -> str:
        return _millis(value)
```

In `backend/src/fasol_api/cases/api/sync_router.py`, change the FastAPI import to `from fastapi import APIRouter, Depends, HTTPException, Query, Request, status`, add `PulledEvent` and `PullResponse` to the schemas import, add `from fasol_api.cases.application.ports import PulledRecord` and `from fasol_api.cases.application.pull_events import PullEvents`, and add:

```python
def get_pull_events(request: Request) -> PullEvents:
    return request.app.state.pull_events


@router.get("/pull", response_model=PullResponse)
async def pull(
    ctx: Annotated[DeviceContext, Depends(device_context)],
    use_case: Annotated[PullEvents, Depends(get_pull_events)],
    cursor: Annotated[int, Query(ge=0)] = 0,
    limit: Annotated[int, Query(ge=1, le=500)] = 200,
) -> PullResponse:
    page = await use_case(ctx, cursor=cursor, limit=limit)
    return PullResponse(
        events=[_pulled(stored) for stored in page.events],
        next_cursor=page.next_cursor,
        has_more=page.has_more,
        server_time=page.server_time,
    )


def _pulled(stored: PulledRecord) -> PulledEvent:
    record = stored.record
    return PulledEvent(
        event_id=record.event_id,
        case_id=record.case_id,
        profile_id=record.profile_id,
        organization_id=record.organization_id,
        device_id=record.device_id,
        device_seq=record.device_seq,
        type=record.type,
        schema_version=record.schema_version,
        device_time=record.device_time,
        content_version=record.content_version,
        model_version=record.model_version,
        payload=dict(record.payload),
        payload_sha256=record.payload_sha256,
        server_seq=stored.server_seq,
        received_at=stored.received_at,
    )
```

In `backend/src/fasol_api/main.py`, add `from fasol_api.cases.application.pull_events import PullEvents` and, right after `app.state.ingest_events = …`:

```python
    app.state.pull_events = PullEvents(
        uow_factory=lambda organization_id: SqlUnitOfWork(session_factory, organization_id),
        profiles=profiles,
    )
```

- [ ] **Step 8: Run the backend suite, regenerate OpenAPI, check layers**

Run: `cd backend && uv run pytest -q && uv run fasol-openapi > ../contracts/openapi.json && uv run ruff format . && uv run ruff check . && uv run lint-imports && uv run alembic downgrade -1 && uv run alembic upgrade head`
Expected: all pass; `openapi.json` lists `GET /v1/sync/pull`; `Contracts: 4 kept, 0 broken`; the migration round-trips.

- [ ] **Step 9: Commit** (`contracts/` and `backend/alembic/` need two approvals)

```bash
git add contracts/openapi.json backend/alembic/versions/0005_pull_index.py \
  backend/src/fasol_api/main.py backend/src/fasol_api/cases backend/tests/cases
git commit -m "feat(backend): sync pull with a per-organisation safe high-water-mark cursor"
```

---

### Task 7: device pull — `ApplyPulledEvents`, the pull client, and pulled-event storage

Amendment-01 §3.3: `ApplyPulledEvents` "orders pulled server events, stores unknown types raw, re-projects". Pulled events join the same `case_events` table as the device's own, with their `server_seq`, and never enter the outbox. Anything this app version can't read (an unknown type, a server-authored type before Phase 2, a newer shape) is kept raw with its `server_seq`, so the cursor still moves and `retryRaw()` can promote it after an upgrade.

**Files:**
- Create:
  - `mobile/packages/fd_application/lib/src/sync/ports/{pull_gateway,pulled_event_store}.dart`
  - `mobile/packages/fd_application/lib/src/sync/use_cases/apply_pulled_events.dart`
  - `mobile/packages/fd_port_contracts/lib/src/pulled_event_store_contract.dart`
  - `mobile/packages/fd_data/lib/src/sync/pull_client.dart`
- Modify:
  - `mobile/packages/fd_application/lib/{fd_application.dart,src/testing/in_memory.dart}`
  - `mobile/packages/fd_port_contracts/lib/fd_port_contracts.dart`
  - `mobile/packages/fd_data/lib/{fd_data.dart,src/db/fasol_database.dart,src/db/drift_case_event_store.dart}`
- Test:
  - `mobile/packages/fd_application/test/{support/fakes.dart,sync/apply_pulled_events_test.dart}`
  - `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`
  - `mobile/packages/fd_data/test/{db/drift_case_event_store_test.dart,sync/pull_client_test.dart}`

**Interfaces:**
- Consumes: `contracts/fixtures/v1/pull-response/valid/one_event.json` (Task 6 Step 1); `SyncFailure`; `CaseEvent.fromJson`; the Task 1 store and contract suite.
- Produces (exported from `package:fd_application/fd_application.dart`):
  - `final class PulledEvent({required int serverSeq, required Map<String, Object?> json})`
  - `final class PullPage({required List<PulledEvent> events, required int nextCursor, required bool hasMore, required DateTime serverTime})`
  - `abstract interface class PullGateway { Future<PullPage> pull({required int cursor, required int limit}); }` — throws `SyncFailure`
  - `abstract interface class PulledEventStore` with `Future<int> pullCursor()`, `Future<void> applyPage({required List<(CaseEvent, int)> events, required List<PulledEvent> raw, required int nextCursor})`, `Future<List<PulledEvent>> rawEvents()`, `Future<void> promoteRaw(List<(CaseEvent, int)> events)`
  - `sealed class PullOutcome` → `PulledUpToDate({stored, keptRaw, serverTime})`, `PullUnavailable(message)`
  - `final class ApplyPulledEvents({required PullGateway gateway, required PulledEventStore store, int pageSize = 200, int maxPages = 50})` with `call()` and `retryRaw() -> Future<int>`
- `InMemoryCaseEventStore` and `DriftCaseEventStore` also implement `PulledEventStore`.
- `package:fd_data`: `SyncPullClient({required Uri baseUrl, required http.Client httpClient, Map<String, String> authHeaders = const {}})` implements `PullGateway`; `SyncPullException(statusCode, body) extends SyncFailure`.
- `package:fd_port_contracts`: `typedef PulledUnderTest = ({CaseEventStore store, EventOutbox outbox, PulledEventStore pulled});`, `void pulledEventStoreContract(String name, Future<PulledUnderTest> Function() create, {Future<void> Function()? dispose})`, `CaseEvent contractForeignEvent(CaseId caseId, int deviceSeq)`.

- [ ] **Step 1: Declare the ports** 

`mobile/packages/fd_application/lib/src/sync/ports/pull_gateway.dart`:

```dart
// One pulled item as received. Kept as contract JSON so a type this app doesn't know yet
// can be stored raw and read again after an upgrade (plan §4.2).
final class PulledEvent {
  const PulledEvent({required this.serverSeq, required this.json});

  final int serverSeq;
  final Map<String, Object?> json;
}

final class PullPage {
  const PullPage({
    required this.events,
    required this.nextCursor,
    required this.hasMore,
    required this.serverTime,
  });

  final List<PulledEvent> events;
  final int nextCursor;
  final bool hasMore;
  final DateTime serverTime;
}

// GET /v1/sync/pull. Throws SyncFailure when the page can't be fetched.
abstract interface class PullGateway {
  Future<PullPage> pull({required int cursor, required int limit});
}
```

`mobile/packages/fd_application/lib/src/sync/ports/pulled_event_store.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import 'pull_gateway.dart';

// The device side of pull. Pulled events join their case with a server_seq and never
// enter the outbox.
abstract interface class PulledEventStore {
  Future<int> pullCursor();

  // Stores readable events with their server_seq, keeps the rest raw, and moves the
  // cursor, all in one transaction.
  Future<void> applyPage({
    required List<(CaseEvent, int)> events,
    required List<PulledEvent> raw,
    required int nextCursor,
  });

  // Raw events, oldest server_seq first.
  Future<List<PulledEvent>> rawEvents();

  // Moves raw events that this app version can now read into their cases.
  Future<void> promoteRaw(List<(CaseEvent, int)> events);
}
```

Add to `mobile/packages/fd_application/lib/fd_application.dart`:

```dart
export 'src/sync/ports/pull_gateway.dart';
export 'src/sync/ports/pulled_event_store.dart';
export 'src/sync/use_cases/apply_pulled_events.dart';
```

- [ ] **Step 2: Write the contract suite** — `mobile/packages/fd_port_contracts/lib/src/pulled_event_store_contract.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import 'case_event_store_contract.dart';

typedef PulledUnderTest = ({
  CaseEventStore store,
  EventOutbox outbox,
  PulledEventStore pulled,
});

const _otherDevice = DeviceId('01920000-0000-7000-8000-0000000000d2');

// An event another device wrote, as pull delivers it.
CaseEvent contractForeignEvent(CaseId caseId, int deviceSeq) => CaseEvent.create(
  eventId: EventId(
    '01920000-0000-7000-8000-0000000f${deviceSeq.toString().padLeft(4, '0')}',
  ),
  caseId: caseId,
  profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
  organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: _otherDevice,
  deviceSeq: deviceSeq,
  type: CaseEventType.evidenceAdded,
  deviceTime: DateTime.utc(2026, 9, 28, 7),
  contentVersion: 'fixture-rice@0.1.0',
  payload: const {'evidence_type': 'leaf_closeup'},
);

PulledEvent _raw(int serverSeq) => PulledEvent(
  serverSeq: serverSeq,
  json: {'event_id': 'x$serverSeq', 'type': 'crop_photo_graded', 'server_seq': serverSeq},
);

void pulledEventStoreContract(
  String name,
  Future<PulledUnderTest> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the PulledEventStore contract', () {
    late PulledUnderTest s;

    setUp(() async => s = await create());
    if (dispose != null) tearDown(dispose);

    List<EventId> ids(List<CaseEvent> events) => [for (final e in events) e.eventId];

    test('a new store pulls from cursor 0', () async {
      expect(await s.pulled.pullCursor(), 0);
    });

    test('pulled events join their case by server_seq and are never pending', () async {
      final [own] = await s.store.append([
        contractDraft(contractCaseA, const CaseOpened(cropId: 'rice', unionId: 'u1')),
      ]);
      final first = contractForeignEvent(contractCaseA, 1);
      final second = contractForeignEvent(contractCaseA, 2);

      await s.pulled.applyPage(
        events: [(second, 11), (first, 10)],
        raw: const [],
        nextCursor: 11,
      );

      expect(
        ids(await s.store.eventsFor(contractCaseA)),
        [first.eventId, second.eventId, own.eventId],
      );
      expect(ids(await s.outbox.pending(limit: 10)), [own.eventId]);
      expect(await s.pulled.pullCursor(), 11);
    });

    test('applying the same page twice stores each event once', () async {
      final event = contractForeignEvent(contractCaseA, 1);

      for (var i = 0; i < 2; i++) {
        await s.pulled.applyPage(events: [(event, 10)], raw: const [], nextCursor: 10);
      }

      expect(await s.store.eventsFor(contractCaseA), hasLength(1));
    });

    test('raw events are kept oldest first and the cursor still moves', () async {
      await s.pulled.applyPage(events: const [], raw: [_raw(13), _raw(12)], nextCursor: 13);

      expect([for (final r in await s.pulled.rawEvents()) r.serverSeq], [12, 13]);
      expect(await s.pulled.pullCursor(), 13);
    });

    test('promoteRaw moves an event from raw into its case', () async {
      final event = contractForeignEvent(contractCaseA, 1);
      await s.pulled.applyPage(
        events: const [],
        raw: [PulledEvent(serverSeq: 10, json: event.toEnvelopeJson())],
        nextCursor: 10,
      );

      await s.pulled.promoteRaw([(event, 10)]);

      expect(await s.pulled.rawEvents(), isEmpty);
      expect(ids(await s.store.eventsFor(contractCaseA)), [event.eventId]);
    });
  });
}
```

Add `export 'src/pulled_event_store_contract.dart';` to `mobile/packages/fd_port_contracts/lib/fd_port_contracts.dart`.

Append to `main()` in `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`:

```dart
  pulledEventStoreContract('InMemoryCaseEventStore', () async {
    final store = InMemoryCaseEventStore();
    return (store: store, outbox: store, pulled: store);
  });
```

Run: `cd mobile/packages/fd_port_contracts && fvm dart test`
Expected: compile error: `'InMemoryCaseEventStore' can't be assigned to 'PulledEventStore'`.

- [ ] **Step 3: Make the in-memory store a `PulledEventStore`** — `mobile/packages/fd_application/lib/src/testing/in_memory.dart`

Add the imports `import '../sync/ports/pull_gateway.dart';` and `import '../sync/ports/pulled_event_store.dart';`. Change the class line to:

```dart
final class InMemoryCaseEventStore
    implements CaseEventStore, EventOutbox, PulledEventStore {
```

Replace `eventsFor` so synced events order by `server_seq` (the contract's ordering rule):

```dart
  @override
  Future<List<CaseEvent>> eventsFor(CaseId caseId) async => orderForProjection([
    for (final e in _events)
      if (e.caseId == caseId) e,
  ], (e) => EventOrderKey(
    eventId: e.eventId,
    deviceSeq: e.deviceSeq,
    serverSeq: _serverSeqs[e.eventId],
  ));
```

and add these fields and methods:

```dart
  final _raw = <int, PulledEvent>{};
  var _pullCursor = 0;

  @override
  Future<int> pullCursor() async => _pullCursor;

  @override
  Future<void> applyPage({
    required List<(CaseEvent, int)> events,
    required List<PulledEvent> raw,
    required int nextCursor,
  }) async {
    _storePulled(events);
    for (final r in raw) {
      _raw[r.serverSeq] = r;
    }
    _pullCursor = nextCursor;
  }

  @override
  Future<List<PulledEvent>> rawEvents() async => [
    for (final seq in _raw.keys.toList()..sort()) _raw[seq]!,
  ];

  @override
  Future<void> promoteRaw(List<(CaseEvent, int)> events) async {
    _storePulled(events);
    for (final (_, seq) in events) {
      _raw.remove(seq);
    }
  }

  void _storePulled(List<(CaseEvent, int)> events) {
    for (final (event, serverSeq) in events) {
      if (!_events.any((e) => e.eventId == event.eventId)) _events.add(event);
      _serverSeqs[event.eventId] = serverSeq;
    }
  }
```

Pulled events carry a `server_seq`, so `pending` already skips them.

Run: `cd mobile/packages/fd_port_contracts && fvm dart test`
Expected: all pass (6 store + 5 pulled contract tests).

- [ ] **Step 4: Write the failing use-case tests**

Append to `mobile/packages/fd_application/test/support/fakes.dart`:

```dart
// Serves the given pages in order and remembers each requested cursor.
final class FakePullGateway implements PullGateway {
  FakePullGateway(this.pages);

  final List<PullPage> pages;
  final cursors = <int>[];
  Object? failure;

  @override
  Future<PullPage> pull({required int cursor, required int limit}) async {
    cursors.add(cursor);
    if (failure case final error?) throw error;
    return pages.removeAt(0);
  }
}
```

`mobile/packages/fd_application/test/sync/apply_pulled_events_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');

// An event from another device, as pull delivers it; `type` can be overridden to one
// this app can't read.
PulledEvent pulled(int serverSeq, {int deviceSeq = 1, String? type}) {
  final event = CaseEvent.create(
    eventId: EventId(
      '01920000-0000-7000-8000-${serverSeq.toString().padLeft(12, '0')}',
    ),
    caseId: caseId,
    profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
    organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
    deviceId: const DeviceId('01920000-0000-7000-8000-0000000000d2'),
    deviceSeq: deviceSeq,
    type: CaseEventType.caseOpened,
    deviceTime: DateTime.utc(2026, 9, 28, 7),
    contentVersion: 'fixture-rice@0.1.0',
    payload: const {'crop_id': 'rice', 'union_id': 'u1'},
  );
  return PulledEvent(
    serverSeq: serverSeq,
    json: {
      ...event.toEnvelopeJson(),
      'type': type ?? 'case_opened',
      'server_seq': serverSeq,
      'received_at': '2026-09-28T08:00:00.000Z',
    },
  );
}

PullPage page(List<PulledEvent> events, {required int next, bool more = false}) =>
    PullPage(
      events: events,
      nextCursor: next,
      hasMore: more,
      serverTime: DateTime.utc(2026, 9, 28, 8),
    );

void main() {
  late InMemoryCaseEventStore store;

  setUp(() => store = InMemoryCaseEventStore());

  test('pages until the server has no more, storing events and moving the cursor', () async {
    final gateway = FakePullGateway([
      page([pulled(10)], next: 10, more: true),
      page([pulled(11, deviceSeq: 2)], next: 11),
    ]);

    final outcome = await ApplyPulledEvents(gateway: gateway, store: store)();

    expect(
      outcome,
      isA<PulledUpToDate>()
          .having((o) => o.stored, 'stored', 2)
          .having((o) => o.serverTime, 'serverTime', DateTime.utc(2026, 9, 28, 8)),
    );
    expect(gateway.cursors, [0, 10]);
    expect(await store.pullCursor(), 11);
    expect(await store.eventsFor(caseId), hasLength(2));
    expect(await store.pending(limit: 10), isEmpty);
  });

  test('types this app cannot read are kept raw, and the cursor still moves', () async {
    final gateway = FakePullGateway([
      page([
        pulled(10, type: 'crop_photo_graded'),
        pulled(11, deviceSeq: 2, type: 'escalation_responded'),
      ], next: 11),
    ]);

    final outcome = await ApplyPulledEvents(gateway: gateway, store: store)();

    expect(outcome, isA<PulledUpToDate>().having((o) => o.keptRaw, 'keptRaw', 2));
    expect([for (final r in await store.rawEvents()) r.serverSeq], [10, 11]);
    expect(await store.eventsFor(caseId), isEmpty);
    expect(await store.pullCursor(), 11);
  });

  test('a failed pull reports it and keeps the cursor', () async {
    final gateway = FakePullGateway([])..failure = const SyncFailure('offline');

    final outcome = await ApplyPulledEvents(gateway: gateway, store: store)();

    expect(outcome, isA<PullUnavailable>());
    expect(await store.pullCursor(), 0);
  });

  test('retryRaw promotes raw events this version can read', () async {
    await store.applyPage(events: const [], raw: [pulled(10)], nextCursor: 10);

    final promoted = await ApplyPulledEvents(
      gateway: FakePullGateway([]),
      store: store,
    ).retryRaw();

    expect(promoted, 1);
    expect(await store.rawEvents(), isEmpty);
    expect(await store.eventsFor(caseId), hasLength(1));
  });
}
```

Run: `cd mobile/packages/fd_application && fvm dart test test/sync/apply_pulled_events_test.dart`
Expected: compile error `Undefined name 'ApplyPulledEvents'`.

- [ ] **Step 5: Write the use case** — `mobile/packages/fd_application/lib/src/sync/use_cases/apply_pulled_events.dart`

```dart
import 'package:fd_domain/fd_domain.dart';

import '../ports/pull_gateway.dart';
import '../ports/pulled_event_store.dart';
import '../ports/sync_gateway.dart';

sealed class PullOutcome {
  const PullOutcome();
}

final class PulledUpToDate extends PullOutcome {
  const PulledUpToDate({
    required this.stored,
    required this.keptRaw,
    required this.serverTime,
  });

  final int stored;
  final int keptRaw;

  // Null when no page came back; otherwise the last page's, for clock-offset correction.
  final DateTime? serverTime;
}

final class PullUnavailable extends PullOutcome {
  const PullUnavailable(this.message);

  final String message;
}

// Pulls pages after the stored cursor until the server has no more (amendment-01 rev 2
// §3.3). Readable events join their cases; anything else is kept raw, so one unreadable
// event never stops the cursor.
final class ApplyPulledEvents {
  const ApplyPulledEvents({
    required this.gateway,
    required this.store,
    this.pageSize = 200,
    this.maxPages = 50,
  }) : assert(pageSize > 0 && pageSize <= 500);

  final PullGateway gateway;
  final PulledEventStore store;
  final int pageSize;

  // Caps one sync run; the next run carries on from the stored cursor.
  final int maxPages;

  Future<PullOutcome> call() async {
    var cursor = await store.pullCursor();
    var stored = 0;
    var keptRaw = 0;
    DateTime? serverTime;
    for (var n = 0; n < maxPages; n++) {
      final PullPage page;
      try {
        page = await gateway.pull(cursor: cursor, limit: pageSize);
      } on SyncFailure catch (failure) {
        return PullUnavailable(failure.message);
      }
      final (events, raw) = _read(page.events);
      await store.applyPage(events: events, raw: raw, nextCursor: page.nextCursor);
      stored += events.length;
      keptRaw += raw.length;
      serverTime = page.serverTime;
      cursor = page.nextCursor;
      if (!page.hasMore) break;
    }
    return PulledUpToDate(stored: stored, keptRaw: keptRaw, serverTime: serverTime);
  }

  // Run after an app upgrade: raw events this version can read join their cases.
  Future<int> retryRaw() async {
    final (events, _) = _read(await store.rawEvents());
    if (events.isNotEmpty) await store.promoteRaw(events);
    return events.length;
  }

  static (List<(CaseEvent, int)>, List<PulledEvent>) _read(List<PulledEvent> pulled) {
    final events = <(CaseEvent, int)>[];
    final raw = <PulledEvent>[];
    for (final p in pulled) {
      try {
        events.add((CaseEvent.fromJson(p.json), p.serverSeq));
      } catch (_) {
        // Unknown type, a server-authored type (Phase 2), or a shape this version can't
        // read: whatever the reason, keep it for later.
        raw.add(p);
      }
    }
    return (events, raw);
  }
}
```

Run: `cd mobile/packages/fd_application && fvm dart test`
Expected: all pass.

- [ ] **Step 6: Write the failing adapter tests**

In `mobile/packages/fd_data/test/db/drift_case_event_store_test.dart`, add inside `main()` after the first contract call:

```dart
  late FasolDatabase pulledDb;

  pulledEventStoreContract('DriftCaseEventStore', () async {
    pulledDb = FasolDatabase.memory();
    final store = DriftCaseEventStore(pulledDb);
    return (store: store, outbox: store, pulled: store);
  }, dispose: () => pulledDb.close());
```

`mobile/packages/fd_data/test/sync/pull_client_test.dart`:

```dart
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _fixtures = '../../../contracts/fixtures/v1';

void main() {
  test('gets the page after the cursor and parses the contract response', () async {
    late http.Request sent;
    final client = SyncPullClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response(
          File('$_fixtures/pull-response/valid/one_event.json').readAsStringSync(),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final page = await client.pull(cursor: 41, limit: 200);

    expect((sent.method, sent.url.path), ('GET', '/v1/sync/pull'));
    expect(sent.url.queryParameters, {'cursor': '41', 'limit': '200'});
    expect(page.events.single.serverSeq, 42);
    expect(
      CaseEvent.fromJson(page.events.single.json).payloadSha256,
      'baf27153e160b346a8f97d85aefc093c7da298ac00feccd98a090bc8e8f3b9f2',
    );
    expect((page.nextCursor, page.hasMore), (42, false));
    expect(page.serverTime, DateTime.utc(2026, 9, 28, 8));
  });

  test('a non-200 answer is a SyncPullException, which is a SyncFailure', () async {
    final client = SyncPullClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient((_) async => http.Response('expired', 401)),
    );

    await expectLater(
      client.pull(cursor: 0, limit: 200),
      throwsA(
        isA<SyncPullException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e, 'is a SyncFailure', isA<SyncFailure>()),
      ),
    );
  });

  test('a network error is a SyncFailure', () async {
    final client = SyncPullClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient((_) async => throw http.ClientException('down')),
    );

    await expectLater(client.pull(cursor: 0, limit: 200), throwsA(isA<SyncFailure>()));
  });
}
```

Run: `cd mobile/packages/fd_data && fvm dart test test/db test/sync/pull_client_test.dart`
Expected: compile errors: `DriftCaseEventStore` isn't a `PulledEventStore`; `Undefined name 'SyncPullClient'`.

- [ ] **Step 7: Implement them**

In `mobile/packages/fd_data/lib/src/db/fasol_database.dart`, add this statement to the end of `_schemaV1`:

```dart
    '''
    CREATE TABLE pulled_raw (
      server_seq INTEGER PRIMARY KEY,
      json       TEXT NOT NULL
    ) STRICT
    ''',
```

In `mobile/packages/fd_data/lib/src/db/drift_case_event_store.dart`, change the class line to `final class DriftCaseEventStore implements CaseEventStore, EventOutbox, PulledEventStore {` and add:

```dart
  @override
  Future<int> pullCursor() async {
    final row = await _db
        .customSelect("SELECT value FROM meta WHERE key = 'pull_cursor'")
        .getSingleOrNull();
    return row == null ? 0 : int.parse(row.read<String>('value'));
  }

  @override
  Future<void> applyPage({
    required List<(CaseEvent, int)> events,
    required List<PulledEvent> raw,
    required int nextCursor,
  }) => _db.transaction(() async {
    await _storePulled(events);
    for (final r in raw) {
      await _db.customStatement(
        'INSERT OR REPLACE INTO pulled_raw (server_seq, json) VALUES (?, ?)',
        [r.serverSeq, jsonEncode(r.json)],
      );
    }
    await _db.customStatement(
      "INSERT INTO meta (key, value) VALUES ('pull_cursor', ?) "
      'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
      ['$nextCursor'],
    );
  });

  @override
  Future<List<PulledEvent>> rawEvents() async {
    final rows = await _db
        .customSelect('SELECT server_seq, json FROM pulled_raw ORDER BY server_seq')
        .get();
    return [
      for (final row in rows)
        PulledEvent(
          serverSeq: row.read<int>('server_seq'),
          json: jsonDecode(row.read<String>('json')) as Map<String, Object?>,
        ),
    ];
  }

  @override
  Future<void> promoteRaw(List<(CaseEvent, int)> events) =>
      _db.transaction(() async {
        await _storePulled(events);
        for (final (_, serverSeq) in events) {
          await _db.customStatement(
            'DELETE FROM pulled_raw WHERE server_seq = ?',
            [serverSeq],
          );
        }
      });

  // Stores the clean envelope; server_seq and received_at live beside it.
  Future<void> _storePulled(List<(CaseEvent, int)> events) async {
    for (final (event, serverSeq) in events) {
      await _db.customStatement(
        'INSERT INTO case_events '
        '(event_id, case_id, device_id, device_seq, server_seq, envelope) '
        'VALUES (?, ?, ?, ?, ?, ?) '
        'ON CONFLICT (event_id) DO UPDATE SET server_seq = excluded.server_seq',
        [
          event.eventId,
          event.caseId,
          event.deviceId,
          event.deviceSeq,
          serverSeq,
          jsonEncode(event.toEnvelopeJson()),
        ],
      );
    }
  }
```

`mobile/packages/fd_data/lib/src/sync/pull_client.dart`:

```dart
import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:http/http.dart' as http;

final class SyncPullException extends SyncFailure {
  SyncPullException(this.statusCode, this.body) : super('HTTP $statusCode: $body');

  final int statusCode;
  final String body;
}

// GET /v1/sync/pull (contracts/sync/v1/pull-response.schema.json).
final class SyncPullClient implements PullGateway {
  SyncPullClient({
    required this.baseUrl,
    required http.Client httpClient,
    Map<String, String> authHeaders = const {},
  }) : _http = httpClient,
       _authHeaders = Map.unmodifiable(authHeaders);

  final Uri baseUrl;
  final http.Client _http;
  final Map<String, String> _authHeaders;

  @override
  Future<PullPage> pull({required int cursor, required int limit}) async {
    final http.Response response;
    try {
      response = await _http.get(
        baseUrl
            .resolve('/v1/sync/pull')
            .replace(queryParameters: {'cursor': '$cursor', 'limit': '$limit'}),
        headers: _authHeaders,
      );
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode != 200) {
      throw SyncPullException(response.statusCode, text);
    }
    final json = jsonDecode(text) as Map<String, Object?>;
    return PullPage(
      events: [
        for (final e in (json['events']! as List).cast<Map<String, Object?>>())
          PulledEvent(serverSeq: e['server_seq']! as int, json: e),
      ],
      nextCursor: json['next_cursor']! as int,
      hasMore: json['has_more']! as bool,
      serverTime: DateTime.parse(json['server_time']! as String),
    );
  }
}
```

Add `export 'src/sync/pull_client.dart';` to `mobile/packages/fd_data/lib/fd_data.dart`.

- [ ] **Step 8: Run every mobile suite and the layer check, then commit**

Run: `cd mobile && fvm dart format . && fvm flutter analyze packages apps tool test && fvm dart run tool/check_layers.dart && for p in packages/*; do find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue; (cd "$p" && fvm dart test -x integration) || exit 1; done`
Expected: `No issues found!`, `check_layers: OK`, every package passes.

```bash
git add mobile/packages/fd_application mobile/packages/fd_port_contracts mobile/packages/fd_data
git commit -m "feat(data): pull client, ApplyPulledEvents and pulled-event storage with raw fallback"
```

---

### Task 8: consent model — frozen payloads, withdrawal wins, `RecordConsent`

Plan §2.2 "consent P1 model, P3 UI"; global constraint "consent per farmer profile, append-only, revocation always wins". Consent events form one stream per profile whose `case_id` is the `profile_id`. A withdrawal is final for the profile (decision P1a-4). The rule is order-free, so no clock skew or sync order can bring consent back.

**Files:**
- Create:
  - `contracts/events/v1/payloads/{consent_granted,consent_withdrawn}.schema.json`
  - `contracts/fixtures/v1/events/valid/{consent_granted,consent_withdrawn}.json`
  - `backend/tests/contracts/test_payload_schemas.py`
  - `mobile/packages/fd_domain/lib/src/consent/consent.dart`
  - `mobile/packages/fd_application/lib/src/profiles/use_cases/record_consent.dart`
- Modify:
  - `contracts/README.md`
  - `mobile/packages/fd_domain/lib/{fd_domain.dart,src/events/case_payload.dart,src/events/event_codec.dart,src/cases/case_decider.dart}`
  - `mobile/packages/fd_application/lib/fd_application.dart`
- Test:
  - `mobile/packages/fd_domain/test/{consent/consent_test.dart,events/event_codec_test.dart}`
  - `mobile/packages/fd_application/test/profiles/record_consent_test.dart`

**Interfaces:**
- Consumes: `CaseEventStore`, `EventDraft`, `AgronomyRules.activeVersion`, `Clock`, `IdGenerator`, `DeviceContext` (`fd_application`); `EventCodec`, `CasePayload` (`fd_domain`).
- Produces:
  - Contract: `consent_granted` payload `{"consent_text_version": string}`; `consent_withdrawn` payload `{}`; consent events have `case_id == profile_id`.
  - `fd_domain`: `ConsentGranted({required String consentTextVersion})`, `ConsentWithdrawn()` (typed `CasePayload`s); `enum ConsentStatus { none, granted, withdrawn }`; `GrantConsent({required String consentTextVersion})`, `WithdrawConsent()` (`sealed class ConsentCommand`); `enum ConsentRejection { withdrawnIsFinal, alreadyGranted, notGranted, alreadyWithdrawn }`; `ConsentAccepted(CasePayload event)`, `ConsentRejected(ConsentRejection reason)`; `ConsentRules.statusOf(Iterable<CasePayload>)`, `ConsentRules.decide(ConsentCommand, ConsentStatus)`
  - `fd_application`: `RecordConsent({store, rules, clock, ids, device, codec})` with `call({required ProfileId profileId, required ConsentCommand command}) -> Future<ConsentOutcome>`; `ConsentRecorded(CaseEvent event, ConsentStatus status)`, `ConsentCommandRejected(ConsentRejection reason)`

- [ ] **Step 1: Freeze the consent payloads in the contract**

`contracts/events/v1/payloads/consent_granted.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:consent_granted",
  "title": "consent_granted payload, v1",
  "description": "case_id equals profile_id: one consent stream per farmer profile.",
  "type": "object",
  "additionalProperties": false,
  "required": ["consent_text_version"],
  "properties": {
    "consent_text_version": { "type": "string", "minLength": 1, "maxLength": 64 }
  }
}
```

`contracts/events/v1/payloads/consent_withdrawn.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:consent_withdrawn",
  "title": "consent_withdrawn payload, v1",
  "description": "case_id equals profile_id. Final for the profile: a later grant never undoes it.",
  "type": "object",
  "additionalProperties": false,
  "maxProperties": 0
}
```

`contracts/fixtures/v1/events/valid/consent_granted.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000010",
  "case_id": "01920000-0000-7000-8000-0000000000f1",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 2,
  "type": "consent_granted",
  "schema_version": 1,
  "device_time": "2026-09-10T08:01:00.000Z",
  "content_version": "fixture-rice@0.1.0",
  "payload": { "consent_text_version": "bn-2026-09-v1" },
  "payload_sha256": "669ab576b0b226d557b4d850f73cf3ce76df497e2b335fac135ca330f1607065"
}
```

`contracts/fixtures/v1/events/valid/consent_withdrawn.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000011",
  "case_id": "01920000-0000-7000-8000-0000000000f1",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 3,
  "type": "consent_withdrawn",
  "schema_version": 1,
  "device_time": "2026-09-10T08:02:00.000Z",
  "content_version": "fixture-rice@0.1.0",
  "payload": {},
  "payload_sha256": "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a"
}
```

The two hashes are the canonical sha256 of `{"consent_text_version":"bn-2026-09-v1"}` and `{}`.

Append to `contracts/README.md`:

```markdown
- Payload schemas for the event types whose payload is frozen live in
  `events/v1/payloads/<type>.schema.json`. A type without one still has an open payload.
- Consent events (`consent_granted`, `consent_withdrawn`) use `case_id = profile_id`: one consent
  stream per farmer profile. A withdrawal is final for that profile.
```

`backend/tests/contracts/test_payload_schemas.py`:

```python
import json
from pathlib import Path

import pytest
from jsonschema import Draft202012Validator

CONTRACTS = Path(__file__).resolve().parents[3] / "contracts"
PAYLOADS = CONTRACTS / "events/v1/payloads"
EVENTS = sorted((CONTRACTS / "fixtures/v1/events/valid").glob("*.json"))


@pytest.mark.parametrize("path", sorted(PAYLOADS.glob("*.schema.json")), ids=lambda p: p.name)
def test_payload_schemas_are_well_formed(path):
    Draft202012Validator.check_schema(json.loads(path.read_text()))


@pytest.mark.parametrize("path", EVENTS, ids=lambda p: p.name)
def test_valid_event_payloads_pass_their_frozen_payload_schema(path):
    event = json.loads(path.read_text())
    schema = PAYLOADS / f"{event['type']}.schema.json"
    if not schema.exists():
        pytest.skip(f"{event['type']} payload not frozen yet")
    errors = list(Draft202012Validator(json.loads(schema.read_text())).iter_errors(event["payload"]))
    assert not errors, errors[0].message


@pytest.mark.parametrize("path", EVENTS, ids=lambda p: p.name)
def test_consent_events_use_the_profile_as_their_stream(path):
    event = json.loads(path.read_text())
    if event["type"].startswith("consent_"):
        assert event["case_id"] == event["profile_id"]
```

Run: `cd backend && uv run pytest tests/contracts tests/cases/api/test_schemas.py -q` and `cd mobile/packages/fd_domain && fvm dart test test/events`
Expected: all pass. The existing Dart and Python fixture suites pick up the two new valid events and confirm their hashes.

Commit this step on its own, so Task 9 can start:

```bash
git add contracts/events/v1/payloads contracts/fixtures/v1/events/valid/consent_granted.json \
  contracts/fixtures/v1/events/valid/consent_withdrawn.json contracts/README.md \
  backend/tests/contracts/test_payload_schemas.py
git commit -m "feat(contracts): freeze consent_granted and consent_withdrawn payloads"
```

- [ ] **Step 2: Write the failing domain tests**

`mobile/packages/fd_domain/test/consent/consent_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const granted = ConsentGranted(consentTextVersion: 'bn-2026-09-v1');
const withdrawn = ConsentWithdrawn();

void main() {
  group('statusOf', () {
    test('no consent events means none', () {
      expect(ConsentRules.statusOf(const []), ConsentStatus.none);
    });

    test('a grant means granted', () {
      expect(ConsentRules.statusOf(const [granted]), ConsentStatus.granted);
    });

    test('a withdrawal wins in any order, and a later grant never undoes it', () {
      expect(ConsentRules.statusOf(const [granted, withdrawn]), ConsentStatus.withdrawn);
      expect(ConsentRules.statusOf(const [withdrawn, granted]), ConsentStatus.withdrawn);
      expect(
        ConsentRules.statusOf(const [granted, withdrawn, granted]),
        ConsentStatus.withdrawn,
      );
    });

    test('other payloads in the stream are ignored', () {
      expect(
        ConsentRules.statusOf(const [CaseOpened(cropId: 'rice', unionId: 'u1'), granted]),
        ConsentStatus.granted,
      );
    });
  });

  group('decide', () {
    const grant = GrantConsent(consentTextVersion: 'bn-2026-09-v1');
    const withdraw = WithdrawConsent();

    test('a first grant is accepted', () {
      expect(
        ConsentRules.decide(grant, ConsentStatus.none),
        isA<ConsentAccepted>().having((a) => a.event, 'event', granted),
      );
    });

    test('a granted profile can withdraw', () {
      expect(
        ConsentRules.decide(withdraw, ConsentStatus.granted),
        isA<ConsentAccepted>().having((a) => a.event, 'event', withdrawn),
      );
    });

    test('everything else is rejected with its reason', () {
      final cases = {
        (grant, ConsentStatus.granted): ConsentRejection.alreadyGranted,
        (grant, ConsentStatus.withdrawn): ConsentRejection.withdrawnIsFinal,
        (withdraw, ConsentStatus.none): ConsentRejection.notGranted,
        (withdraw, ConsentStatus.withdrawn): ConsentRejection.alreadyWithdrawn,
      };
      for (final MapEntry(key: (command, status), value: reason) in cases.entries) {
        expect(
          ConsentRules.decide(command, status),
          isA<ConsentRejected>().having((r) => r.reason, 'reason', reason),
          reason: '$command in $status',
        );
      }
    });
  });
}
```

Append to `mobile/packages/fd_domain/test/events/event_codec_test.dart` (add `import 'dart:convert';` and `import 'dart:io';` if missing):

```dart
  test('consent fixtures decode to typed payloads', () {
    CaseEvent fixture(String name) => CaseEvent.fromJson(
      jsonDecode(
        File('../../../contracts/fixtures/v1/events/valid/$name.json').readAsStringSync(),
      ) as Map<String, Object?>,
    );

    expect(
      const EventCodec().decode(fixture('consent_granted')),
      const ConsentGranted(consentTextVersion: 'bn-2026-09-v1'),
    );
    expect(const EventCodec().decode(fixture('consent_withdrawn')), const ConsentWithdrawn());
  });
```

Put that test inside the file's existing `main()`.

Run: `cd mobile/packages/fd_domain && fvm dart test`
Expected: compile errors: `Undefined name 'ConsentGranted'`, `'ConsentRules'`.

- [ ] **Step 3: Add the payloads, the codec cases and the rules**

Append to `mobile/packages/fd_domain/lib/src/events/case_payload.dart`:

```dart
// case_id is the profile_id: one consent stream per profile (contracts/README.md).
final class ConsentGranted extends CasePayload {
  const ConsentGranted({required this.consentTextVersion});

  factory ConsentGranted.fromJson(Map<String, Object?> json) =>
      ConsentGranted(consentTextVersion: _string(json, 'consent_text_version'));

  final String consentTextVersion;

  @override
  CaseEventType get type => CaseEventType.consentGranted;

  @override
  Map<String, Object?> toJson() => {'consent_text_version': consentTextVersion};

  @override
  bool operator ==(Object other) =>
      other is ConsentGranted && other.consentTextVersion == consentTextVersion;

  @override
  int get hashCode => consentTextVersion.hashCode;

  @override
  String toString() => 'ConsentGranted($consentTextVersion)';
}

final class ConsentWithdrawn extends CasePayload {
  const ConsentWithdrawn();

  @override
  CaseEventType get type => CaseEventType.consentWithdrawn;

  @override
  Map<String, Object?> toJson() => {};

  @override
  bool operator ==(Object other) => other is ConsentWithdrawn;

  @override
  int get hashCode => (ConsentWithdrawn).hashCode;

  @override
  String toString() => 'ConsentWithdrawn()';
}
```

In `mobile/packages/fd_domain/lib/src/events/event_codec.dart`, add to the `switch` before `final type => UntypedPayload(type, payload)`:

```dart
      CaseEventType.consentGranted => ConsentGranted.fromJson(payload),
      CaseEventType.consentWithdrawn => const ConsentWithdrawn(),
```

In `mobile/packages/fd_domain/lib/src/cases/case_decider.dart`, `evolve` switches over the sealed `CasePayload`, so it must name the new subclasses. Add before `UntypedPayload() => state,`:

```dart
        ConsentGranted() || ConsentWithdrawn() => state,
```

`mobile/packages/fd_domain/lib/src/consent/consent.dart`:

```dart
import '../events/case_payload.dart';

enum ConsentStatus { none, granted, withdrawn }

sealed class ConsentCommand {
  const ConsentCommand();
}

final class GrantConsent extends ConsentCommand {
  const GrantConsent({required this.consentTextVersion});

  final String consentTextVersion;

  @override
  String toString() => 'GrantConsent($consentTextVersion)';
}

final class WithdrawConsent extends ConsentCommand {
  const WithdrawConsent();

  @override
  String toString() => 'WithdrawConsent()';
}

enum ConsentRejection { withdrawnIsFinal, alreadyGranted, notGranted, alreadyWithdrawn }

sealed class ConsentDecision {
  const ConsentDecision();
}

final class ConsentAccepted extends ConsentDecision {
  const ConsentAccepted(this.event);

  final CasePayload event;
}

final class ConsentRejected extends ConsentDecision {
  const ConsentRejected(this.reason);

  final ConsentRejection reason;
}

// A profile's consent stream. Order-free on purpose: no clock, skew or sync order can
// bring consent back after a withdrawal (plan global constraints; decision P1a-4).
abstract final class ConsentRules {
  static ConsentStatus statusOf(Iterable<CasePayload> events) {
    var granted = false;
    for (final event in events) {
      if (event is ConsentWithdrawn) return ConsentStatus.withdrawn;
      if (event is ConsentGranted) granted = true;
    }
    return granted ? ConsentStatus.granted : ConsentStatus.none;
  }

  static ConsentDecision decide(ConsentCommand command, ConsentStatus status) =>
      switch ((command, status)) {
        (GrantConsent c, ConsentStatus.none) => ConsentAccepted(
          ConsentGranted(consentTextVersion: c.consentTextVersion),
        ),
        (GrantConsent(), ConsentStatus.granted) => const ConsentRejected(
          ConsentRejection.alreadyGranted,
        ),
        (GrantConsent(), ConsentStatus.withdrawn) => const ConsentRejected(
          ConsentRejection.withdrawnIsFinal,
        ),
        (WithdrawConsent(), ConsentStatus.granted) => const ConsentAccepted(
          ConsentWithdrawn(),
        ),
        (WithdrawConsent(), ConsentStatus.none) => const ConsentRejected(
          ConsentRejection.notGranted,
        ),
        (WithdrawConsent(), ConsentStatus.withdrawn) => const ConsentRejected(
          ConsentRejection.alreadyWithdrawn,
        ),
      };
}
```

Add `export 'src/consent/consent.dart';` to `mobile/packages/fd_domain/lib/fd_domain.dart`.

Run: `cd mobile/packages/fd_domain && fvm dart test`
Expected: all pass.

- [ ] **Step 4: Write the failing use-case test** — `mobile/packages/fd_application/test/profiles/record_consent_test.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const pack = 'fixture-rice@0.1.0';
const grant = GrantConsent(consentTextVersion: 'bn-2026-09-v1');

void main() {
  late InMemoryCaseEventStore store;
  late RecordConsent record;

  setUp(() {
    store = InMemoryCaseEventStore();
    record = RecordConsent(
      store: store,
      rules: FakeAgronomyRules(activeVersion: pack, packs: {pack: CaseRules()}),
      clock: FixedClock(DateTime.utc(2026, 9, 28, 8)),
      ids: SequentialIds(),
      device: device,
    );
  });

  test('a grant is written to the profile\'s consent stream and queued for sync', () async {
    final outcome = await record(profileId: profileId, command: grant);

    expect(outcome, isA<ConsentRecorded>().having((o) => o.status, 'status', ConsentStatus.granted));
    final event = (outcome as ConsentRecorded).event;
    expect((event.caseId, event.profileId), (CaseId(profileId), profileId));
    expect(event.type, CaseEventType.consentGranted);
    expect(event.contentVersion, pack);
    expect(await store.pending(limit: 10), hasLength(1));
  });

  test('a withdrawal is recorded and a later grant is refused', () async {
    await record(profileId: profileId, command: grant);

    final withdrawn = await record(profileId: profileId, command: const WithdrawConsent());
    final regrant = await record(profileId: profileId, command: grant);

    expect(
      withdrawn,
      isA<ConsentRecorded>().having((o) => o.status, 'status', ConsentStatus.withdrawn),
    );
    expect(
      regrant,
      isA<ConsentCommandRejected>().having(
        (o) => o.reason,
        'reason',
        ConsentRejection.withdrawnIsFinal,
      ),
    );
    expect(await store.eventsFor(CaseId(profileId)), hasLength(2));
  });
}
```

Run: `cd mobile/packages/fd_application && fvm dart test test/profiles`
Expected: compile error `Undefined name 'RecordConsent'`.

- [ ] **Step 5: Write the use case** — `mobile/packages/fd_application/lib/src/profiles/use_cases/record_consent.dart`

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../cases/ports/case_event_store.dart';
import '../../content/ports/agronomy_rules.dart';
import '../../shared/device_context.dart';
import '../../shared/ports/clock.dart';
import '../../shared/ports/id_generator.dart';

sealed class ConsentOutcome {
  const ConsentOutcome();
}

final class ConsentRecorded extends ConsentOutcome {
  const ConsentRecorded(this.event, this.status);

  final CaseEvent event;
  final ConsentStatus status;
}

final class ConsentCommandRejected extends ConsentOutcome {
  const ConsentCommandRejected(this.reason);

  final ConsentRejection reason;
}

// Appends to a profile's consent stream, whose case_id is the profile_id (decision
// P1a-4). The event syncs through the outbox like any other.
final class RecordConsent {
  const RecordConsent({
    required this.store,
    required this.rules,
    required this.clock,
    required this.ids,
    required this.device,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final AgronomyRules rules;
  final Clock clock;
  final IdGenerator ids;
  final DeviceContext device;
  final EventCodec codec;

  Future<ConsentOutcome> call({
    required ProfileId profileId,
    required ConsentCommand command,
  }) async {
    final stream = CaseId(profileId);
    final events = await store.eventsFor(stream);
    final status = ConsentRules.statusOf([for (final e in events) codec.decode(e)]);
    switch (ConsentRules.decide(command, status)) {
      case ConsentRejected(:final reason):
        return ConsentCommandRejected(reason);
      case ConsentAccepted(:final event):
        final [stored] = await store.append([
          EventDraft(
            eventId: ids.newEventId(),
            caseId: stream,
            profileId: profileId,
            organizationId: device.organizationId,
            deviceId: device.deviceId,
            deviceTime: clock.now(),
            contentVersion: rules.activeVersion,
            payload: event,
          ),
        ]);
        return ConsentRecorded(
          stored,
          event is ConsentWithdrawn ? ConsentStatus.withdrawn : ConsentStatus.granted,
        );
    }
  }
}
```

Add `export 'src/profiles/use_cases/record_consent.dart';` to `mobile/packages/fd_application/lib/fd_application.dart`.

- [ ] **Step 6: Run every mobile suite and the layer check, then commit**

Run: `cd mobile && fvm dart format . && fvm flutter analyze packages apps tool test && fvm dart run tool/check_layers.dart && for p in packages/*; do find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue; (cd "$p" && fvm dart test -x integration) || exit 1; done`
Expected: `No issues found!`, `check_layers: OK`, every package passes.

```bash
git add mobile/packages/fd_domain mobile/packages/fd_application
git commit -m "feat(domain): consent stream per profile where withdrawal is final, and RecordConsent"
```

---

### Task 10: the arq worker that dispatches the outbox

> **Order:** Task 10 comes before Task 9 on the backend track. Task 9 adds the first real subscriber to the `build_subscribers` this task creates.

Amendment-01 §4.3, "as built in Task 5": `dispatch_pending` exists, and "the arq job that calls it is added in Phase 1, together with the worker process". The worker runs the dispatcher as `fasol_worker` every 5 seconds. Subscribers open their own `org_session` as the app role.

**Files:**
- Create: `backend/src/fasol_api/worker.py`
- Modify:
  - `backend/src/fasol_api/main.py` (`build_subscribers`)
  - `backend/src/fasol_api/shared/infrastructure/settings.py` (`redis_url`)
  - `backend/pyproject.toml` (`arq`; `fasol_api.worker` in the shared-forbidden contract)
  - `infra/.env.example`, `Makefile`
- Test: `backend/tests/test_worker.py`

**Interfaces:**
- Consumes: `dispatch_pending(factory, subscribers, *, limit)` (Phase 0 Task 5); `Settings.worker_database_url`, `Settings.database_url`.
- Produces:
  - `fasol_api.main.build_subscribers(session_factory) -> Mapping[str, Sequence[Subscriber]]`, keyed by topic (`<module>.<event_name>`)
  - `fasol_api.worker`: `startup(ctx)`, `shutdown(ctx)`, `dispatch_outbox(ctx) -> int`, `BATCH = 500`, `WorkerSettings` (cron every 5 s and at startup)
  - `Settings.redis_url = "redis://localhost:6379/0"`; `make worker`

- [ ] **Step 1: Add the dependency and the setting**

```bash
cd backend && uv add arq==0.28.0
```

In `backend/src/fasol_api/shared/infrastructure/settings.py`, add below `worker_database_url`:

```python
    redis_url: str = "redis://localhost:6379/0"
```

Append to `infra/.env.example`:

```
FASOL_REDIS_URL="redis://localhost:6379/0"
```

- [ ] **Step 2: Write the failing tests** — `backend/tests/test_worker.py`

```python
import re

from fasol_api import worker
from fasol_api.main import build_subscribers


def test_the_outbox_is_dispatched_every_five_seconds_and_at_startup():
    [job] = worker.WorkerSettings.cron_jobs
    assert job.coroutine is worker.dispatch_outbox
    assert job.second == set(range(0, 60, 5))
    assert job.run_at_startup is True


async def test_dispatch_outbox_hands_the_worker_factory_and_subscribers_on(monkeypatch):
    calls = []

    async def fake_dispatch(factory, subscribers, *, limit=None):
        calls.append((factory, subscribers, limit))
        return 3

    monkeypatch.setattr(worker, "dispatch_pending", fake_dispatch)
    ctx = {"worker_factory": object(), "subscribers": {}}

    assert await worker.dispatch_outbox(ctx) == 3
    assert calls == [(ctx["worker_factory"], {}, worker.BATCH)]


async def test_startup_builds_the_context_and_shutdown_disposes_it():
    ctx = {}
    await worker.startup(ctx)
    assert {"engines", "worker_factory", "subscribers"} <= ctx.keys()
    await worker.shutdown(ctx)


def test_every_subscribed_topic_is_module_dot_event():
    for topic in build_subscribers(None):
        assert re.fullmatch(r"[a-z][a-z0-9_]*\.[a-z][a-z0-9_]*", topic)
```

Run: `cd backend && uv run pytest tests/test_worker.py -q`
Expected: `ImportError: cannot import name 'worker' from 'fasol_api'`.

- [ ] **Step 3: Add the subscriber registry** — in `backend/src/fasol_api/main.py`

Add `from collections.abc import AsyncIterator, Mapping, Sequence` (replacing the `AsyncIterator` import), `from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine` (replacing the sqlalchemy import), `from fasol_api.shared.messaging.events import Subscriber`, and above `create_app`:

```python
def build_subscribers(
    session_factory: async_sessionmaker[AsyncSession] | None,
) -> Mapping[str, Sequence[Subscriber]]:
    """Integration-event subscribers by topic (amendment-01 rev 2 §4.3).

    The worker runs them; each opens its own org_session through session_factory.
    """
    return {}
```

- [ ] **Step 4: Write the worker** — `backend/src/fasol_api/worker.py`

```python
from typing import Any

from arq import cron
from arq.connections import RedisSettings
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.main import build_subscribers
from fasol_api.shared.infrastructure.settings import get_settings
from fasol_api.shared.messaging.dispatcher import dispatch_pending

BATCH = 500


async def startup(ctx: dict[str, Any]) -> None:
    settings = get_settings()
    worker_engine = create_async_engine(settings.worker_database_url)
    app_engine = create_async_engine(settings.database_url)
    ctx["engines"] = [worker_engine, app_engine]
    # The dispatcher reads every organisation's outbox as fasol_worker; subscribers write
    # as the app role inside their own org_session (amendment-01 rev 2 §4.3).
    ctx["worker_factory"] = async_sessionmaker(worker_engine, expire_on_commit=False)
    ctx["subscribers"] = build_subscribers(async_sessionmaker(app_engine, expire_on_commit=False))


async def shutdown(ctx: dict[str, Any]) -> None:
    for engine in ctx.get("engines", []):
        await engine.dispose()


async def dispatch_outbox(ctx: dict[str, Any]) -> int:
    return await dispatch_pending(ctx["worker_factory"], ctx["subscribers"], limit=BATCH)


class WorkerSettings:
    cron_jobs = [cron(dispatch_outbox, second=set(range(0, 60, 5)), run_at_startup=True)]
    on_startup = startup
    on_shutdown = shutdown
    redis_settings = RedisSettings.from_dsn(get_settings().redis_url)
```

In `backend/pyproject.toml`, add `"fasol_api.worker"` to the shared-forbidden contract's `forbidden_modules`.

Append to the `Makefile` (and add `worker` to `.PHONY`):

```make
worker:
	cd backend && uv run arq fasol_api.worker.WorkerSettings
```

- [ ] **Step 5: Run the tests and the layer contracts, then start the worker once**

Run: `cd backend && uv run pytest -q && uv run ruff format . && uv run ruff check . && uv run lint-imports`
Expected: all pass; `Contracts: 4 kept, 0 broken`.

Run: `make up && make worker` for about 10 seconds, then Ctrl-C.
Expected: the log shows `Starting worker for 1 functions: cron:dispatch_outbox`, then at least two `cron:dispatch_outbox` runs, and no errors.

- [ ] **Step 6: Commit**

```bash
git add backend/pyproject.toml backend/uv.lock backend/src/fasol_api/worker.py backend/src/fasol_api/main.py \
  backend/src/fasol_api/shared/infrastructure/settings.py backend/tests/test_worker.py infra/.env.example Makefile
git commit -m "feat(backend): arq worker that dispatches the integration-event outbox every 5 s"
```

---

### Task 9: backend consent module — the ledger, and `consent.withdrawn` published once

Plan §6.2: consent is append-only per profile, and a withdrawal must fan out: hard-delete media (Phase 2), drop out of rollups (Phase 3), revoke dataset rows (Phase 2). Amendment-01 §4.3 names this as the reason for the outbox. This task builds the `consent` rich module. It subscribes to `cases.event_accepted`, keeps a ledger, and publishes `consent.withdrawn` the first time a profile withdraws. The subscribers of `consent.withdrawn` arrive with media deletion in Phase 2. Ingest also rejects a consent event whose `case_id` isn't its `profile_id`.

**Files:**
- Create:
  - `backend/alembic/versions/0006_consent.py`
  - `backend/src/fasol_api/consent/{__init__.py,domain/__init__.py,domain/status.py}`
  - `backend/src/fasol_api/consent/application/{__init__,ports,record_consent_event}.py`
  - `backend/src/fasol_api/consent/infrastructure/{__init__,sql_consent,unit_of_work}.py`
- Modify:
  - `backend/src/fasol_api/cases/domain/events.py` (`is_well_formed`)
  - `backend/src/fasol_api/cases/application/ingest_events.py` (`invalid`)
  - `backend/src/fasol_api/main.py` (`build_subscribers`), `backend/pyproject.toml` (contracts)
- Test:
  - `backend/tests/consent/domain/test_status.py`
  - `backend/tests/consent/application/{conftest,test_record_consent_event}.py`
  - `backend/tests/consent/infrastructure/{test_sql_consent,test_unit_of_work}.py`
  - `backend/tests/consent/test_withdrawal_flow.py`
  - `backend/tests/cases/domain/test_events.py`, `backend/tests/cases/application/test_ingest_events.py`, `backend/tests/test_migration.py`

**Interfaces:**
- Consumes: `EVENT_ACCEPTED = "cases.event_accepted"` and its payload `{event_id, case_id, profile_id, device_id, type, server_seq}` (Phase 0 Task 5); `OutboxMessage`, `IntegrationEvent`, `write_outbox`, `dispatch_pending`; `build_subscribers` (Task 10); the consent contract (Task 8 Step 1).
- Produces:
  - `consent.domain.status`: `ConsentKind = Literal["granted", "withdrawn"]`, `CONSENT_TYPES = {"consent_granted": "granted", "consent_withdrawn": "withdrawn"}`, `is_consented(kinds) -> bool`
  - `consent.application.ports`: `LedgerEntry(event_id, profile_id, kind, server_seq)`, `ConsentLedger` (`add(entry) -> bool`, `kinds_for(profile_id) -> list[ConsentKind]`), `ConsentUnitOfWork`, `ConsentUnitOfWorkFactory`
  - `consent.application.record_consent_event`: `CONSENT_WITHDRAWN = "consent.withdrawn"`, `RecordConsentEvent(uow_factory=)` — an async subscriber `(OutboxMessage) -> None`
  - Integration event `consent.withdrawn` with payload `{"profile_id": "<uuid>"}` only
  - `CaseEventRecord.is_well_formed() -> bool`; ingest rejects a malformed record as `invalid`, not retryable
  - Postgres: `consent.ledger(event_id PK, organization_id, profile_id, kind, server_seq, recorded_at)`, RLS forced

- [ ] **Step 1: Write the failing domain tests**

`backend/tests/consent/domain/test_status.py`:

```python
from fasol_api.consent.domain.status import CONSENT_TYPES, is_consented


def test_only_a_grant_without_any_withdrawal_is_consent():
    assert is_consented(["granted"])
    assert not is_consented([])
    assert not is_consented(["withdrawn"])


def test_a_withdrawal_is_final_in_any_order():
    assert not is_consented(["granted", "withdrawn"])
    assert not is_consented(["withdrawn", "granted"])
    assert not is_consented(["granted", "withdrawn", "granted"])


def test_the_wire_types_map_to_kinds():
    assert CONSENT_TYPES == {"consent_granted": "granted", "consent_withdrawn": "withdrawn"}
```

Append to `backend/tests/cases/domain/test_events.py` (add `from dataclasses import replace` and `from fasol_api.shared.domain.ids import CaseId` if they aren't imported yet):

```python
def test_a_consent_event_must_use_its_profile_as_its_stream(make_record):
    record = replace(make_record(1), type="consent_granted")
    assert not record.is_well_formed()
    assert replace(record, case_id=CaseId(record.profile_id)).is_well_formed()


def test_other_events_are_well_formed_with_any_case(make_record):
    assert make_record(1).is_well_formed()
```

Append to `backend/tests/cases/application/test_ingest_events.py`:

```python
async def test_a_consent_event_outside_its_profile_stream_is_invalid(ingest, principal, make_record):
    record = replace(make_record(1), type="consent_withdrawn", payload={})

    result = await ingest(principal, [record])

    assert [(r.reason, r.retryable) for r in result.rejected] == [("invalid", False)]
```

Run: `cd backend && uv run pytest tests/consent tests/cases -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.consent'` and `AttributeError: 'CaseEventRecord' object has no attribute 'is_well_formed'`.

- [ ] **Step 2: Write the domain, and reject malformed consent events on ingest**

`backend/src/fasol_api/consent/__init__.py` and `backend/src/fasol_api/consent/domain/__init__.py`: empty.

`backend/src/fasol_api/consent/domain/status.py`:

```python
from collections.abc import Iterable
from typing import Literal

ConsentKind = Literal["granted", "withdrawn"]

CONSENT_TYPES: dict[str, ConsentKind] = {
    "consent_granted": "granted",
    "consent_withdrawn": "withdrawn",
}


def is_consented(kinds: Iterable[ConsentKind]) -> bool:
    """Order-free on purpose: a withdrawal is final for the profile (decision P1a-4)."""
    seen = set(kinds)
    return "granted" in seen and "withdrawn" not in seen
```

In `backend/src/fasol_api/cases/domain/events.py`, add to `CaseEventRecord`:

```python
    def is_well_formed(self) -> bool:
        # Consent events form one stream per profile (contracts/README.md).
        return not self.type.startswith("consent_") or self.case_id == self.profile_id
```

In `backend/src/fasol_api/cases/application/ingest_events.py`, change `RejectReason` to `Literal["conflict", "seq_conflict", "forbidden", "invalid"]`, and in `_ingest_one`, right after the `forbidden` check, add:

```python
    if not event.is_well_formed():
        result.rejected.append(RejectedEvent(event.event_id, "invalid"))
        return
```

Run: `cd backend && uv run pytest tests/consent/domain tests/cases -q`
Expected: all pass.

- [ ] **Step 3: Write the failing subscriber tests**

`backend/tests/consent/application/conftest.py`:

```python
from uuid import uuid4

import pytest

from fasol_api.cases.application.ingest_events import EVENT_ACCEPTED
from fasol_api.consent.application.record_consent_event import RecordConsentEvent
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.messaging.events import OutboxMessage


class FakeLedger:
    def __init__(self) -> None:
        self.entries = {}

    async def add(self, entry):
        if entry.event_id in self.entries:
            return False
        self.entries[entry.event_id] = entry
        return True

    async def kinds_for(self, profile_id):
        return [e.kind for e in self.entries.values() if e.profile_id == profile_id]


class FakeConsentUnitOfWork:
    """Also its own factory: calling it records the organisation it was opened for."""

    def __init__(self) -> None:
        self.ledger = FakeLedger()
        self.published = []
        self.opened_for = []

    def __call__(self, organization_id):
        self.opened_for.append(organization_id)
        return self

    async def __aenter__(self):
        return self

    async def __aexit__(self, exc_type, exc, tb):
        return None

    async def publish(self, event):
        self.published.append(event)


@pytest.fixture
def uow() -> FakeConsentUnitOfWork:
    return FakeConsentUnitOfWork()


@pytest.fixture
def record(uow) -> RecordConsentEvent:
    return RecordConsentEvent(uow_factory=uow)


@pytest.fixture
def org() -> OrganizationId:
    return OrganizationId(uuid4())


@pytest.fixture
def accepted(org):
    """An outbox message for an accepted case event of the given wire type."""
    counter = iter(range(1, 1_000))

    def make(event_type: str, profile_id, event_id=None) -> OutboxMessage:
        n = next(counter)
        return OutboxMessage(
            id=n,
            topic=EVENT_ACCEPTED,
            organization_id=org,
            payload={
                "event_id": str(event_id or uuid4()),
                "case_id": str(profile_id),
                "profile_id": str(profile_id),
                "device_id": str(uuid4()),
                "type": event_type,
                "server_seq": n,
            },
        )

    return make
```

`backend/tests/consent/application/test_record_consent_event.py`:

```python
from uuid import uuid4

from fasol_api.consent.application.record_consent_event import CONSENT_WITHDRAWN


async def test_a_grant_is_recorded_and_publishes_nothing(record, uow, accepted, org):
    profile = uuid4()

    await record(accepted("consent_granted", profile))

    assert [e.kind for e in uow.ledger.entries.values()] == ["granted"]
    assert uow.published == []
    assert uow.opened_for == [org]


async def test_the_first_withdrawal_publishes_consent_withdrawn_with_ids_only(
    record, uow, accepted, org
):
    profile = uuid4()
    await record(accepted("consent_granted", profile))

    await record(accepted("consent_withdrawn", profile))

    [published] = uow.published
    assert (published.topic, published.organization_id) == (CONSENT_WITHDRAWN, org)
    assert published.payload == {"profile_id": str(profile)}


async def test_redelivery_and_a_second_withdrawal_publish_nothing_more(record, uow, accepted):
    profile = uuid4()
    first = accepted("consent_withdrawn", profile)

    await record(first)
    await record(first)
    await record(accepted("consent_withdrawn", profile))

    assert len(uow.published) == 1
    assert len(uow.ledger.entries) == 2


async def test_other_event_types_are_ignored(record, uow, accepted):
    await record(accepted("case_opened", uuid4()))

    assert uow.opened_for == []
```

Run: `cd backend && uv run pytest tests/consent/application -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.consent.application'`.

- [ ] **Step 4: Write the ports and the subscriber**

`backend/src/fasol_api/consent/application/__init__.py`: empty.

`backend/src/fasol_api/consent/application/ports.py`:

```python
from collections.abc import Callable
from dataclasses import dataclass
from typing import Protocol, Self

from fasol_api.consent.domain.status import ConsentKind
from fasol_api.shared.domain.ids import EventId, OrganizationId, ProfileId
from fasol_api.shared.messaging.events import IntegrationEvent


@dataclass(frozen=True)
class LedgerEntry:
    event_id: EventId
    profile_id: ProfileId
    kind: ConsentKind
    server_seq: int


class ConsentLedger(Protocol):
    async def add(self, entry: LedgerEntry) -> bool:
        """False when this event is already recorded: delivery is at least once."""
        ...

    async def kinds_for(self, profile_id: ProfileId) -> list[ConsentKind]: ...


class ConsentUnitOfWork(Protocol):
    """One transaction for one organisation. Events published inside it commit with it."""

    ledger: ConsentLedger

    async def publish(self, event: IntegrationEvent) -> None: ...

    async def __aenter__(self) -> Self: ...

    async def __aexit__(self, exc_type, exc, tb) -> None: ...


ConsentUnitOfWorkFactory = Callable[[OrganizationId], ConsentUnitOfWork]
```

`backend/src/fasol_api/consent/application/record_consent_event.py`:

```python
from uuid import UUID

from fasol_api.consent.application.ports import ConsentUnitOfWorkFactory, LedgerEntry
from fasol_api.consent.domain.status import CONSENT_TYPES
from fasol_api.shared.domain.ids import EventId, ProfileId
from fasol_api.shared.messaging.events import IntegrationEvent, OutboxMessage

CONSENT_WITHDRAWN = "consent.withdrawn"


class RecordConsentEvent:
    """Subscribes to cases.event_accepted and keeps the consent ledger (plan §6.2).

    Idempotent on the event id, because outbox delivery is at least once. Publishes
    consent.withdrawn once per profile: media, rollups and the dataset registry subscribe
    to it (Phases 2–3).
    """

    def __init__(self, *, uow_factory: ConsentUnitOfWorkFactory) -> None:
        self._uow_factory = uow_factory

    async def __call__(self, message: OutboxMessage) -> None:
        kind = CONSENT_TYPES.get(message.payload["type"])
        if kind is None:
            return
        profile_id = ProfileId(UUID(message.payload["profile_id"]))
        entry = LedgerEntry(
            event_id=EventId(UUID(message.payload["event_id"])),
            profile_id=profile_id,
            kind=kind,
            server_seq=message.payload["server_seq"],
        )
        async with self._uow_factory(message.organization_id) as uow:
            already_withdrawn = "withdrawn" in await uow.ledger.kinds_for(profile_id)
            added = await uow.ledger.add(entry)
            if added and kind == "withdrawn" and not already_withdrawn:
                await uow.publish(
                    IntegrationEvent(
                        topic=CONSENT_WITHDRAWN,
                        organization_id=message.organization_id,
                        payload={"profile_id": str(profile_id)},
                    )
                )
```

Run: `cd backend && uv run pytest tests/consent -q`
Expected: all pass.

- [ ] **Step 5: Write the migration, then the failing SQL tests**

`backend/alembic/versions/0006_consent.py`:

```python
"""consent.ledger: every consent event per profile, kept by the consent subscriber

Revision ID: 0006
Revises: 0005
"""

from alembic import op

revision = "0006"
down_revision = "0005"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute("CREATE SCHEMA consent")
    op.execute(
        """
        CREATE TABLE consent.ledger (
            event_id        uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            profile_id      uuid NOT NULL,
            kind            text NOT NULL CHECK (kind IN ('granted', 'withdrawn')),
            server_seq      bigint NOT NULL,
            recorded_at     timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute("CREATE INDEX ledger_profile_idx ON consent.ledger (profile_id)")
    op.execute("ALTER TABLE consent.ledger ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE consent.ledger FORCE ROW LEVEL SECURITY")
    op.execute(f"CREATE POLICY org_isolation ON consent.ledger USING ({_ORG}) WITH CHECK ({_ORG})")
    op.execute("GRANT USAGE ON SCHEMA consent TO fasol_app")
    op.execute("GRANT SELECT, INSERT ON consent.ledger TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA consent CASCADE")
```

Append to `backend/tests/test_migration.py`:

```python
async def test_the_consent_ledger_forces_row_level_security(owner_engine):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = 'consent.ledger'::regclass"
                )
            )
        ).one()
    assert tuple(row) == (True, True)
```

`backend/tests/consent/infrastructure/test_sql_consent.py`:

```python
from uuid import uuid4

import pytest

from fasol_api.consent.application.ports import LedgerEntry
from fasol_api.consent.infrastructure.unit_of_work import SqlConsentUnitOfWork
from fasol_api.shared.domain.ids import EventId, OrganizationId, ProfileId

pytestmark = pytest.mark.integration


async def test_the_ledger_records_each_event_once_per_organisation(session_factory):
    org, profile = OrganizationId(uuid4()), ProfileId(uuid4())
    grant = LedgerEntry(EventId(uuid4()), profile, "granted", 1)
    withdraw = LedgerEntry(EventId(uuid4()), profile, "withdrawn", 2)

    async with SqlConsentUnitOfWork(session_factory, org) as uow:
        assert await uow.ledger.add(grant) is True
        assert await uow.ledger.add(grant) is False
        await uow.ledger.add(withdraw)
        assert sorted(await uow.ledger.kinds_for(profile)) == ["granted", "withdrawn"]

    async with SqlConsentUnitOfWork(session_factory, OrganizationId(uuid4())) as uow:
        assert await uow.ledger.kinds_for(profile) == []
```

`backend/tests/consent/infrastructure/test_unit_of_work.py`:

```python
from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.consent.infrastructure.unit_of_work import SqlConsentUnitOfWork
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.messaging.events import IntegrationEvent

pytestmark = pytest.mark.integration


async def test_published_events_commit_to_the_outbox_with_the_ledger(
    session_factory, worker_factory
):
    org, marker = OrganizationId(uuid4()), str(uuid4())

    async with SqlConsentUnitOfWork(session_factory, org) as uow:
        await uow.publish(
            IntegrationEvent(topic="consent.withdrawn", organization_id=org, payload={"profile_id": marker})
        )

    async with worker_factory() as session:
        count = (
            await session.execute(
                text(
                    "SELECT count(*) FROM messaging.outbox "
                    "WHERE topic = 'consent.withdrawn' AND payload->>'profile_id' = :marker"
                ),
                {"marker": marker},
            )
        ).scalar_one()
    assert count == 1
```

Run: `make migrate && cd backend && uv run pytest tests/consent/infrastructure tests/test_migration.py -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.consent.infrastructure'`.

- [ ] **Step 6: Write the SQL adapters**

`backend/src/fasol_api/consent/infrastructure/__init__.py`: empty.

`backend/src/fasol_api/consent/infrastructure/sql_consent.py`:

```python
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from fasol_api.consent.application.ports import LedgerEntry
from fasol_api.consent.domain.status import ConsentKind
from fasol_api.shared.domain.ids import OrganizationId, ProfileId


class SqlConsentLedger:
    def __init__(self, session: AsyncSession, organization_id: OrganizationId) -> None:
        self._session = session
        self._organization_id = organization_id

    async def add(self, entry: LedgerEntry) -> bool:
        row = (
            await self._session.execute(
                text(
                    "INSERT INTO consent.ledger "
                    "(event_id, organization_id, profile_id, kind, server_seq) "
                    "VALUES (:event_id, :org, :profile_id, :kind, :server_seq) "
                    "ON CONFLICT (event_id) DO NOTHING RETURNING 1"
                ),
                {
                    "event_id": entry.event_id,
                    "org": self._organization_id,
                    "profile_id": entry.profile_id,
                    "kind": entry.kind,
                    "server_seq": entry.server_seq,
                },
            )
        ).scalar_one_or_none()
        return row is not None

    async def kinds_for(self, profile_id: ProfileId) -> list[ConsentKind]:
        rows = await self._session.execute(
            text("SELECT kind FROM consent.ledger WHERE profile_id = :profile ORDER BY server_seq"),
            {"profile": profile_id},
        )
        return list(rows.scalars())
```

`backend/src/fasol_api/consent/infrastructure/unit_of_work.py`:

```python
from contextlib import AsyncExitStack
from typing import Self

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.consent.infrastructure.sql_consent import SqlConsentLedger
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session
from fasol_api.shared.messaging.events import IntegrationEvent
from fasol_api.shared.messaging.outbox import write_outbox


class SqlConsentUnitOfWork:
    """One organisation-scoped transaction: ledger rows and their outbox rows commit together."""

    def __init__(
        self, factory: async_sessionmaker[AsyncSession], organization_id: OrganizationId
    ) -> None:
        self._factory = factory
        self._organization_id = organization_id
        self._stack = AsyncExitStack()
        self._session: AsyncSession | None = None

    async def __aenter__(self) -> Self:
        self._session = await self._stack.enter_async_context(
            org_session(self._factory, self._organization_id)
        )
        self.ledger = SqlConsentLedger(self._session, self._organization_id)
        return self

    async def __aexit__(self, exc_type, exc, tb) -> None:
        await self._stack.__aexit__(exc_type, exc, tb)

    async def publish(self, event: IntegrationEvent) -> None:
        await write_outbox(self._session, event)
```

Run: `cd backend && uv run pytest tests/consent tests/test_migration.py -q`
Expected: all pass.

- [ ] **Step 7: Subscribe it, and prove the whole path**

In `backend/src/fasol_api/main.py`, add the imports

```python
from fasol_api.cases.application.ingest_events import EVENT_ACCEPTED, IngestEvents
from fasol_api.consent.application.record_consent_event import RecordConsentEvent
from fasol_api.consent.infrastructure.unit_of_work import SqlConsentUnitOfWork
```

(the first replaces the existing `IngestEvents` import) and make `build_subscribers` return the consent subscriber:

```python
def build_subscribers(
    session_factory: async_sessionmaker[AsyncSession] | None,
) -> Mapping[str, Sequence[Subscriber]]:
    """Integration-event subscribers by topic (amendment-01 rev 2 §4.3).

    The worker runs them; each opens its own org_session through session_factory.
    """
    record_consent = RecordConsentEvent(
        uow_factory=lambda organization_id: SqlConsentUnitOfWork(session_factory, organization_id)
    )
    return {EVENT_ACCEPTED: [record_consent]}
```

`backend/tests/consent/test_withdrawal_flow.py`:

```python
from datetime import UTC, datetime
from uuid import uuid4

import pytest
from sqlalchemy import text

from fasol_api.cases.application.ingest_events import IngestEvents
from fasol_api.cases.domain.events import CaseEventRecord
from fasol_api.cases.infrastructure.unit_of_work import SqlUnitOfWork
from fasol_api.consent.infrastructure.unit_of_work import SqlConsentUnitOfWork
from fasol_api.identity.application.profile_memberships import ProfileMemberships
from fasol_api.identity.infrastructure.unit_of_work import SqlIdentityUnitOfWork
from fasol_api.main import build_subscribers
from fasol_api.shared.domain.ids import CaseId, DeviceId, EventId, OrganizationId, ProfileId
from fasol_api.shared.domain.principal import DeviceContext
from fasol_api.shared.messaging.dispatcher import dispatch_pending

pytestmark = pytest.mark.integration

HASHES = {
    "consent_granted": "669ab576b0b226d557b4d850f73cf3ce76df497e2b335fac135ca330f1607065",
    "consent_withdrawn": "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a",
}
PAYLOADS = {"consent_granted": {"consent_text_version": "bn-2026-09-v1"}, "consent_withdrawn": {}}


def consent_event(principal, profile, seq, event_type) -> CaseEventRecord:
    return CaseEventRecord(
        event_id=EventId(uuid4()),
        case_id=CaseId(profile),
        profile_id=profile,
        organization_id=principal.organization_id,
        device_id=principal.device_id,
        device_seq=seq,
        type=event_type,
        schema_version=1,
        device_time=datetime.now(UTC),
        content_version="fixture-rice@0.1.0",
        model_version=None,
        payload=PAYLOADS[event_type],
        payload_sha256=HASHES[event_type],
    )


async def test_a_pushed_withdrawal_reaches_the_ledger_and_is_announced_once(
    session_factory, worker_factory
):
    principal = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))
    profile = ProfileId(uuid4())
    ingest = IngestEvents(
        uow_factory=lambda org: SqlUnitOfWork(session_factory, org),
        profiles=ProfileMemberships(uow_factory=lambda org: SqlIdentityUnitOfWork(session_factory, org)),
    )

    result = await ingest(
        principal,
        [
            consent_event(principal, profile, 1, "consent_granted"),
            consent_event(principal, profile, 2, "consent_withdrawn"),
        ],
    )
    assert not result.rejected
    await dispatch_pending(worker_factory, build_subscribers(session_factory))
    await dispatch_pending(worker_factory, build_subscribers(session_factory))

    async with SqlConsentUnitOfWork(session_factory, principal.organization_id) as uow:
        assert await uow.ledger.kinds_for(profile) == ["granted", "withdrawn"]
    async with worker_factory() as session:
        announced = (
            await session.execute(
                text(
                    "SELECT count(*) FROM messaging.outbox "
                    "WHERE topic = 'consent.withdrawn' AND payload->>'profile_id' = :p"
                ),
                {"p": str(profile)},
            )
        ).scalar_one()
    assert announced == 1
```

Register the module with the layer contracts in `backend/pyproject.toml`:
- the rich-module layers contract: `containers = ["fasol_api.cases", "fasol_api.identity", "fasol_api.consent"]`;
- the shared-forbidden contract: add `"fasol_api.consent"`;
- the independence contract: `modules = ["fasol_api.cases", "fasol_api.identity", "fasol_api.consent"]`. `consent` imports only `shared`; `main.py` wires it.

- [ ] **Step 8: Run the backend suite and the layer contracts**

Run: `cd backend && uv run pytest -q && uv run ruff format . && uv run ruff check . && uv run lint-imports && uv run alembic downgrade -1 && uv run alembic upgrade head`
Expected: all pass; `Contracts: 4 kept, 0 broken`; the migration round-trips.

Then with `make api` and `make worker` running, push a `consent_withdrawn` for a fresh profile (for example by running the flow test again). Expected: the worker log shows `cron:dispatch_outbox` handling it and no errors.

- [ ] **Step 9: Commit** (`backend/alembic/` needs two approvals)

```bash
git add backend/alembic/versions/0006_consent.py backend/pyproject.toml backend/src/fasol_api/consent \
  backend/src/fasol_api/cases backend/src/fasol_api/main.py backend/tests/consent backend/tests/cases \
  backend/tests/test_migration.py
git commit -m "feat(backend): consent ledger and a once-per-profile consent.withdrawn integration event"
```

---

### Task 11: media backend — tusd and SeaweedFS locally, and the `media` module's tus hooks

Plan §4.3: "tusd `/v1/media/` — resumable upload keyed by evidence id; the upload URL is stored in drift; a HEAD `404` restarts it". Plan §6.5: media is a simple module. tusd stores the bytes in S3-compatible storage and calls the backend twice:
- **`pre-create`**: authenticate the device from the forwarded bearer token, require a UUID `evidence_id`, cap the size, set the upload id to the evidence id (decision P1a-6), and overwrite the metadata with the server's view of who uploaded it;
- **`post-finish`**: record the object in `media.objects`.

The hook endpoint is internal. tusd calls it with a shared token in the query string, and it stays out of `openapi.json`.

**Deviations, recorded here:** the server-side EXIF strip "as a second guard" (plan §6.5) and the review page's "image pending" state need an S3 client and the review page, so they move to Phase 2. The device strips EXIF before storage in Phase 1b (plan §3.2).

**Files:**
- Create:
  - `backend/alembic/versions/0007_media.py`
  - `backend/src/fasol_api/media/{__init__,service,repository}.py`, `backend/src/fasol_api/media/api/{__init__,hooks_router}.py`
- Modify:
  - `infra/docker-compose.yml` (`s3`, `tusd`), `infra/.env.example`, `Makefile` (`buckets`, `up`)
  - `backend/src/fasol_api/shared/infrastructure/settings.py` (`tusd_hook_token`)
  - `backend/src/fasol_api/main.py`, `backend/pyproject.toml` (contracts)
- Test:
  - `backend/tests/media/{test_service,test_repository}.py`, `backend/tests/media/api/test_hooks_router.py`
  - `backend/tests/test_migration.py`

**Interfaces:**
- Consumes: `app.state.authenticate_device` (Task 4), `org_session`.
- Produces:
  - tus endpoint `http://localhost:1080/v1/media/` (tus 1.0.0). The device sends `Upload-Metadata: evidence_id <base64 uuid>` and `Authorization: Bearer <access token>`.
  - `POST /v1/media/hooks?token=<FASOL_TUSD_HOOK_TOKEN>` (tusd v2 HTTP hooks; not in `openapi.json`)
  - `media.service`: `MAX_UPLOAD_BYTES = 5 * 1024 * 1024`, `HookDecision`, `MediaHooks(authenticate=, repository=)` with `pre_create(*, authorization, metadata, size) -> HookDecision` and `post_finish(*, metadata, size, storage_key) -> None`
  - `media.repository`: `MediaObject(evidence_id, organization_id, device_id, size_bytes, storage_key)`, `SqlMediaRepository(factory)` with `record(obj)` and `get(organization_id, evidence_id)`
  - Postgres: `media.objects(evidence_id PK, organization_id, device_id, size_bytes, storage_key, uploaded_at)`, RLS forced
  - `make up` also creates the `fasol-media` bucket

- [ ] **Step 1: Add SeaweedFS and tusd to the local stack**

Add to `services:` in `infra/docker-compose.yml`:

```yaml
  s3:
    # MinIO stopped publishing community images after 2025-09-07 (decision P1a-7).
    image: chrislusf/seaweedfs:4.46
    command: ["server", "-s3", "-dir=/data", "-ip.bind=0.0.0.0"]
    ports: ["8333:8333"]
    volumes:
      - s3-data:/data

  tusd:
    image: tusproject/tusd:v2.10.0
    command:
      - -port=1080
      - -base-path=/v1/media/
      - -max-size=5242880
      - -s3-bucket=fasol-media
      - -s3-endpoint=http://s3:8333
      - -hooks-http=http://host.docker.internal:8000/v1/media/hooks?token=local-hook-token
      - -hooks-enabled-events=pre-create,post-finish
      - -hooks-http-forward-headers=Authorization
    environment:
      AWS_ACCESS_KEY_ID: "fasol-local"
      AWS_SECRET_ACCESS_KEY: "fasol-local"
      AWS_REGION: "us-east-1"
    ports: ["1080:1080"]
    extra_hosts: ["host.docker.internal:host-gateway"]
    depends_on: [s3]
```

and `s3-data:` under `volumes:`. SeaweedFS with no S3 identities configured accepts any credentials; that is local-only.

In the `Makefile`, add `buckets` to `.PHONY`, replace the `up` target, and add `buckets`:

```make
up:
	docker compose -f infra/docker-compose.yml up -d --wait
	$(MAKE) buckets

buckets:
	curl -sf --retry 30 --retry-connrefused --retry-delay 1 -X PUT http://localhost:8333/fasol-media > /dev/null
```

Append to `infra/.env.example`:

```
FASOL_TUSD_HOOK_TOKEN="local-hook-token"
```

In `backend/src/fasol_api/shared/infrastructure/settings.py`, add below `redis_url`:

```python
    # tusd calls the media hooks with this in the query string (infra/docker-compose.yml).
    tusd_hook_token: str = "local-hook-token"
```

Run: `make down && make up && docker compose -f infra/docker-compose.yml ps`
Expected: `db`, `redis`, `s3` and `tusd` are running. `curl -s http://localhost:8333/` lists a bucket named `fasol-media`. tusd v2.10.0 has no path-style flag (checked with `docker run --rm tusproject/tusd:v2.10.0 -help`). If `docker compose logs tusd` shows a DNS error for `fasol-media.s3`, it is using virtual-host-style addressing: give the `s3` service the network alias `fasol-media.s3` (`networks: {default: {aliases: [fasol-media.s3]}}`) and restart. If it tries HTTPS against the endpoint, add `-s3-disable-ssl`.

- [ ] **Step 2: Write the failing service tests** — `backend/tests/media/test_service.py`

```python
from uuid import uuid4

import pytest

from fasol_api.media.service import MAX_UPLOAD_BYTES, MediaHooks
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

DEVICE = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))


async def authenticate(token):
    return DEVICE if token == "good-token" else None


class FakeRepository:
    def __init__(self) -> None:
        self.recorded = []

    async def record(self, obj):
        self.recorded.append(obj)


@pytest.fixture
def repository() -> FakeRepository:
    return FakeRepository()


@pytest.fixture
def hooks(repository) -> MediaHooks:
    return MediaHooks(authenticate=authenticate, repository=repository)


async def test_pre_create_keys_the_upload_by_evidence_id_and_sets_who_uploaded(hooks):
    evidence = uuid4()

    decision = await hooks.pre_create(
        authorization="Bearer good-token",
        metadata={"evidence_id": str(evidence), "organization_id": "forged"},
        size=1024,
    )

    assert decision.reject is False
    assert decision.upload_id == str(evidence)
    assert decision.metadata == {
        "evidence_id": str(evidence),
        "organization_id": str(DEVICE.organization_id),
        "device_id": str(DEVICE.device_id),
    }


@pytest.mark.parametrize(
    ("authorization", "metadata", "size", "status"),
    [
        (None, {"evidence_id": str(uuid4())}, 10, 401),
        ("Bearer bad-token", {"evidence_id": str(uuid4())}, 10, 401),
        ("Bearer good-token", {}, 10, 400),
        ("Bearer good-token", {"evidence_id": "not-a-uuid"}, 10, 400),
        ("Bearer good-token", {"evidence_id": str(uuid4())}, MAX_UPLOAD_BYTES + 1, 413),
        ("Bearer good-token", {"evidence_id": str(uuid4())}, None, 413),
    ],
)
async def test_pre_create_rejects(hooks, authorization, metadata, size, status):
    decision = await hooks.pre_create(authorization=authorization, metadata=metadata, size=size)
    assert (decision.reject, decision.status) == (True, status)


async def test_post_finish_records_the_object_from_the_server_set_metadata(hooks, repository):
    evidence = uuid4()
    metadata = {
        "evidence_id": str(evidence),
        "organization_id": str(DEVICE.organization_id),
        "device_id": str(DEVICE.device_id),
    }

    await hooks.post_finish(metadata=metadata, size=1024, storage_key=f"{evidence}")

    [obj] = repository.recorded
    assert (obj.evidence_id, obj.organization_id, obj.device_id) == (
        evidence, DEVICE.organization_id, DEVICE.device_id,
    )  # fmt: skip
    assert (obj.size_bytes, obj.storage_key) == (1024, str(evidence))
```

Run: `cd backend && uv run pytest tests/media/test_service.py -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.media'`.

- [ ] **Step 3: Write the service and repository**

`backend/src/fasol_api/media/__init__.py`: empty.

`backend/src/fasol_api/media/repository.py`:

```python
from dataclasses import dataclass
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.infrastructure.db import org_session


@dataclass(frozen=True)
class MediaObject:
    evidence_id: UUID
    organization_id: OrganizationId
    device_id: DeviceId
    size_bytes: int
    storage_key: str


class SqlMediaRepository:
    def __init__(self, factory: async_sessionmaker[AsyncSession]) -> None:
        self._factory = factory

    async def record(self, obj: MediaObject) -> None:
        # tusd may retry a hook, so recording twice is a no-op.
        async with org_session(self._factory, obj.organization_id) as session:
            await session.execute(
                text(
                    "INSERT INTO media.objects "
                    "(evidence_id, organization_id, device_id, size_bytes, storage_key) "
                    "VALUES (:evidence_id, :organization_id, :device_id, :size_bytes, :storage_key) "
                    "ON CONFLICT (evidence_id) DO NOTHING"
                ),
                {
                    "evidence_id": obj.evidence_id,
                    "organization_id": obj.organization_id,
                    "device_id": obj.device_id,
                    "size_bytes": obj.size_bytes,
                    "storage_key": obj.storage_key,
                },
            )

    async def get(self, organization_id: OrganizationId, evidence_id: UUID) -> MediaObject | None:
        async with org_session(self._factory, organization_id) as session:
            row = (
                await session.execute(
                    text(
                        "SELECT evidence_id, organization_id, device_id, size_bytes, storage_key "
                        "FROM media.objects WHERE evidence_id = :id"
                    ),
                    {"id": evidence_id},
                )
            ).one_or_none()
        if row is None:
            return None
        return MediaObject(
            row.evidence_id, OrganizationId(row.organization_id), DeviceId(row.device_id),
            row.size_bytes, row.storage_key,
        )  # fmt: skip
```

`backend/src/fasol_api/media/service.py`:

```python
from collections.abc import Awaitable, Callable, Mapping
from dataclasses import dataclass, field
from typing import Protocol
from uuid import UUID

from fasol_api.media.repository import MediaObject
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

# A ~1024 px JPEG or a 60 s voice note is well under this (plan §3.2).
MAX_UPLOAD_BYTES = 5 * 1024 * 1024

Authenticate = Callable[[str], Awaitable[DeviceContext | None]]


class MediaRepository(Protocol):
    async def record(self, obj: MediaObject) -> None: ...


@dataclass(frozen=True)
class HookDecision:
    reject: bool
    status: int = 200
    body: str = ""
    upload_id: str | None = None
    metadata: dict[str, str] = field(default_factory=dict)


def _rejected(status: int, body: str) -> HookDecision:
    return HookDecision(reject=True, status=status, body=body)


class MediaHooks:
    """tusd's pre-create and post-finish hooks (plan §4.3, §6.5)."""

    def __init__(self, *, authenticate: Authenticate, repository: MediaRepository) -> None:
        self._authenticate = authenticate
        self._repository = repository

    async def pre_create(
        self, *, authorization: str | None, metadata: Mapping[str, str], size: int | None
    ) -> HookDecision:
        scheme, _, token = (authorization or "").partition(" ")
        device = await self._authenticate(token) if scheme.lower() == "bearer" and token else None
        if device is None:
            return _rejected(401, "invalid or expired access token")
        try:
            evidence_id = UUID(metadata.get("evidence_id", ""))
        except ValueError:
            return _rejected(400, "evidence_id must be a UUID")
        if size is None or size > MAX_UPLOAD_BYTES:
            return _rejected(413, f"uploads must declare a length of at most {MAX_UPLOAD_BYTES}")
        # The server's view replaces whatever the client sent (decision P1a-6).
        return HookDecision(
            reject=False,
            upload_id=str(evidence_id),
            metadata={
                "evidence_id": str(evidence_id),
                "organization_id": str(device.organization_id),
                "device_id": str(device.device_id),
            },
        )

    async def post_finish(self, *, metadata: Mapping[str, str], size: int, storage_key: str) -> None:
        await self._repository.record(
            MediaObject(
                evidence_id=UUID(metadata["evidence_id"]),
                organization_id=OrganizationId(UUID(metadata["organization_id"])),
                device_id=DeviceId(UUID(metadata["device_id"])),
                size_bytes=size,
                storage_key=storage_key,
            )
        )
```

Run: `cd backend && uv run pytest tests/media/test_service.py -q`
Expected: 8 passed.

- [ ] **Step 4: Write the migration and the failing repository test**

`backend/alembic/versions/0007_media.py`:

```python
"""media.objects: uploaded evidence, keyed by the evidence_added event id

Revision ID: 0007
Revises: 0006
"""

from alembic import op

revision = "0007"
down_revision = "0006"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute("CREATE SCHEMA media")
    op.execute(
        """
        CREATE TABLE media.objects (
            evidence_id     uuid PRIMARY KEY,
            organization_id uuid NOT NULL,
            device_id       uuid NOT NULL,
            size_bytes      bigint NOT NULL CHECK (size_bytes >= 0),
            storage_key     text NOT NULL,
            uploaded_at     timestamptz NOT NULL DEFAULT now()
        )
        """
    )
    op.execute("ALTER TABLE media.objects ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE media.objects FORCE ROW LEVEL SECURITY")
    op.execute(f"CREATE POLICY org_isolation ON media.objects USING ({_ORG}) WITH CHECK ({_ORG})")
    op.execute("GRANT USAGE ON SCHEMA media TO fasol_app")
    op.execute("GRANT SELECT, INSERT ON media.objects TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA media CASCADE")
```

`backend/tests/media/test_repository.py`:

```python
from uuid import uuid4

import pytest

from fasol_api.media.repository import MediaObject, SqlMediaRepository
from fasol_api.shared.domain.ids import DeviceId, OrganizationId

pytestmark = pytest.mark.integration


async def test_an_object_is_recorded_once_and_visible_only_to_its_organisation(session_factory):
    repository = SqlMediaRepository(session_factory)
    obj = MediaObject(uuid4(), OrganizationId(uuid4()), DeviceId(uuid4()), 1024, "key")

    await repository.record(obj)
    await repository.record(obj)

    assert await repository.get(obj.organization_id, obj.evidence_id) == obj
    assert await repository.get(OrganizationId(uuid4()), obj.evidence_id) is None
```

Append to `backend/tests/test_migration.py`:

```python
async def test_media_objects_force_row_level_security(owner_engine):
    async with owner_engine.connect() as conn:
        row = (
            await conn.execute(
                text(
                    "SELECT relrowsecurity, relforcerowsecurity FROM pg_class "
                    "WHERE oid = 'media.objects'::regclass"
                )
            )
        ).one()
    assert tuple(row) == (True, True)
```

Run: `make migrate && cd backend && uv run pytest tests/media tests/test_migration.py -q`
Expected: all pass (the repository was written in Step 3; the migration makes its table exist).

- [ ] **Step 5: Write the failing router tests** — `backend/tests/media/api/test_hooks_router.py`

```python
from uuid import uuid4

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

from fasol_api.media.api.hooks_router import get_media_hooks, router
from fasol_api.media.service import HookDecision
from fasol_api.shared.infrastructure.settings import Settings, get_settings


class FakeHooks:
    def __init__(self, decision: HookDecision) -> None:
        self.decision = decision
        self.pre_create_calls = []
        self.finished = []

    async def pre_create(self, *, authorization, metadata, size):
        self.pre_create_calls.append((authorization, dict(metadata), size))
        return self.decision

    async def post_finish(self, *, metadata, size, storage_key):
        self.finished.append((dict(metadata), size, storage_key))


def client(hooks) -> TestClient:
    app = FastAPI()
    app.include_router(router)
    app.dependency_overrides[get_media_hooks] = lambda: hooks
    app.dependency_overrides[get_settings] = lambda: Settings(
        _env_file=None, tusd_hook_token="hook-secret"
    )
    return TestClient(app)


def hook(kind: str, **upload) -> dict:
    return {
        "Type": kind,
        "Event": {
            "Upload": {"ID": "", "Size": 1024, "SizeIsDeferred": False, "MetaData": {}} | upload,
            "HTTPRequest": {"Method": "POST", "URI": "/v1/media/", "Header": {
                "Authorization": ["Bearer good-token"],
            }},
        },
    }  # fmt: skip


@pytest.fixture
def evidence() -> str:
    return str(uuid4())


def test_a_wrong_hook_token_is_forbidden(evidence):
    response = client(FakeHooks(HookDecision(reject=False))).post(
        "/v1/media/hooks", params={"token": "nope"}, json=hook("pre-create")
    )
    assert response.status_code == 403


def test_pre_create_forwards_the_bearer_and_answers_with_change_file_info(evidence):
    hooks = FakeHooks(
        HookDecision(reject=False, upload_id=evidence, metadata={"evidence_id": evidence})
    )

    response = client(hooks).post(
        "/v1/media/hooks",
        params={"token": "hook-secret"},
        json=hook("pre-create", MetaData={"evidence_id": evidence}),
    )

    assert response.json() == {
        "ChangeFileInfo": {"ID": evidence, "MetaData": {"evidence_id": evidence}}
    }
    assert hooks.pre_create_calls == [("Bearer good-token", {"evidence_id": evidence}, 1024)]


def test_a_rejection_becomes_reject_upload_with_its_status():
    hooks = FakeHooks(HookDecision(reject=True, status=401, body="invalid or expired access token"))

    response = client(hooks).post(
        "/v1/media/hooks", params={"token": "hook-secret"}, json=hook("pre-create")
    )

    assert response.json() == {
        "RejectUpload": True,
        "HTTPResponse": {"StatusCode": 401, "Body": "invalid or expired access token"},
    }


def test_post_finish_records_with_the_storage_key(evidence):
    hooks = FakeHooks(HookDecision(reject=False))

    response = client(hooks).post(
        "/v1/media/hooks",
        params={"token": "hook-secret"},
        json=hook(
            "post-finish",
            ID=f"{evidence}+multipart",
            MetaData={"evidence_id": evidence},
            Storage={"Type": "s3store", "Bucket": "fasol-media", "Key": evidence},
        ),
    )

    assert response.json() == {}
    assert hooks.finished == [({"evidence_id": evidence}, 1024, evidence)]
```

Run: `cd backend && uv run pytest tests/media/api -q`
Expected: `ModuleNotFoundError: No module named 'fasol_api.media.api'`.

- [ ] **Step 6: Write the router and wire it**

`backend/src/fasol_api/media/api/__init__.py`: empty.

`backend/src/fasol_api/media/api/hooks_router.py`:

```python
import secrets
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from pydantic import BaseModel, ConfigDict, Field

from fasol_api.media.service import MediaHooks
from fasol_api.shared.infrastructure.settings import Settings, get_settings

# Internal: only tusd calls this, so it stays out of the OpenAPI contract.
router = APIRouter(prefix="/v1/media", tags=["media"], include_in_schema=False)


# The fields of the tusd v2 HTTP hook body that the hooks use.
class _Upload(BaseModel):
    model_config = ConfigDict(extra="ignore")

    ID: str = ""
    Size: int | None = None
    SizeIsDeferred: bool = False
    MetaData: dict[str, str] = Field(default_factory=dict)
    Storage: dict[str, str] | None = None


class _HttpRequest(BaseModel):
    model_config = ConfigDict(extra="ignore")

    Header: dict[str, list[str]] = Field(default_factory=dict)


class _Event(BaseModel):
    model_config = ConfigDict(extra="ignore")

    Upload: _Upload
    HTTPRequest: _HttpRequest = Field(default_factory=_HttpRequest)


class HookRequest(BaseModel):
    model_config = ConfigDict(extra="ignore")

    Type: str
    Event: _Event


def get_media_hooks(request: Request) -> MediaHooks:
    # Wired in main.create_app, the composition root.
    return request.app.state.media_hooks


def _header(headers: dict[str, list[str]], name: str) -> str | None:
    for key, values in headers.items():
        if key.lower() == name.lower() and values:
            return values[0]
    return None


@router.post("/hooks")
async def hooks(
    body: HookRequest,
    token: Annotated[str, Query()],
    settings: Annotated[Settings, Depends(get_settings)],
    media: Annotated[MediaHooks, Depends(get_media_hooks)],
) -> dict[str, Any]:
    if not secrets.compare_digest(token, settings.tusd_hook_token):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "unknown hook caller")
    upload = body.Event.Upload
    if body.Type == "pre-create":
        decision = await media.pre_create(
            authorization=_header(body.Event.HTTPRequest.Header, "Authorization"),
            metadata=upload.MetaData,
            size=None if upload.SizeIsDeferred else upload.Size,
        )
        if decision.reject:
            return {
                "RejectUpload": True,
                "HTTPResponse": {"StatusCode": decision.status, "Body": decision.body},
            }
        return {"ChangeFileInfo": {"ID": decision.upload_id, "MetaData": decision.metadata}}
    if body.Type == "post-finish":
        storage = upload.Storage or {}
        await media.post_finish(
            metadata=upload.MetaData,
            size=upload.Size or 0,
            storage_key=storage.get("Key", upload.ID),
        )
    return {}
```

In `backend/src/fasol_api/main.py`, add the imports

```python
from fasol_api.media.api.hooks_router import router as media_hooks_router
from fasol_api.media.repository import SqlMediaRepository
from fasol_api.media.service import MediaHooks
```

and, after `app.state.authenticate_device = …`:

```python
    app.state.media_hooks = MediaHooks(
        authenticate=app.state.authenticate_device,
        repository=SqlMediaRepository(session_factory),
    )
```

and `app.include_router(media_hooks_router)` after the other routers.

Register the first simple module in `backend/pyproject.toml` (amendment-01 §6):

```toml
[[tool.importlinter.contracts]]
name = "Simple modules: api -> service -> repository"
type = "layers"
# Add each simple module (directory, content, notification, share) when it is created.
containers = ["fasol_api.media"]
layers = ["api", "service", "repository"]
```

and add `"fasol_api.media"` to the shared-forbidden contract and to the independence contract's `modules`.

- [ ] **Step 7: Run the backend suite, check that OpenAPI didn't change, check layers**

Run: `cd backend && uv run pytest -q && uv run fasol-openapi > ../contracts/openapi.json && git diff --exit-code ../contracts/openapi.json && uv run ruff format . && uv run ruff check . && uv run lint-imports && uv run alembic downgrade -1 && uv run alembic upgrade head`
Expected: all pass; `openapi.json` unchanged (the hook route is hidden); `Contracts: 5 kept, 0 broken`; the migration round-trips.

- [ ] **Step 8: Smoke-test a real upload through tusd**

With `make up`, `make migrate` and `make api` running, in a scratch directory outside the repo:

```bash
ORG=01920000-0000-7000-8000-0000000000a1
DEVICE=$(uuidgen | tr 'A-Z' 'a-z'); EVIDENCE=$(uuidgen | tr 'A-Z' 'a-z')
CODE=$(make -s -C "$REPO" enrolment-code ORG=$ORG)
openssl ecparam -name prime256v1 -genkey -noout -out device.pem
PUBLIC=$(openssl ec -in device.pem -pubout -outform DER 2>/dev/null | base64)
ACCESS=$(curl -s localhost:8000/v1/devices/enrol -H 'content-type: application/json' -d "{\"device_id\":\"$DEVICE\",\"organization_id\":\"$ORG\",\"public_key\":\"$PUBLIC\",\"enrolment_code\":\"$CODE\",\"integrity_token\":\"local-dev\"}" | jq -r .access_token)
LOCATION=$(curl -si -X POST localhost:1080/v1/media/ -H 'Tus-Resumable: 1.0.0' -H 'Upload-Length: 5' \
  -H "Upload-Metadata: evidence_id $(printf %s "$EVIDENCE" | base64)" -H "Authorization: Bearer $ACCESS" \
  | tr -d '\r' | awk -F': ' 'tolower($1)=="location"{print $2}')
printf hello | curl -s -o /dev/null -w '%{http_code}\n' -X PATCH "$LOCATION" -H 'Tus-Resumable: 1.0.0' \
  -H 'Upload-Offset: 0' -H 'Content-Type: application/offset+octet-stream' -H "Authorization: Bearer $ACCESS" --data-binary @-
docker compose -f "$REPO/infra/docker-compose.yml" exec db psql -U fasol_owner -d fasol -tc \
  "SELECT size_bytes FROM media.objects WHERE evidence_id = '$EVIDENCE'"
```

(`$REPO` is the repo root.) Expected: `$LOCATION` contains `/v1/media/$EVIDENCE`; the PATCH prints `204`; the query prints `5`. The same POST without the `Authorization` header answers `401`.

- [ ] **Step 9: Commit** (`backend/alembic/` and `/infra/` need their reviewers)

```bash
git add infra/docker-compose.yml infra/.env.example Makefile backend/alembic/versions/0007_media.py \
  backend/pyproject.toml backend/src/fasol_api/media backend/src/fasol_api/main.py \
  backend/src/fasol_api/shared/infrastructure/settings.py backend/tests/media backend/tests/test_migration.py
git commit -m "feat(backend): tus media uploads through tusd and SeaweedFS, keyed by evidence id"
```

---

### Task 12: device media — queue photos with their event, and upload them over tus

Plan §3.2: evidence lives in the app files directory; "escalation voice notes and case images upload immediately on any network"; the tus upload URL is stored in drift; a HEAD `404` restarts it. The photo path rides on the `evidence_added` draft (decision P1a-9), so the store queues the file in the same transaction as the event that references it. A crash can't leave an event without its upload.

**Files:**
- Create:
  - `mobile/packages/fd_application/lib/src/sync/ports/{media_queue,media_gateway}.dart`
  - `mobile/packages/fd_application/lib/src/sync/use_cases/upload_pending_media.dart`
  - `mobile/packages/fd_port_contracts/lib/src/media_queue_contract.dart`
  - `mobile/packages/fd_data/lib/src/media/tus_client.dart`
- Modify:
  - `mobile/packages/fd_application/lib/src/cases/ports/case_event_store.dart` (`EventDraft.mediaPath`)
  - `mobile/packages/fd_application/lib/src/cases/pinned_case.dart`, `…/diagnosis/use_cases/diagnose_evidence.dart`
  - `mobile/packages/fd_application/lib/{fd_application.dart,src/testing/in_memory.dart}`
  - `mobile/packages/fd_port_contracts/lib/{fd_port_contracts.dart,src/case_event_store_contract.dart}`
  - `mobile/packages/fd_data/lib/{fd_data.dart,src/db/fasol_database.dart,src/db/drift_case_event_store.dart}`
- Test:
  - `mobile/packages/fd_application/test/{support/fakes.dart,sync/upload_pending_media_test.dart}`
  - `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`
  - `mobile/packages/fd_data/test/{db/drift_case_event_store_test.dart,media/tus_client_test.dart}`

**Interfaces:**
- Consumes: `EventDraft`, `PinnedCase.draft`, `DiagnoseEvidence` (Phase 0 Task 10); `SyncFailure`; the tus endpoint and hooks (Task 11).
- Produces:
  - `EventDraft({…, String? mediaPath})` — a port change (tech-lead review)
  - `PinnedCase.draft({…, String? mediaPath})`; `DiagnoseEvidence` passes `imagePath` on its `evidence_added` draft
  - `final class PendingMedia({required EventId evidenceId, required String path, Uri? uploadUrl})`
  - `abstract interface class MediaQueue` with `pendingMedia({required int limit})`, `rememberUploadUrl(EventId, Uri)`, `markUploaded(EventId)`, `markMissing(EventId)`
  - `abstract interface class MediaGateway { Future<void> upload(PendingMedia media, {required Future<void> Function(Uri uploadUrl) onCreated}); }` — throws `SyncFailure`, or `MediaFileMissing(EventId)` when the file is gone
  - `sealed class UploadOutcome` → `NothingToUpload`, `Uploaded({uploaded, missing})`, `UploadUnavailable(message, {uploaded})`; `UploadPendingMedia({required MediaQueue queue, required MediaGateway gateway, int batchSize = 20})`
  - `InMemoryCaseEventStore` and `DriftCaseEventStore` implement `MediaQueue`
  - `package:fd_data`: `TusClient({required Uri endpoint, required http.Client httpClient, int chunkSize = 256 * 1024})` implements `MediaGateway`; `TusUploadException(statusCode, step) extends SyncFailure`
  - `package:fd_port_contracts`: `typedef MediaUnderTest = ({CaseEventStore store, MediaQueue media});`, `void mediaQueueContract(String name, Future<MediaUnderTest> Function() create, {Future<void> Function()? dispose})`; `contractDraft(caseId, payload, {String? mediaPath})`

- [ ] **Step 1: Add `mediaPath` to the draft and thread it through**

In `mobile/packages/fd_application/lib/src/cases/ports/case_event_store.dart`, add to `EventDraft`'s constructor `this.mediaPath,` (after `this.modelVersion,`) and the field:

```dart
  // A local file this event refers to (the photo of an evidence_added). The store queues
  // it for upload in the same transaction as the event (decision P1a-9).
  final String? mediaPath;
```

`toEvent` is unchanged: the path never enters the envelope.

In `mobile/packages/fd_application/lib/src/cases/pinned_case.dart`, add `String? mediaPath,` to `draft`'s named parameters and `mediaPath: mediaPath,` to the `EventDraft` it builds.

In `mobile/packages/fd_application/lib/src/diagnosis/use_cases/diagnose_evidence.dart`, replace the local `draft` helper with:

```dart
    EventDraft draft(CasePayload payload) => pinned.draft(
      eventId: ids.newEventId(),
      caseId: caseId,
      profileId: profileId,
      device: device,
      deviceTime: clock.now(),
      payload: payload,
      mediaPath: payload is EvidenceAdded ? imagePath : null,
    );
```

In `mobile/packages/fd_port_contracts/lib/src/case_event_store_contract.dart`, give `contractDraft` an optional path:

```dart
EventDraft contractDraft(CaseId caseId, CasePayload payload, {String? mediaPath}) =>
    EventDraft(
      eventId: EventId(
        '01920000-0000-7000-8000-${(++_nextId).toString().padLeft(12, '0')}',
      ),
      caseId: caseId,
      profileId: _profile,
      organizationId: _device.organizationId,
      deviceId: _device.deviceId,
      deviceTime: DateTime.utc(2026, 9, 28, 8),
      contentVersion: 'fixture-rice@0.1.0',
      modelVersion: 'placeholder-0.1.0',
      payload: payload,
      mediaPath: mediaPath,
    );
```

Run: `cd mobile && for p in fd_application fd_port_contracts fd_data; do (cd packages/$p && fvm dart test -x integration) || exit 1; done`
Expected: all pass: nothing reads the new field yet.

- [ ] **Step 2: Declare the ports**

`mobile/packages/fd_application/lib/src/sync/ports/media_queue.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

final class PendingMedia {
  const PendingMedia({required this.evidenceId, required this.path, this.uploadUrl});

  // The evidence_added event's id (decision P1a-6).
  final EventId evidenceId;
  final String path;

  // Set once the server created the upload; kept so the next run resumes (plan §4.3).
  final Uri? uploadUrl;
}

abstract interface class MediaQueue {
  // Oldest first.
  Future<List<PendingMedia>> pendingMedia({required int limit});

  Future<void> rememberUploadUrl(EventId evidenceId, Uri uploadUrl);

  Future<void> markUploaded(EventId evidenceId);

  // The file is gone, so it can never upload; it leaves the queue instead of blocking it.
  Future<void> markMissing(EventId evidenceId);
}
```

`mobile/packages/fd_application/lib/src/sync/ports/media_gateway.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import 'media_queue.dart';

final class MediaFileMissing implements Exception {
  const MediaFileMissing(this.evidenceId);

  final EventId evidenceId;

  @override
  String toString() => 'MediaFileMissing($evidenceId)';
}

abstract interface class MediaGateway {
  // Uploads the file, resuming at media.uploadUrl when the server still has it. Calls
  // onCreated with a new upload URL before sending any bytes. Throws SyncFailure when the
  // upload can't go on now, and MediaFileMissing when the file no longer exists.
  Future<void> upload(
    PendingMedia media, {
    required Future<void> Function(Uri uploadUrl) onCreated,
  });
}
```

Add to `mobile/packages/fd_application/lib/fd_application.dart`:

```dart
export 'src/sync/ports/media_gateway.dart';
export 'src/sync/ports/media_queue.dart';
export 'src/sync/use_cases/upload_pending_media.dart';
```

- [ ] **Step 3: Write the contract suite** — `mobile/packages/fd_port_contracts/lib/src/media_queue_contract.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import 'case_event_store_contract.dart';

typedef MediaUnderTest = ({CaseEventStore store, MediaQueue media});

const _leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);
const _opened = CaseOpened(cropId: 'rice', unionId: 'u1');

void mediaQueueContract(
  String name,
  Future<MediaUnderTest> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the MediaQueue contract', () {
    late MediaUnderTest s;

    setUp(() async => s = await create());
    if (dispose != null) tearDown(dispose);

    Future<EventId> photo(String path) async {
      final [event] = await s.store.append([
        contractDraft(contractCaseA, _leaf, mediaPath: path),
      ]);
      return event.eventId;
    }

    test('an event with a media path queues its file under the event id', () async {
      await s.store.append([contractDraft(contractCaseA, _opened)]);
      final evidence = await photo('/files/leaf-1.jpg');

      final [pending] = await s.media.pendingMedia(limit: 10);

      expect((pending.evidenceId, pending.path, pending.uploadUrl), (
        evidence,
        '/files/leaf-1.jpg',
        null,
      ));
    });

    test('pending media come oldest first, up to the limit', () async {
      final first = await photo('/files/1.jpg');
      final second = await photo('/files/2.jpg');
      await photo('/files/3.jpg');

      final pending = await s.media.pendingMedia(limit: 2);

      expect([for (final m in pending) m.evidenceId], [first, second]);
    });

    test('a remembered upload URL comes back with the pending item', () async {
      final evidence = await photo('/files/1.jpg');
      final url = Uri.parse('http://tus.test/v1/media/$evidence+abc');

      await s.media.rememberUploadUrl(evidence, url);

      expect((await s.media.pendingMedia(limit: 10)).single.uploadUrl, url);
    });

    test('uploaded and missing files leave the queue', () async {
      final uploaded = await photo('/files/1.jpg');
      final missing = await photo('/files/2.jpg');
      final waiting = await photo('/files/3.jpg');

      await s.media.markUploaded(uploaded);
      await s.media.markMissing(missing);

      expect(
        [for (final m in await s.media.pendingMedia(limit: 10)) m.evidenceId],
        [waiting],
      );
    });
  });
}
```

Add `export 'src/media_queue_contract.dart';` to `mobile/packages/fd_port_contracts/lib/fd_port_contracts.dart`, and append to `main()` in `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`:

```dart
  mediaQueueContract('InMemoryCaseEventStore', () async {
    final store = InMemoryCaseEventStore();
    return (store: store, media: store);
  });
```

Run: `cd mobile/packages/fd_port_contracts && fvm dart test`
Expected: compile error: `'InMemoryCaseEventStore' can't be assigned to 'MediaQueue'`.

- [ ] **Step 4: Make the in-memory store a `MediaQueue`** — `mobile/packages/fd_application/lib/src/testing/in_memory.dart`

Add the import `import '../sync/ports/media_queue.dart';`, add `MediaQueue` to the `implements` list, and add:

```dart
  // Insertion order is queue order.
  final _media = <EventId, ({String path, Uri? uploadUrl, String state})>{};

  @override
  Future<List<PendingMedia>> pendingMedia({required int limit}) async => [
    for (final MapEntry(key: id, value: m) in _media.entries)
      if (m.state == 'pending')
        PendingMedia(evidenceId: id, path: m.path, uploadUrl: m.uploadUrl),
  ].take(limit).toList();

  @override
  Future<void> rememberUploadUrl(EventId evidenceId, Uri uploadUrl) async {
    final m = _media[evidenceId]!;
    _media[evidenceId] = (path: m.path, uploadUrl: uploadUrl, state: m.state);
  }

  @override
  Future<void> markUploaded(EventId evidenceId) async => _setState(evidenceId, 'uploaded');

  @override
  Future<void> markMissing(EventId evidenceId) async => _setState(evidenceId, 'missing');

  void _setState(EventId evidenceId, String state) {
    final m = _media[evidenceId]!;
    _media[evidenceId] = (path: m.path, uploadUrl: m.uploadUrl, state: state);
  }
```

and in `append`, after `_events.addAll(events);`:

```dart
    for (final (i, draft) in drafts.indexed) {
      if (draft.mediaPath case final path?) {
        _media[events[i].eventId] = (path: path, uploadUrl: null, state: 'pending');
      }
    }
```

Run: `cd mobile/packages/fd_port_contracts && fvm dart test`
Expected: all pass.

- [ ] **Step 5: Write the failing use-case tests**

Append to `mobile/packages/fd_application/test/support/fakes.dart`:

```dart
// Creates an upload URL for new media, remembers what it uploaded, and can fail.
final class FakeMediaGateway implements MediaGateway {
  FakeMediaGateway({this.failAfter, this.missing = const {}});

  // Throws SyncFailure (after creating the upload) once this many have uploaded.
  final int? failAfter;
  final Set<EventId> missing;
  final uploaded = <EventId>[];

  @override
  Future<void> upload(
    PendingMedia media, {
    required Future<void> Function(Uri uploadUrl) onCreated,
  }) async {
    if (missing.contains(media.evidenceId)) throw MediaFileMissing(media.evidenceId);
    if (media.uploadUrl == null) {
      await onCreated(Uri.parse('http://tus.test/v1/media/${media.evidenceId}'));
    }
    if (uploaded.length == failAfter) throw const SyncFailure('offline');
    uploaded.add(media.evidenceId);
  }
}
```

`mobile/packages/fd_application/test/sync/upload_pending_media_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const pack = 'fixture-rice@0.1.0';
const model = 'placeholder-0.1.0';

void main() {
  late InMemoryCaseEventStore store;
  late SequentialIds ids;

  setUp(() {
    store = InMemoryCaseEventStore();
    ids = SequentialIds();
  });

  Future<EventId> photo(String path) async {
    final [event] = await store.append([
      EventDraft(
        eventId: ids.newEventId(),
        caseId: caseId,
        profileId: profileId,
        organizationId: device.organizationId,
        deviceId: device.deviceId,
        deviceTime: DateTime.utc(2026, 9, 28, 8),
        contentVersion: pack,
        payload: const EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
        mediaPath: path,
      ),
    ]);
    return event.eventId;
  }

  test('diagnosing a photo queues it under its evidence_added event id', () async {
    final rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {pack: CaseRules(modelEligible: {EvidenceType.leafCloseup})},
    );
    final models = InMemoryModelRegistry(
      activeVersion: model,
      installed: {
        model: InstalledModel(
          model: ScriptedModel(model, {'bacterial_leaf_blight': 0.9, 'healthy': 0.1}),
          calibration: const Calibration(
            temperature: 1,
            defaultFloor: 0.5,
            verySureAt: 0.85,
            fairlySureAt: 0.65,
          ),
        ),
      },
    );
    final clock = FixedClock(DateTime.utc(2026, 9, 28, 8));
    await HandleCaseCommand(
      store: store, rules: rules, models: models, clock: clock, ids: ids, device: device,
    )(caseId: caseId, profileId: profileId, command: const OpenCase(cropId: 'rice', unionId: 'u1'));

    final outcome = await DiagnoseEvidence(
      store: store, rules: rules, models: models, clock: clock, ids: ids, device: device,
    )(
      caseId: caseId,
      profileId: profileId,
      imagePath: '/files/leaf-1.jpg',
      evidenceType: EvidenceType.leafCloseup,
    );

    final evidence = (outcome as Diagnosed).events.firstWhere(
      (e) => e.type == CaseEventType.evidenceAdded,
    );
    final [queued] = await store.pendingMedia(limit: 10);
    expect((queued.evidenceId, queued.path), (evidence.eventId, '/files/leaf-1.jpg'));
  });

  test('with nothing queued there is nothing to upload', () async {
    final outcome = await UploadPendingMedia(queue: store, gateway: FakeMediaGateway())();
    expect(outcome, isA<NothingToUpload>());
  });

  test('uploads oldest first and each one leaves the queue', () async {
    final first = await photo('/files/1.jpg');
    final second = await photo('/files/2.jpg');
    final gateway = FakeMediaGateway();

    final outcome = await UploadPendingMedia(queue: store, gateway: gateway)();

    expect(outcome, isA<Uploaded>().having((o) => o.uploaded, 'uploaded', 2));
    expect(gateway.uploaded, [first, second]);
    expect(await store.pendingMedia(limit: 10), isEmpty);
  });

  test('a failure stops the run and the created upload URL is kept for resuming', () async {
    await photo('/files/1.jpg');
    final second = await photo('/files/2.jpg');

    final outcome = await UploadPendingMedia(
      queue: store,
      gateway: FakeMediaGateway(failAfter: 1),
    )();

    expect(outcome, isA<UploadUnavailable>().having((o) => o.uploaded, 'uploaded', 1));
    final [pending] = await store.pendingMedia(limit: 10);
    expect(pending.evidenceId, second);
    expect(pending.uploadUrl, Uri.parse('http://tus.test/v1/media/$second'));
  });

  test('a missing file leaves the queue and the rest still upload', () async {
    final gone = await photo('/files/gone.jpg');
    final kept = await photo('/files/kept.jpg');
    final gateway = FakeMediaGateway(missing: {gone});

    final outcome = await UploadPendingMedia(queue: store, gateway: gateway)();

    expect(
      outcome,
      isA<Uploaded>()
          .having((o) => o.uploaded, 'uploaded', 1)
          .having((o) => o.missing, 'missing', 1),
    );
    expect(gateway.uploaded, [kept]);
    expect(await store.pendingMedia(limit: 10), isEmpty);
  });
}
```

Run: `cd mobile/packages/fd_application && fvm dart test test/sync/upload_pending_media_test.dart`
Expected: compile error `Undefined name 'UploadPendingMedia'`.

- [ ] **Step 6: Write the use case** — `mobile/packages/fd_application/lib/src/sync/use_cases/upload_pending_media.dart`

```dart
import '../ports/media_gateway.dart';
import '../ports/media_queue.dart';
import '../ports/sync_gateway.dart';

sealed class UploadOutcome {
  const UploadOutcome();
}

final class NothingToUpload extends UploadOutcome {
  const NothingToUpload();
}

final class Uploaded extends UploadOutcome {
  const Uploaded({required this.uploaded, this.missing = 0});

  final int uploaded;
  final int missing;
}

final class UploadUnavailable extends UploadOutcome {
  const UploadUnavailable(this.message, {required this.uploaded});

  final String message;
  final int uploaded;
}

// Uploads queued evidence files oldest first (plan §3.2). A new upload's URL is stored
// before any bytes go, so an interrupted upload resumes where it stopped.
final class UploadPendingMedia {
  const UploadPendingMedia({
    required this.queue,
    required this.gateway,
    this.batchSize = 20,
  });

  final MediaQueue queue;
  final MediaGateway gateway;
  final int batchSize;

  Future<UploadOutcome> call() async {
    final pending = await queue.pendingMedia(limit: batchSize);
    if (pending.isEmpty) return const NothingToUpload();

    var uploaded = 0;
    var missing = 0;
    for (final media in pending) {
      try {
        await gateway.upload(
          media,
          onCreated: (url) => queue.rememberUploadUrl(media.evidenceId, url),
        );
      } on MediaFileMissing {
        await queue.markMissing(media.evidenceId);
        missing++;
        continue;
      } on SyncFailure catch (failure) {
        return UploadUnavailable(failure.message, uploaded: uploaded);
      }
      await queue.markUploaded(media.evidenceId);
      uploaded++;
    }
    return Uploaded(uploaded: uploaded, missing: missing);
  }
}
```

Run: `cd mobile/packages/fd_application && fvm dart test`
Expected: all pass.

- [ ] **Step 7: Write the failing adapter tests**

In `mobile/packages/fd_data/test/db/drift_case_event_store_test.dart`, add inside `main()`:

```dart
  late FasolDatabase mediaDb;

  mediaQueueContract('DriftCaseEventStore', () async {
    mediaDb = FasolDatabase.memory();
    final store = DriftCaseEventStore(mediaDb);
    return (store: store, media: store);
  }, dispose: () => mediaDb.close());

  test('a failed append queues no media', () async {
    final db = FasolDatabase.memory();
    final store = DriftCaseEventStore(db);
    final duplicate = contractDraft(contractCaseA, leaf, mediaPath: '/files/1.jpg');

    await expectLater(store.append([duplicate, duplicate]), throwsA(anything));

    expect(await store.pendingMedia(limit: 10), isEmpty);
    await db.close();
  });
```

`mobile/packages/fd_data/test/media/tus_client_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const evidence = EventId('01920000-0000-7000-8000-000000000002');
final endpoint = Uri.parse('http://tus.test/v1/media/');

// A tiny in-memory tus server: one upload, whose offset moves with each PATCH.
final class FakeTusServer {
  final requests = <http.Request>[];
  final bytes = <int>[];
  var exists = false;
  int? failStatus;

  MockClient get client => MockClient((request) async {
    requests.add(request);
    if (failStatus case final status?) return http.Response('', status);
    switch (request.method) {
      case 'POST':
        exists = true;
        return http.Response('', 201, headers: {'location': '/v1/media/$evidence+mp'});
      case 'HEAD':
        return exists
            ? http.Response('', 200, headers: {'upload-offset': '${bytes.length}'})
            : http.Response('', 404);
      case 'PATCH':
        expect(request.headers['upload-offset'], '${bytes.length}');
        bytes.addAll(request.bodyBytes);
        return http.Response('', 204, headers: {'upload-offset': '${bytes.length}'});
    }
    return http.Response('', 405);
  });
}

void main() {
  late Directory dir;
  late File photo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('fd_data_tus');
    photo = File('${dir.path}/leaf.jpg')..writeAsBytesSync(List.generate(10, (i) => i));
  });
  tearDown(() => dir.delete(recursive: true));

  test('a new upload is created with the evidence id, then sent in chunks', () async {
    final server = FakeTusServer();
    final created = <Uri>[];

    await TusClient(endpoint: endpoint, httpClient: server.client, chunkSize: 4).upload(
      PendingMedia(evidenceId: evidence, path: photo.path),
      onCreated: (url) async => created.add(url),
    );

    final post = server.requests.first;
    expect(post.method, 'POST');
    expect(post.headers['tus-resumable'], '1.0.0');
    expect(post.headers['upload-length'], '10');
    expect(post.headers['upload-metadata'], 'evidence_id ${base64Encode(utf8.encode(evidence))}');
    expect(created, [Uri.parse('http://tus.test/v1/media/$evidence+mp')]);
    expect([for (final r in server.requests.skip(1)) r.method], ['PATCH', 'PATCH', 'PATCH']);
    expect(server.bytes, photo.readAsBytesSync());
  });

  test('a known upload resumes from the server offset', () async {
    final server = FakeTusServer()
      ..exists = true
      ..bytes.addAll([0, 1, 2, 3]);

    await TusClient(endpoint: endpoint, httpClient: server.client, chunkSize: 4).upload(
      PendingMedia(
        evidenceId: evidence,
        path: photo.path,
        uploadUrl: Uri.parse('http://tus.test/v1/media/$evidence+mp'),
      ),
      onCreated: (_) async => fail('must not create a new upload'),
    );

    expect([for (final r in server.requests) r.method], ['HEAD', 'PATCH', 'PATCH']);
    expect(server.bytes, photo.readAsBytesSync());
  });

  test('an expired upload (HEAD 404) starts again', () async {
    final server = FakeTusServer();
    final created = <Uri>[];

    await TusClient(endpoint: endpoint, httpClient: server.client).upload(
      PendingMedia(
        evidenceId: evidence,
        path: photo.path,
        uploadUrl: Uri.parse('http://tus.test/v1/media/old'),
      ),
      onCreated: (url) async => created.add(url),
    );

    expect([for (final r in server.requests) r.method], ['HEAD', 'POST', 'PATCH']);
    expect(created, hasLength(1));
  });

  test('a refused upload is a TusUploadException, which is a SyncFailure', () async {
    final server = FakeTusServer()..failStatus = 401;

    await expectLater(
      TusClient(endpoint: endpoint, httpClient: server.client).upload(
        PendingMedia(evidenceId: evidence, path: photo.path),
        onCreated: (_) async {},
      ),
      throwsA(isA<TusUploadException>().having((e) => e.statusCode, 'statusCode', 401)),
    );
  });

  test('a missing file is MediaFileMissing', () async {
    await expectLater(
      TusClient(endpoint: endpoint, httpClient: FakeTusServer().client).upload(
        PendingMedia(evidenceId: evidence, path: '${dir.path}/nope.jpg'),
        onCreated: (_) async {},
      ),
      throwsA(isA<MediaFileMissing>()),
    );
  });

  test('a network error is a SyncFailure', () async {
    final client = MockClient((_) async => throw http.ClientException('down'));

    await expectLater(
      TusClient(endpoint: endpoint, httpClient: client).upload(
        PendingMedia(evidenceId: evidence, path: photo.path),
        onCreated: (_) async {},
      ),
      throwsA(isA<SyncFailure>()),
    );
  });
}
```

Run: `cd mobile/packages/fd_data && fvm dart test test/db test/media`
Expected: compile errors: `DriftCaseEventStore` isn't a `MediaQueue`; `Undefined name 'TusClient'`.

- [ ] **Step 8: Implement the drift queue and the tus client**

In `mobile/packages/fd_data/lib/src/db/fasol_database.dart`, add to the end of `_schemaV1`:

```dart
    '''
    CREATE TABLE media_uploads (
      evidence_id TEXT PRIMARY KEY REFERENCES case_events (event_id),
      path        TEXT NOT NULL,
      upload_url  TEXT,
      state       TEXT NOT NULL DEFAULT 'pending'
                  CHECK (state IN ('pending', 'uploaded', 'missing')),
      enqueued_at INTEGER NOT NULL
    ) STRICT
    ''',
```

In `mobile/packages/fd_data/lib/src/db/drift_case_event_store.dart`, add `MediaQueue` to the `implements` list. In `append`, inside the `for (final event in events)` loop, iterate with the index instead so the draft is at hand — replace the loop header with `for (final (i, event) in events.indexed) {` and add at the end of its body:

```dart
          if (drafts[i].mediaPath case final path?) {
            await _db.customStatement(
              'INSERT INTO media_uploads (evidence_id, path, enqueued_at) VALUES (?, ?, ?)',
              [event.eventId, path, enqueuedAt],
            );
          }
```

and add the queue methods:

```dart
  @override
  Future<List<PendingMedia>> pendingMedia({required int limit}) async {
    final rows = await _db
        .customSelect(
          "SELECT evidence_id, path, upload_url FROM media_uploads WHERE state = 'pending' "
          'ORDER BY rowid LIMIT ?',
          variables: [Variable.withInt(limit)],
        )
        .get();
    return [
      for (final row in rows)
        PendingMedia(
          evidenceId: EventId(row.read<String>('evidence_id')),
          path: row.read<String>('path'),
          uploadUrl: switch (row.readNullable<String>('upload_url')) {
            final url? => Uri.parse(url),
            null => null,
          },
        ),
    ];
  }

  @override
  Future<void> rememberUploadUrl(EventId evidenceId, Uri uploadUrl) =>
      _db.customStatement(
        'UPDATE media_uploads SET upload_url = ? WHERE evidence_id = ?',
        ['$uploadUrl', evidenceId],
      );

  @override
  Future<void> markUploaded(EventId evidenceId) => _setMediaState(evidenceId, 'uploaded');

  @override
  Future<void> markMissing(EventId evidenceId) => _setMediaState(evidenceId, 'missing');

  Future<void> _setMediaState(EventId evidenceId, String state) => _db.customStatement(
    'UPDATE media_uploads SET state = ? WHERE evidence_id = ?',
    [state, evidenceId],
  );
```

`mobile/packages/fd_data/lib/src/media/tus_client.dart`:

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;

final class TusUploadException extends SyncFailure {
  TusUploadException(this.statusCode, String step) : super('tus $step: HTTP $statusCode');

  final int statusCode;
}

// A minimal tus 1.0.0 client: create, HEAD to resume, PATCH in chunks (plan §11: the
// published Dart tus clients are stale, so this is ours).
final class TusClient implements MediaGateway {
  TusClient({
    required this.endpoint,
    required http.Client httpClient,
    this.chunkSize = 256 * 1024,
  }) : _http = httpClient;

  final Uri endpoint;
  final http.Client _http;
  final int chunkSize;

  static const _tus = {'Tus-Resumable': '1.0.0'};

  @override
  Future<void> upload(
    PendingMedia media, {
    required Future<void> Function(Uri uploadUrl) onCreated,
  }) async {
    final file = File(media.path);
    if (!file.existsSync()) throw MediaFileMissing(media.evidenceId);
    final length = await file.length();
    try {
      var url = media.uploadUrl;
      var offset = url == null ? null : await _serverOffset(url);
      if (url == null || offset == null) {
        url = await _create(media.evidenceId, length);
        await onCreated(url);
        offset = 0;
      }
      await _send(file, url, offset, length);
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
  }

  // Null when the server no longer knows the upload (expired or gone): start again.
  Future<int?> _serverOffset(Uri url) async {
    final response = await _http.head(url, headers: _tus);
    if (response.statusCode == 404 || response.statusCode == 410) return null;
    if (response.statusCode != 200) throw TusUploadException(response.statusCode, 'HEAD');
    return int.parse(response.headers['upload-offset']!);
  }

  Future<Uri> _create(EventId evidenceId, int length) async {
    final response = await _http.post(
      endpoint,
      headers: {
        ..._tus,
        'Upload-Length': '$length',
        'Upload-Metadata': 'evidence_id ${base64Encode(utf8.encode(evidenceId))}',
      },
    );
    if (response.statusCode != 201) throw TusUploadException(response.statusCode, 'POST');
    return endpoint.resolve(response.headers['location']!);
  }

  Future<void> _send(File file, Uri url, int offset, int length) async {
    final raf = await file.open();
    try {
      while (offset < length) {
        await raf.setPosition(offset);
        final chunk = await raf.read(min(chunkSize, length - offset));
        final response = await _http.patch(
          url,
          headers: {
            ..._tus,
            'Upload-Offset': '$offset',
            'Content-Type': 'application/offset+octet-stream',
          },
          body: chunk,
        );
        if (response.statusCode != 204) {
          throw TusUploadException(response.statusCode, 'PATCH');
        }
        offset = int.parse(response.headers['upload-offset']!);
      }
    } finally {
      await raf.close();
    }
  }
}
```

Add `export 'src/media/tus_client.dart';` to `mobile/packages/fd_data/lib/fd_data.dart`.

- [ ] **Step 9: Run every mobile suite and the layer check, then commit** (a port changed: tech-lead review)

Run: `cd mobile && fvm dart format . && fvm flutter analyze packages apps tool test && fvm dart run tool/check_layers.dart && for p in packages/*; do find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue; (cd "$p" && fvm dart test -x integration) || exit 1; done`
Expected: `No issues found!`, `check_layers: OK`, every package passes.

```bash
git add mobile/packages/fd_application mobile/packages/fd_port_contracts mobile/packages/fd_data
git commit -m "feat(data): queue evidence photos with their event and upload them over tus"
```

---

### Task 13: device auth — enrolment client, rotating tokens, an authenticated HTTP client, and `SyncNow`

The device half of plan §6.1: enrol with a code and the device key, keep the token pair, refresh it (signed with the device key) before the access token expires or when the server answers `401`, and never refresh twice at once. A reused refresh token revokes the whole family (Task 2), so a double refresh would lock the device out. `SyncNow` runs one sync pass in the plan's order: metadata first, then media, then pull.

The Android Keystore `DeviceKey` and the encrypted `CredentialStore` are platform adapters in `farmer_app` (Phase 1b). This task defines their interfaces and ships test implementations.

**Files:**
- Create:
  - `mobile/packages/fd_data/lib/src/auth/{device_key,credential_store,enrolment_client,auth_session,authenticated_client}.dart`
  - `mobile/packages/fd_application/lib/src/sync/use_cases/sync_now.dart`
- Modify: `mobile/packages/fd_data/lib/fd_data.dart`, `mobile/packages/fd_application/lib/fd_application.dart`
- Test:
  - `mobile/packages/fd_data/test/auth/{enrolment_client,auth_session,authenticated_client}_test.dart`
  - `mobile/packages/fd_application/test/sync/sync_now_test.dart`

**Interfaces:**
- Consumes: `contracts/identity/v1/*` and the `token-response` fixture (Task 4); `PushPendingEvents` (Phase 0 Task 10), `UploadPendingMedia` (Task 12), `ApplyPulledEvents` (Task 7); `SyncFailure`, `DeviceContext`.
- Produces (exported from `package:fd_data/fd_data.dart`):
  - `abstract interface class DeviceKey { Future<Uint8List> publicKeyDer(); Future<Uint8List> sign(Uint8List message); }` — ECDSA P-256, SHA-256, DER (decision P1a-2)
  - `final class DeviceTokens({organizationId, accessToken, accessExpiresAt, refreshToken, refreshExpiresAt})` with `DeviceTokens.fromJson`
  - `abstract interface class CredentialStore { Future<DeviceTokens?> read(); Future<void> write(DeviceTokens tokens); Future<void> clear(); }`, `InMemoryCredentialStore`
  - `final class EnrolmentClient({required Uri baseUrl, required http.Client httpClient})` with `enrol({required DeviceContext device, required DeviceKey key, required String enrolmentCode, required String integrityToken}) -> Future<DeviceTokens>`; `EnrolmentRejected(statusCode, reason)`
  - `final class DeviceNotEnrolled extends SyncFailure`
  - `final class AuthSession({required Uri baseUrl, required http.Client httpClient, required CredentialStore store, required DeviceKey key, DateTime Function()? now, Duration skew = const Duration(minutes: 1)})` with `accessToken() -> Future<String>` and `refresh() -> Future<void>` (single-flight)
  - `final class AuthenticatedClient extends http.BaseClient` — `AuthenticatedClient(http.Client inner, AuthSession session)`
- Produces (exported from `package:fd_application/fd_application.dart`):
  - `final class SyncReport({pushed, deadLettered, uploaded, missingMedia, pulled, keptRaw, unavailable})` with `bool get complete`
  - `final class SyncNow({required PushPendingEvents push, required UploadPendingMedia upload, required ApplyPulledEvents pull, int maxPushBatches = 20, int maxUploadBatches = 10})` with `call() -> Future<SyncReport>`

- [ ] **Step 1: Write the failing `SyncNow` tests** — `mobile/packages/fd_application/test/sync/sync_now_test.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);

void main() {
  late InMemoryCaseEventStore store;
  late SequentialIds ids;

  setUp(() {
    store = InMemoryCaseEventStore();
    ids = SequentialIds();
  });

  Future<void> seed({required int events, required int photos}) async {
    await store.append([
      for (var i = 0; i < events; i++)
        EventDraft(
          eventId: ids.newEventId(),
          caseId: caseId,
          profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
          organizationId: device.organizationId,
          deviceId: device.deviceId,
          deviceTime: DateTime.utc(2026, 9, 28, 8),
          contentVersion: 'fixture-rice@0.1.0',
          payload: const EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
          mediaPath: i < photos ? '/files/$i.jpg' : null,
        ),
    ]);
  }

  SyncNow syncNow(
    SyncGateway push,
    MediaGateway media,
    PullGateway pull, {
    int pushBatch = 200,
  }) => SyncNow(
    push: PushPendingEvents(outbox: store, gateway: push, device: device, batchSize: pushBatch),
    upload: UploadPendingMedia(queue: store, gateway: media),
    pull: ApplyPulledEvents(gateway: pull, store: store),
  );

  PullPage emptyPage() =>
      PullPage(events: const [], nextCursor: 0, hasMore: false, serverTime: DateTime.utc(2026));

  test('pushes every batch, then uploads, then pulls', () async {
    await seed(events: 3, photos: 2);
    final media = FakeMediaGateway();
    final pull = FakePullGateway([emptyPage()]);

    final report = await syncNow(FakeSyncGateway(acceptAll), media, pull, pushBatch: 2)();

    expect(report.complete, isTrue);
    expect((report.pushed, report.uploaded, report.pulled), (3, 2, 0));
    expect(await store.pending(limit: 10), isEmpty);
    expect(await store.pendingMedia(limit: 10), isEmpty);
    expect(pull.cursors, [0]);
  });

  test('when push is unavailable, media and pull wait for the next run', () async {
    await seed(events: 1, photos: 1);
    final media = FakeMediaGateway();
    final pull = FakePullGateway([emptyPage()]);

    final report = await syncNow(
      FakeSyncGateway((_) => throw const SyncFailure('offline')),
      media,
      pull,
    )();

    expect(report.unavailable, contains('offline'));
    expect(media.uploaded, isEmpty);
    expect(pull.cursors, isEmpty);
  });

  test('events the server wants retried later do not loop the run', () async {
    await seed(events: 1, photos: 0);
    final push = FakeSyncGateway(
      (sent) => PushResult(
        accepted: const [],
        rejected: [
          RejectedEvent(eventId: sent.single.eventId, reason: 'invalid', retryable: true),
        ],
      ),
    );

    final report = await syncNow(push, FakeMediaGateway(), FakePullGateway([emptyPage()]))();

    expect(push.calls, hasLength(1));
    expect(report.complete, isTrue);
  });

  test('when an upload fails, pull waits for the next run', () async {
    await seed(events: 2, photos: 2);
    final pull = FakePullGateway([emptyPage()]);

    final report = await syncNow(
      FakeSyncGateway(acceptAll),
      FakeMediaGateway(failAfter: 1),
      pull,
    )();

    expect((report.pushed, report.uploaded), (2, 1));
    expect(report.unavailable, contains('offline'));
    expect(pull.cursors, isEmpty);
  });
}
```

Run: `cd mobile/packages/fd_application && fvm dart test test/sync/sync_now_test.dart`
Expected: compile error `Undefined name 'SyncNow'`.

- [ ] **Step 2: Write `SyncNow`** — `mobile/packages/fd_application/lib/src/sync/use_cases/sync_now.dart`

```dart
import 'apply_pulled_events.dart';
import 'push_pending_events.dart';
import 'upload_pending_media.dart';

final class SyncReport {
  const SyncReport({
    this.pushed = 0,
    this.deadLettered = 0,
    this.uploaded = 0,
    this.missingMedia = 0,
    this.pulled = 0,
    this.keptRaw = 0,
    this.unavailable,
  });

  final int pushed;
  final int deadLettered;
  final int uploaded;
  final int missingMedia;
  final int pulled;
  final int keptRaw;

  // Why the run stopped early; null when it finished.
  final String? unavailable;

  bool get complete => unavailable == null;
}

// One sync pass in plan §3.2 order: metadata first, then media, then pull. A step that
// can't reach the server ends the pass; the next pass starts again from the stores.
final class SyncNow {
  const SyncNow({
    required this.push,
    required this.upload,
    required this.pull,
    this.maxPushBatches = 20,
    this.maxUploadBatches = 10,
  });

  final PushPendingEvents push;
  final UploadPendingMedia upload;
  final ApplyPulledEvents pull;
  final int maxPushBatches;
  final int maxUploadBatches;

  Future<SyncReport> call() async {
    var pushed = 0;
    var deadLettered = 0;
    pushing:
    for (var n = 0; n < maxPushBatches; n++) {
      switch (await push()) {
        case NothingToPush():
          break pushing;
        case SyncUnavailable(:final message):
          return SyncReport(pushed: pushed, deadLettered: deadLettered, unavailable: message);
        case Pushed(:final accepted, deadLettered: final dead):
          pushed += accepted;
          deadLettered += dead;
          // Only retryable rejections left: they wait for the next pass.
          if (accepted + dead == 0) break pushing;
      }
    }

    var uploaded = 0;
    var missing = 0;
    uploading:
    for (var n = 0; n < maxUploadBatches; n++) {
      switch (await upload()) {
        case NothingToUpload():
          break uploading;
        case UploadUnavailable(:final message, uploaded: final done):
          return SyncReport(
            pushed: pushed,
            deadLettered: deadLettered,
            uploaded: uploaded + done,
            missingMedia: missing,
            unavailable: message,
          );
        case Uploaded(uploaded: final done, missing: final gone):
          uploaded += done;
          missing += gone;
      }
    }

    final pulled = await pull();
    return SyncReport(
      pushed: pushed,
      deadLettered: deadLettered,
      uploaded: uploaded,
      missingMedia: missing,
      pulled: switch (pulled) {
        PulledUpToDate(:final stored) => stored,
        PullUnavailable() => 0,
      },
      keptRaw: switch (pulled) {
        PulledUpToDate(:final keptRaw) => keptRaw,
        PullUnavailable() => 0,
      },
      unavailable: switch (pulled) {
        PullUnavailable(:final message) => message,
        PulledUpToDate() => null,
      },
    );
  }
}
```

Add `export 'src/sync/use_cases/sync_now.dart';` to `mobile/packages/fd_application/lib/fd_application.dart`.

Run: `cd mobile/packages/fd_application && fvm dart test`
Expected: all pass.

- [ ] **Step 3: Write the failing auth tests**

`mobile/packages/fd_data/test/auth/enrolment_client_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _fixtures = '../../../contracts/fixtures/v1';
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);

final class FixedKey implements DeviceKey {
  @override
  Future<Uint8List> publicKeyDer() async => Uint8List.fromList([1, 2, 3]);

  @override
  Future<Uint8List> sign(Uint8List message) async => Uint8List.fromList([9, ...message]);
}

void main() {
  test('enrols with the contract body and parses the token response', () async {
    late http.Request sent;
    final client = EnrolmentClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response(
          File('$_fixtures/token-response/valid/issued.json').readAsStringSync(),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final tokens = await client.enrol(
      device: device,
      key: FixedKey(),
      enrolmentCode: 'ABCD-EFGH-23',
      integrityToken: 'local-dev',
    );

    expect(sent.url.path, '/v1/devices/enrol');
    expect(jsonDecode(sent.body), {
      'device_id': device.deviceId,
      'organization_id': device.organizationId,
      'public_key': base64Encode([1, 2, 3]),
      'enrolment_code': 'ABCD-EFGH-23',
      'integrity_token': 'local-dev',
    });
    expect(tokens.organizationId, device.organizationId);
    expect(tokens.accessExpiresAt, DateTime.utc(2026, 9, 28, 9));
    expect(tokens.refreshToken, startsWith('fixture-refresh'));
  });

  test('a refusal carries the server reason', () async {
    final client = EnrolmentClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient(
        (_) async => http.Response(jsonEncode({'detail': 'invalid_code'}), 403),
      ),
    );

    await expectLater(
      client.enrol(device: device, key: FixedKey(), enrolmentCode: 'X', integrityToken: 'local-dev'),
      throwsA(
        isA<EnrolmentRejected>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.reason, 'reason', 'invalid_code'),
      ),
    );
  });
}
```

`mobile/packages/fd_data/test/auth/auth_session_test.dart`:

```dart
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

final now = DateTime.utc(2026, 9, 28, 8);

DeviceTokens tokens(String access, {required DateTime accessExpiresAt}) => DeviceTokens(
  organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  accessToken: access,
  accessExpiresAt: accessExpiresAt,
  refreshToken: 'refresh-$access',
  refreshExpiresAt: accessExpiresAt.add(const Duration(days: 90)),
);

String tokenResponse(String access) => jsonEncode({
  'organization_id': '01920000-0000-7000-8000-0000000000a1',
  'access_token': access,
  'access_expires_at': '2026-09-28T10:00:00.000Z',
  'refresh_token': 'refresh-$access',
  'refresh_expires_at': '2026-12-27T10:00:00.000Z',
});

final class EchoKey implements DeviceKey {
  @override
  Future<Uint8List> publicKeyDer() async => Uint8List(0);

  @override
  Future<Uint8List> sign(Uint8List message) async => Uint8List.fromList([7, ...message]);
}

void main() {
  late InMemoryCredentialStore store;

  setUp(() => store = InMemoryCredentialStore());

  AuthSession session(MockClient client) => AuthSession(
    baseUrl: Uri.parse('http://api.test'),
    httpClient: client,
    store: store,
    key: EchoKey(),
    now: () => now,
  );

  test('a fresh access token is used as it is', () async {
    await store.write(tokens('a1', accessExpiresAt: now.add(const Duration(hours: 1))));
    final client = MockClient((_) async => fail('no request expected'));

    expect(await session(client).accessToken(), 'a1');
  });

  test('a token about to expire is refreshed with a signed request', () async {
    await store.write(tokens('a1', accessExpiresAt: now.add(const Duration(seconds: 30))));
    late http.Request sent;
    final client = MockClient((request) async {
      sent = request;
      return http.Response(tokenResponse('a2'), 200);
    });

    expect(await session(client).accessToken(), 'a2');
    expect(sent.url.path, '/v1/auth/refresh');
    expect(jsonDecode(sent.body), {
      'refresh_token': 'refresh-a1',
      'signature': base64Encode([7, ...utf8.encode('refresh-a1')]),
    });
    expect((await store.read())!.refreshToken, 'refresh-a2');
  });

  test('concurrent callers share one refresh', () async {
    await store.write(tokens('a1', accessExpiresAt: now));
    var refreshes = 0;
    final gate = Completer<void>();
    final client = MockClient((_) async {
      refreshes++;
      await gate.future;
      return http.Response(tokenResponse('a2'), 200);
    });
    final auth = session(client);

    final both = Future.wait([auth.accessToken(), auth.accessToken()]);
    gate.complete();

    expect(await both, ['a2', 'a2']);
    expect(refreshes, 1);
  });

  test('a refused refresh forgets the tokens: the device must enrol again', () async {
    await store.write(tokens('a1', accessExpiresAt: now));
    final client = MockClient((_) async => http.Response('{"detail":"reused"}', 401));

    await expectLater(
      session(client).accessToken(),
      throwsA(isA<DeviceNotEnrolled>().having((e) => e, 'is a SyncFailure', isA<SyncFailure>())),
    );
    expect(await store.read(), isNull);
  });

  test('without tokens the device is not enrolled', () async {
    await expectLater(
      session(MockClient((_) async => fail('no request expected'))).accessToken(),
      throwsA(isA<DeviceNotEnrolled>()),
    );
  });
}
```

`mobile/packages/fd_data/test/auth/authenticated_client_test.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

final class EchoKey implements DeviceKey {
  @override
  Future<Uint8List> publicKeyDer() async => Uint8List(0);

  @override
  Future<Uint8List> sign(Uint8List message) async => message;
}

void main() {
  late InMemoryCredentialStore store;
  final seen = <String?>[];

  setUp(() async {
    seen.clear();
    store = InMemoryCredentialStore();
    await store.write(
      DeviceTokens(
        organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        accessToken: 'old',
        accessExpiresAt: DateTime.utc(2099),
        refreshToken: 'refresh-old',
        refreshExpiresAt: DateTime.utc(2099),
      ),
    );
  });

  // /x answers 401 to the "old" token (and to everything when alwaysRefuse is set).
  http.Client client({bool alwaysRefuse = false}) {
    final api = MockClient((request) async {
      if (request.url.path == '/v1/auth/refresh') {
        return http.Response(
          jsonEncode({
            'organization_id': '01920000-0000-7000-8000-0000000000a1',
            'access_token': 'new',
            'access_expires_at': '2099-01-01T00:00:00.000Z',
            'refresh_token': 'refresh-new',
            'refresh_expires_at': '2099-01-01T00:00:00.000Z',
          }),
          200,
        );
      }
      seen.add(request.headers['Authorization']);
      final refused = alwaysRefuse || request.headers['Authorization'] == 'Bearer old';
      return http.Response(refused ? 'expired' : request.body, refused ? 401 : 200);
    });
    final session = AuthSession(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: api,
      store: store,
      key: EchoKey(),
    );
    return AuthenticatedClient(api, session);
  }

  test('adds the bearer token, and on 401 refreshes and retries once with the body', () async {
    final response = await client().post(Uri.parse('http://api.test/x'), body: 'payload');

    expect(seen, ['Bearer old', 'Bearer new']);
    expect((response.statusCode, response.body), (200, 'payload'));
  });

  test('a second 401 is returned as it is, never looped', () async {
    final response = await client(alwaysRefuse: true).get(Uri.parse('http://api.test/x'));

    expect(response.statusCode, 401);
    expect(seen, hasLength(2));
  });
}
```

Run: `cd mobile/packages/fd_data && fvm dart test test/auth`
Expected: compile errors: `Undefined name 'EnrolmentClient'`, `'AuthSession'`, `'AuthenticatedClient'`.

- [ ] **Step 4: Write the auth adapters**

`mobile/packages/fd_data/lib/src/auth/device_key.dart`:

```dart
import 'dart:typed_data';

// The device's enrolment key (decision P1a-2). On Android it lives in the Keystore and
// never leaves it; farmer_app provides that adapter in Phase 1b.
abstract interface class DeviceKey {
  // SubjectPublicKeyInfo, DER.
  Future<Uint8List> publicKeyDer();

  // SHA256withECDSA over message, DER-encoded.
  Future<Uint8List> sign(Uint8List message);
}
```

`mobile/packages/fd_data/lib/src/auth/credential_store.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

final class DeviceTokens {
  const DeviceTokens({
    required this.organizationId,
    required this.accessToken,
    required this.accessExpiresAt,
    required this.refreshToken,
    required this.refreshExpiresAt,
  });

  // contracts/identity/v1/token-response.schema.json
  factory DeviceTokens.fromJson(Map<String, Object?> json) => DeviceTokens(
    organizationId: OrganizationId(json['organization_id']! as String),
    accessToken: json['access_token']! as String,
    accessExpiresAt: DateTime.parse(json['access_expires_at']! as String),
    refreshToken: json['refresh_token']! as String,
    refreshExpiresAt: DateTime.parse(json['refresh_expires_at']! as String),
  );

  final OrganizationId organizationId;
  final String accessToken;
  final DateTime accessExpiresAt;
  final String refreshToken;
  final DateTime refreshExpiresAt;
}

// Where the token pair lives. On Android, encrypted storage in farmer_app (Phase 1b).
abstract interface class CredentialStore {
  Future<DeviceTokens?> read();

  Future<void> write(DeviceTokens tokens);

  Future<void> clear();
}

final class InMemoryCredentialStore implements CredentialStore {
  DeviceTokens? _tokens;

  @override
  Future<DeviceTokens?> read() async => _tokens;

  @override
  Future<void> write(DeviceTokens tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;
}
```

`mobile/packages/fd_data/lib/src/auth/enrolment_client.dart`:

```dart
import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:http/http.dart' as http;

import 'credential_store.dart';
import 'device_key.dart';

// The server refused enrolment; reason is one of the contract's rejection codes.
final class EnrolmentRejected implements Exception {
  const EnrolmentRejected(this.statusCode, this.reason);

  final int statusCode;
  final String reason;

  @override
  String toString() => 'EnrolmentRejected($statusCode, $reason)';
}

// POST /v1/devices/enrol (contracts/identity/v1). Enrolment is a user-facing step
// (Phase 1b first run), so a refusal is its own exception, not a SyncFailure.
final class EnrolmentClient {
  EnrolmentClient({required this.baseUrl, required http.Client httpClient})
    : _http = httpClient;

  final Uri baseUrl;
  final http.Client _http;

  Future<DeviceTokens> enrol({
    required DeviceContext device,
    required DeviceKey key,
    required String enrolmentCode,
    required String integrityToken,
  }) async {
    final http.Response response;
    try {
      response = await _http.post(
        baseUrl.resolve('/v1/devices/enrol'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'device_id': device.deviceId,
          'organization_id': device.organizationId,
          'public_key': base64Encode(await key.publicKeyDer()),
          'enrolment_code': enrolmentCode,
          'integrity_token': integrityToken,
        }),
      );
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode != 200) {
      throw EnrolmentRejected(response.statusCode, _reason(text));
    }
    return DeviceTokens.fromJson(jsonDecode(text) as Map<String, Object?>);
  }

  static String _reason(String body) {
    try {
      return (jsonDecode(body) as Map<String, Object?>)['detail'] as String? ?? body;
    } on FormatException {
      return body;
    }
  }
}
```

`mobile/packages/fd_data/lib/src/auth/auth_session.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:http/http.dart' as http;

import 'credential_store.dart';
import 'device_key.dart';

// No tokens, or the server refused the refresh: the device has to enrol again.
final class DeviceNotEnrolled extends SyncFailure {
  const DeviceNotEnrolled() : super('device not enrolled');
}

// Holds the device's token pair and refreshes it (decision P1a-3). One refresh at a
// time: a refresh token is single-use, and reusing one revokes the whole family.
final class AuthSession {
  AuthSession({
    required this.baseUrl,
    required http.Client httpClient,
    required this.store,
    required this.key,
    DateTime Function()? now,
    this.skew = const Duration(minutes: 1),
  }) : _http = httpClient,
       _now = now ?? DateTime.now;

  final Uri baseUrl;
  final CredentialStore store;
  final DeviceKey key;
  final Duration skew;
  final http.Client _http;
  final DateTime Function() _now;
  Future<void>? _refreshing;

  Future<String> accessToken() async {
    var tokens = await store.read();
    if (tokens == null) throw const DeviceNotEnrolled();
    if (!tokens.accessExpiresAt.isAfter(_now().toUtc().add(skew))) {
      await refresh();
      tokens = await store.read();
      if (tokens == null) throw const DeviceNotEnrolled();
    }
    return tokens.accessToken;
  }

  Future<void> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    final tokens = await store.read();
    if (tokens == null) throw const DeviceNotEnrolled();
    final signature = await key.sign(
      Uint8List.fromList(utf8.encode(tokens.refreshToken)),
    );
    final http.Response response;
    try {
      response = await _http.post(
        baseUrl.resolve('/v1/auth/refresh'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'refresh_token': tokens.refreshToken,
          'signature': base64Encode(signature),
        }),
      );
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
    if (response.statusCode == 401) {
      await store.clear();
      throw const DeviceNotEnrolled();
    }
    if (response.statusCode != 200) {
      throw SyncFailure('refresh: HTTP ${response.statusCode}');
    }
    await store.write(
      DeviceTokens.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>,
      ),
    );
  }
}
```

`mobile/packages/fd_data/lib/src/auth/authenticated_client.dart`:

```dart
import 'package:http/http.dart' as http;

import 'auth_session.dart';

// Adds the device's bearer token. On a 401 it refreshes once and retries once; a second
// 401 goes back to the caller.
final class AuthenticatedClient extends http.BaseClient {
  AuthenticatedClient(this._inner, this._session);

  final http.Client _inner;
  final AuthSession _session;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final first = await _inner.send(_withToken(request, await _session.accessToken()));
    if (first.statusCode != 401) return first;
    await first.stream.drain<void>();
    await _session.refresh();
    return _inner.send(_withToken(request, await _session.accessToken()));
  }

  // A request can be sent only once, so each attempt sends a copy.
  static http.Request _withToken(http.BaseRequest original, String token) {
    if (original is! http.Request) {
      throw ArgumentError.value(original, 'request', 'only http.Request can be retried');
    }
    return http.Request(original.method, original.url)
      ..followRedirects = original.followRedirects
      ..persistentConnection = original.persistentConnection
      ..headers.addAll(original.headers)
      ..headers['Authorization'] = 'Bearer $token'
      ..bodyBytes = original.bodyBytes;
  }

  @override
  void close() => _inner.close();
}
```

Add to `mobile/packages/fd_data/lib/fd_data.dart`:

```dart
export 'src/auth/auth_session.dart';
export 'src/auth/authenticated_client.dart';
export 'src/auth/credential_store.dart';
export 'src/auth/device_key.dart';
export 'src/auth/enrolment_client.dart';
```

- [ ] **Step 5: Run every mobile suite and the layer check, then commit**

Run: `cd mobile && fvm dart format . && fvm flutter analyze packages apps tool test && fvm dart run tool/check_layers.dart && for p in packages/*; do find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue; (cd "$p" && fvm dart test -x integration) || exit 1; done`
Expected: `No issues found!`, `check_layers: OK`, every package passes.

```bash
git add mobile/packages/fd_application mobile/packages/fd_data
git commit -m "feat(data): device enrolment, single-flight token refresh, authenticated client and SyncNow"
```

---

### Task 14: the Phase 1a exit test, in CI

This task is the **Phase 1a exit criterion**. On a real local stack, one test:
1. writes a case offline to a drift file: open, consent, one diagnosed leaf photo;
2. closes and reopens the database (an app restart);
3. enrols the device with a real ECDSA P-256 key and an enrolment code;
4. runs `SyncNow`: 4 events pushed, 1 photo uploaded through tusd, nothing pulled back (the device never gets its own events);
5. refreshes the token (the server checks the device-key signature) and syncs again with nothing left to do;
6. re-pushes the case's events directly: every one comes back as a duplicate.

**Files:**
- Create:
  - `mobile/packages/fd_data/test/support/ecdsa_p256_key.dart`
  - `mobile/packages/fd_data/test/p1a_exit_test.dart` (tag `integration`)
- Modify: `mobile/packages/fd_data/pubspec.yaml` (dev: `pointycastle`), `.github/workflows/ci.yml` (`e2e` job), `README.md` (Getting started)

**Interfaces:**
- Consumes: everything from Tasks 1–13, plus `PlaceholderModel` and the `confident_blb` fixture (Phase 0 Task 8).
- Produces: `EcdsaP256TestKey implements DeviceKey` (test-only); the CI `e2e` job runs both exit tests against Postgres, SeaweedFS, tusd and the API.
- Environment: `FASOL_API_URL` (default `http://localhost:8000`), `FASOL_TUS_URL` (default `http://localhost:1080/v1/media/`), `FASOL_ORG_ID` and `FASOL_ENROLMENT_CODE` (required; the code must belong to that organisation).

- [ ] **Step 1: Add the test-only signer**

```bash
cd mobile/packages/fd_data && fvm dart pub add dev:pointycastle:4.0.0
```

`mobile/packages/fd_data/test/support/ecdsa_p256_key.dart`:

```dart
import 'dart:math';
import 'dart:typed_data';

import 'package:fd_data/fd_data.dart';
import 'package:pointycastle/export.dart';

// A software P-256 key for tests; on a phone the key lives in Android Keystore (Phase 1b).
final class EcdsaP256TestKey implements DeviceKey {
  EcdsaP256TestKey() {
    final random = Random.secure();
    final seed = _toBigInt([for (var i = 0; i < 32; i++) random.nextInt(256)]);
    final d = seed % (_domain.n - BigInt.one) + BigInt.one;
    _private = ECPrivateKey(d, _domain);
    _publicPoint = (_domain.G * d)!;
  }

  static final _domain = ECDomainParameters('secp256r1');

  // SubjectPublicKeyInfo header for an uncompressed P-256 point (65 bytes follow).
  static const _spkiPrefix = [
    0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, //
    0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00,
  ];

  late final ECPrivateKey _private;
  late final ECPoint _publicPoint;

  @override
  Future<Uint8List> publicKeyDer() async =>
      Uint8List.fromList([..._spkiPrefix, ..._publicPoint.getEncoded(false)]);

  @override
  Future<Uint8List> sign(Uint8List message) async {
    // Deterministic ECDSA (RFC 6979), so no random source is needed.
    final signer = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))
      ..init(true, PrivateKeyParameter<ECPrivateKey>(_private));
    final signature = signer.generateSignature(message) as ECSignature;
    final r = _derInteger(signature.r);
    final s = _derInteger(signature.s);
    return Uint8List.fromList([0x30, r.length + s.length, ...r, ...s]);
  }

  static List<int> _derInteger(BigInt value) {
    var bytes = _toBytes(value);
    if (bytes.first & 0x80 != 0) bytes = [0, ...bytes];
    return [0x02, bytes.length, ...bytes];
  }

  static List<int> _toBytes(BigInt value) {
    final out = <int>[];
    for (var v = value; v > BigInt.zero; v >>= 8) {
      out.insert(0, (v & BigInt.from(0xff)).toInt());
    }
    return out.isEmpty ? [0] : out;
  }

  static BigInt _toBigInt(List<int> bytes) =>
      bytes.fold(BigInt.zero, (acc, b) => (acc << 8) | BigInt.from(b));
}
```

- [ ] **Step 2: Write the exit test** — `mobile/packages/fd_data/test/p1a_exit_test.dart`

```dart
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import 'support/ecdsa_p256_key.dart';

final _env = Platform.environment;
final api = Uri.parse(_env['FASOL_API_URL'] ?? 'http://localhost:8000');
final tus = Uri.parse(_env['FASOL_TUS_URL'] ?? 'http://localhost:1080/v1/media/');
const pack = 'fixture-rice@0.1.0';
const _uuid = Uuid();

// Real UUIDv7 ids: event ids are global on the server, so every run needs fresh ones.
final class UuidIds implements IdGenerator {
  @override
  EventId newEventId() => EventId(_uuid.v7());
}

void main() {
  test('Phase 1a exit: an offline case survives a restart, then syncs through an enrolled device',
      () async {
    final code = _env['FASOL_ENROLMENT_CODE'];
    final org = _env['FASOL_ORG_ID'];
    if (code == null || org == null) {
      fail('set FASOL_ORG_ID and FASOL_ENROLMENT_CODE (phase-1a-plan.md Task 14)');
    }
    final device = DeviceContext(
      organizationId: OrganizationId(org),
      deviceId: DeviceId(_uuid.v7()),
    );
    final caseId = CaseId(_uuid.v7());
    final profileId = ProfileId(_uuid.v7());
    final dir = await Directory.systemTemp.createTemp('fd_p1a_exit');
    addTearDown(() => dir.delete(recursive: true));
    final dbFile = File('${dir.path}/fasol.sqlite');
    final photo = File('${dir.path}/leaf.jpg')
      ..writeAsBytesSync([for (var i = 0; i < 300 * 1024; i++) i % 251]);

    final placeholder = PlaceholderModel.fromJson(
      jsonDecode(
        File('../../../contracts/fixtures/v1/placeholder/confident_blb.json').readAsStringSync(),
      ) as Map<String, Object?>,
    );
    final rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {pack: CaseRules(modelEligible: {EvidenceType.leafCloseup})},
    );
    final models = InMemoryModelRegistry(
      activeVersion: placeholder.modelVersion,
      installed: {
        placeholder.modelVersion: InstalledModel(
          model: placeholder,
          calibration: const Calibration(
            temperature: 1,
            defaultFloor: 0.5,
            verySureAt: 0.85,
            fairlySureAt: 0.65,
          ),
        ),
      },
    );
    final clock = FixedClock(DateTime.now().toUtc());
    final ids = UuidIds();

    // 1. Offline: nothing below touches the network.
    var db = FasolDatabase.file(dbFile);
    var store = DriftCaseEventStore(db);
    expect(
      await HandleCaseCommand(
        store: store, rules: rules, models: models, clock: clock, ids: ids, device: device,
      )(caseId: caseId, profileId: profileId,
          command: const OpenCase(cropId: 'rice', unionId: 'fixture-union')),
      isA<CaseUpdated>(),
    );
    expect(
      await RecordConsent(store: store, rules: rules, clock: clock, ids: ids, device: device)(
        profileId: profileId,
        command: const GrantConsent(consentTextVersion: 'bn-2026-09-v1'),
      ),
      isA<ConsentRecorded>(),
    );
    expect(
      await DiagnoseEvidence(
        store: store, rules: rules, models: models, clock: clock, ids: ids, device: device,
      )(caseId: caseId, profileId: profileId, imagePath: photo.path,
          evidenceType: EvidenceType.leafCloseup),
      isA<Diagnosed>().having((d) => d.result.abstain, 'abstain', isFalse),
    );

    // 2. An app restart.
    await db.close();
    db = FasolDatabase.file(dbFile);
    store = DriftCaseEventStore(db);
    addTearDown(db.close);
    expect(await store.pending(limit: 10), hasLength(4));
    expect(await store.pendingMedia(limit: 10), hasLength(1));

    // 3. Enrolment with a real P-256 key.
    final raw = http.Client();
    addTearDown(raw.close);
    final key = EcdsaP256TestKey();
    final credentials = InMemoryCredentialStore();
    await credentials.write(
      await EnrolmentClient(baseUrl: api, httpClient: raw).enrol(
        device: device,
        key: key,
        enrolmentCode: code,
        integrityToken: 'local-dev',
      ),
    );
    final session = AuthSession(baseUrl: api, httpClient: raw, store: credentials, key: key);
    final authed = AuthenticatedClient(raw, session);
    final pushClient = SyncPushClient(baseUrl: api, httpClient: authed, authHeaders: const {});
    SyncNow syncNow() => SyncNow(
      push: PushPendingEvents(outbox: store, gateway: pushClient, device: device),
      upload: UploadPendingMedia(
        queue: store,
        gateway: TusClient(endpoint: tus, httpClient: authed),
      ),
      pull: ApplyPulledEvents(
        gateway: SyncPullClient(baseUrl: api, httpClient: authed),
        store: store,
      ),
    );

    // 4. One sync pass: metadata, then the photo, then pull.
    final first = await syncNow()();
    expect(first.complete, isTrue, reason: first.unavailable);
    expect(
      (first.pushed, first.deadLettered, first.uploaded, first.pulled),
      (4, 0, 1, 0),
    );
    expect(await store.pending(limit: 10), isEmpty);
    expect(await store.pendingMedia(limit: 10), isEmpty);
    final upload = await db.customSelect('SELECT upload_url FROM media_uploads').getSingle();
    final head = await authed.head(
      Uri.parse(upload.read<String>('upload_url')),
      headers: {'Tus-Resumable': '1.0.0'},
    );
    expect(head.headers['upload-offset'], '${photo.lengthSync()}');

    // 5. A refresh signed with the device key, then a pass with nothing left to do.
    await session.refresh();
    final second = await syncNow()();
    expect((second.complete, second.pushed, second.uploaded), (true, 0, 0));

    // 6. Idempotent: the same events again are all duplicates.
    final again = await pushClient.push(
      deviceId: device.deviceId,
      events: await store.eventsFor(caseId),
    );
    expect([for (final a in again.accepted) a.duplicate], everyElement(isTrue));
    expect(again.rejected, isEmpty);
  });
}
```

- [ ] **Step 3: Run it with the stack stopped, to see it fail for the right reason**

Run: `cd mobile/packages/fd_data && FASOL_ORG_ID=01920000-0000-7000-8000-0000000000a1 FASOL_ENROLMENT_CODE=NONE fvm dart test -t integration test/p1a_exit_test.dart`
Expected: FAIL at step 3 with `SyncFailure: network error: Connection refused`. Steps 1–2 already passed: the offline part never needed the network.

- [ ] **Step 4: Start the stack and run both exit tests**

In a second terminal at the repo root: `make up && make migrate && make api`. Then, back at the repo root:

```bash
export FASOL_ORG_ID=01920000-0000-7000-8000-0000000000a1
export FASOL_ENROLMENT_CODE=$(make -s enrolment-code ORG=$FASOL_ORG_ID)
cd mobile/packages/fd_data && fvm dart test -t integration
```

Expected: 2 tests passed (Phase 0 and Phase 1a exit).

Then check the server side:

```bash
docker compose -f infra/docker-compose.yml exec db psql -U fasol_owner -d fasol -c \
  "SELECT (SELECT count(*) FROM identity.devices) AS devices, (SELECT count(*) FROM media.objects) AS media"
```

Expected: both counts went up by one since before the run. With `make worker` running for 10 seconds, `consent.ledger` gains the run's `granted` row.

- [ ] **Step 5: Run both exit tests in CI** — `.github/workflows/ci.yml`, job `e2e`

After the `start the backend` step, add:

```yaml
      - name: start SeaweedFS and tusd, and issue an enrolment code
        working-directory: backend
        env:
          ORG: 01920000-0000-7000-8000-0000000000a1
        run: |
          docker run -d --name s3 --network host chrislusf/seaweedfs:4.46 \
            server -s3 -dir=/data -ip.bind=0.0.0.0
          curl -sf --retry 30 --retry-connrefused --retry-delay 1 -X PUT http://localhost:8333/fasol-media > /dev/null
          docker run -d --name tusd --network host \
            -e AWS_ACCESS_KEY_ID="fasol-local" -e AWS_SECRET_ACCESS_KEY="fasol-local" -e AWS_REGION="us-east-1" \
            tusproject/tusd:v2.10.0 -port=1080 -base-path=/v1/media/ -max-size=5242880 \
            -s3-bucket=fasol-media -s3-endpoint=http://localhost:8333 \
            "-hooks-http=http://localhost:8000/v1/media/hooks?token=local-hook-token" \
            -hooks-enabled-events=pre-create,post-finish -hooks-http-forward-headers=Authorization
          curl -s --retry 30 --retry-connrefused --retry-delay 1 -o /dev/null http://localhost:1080/v1/media/
          echo "FASOL_ORG_ID=$ORG" >> "$GITHUB_ENV"
          echo "FASOL_ENROLMENT_CODE=$(uv run fasol-enrolment-code --organization-id "$ORG" --max-uses 5)" >> "$GITHUB_ENV"
```

Rename the `Phase 0 exit test` step to `Phase 0 and Phase 1a exit tests` (its command, `dart test -t integration`, already runs both), and extend the failure step:

```yaml
      - name: backend and tusd logs
        if: failure()
        run: |
          cat "$RUNNER_TEMP/api.log"
          docker logs tusd
```

Run: `actionlint .github/workflows/ci.yml`
Expected: no findings.

- [ ] **Step 6: Update Getting started** — in `README.md`, add to the "Getting started" list:

```markdown
- `make up` starts Postgres, Redis, SeaweedFS (S3) and tusd, and creates the `fasol-media` bucket.
- `make worker` runs the outbox dispatcher (consent and other integration events).
- `make enrolment-code ORG=<organisation uuid>` issues a device enrolment code (local only accepts
  the integrity token `local-dev`).
```

- [ ] **Step 7: Run every suite, then commit**

Run: `cd mobile && fvm dart format . && fvm flutter analyze packages apps tool test && fvm dart run tool/check_layers.dart && for p in packages/*; do find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue; (cd "$p" && fvm dart test -x integration) || exit 1; done && cd ../backend && uv run pytest -q`
Expected: everything passes.

```bash
git add mobile/packages/fd_data .github/workflows/ci.yml README.md
git commit -m "test(data): Phase 1a exit test — offline case, restart, enrolment, sync, upload, refresh"
```

Push the branch and open the PR. **The `e2e` job must go green on it**: that is the Phase 1a exit.

---

## Phase 1a exit checklist

- [ ] The owner has confirmed decisions P1a-1 to P1a-11, or changed them before Task 1 starts.
- [ ] Tasks 1–14 are merged and `ci-ok` is green on `main`; the `e2e` job runs both exit tests.
- [ ] The Task 14 exit test passes against the local stack on at least two machines.
- [ ] The contract changes (identity v1, pull response, consent payloads) merged with two approvals.
- [ ] Phase 0 leftovers are closed: PR #8 merged; T13 done or re-dated; T14 spike results recorded in ADR-0002, S4 in particular.
- [ ] `phase-1b-plan.md` is written from the S4 result and the merged content-pack schema. Its first tasks are the `fd_content` runtime, the Android Keystore `DeviceKey` and encrypted `CredentialStore`, and background sync (WorkManager in Dart, or the native Kotlin worker if S4 failed).
- [ ] `status.yaml`, `Project_Status.md` and `log.md` are updated.

---

## Self-review record

**Spec coverage** (plan §12 Phase 1 and amendment-01, the parts in 1a):

| Spec item | Task |
|---|---|
| `fd_data`: event store | T1 |
| `fd_data`: outbox + dead-letter | T1 |
| `fd_data`: sync (push from drift, pull, one ordered pass) | T6, T7, T13 |
| `fd_data`: enrolment | T13 (device), T2–T4 (server) |
| `fd_data`: tus client | T12 |
| Backend: identity (enrolment, rotating tokens, revocation of a family, `device_profiles` membership) | T2–T5 |
| Backend: consent (append-only, withdrawal wins, fan-out event) | T8 (contract + device), T9 (server) |
| Backend: cases (membership on push, pull with a safe high-water mark) | T5, T6 |
| Backend: media (tusd, S3, evidence-keyed uploads) | T11 |
| Amendment §3.3: `CaseEventStore` + `EventOutbox` drift adapter; `ApplyPulledEvents` | T1, T7 |
| Amendment §4.3: the arq job that runs the dispatcher | T10 |
| Amendment §5: one contract suite per port, run by the fake and the real adapter | T1, T7, T12 |
| Amendment §6: independence and simple-module import-linter contracts | T5, T11 |
| Plan §4.3 endpoints: enrol, refresh, push membership, pull, tusd | T4, T5, T6, T11 |

**Moved to Phase 1b:** the `fd_content` runtime and `Catalogue` (they need PR #8's schema); the backend `content` module and `GET /v1/manifest`; `CaseQueries` and the read-model tables (amendment-01 §7: no query port before a screen uses it); every screen; the Keystore and encrypted-storage adapters; WorkManager-driven sync; Flutter Sentry.

**Deliberate deviations** (none changes an approved decision):
1. Phase 1 is split into 1a and 1b, so 1a doesn't wait for PR #8.
2. Play Integrity verification waits for A7/A13. Until then enrolment fails closed everywhere except `local`.
3. The server-side EXIF strip and the review page's "image pending" state move to Phase 2 (Task 11).
4. `POST /v1/profiles/{id}/handover` moves to Phase 2, because its one-time code comes from the review page. Pull is tested by moving a profile in the database.
5. The free-space check before drift migrations arrives with the first numbered migration, after the week-6 release. Schema v1 is edited in place until then.
6. Pull carries device-authored events only; server-authored events join it in Phase 2 as an additive contract change.
7. The `X-Dev-*` headers stay accepted in `local`, so the Phase 0 exit test and local tools keep working.

**Placeholder scan:** every code step has complete code. The deliberate fill-ins are environment values: the organisation id and enrolment code in Task 14, and `$REPO` in the Task 11 smoke test.

**Name consistency** across Tasks 1–14:
- Dart: `FasolDatabase`, `DriftCaseEventStore`, `EventDraft.mediaPath`, `PendingMedia`, `MediaQueue.pendingMedia` / `rememberUploadUrl` / `markUploaded` / `markMissing`, `MediaGateway.upload(…, onCreated:)`, `MediaFileMissing`, `PulledEvent`, `PullPage`, `PullGateway.pull`, `PulledEventStore.pullCursor` / `applyPage` / `rawEvents` / `promoteRaw`, `ApplyPulledEvents.retryRaw`, `UploadPendingMedia`, `SyncNow`, `SyncReport`, `DeviceKey`, `DeviceTokens`, `CredentialStore`, `EnrolmentClient.enrol`, `AuthSession.accessToken` / `refresh`, `AuthenticatedClient`, `DeviceNotEnrolled`, `SyncPullClient`, `TusClient`, `ConsentRules.statusOf` / `decide`, `RecordConsent`, `caseEventStoreContract`, `pulledEventStoreContract`, `mediaQueueContract`, `contractDraft`, `contractForeignEvent`.
- Python: `EnrolDevice`, `RefreshTokens`, `AuthenticateDevice`, `IssueEnrolmentCode`, `ProfileMemberships.claim_or_verify` / `profiles_of`, `ProfileAccess`, `IngestEvents(uow_factory=, profiles=)`, `UnitOfWork.lock_organisation`, `CaseEventRepository.page`, `PulledRecord`, `PullEvents`, `RecordConsentEvent`, `CONSENT_WITHDRAWN`, `MediaHooks.pre_create` / `post_finish`, `SqlMediaRepository`, `build_subscribers`, `dispatch_outbox`.
- Migrations chain `0003_identity` → `0004_device_profiles` → `0005_pull_index` → `0006_consent` → `0007_media`, which fixes the backend order: T2, T3, T4, T5, T6, T10, T9, T11.
