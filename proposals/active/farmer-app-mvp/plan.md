# Fasol Doctor — Farmer App MVP: Master Build Plan (rev 3)

> **For agentic workers:** This is the master plan (architecture, contracts, environment, process, roadmap). Each phase gets its own task-level plan (`phase-N-plan.md`, bite-sized TDD steps) written just before that phase starts. Use superpowers:subagent-driven-development or superpowers:executing-plans on those phase plans, never directly on this file.

**Goal:** Ship an offline-first Flutter Android app that takes a smallholder rice farmer from "my crop looks sick" to a spoken, honest diagnosis, an actionable treatment plan, a human escalation path and a closed follow-up loop. A thin FastAPI backend handles sync, content, escalation and alerts. Target: BRAC pilot, **go-live week of 18 January 2027**.

**Architecture:** Flutter app split into pure-Dart domain, inference, data/sync and content packages so the later field worker console can reuse them. The model returns raw scores only. A single domain `DecisionPolicy` turns the evidence for the whole case into the PRD's inference-contract result: candidates, abstain, band. Treatment, urgency and copy come from a versioned content pack ("rules decide, AI explains"). Every case is an append-only event log, pinned to the content and model versions it started with, that syncs through an outbox. The backend is a modular FastAPI monolith on Postgres/PostGIS with row-level security (RLS), plus a server-rendered review page that keeps the escalation promise until the console exists.

**Tech stack:** Flutter 3.41.7 / Dart 3.11.5 (pinned with fvm), Riverpod, drift (SQLite), workmanager, LiteRT (package chosen in Phase 0), just_audio, Python 3.12 + FastAPI + SQLAlchemy 2 + Alembic, PostgreSQL 16 + PostGIS, Redis + arq, S3-compatible storage + tusd, GitHub (Team org) + Actions, Sentry.

**Source of truth:** `raw/fasol-doctor-PRD.md` (v1.0). Supporting docs: `raw/fasol-doctor-architecture-and-build-plan.md`, `raw/fasol-doctor-mvp-user-flows.md`, `raw/fasol-doctor-core-user-flows-3-roles.md`, `raw/fosol-doctor-overall-brief.md`, `raw/fosol-doctor-ai-training-plan.md`, `raw/fosol-doctor-mvp.md`. Where this plan and the PRD disagree, the PRD wins. Deliberate deviations are listed in §16 as PRD amendments to propose. `raw/` stays immutable.

**Status:** rev 3, approved. Rev 2 was approved on 2026-09-10. Rev 3 folds in amendment-01 rev 2 (Clean Architecture), approved the same day, which replaces §3.1 and the cross-module rule in §6. The full rationale is in `amendment-01-clean-architecture.md`. No code until `plan_approved: true` in `Project_Status.md` (MewKing).

## Global constraints

Every task in every phase plan inherits these. Values are copied from the PRD.

- Every core flow completes with **zero network**. Sync is never a gate (PRD §20).
- On-device inference **under ~2 s** on the low-end target device, measured from JPEG to result (PRD §20).
- Size (PRD §19), measured both ways (§9):
  - **< 60 MB on disk after first run**, including content + model + audio;
  - **incremental content update < 3 MB**.
- **No text without audio.** Audio auto-plays on screen entry, with repeat always visible. A missing audio file is a **build failure** (PRD §18).
- **One question per screen.** No free-text input anywhere in the core loop. No date entry. No free numeric entry beyond single digits and phone numbers (brief).
- Confidence is shown as a **picture plus spoken words, never a percentage**. Four bands: very sure · fairly sure · unsure · don't know (PRD §10.6).
- The evidence loop is **hard-capped at 3 extra asks for farmers in code**. A pack may lower the cap, never raise it (PRD §10.5).
- **Union-level location only.** The schema has no GPS, boundary or tenure columns (PRD §20).
- **Consent per farmer profile, append-only, revocation always wins.** A handset owner cannot consent for someone else (brief §2).
- Client-generated **UUID** ids, plus `organization_id`, `created_at/updated_at/synced_at/deleted_at` and `content_version`/`model_version` on every derived record (PRD §17).
- `CaseEvent` is **append-only**. Case state is a projection of its events (PRD §17).
- **"Ask a person" is present at every confidence level** (PRD §10.7).
- **Nothing reaches a farmer as unreviewed free text.** Reviewer replies are a pack diagnosis, a recorded voice reply, or a pre-recorded canned message.
- No farmer password. Device key plus profile chooser only (PRD §20).
- **No published count below k = 5.** Below that, roll up a level or use a spoken empty state.
- The three features that survive any cut: **outcome loop, escalation ladder, voice on every screen** (PRD §8).

---

## 0. What changed in rev 2

Four independent reviewers covered requirements coverage, Flutter/offline design, backend/privacy/ML, and environment/git/delivery. Each returned "not ready to approve" (§17). Rev 2 makes these changes:

- **Escalation loop closed** (§6.3):
  - reviewer replies can reach the farmer spoken;
  - the review page can unlock gated chemical steps;
  - the farmer can dispute a diagnosis;
  - cases route by union to a named worker, with an SLA fallback;
  - "request a visit" is handled.
- **Home and navigation** added to Phase 1. The **outcome loop** moved into Phase 2, next to the other must-keep features.
- **Decision logic** now lives in one place: the model returns raw scores and `DecisionPolicy` decides (§3.2, §4.1). The describe path gets a rule scorer with a capped confidence band.
- **Sync ordering:** per-device sequence numbers, server sequence numbers, a dead-letter state, and consent where revocation wins (§4.2–4.3).
- **Version pinning:** each case pins its content and model versions, and the issued treatment is stored with the case, so an update never changes advice already given.
- **Security and privacy** (§6.1, §6.5):
  - device enrolment, token rotation and revocation, and profile membership checks;
  - consent withdrawal;
  - k-anonymity on published counts;
  - face blurring before dataset export.
- **ML** (§7):
  - numeric gate thresholds with a minimum test-set size;
  - a group-split test set;
  - a blind-review sample of confident cases;
  - shadow mode instead of a 5% rollout step, which is noise at pilot scale;
  - calibration shipped inside the model pack.
- **New spike S6** for follow-up notifications. The criteria for S1, S2 and S4 are tightened (§11).
- **Release mechanics:** AAB builds, one versionCode sequence, and the pilot on the production applicationId (§5, §8.5).
- **Git hosting:** GitHub Team org. No Git LFS: binary content lives in object storage with sha256 lock files. One CI workflow with an aggregate `ci-ok` check (§5, §9).
- **Timeline** re-baselined to 19 weeks with a January go-live, the true critical path named, and an agreed cut order (§12).
- **Vault hook conflicts** resolved (§10, A0).

---

## 1. Decisions

| # | Decision | Chosen | Consequence |
|---|---|---|---|
| D1 | Mobile stack | **Flutter + native escape hatch** | Deviates from arch doc §11 (Kotlin). Phase 0 spikes S1–S6 carry explicit go/no-go criteria. The reviewers expect native Kotlin to be needed for **background sync and notifications** rather than camera or inference, so budget the Kotlin engineer's time there. |
| D2 | MVP boundary | **Farmer app + thin backend** | The console and the dashboard are out. The review page (§6.3) carries escalation, overrides, chemical-step confirmation and alert approval. |
| D3 | Backend | **FastAPI + Postgres** | Same language as the ML pipeline. Modular monolith (arch doc §3). |
| D4 | Team | **Full team per arch doc §13** | Product/design lead, 2 Flutter engineers (one Kotlin-capable), 1 backend, part-time ML, part-time agronomist, BRAC field ops lead. |
| D5 | Go-live | **Week of 18 Jan 2027 (week 19)** | Lines up with Boro disease pressure (late Jan–Mar). Absorbs the phone-dependent spikes slipping into week 2. |
| D6 | Git hosting | **New GitHub Team org** | Enforced rulesets, CODEOWNERS and required checks. Seats for the agronomist and designer. |
| D7 | Vault hook | **Patch `mewvault/hooks/pre-tool-use.js`** | The owner reviews the diff first (A0). |
| D8 | Vault files in repo | **Docs in, noise out** | Commit `raw/`, `proposals/`, `decisions/`, `wiki/`, `CLAUDE.md`, `Project_Status.md`. Gitignore `log.md`, `.obsidian/`, `.DS_Store` and session files. |

ADRs to write in Phase 0 (`decisions/NNNN-slug.md`):

| ADR | Topic |
|---|---|
| 0001 | Monorepo layout |
| 0002 | Flutter, and the native escape-hatch criteria |
| 0003 | Trunk-based git |
| 0004 | Inference contract v1 and DecisionPolicy |
| 0005 | Case event log and sync protocol v1 |
| 0006 | Content and model pack format v1 |
| 0007 | Review page instead of the console for the MVP |
| 0008 | The pilot is the first production cohort, not a separate environment |
| 0009 | Privacy: k-anonymity, consent withdrawal, retention |
| 0010 | Clean Architecture (amendment-01 rev 2) |

Written in Phase 0 Task 12. Index: [`decisions/README.md`](../../../decisions/README.md).

---

## 2. MVP scope

### 2.1 In: farmer app (PRD §6, features 1–24)

| PRD # | Feature | Phase |
|---|---|---|
| 1 | First run: language, **role ("I am a farmer" / "I am helping a farmer")**, union, crop. Exit target: camera in < 90 s and < 7 taps (flows §2) | P1 |
| 2 | Multi-profile chooser, per-profile consent | P3 (the consent model exists from P1) |
| 3 | Guided capture, post-capture quality screen ("retake" / "use anyway") | P1 |
| 4 | On-device model behind the contract | P0 placeholder, P1 wired, P4 model v1 |
| 5 | Provisional result on image one | P1 |
| 6 | Evidence loop (≤3 asks, stoppable, rising-certainty bar, example image per ask) | P2 Built in Phase 2b. |
| 7 | Incidence sampling (skippable → urgency "monitor") | P2 Built in Phase 2b. |
| 8 | Result screen, the 12-part anatomy of PRD §10.7 | P1 core, P2 complete |
| 9 | Confidence bands + abstention screen (no ranked list below the floor) | P1 bands, P2 screen |
| 10 | Out-of-scope screen. **The second out-of-scope in a case routes to a human** (3-roles §6) | P2 Built in Phase 2b. |
| 11 | Treatment plan: ordered, free-first, quantity not rate, "do not" warning, spoken safety, **gated chemical steps + "call your field worker"**, **"done" tap per step** (`action_taken`) | P1 steps, P2 gating, P3 quantity |
| 12 | Describe path: part pictures → symptom pictures → 3–5 yes/no (tap or constrained voice with read-back). **Rule scorer, band capped at "fairly sure"**. Camera denied goes here | P2 Built in Phase 2b. |
| 13 | Voice note (≤ 60 s, never transcribed, playback/re-record/send, stated commitment) | P2 |
| 14 | Escalation ladder: named worker (call · request visit · send case), DAE office (**hours, closed-never-looks-open, directions, last-verified, "this number is wrong"**), call centre | P2 |
| 15 | Call-centre quick dial, works offline | P2 |
| 16 | **Follow-up and outcome** (moved from P3): local reminder → 4 picture answers → "no change" re-diagnose / "worse" escalates immediately, top priority. **One reminder, then quiet.** Consented before/after photo | **P2** Built in Phase 2b. |
| 17 | Nearby alerts (targeted crop × stage × radius, **staff-approved**, no counts below k) | P3 |
| 18 | Share with a neighbour (on-device card: **pack reference symptom image** + name + first free action + audio; preview; hosted fallback link) | P3 |
| 19 | History (khata, under Me since amendment-04) grouped by field; "diagnose again" / "ask about this" | P3 |
| 20 | Implicit field records: silent create (P1); lazy name (**stored as a voice clip, never transcribed**), sowing via season/festival, **size via picture bands** (P3) | P1 / P3 |
| 21 | Learn library + **seasonal tips cards on Home** (the return reason, PRD §9) | P3 |
| 22 | Offline-first sync, built **before** features | P1 |
| 23 | Full audio on every screen, enforced in CI | P1 onward |
| 24 | Settings (language, **voice speed**, auto-play, alert radius, notifications, storage, consent) | P3 |
| — | **Home** (ranked: Diagnose Now · alerts · follow-ups due · active problems · tips; spoken empty state) and **bottom nav Home · Gallery · Diagnose · Help · Khata** (PRD §21 had Khata in slot 2; amendment-04 moved it under Me; amendment-06 returns it to the bar, in slot 4) | P1 shell, P3 cards |
| — | **"This isn't right"** (dispute) on the result screen → review queue | P2 Built in Phase 2b. |
| — | **My escalated cases** under Help (sent vs waiting vs answered) | P2 |
| — | Coming Soon states (labelled, no fake data, demand tap) | P3 (first to cut) |
| — | Cross-cutting states: offline marker, syncing count, determinate loading, camera denied, storage full (warn before capture, offer to clear synced images), audio unavailable marker, stale content marker, spoken empty states (flows §15) | every phase, in the Definition of Done |

### 2.2 In: platform (PRD 42–46), trimmed

| PRD # | Feature | Phase |
|---|---|---|
| 42 | Content packs: versioned, signed, file-level, audio-complete | P0 schema, P1 runtime |
| 43 | Model registry, eval gate, shadow mode, rollout, rollback | P2 gate config, P4 v1 |
| 44 | Feedback capture for retraining | P2. An obligation, not optional (PRD §16.5) |
| 45 | Consent, withdrawal and audit | Audit **P2** (the review page shows farmer data from P2); consent P1 model, P3 UI |
| 46 | Observability | P0 crash reporting, P1 metrics |

### 2.3 In: thin backend
Device enrolment + tokens · sync push/pull · tus media · content/model manifest · escalation inbox + **review page** · directory · push nudges · aggregation (alerts, "worked for others") · consent/withdrawal · audit · share landing page + Android App Links `assetlinks.json`.

### 2.4 Out of this MVP
Field worker console (PRD 25–32), institutional dashboard (33–40), SMS/USSD (41), and everything in PRD §3 non-goals and §7. "Save favourite tips" (fosol-doctor-mvp.md) is deferred because it isn't in the PRD.

**Accepted consequences, and how each is mitigated:**
- **No assisted diagnosis mode.** Mitigated by the review page.
- **Overrides come only from the review page, which sees mostly low-confidence cases.** Mitigated by sending a random blind-review sample of confident cases (§6.3).
- **The review page is online-only, while field workers are mostly offline.** Mitigated by a phone-friendly page, SLA-based reassignment to a central BRAC reviewer, and the call-centre offer. The console is the first post-MVP increment.

---

## 3. System architecture (MVP slice)

```
┌──────────────────────────── FARMER APP (Flutter, Android) ─────────────────────────────┐
│ features/*  (SpokenScreen scaffold · one question per screen · Home + bottom nav)        │
│   │ Riverpod providers                                                                  │
│ ┌─▼───────────┐ ┌─────────────┐ ┌───────────────────┐ ┌──────────────┐ ┌─────────────┐ │
│ │ fd_domain   │ │ fd_inference│ │ fd_inference_     │ │ fd_data      │ │ fd_content  │ │
│ │ pure Dart:  │ │ pure Dart:  │ │ litert (plugin):  │ │ drift, event │ │ verify +    │ │
│ │ events,     │ │ DiagnosisMo-│ │ LiteRT runner on  │ │ store, out-  │ │ install     │ │
│ │ projection, │ │ del iface,  │ │ an isolate,       │ │ box, sync,   │ │ packs,      │ │
│ │ Decision-   │ │ placeholder,│ │ native JPEG       │ │ media, ALL   │ │ Catalogue   │ │
│ │ Policy,     │ │ quality     │ │ decode/resize     │ │ network IO   │ │ (text+audio)│ │
│ │ follow-up   │ │ math        │ │                   │ │ incl. pack   │ │ rules       │ │
│ │ policy, dose│ │             │ │                   │ │ download     │ │ access      │ │
│ └─────────────┘ └─────────────┘ └───────────────────┘ └──────┬───────┘ └─────────────┘ │
│ notifications = projection of follow_up_scheduled (rebuilt on boot + app open)          │
└───────────────────────────────────────────────────────────────┼─────────────────────────┘
                                          HTTPS · batched · idempotent · resumable
┌───────────────────────────────────────────────────────────────▼─────────────────────────┐
│                      BACKEND — FastAPI modular monolith                                 │
│ identity · consent · cases · media (tusd) · content · escalation + review page ·        │
│ directory · notification · aggregation · audit · share landing                          │
├──────────────────┬───────────────────┬─────────────────┬────────────────────────────────┤
│ Postgres 16 +    │ S3-compatible:    │ Redis + arq     │ Sentry · structured logs        │
│ PostGIS + RLS    │ media, packs,     │                 │                                 │
│                  │ models, audio     │                 │                                 │
│                  │ masters           │                 │                                 │
└──────────────────┴───────────────────┴─────────────────┴────────────────────────────────┘
ML track (own lifecycle): dataset registry → training → eval gate → model registry → model pack
```

**Rev 3:** the diagram predates amendment-01. `features/*` now lives in the `fd_farmer_ui` package. `farmer_app` is only the composition root. Every package in the diagram reaches the others through `fd_application` use cases and ports (§3.1).

### 3.1 Package boundaries (Dart pub workspace)

**Rev 3:** Clean Architecture layers from amendment-01 rev 2 §3. Source dependencies point inward only. The package graph and `mobile/tool/check_layers.dart` enforce this table.

| Layer | Package | Owns | Depends on | Must not |
|---|---|---|---|---|
| Domain | `fd_domain` | typed event envelope + payloads, identifiers, `EventCodec` + upcasters, the case decider, projection + `projection_version`, **DecisionPolicy** (score combination, abstain, out-of-scope, band, describe-path rule scoring), evidence-request policy, incidence and urgency, **follow-up policy**, dose-to-quantity conversion, area-unit bands | allowlist only: `crypto`, `meta`, `collection` | import Flutter, IO or plugins |
| Application | `fd_application` | use cases and the ports they need: `CaseEventStore`, `AgronomyRules`, `ModelRegistry`, `SyncGateway`, `Catalogue` (presentation only), query ports, `Clock`, `IdGenerator`. Ports on the decision path are keyed by the case's pinned content and model versions | `fd_domain` + the allowlist | import Flutter, IO or any adapter |
| Adapter | `fd_inference` | `DiagnosisModel` implementations: `PlaceholderModel` (scriptable); image-quality math | `fd_application`, `fd_domain` | decide abstain, band or treatment |
| Adapter | `fd_inference_litert` | LiteRT runner on a background isolate, native JPEG decode/resize, XNNPACK CPU delegate (no NNAPI) | `fd_application`, `fd_domain` | contain rules |
| Adapter | `fd_data` | drift schema + migrations, event store, outbox + dead-letter, read-model projector, sync client, tus client, device enrolment/tokens, **all network IO including pack/model download** | `fd_application`, `fd_domain` | contain UI or agronomy |
| Adapter | `fd_content` | signature + checksum verify, install/activate/GC of packs, pack YAML → domain value objects (`AgronomyRules`), `Catalogue` (key → text + audio) | `fd_application`, `fd_domain` | do network IO; hardcode any crop, disease or copy |
| Presentation | `fd_farmer_ui` | screens, notifiers, routing | `fd_application`, `fd_domain`, `fd_ui_kit` | depend on an adapter; hold business rules |
| UI kit | `fd_ui_kit` | `SpokenScreen`, `SpokenText`, band pictures, the component set | Flutter | depend on `fd_application` or an adapter |
| Composition root | `farmer_app` | `main.dart`; `bootstrap/` binding each port to its adapter; flavors; platform adapters: audio playback, notification scheduling (driven by the domain follow-up policy), share, deep links | all | contain screens or business rules |

Adapters never depend on each other at runtime. The field worker console (post-MVP) is a second presentation package and composition root over the same `fd_application` and `fd_ui_kit` (arch doc §15 Q2).

### 3.2 Key runtime behaviours

**Write path.** A UI action appends a `CaseEvent` in the same SQLite transaction as an outbox row, then the UI re-renders from the projection. There are no network calls on the write path.

**Single DB writer.** drift runs with WAL and `busy_timeout`. The background sync worker and the UI never hold long transactions. Spike S4 checks for lock contention between the workmanager engine and the UI engine. If contention shows up, sync moves into a native Kotlin WorkManager worker that owns the DB connection.

**Sync order.**
- Metadata goes first: events, profiles, consent events, field records.
- Media goes next. It is compressed to ~1024 px and EXIF-stripped **on device before storage**, and uses Wi-Fi when available.
- **Escalation voice notes and case images upload immediately on any network**, because a human is waiting on them.
- Evidence lives in the app files directory, never cache (Android Go clears cache).
- The raw camera JPEG is deleted once the stripped copy exists.
- Triggers: a WorkManager network constraint plus a periodic job. `connectivity_plus` is **not** used as a trigger, because it doesn't report whether the internet is actually reachable.

**Content and model pinning.**
- `case_opened` records the `content_version` and `model_version`, and every later decision in that case uses them.
- `treatment_issued` stores the **resolved** steps, quantities and audio keys, so an update never rewrites advice already given.
- Old packs stay on the device until every case that references them is closed.
- A newly downloaded pack becomes active only when no case is open on screen.
- Scores from two model versions are never combined.

**DecisionPolicy** (`fd_domain`) runs after each piece of evidence:
1. combine raw scores from **model-eligible** evidence types only, as marked in the pack (e.g. leaf close-up and lesion margin; not whole-plant or field-wide). Start with quality-weighted mean log-probabilities; the phase plan fixes the method with tests;
2. apply the model pack's calibration (temperature, per-class floors, band cutoffs);
3. decide `out_of_scope` (top = `not_rice_leaf`), `abstain` (top below its class floor) and the band;
4. ask the pack's `evidence_policy` for the shot that best separates the top two candidates;
5. emit the PRD contract result (§4.1).

The describe path uses the same policy, with a rule scorer from the pack and the band capped at "fairly sure".

**Follow-ups.**
- Reminders use `inexactAllowWhileIdle` local notifications. There is no exact-alarm permission.
- They are **rebuilt from the `follow_up_scheduled` projection on boot and on every app open**, so a reboot, an OEM kill or a clock change can't lose them.
- If notification permission is denied, the follow-up still appears as a Home card.
- Each notification names the farmer and switches profile before opening.

**Server-to-device.** Escalation responses, overrides, chemical-step confirmations, alerts and directory updates arrive via pull, with an FCM nudge when online. Responses render **inside the original case**, spoken.

**"What I saw."** Until a model emits `observed_signs`, this panel shows the pack's **typical signs for the diagnosed problem, labelled as typical** ("এই রোগে সাধারণত দেখা যায়"). It never claims the model saw them. "What I ruled out" comes from the pack's look-alike list. This needs a PRD amendment (§16).

**"Did this work for others?"** It shows only when the rollup has ≥ 10 consented, resolved cases for that problem × treatment. The level widens from district to all-pilot when a district is too small. Below that it shows a spoken empty state, never a number. This is **first to cut** if the timeline slips, because pilot volume may never reach the threshold.

---

## 4. Contracts frozen in Phase 0

They live in `contracts/` and need CODEOWNERS review plus two approvals (§5.3). **Shared fixture files are run by both the Dart and Python test suites.**

### 4.1 Inference contract v1 (`contracts/inference/v1/`)

Two layers: the model interface (raw scores), and the PRD contract result that the app consumes, produced by `DecisionPolicy` from the case's evidence.

```dart
abstract interface class DiagnosisModel {          // port in fd_application; fd_inference implements it (rev 3)
  String get modelVersion;
  Future<ModelScores> score(ModelInput input);     // raw, uncalibrated
}
// ModelInput  { imagePath, cropId, growthStageId?, evidenceType }
// ModelScores { modelVersion, scores: Map<ProblemId,double>, observedSigns: List<SignId>, latencyMs }
```

```jsonc
// InferenceResult: the PRD §10.3 contract, produced per case by DecisionPolicy
{ "contract_version": "1.0.0",
  "model_version": "rice-v1.0.0",        // or "placeholder-0.1.0", or "describe-rules@<content_version>"
  "content_version": "rice-bd@1.4.0",
  "candidates": [ { "problem_id": "bacterial_leaf_blight", "score": 0.81 } ],   // calibrated, sorted desc
  "band": "very_sure|fairly_sure|unsure|dont_know",
  "abstain": false,
  "abstain_reason": null,                // "below_class_floor" | "out_of_scope" | null
  "observed_signs": [],
  "evidence_count": 2 }
```

`PlaceholderModel` can be scripted from fixtures, so abstain, out-of-scope and look-alike paths are testable from day one.

### 4.2 Case event schema v1 (`contracts/events/v1/`)

**Envelope:**

| Field | Notes |
|---|---|
| `event_id` | UUIDv7. An identity only, **never used for ordering** |
| `case_id`, `profile_id`, `organization_id`, `device_id` | |
| **`device_seq`** | monotonic per device, persisted |
| `type`, `schema_version` | |
| `device_time` | |
| `content_version`, `model_version?` | |
| `payload` | |
| `payload_sha256` | |

The server adds **`server_seq`** (per organisation) and `received_at`.

**Ordering rule (shared fixture):**
- Device-authored events are ordered by `device_seq` within their device.
- Server-authored events are ordered by `server_seq`.
- Where the two interleave, a deterministic merge applies: server events after the device event they reference.

**Device-authored types:** `case_opened`, `context_answered`, `evidence_added`, `quality_check_failed`, `inference_recorded`, `evidence_requested`, `evidence_skipped`, `incidence_recorded`, `diagnosis_presented`, `treatment_issued`, `action_taken`, `escalation_raised`, `visit_requested`, `voice_note_attached`, `dispute_raised`, `follow_up_scheduled`, `outcome_recorded`, `case_shared`, `case_closed`, `consent_granted`, `consent_withdrawn`.

**Server-authored types** (server-issued ids; **never pushed back from a device**): `escalation_responded` (pack diagnosis | voice reply | canned message), `diagnosis_overridden` (problem_id + reason code + note + reviewer certainty), `chemical_step_confirmed`, `visit_scheduled`, `escalation_reassigned`, `follow_up_rescheduled`.

**Schema evolution:**
- The server keeps upcasters for every `schema_version` forever.
- The client stores pulled event types it doesn't know yet, raw, and re-projects after an upgrade.
- A `projection_version` bump triggers a rebuild.
- The client checks free space before running drift migrations.

### 4.3 Sync API v1 (`contracts/openapi.yaml`)

| Endpoint | Purpose | Rules |
|---|---|---|
| `POST /v1/devices/enrol` | device public key (Android Keystore) + Play Integrity token + BRAC enrolment code (QR) → access + refresh token | the app works fully offline before enrolment; events queue and sync after it |
| `POST /v1/auth/refresh` | rotate the refresh token | server-side revocation list |
| `POST /v1/sync/push` | events, profiles, consent events, field records | idempotent on id. Same id + different `payload_sha256` → `409` + dead-letter. Each rejection says `retryable` or `permanent`; permanent ones go to the device dead-letter table + metric and never block the outbox. Every record is checked against `device_profiles` membership |
| `GET /v1/sync/pull?cursor=` | server-published changes for this device's profiles | the cursor is a per-organisation `server_seq` with a **safe high-water mark** (only committed sequences); returns `server_time` for clock-offset correction |
| tusd `/v1/media/` | resumable upload keyed by evidence id | the upload URL is stored in drift; a HEAD `404` (expired upload) restarts it |
| `GET /v1/manifest` | signed manifest: content pack + model pack for this device (filtered by `min_app_version`, compatible pairs enforced) | server wins |
| `POST /v1/profiles/{id}/handover` | one-time code issued from the review page | moves a profile to a new device and cuts off the old one |

Profiles use field-level last-write-wins with a server clock offset. **Consent is not last-write-wins:** it is append-only, and `consent_withdrawn` wins regardless of timestamps.

### 4.4 Content pack and model pack format v1

**Content pack** (`contracts/content-pack/v1/`, sources in `content/packs/rice-bd/`):

```
pack.yaml                  id, version, languages, freshness_days, min_app_version, problem_ids
crop.yaml                  growth stages anchored to seasons/festivals; area-unit bands (bigha/katha/decimal pictures)
problems/<id>.yaml         names, typical signs, look_alikes (+ why ruled out), susceptible stages, reference images
treatments/<id>.yaml       ordered steps {kind: free|purchase, quantity per area band, requires_worker_confirmation},
                           do_not, safety, action_window rules, follow_up_days, reviewed_by, reviewed_at
describe/rules.yaml        symptom-picture + yes/no answers → candidate scores (band cap: fairly_sure)
rules/evidence_policy.yaml confusion pair → evidence type + example image; model_eligible evidence types; farmer cap ≤ 3
rules/alerts.yaml          thresholds (distinct fields, ≥1 human-confirmed), susceptible crop × stage, radius presets
canned/*.yaml              pre-recorded reviewer messages (text key + audio key)
strings/bn.yaml            key → text (UI chrome + agronomic copy)
audio.lock / images.lock   key → sha256 + source (recorded|tts-placeholder); binaries live in object storage
```

**Model pack** (`ml/registry/`, binaries in object storage): `model.tflite`, `labels.yaml` (must equal the content pack's `problem_ids`), `calibration.yaml` (temperature, per-class floors, band cutoffs, **tuned for this model**), `eval_report.json`, `version`. Calibration travels with the model so a new model can't run with an old model's floors. This keeps floors as configuration that changes without an app release (PRD §10.6).

**`content/tools/build_pack.py` fails when any of these is true:**
- the schema is invalid;
- a key lacks audio for any language;
- a `prod` build contains a `tts-placeholder` audio file;
- a treatment lacks `reviewed_by`/`reviewed_at`, or `reviewed_by` isn't the approving CODEOWNER;
- a shareable step is `kind: purchase`;
- a model/content `problem_ids` mismatch;
- an update would exceed 3 MB.

**Output:** a file-level, content-addressed bundle plus an ed25519-signed manifest. Devices download only the files whose hashes changed. The baseline pack is **read in place from app assets** as the lowest layer, never copied, and updates overlay it.

**Versioning:**
- **Content:** semver per pack. Major = schema change (bumps `min_app_version`), minor = new problems/treatments, patch = copy/audio fixes. Packs are immutable.
- **Model:** semver per crop model.

---

## 5. Repository and git versioning

### 5.1 Layout: one monorepo = this project root

```
foshol-doctor/
├── CLAUDE.md  Project_Status.md               # committed (D8)
├── log.md  .obsidian/  .DS_Store              # gitignored (D8)
├── raw/  wiki/  proposals/  decisions/        # committed; raw/ immutable; decisions/ = ADRs
├── mobile/                                    # pub workspace: apps/farmer_app, packages/fd_*
├── backend/                                   # uv project: src/fasol_api/<module>/, tests/<module>/test_*.py, alembic/
├── contracts/                                 # JSON Schemas, openapi.yaml, shared fixtures
├── content/                                   # packs/ (yaml + lock files), tools/, tests/
├── ml/                                        # training, gate/, registry/ (manifests only)
├── infra/                                     # docker-compose.yml, .env.example (quoted values), deploy/
├── .github/  (workflows/ci.yml, CODEOWNERS, pull_request_template.md)
└── .fvmrc  .python-version  .gitignore  .pre-commit-config.yaml  Makefile  README.md
```

The empty scaffold `src/` and `tests/` folders are removed. With four toolchains, each keeps its native test layout. ADR-0001 records this deviation from the silo's `src/`+`tests/` convention.

### 5.2 Branching (ADR-0003)

- **Trunk-based.** `main` is protected by a ruleset: PR required, linear history, required check `ci-ok`, CODEOWNERS review required. Merging to `main` auto-deploys the backend to staging.
- **Short-lived branches** (`feat/FD-<n>-slug`, `fix/…`, `content/…`, `ml/…`, `chore/…`), squash-merged within 2 days. Unfinished work ships dark behind flags.
- **Deviation from arch doc §13 ("PR into `develop`"),** recorded in ADR-0003: flags plus fortnightly pilot releases make `develop` redundant.
- **Release branches** `release/app-0.N` are cut from `main`. Fixes land on `main` first and are cherry-picked.

### 5.3 Reviews and CODEOWNERS

- 1 approval by default.
- **2 approvals** on sensitive paths, enforced by a `two-approvals` CI job, because rulesets can't count per path. The paths:
  - `/contracts/`
  - `/backend/alembic/`
  - `/mobile/packages/fd_data/lib/src/{db,sync}/`
  - `/mobile/packages/fd_domain/lib/src/{decision,dosage}/`

```
/content/packs/**/problems/      @agronomist @content-owner
/content/packs/**/treatments/    @agronomist @content-owner
/content/packs/**/rules/         @agronomist @ml-lead
/content/packs/**/strings/       @content-owner @design-lead
/mobile/packages/fd_domain/lib/src/dosage/  @agronomist @mobile-lead
/contracts/                      @tech-lead @backend-lead @mobile-lead
/ml/gate/                        @ml-lead @tech-lead
/.github/  /infra/               @tech-lead
```

Content PRs get a **rendered Bangla + audio preview** (an HTML artifact from `content` CI), so the agronomist reviews meaning rather than YAML.

### 5.4 Commits and versions

**Conventional Commits**, enforced on PR titles. Scopes: `app`, `domain`, `inference`, `data`, `content`, `backend`, `contracts`, `ml`, `infra`.

| Artifact | Scheme | Tag |
|---|---|---|
| Farmer app | semver `versionName`; **one monotonic `versionCode` sequence issued by CI** across all branches. Play gets **AAB only**; no `--split-per-abi` APKs (Flutter would rewrite versionCode to ABI×1000+code) | `app-v0.3.0+142` |
| Backend | semver | `backend-v0.3.0` |
| Content pack | semver per pack | `content-rice-bd-v1.4.0` |
| Model pack | semver per crop model | `model-rice-v1.0.0` |
| Contracts | semver; breaking = new `vN/` folder, old kept until all clients migrate | `contracts-v1.0.0` |

For phones without Play (fallback only), distribute the **Play-signed universal APK** downloaded from Play Console, never an upload-key-signed APK: it couldn't update a Play install.

### 5.5 Kept out of git

- **Datasets, model binaries, audio masters and pack images:** object storage, referenced by sha256 lock files. No Git LFS: re-recorded audio would pile up in LFS history, and CI would pull it on every run. Voice talent uses `content/tools/import_audio.py` rather than git.
- **Built packs:** built by CI into app assets, never committed. Mobile unit tests use a tiny committed fixture pack.
- **Secrets:** `.env`, keystores, service-account JSON, the pack-signing ed25519 key. They live in `mewvault/secrets/` locally (`mew secret set …`) and in GitHub **environment** secrets (a `release` environment, tag-only). `.env.example` is committed with **quoted** placeholder values.
- **`.gitignore` also covers:** `log.md`, `.obsidian/`, `.DS_Store`, `.claude/last-session-message.txt`, `*.local.*`, `build/`, `.dart_tool/`, `__pycache__/`, `ml/data/`.
- **pre-commit** runs gitleaks, `dart format`, `ruff`, the raw-string check (§9) and a large-file guard.

### 5.6 Hosting

Repo is `<new-org>/foshol-doctor` on **GitHub Team** (D6). Branch rules are configured with `gh api` rulesets. The GitHub MCP server failed to connect this session, so all automation uses the `gh` CLI (authenticated as `NeamulMorshed`).

---

## 6. Backend (thin), module by module

Python 3.12, FastAPI, SQLAlchemy 2 (async) + Alembic, Pydantic v2, arq, tusd, pytest against real Postgres. One schema namespace per module.

**Rev 3 (amendment-01 rev 2 §4):**
- **Modules come first, with layers inside, in two shapes.** Rich modules (`cases`, `escalation`, `consent`, `aggregation`, `identity`) have `domain` / `application` / `infrastructure` / `api` layers. Simple modules (`directory`, `content`, `media`, `notification`, `share`) have `api` / `service` / `repository` layers.
- **Cross-module queries** go through the other module's `application` public API.
- **Cross-module side effects** go through integration events in a transactional outbox (`messaging.outbox`, from Task 5).
- **Never a cross-schema join** (arch doc §4).
- **Enforcement:** import-linter checks these rules in CI.

### 6.1 Identity and security
- **Device key in Android Keystore.** Enrolment requires Play Integrity plus a BRAC enrolment code, shown by the field worker as a QR code at the onboarding visit.
- **Tokens:** short-lived access tokens, rotating refresh tokens, server-side revocation.
- **`device_profiles` membership** is checked on every push and pull.
- **Lost phone:** the reviewer revokes the device on the review page.
- **Profile handover:** a one-time code from the review page.
- **Staff login on the review page:** phone OTP per PRD §20. That needs a Bangladeshi SMS aggregator (A16). If the aggregator isn't live by the start of Phase 2, use password + TOTP as an interim, which requires the PRD amendment in §16.
- **Staff sessions:** CSRF-protected cookie sessions, and short-lived presigned links for media.

### 6.2 Consent, privacy, audit
- Consent is append-only per profile (consent text version + timestamp). Aggregation filters on it **when rollups are built**.
- **When a farmer withdraws consent (`consent_withdrawn`):**
  - their media and voice are hard-deleted from S3 (crypto-shred per-profile keys);
  - they drop out of rollups on the next rebuild;
  - their dataset-registry rows are marked revoked and training manifests are regenerated. Models already trained are not retrained; the next training run excludes them.
- **Retention** (N8): voice notes and escalation media are kept X days after the case closes, then deleted.
- **k-anonymity:** no published number (alerts, worked-for-others, any rollup cell) below k = 5. Small cells roll up to upazila level or show a spoken empty state.
- **Faces:** face detection + blur before any image is exported to the dataset. Share cards use the pack's reference image, never the farmer's photo.
- **Audit (from Phase 2):** every review-page view of a case, every override, every chemical-step confirmation, every device revocation.
- **Schema:** RLS on `organization_id` **and** reviewer union assignment, so reviewers see only their assigned unions. No latitude, longitude, boundary or tenure columns anywhere. Location is a `union_id` pointing to seeded admin-boundary data (centroids in PostGIS, used for alert radius).

### 6.3 Escalation and the review page (server-rendered Jinja + HTMX, phone-friendly)

**Routing.** A case goes to the named worker assigned to its union (from the directory).
- **Priority order:** "worse" outcome > voice note > abstain/out-of-scope > dispute > visit request.
- **SLA timer (N10):** if unanswered after X hours, the case is reassigned to a central BRAC reviewer, the farmer-facing copy changes ("আমাদের অফিসের একজন দেখছেন"), and the call centre is offered.
- **Two farmer-facing states,** visibly different: "sent" and "waiting for reply".

**Replies.** Only three kinds, and nothing reaches the farmer as unreviewed free text:
1. **Pick a diagnosis from the pack.** Confirming the model's answer, or overriding it, issues that problem's pack treatment + audio and reschedules the follow-up.
2. **Record a voice reply.**
3. **Send a canned pre-recorded message.**

**Override** (the highest-value data object). It captures:
- `problem_id`;
- a reason code (controlled vocabulary) plus an internal note;
- reviewer id and certainty;
- a **"can't tell from the photo"** option.

**Override labels are adjudicated by the agronomist before they enter training.**

**Chemical-step confirmation.** Unlocks gated `purchase` steps for that case. Resolves PRD open decision 6 in combination with the gating policy.

**Visit requests.** The reviewer schedules one via a canned message ("I will come on <day>").

**Blind-review sample.** A random 5–10% of confident cases go to a separate queue where the reviewer doesn't see the model's answer. This gives an unbiased accuracy estimate and override rate.

**Alert approval.** No outbreak alert reaches farmers without a staff click (PRD #35's human trigger, §6.4).

### 6.4 Aggregation and alerts
- **Outbreak signal:** counted in **distinct fields, not cases**, per union × disease × window, per `rules/alerts.yaml`. Needs at least one human-confirmed case (review page).
- **Model-only counts** are tracked separately, per model version, as "signals" for staff. They never trigger an alert on their own.
- **Alert approval:** after a staff approval click, alerts go to farmers with a susceptible crop at a susceptible stage within the radius. Alert copy carries **no count below k**.
- **"Did this work for others?"** rollups use consented, resolved cases, threshold 10, level widening from district to all-pilot (§3.2).

### 6.5 Other modules
- **media:** tusd, S3, server-side EXIF strip as a second guard, sha256, "image pending" state on the review page.
- **content:** pack + model registry, signed manifest, compatibility enforcement, rollout buckets (kept for scale; the pilot uses shadow → 100%, §7).
- **directory:** pilot-union workers, DAE offices (hours, services, landmark directions, `last_verified_at`), call centre, "this number is wrong" reports.
- **notification:** FCM nudges.
- **share:** static landing page `/s/<problem_id>` (no personal data) + `assetlinks.json` for Android App Links.

---

## 7. ML track (parallel, owned by the ML engineer)

1. **Phase 0:**
   - scripted `PlaceholderModel`;
   - a Teachable Machine TFLite export as a second placeholder, to prove the LiteRT path on a device.
2. **`ml/gate/config.yaml`, written and ratified before any training** (N9). Proposed starting values:

   | Check | Proposed value |
   |---|---|
   | Frozen field test set | ≥ 50 field photos per class |
   | Top-3 accuracy (field set) | ≥ 0.90 |
   | Per-class recall | **lower 95% CI bound** ≥ 0.50 |
   | Out-of-scope images accepted as rice | ≤ 5% |
   | ECE after temperature scaling, on a separate field calibration split | ≤ 0.08 |
   | Current model | **must not lose to it on the same test set** |
   | On-device | size and latency within budget |

   Report both numbers, clean→field and field-adapted, as the training plan requires.
3. **Data:**
   - four public datasets plus the ~200-image "not a rice leaf" set;
   - dedupe with perceptual hashing, then a **group split by plant / field / date / collector**;
   - a frozen, versioned field test set;
   - pilot feedback **never** enters the test set;
   - the registry records sha256, label, district, date, collector, consent and revoked flag.
4. **Training:** transfer learning on a MobileNetV3/EfficientNet-Lite-class backbone, int8 quantised, 16 KB-aligned native libraries. Classes: `bacterial_leaf_blight`, `brown_spot`, `tungro`, `healthy`, `not_rice_leaf`. **Leaf blast is a known gap and it is Boro's main disease**, so collect blast photos in A2 and staff escalation for it.
5. **Rollout at pilot scale.** Model v1 replaces the placeholder: gate → shadow on BRAC staff devices (weeks 16–18) → 100% at go-live, with **rollback triggers defined in advance**:
   - abstention rate or out-of-scope rate outside band;
   - band distribution drift;
   - blind-review accuracy below the gate floor.

   Later models run in **on-device shadow mode**: both versions scored and logged, the current one shown. They switch after N reviewed cases pass. The 5/25/100% buckets stay in the manifest for later scale. Rollback is one manifest change, and old packs are never deleted.
6. **Feedback seam (Phase 2 obligation):** adjudicated overrides, blind-review labels, confirmed outcomes, and consented, face-blurred escalated/out-of-scope images export to the registry as candidate labels.

---

## 8. Development environment

### 8.1 This machine (verified 2026-09-10 by me and a reviewer)

| Item | State | Action |
|---|---|---|
| Flutter 3.41.7 / Dart 3.11.5 | ✓ Homebrew | Pin with fvm at the **repo root** (`.fvmrc`); CI reads it |
| Android SDK: platforms 33–36.1, build-tools 34–37, NDK 28.2, cmdline-tools, licenses | ✓ | Add an **API-30 arm64 image + 2 GB-RAM AVD** (only API 35/37 tablet/Pixel 9 Pro images exist) |
| JDK for Android | ✓ Flutter uses Android Studio JBR 21.0.10 | Set `JAVA_HOME` so CLI Gradle skips system Java 1.8 (x86_64 applet plugin, safe to remove) |
| `adb`, `ANDROID_HOME` | ✗ not on PATH | `.zshrc` below |
| Docker 29.5 | installed, **daemon not running** | Start Docker Desktop |
| Python | system 3.9.6; 3.11 + uv present | `uv python install 3.12`; `.python-version` in `backend/` |
| gh (authenticated), git 2.50 | ✓ | — |
| fvm, gitleaks, pre-commit | ✗ | install below |
| Xcode / CocoaPods | ✗ | Not needed: Android-only |

```bash
# ~/.zshrc
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
export ANDROID_HOME="$HOME/Library/Android/sdk"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$HOME/.pub-cache/bin:$PATH"

brew tap leoafarias/fvm && brew install fvm
brew install gitleaks pre-commit
uv python install 3.12
sdkmanager "system-images;android-30;google_apis;arm64-v8a"
avdmanager create avd -n fd_lowend_2gb -k "system-images;android-30;google_apis;arm64-v8a" -d pixel_4
#   then set hw.ramSize=2048 in ~/.android/avd/fd_lowend_2gb.avd/config.ini
# after the repo exists:  fvm use 3.41.7 (at repo root)  &&  pre-commit install
```

### 8.2 Every engineer
`make doctor` (Phase 0) checks that:
- the fvm Flutter version matches `.fvmrc`;
- JDK ≥ 17 is active;
- `adb` is present;
- Docker is running;
- Python 3.12 via uv;
- pre-commit hooks are installed;
- the low-end AVD exists.

CI runs the same checks. `README.md` "Getting started" is the onboarding path for anyone who joins before Phase 0 ends.

### 8.3 Local stack
`infra/docker-compose.yml` runs:
- Postgres 16 + PostGIS: **verify an arm64/multi-arch image in Phase 0**; fall back to `platform: linux/amd64`;
- Redis 7;
- an S3-compatible store: **verify an image in Phase 0** — pin a MinIO tag, or use an alternative such as SeaweedFS;
- tusd;
- `backend` (hot reload) and `worker`.

The seed data includes: BRAC org, pilot union admin data, directory fixtures, a reviewer account, and the fixture pack.

### 8.4 Devices
- **Bought on day 1**, not after the survey: at least one Android Go / 2 GB device, one Symphony or Walton (large local low-end brands), and one aggressive battery-killer OEM (Xiaomi/Redmi, Tecno, Infinix or Realme). The survey (A6) then decides whether to add more.
- Friday demos run on these phones with the network off.
- **minSdk:** provisional 24, finalised from the survey.

### 8.5 Environments and flavors (ADR-0008)
- **Backend environments:** `local` → `staging` → `production`. The **pilot is the first production cohort**, not a separate environment, so moving to production later needs no reinstall or data migration. This deviates from the arch doc's four-environment list.
- **App flavors:** `dev` and `staging` carry applicationId suffixes (each registered in Firebase); `prod` uses the final applicationId (A11). The pilot ships `prod` on Play's **closed testing track**.
- Content and model packs promote through environments independently of app builds.

---

## 9. Quality system

**Definition of Done.** A task is done only when it:
- works offline;
- has Bangla text **and** audio for every string (TTS placeholder allowed in dev and staging only);
- has empty, loading, error, offline and stale states;
- is tested on a low-end phone;
- has a reversible migration wherever the schema changed;
- is logged and instrumented;
- passes the contract fixtures;
- has agronomist review for any agronomic copy.

**CI: one workflow `ci.yml`** with path-filtered jobs and an aggregate **`ci-ok`** required check, so skipped jobs never hang. It keeps the vault template's dependency audit.

| Job | Runs |
|---|---|
| mobile | `flutter analyze`, format check, `fd_*` unit tests, widget tests, **goldens on Linux only with Noto Sans Bengali loaded**, raw-string check (no `Text('…')` literals in `features/**`; everything goes through `SpokenText(key)`), `dart pub outdated` |
| mobile-release (tags) | AAB build in the protected `release` environment; **`bundletool get-size total`** against a low-end arm64 device spec; **16 KB page-alignment check** on every `.so`; fail if a `prod` build contains TTS audio |
| mobile-nightly | emulator integration tests (aeroplane mode, sync chaos) on Linux KVM runners |
| backend | `ruff check`/`format --check`, `pytest` on a Postgres+PostGIS service, Alembic upgrade → downgrade -1 round-trip, RLS + union-scope tests, `pip-audit` |
| contracts | fixture validation, Dart + Python fixture suites, block breaking edits inside `vN/` |
| content | `build_pack.py` checks + rendered Bangla/audio preview artifact |
| ml-gate | `ml/gate/evaluate.py` against `config.yaml` before a model pack can be registered |
| pr-title, two-approvals | Conventional Commit title; second approval on sensitive paths |

**Deploys:** `main` → staging automatically. `backend-v*` tags → production through a protected environment with manual approval.

**Test layers:**
- pure-Dart unit tests: DecisionPolicy, projection + ordering merge, bands, dosage bands, urgency, follow-up policy;
- widget/golden tests for the component set;
- on-device aeroplane-mode integration tests;
- **sync chaos tests:**
  - kill mid-push;
  - duplicate push, and the same id with a different payload;
  - clock skewed ±2 days;
  - storage full;
  - reboot with a pending outbox;
  - an expired tus upload;
  - a pack swap mid-case;
- backend tests against real Postgres.

**Size budget measured two ways:** download size (bundletool, arm64 low-end spec) and **on-disk size after first run** (real device), with no duplicated pack assets.

**Observability from day one (PRD §20), buffered on device and synced:** crash rate, outbox age, dead-letter count, sync failure rate, capture→result time, abstention rate, out-of-scope rate, band distribution, blind-review accuracy, override rate, follow-up completion, diagnosis→action rate (`action_taken`), pack download success, median case MB.

---

## 10. Pre-development activities

Non-code items are the real critical path. Each has one named owner. **Day 1** items start immediately.

| # | Activity | Owner | When / why |
|---|---|---|---|
| A0 | **Patch the vault hook** `mewvault/hooks/pre-tool-use.js`: (a) accept pytest `tests/**/test_<name>.py`; (b) compare the tier case-insensitively (currently `=== 'MewKing'` never matches `mewking`); (c) find `Project_Status.md` from the edited file's folder, not the session cwd; (d) let `proposals/`, `decisions/`, `Project_Status.md`, `log.md` through the plan gate. **Owner reviews the diff first.** | Claude + owner | Day 1. Otherwise every backend file is blocked and the plan gate doesn't protect this project |
| A1 | Confirm pilot union(s), cohort size, **Boro go-live week 19** with BRAC | BRAC ops | Day 1 |
| A2 | **Field-photo collection during the current Amon season** (harvest Nov–Dec) through BRAC workers' WhatsApp: **sent "as document"** (no compression), 4 shots per plant, agronomist-labelled, **include blast**, **with a signed photo consent** | BRAC ops + ML | Day 1. Amon symptoms disappear after harvest |
| A3 | Name the **agronomist**, **content owner**, **directory owner** | Product lead | Week 1 |
| A4 | Voice talent + dialect choice + recording workflow (`import_audio.py`). **Real audio must be complete by week 14.** TTS placeholders unblock development until then | Product/design | Week 1 |
| A5 | Resolve PRD §25 decisions 1–7 and N1–N10 (§14) | Product lead + BRAC | Week 1–2 |
| A6 | **Buy 3 phones (§8.4)**, then run the device survey of the pilot cohort (Android version, RAM, storage, OEM, Play presence, shared-handset rate) | Mobile lead + BRAC ops | Phones day 1; survey weeks 1–3 |
| A7 | Play Console **organization** account. Check whether BRAC already has one; a new one needs D-U-N-S + verification (can take weeks). BRAC ops owns **enrolling every pilot farmer's Google account** on the closed track. **Internal-track dry run by week 6** | Product lead + BRAC ops | Day 1 |
| A8 | **Gate before any real farmer data** (WhatsApp photos included): legal basis, hosting region / data residency (check the current status of Bangladesh's 2025 personal-data ordinance), BRAC agreement | Product + legal + BRAC | Week 1–2 |
| A9 | DAE directory data-sharing agreement (office lines only until it allows more); verify the call-centre number | BRAC ops | Weeks 1–4 |
| A10 | Consent text (Bangla), photo-collection consent, privacy policy (BN + EN), Play data-safety draft | Product + legal | Photo consent day 1; the rest weeks 1–4 |
| A11 | Brand spelling + **applicationId**: irreversible on Play | Product lead + BRAC | Week 1 |
| A12 | Design kickoff in flows §17 order (result → capture → components → home → evidence → follow-up → states → first run); icon validation with farmers | Design lead | Week 1 |
| A13 | Firebase (FCM only) + Sentry | Backend | Week 1 |
| A14 | **Signing-key ceremony:** Play upload key, pack-signing ed25519 key, model-pack signing key. Stored in `mewvault/secrets/` + GitHub `release` environment | Tech lead | Week 1 |
| A15 | **Create the GitHub Team org**, seats (engineers, agronomist, designer), rulesets | Tech lead | Day 1 |
| A16 | Bangladeshi SMS aggregator for staff phone OTP (**blocker before Phase 2**) | Backend + BRAC | Weeks 1–6 |
| A17 | Confirm team start dates; reviewer staffing + SLA for pilot escalations (PRD §25 Q7) | Product lead + BRAC | Week 1 |

---

## 11. Phase 0 spikes: go/no-go for Flutter (run in week 2, on the day-1 phones)

Spike code is **throwaway**. Each spike's output is a number and a decision recorded in ADR-0002. "Cheapest phone" = the 2 GB / Android Go device.

| Spike | Question | Pass criterion (cheapest phone) | If it fails |
|---|---|---|---|
| S1 | Live capture coaching in Dart (blur via Laplacian variance, darkness, glare on downscaled frames) | ≥ 5 analysed frames/s, UI ≥ 50 fps, **peak PSS ≤ 350 MB**, stable 10 min; also check Impeller rendering on Unisoc/PowerVR GPUs | Kotlin CameraX `ImageAnalysis` plugin behind a Dart interface |
| S2 | LiteRT inference: package health (`tflite_flutter` vs `flutter_litert` vs a thin Kotlin plugin over LiteRT), on an isolate, XNNPACK, no NNAPI | **JPEG → result** < 2 s cold, < 800 ms warm, including native decode/resize | Thin Kotlin LiteRT plugin |
| S3 | Size: AAB with the chosen deps + sample pack + stand-in model | bundletool download ≤ 40 MB for arm64 low-end; on-disk after first run ≤ 60 MB; **16 KB alignment passes** | Trim deps, file-level on-demand packs, model as a downloadable pack |
| S4 | Background sync on the battery-killer OEM | **20 trials per phone** across swipe-away, reboot without reopening, 12 h Doze, battery saver: outbox drains within 30 min of connectivity in ≥ 19/20; **no `database is locked`** | Native Kotlin WorkManager worker owning DB access; `setForeground` with a `dataSync` foreground service (Play declaration; Android 15 limits noted); in-app guidance for that OEM |
| S5 | Bangla rendering + bundled Opus, auto-play on screen entry | Correct conjuncts in goldens; audio starts < 300 ms | Bundle Noto Sans Bengali; AAC codec |
| **S6** | **Follow-up reminders survive the real world** | Reminder fires **3–7 days later**, after a reboot + OEM kill + a manual clock change, on 3/3 phones, using `inexactAllowWhileIdle` (no exact alarms) and rebuild-on-boot/open; Home card fallback works with notifications denied | Native Kotlin WorkManager-based reminder scheduling |

**Dependency review (Phase 0).** Confirm on pub.dev that each package is maintained and supports Flutter 3.41.7, then pin exact versions:
- **Core packages:** `flutter_riverpod`, `go_router`, `drift`, `workmanager` **≥ 0.9.0+3**, `camera`, `just_audio`, `record`, `flutter_local_notifications`, `permission_handler`, `firebase_messaging`, `share_plus`, `app_links`, `flutter_image_compress`, `uuid`, `sentry_flutter`, an ed25519 library.
- **Reported by the reviewers and still to verify:**
  - `tflite_flutter` is stale (`flutter_litert` is an active fork);
  - `sqlite3_flutter_libs` is deprecated in favour of drift bundling SQLite;
  - `tus_client_dart` is stale. Default: write a ~150-line tus client in `fd_data`.
- **Not used:** `connectivity_plus` as a sync trigger; `archive` for pack install (packs are file-level).

---

## 12. Phased roadmap (19 weeks; week 1 = 14 Sep 2026; go-live week 19 = 18 Jan 2027)

Each phase gets its own `phase-N-plan.md` (bite-sized TDD tasks), written at the end of the previous phase. Exit criteria are shown on the cheapest phone, in Bangla, with the network off.

**Phase 0 — Foundations (weeks 1–2).**
- Repo, org, rulesets, CODEOWNERS; monorepo skeleton; fvm and `make doctor`; docker stack; `ci.yml` green on empty skeletons; Sentry; ADRs 0001–0009.
- **Contracts frozen** with shared fixtures; `PlaceholderModel`; content-pack schema + `build_pack.py` + fixture pack.
- Spikes S1–S6 on the phones in week 2.

*Exit:* a device sends a case to the local backend and gets a placeholder result through the contract; the spike decisions are recorded.

**Phase 1 — Offline vertical slice (code done before week 1; Phase 1c and the formal exit on the cheapest phone by the end of week 3, amendment-03).**
- `fd_data` first: event store, outbox + dead-letter, sync, enrolment, tus client.
- `fd_content` runtime: install/verify, `Catalogue`, `SpokenText`, `SpokenScreen`.
- **Home shell + bottom nav.**
- First run, including the role question.
- Guided capture + quality screen.
- DecisionPolicy + placeholder; provisional result.
- Result core: diagnosis, band picture, other possibilities, typical signs, treatment steps with `action_taken`, do-not warning, act-within, cost.
- Silent field record.
- Backend: identity, consent, cases, media, content.
- **First internal-track release (week 6).**

*Exit:* a full diagnosis works in aeroplane mode on the cheapest phone and syncs when the network returns.

**Phase 2 — Honesty layer, human backstop, outcome loop (weeks 4–7, amendment-03; split into 2a, 2b and 2c by amendment-04, and 2a, the Gallery, was built before week 1, on Phase 1's lead). All three must-survive features land here.**
- *Diagnosis:* evidence loop; incidence; abstention and out-of-scope screens (second out-of-scope → human); describe path (rule scorer, capped band); "this isn't right" dispute.
- *Human backstop:* voice note; escalation ladder + directory (hours, closed-office rule, directions, last-verified, report wrong number) + offline dial; My escalated cases.
- *Outcome loop:* **follow-up + outcome** (S6 design; "worse" → immediate top-priority escalation).
- *Backend:* escalation routing + SLA fallback; **review page** (staff auth, union scoping, audit, three reply kinds, override with adjudication fields, chemical-step confirmation, visit scheduling, blind-review queue); directory.
- *Feedback:* export to the dataset registry; `ml/gate/config.yaml` ratified; real Bangla audio for the P1–P2 screens.

*Exit:* every case the model can't handle reaches a named human, whose answer reaches the farmer spoken inside the case; overrides are captured as adjudicable labels; follow-ups fire after a reboot.

**Phase 3 — Loops and return reasons (weeks 8–11, amendment-03).**
- *Profiles and consent:* multi-profile chooser + "I am helping someone else"; notifications that name the farmer and switch profile; consent UI + withdrawal flow.
- *Fields and dosing:* lazy field questions (voice-clip names, season/festival sowing, picture size bands); quantity dosing.
- *Return reasons:* history (khata); Learn + Home tip cards; nearby alerts (distinct-field signal → staff approval → targeted, k-safe copy); share card + landing page + App Links; "worked for others" (threshold, spoken empty state).
- *Misc:* settings (voice speed); Coming Soon. **Real audio complete by week 14.**

*Exit:* the system produces a learning signal and a reason to open the app when nothing is wrong.

**Phase 3.5 — UI/UX polish and usability (weeks 12–14).** See amendment-03 §7.

**Phase 4 — Model v1, hardening, go-live (weeks 15–19).**
- *Model:* model v1 through the gate (week 15) → shadow on BRAC staff devices (weeks 16–18); rollback triggers defined.
- *Hardening:* chaos suite green on 3 phones; size measured both ways; 16 KB check; battery/storage/data use over a realistic week.
- *Store and ops:* Play compliance (data safety, permission justifications, BN/EN privacy policy); farmer accounts enrolled on the closed track; rollback rehearsal (app, content, model); on-call rota.
- **Go-live week 19** with model v1 at 100%.

*Exit:* pilot farmers are using it; all day-one metrics are flowing.

### The true critical path (not code)

| Chain | Must finish by |
|---|---|
| Photos → agronomist labels → training → gate | week 15 |
| Approved copy → recording → complete audio | week 14 |
| Play org account → verification → internal track → closed track + farmer enrolment | internal track week 6; enrolment week 18 |
| SMS aggregator → staff OTP | week 7 (or interim TOTP + PRD amendment) |
| BRAC reviewer staffing + SLA | week 10 |

### Cut order if the timeline slips

Cut in this order: 1) Coming Soon demand taps → 2) "worked for others" → 3) Learn library (keep one Home tip card) → 4) share with a neighbour → 5) automated outbreak detection (staff publish alerts manually from the review page) → 6) multi-profile chooser, only if the survey shows shared handsets are rare (the per-profile consent model stays).

**Never cut:** outcome loop, escalation ladder, voice on every screen (PRD §8).

**Weekly rhythm:** as in arch doc §13. Monday plan against exit criteria, daily 3-line standup, Wednesday design + content + audio review, Thursday model review, Friday demo on a cheap phone with the network off.

---

## 13. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Background sync / reminders killed by OEMs | Silent data loss; the loop breaks | S4 (20 trials) + S6; reminders rebuilt from events; Home fallback cards; Kotlin engineer budgeted here |
| Flutter jank or memory on 2 GB phones | Core loop unusable | S1–S3 with native fallbacks |
| Audio and copy don't finish | Excludes the users | TTS placeholders in dev; `prod` builds refuse them; real audio due week 14; `SpokenScreen` makes audio cheap per screen |
| Photo / label chain slips | No model v1 at go-live | A2 day 1; weekly tracking. Fallback: go live on the placeholder with conservative floors and heavier escalation |
| Blast (Boro's main disease) not in model v1 | Many "don't know" results in Feb–Mar | Collect blast photos now; staff escalation for it; abstention keeps the answers honest |
| Uncalibrated model triggers false outbreaks | Alert channel muted | Human-confirmed case + staff approval required; model-only signals kept separate |
| Review page is the only override source; biased sample | Weak or biased training signal | Blind-review sample; agronomist adjudication; console first after the MVP |
| Re-identification from small counts or photos | Trust and legal harm | k = 5, reference images on share cards, face blur, union-scoped reviewers, audit |
| Escalation promise unstaffed | Trust collapse | A17 staffing + SLA; central-reviewer fallback; call-centre offer |
| Irreversible store choices | Stuck with a bad ID or account | A7, A11 in week 1; pilot on the prod applicationId |
| Vault hook blocks or fails to gate | Blocked work, or gate bypass | A0 on day 1 |

---

## 14. Open decisions

From PRD §25:
1. Diagnoses per farmer per season.
2. Console: same workspace, second app. **Resolved** by D2 + §3.1.
3. Content and directory owners (A3).
4. Abstention threshold policy. Floors now live in the model pack; decide who ratifies them (proposed: ML lead + agronomist at Thursday model review).
5. "Which field is this?" before or after the provisional result. Recommend **after**.
6. Chemical-step gating: always, or above a cost/risk threshold. The unlock mechanism exists either way (§6.3).
7. Voice-note response commitment (feeds the N10 SLA).

New:
- **N1.** Brand spelling + applicationId (A11).
- **N2.** Play Console org account (A7).
- **N3.** Hosting region and legal basis (A8).
- **N4.** GitHub org name. Team plan is decided (D6).
- **N5.** Staff login: phone OTP per the PRD (needs A16), or interim password + TOTP with a PRD amendment.
- **N6.** minSdk from the survey.
- **N7.** Trunk-based git (ADR-0003). Recommended; confirm with the team.
- **N8.** Retention periods for voice notes and escalation media.
- **N9.** Ratify the gate thresholds in §7.
- **N10.** SLA hours before an escalation moves to the central reviewer.

---

## 15. How development starts, in order

1. **Owner reviews and approves this plan.** Set `plan_approved: true` in `Project_Status.md` (MewKing).
2. **Day 1, non-code:**
   - A15 (GitHub org);
   - A7 (Play account);
   - A6 (buy the phones);
   - A2 + A10 photo consent (photo collection starts);
   - A1 (BRAC confirmation).
3. **Day 1, A0:** I show the hook diff; the owner approves; it lands in `mewvault/`.
4. **Fix this machine** (§8.1): start Docker, update `.zshrc`, install fvm/gitleaks/pre-commit, create the low-end AVD.
5. **Create the repo:**
   1. `git init -b main` in the project root;
   2. add `.gitignore` (D8 list) and `.gitattributes` **before the first commit**;
   3. `gh repo create <org>/foshol-doctor --private --source . --remote origin`;
   4. set rulesets via `gh api`.

   Vault rule: Claude never auto-commits, so commits are run by an engineer or approved explicitly.
6. **I write `phase-0-plan.md`:** bite-sized, test-first tasks for the skeleton, docker stack, CI, contracts + fixtures, DecisionPolicy + placeholder, content tooling, spike harnesses.
7. **Execute Phase 0.** At the week-2 exit review, spike results → ADR-0002 → adjust Phases 1–4 → write `phase-1-plan.md`.

---

## 16. PRD amendments to propose (the PRD wins until these are accepted)

1. The "What I saw" panel shows labelled **typical signs** until the model emits `observed_signs` (§10.7).
2. Alert copy shows **no counts below k = 5**, and share cards use a **pack reference image** (§10.11, flows §11).
3. The **pilot is the first production cohort**. Arch doc §13 lists four environments.
4. **Staff login:** interim password + TOTP only if the SMS aggregator isn't ready (§20).
5. The inference contract adds `band` and `content_version`, and `abstain` is computed per case by DecisionPolicy (§10.3 shape preserved).
6. **Git:** trunk-based instead of `develop` (arch doc §13).
7. **Tips:** covered by PRD §9; "save favourite tips" deferred.
8. **Navigation:** slot 2 is the Gallery of pack disease photos, and Khata moves under Me (amendment-04; PRD §21).

---

## 17. Verification record (2026-09-10)

| Reviewer | Verdict | Main issues, addressed in rev 2 |
|---|---|---|
| Requirements coverage | Not ready | Farmer-facing escalation replies, chemical-step unlock, disputes, routing/SLA, Home/nav, describe-path scoring, `action_taken`, directory behaviours, cross-cutting states |
| Flutter / offline | Safe **only if** S4 is tightened and S6 added | Notifications, DecisionPolicy placement, ordering/dead-letter, version pinning mid-case, DB locking, package health, size ambiguity |
| Backend / privacy / ML | Hold approval | Device enrolment + membership, staff auth + audit, consent withdrawal, k-anonymity, gate thresholds, leakage, label bias, shadow rollout, outbreak definition, sync contract gaps |
| Environment / git / delivery | Not executable as written | GitHub Free limits, pilot applicationId, AAB/versionCode, vault hook conflicts, timeline, LFS cost, CI gaps, Play prep |

**Verified by hand after the reviews:**
- GitHub account `NeamulMorshed` is on the Free plan with 0 orgs.
- The Docker daemon is not running.
- `.obsidian/` is in the project root.
- Hook TDD paths `pre-tool-use.js:283-290` and secrets regex `:54` behave as the reviewers described.
- **New finding:** the MewKing gate at `:136-138` never fires for this project, because of a case-sensitive tier check and a status lookup from the session cwd.
