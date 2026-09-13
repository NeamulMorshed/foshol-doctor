# Phase 2b — The honesty layer and the outcome loop: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

> **Approved by the owner on 2026-09-13**, with every decision as written; P2b-1, P2b-6, P2b-9 and P2b-12 were confirmed first. Code starts once `feat/model-litert` has merged (P2b-18).

**Goal:** On the phone, every diagnosis is honest about what it knows, and every treatment closes its loop:
1. after the first answer, the app asks for up to 3 more photos, each with an example picture, and the certainty picture rises as they arrive; the farmer can stop at any point;
2. a tap per nearby plant says how widespread it is, or the farmer skips and the urgency becomes "monitor";
3. "not sure" and "not a rice leaf" get their full screens; a second "not a rice leaf" in one case sends the farmer to a person;
4. with no usable photo, the describe path (plant part → symptom → 3–5 yes/no questions) reaches a result capped at "fairly sure";
5. "এটা ঠিক না" records a dispute on any named result;
6. a treatment schedules a follow-up; a local notification (one reminder, then quiet) opens four picture answers; "worse" sends the farmer to a person at once, and "no change" starts a new photo check.

Everything works in aeroplane mode. Each of these is a device-authored event that syncs. Phase 2c's backend routes the ones a person must see.

**Status:** written and approved 2026-09-13 (owner, in conversation: "approve").

**Architecture:**
- **Facts on the phone, routing in 2c.** The phone appends typed events. amendment-01 §3.6 already assigns the two routing rules to payloads: "the second out-of-scope result in a case routes to a human" reads `inference_recorded`, and "a worse outcome escalates immediately at top priority" reads `outcome_recorded`. 2c's escalation module applies them on the server.
- **Per-photo raw scores are stored** on `evidence_added` (a new optional `model_scores`), so `DiagnoseEvidence` combines every model-eligible photo in the case. This closes ADR-0004's as-built note ("decides on one photo until the Phase 2 evidence loop stores raw scores per photo").
- **Four pure policies in `fd_domain`:** `EvidencePolicy` (the next ask), `Incidence` (the spread sentence and the urgency), `DescribeScorer` (the describe path's rule scorer, band capped at `fairly_sure`) and `FollowUpPolicy` (when a follow-up is due, its one reminder, then quiet).
- **Reminders are a projection.** `FollowUpPolicy` reads the case events; `RebuildReminders` cancels and reschedules every notification on each app open, so a reboot, an OEM kill or a clock change can't lose one (plan §3.2).
- **The screens** live in `fd_farmer_ui`; `farmer_app` binds the notification adapter behind a `ReminderScheduler` port.

**Tech Stack:** Flutter 3.41.7 / Dart 3.11.5 (fvm), Python 3.12 (uv). New pins in `farmer_app` only: `flutter_local_notifications: 22.3.0` and `timezone: 0.11.1` (Phase 0 dependency review: compatible with 3.41.7), plus Android core-library desugaring (`desugar_jdk_libs:2.1.4`, `spikes/RESULTS.md`). No new dependency in any other package.

**Spec:**
- `plan.md` §2.1 rows 6, 7, 10, 12, 16 and "This isn't right"; §3.2 (DecisionPolicy steps 1–5, "Follow-ups"); §4.2 (the event types); §4.4 (`rules/evidence_policy.yaml`, `describe/rules.yaml`); §12 Phase 2, the *Diagnosis* and *Outcome loop* bullets.
- `amendment-04-gallery-tab.md` §7 (the 2b scope); `amendment-03-ux-track-and-connectivity.md` §3 (offline-first) and §6 (function first); `amendment-01-clean-architecture.md` §3.6 (the rules table).
- `raw/fasol-doctor-mvp-user-flows.md` §0.6, §5.5, §5.6, §5.9, §5.10, §7, §10, §15; `raw/fasol-doctor-PRD.md` §10.2, §10.4–10.6, §10.10.
- `docs/ux/reconciliation.md` §2 rows 5 (the follow-ups card), 7, 11, 13, 14, 15, 16, 17 (dispute), 18, 19, 24, 25; §4 (definition of done).
- ADR-0004, ADR-0005, ADR-0006.
- `phase-1b-plan.md` deliberate deviations 7 and 8; `phase-1b-final-review.md` recommendation 7 (a pre-flight failure-mode pass, below).

## Where things stand (2026-09-13)

| Item | State | Effect on 2b |
|---|---|---|
| `main` | `342e7b9`: Phase 2a merged (#22 `5c15be5`, #23 `342e7b9`); CI green (run 34711572894) | 2b branches from `main` once `feat/model-litert` has merged (P2b-18) |
| `feat/model-litert` (amendment-05) | 9 local commits, not merged; conflicts with `main` in `catalogue.dart` and `pack_copy_test.dart` (both sides keep) | overlaps 2b in `farmer_app/lib/bootstrap/bootstrap.dart`, `farmer_app/pubspec.yaml` and `mobile/pubspec.lock`. Its real model has `healthy`, `not_rice_leaf` and `leaf_blast`, which the loop and the unsure screen must handle |
| Phase 1 exit | the S23 and cheapest-phone checklists are still owner-run | not blocking. 2b adds its own phone checkpoints |
| Result screens | `DiagnosisView` complete; `NotSureView`, `NotRiceView` and `HealthyView` are the interim screens (P1b-11) | T8 replaces the first two |
| Evidence | `DiagnoseEvidence` decides on one photo; `EvidenceRequested` is typed but provisional; no ask screen | T2, T6, T7 |
| Payload schemas | 7 frozen (P1b-12). `evidence_added` has a fixture and no schema. 14 device-authored types have open payloads | T1 freezes 10 more (P2b-2) |
| Content pack | `rules/evidence_policy.yaml` has `model_eligible` and `max_extra_asks` only; no describe rules; `images.lock` exists (2a) | T4 adds asks, example images and describe rules |
| Notifications | no dependency. S6's open finding: the alarm fired on the emulator, and no notification ever showed | T11 debugs this first, before trusting the path |
| Device schema v1 | still open (no `app-v*` tag) | 2b changes no table. Follow-ups are a query over `case_events` (P2b-16) |
| Backend | stores any device-authored type (`CaseEventRecord.is_well_formed` checks consent only); frozen payload schemas are checked against fixtures in tests | 2b changes no backend code. T1 adds fixtures |
| PRs #14, #15 | drafts: backend outbox and `contracts/sync` | no overlap: 2b touches `contracts/events` and `contracts/content-pack` |

**Phone checkpoints.** Three tasks end with the dev build on the emulator or the owner's S23, in aeroplane mode: T7 (the evidence loop and incidence), T9 (the describe path) and T11 (a follow-up notification shows, and still shows after the app is swiped away; the reboot check on the S23).

## Global Constraints

Inherited from `plan.md`, `phase-1b-plan.md`, `phase-1c-plan.md`, `phase-2a-plan.md` and amendment-03. Every one applies. The ones this phase touches:
- Every core flow completes with **zero network**. Sync is never a gate.
- **No text without audio.** Audio auto-plays on screen entry, with repeat always visible. A line with no sound shows the "sound not available" marker.
- **One question per screen.** No free-text input and no date entry anywhere in the core loop.
- Confidence is a **picture plus spoken words, never a percentage**. Four bands.
- **"Ask a person" is present at every confidence level.**
- `CaseEvent` is **append-only**; a case pins its content and model versions at `case_opened`.
- **No user-facing literal** in `fd_farmer_ui/lib/features/**`. Every word comes from the pack through `SpokenText(key)`; the keys live in `UiKeys`, and `pack_has_every_ui_key_test.dart` proves the fixture pack has each one.
- **Every screen is a `SpokenScreen`.** **Style comes from `fd_ui_kit` only.** **Accessibility floors** (reconciliation C10): touch targets ≥ 48dp, the main action ≥ 56dp, body text ≥ 16sp, contrast ≥ 4.5:1; `floors_test.dart` covers every new screen state.
- **Widget keys the tests use stay.** The list in `phase-2a-plan.md`, plus 2a's `tab-gallery`.
- **`fd_farmer_ui` depends on no plugin and no adapter.** Device services are interfaces in `fd_farmer_ui/lib/src/platform/` or ports in `fd_application`, bound in `farmer_app` (P1b-14).
- **Contracts stay v1.** Every change is additive (a new optional field, a new schema file). `contracts/` is a sensitive path for the review gate; `SOLO_MODE` makes it one approval, advisory on GitHub Free.
- **Golden tests run on Linux only** (phase-1c P1c-4). Locally, run `fvm flutter test -x golden`.
- **Exact pins** for every dependency this phase adds.
- **Vault rules:** Claude never auto-commits. Each "Commit" step is run by an engineer, or by Claude only after explicit approval in that session. Pushing needs the owner's approval in that session.
- **Commits:** Conventional Commits; scopes `app`, `domain`, `application`, `inference`, `data`, `content`, `backend`, `contracts`, `infra`.

New in Phase 2b:
- **A person is never promised before one is assigned.** Until 2c routes cases, every "ask a person" dials the pack's call centre (P1b-10), and no screen says "sent" or "a person will reply" (P2b-1).
- **The first answer is never gated.** The provisional answer shows on photo one (PRD §10.4).
- **The cap lives in the decider,** not the UI: `CaseRules.maxExtraAsks` ≤ 3 (PRD §10.5).
- **Scores from two model versions are never combined,** and describe-path scores are never combined with photo scores.
- **No ranked list below the floor. Out of scope never guesses** (PRD §10.6).
- **Reminders:** `inexactAllowWhileIdle`, no exact-alarm permission; one reminder, then quiet; rebuilt from the events on every app open (plan §3.2).
- **A permission is asked when it's first needed,** with one spoken sentence and "not now" (flows §0.6). Denying notifications is survivable: the follow-up still shows on Home.

**Pre-flight failure-mode rules** (phase-1b final review, recommendation 7). Each task's tests cover the rows that touch it:

| # | Failure or race | Rule |
|---|---|---|
| F1 | A double tap on an answer, a "done", an outcome or a dispute | every new action has an in-flight guard; the decider rejects the duplicate anyway (one dispute and one outcome per follow-up) |
| F2 | The app is killed mid-loop | the case stays open with its evidence and no presented diagnosis; nothing is lost, and nothing resumes it until khata (Phase 3). Recorded as a known limit |
| F3 | Uploaded photos are purged (`clear-sent`) before a later decision | decisions never re-score a photo: they read `model_scores` from the stored events (P2b-2) |
| F4 | A pack update activates between a treatment and its follow-up | no pack is ever deleted (P1b-18), so the case's pinned pack is always installed; the follow-up screen speaks only `ui.*` lines, which every pack has |
| F5 | The phone's clock is wrong or changes | due dates come from the event's `device_time` plus whole days; the rebuild on every app open recomputes from the events |
| F6 | Notification permission denied, or the notification never shows (S6) | the Home card is computed from the same projection, so it's always there when due |
| F7 | Two rebuilds at once (app open and a new treatment) | `RebuildReminders` runs one rebuild at a time and reads the events on its turn; notification ids come from the case id, so a rebuild replaces a case's notifications rather than adding to them |
| F8 | A notification tap for a case that is already closed | opens Home, not a follow-up |
| F9 | Every adapter failure (notification plugin, drift) | caught in the adapter and turned into a sealed outcome; never thrown to a screen |

## Decisions this plan makes (approved 2026-09-13)

Each is the recommended default. ★ marks the ones that most change the tasks if reversed. The owner confirmed P2b-1, P2b-6, P2b-9 and P2b-12 on 2026-09-13; the rest are confirmed with the plan's approval.

| # | Decision | Why |
|---|---|---|
| P2b-1 ★ | **Facts on the phone, routing in 2c.** 2b appends `inference_recorded`, `dispute_raised` and `outcome_recorded`; it doesn't append `escalation_raised`, which is the farmer's explicit "send my case" in 2c's ladder. Until 2c, the screens that need a person lead with the call-centre dial and never say "sent". | amendment-01 §3.6 puts both routing rules on those payloads. Saying "sent to your field worker" before anything routes would break the trust the escalation promise is for (plan §13, "escalation promise unstaffed"). |
| P2b-2 | **Ten payloads freeze** (additive): `evidence_added` (+ optional `model_scores`, `quality_weight`), `inference_recorded` (the inference-result contract by `$ref`), `evidence_requested`, `evidence_skipped`, `incidence_recorded`, `context_answered`, `dispute_raised`, `follow_up_scheduled`, `outcome_recorded`, `case_closed`. `case_opened` gains an optional `follows_case_id` (P2b-12). New optional fields are left out of the JSON when null, so older events keep their hashes. | The decider needs each of them (amendment-01 §3.6: payloads freeze "with the task that reads them"). Storing raw scores on the evidence event means a decision never needs the photo again (F3). |
| P2b-3 ★ | **The flow:** photo 1 → the provisional answer (row 13) with the ask beneath it (rows 14–15) → more photos → incidence → the full result. `diagnosis_presented` and `treatment_issued` are appended only at the full result. If the farmer stops while the band is below `very_sure`, the full result carries the line "this is my best guess so far" (`ui.result.provisional`). | PRD §10.4: the first answer is never gated. Issuing a treatment only once the answer settles means one treatment and one follow-up per case, not one per photo. |
| P2b-4 | **When the engine asks:** the band is `fairly_sure` or `unsure`; the case is under its cap; and the pack has an ask for the top two candidates (an unordered pair), or a default ask. `very_sure` never asks. Every ask's evidence type must be model-eligible (the validator refuses others). A below-floor answer goes to the unsure screen, which offers the default ask as "one more photo". | Plan §3.2 step 4: "the shot that best separates the top two candidates". Asking for a shot the model can't score would add a step without adding certainty. |
| P2b-5 | **Rising certainty is a bar** filled to the top candidate's calibrated score, with no number and no step count, beside the spoken band word. | Flows §5.5: "a filling bar makes it a collaboration"; never a percentage. |
| P2b-6 ★ | **Incidence is one tap per plant, no photos:** "does this plant have the same marks?" yes or no, for 3 or 4 plants. `incidence_recorded {plants_checked, plants_affected}`. Urgency: skipped → `monitor`; 0 affected → `not_spreading`; 1 → `some_plants`; at least half → `spreading`. Each (checked, affected) pair has its own spoken sentence key (`ui.incidence.3_of_4` …, 9 keys). Asked only after a named diagnosis (not healthy, not abstain, not out of scope). | PRD §10.5: "capture 3–4 plants, one tap each". Photos per plant would add storage and time for a number the farmer can judge; the spoken figure needs a recorded sentence per pair because the pack has no digit clips (P2a-7). |
| P2b-7 | **The full unsure screen** (row 18): "I'm not sure what this is", then "what I would ask a person", then: ask a person (the call centre, primary), one more photo (only while the case can still ask), describe it instead. No ranked list. | Flows §5.9, with 2c's ladder buttons replaced by the call centre until 2c. |
| P2b-8 | **The full out-of-scope screen** (row 19): take the photo again (same case), another crop ("this app knows only rice for now", then the call centre), ask a person. **The second out-of-scope result in a case** changes the screen: it leads with "let's ask a person" and the call centre; taking another photo stays offered. | Flows §5.10. 2c's backend routes the case from the same `inference_recorded` events (P2b-1). |
| P2b-9 ★ | **The describe path** (rows 7, 11): the Diagnose tab gets an entry screen, with the photo as the largest input and "describe it" beneath (2c adds the voice note). The capture screen's "ছবি তুলতে পারছি না" and a denied camera (after one spoken sentence) open the describe path. **Answers are taps only**: constrained voice ("যেস বা না বলুন") is deferred, because it needs an offline Bangla recogniser and a dependency review. Plant parts are kit icons; symptoms are pack photos. `context_answered {kind, id, answer?}` per answer, then an `inference_recorded` with `model_version: describe-rules@<content_version>`, `evidence_count` = the number of answers, band ≤ `fairly_sure`. | PRD §10.2 names tap or voice, so tap alone meets it; voice is recorded as a deviation. The frozen contract needs `evidence_count ≥ 1`, and the answers are the evidence. ADR-0004 gets a note. |
| P2b-10 | **"এটা ঠিক না"** sits on every named result, photo or describe. One tap appends `dispute_raised {problem_id, band}`; the next screen says the objection is noted, then offers the call centre, another photo and describe. One dispute per case. | Plan §2.1: "this isn't right → review queue". The review queue is 2c; until then the dispute is recorded and synced, and the farmer is offered a person now. |
| P2b-11 | **Follow-up timing:** `treatment_issued` comes with `follow_up_scheduled {treatment_id, due_on}`, where `due_on` is the presented date plus the treatment's `follow_up_days`. The notification fires at 09:00 Asia/Dhaka on `due_on`, with one reminder at 09:00 two days later, then quiet. The Home card shows from `due_on` until it's answered. The time zone is fixed to Asia/Dhaka (no DST), so no time-zone plugin is needed. | PRD §10.10 and flows §10: one reminder, then quiet. The pilot is in Bangladesh only. |
| P2b-12 ★ | **Outcomes** (rows 24–25): resolved → `outcome_recorded` + `case_closed`; improving → the same, and the spoken advice "keep going; if it gets worse, ask a person"; no change → the outcome, `case_closed`, then a new photo check in a new case whose `case_opened` has `follows_case_id`; worse → the outcome, the case stays open, and the screen leads with "let's ask a person" and the call centre. The consented before/after photo waits for Phase 3's consent screen (P1b-8). | Re-diagnosing inside the old case would combine pre-treatment photos with new ones; a linked new case keeps both honest and lets the reviewer see the history. |
| P2b-13 | **The follow-up doesn't name the farmer or the field yet.** Profiles and fields have no names until Phase 3 (reconciliation rows 2 and 22), so it says "আপনার ধান কেমন আছে?". Recorded as a deviation from row 24 until Phase 3. | Nothing to name them with yet. |
| P2b-14 | **Notification permission** is asked on the result screen the first time a follow-up is scheduled: one spoken sentence ("I'll remind you in N days") with allow and not now. Android 13+ asks at run time; older versions are granted. Denied → the Home card only (F6). | Flows §0.6. `permission_handler` failed to build in Phase 0; `flutter_local_notifications` has its own request call. |
| P2b-15 | **Dependencies:** `flutter_local_notifications: 22.3.0` and `timezone: 0.11.1`, exact pins, in `farmer_app` only, plus core-library desugaring. A `ReminderScheduler` port in `fd_application` and a `NotificationPermission` interface in `fd_farmer_ui/lib/src/platform/`. | P1b-14 keeps screens plugin-free. The versions were checked against 3.41.7 in Phase 0. |
| P2b-16 | **No table change.** `CaseEventStore` gains `eventsOfTypes(Set<CaseEventType>)`, which filters `case_events` on `json_extract(envelope, '$.type')`. | Device schema v1 stays as it is at pilot scale; a type column can come with v2 if the scan ever shows up in a profile. |
| P2b-17 | **Stale content, extra day-one metrics and the capture example image** (phase-1b deviations 1, 2 and 8): only the example image is in 2b, on the capture screen during an ask. The stale-content marker and the honesty metrics (abstention rate, out-of-scope rate, band distribution) go to 2c, whose backend can derive the metrics from these events. | Keeps 2b to its seven features. |
| P2b-18 | **2b's code starts after `feat/model-litert` merges.** | They overlap in bootstrap, the app's pubspec and the lock (amendment-05 §7), and the loop should be checked against the real model's labels. |
| P2b-19 | **A photo that is itself "not a rice leaf" never joins a case's combination.** When the newest photo is out of scope, the case is out of scope on that photo alone; otherwise only the photos of rice are combined. Added while writing Task 3. | Row 19 needs a retake to stay in the same case, so that a second out-of-scope result can happen. But combining a photo of a hand or the sky with a leaf would drag the leaf's answer out of scope. ADR-0004 gets a note (Task 12). |

## File Structure

```
contracts/
  events/v1/payloads/{evidence_added,inference_recorded,evidence_requested,evidence_skipped,
                      incidence_recorded,context_answered,dispute_raised,follow_up_scheduled,
                      outcome_recorded,case_closed}.schema.json  NEW                        # T1
  events/v1/payloads/case_opened.schema.json          + follows_case_id                     # T1
  fixtures/v1/events/valid/*.json                     13 new                                # T1
  content-pack/v1/evidence-policy.schema.json         + asks[], default_ask                 # T1
  content-pack/v1/describe-rules.schema.json          NEW                                   # T1
  README.md                                                                                 # T1
backend/tests/contracts/test_payload_schemas.py       a registry; coverage; malformed cases # T1
mobile/packages/fd_domain/lib/src/
  follow_up/calendar.dart  decision/incidence.dart              NEW                         # T2
  events/{case_payload,event_codec}.dart  cases/case_decider.dart                           # T2
  evidence/evidence.dart  decision/inference_result.dart  list_equality.dart                # T2
  decision/{evidence_policy,describe_scorer}.dart  follow_up/follow_up_policy.dart  NEW     # T3
  decision/decision_policy.dart (decideCase)  cases/case_rules.dart                         # T3
content/
  src/fasol_content/{validate,build}.py  tests/{test_validate,test_build}.py                # T4
  packs/fixture-rice/rules/evidence_policy.yaml  describe/rules.yaml NEW
                     strings/bn.yaml  audio.lock                                            # T4
mobile/packages/fd_application/lib/src/content/ports/catalogue.dart   images, describe copy # T4
mobile/packages/fd_content/lib/src/built_pack.dart  test/fixtures/baseline/ (rebuilt)       # T4
mobile/packages/fd_application/lib/src/cases/ports/case_event_store.dart  + eventsOfTypes   # T5
mobile/packages/fd_application/lib/src/testing/in_memory.dart                               # T5, T6
mobile/packages/fd_data/lib/src/db/drift_case_event_store.dart                              # T5
mobile/packages/fd_port_contracts/lib/src/case_event_store_contract.dart                    # T5
mobile/packages/fd_application/lib/src/
  diagnosis/use_cases/{diagnose_evidence,diagnose_photo}.dart                               # T6
  diagnosis/use_cases/{next_diagnosis_step,describe_case}.dart          NEW                 # T6
  cases/use_cases/{read_case,field_for}.dart  NEW;  cases/use_cases/present_result.dart     # T6 (T2)
  follow_up/ports/reminder_scheduler.dart  follow_up/use_cases/{due_follow_ups,rebuild_reminders}.dart  NEW  # T6
mobile/packages/fd_farmer_ui/lib/
  src/app/{ui_keys,router,providers}.dart                                                   # T7–T10
  src/app/fasol_app.dart  src/platform/{notification_permission,follow_up_taps}.dart  NEW   # T10
  features/capture/presentation/{captured_photo,capture_screen,quality_screen}.dart         # T7, T9
  features/diagnose/presentation/diagnose_screen.dart                                       # T7
  features/evidence/presentation/{provisional_screen,certainty_bar}.dart           NEW      # T7
  features/incidence/presentation/incidence_screen.dart                            NEW      # T7
  features/result/presentation/{result_notifier,result_screen,other_answers,diagnosis_view}.dart  # T7–T10
  features/dispute/presentation/dispute_screen.dart                                NEW      # T8
  features/start/presentation/start_screen.dart                                    NEW      # T9
  features/describe/presentation/describe_screen.dart                              NEW      # T9
  features/shell/presentation/app_shell.dart  features/home/presentation/home_screen.dart   # T9, T10
  features/follow_up/presentation/follow_up_screen.dart                            NEW      # T10
mobile/packages/fd_farmer_ui/test/
  support/harness.dart  app/ui_keys_test.dart NEW                                           # T7–T10
  features/{evidence_loop,incidence,unsure,out_of_scope,dispute,describe,follow_up}_test.dart  NEW  # T7–T10
  features/{result,restyle,floors,sync_badge,diagnose,capture,home,shell}_test.dart         # T2, T7–T10
  goldens/screens_golden_test.dart  goldens/*.png                                           # T12
mobile/apps/farmer_app/
  pubspec.yaml  android/app/build.gradle.kts  android/app/src/main/AndroidManifest.xml      # T11
  android/app/src/main/res/drawable/ic_stat_follow_up.xml                          NEW      # T11
  lib/bootstrap/local_notifications.dart  NEW;  lib/bootstrap/bootstrap.dart                # T11
  test/bootstrap/local_notifications_test.dart  NEW;  test/honest_copy_test.dart  NEW       # T11, T12
  test/p1b_vertical_slice_test.dart                                                         # T2, T7
mobile/packages/fd_data/test/p1b_exit_test.dart;  p2b_exit_test.dart  NEW                   # T2, T12
decisions/000{4,5,6}-*.md  docs/ux/reconciliation.md  plan.md §2.1
proposals/active/farmer-app-mvp/status.yaml  Project_Status.md                              # T12
```

## Task order and parallelism

```
T1 ─► T2 ─┬─► T3 ─┬───────────────► T4 ─┐
          │       │                     │
          └─► T5 ─┴─► T6 ───────────────┴─► T7 ─► T8 ─► T9 ─► T10 ─► T11 ─► T12
```

- **Solo order:** T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12.
- T3 needs T2's types. T4 needs T1's schemas and T3's `CaseRules`. T5 needs T2's payloads. T6 needs T3 and T5. T7 needs T6, and T4's strings (the app's pack test checks every `UiKeys` name). The UI tasks build on each other's harness and `UiKeys` (T7 → T8 → T9 → T10). T11 needs T10's interfaces; T12 needs all of them.

| Task | Deliverable | Reconciliation rows | Phone checkpoint |
|---|---|---|---|
| T1 | 10 payload schemas, `follows_case_id`, the pack's asks and describe-rules schemas, 13 fixtures | — | — |
| T2 | typed payloads, `CaseState` for 2b, the new decider commands; a treatment schedules its follow-up | — | — |
| T3 | `EvidencePolicy`, `DescribeScorer`, `FollowUpPolicy`, `decideCase`, `CaseRules` for 2b | 11, 14, 16, 24 | — |
| T4 | the fixture pack's asks, example photos, describe rules and 73 new strings; validate, build, parse | 11, 14 | — |
| T5 | `eventsOfTypes`: the port, the fake, drift, the shared contract | 24 | — |
| T6 | the use cases; `DiagnoseEvidence` combines every eligible photo | 11, 13–16, 24, 25 | — |
| T7 | the provisional answer, the ask with its example, the certainty bar, incidence | 13, 14, 15, 16 | yes |
| T8 | the full unsure and out-of-scope screens; the second out-of-scope; the dispute | 17, 18, 19 | — |
| T9 | the Diagnose choice and the describe path; the capture escape hatch and the denied camera | 7, 11 | yes |
| T10 | the follow-up question, the four outcomes, the Home card, the permission ask, notification taps | 5, 24, 25 | — |
| T11 | the notification adapter, the rebuild on every open; S6 debugged | 24 | yes |
| T12 | goldens, `p2b_exit_test.dart`, the honest-copy test, ADR notes, reconciliation rows, status | all above | — |

---

## Tasks

### Task 1: the Phase 2b contracts

Freezes ten payloads, adds `follows_case_id` to `case_opened`, and adds the pack's asks and describe rules. Every change is additive (contracts README): a new schema file, or a new optional field. No existing fixture changes.

**Files:**
- Create: `contracts/events/v1/payloads/{evidence_added,inference_recorded,evidence_requested,evidence_skipped,incidence_recorded,context_answered,dispute_raised,follow_up_scheduled,outcome_recorded,case_closed}.schema.json`
- Modify: `contracts/events/v1/payloads/case_opened.schema.json` (+ `follows_case_id`)
- Create: 13 files in `contracts/fixtures/v1/events/valid/` (Step 5)
- Modify: `contracts/content-pack/v1/evidence-policy.schema.json` (+ `asks`, `default_ask`)
- Create: `contracts/content-pack/v1/describe-rules.schema.json`
- Modify: `backend/tests/contracts/test_payload_schemas.py` (a registry, so `$ref` resolves; coverage and invalid cases)
- Modify: `contracts/README.md`

**Interfaces:**
- Produces: the payload shapes Tasks 2, 4 and 12 read. Wire names used everywhere: `model_scores {model_version, scores, observed_signs}`, `quality_weight`, `skipped`, `plants_checked`, `plants_affected`, `kind` (`part` | `symptom` | `question`), `id`, `answer`, `due_on` (`YYYY-MM-DD`), `outcome` (`resolved` | `improving` | `no_change` | `worse`), `follows_case_id`; pack: `asks[] {between, evidence_type, prompt_key, example_key}`, `default_ask`, `describe {floor, fairly_sure_at, parts, symptoms, questions}`.

- [ ] **Step 1: Write the failing backend contract tests**

Replace `backend/tests/contracts/test_payload_schemas.py` with:

```python
import json
from pathlib import Path

import pytest
from jsonschema import Draft202012Validator
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT202012

CONTRACTS = Path(__file__).resolve().parents[3] / "contracts"
PAYLOADS = CONTRACTS / "events/v1/payloads"
EVENTS = sorted((CONTRACTS / "fixtures/v1/events/valid").glob("*.json"))

# Every contract schema by its $id, so inference_recorded's $ref to the inference
# contract resolves (phase-2b Task 1).
REGISTRY = Registry().with_resources(
    (doc["$id"], Resource(contents=doc, specification=DRAFT202012))
    for doc in (json.loads(p.read_text()) for p in sorted(CONTRACTS.glob("**/*.schema.json")))
)


def validator(event_type: str) -> Draft202012Validator:
    schema = json.loads((PAYLOADS / f"{event_type}.schema.json").read_text())
    return Draft202012Validator(schema, registry=REGISTRY)


@pytest.mark.parametrize("path", sorted(PAYLOADS.glob("*.schema.json")), ids=lambda p: p.name)
def test_payload_schemas_are_well_formed(path):
    Draft202012Validator.check_schema(json.loads(path.read_text()))


@pytest.mark.parametrize("path", EVENTS, ids=lambda p: p.name)
def test_valid_event_payloads_pass_their_frozen_payload_schema(path):
    event = json.loads(path.read_text())
    if not (PAYLOADS / f"{event['type']}.schema.json").exists():
        pytest.skip(f"{event['type']} payload not frozen yet")
    errors = list(validator(event["type"]).iter_errors(event["payload"]))
    assert not errors, errors[0].message


@pytest.mark.parametrize("path", EVENTS, ids=lambda p: p.name)
def test_consent_events_use_the_profile_as_their_stream(path):
    event = json.loads(path.read_text())
    if event["type"].startswith("consent_"):
        assert event["case_id"] == event["profile_id"]


def test_every_frozen_payload_has_a_valid_fixture():
    frozen = {p.name.removesuffix(".schema.json") for p in PAYLOADS.glob("*.schema.json")}
    covered = {json.loads(p.read_text())["type"] for p in EVENTS}
    assert frozen <= covered, sorted(frozen - covered)


@pytest.mark.parametrize(
    ("event_type", "payload"),
    [
        ("incidence_recorded", {"skipped": False}),
        ("incidence_recorded", {"skipped": True, "plants_checked": 4}),
        ("incidence_recorded", {"skipped": False, "plants_checked": 5, "plants_affected": 1}),
        ("context_answered", {"kind": "question", "id": "spread_fast"}),
        ("context_answered", {"kind": "symptom", "id": "brown_spots", "answer": True}),
        ("outcome_recorded", {"outcome": "better", "treatment_id": "blb_standard"}),
        ("follow_up_scheduled", {"treatment_id": "blb_standard", "due_on": "8 Oct 2026"}),
        ("evidence_added", {"evidence_type": "leaf_closeup", "quality_weight": 0}),
        ("evidence_added", {"evidence_type": "leaf_closeup", "model_scores": {"scores": {}}}),
        ("inference_recorded", {"contract_version": "1.0.0"}),
        ("case_closed", {"reason": "done"}),
    ],
)
def test_malformed_phase_2b_payloads_are_refused(event_type, payload):
    assert list(validator(event_type).iter_errors(payload))
```

- [ ] **Step 2: Run them to verify they fail**

Run: `cd backend && uv run pytest tests/contracts/test_payload_schemas.py -q`
Expected: FAIL. `test_malformed_phase_2b_payloads_are_refused` errors with `FileNotFoundError` for `incidence_recorded.schema.json`, and the rest still pass.

- [ ] **Step 3: Write the ten payload schemas**

`contracts/events/v1/payloads/evidence_added.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:evidence_added",
  "title": "evidence_added payload, v1",
  "description": "A photo joined the case. model_scores holds the model's raw, uncalibrated scores for a model-eligible photo, so a later decision never needs the photo again (phase-2b decision P2b-2). Absent on Phase 0 and 1 events and on photos the pack doesn't mark model-eligible.",
  "type": "object",
  "additionalProperties": false,
  "required": ["evidence_type"],
  "properties": {
    "evidence_type": {
      "enum": [
        "leaf_closeup", "lesion_margin", "whole_plant", "leaf_underside",
        "stem_base", "field_wide", "incidence_plant"
      ]
    },
    "model_scores": {
      "type": "object",
      "additionalProperties": false,
      "required": ["model_version", "scores", "observed_signs"],
      "properties": {
        "model_version": { "type": "string", "minLength": 1 },
        "scores": {
          "type": "object",
          "minProperties": 1,
          "propertyNames": { "pattern": "^[a-z_]+$" },
          "additionalProperties": { "type": "number", "minimum": 0, "maximum": 1 }
        },
        "observed_signs": { "type": "array", "items": { "type": "string", "minLength": 1 } }
      }
    },
    "quality_weight": {
      "type": "number", "exclusiveMinimum": 0, "maximum": 1,
      "description": "Present only below 1: a photo kept after a failed quality check counts for less (DiagnosePhoto.usedAnywayWeight)."
    }
  }
}
```

`contracts/events/v1/payloads/inference_recorded.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:inference_recorded",
  "title": "inference_recorded payload, v1",
  "description": "The decision after a piece of evidence, or after the describe path's answers: the frozen inference contract, unchanged. Phase 2c's escalation module reads it (amendment-01 §3.6: the second out-of-scope result in a case routes to a human).",
  "$ref": "urn:fasol-doctor:contracts:inference:v1:inference-result"
}
```

`contracts/events/v1/payloads/evidence_requested.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:evidence_requested",
  "title": "evidence_requested payload, v1",
  "description": "The engine asked the farmer for one more photo of this kind (PRD §10.5). At most 3 per farmer case; the decider enforces it.",
  "type": "object",
  "additionalProperties": false,
  "required": ["evidence_type"],
  "properties": {
    "evidence_type": {
      "enum": [
        "leaf_closeup", "lesion_margin", "whole_plant", "leaf_underside",
        "stem_base", "field_wide", "incidence_plant"
      ]
    }
  }
}
```

`contracts/events/v1/payloads/evidence_skipped.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:evidence_skipped",
  "title": "evidence_skipped payload, v1",
  "description": "The farmer stopped the evidence loop at this ask (\"থাক\"). The best current answer follows, labelled provisional (flows §5.5).",
  "type": "object",
  "additionalProperties": false,
  "required": ["evidence_type"],
  "properties": {
    "evidence_type": {
      "enum": [
        "leaf_closeup", "lesion_margin", "whole_plant", "leaf_underside",
        "stem_base", "field_wide", "incidence_plant"
      ]
    }
  }
}
```

`contracts/events/v1/payloads/incidence_recorded.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:incidence_recorded",
  "title": "incidence_recorded payload, v1",
  "description": "How many of the plants the farmer looked at have the same marks (PRD §10.5), or that they skipped it, which sets the urgency to monitor. plants_affected <= plants_checked is the decider's rule.",
  "type": "object",
  "additionalProperties": false,
  "required": ["skipped"],
  "properties": {
    "skipped": { "type": "boolean" },
    "plants_checked": { "type": "integer", "minimum": 3, "maximum": 4 },
    "plants_affected": { "type": "integer", "minimum": 0, "maximum": 4 }
  },
  "if": { "properties": { "skipped": { "const": false } } },
  "then": { "required": ["plants_checked", "plants_affected"] },
  "else": { "not": { "anyOf": [{ "required": ["plants_checked"] }, { "required": ["plants_affected"] }] } }
}
```

`contracts/events/v1/payloads/context_answered.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:context_answered",
  "title": "context_answered payload, v1",
  "description": "One answer on the describe path (PRD §10.2): the plant part, the symptom picture (id \"none\" when none matched), or a yes/no question. Ids come from the case's pack (describe/rules.yaml).",
  "type": "object",
  "additionalProperties": false,
  "required": ["kind", "id"],
  "properties": {
    "kind": { "enum": ["part", "symptom", "question"] },
    "id": { "type": "string", "pattern": "^[a-z_]+$" },
    "answer": { "type": "boolean" }
  },
  "if": { "properties": { "kind": { "const": "question" } } },
  "then": { "required": ["answer"] },
  "else": { "not": { "required": ["answer"] } }
}
```

`contracts/events/v1/payloads/dispute_raised.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:dispute_raised",
  "title": "dispute_raised payload, v1",
  "description": "The farmer said \"এটা ঠিক না\" about the named diagnosis they were shown (plan §2.1). Phase 2c puts it in the review queue.",
  "type": "object",
  "additionalProperties": false,
  "required": ["problem_id", "band"],
  "properties": {
    "problem_id": { "type": "string", "pattern": "^[a-z_]+$" },
    "band": { "enum": ["very_sure", "fairly_sure", "unsure"] }
  }
}
```

`contracts/events/v1/payloads/follow_up_scheduled.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:follow_up_scheduled",
  "title": "follow_up_scheduled payload, v1",
  "description": "When to ask how the treated crop is doing: the Asia/Dhaka date the treatment was presented, plus its follow_up_days (phase-2b decision P2b-11). Reminders are rebuilt from these events (plan §3.2).",
  "type": "object",
  "additionalProperties": false,
  "required": ["treatment_id", "due_on"],
  "properties": {
    "treatment_id": { "type": "string", "pattern": "^[a-z0-9_]+$" },
    "due_on": { "type": "string", "format": "date", "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}$" }
  }
}
```

`contracts/events/v1/payloads/outcome_recorded.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:outcome_recorded",
  "title": "outcome_recorded payload, v1",
  "description": "The follow-up's answer (PRD §10.10). Phase 2c escalates \"worse\" immediately, at top priority (amendment-01 §3.6).",
  "type": "object",
  "additionalProperties": false,
  "required": ["outcome", "treatment_id"],
  "properties": {
    "outcome": { "enum": ["resolved", "improving", "no_change", "worse"] },
    "treatment_id": { "type": "string", "pattern": "^[a-z0-9_]+$" }
  }
}
```

`contracts/events/v1/payloads/case_closed.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:case_closed",
  "title": "case_closed payload, v1",
  "description": "Nothing more is appended to this case (plan §3.2). An empty payload.",
  "type": "object",
  "additionalProperties": false,
  "properties": {}
}
```

- [ ] **Step 4: Add `follows_case_id` to `case_opened`**

In `contracts/events/v1/payloads/case_opened.schema.json`, add to `properties`, after `field_id`:

```json
    "follows_case_id": {
      "type": "string", "format": "uuid",
      "description": "The earlier case whose follow-up answered \"no change\" (phase-2b decision P2b-12). Absent otherwise."
    }
```

- [ ] **Step 5: Write the 13 fixtures**

Run this from the repo root. It writes each fixture and checks its hash against the value this plan records; any mismatch stops it.

```bash
python3 - <<'EOF'
import hashlib, json
from pathlib import Path

def canonical(p):
    return json.dumps(p, sort_keys=True, separators=(",", ":"), ensure_ascii=False)

SCORES = {"bacterial_leaf_blight": 0.6, "brown_spot": 0.3, "tungro": 0.05, "healthy": 0.03, "not_rice_leaf": 0.02}
C3, C4, C5 = ("01920000-0000-7000-8000-0000000000c3", "01920000-0000-7000-8000-0000000000c4",
              "01920000-0000-7000-8000-0000000000c5")
FIXTURES = [
    ("evidence_added_scored", "evidence_added", C3,
     {"evidence_type": "lesion_margin", "model_scores": {"model_version": "placeholder-0.1.0", "scores": SCORES, "observed_signs": []}, "quality_weight": 0.5},
     "d1c63c1dacc24cb50267ea5557ee1e2077b40b1839d0c70a61a85d201a869a12"),
    ("inference_recorded", "inference_recorded", C3,
     {"contract_version": "1.0.0", "model_version": "placeholder-0.1.0", "content_version": "fixture-rice@0.1.0",
      "candidates": [{"problem_id": k, "score": v} for k, v in SCORES.items()],
      "band": "unsure", "abstain": False, "abstain_reason": None, "observed_signs": [], "evidence_count": 1},
     "86c0c70672c2cac61300751d99ea9d37afd127d1660105b582ce5dc50ceb266b"),
    ("evidence_requested", "evidence_requested", C3, {"evidence_type": "lesion_margin"},
     "8cfc5496393290820296c0830a1b3830035b8355fe06420dec24bb8e091f42c0"),
    ("evidence_skipped", "evidence_skipped", C3, {"evidence_type": "lesion_margin"},
     "8cfc5496393290820296c0830a1b3830035b8355fe06420dec24bb8e091f42c0"),
    ("incidence_recorded", "incidence_recorded", C3, {"skipped": False, "plants_checked": 4, "plants_affected": 3},
     "8b549e3bbb58807302b488d4905adfe887c38e6331b010b5293897c0b4104560"),
    ("incidence_recorded_skipped", "incidence_recorded", C3, {"skipped": True},
     "1527fe2f6ebd56a8b429ca17d721758490c37aac8af902dcfc06b3d942f725df"),
    ("context_answered", "context_answered", C4, {"kind": "symptom", "id": "leaf_margin_streaks"},
     "23edbf2eb0959259f94fb4da04a2388cdf9043e8432ffaf4488c5b22e38d59dc"),
    ("context_answered_question", "context_answered", C4, {"kind": "question", "id": "spread_fast", "answer": True},
     "30d08f6ae65773b9d5321b171e19dc502105e33add3c59b57bb2c5d10c7bd8f5"),
    ("dispute_raised", "dispute_raised", C3, {"problem_id": "bacterial_leaf_blight", "band": "fairly_sure"},
     "f18b71b6261082f0b252864f1fa32648d84212d7ff344ca9d585c97b1eb49a8a"),
    ("follow_up_scheduled", "follow_up_scheduled", C3, {"treatment_id": "blb_standard", "due_on": "2026-10-08"},
     "c60e95b0d63c69b4d83d8bad0c446005a1e8dd3e492900b8d81ad2eaf65f225a"),
    ("outcome_recorded", "outcome_recorded", C3, {"outcome": "worse", "treatment_id": "blb_standard"},
     "f32f71d38b4d86fe32318427a7a600af115cbe8af2ad80a2ec91fc9631c4b389"),
    ("case_closed", "case_closed", C3, {},
     "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a"),
    ("case_opened_follow_up", "case_opened", C5,
     {"crop_id": "rice", "union_id": "fixture-union-1", "field_id": "01920000-0000-7000-8000-0000000000e1",
      "follows_case_id": "01920000-0000-7000-8000-0000000000c2"},
     "dc6842ed4b178b28c3163e06d682f8651b95843bcafc36684aebd33db91b0d28"),
]
out = Path("contracts/fixtures/v1/events/valid")
for seq, (name, event_type, case_id, payload, expected) in enumerate(FIXTURES, start=31):
    digest = hashlib.sha256(canonical(payload).encode()).hexdigest()
    assert digest == expected, f"{name}: {digest}"
    event = {
        "event_id": f"01920000-0000-7000-8000-{seq:012d}",
        "case_id": case_id,
        "profile_id": "01920000-0000-7000-8000-0000000000f1",
        "organization_id": "01920000-0000-7000-8000-0000000000a1",
        "device_id": "01920000-0000-7000-8000-0000000000d1",
        "device_seq": seq,
        "type": event_type,
        "schema_version": 1,
        "device_time": f"2026-10-05T08:00:{seq:02d}.000Z",
        "content_version": "fixture-rice@0.1.0",
        "model_version": "placeholder-0.1.0",
        "payload": payload,
        "payload_sha256": digest,
    }
    (out / f"{name}.json").write_text(json.dumps(event, indent=2, ensure_ascii=False) + "\n")
print(f"wrote {len(FIXTURES)} fixtures")
EOF
```

Expected: `wrote 13 fixtures`. The numbers are chosen so Dart's `jsonEncode` and Python's `json.dumps` print them identically (no exponent forms), so both suites' hash checks pass on the same file.

- [ ] **Step 6: Add the pack's asks, and the describe-rules schema**

Replace `contracts/content-pack/v1/evidence-policy.schema.json` with:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content-pack:v1:evidence-policy",
  "title": "Evidence policy (rules/evidence_policy.yaml), v1",
  "description": "What the model may score, the farmer's cap, and which extra photo to ask for: the shot that best separates the top two candidates, with an example picture (plan §3.2 step 4; phase-2b decision P2b-4). asks and default_ask are optional; without them the engine never asks.",
  "type": "object",
  "additionalProperties": false,
  "required": ["model_eligible", "max_extra_asks"],
  "properties": {
    "model_eligible": {
      "type": "array", "minItems": 1, "uniqueItems": true,
      "items": { "$ref": "#/$defs/evidence_type" }
    },
    "max_extra_asks": { "type": "integer", "minimum": 0, "maximum": 3 },
    "asks": {
      "type": "array",
      "items": { "allOf": [{ "$ref": "#/$defs/ask" }, { "required": ["between"] }] }
    },
    "default_ask": { "allOf": [{ "$ref": "#/$defs/ask" }, { "not": { "required": ["between"] } }] }
  },
  "$defs": {
    "evidence_type": {
      "enum": [
        "leaf_closeup", "lesion_margin", "whole_plant", "leaf_underside",
        "stem_base", "field_wide", "incidence_plant"
      ]
    },
    "key": { "type": "string", "pattern": "^[a-z0-9_]+(\\.[a-z0-9_]+)+$" },
    "ask": {
      "type": "object",
      "additionalProperties": false,
      "required": ["evidence_type", "prompt_key", "example_key"],
      "properties": {
        "between": {
          "type": "array", "minItems": 2, "maxItems": 2, "uniqueItems": true,
          "items": { "type": "string", "pattern": "^[a-z_]+$" }
        },
        "evidence_type": { "$ref": "#/$defs/evidence_type" },
        "prompt_key": { "$ref": "#/$defs/key" },
        "example_key": { "$ref": "#/$defs/key" }
      }
    }
  }
}
```

Create `contracts/content-pack/v1/describe-rules.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content-pack:v1:describe-rules",
  "title": "Describe-path rules (describe/rules.yaml), v1",
  "description": "Plant part → symptom picture → 3 to 5 yes/no questions → candidate scores. The rule scorer's band is capped at fairly_sure (plan §2.1 row 12; phase-2b decision P2b-9). The validator checks the cross-references.",
  "type": "object",
  "additionalProperties": false,
  "required": ["floor", "fairly_sure_at", "parts", "symptoms", "questions"],
  "properties": {
    "floor": { "type": "number", "exclusiveMinimum": 0, "exclusiveMaximum": 1 },
    "fairly_sure_at": { "type": "number", "exclusiveMinimum": 0, "exclusiveMaximum": 1 },
    "parts": {
      "type": "array", "minItems": 1,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["id", "name_key", "icon"],
        "properties": {
          "id": { "$ref": "#/$defs/id" },
          "name_key": { "$ref": "#/$defs/key" },
          "icon": { "enum": ["leaf", "stem", "panicle", "whole_plant"] }
        }
      }
    },
    "symptoms": {
      "type": "array", "minItems": 1,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["id", "part", "name_key", "image_key", "scores"],
        "properties": {
          "id": { "$ref": "#/$defs/id" },
          "part": { "$ref": "#/$defs/id" },
          "name_key": { "$ref": "#/$defs/key" },
          "image_key": { "$ref": "#/$defs/key" },
          "scores": {
            "type": "object", "minProperties": 1,
            "propertyNames": { "$ref": "#/$defs/id" },
            "additionalProperties": { "type": "number", "minimum": 0, "maximum": 1 }
          }
        }
      }
    },
    "questions": {
      "type": "array", "minItems": 3, "maxItems": 5,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["id", "key"],
        "properties": {
          "id": { "$ref": "#/$defs/id" },
          "key": { "$ref": "#/$defs/key" },
          "yes": { "$ref": "#/$defs/factors" },
          "no": { "$ref": "#/$defs/factors" }
        }
      }
    }
  },
  "$defs": {
    "id": { "type": "string", "pattern": "^[a-z_]+$" },
    "key": { "type": "string", "pattern": "^[a-z0-9_]+(\\.[a-z0-9_]+)+$" },
    "factors": {
      "type": "object",
      "propertyNames": { "pattern": "^[a-z_]+$" },
      "additionalProperties": { "type": "number", "exclusiveMinimum": 0, "maximum": 5 }
    }
  }
}
```

- [ ] **Step 7: Record the freeze in the contracts README**

Append to `contracts/README.md`:

```markdown
- Phase 2b froze `evidence_added` (with optional raw `model_scores` and `quality_weight`),
  `inference_recorded` (the inference contract by `$ref`), `evidence_requested`,
  `evidence_skipped`, `incidence_recorded`, `context_answered`, `dispute_raised`,
  `follow_up_scheduled`, `outcome_recorded` and `case_closed`, and added `case_opened.follows_case_id`.
  Optional fields are left out of the JSON when unset, so older events keep their hashes.
  The content pack gained `rules/evidence_policy.yaml` asks and `describe/rules.yaml`.
```

- [ ] **Step 8: Run the contract tests to verify they pass**

Run: `cd backend && uv run pytest tests/contracts -q`
Expected: PASS, including `test_every_frozen_payload_has_a_valid_fixture`, the 11 malformed cases, and `test_valid_event_fixtures_carry_their_canonical_payload_hash` for the 13 new fixtures.

Run: `cd content && uv run pytest -q`
Expected: PASS. The fixture pack has no `asks` yet, and they're optional.

- [ ] **Step 9: Commit**

```bash
git add contracts backend/tests/contracts/test_payload_schemas.py
git commit -m "feat(contracts): freeze the Phase 2b payloads; asks and describe rules in the content pack"
```

### Task 2: typed payloads, and the decider's Phase 2b rules

Every payload Task 1 froze gets a typed class, the codec decodes each one, and the case decider learns the new commands. `PresentDiagnosis` now also schedules the follow-up, so every test that lists a presented case's events gains `follow_up_scheduled` in this task.

**Files:**
- Create: `mobile/packages/fd_domain/lib/src/follow_up/calendar.dart`
- Create: `mobile/packages/fd_domain/lib/src/decision/incidence.dart`
- Modify: `mobile/packages/fd_domain/lib/src/list_equality.dart` (+ `mapEquals`)
- Modify: `mobile/packages/fd_domain/lib/src/evidence/evidence.dart` (`ModelScores` equality, `fromPayload`, `toJson`)
- Modify: `mobile/packages/fd_domain/lib/src/decision/inference_result.dart` (`fromJson`, equality, `AbstainReason.fromWire`)
- Modify: `mobile/packages/fd_domain/lib/src/events/case_payload.dart`
- Modify: `mobile/packages/fd_domain/lib/src/events/event_codec.dart`
- Modify: `mobile/packages/fd_domain/lib/src/cases/case_decider.dart`
- Modify: `mobile/packages/fd_domain/lib/fd_domain.dart`
- Modify: `mobile/packages/fd_application/lib/src/cases/use_cases/present_result.dart` (passes `presentedAt`)
- Test: `mobile/packages/fd_domain/test/{follow_up/calendar_test,decision/incidence_test}.dart` (new); `test/events/{case_payload_test,event_codec_test}.dart`; `test/cases/{case_decider_test,treatment_rules_test}.dart`
- Test (event lists gain `followUpScheduled`): `mobile/packages/fd_application/test/cases/present_result_test.dart`, `mobile/packages/fd_farmer_ui/test/features/{diagnose_test,result_test}.dart`, `mobile/apps/farmer_app/test/p1b_vertical_slice_test.dart`, `mobile/packages/fd_data/test/p1b_exit_test.dart`

**Interfaces:**
- Consumes (Task 1): the wire names.
- Produces:
  - `dhakaOffset`, `DateTime dhakaDate(DateTime instant)`, `String dateWire(DateTime date)`, `DateTime dateFromWire(String wire)`;
  - `enum Urgency { spreading, somePlants, notSpreading, monitor }`; `Incidence({required int checked, required int affected})`, `const Incidence.skipped()`, `.checked`, `.affected`, `.skipped`, `.urgency`, `Incidence.minPlants` (3), `.maxPlants` (4);
  - `ModelScores.fromPayload(Map)`, `ModelScores.toJson()`; `InferenceResult.fromJson(Map)`;
  - payloads: `EvidenceAdded({evidenceType, ModelScores? modelScores, double qualityWeight = 1.0})` with `ScoredEvidence? get scored`; `InferenceRecorded(InferenceResult result)`; `EvidenceSkipped({evidenceType})`; `IncidenceRecorded(Incidence incidence)`; `enum ContextKind { part, symptom, question }`, `ContextAnswered.part(id)`, `.symptom(id)`, `.question(id, answer:)`, `ContextAnswered.noSymptom` (`'none'`); `DisputeRaised({problemId, band})`; `FollowUpScheduled({treatmentId, DateTime dueOn})`; `enum Outcome { resolved, improving, noChange, worse }`; `OutcomeRecorded({outcome, treatmentId})`; `CaseOpened(... CaseId? followsCaseId)`;
  - `CaseState` gains `scored`, `latestResult`, `outOfScopeCount`, `outstandingAsk`, `stopped`, `incidence`, `presented`, `disputed`, `followUp`, `outcome`, `answers`, `followsCaseId`;
  - commands: `OpenCase(... followsCaseId)`, `AddEvidence({evidenceType, modelScores, qualityWeight})`, `SkipEvidence()`, `RecordInference(InferenceResult)`, `RecordIncidence(Incidence)`, `AnswerContext(ContextAnswered)`, `RaiseDispute()`, `PresentDiagnosis({problemId, band, required DateTime presentedAt})`, `RecordOutcome(Outcome)`;
  - `CaseRejection` gains `noOutstandingAsk`, `incidenceAlreadyRecorded`, `nothingToDispute`, `alreadyDisputed`, `noFollowUp`, `outcomeAlreadyRecorded`.

- [ ] **Step 1: Write the failing calendar and incidence tests**

`mobile/packages/fd_domain/test/follow_up/calendar_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('the Dhaka date turns over at 18:00 UTC', () {
    expect(dhakaDate(DateTime.utc(2026, 10, 7, 17, 59)), DateTime.utc(2026, 10, 7));
    expect(dhakaDate(DateTime.utc(2026, 10, 7, 18)), DateTime.utc(2026, 10, 8));
  });

  test('a local time is converted before taking the date', () {
    final instant = DateTime.utc(2026, 10, 7, 20);
    expect(dhakaDate(instant.toLocal()), DateTime.utc(2026, 10, 8));
  });

  test('dates travel as YYYY-MM-DD', () {
    expect(dateWire(DateTime.utc(2026, 1, 5)), '2026-01-05');
    expect(dateFromWire('2026-10-08'), DateTime.utc(2026, 10, 8));
    expect(() => dateFromWire('8 Oct 2026'), throwsFormatException);
  });
}
```

`mobile/packages/fd_domain/test/decision/incidence_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('the urgency follows the share of plants affected', () {
    final table = {
      (3, 0): Urgency.notSpreading,
      (3, 1): Urgency.somePlants,
      (3, 2): Urgency.spreading,
      (4, 1): Urgency.somePlants,
      (4, 2): Urgency.spreading,
      (4, 4): Urgency.spreading,
    };
    for (final MapEntry(key: (checked, affected), value: urgency) in table.entries) {
      expect(
        Incidence(checked: checked, affected: affected).urgency,
        urgency,
        reason: '$affected of $checked',
      );
    }
  });

  test('skipping never blocks: the urgency is "monitor"', () {
    const skipped = Incidence.skipped();
    expect(skipped.skipped, isTrue);
    expect(skipped.urgency, Urgency.monitor);
  });

  test('3 or 4 plants, and never more affected than checked', () {
    expect(() => Incidence(checked: 2, affected: 1), throwsArgumentError);
    expect(() => Incidence(checked: 5, affected: 1), throwsArgumentError);
    expect(() => Incidence(checked: 3, affected: 4), throwsArgumentError);
  });
}
```

- [ ] **Step 2: Write the failing payload and codec tests**

Append to `mobile/packages/fd_domain/test/events/case_payload_test.dart`'s `main()`:

```dart
  final scores = ModelScores(
    modelVersion: 'placeholder-0.1.0',
    scores: {'bacterial_leaf_blight': 0.6, 'brown_spot': 0.4},
  );

  test('evidence_added leaves out scores and a full weight, so old hashes hold', () {
    const plain = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);
    expect(plain.toJson(), {'evidence_type': 'leaf_closeup'});
    expect(plain.scored, isNull);

    final scored = EvidenceAdded(
      evidenceType: EvidenceType.lesionMargin,
      modelScores: scores,
      qualityWeight: 0.5,
    );
    expect(codec.decode(event(CaseEventType.evidenceAdded, scored.toJson())), scored);
    expect(scored.scored!.qualityWeight, 0.5);
    expect(scored.scored!.scores, scores);
  });

  test('a quality weight outside (0, 1] is a format error', () {
    expect(
      () => codec.decode(
        event(CaseEventType.evidenceAdded, {'evidence_type': 'leaf_closeup', 'quality_weight': 0}),
      ),
      throwsFormatException,
    );
  });

  test('each Phase 2b payload survives a round trip', () {
    final payloads = <CasePayload>[
      const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin),
      IncidenceRecorded(Incidence(checked: 4, affected: 3)),
      const IncidenceRecorded(Incidence.skipped()),
      const ContextAnswered.part('leaf'),
      const ContextAnswered.symptom(ContextAnswered.noSymptom),
      const ContextAnswered.question('spread_fast', answer: false),
      const DisputeRaised(problemId: 'brown_spot', band: ConfidenceBand.unsure),
      FollowUpScheduled(treatmentId: 'blb_standard', dueOn: DateTime.utc(2026, 10, 8)),
      const OutcomeRecorded(outcome: Outcome.noChange, treatmentId: 'blb_standard'),
      const CaseOpened(
        cropId: 'rice',
        unionId: 'u1',
        followsCaseId: CaseId('01920000-0000-7000-8000-0000000000c2'),
      ),
    ];
    for (final payload in payloads) {
      expect(codec.decode(event(payload.type, payload.toJson())), payload, reason: '$payload');
    }
  });

  test('a malformed incidence or context answer is a format error', () {
    for (final (type, payload) in [
      (CaseEventType.incidenceRecorded, {'skipped': false, 'plants_checked': 3, 'plants_affected': 4}),
      (CaseEventType.incidenceRecorded, {'skipped': 'no'}),
      (CaseEventType.contextAnswered, {'kind': 'question', 'id': 'spread_fast'}),
      (CaseEventType.contextAnswered, {'kind': 'part', 'id': 'leaf', 'answer': true}),
      (CaseEventType.outcomeRecorded, {'outcome': 'better', 'treatment_id': 'blb_standard'}),
    ]) {
      expect(() => codec.decode(event(type, payload)), throwsFormatException, reason: '$payload');
    }
  });
```

Append to `mobile/packages/fd_domain/test/events/event_codec_test.dart`'s `main()`:

```dart
  test('Phase 2b fixtures decode to typed payloads and keep their hashes', () {
    const scores = {
      'bacterial_leaf_blight': 0.6,
      'brown_spot': 0.3,
      'tungro': 0.05,
      'healthy': 0.03,
      'not_rice_leaf': 0.02,
    };
    final expected = <String, CasePayload>{
      'evidence_added.json': const EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
      'evidence_added_scored.json': EvidenceAdded(
        evidenceType: EvidenceType.lesionMargin,
        modelScores: ModelScores(modelVersion: 'placeholder-0.1.0', scores: scores),
        qualityWeight: 0.5,
      ),
      'inference_recorded.json': InferenceRecorded(
        InferenceResult(
          modelVersion: 'placeholder-0.1.0',
          contentVersion: 'fixture-rice@0.1.0',
          candidates: [for (final e in scores.entries) Candidate(e.key, e.value)],
          band: ConfidenceBand.unsure,
          abstainReason: null,
          observedSigns: const [],
          evidenceCount: 1,
        ),
      ),
      'evidence_requested.json': const EvidenceRequested(evidenceType: EvidenceType.lesionMargin),
      'evidence_skipped.json': const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin),
      'incidence_recorded.json': IncidenceRecorded(Incidence(checked: 4, affected: 3)),
      'incidence_recorded_skipped.json': const IncidenceRecorded(Incidence.skipped()),
      'context_answered.json': const ContextAnswered.symptom('leaf_margin_streaks'),
      'context_answered_question.json': const ContextAnswered.question('spread_fast', answer: true),
      'dispute_raised.json': const DisputeRaised(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.fairlySure,
      ),
      'follow_up_scheduled.json': FollowUpScheduled(
        treatmentId: 'blb_standard',
        dueOn: DateTime.utc(2026, 10, 8),
      ),
      'outcome_recorded.json': const OutcomeRecorded(outcome: Outcome.worse, treatmentId: 'blb_standard'),
      'case_closed.json': const CaseClosed(),
      'case_opened_follow_up.json': const CaseOpened(
        cropId: 'rice',
        unionId: 'fixture-union-1',
        fieldId: FieldId('01920000-0000-7000-8000-0000000000e1'),
        followsCaseId: CaseId('01920000-0000-7000-8000-0000000000c2'),
      ),
    };
    for (final MapEntry(key: name, value: payload) in expected.entries) {
      final event = fixtureEvent(name);
      final decoded = codec.decode(event);
      expect(decoded, payload, reason: name);
      expect(canonicalSha256(decoded.toJson()), event.payloadSha256, reason: name);
    }
  });
```

- [ ] **Step 3: Write the failing decider tests**

Append to `mobile/packages/fd_domain/test/cases/case_decider_test.dart` (above `void main()`):

```dart
final someScores = ModelScores(
  modelVersion: 'placeholder-0.1.0',
  scores: {'bacterial_leaf_blight': 0.6, 'brown_spot': 0.4},
);
const marginPhoto = EvidenceAdded(evidenceType: EvidenceType.lesionMargin);
final presentedAt = DateTime.utc(2026, 9, 28, 8);

InferenceResult inference({AbstainReason? abstain}) => InferenceResult(
  modelVersion: 'placeholder-0.1.0',
  contentVersion: 'fixture-rice@0.1.0',
  candidates: const [Candidate('bacterial_leaf_blight', 0.6)],
  band: abstain == null ? ConfidenceBand.unsure : ConfidenceBand.dontKnow,
  abstainReason: abstain,
  observedSigns: const [],
  evidenceCount: 1,
);

const namedShown = DiagnosisPresented(
  problemId: 'bacterial_leaf_blight',
  band: ConfidenceBand.fairlySure,
);
final followUp = FollowUpScheduled(
  treatmentId: 'blb_standard',
  dueOn: DateTime.utc(2026, 10, 1),
);
```

and append these groups inside `main()`:

```dart
  group('the evidence loop', () {
    test('asking again for the photo already asked for records nothing (F1)', () {
      expect(when([opened, askMargin], requestMargin), accepts([]));
      expect(
        CaseDecider.replay([opened, askMargin]).extraAsks,
        1,
        reason: 'the repeated ask spends none of the three',
      );
    });

    test('skipping answers the outstanding ask and stops the loop', () {
      expect(
        when([opened, askMargin], const SkipEvidence()),
        accepts([const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin)]),
      );
      final state = CaseDecider.replay([
        opened,
        askMargin,
        const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin),
      ]);
      expect(state.stopped, isTrue);
      expect(state.outstandingAsk, isNull);
    });

    test('there is nothing to skip once the photo arrives, or before any ask', () {
      expect(when([opened], const SkipEvidence()), rejects(CaseRejection.noOutstandingAsk));
      expect(
        when([opened, askMargin, marginPhoto], const SkipEvidence()),
        rejects(CaseRejection.noOutstandingAsk),
      );
    });

    test('asking again after stopping resumes the loop', () {
      final state = CaseDecider.replay([
        opened,
        askMargin,
        const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin),
        askMargin,
      ]);
      expect(state.stopped, isFalse);
    });

    test('scored photos and the latest decision build up in the state', () {
      final state = CaseDecider.replay([
        opened,
        EvidenceAdded(evidenceType: EvidenceType.leafCloseup, modelScores: someScores),
        leaf,
        EvidenceAdded(
          evidenceType: EvidenceType.lesionMargin,
          modelScores: someScores,
          qualityWeight: 0.5,
        ),
        InferenceRecorded(inference()),
      ]);
      expect([for (final s in state.scored) s.qualityWeight], [1.0, 0.5]);
      expect(state.evidenceCount, 3);
      expect(state.latestResult, inference());
    });

    test('out-of-scope results are counted (row 19)', () {
      final oos = InferenceRecorded(inference(abstain: AbstainReason.outOfScope));
      expect(CaseDecider.replay([opened, oos, oos]).outOfScopeCount, 2);
      expect(
        CaseDecider.replay([opened, oos, InferenceRecorded(inference())]).outOfScopeCount,
        1,
      );
    });

    test('an inference is recorded on an open case', () {
      expect(
        when([opened], RecordInference(inference())),
        accepts([InferenceRecorded(inference())]),
      );
    });
  });

  group('incidence', () {
    test('is recorded once', () {
      final some = IncidenceRecorded(Incidence(checked: 4, affected: 3));
      expect(when([opened], RecordIncidence(some.incidence)), accepts([some]));
      expect(
        when([opened, some], const RecordIncidence(Incidence.skipped())),
        rejects(CaseRejection.incidenceAlreadyRecorded),
      );
    });
  });

  group('the describe path', () {
    test('keeps each answer, in order', () {
      const answers = [
        ContextAnswered.part('leaf'),
        ContextAnswered.symptom('margin_streaks'),
        ContextAnswered.question('spread_fast', answer: true),
      ];
      for (final answer in answers) {
        expect(when([opened], AnswerContext(answer)), accepts([answer]));
      }
      expect(CaseDecider.replay([opened, ...answers]).answers, answers);
    });
  });

  group('a dispute', () {
    test('is about the named diagnosis the farmer was shown', () {
      expect(
        when([opened, namedShown], const RaiseDispute()),
        accepts([
          const DisputeRaised(problemId: 'bacterial_leaf_blight', band: ConfidenceBand.fairlySure),
        ]),
      );
    });

    test('needs a named diagnosis, and is raised once', () {
      const abstained = DiagnosisPresented(problemId: null, band: ConfidenceBand.dontKnow);
      expect(when([opened], const RaiseDispute()), rejects(CaseRejection.nothingToDispute));
      expect(
        when([opened, abstained], const RaiseDispute()),
        rejects(CaseRejection.nothingToDispute),
      );
      expect(
        when([
          opened,
          namedShown,
          const DisputeRaised(problemId: 'bacterial_leaf_blight', band: ConfidenceBand.fairlySure),
        ], const RaiseDispute()),
        rejects(CaseRejection.alreadyDisputed),
      );
    });
  });

  group('an outcome', () {
    test('"worse" is recorded and the case stays open for a person', () {
      expect(
        when([opened, followUp], const RecordOutcome(Outcome.worse)),
        accepts([const OutcomeRecorded(outcome: Outcome.worse, treatmentId: 'blb_standard')]),
      );
    });

    test('the other answers close the case', () {
      for (final outcome in [Outcome.resolved, Outcome.improving, Outcome.noChange]) {
        expect(
          when([opened, followUp], RecordOutcome(outcome)),
          accepts([OutcomeRecorded(outcome: outcome, treatmentId: 'blb_standard'), closed]),
          reason: outcome.wire,
        );
      }
    });

    test('needs a follow-up, and is recorded once (F1)', () {
      expect(when([opened], const RecordOutcome(Outcome.worse)), rejects(CaseRejection.noFollowUp));
      expect(
        when([
          opened,
          followUp,
          const OutcomeRecorded(outcome: Outcome.worse, treatmentId: 'blb_standard'),
        ], const RecordOutcome(Outcome.worse)),
        rejects(CaseRejection.outcomeAlreadyRecorded),
      );
    });
  });

  test('a case opened from a "no change" follow-up remembers the earlier case', () {
    const earlier = CaseId('01920000-0000-7000-8000-0000000000c2');
    expect(
      when([], const OpenCase(cropId: 'rice', unionId: 'u1', followsCaseId: earlier)),
      accepts([const CaseOpened(cropId: 'rice', unionId: 'u1', followsCaseId: earlier)]),
    );
    expect(
      CaseDecider.replay([
        const CaseOpened(cropId: 'rice', unionId: 'u1', followsCaseId: earlier),
      ]).followsCaseId,
      earlier,
    );
  });
```

In `mobile/packages/fd_domain/test/cases/treatment_rules_test.dart`, give `PresentDiagnosis` its time: add `final presentedAt = DateTime.utc(2026, 9, 28, 8);` above `main()`; in each of the five `PresentDiagnosis(...)` calls in the group "presenting a diagnosis", drop `const` and add `presentedAt: presentedAt,`. Then change the first test's expectation to:

```dart
        accepts([
          presentedBlb,
          TreatmentIssued(blb),
          FollowUpScheduled(
            treatmentId: 'blb_standard',
            dueOn: DateTime.utc(2026, 9, 28).add(Duration(days: blb.followUpDays)),
          ),
        ]),
```

and add this test to that group:

```dart
    test('the follow-up is due on the Dhaka date, whatever the phone says', () {
      final lateEvening = DateTime.utc(2026, 9, 28, 19); // 01:00 on the 29th in Dhaka.
      final decision = given(
        [opened],
        PresentDiagnosis(
          problemId: 'bacterial_leaf_blight',
          band: ConfidenceBand.fairlySure,
          presentedAt: lateEvening,
        ),
      ) as CaseAccepted;
      expect(
        decision.events.whereType<FollowUpScheduled>().single.dueOn,
        DateTime.utc(2026, 9, 29).add(Duration(days: blb.followUpDays)),
      );
    });
```

- [ ] **Step 4: Run the domain tests to verify they fail**

Run: `cd mobile/packages/fd_domain && fvm dart test`
Expected: FAIL to compile: `dhakaDate`, `Incidence`, `EvidenceSkipped`, `InferenceRecorded`, `SkipEvidence` and the other new names aren't defined.

- [ ] **Step 5: Write `calendar.dart` and `incidence.dart`**

`mobile/packages/fd_domain/lib/src/follow_up/calendar.dart`:

```dart
// The pilot is in Bangladesh: Asia/Dhaka is UTC+6 all year, with no daylight saving
// (phase-2b decision P2b-11). Dates are UTC midnights, compared as calendar days.
const dhakaOffset = Duration(hours: 6);

DateTime dhakaDate(DateTime instant) {
  final local = instant.toUtc().add(dhakaOffset);
  return DateTime.utc(local.year, local.month, local.day);
}

String dateWire(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

final _date = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

DateTime dateFromWire(String wire) {
  final match = _date.firstMatch(wire);
  if (match == null) throw FormatException('not a YYYY-MM-DD date: $wire');
  return DateTime.utc(
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
}
```

`mobile/packages/fd_domain/lib/src/decision/incidence.dart`:

```dart
enum Urgency {
  spreading('spreading'),
  somePlants('some_plants'),
  notSpreading('not_spreading'),
  monitor('monitor');

  const Urgency(this.wire);

  final String wire;
}

// How widespread the problem is: one tap per nearby plant (PRD §10.5). Skipping never
// blocks the result; the urgency becomes "monitor" (phase-2b decision P2b-6).
final class Incidence {
  Incidence({required int this.checked, required int this.affected}) {
    if (checked! < minPlants || checked! > maxPlants) {
      throw ArgumentError.value(checked, 'checked', 'must be $minPlants to $maxPlants');
    }
    if (affected! < 0 || affected! > checked!) {
      throw ArgumentError.value(affected, 'affected', 'must be 0 to $checked');
    }
  }

  const Incidence.skipped() : checked = null, affected = null;

  static const minPlants = 3;
  static const maxPlants = 4;

  final int? checked;
  final int? affected;

  bool get skipped => checked == null;

  Urgency get urgency => switch ((checked, affected)) {
    (final c?, final a?) when a == 0 && c > 0 => Urgency.notSpreading,
    (final c?, final a?) when a * 2 >= c => Urgency.spreading,
    (_?, _?) => Urgency.somePlants,
    _ => Urgency.monitor,
  };

  @override
  bool operator ==(Object other) =>
      other is Incidence && other.checked == checked && other.affected == affected;

  @override
  int get hashCode => Object.hash(checked, affected);

  @override
  String toString() => skipped ? 'Incidence.skipped()' : 'Incidence($affected of $checked)';
}
```

- [ ] **Step 6: Give `ModelScores`, `Candidate` and `InferenceResult` value equality and JSON**

Append to `mobile/packages/fd_domain/lib/src/list_equality.dart`:

```dart
bool mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    if (!b.containsKey(key) || b[key] != value) return false;
  }
  return true;
}
```

In `mobile/packages/fd_domain/lib/src/evidence/evidence.dart`, add `import '../list_equality.dart';` and, inside `ModelScores` after `fromJson`:

```dart
  // The evidence_added payload's model_scores (phase-2b decision P2b-2).
  factory ModelScores.fromPayload(Map<String, Object?> json) => ModelScores.fromJson(
    json,
    modelVersion: switch (json['model_version']) {
      final String version => version,
      _ => throw const FormatException('model_scores.model_version must be a string'),
    },
  );

  Map<String, Object?> toJson() => {
    'model_version': modelVersion,
    'scores': scores,
    'observed_signs': observedSigns,
  };

  // latencyMs is a measurement, not part of the scores.
  @override
  bool operator ==(Object other) =>
      other is ModelScores &&
      other.modelVersion == modelVersion &&
      mapEquals(other.scores, scores) &&
      listEquals(other.observedSigns, observedSigns);

  @override
  int get hashCode => Object.hash(
    modelVersion,
    Object.hashAllUnordered([for (final e in scores.entries) Object.hash(e.key, e.value)]),
    Object.hashAll(observedSigns),
  );
```

In `mobile/packages/fd_domain/lib/src/decision/inference_result.dart`, add `import '../list_equality.dart';`; give `AbstainReason` a `fromWire`:

```dart
  static AbstainReason fromWire(String wire) => values.firstWhere(
    (reason) => reason.wire == wire,
    orElse: () => throw FormatException('unknown abstain reason: $wire'),
  );
```

give `Candidate` equality:

```dart
  @override
  bool operator ==(Object other) =>
      other is Candidate && other.problemId == problemId && other.score == score;

  @override
  int get hashCode => Object.hash(problemId, score);
```

and add to `InferenceResult`, after the constructor:

```dart
  // An inference_recorded payload (contracts/inference/v1).
  factory InferenceResult.fromJson(Map<String, Object?> json) {
    if (json['contract_version'] != contractVersion) {
      throw FormatException('unsupported inference contract: ${json['contract_version']}');
    }
    final reason = json['abstain_reason'];
    return InferenceResult(
      modelVersion: json['model_version']! as String,
      contentVersion: json['content_version']! as String,
      candidates: [
        for (final c in json['candidates']! as List)
          Candidate(
            (c as Map)['problem_id']! as String,
            (c['score']! as num).toDouble(),
          ),
      ],
      band: ConfidenceBand.fromWire(json['band']! as String),
      abstainReason: reason == null ? null : AbstainReason.fromWire(reason as String),
      observedSigns: (json['observed_signs']! as List).cast<String>(),
      evidenceCount: json['evidence_count']! as int,
    );
  }
```

and, after `toJson`:

```dart
  @override
  bool operator ==(Object other) =>
      other is InferenceResult &&
      other.modelVersion == modelVersion &&
      other.contentVersion == contentVersion &&
      listEquals(other.candidates, candidates) &&
      other.band == band &&
      other.abstainReason == abstainReason &&
      listEquals(other.observedSigns, observedSigns) &&
      other.evidenceCount == evidenceCount;

  @override
  int get hashCode => Object.hash(
    modelVersion,
    contentVersion,
    Object.hashAll(candidates),
    band,
    abstainReason,
    Object.hashAll(observedSigns),
    evidenceCount,
  );
```

- [ ] **Step 7: Write the typed payloads**

In `mobile/packages/fd_domain/lib/src/events/case_payload.dart`, add imports `'../decision/incidence.dart'` and `'../follow_up/calendar.dart'`, then:

1. `CaseOpened` gains `followsCaseId`. Constructor `const CaseOpened({required this.cropId, required this.unionId, this.fieldId, this.followsCaseId});`; in `fromJson`, `followsCaseId: switch (json['follows_case_id']) { null => null, final String id => CaseId(id), _ => throw const FormatException('payload field "follows_case_id" must be a string') },`; the field, with the comment `// The case whose follow-up answered "no change" (phase-2b decision P2b-12). Left out of the payload when null.`; `toJson` adds `if (followsCaseId case final id?) 'follows_case_id': id,`; `==`, `hashCode` and `toString` include it.

2. Replace `EvidenceAdded` with:

```dart
final class EvidenceAdded extends CasePayload {
  const EvidenceAdded({
    required this.evidenceType,
    this.modelScores,
    this.qualityWeight = 1.0,
  });

  factory EvidenceAdded.fromJson(Map<String, Object?> json) => EvidenceAdded(
    evidenceType: EvidenceType.fromWire(_string(json, 'evidence_type')),
    modelScores: switch (json['model_scores']) {
      null => null,
      final Map m => ModelScores.fromPayload(m.cast<String, Object?>()),
      _ => throw const FormatException('payload field "model_scores" must be an object'),
    },
    qualityWeight: switch (json['quality_weight']) {
      null => 1.0,
      final num w when w > 0 && w <= 1 => w.toDouble(),
      _ => throw const FormatException('payload field "quality_weight" must be in (0, 1]'),
    },
  );

  final EvidenceType evidenceType;

  // The model's raw scores for a model-eligible photo, stored so no later decision needs
  // the photo again (phase-2b decision P2b-2). Null before Phase 2b and for other photos.
  final ModelScores? modelScores;

  // Below 1 for a photo kept after a failed quality check (DiagnosePhoto.usedAnywayWeight).
  final double qualityWeight;

  ScoredEvidence? get scored => switch (modelScores) {
    final scores? => ScoredEvidence(
      evidenceType: evidenceType,
      scores: scores,
      qualityWeight: qualityWeight,
    ),
    null => null,
  };

  @override
  CaseEventType get type => CaseEventType.evidenceAdded;

  // Unset fields stay out, so Phase 0 and 1 events keep their hashes.
  @override
  Map<String, Object?> toJson() => {
    'evidence_type': evidenceType.wire,
    if (modelScores case final scores?) 'model_scores': scores.toJson(),
    if (qualityWeight != 1.0) 'quality_weight': qualityWeight,
  };

  @override
  bool operator ==(Object other) =>
      other is EvidenceAdded &&
      other.evidenceType == evidenceType &&
      other.modelScores == modelScores &&
      other.qualityWeight == qualityWeight;

  @override
  int get hashCode => Object.hash(evidenceType, modelScores, qualityWeight);

  @override
  String toString() => 'EvidenceAdded($evidenceType, scored: ${modelScores != null})';
}
```

3. Drop the "Provisional" comment above `EvidenceRequested` and `CaseClosed` (their schemas are frozen now), and add after `EvidenceRequested`:

```dart
// The farmer stopped the loop at this ask ("থাক", flows §5.5).
final class EvidenceSkipped extends CasePayload {
  const EvidenceSkipped({required this.evidenceType});

  factory EvidenceSkipped.fromJson(Map<String, Object?> json) => EvidenceSkipped(
    evidenceType: EvidenceType.fromWire(_string(json, 'evidence_type')),
  );

  final EvidenceType evidenceType;

  @override
  CaseEventType get type => CaseEventType.evidenceSkipped;

  @override
  Map<String, Object?> toJson() => {'evidence_type': evidenceType.wire};

  @override
  bool operator ==(Object other) =>
      other is EvidenceSkipped && other.evidenceType == evidenceType;

  @override
  int get hashCode => evidenceType.hashCode;

  @override
  String toString() => 'EvidenceSkipped(evidenceType: $evidenceType)';
}

// The decision after a piece of evidence, or after the describe path's answers.
final class InferenceRecorded extends CasePayload {
  const InferenceRecorded(this.result);

  factory InferenceRecorded.fromJson(Map<String, Object?> json) =>
      InferenceRecorded(InferenceResult.fromJson(json));

  final InferenceResult result;

  @override
  CaseEventType get type => CaseEventType.inferenceRecorded;

  // The frozen inference contract, unchanged (contracts/inference/v1).
  @override
  Map<String, Object?> toJson() => result.toJson();

  @override
  bool operator ==(Object other) => other is InferenceRecorded && other.result == result;

  @override
  int get hashCode => result.hashCode;

  @override
  String toString() =>
      'InferenceRecorded(${result.top.problemId}, ${result.band.wire}, ${result.abstainReason?.wire})';
}

final class IncidenceRecorded extends CasePayload {
  const IncidenceRecorded(this.incidence);

  factory IncidenceRecorded.fromJson(Map<String, Object?> json) => switch (json['skipped']) {
    true => const IncidenceRecorded(Incidence.skipped()),
    false => IncidenceRecorded(_incidence(json)),
    _ => throw const FormatException('payload field "skipped" must be a boolean'),
  };

  final Incidence incidence;

  @override
  CaseEventType get type => CaseEventType.incidenceRecorded;

  @override
  Map<String, Object?> toJson() => incidence.skipped
      ? {'skipped': true}
      : {
          'skipped': false,
          'plants_checked': incidence.checked,
          'plants_affected': incidence.affected,
        };

  @override
  bool operator ==(Object other) =>
      other is IncidenceRecorded && other.incidence == incidence;

  @override
  int get hashCode => incidence.hashCode;

  @override
  String toString() => 'IncidenceRecorded($incidence)';

  static Incidence _incidence(Map<String, Object?> json) {
    final checked = json['plants_checked'];
    final affected = json['plants_affected'];
    if (checked is! int ||
        affected is! int ||
        checked < Incidence.minPlants ||
        checked > Incidence.maxPlants ||
        affected < 0 ||
        affected > checked) {
      throw FormatException('not an incidence: $checked checked, $affected affected');
    }
    return Incidence(checked: checked, affected: affected);
  }
}

enum ContextKind {
  part('part'),
  symptom('symptom'),
  question('question');

  const ContextKind(this.wire);

  final String wire;

  static ContextKind fromWire(String wire) => values.firstWhere(
    (kind) => kind.wire == wire,
    orElse: () => throw FormatException('unknown context kind: $wire'),
  );
}

// One answer on the describe path (PRD §10.2). The ids come from the case's pack.
final class ContextAnswered extends CasePayload {
  const ContextAnswered.part(this.id) : kind = ContextKind.part, answer = null;

  const ContextAnswered.symptom(this.id) : kind = ContextKind.symptom, answer = null;

  const ContextAnswered.question(this.id, {required bool this.answer})
    : kind = ContextKind.question;

  factory ContextAnswered.fromJson(Map<String, Object?> json) {
    final id = _string(json, 'id');
    return switch ((ContextKind.fromWire(_string(json, 'kind')), json['answer'])) {
      (ContextKind.question, final bool answer) => ContextAnswered.question(id, answer: answer),
      (ContextKind.part, null) => ContextAnswered.part(id),
      (ContextKind.symptom, null) => ContextAnswered.symptom(id),
      _ => throw const FormatException('only a question has an answer, and it must be a boolean'),
    };
  }

  // The symptom id when no picture matched (phase-2b decision P2b-9).
  static const noSymptom = 'none';

  final ContextKind kind;
  final String id;
  final bool? answer;

  @override
  CaseEventType get type => CaseEventType.contextAnswered;

  @override
  Map<String, Object?> toJson() => {
    'kind': kind.wire,
    'id': id,
    if (answer case final a?) 'answer': a,
  };

  @override
  bool operator ==(Object other) =>
      other is ContextAnswered && other.kind == kind && other.id == id && other.answer == answer;

  @override
  int get hashCode => Object.hash(kind, id, answer);

  @override
  String toString() => 'ContextAnswered(${kind.wire} $id${answer == null ? '' : ': $answer'})';
}

// "এটা ঠিক না" about the named diagnosis the farmer was shown (plan §2.1).
final class DisputeRaised extends CasePayload {
  const DisputeRaised({required this.problemId, required this.band});

  factory DisputeRaised.fromJson(Map<String, Object?> json) => DisputeRaised(
    problemId: _string(json, 'problem_id'),
    band: ConfidenceBand.fromWire(_string(json, 'band')),
  );

  final String problemId;
  final ConfidenceBand band;

  @override
  CaseEventType get type => CaseEventType.disputeRaised;

  @override
  Map<String, Object?> toJson() => {'problem_id': problemId, 'band': band.wire};

  @override
  bool operator ==(Object other) =>
      other is DisputeRaised && other.problemId == problemId && other.band == band;

  @override
  int get hashCode => Object.hash(problemId, band);

  @override
  String toString() => 'DisputeRaised($problemId, ${band.wire})';
}

final class FollowUpScheduled extends CasePayload {
  const FollowUpScheduled({required this.treatmentId, required this.dueOn});

  factory FollowUpScheduled.fromJson(Map<String, Object?> json) => FollowUpScheduled(
    treatmentId: _string(json, 'treatment_id'),
    dueOn: dateFromWire(_string(json, 'due_on')),
  );

  final String treatmentId;

  // An Asia/Dhaka calendar date, as a UTC midnight (phase-2b decision P2b-11).
  final DateTime dueOn;

  @override
  CaseEventType get type => CaseEventType.followUpScheduled;

  @override
  Map<String, Object?> toJson() => {'treatment_id': treatmentId, 'due_on': dateWire(dueOn)};

  @override
  bool operator ==(Object other) =>
      other is FollowUpScheduled && other.treatmentId == treatmentId && other.dueOn == dueOn;

  @override
  int get hashCode => Object.hash(treatmentId, dueOn);

  @override
  String toString() => 'FollowUpScheduled($treatmentId, ${dateWire(dueOn)})';
}

enum Outcome {
  resolved('resolved'),
  improving('improving'),
  noChange('no_change'),
  worse('worse');

  const Outcome(this.wire);

  final String wire;

  static Outcome fromWire(String wire) => values.firstWhere(
    (outcome) => outcome.wire == wire,
    orElse: () => throw FormatException('unknown outcome: $wire'),
  );
}

// The follow-up's answer (PRD §10.10). Phase 2c escalates "worse" at top priority.
final class OutcomeRecorded extends CasePayload {
  const OutcomeRecorded({required this.outcome, required this.treatmentId});

  factory OutcomeRecorded.fromJson(Map<String, Object?> json) => OutcomeRecorded(
    outcome: Outcome.fromWire(_string(json, 'outcome')),
    treatmentId: _string(json, 'treatment_id'),
  );

  final Outcome outcome;
  final String treatmentId;

  @override
  CaseEventType get type => CaseEventType.outcomeRecorded;

  @override
  Map<String, Object?> toJson() => {'outcome': outcome.wire, 'treatment_id': treatmentId};

  @override
  bool operator ==(Object other) =>
      other is OutcomeRecorded && other.outcome == outcome && other.treatmentId == treatmentId;

  @override
  int get hashCode => Object.hash(outcome, treatmentId);

  @override
  String toString() => 'OutcomeRecorded(${outcome.wire}, $treatmentId)';
}
```

In `mobile/packages/fd_domain/lib/src/events/event_codec.dart`, add to the `switch`, before `final type => UntypedPayload(...)`:

```dart
      CaseEventType.evidenceSkipped => EvidenceSkipped.fromJson(payload),
      CaseEventType.inferenceRecorded => InferenceRecorded.fromJson(payload),
      CaseEventType.incidenceRecorded => IncidenceRecorded.fromJson(payload),
      CaseEventType.contextAnswered => ContextAnswered.fromJson(payload),
      CaseEventType.disputeRaised => DisputeRaised.fromJson(payload),
      CaseEventType.followUpScheduled => FollowUpScheduled.fromJson(payload),
      CaseEventType.outcomeRecorded => OutcomeRecorded.fromJson(payload),
```

- [ ] **Step 8: Teach the decider the Phase 2b commands**

In `mobile/packages/fd_domain/lib/src/cases/case_decider.dart`, add imports `'../decision/incidence.dart'` and `'../follow_up/calendar.dart'`.

Replace `CaseState` with:

```dart
final class CaseState {
  const CaseState({
    this.status = CaseStatus.notOpened,
    this.evidenceCount = 0,
    this.extraAsks = 0,
    this.treatment,
    this.doneSteps = const {},
    this.scored = const [],
    this.latestResult,
    this.outOfScopeCount = 0,
    this.outstandingAsk,
    this.stopped = false,
    this.incidence,
    this.presented,
    this.disputed = false,
    this.followUp,
    this.outcome,
    this.answers = const [],
    this.followsCaseId,
  });

  final CaseStatus status;
  final int evidenceCount;
  final int extraAsks;

  // The treatment issued in this case, resolved from its pinned pack (plan §3.2).
  final TreatmentTemplate? treatment;

  // Keys of the issued treatment's steps the farmer marked done.
  final Set<String> doneSteps;

  // Every photo with stored raw scores, in order (phase-2b decision P2b-2).
  final List<ScoredEvidence> scored;
  final InferenceResult? latestResult;

  // A second out-of-scope result sends the farmer to a person (row 19).
  final int outOfScopeCount;

  // The photo the engine asked for and hasn't got yet.
  final EvidenceType? outstandingAsk;

  // The farmer said "থাক" (flows §5.5).
  final bool stopped;
  final Incidence? incidence;

  // The last diagnosis the farmer was shown.
  final DiagnosisPresented? presented;
  final bool disputed;
  final FollowUpScheduled? followUp;
  final Outcome? outcome;

  // The describe path's answers, in order.
  final List<ContextAnswered> answers;
  final CaseId? followsCaseId;

  CaseState copyWith({
    CaseStatus? status,
    int? evidenceCount,
    int? extraAsks,
    TreatmentTemplate? treatment,
    Set<String>? doneSteps,
    List<ScoredEvidence>? scored,
    InferenceResult? latestResult,
    int? outOfScopeCount,
    EvidenceType? outstandingAsk,
    bool clearOutstandingAsk = false,
    bool? stopped,
    Incidence? incidence,
    DiagnosisPresented? presented,
    bool? disputed,
    FollowUpScheduled? followUp,
    Outcome? outcome,
    List<ContextAnswered>? answers,
    CaseId? followsCaseId,
  }) => CaseState(
    status: status ?? this.status,
    evidenceCount: evidenceCount ?? this.evidenceCount,
    extraAsks: extraAsks ?? this.extraAsks,
    treatment: treatment ?? this.treatment,
    doneSteps: doneSteps ?? this.doneSteps,
    scored: scored ?? this.scored,
    latestResult: latestResult ?? this.latestResult,
    outOfScopeCount: outOfScopeCount ?? this.outOfScopeCount,
    outstandingAsk: clearOutstandingAsk ? null : outstandingAsk ?? this.outstandingAsk,
    stopped: stopped ?? this.stopped,
    incidence: incidence ?? this.incidence,
    presented: presented ?? this.presented,
    disputed: disputed ?? this.disputed,
    followUp: followUp ?? this.followUp,
    outcome: outcome ?? this.outcome,
    answers: answers ?? this.answers,
    followsCaseId: followsCaseId ?? this.followsCaseId,
  );
}
```

Replace `OpenCase`, `AddEvidence` and `PresentDiagnosis`, and add the new commands after `TakeAction`:

```dart
final class OpenCase extends CaseCommand {
  const OpenCase({
    required this.cropId,
    required this.unionId,
    this.fieldId,
    this.followsCaseId,
  });

  final String cropId;
  final String unionId;
  final FieldId? fieldId;
  final CaseId? followsCaseId;
}

final class AddEvidence extends CaseCommand {
  const AddEvidence({
    required this.evidenceType,
    this.modelScores,
    this.qualityWeight = 1.0,
  });

  final EvidenceType evidenceType;
  final ModelScores? modelScores;
  final double qualityWeight;
}

final class PresentDiagnosis extends CaseCommand {
  const PresentDiagnosis({
    required this.problemId,
    required this.band,
    required this.presentedAt,
  });

  // Null when the app abstained.
  final String? problemId;
  final ConfidenceBand band;

  // When the farmer saw it: the follow-up counts its days from here.
  final DateTime presentedAt;
}

// "থাক": the farmer stops at the outstanding ask.
final class SkipEvidence extends CaseCommand {
  const SkipEvidence();
}

final class RecordInference extends CaseCommand {
  const RecordInference(this.result);

  final InferenceResult result;
}

final class RecordIncidence extends CaseCommand {
  const RecordIncidence(this.incidence);

  final Incidence incidence;
}

final class AnswerContext extends CaseCommand {
  const AnswerContext(this.answer);

  final ContextAnswered answer;
}

final class RaiseDispute extends CaseCommand {
  const RaiseDispute();
}

final class RecordOutcome extends CaseCommand {
  const RecordOutcome(this.outcome);

  final Outcome outcome;
}
```

Add to `CaseRejection`: `noOutstandingAsk, incidenceAlreadyRecorded, nothingToDispute, alreadyDisputed, noFollowUp, outcomeAlreadyRecorded`.

Replace `evolve` with:

```dart
  static CaseState evolve(CaseState state, CasePayload event) => switch (event) {
    CaseOpened(:final followsCaseId) => state.copyWith(
      status: CaseStatus.open,
      followsCaseId: followsCaseId,
    ),
    EvidenceAdded() => state.copyWith(
      evidenceCount: state.evidenceCount + 1,
      scored: [...state.scored, ?event.scored],
      clearOutstandingAsk: true,
    ),
    // Asking again after "থাক" resumes the loop.
    EvidenceRequested(:final evidenceType) => state.copyWith(
      extraAsks: state.extraAsks + 1,
      outstandingAsk: evidenceType,
      stopped: false,
    ),
    EvidenceSkipped() => state.copyWith(stopped: true, clearOutstandingAsk: true),
    InferenceRecorded(:final result) => state.copyWith(
      latestResult: result,
      outOfScopeCount:
          state.outOfScopeCount +
          (result.abstainReason == AbstainReason.outOfScope ? 1 : 0),
    ),
    IncidenceRecorded(:final incidence) => state.copyWith(incidence: incidence),
    ContextAnswered() => state.copyWith(answers: [...state.answers, event]),
    DiagnosisPresented() => state.copyWith(presented: event),
    DisputeRaised() => state.copyWith(disputed: true),
    TreatmentIssued(:final treatment) => state.copyWith(
      treatment: treatment,
      doneSteps: const {},
    ),
    ActionTaken(:final stepKey) => state.copyWith(
      doneSteps: {...state.doneSteps, stepKey},
    ),
    FollowUpScheduled() => state.copyWith(followUp: event),
    OutcomeRecorded(:final outcome) => state.copyWith(outcome: outcome),
    CaseClosed() => state.copyWith(status: CaseStatus.closed),
    QualityCheckFailed() => state,
    ConsentGranted() || ConsentWithdrawn() => state,
    UntypedPayload() => state,
  };
```

In `decide`, replace the `OpenCase`, `AddEvidence`, `RequestEvidence` and `PresentDiagnosis` arms, and add the new ones before `(TakeAction c, _)`:

```dart
    (OpenCase c, CaseStatus.notOpened) => CaseAccepted([
      CaseOpened(
        cropId: c.cropId,
        unionId: c.unionId,
        fieldId: c.fieldId,
        followsCaseId: c.followsCaseId,
      ),
    ]),
```

```dart
    (AddEvidence c, _) => CaseAccepted([
      EvidenceAdded(
        evidenceType: c.evidenceType,
        modelScores: c.modelScores,
        qualityWeight: c.qualityWeight,
      ),
    ]),
    // A screen built twice mustn't spend two of the farmer's three asks (F1).
    (RequestEvidence c, _) when state.outstandingAsk == c.evidenceType =>
      const CaseAccepted([]),
    (RequestEvidence(), _) when state.extraAsks >= rules.maxExtraAsks =>
      const CaseRejected(CaseRejection.extraAskCapReached),
    (RequestEvidence c, _) => CaseAccepted([
      EvidenceRequested(evidenceType: c.evidenceType),
    ]),
    (SkipEvidence(), _) => switch (state.outstandingAsk) {
      final type? => CaseAccepted([EvidenceSkipped(evidenceType: type)]),
      null => const CaseRejected(CaseRejection.noOutstandingAsk),
    },
    (RecordInference c, _) => CaseAccepted([InferenceRecorded(c.result)]),
    (RecordIncidence(), _) when state.incidence != null =>
      const CaseRejected(CaseRejection.incidenceAlreadyRecorded),
    (RecordIncidence c, _) => CaseAccepted([IncidenceRecorded(c.incidence)]),
    (AnswerContext c, _) => CaseAccepted([c.answer]),
```

```dart
    (PresentDiagnosis c, _) => CaseAccepted([
      DiagnosisPresented(problemId: c.problemId, band: c.band),
      if (_toIssue(c, state, rules) case final treatment?) ...[
        TreatmentIssued(treatment),
        // Counted in Dhaka days from when the farmer saw it (phase-2b P2b-11).
        FollowUpScheduled(
          treatmentId: treatment.treatmentId,
          dueOn: dhakaDate(c.presentedAt).add(Duration(days: treatment.followUpDays)),
        ),
      ],
    ]),
    (RaiseDispute(), _) when state.disputed =>
      const CaseRejected(CaseRejection.alreadyDisputed),
    (RaiseDispute(), _) => switch (state.presented) {
      DiagnosisPresented(problemId: final id?, :final band)
          when band != ConfidenceBand.dontKnow =>
        CaseAccepted([DisputeRaised(problemId: id, band: band)]),
      _ => const CaseRejected(CaseRejection.nothingToDispute),
    },
    (RecordOutcome(), _) when state.outcome != null =>
      const CaseRejected(CaseRejection.outcomeAlreadyRecorded),
    // "Worse" keeps the case open for the person who picks it up (phase-2b P2b-12).
    (RecordOutcome c, _) => switch (state.followUp) {
      final followUp? => CaseAccepted([
        OutcomeRecorded(outcome: c.outcome, treatmentId: followUp.treatmentId),
        if (c.outcome != Outcome.worse) const CaseClosed(),
      ]),
      null => const CaseRejected(CaseRejection.noFollowUp),
    },
```

In `mobile/packages/fd_domain/lib/fd_domain.dart`, add `export 'src/decision/incidence.dart';` and `export 'src/follow_up/calendar.dart';`.

In `mobile/packages/fd_application/lib/src/cases/use_cases/present_result.dart`, the command becomes:

```dart
      command: PresentDiagnosis(
        problemId: result.abstain ? null : result.top.problemId,
        band: result.band,
        presentedAt: cases.clock.now(),
      ),
```

- [ ] **Step 9: Add `followUpScheduled` to the event lists outside the domain**

A treatment now comes with its follow-up. In each exact list below, add `CaseEventType.followUpScheduled,` directly after `CaseEventType.treatmentIssued,`:
- `mobile/packages/fd_application/test/cases/present_result_test.dart`, in "records the answer and hands back the issued treatment";
- `mobile/packages/fd_farmer_ui/test/features/diagnose_test.dart`, in "a kept photo is diagnosed, written down, and the result opens";
- `mobile/apps/farmer_app/test/p1b_vertical_slice_test.dart`, in the pending list; then `expect(await store.waiting(), 7)` becomes `8`, and `(true, 6, 1)` becomes `(true, 7, 1)`.

Two counts go up by one:
- `mobile/packages/fd_farmer_ui/test/features/sync_badge_test.dart`: `find.text('৬')` becomes `find.text('৭')`, and its comment becomes `// Six events (opened, evidence, inference, presented, treatment, follow-up) and one photo.`;
- `mobile/packages/fd_data/test/p1b_exit_test.dart`: `expect(await store.waiting(), 7)` becomes `8`, and `(report.pushed, report.uploaded), (6, 1)` becomes `(7, 1)`.

`result_test.dart` needs no change here: it checks its events with `containsAllInOrder`.

- [ ] **Step 10: Run the tests to verify they pass**

Run: `cd mobile/packages/fd_domain && fvm dart test`
Expected: PASS: every existing test and the new ones.

Run: `cd mobile && fvm flutter test packages/fd_application packages/fd_farmer_ui apps/farmer_app -x golden`
Expected: PASS. Nothing else in those packages changes in this task.

Run: `cd mobile && fvm dart analyze`
Expected: `No issues found!`

- [ ] **Step 11: Commit**

```bash
git add mobile/packages/fd_domain mobile/packages/fd_application mobile/packages/fd_farmer_ui/test mobile/apps/farmer_app/test mobile/packages/fd_data/test/p1b_exit_test.dart
git commit -m "feat(domain): typed Phase 2b payloads; the decider skips, disputes, schedules follow-ups and records outcomes"
```

### Task 3: the pure policies — the next ask, the describe scorer, follow-up timing, and the case decision

Four pure pieces of `fd_domain`, each with its own tests. No I/O, no clock: time comes in as an argument.

**Files:**
- Create: `mobile/packages/fd_domain/lib/src/decision/evidence_policy.dart`
- Create: `mobile/packages/fd_domain/lib/src/decision/describe_scorer.dart`
- Create: `mobile/packages/fd_domain/lib/src/follow_up/follow_up_policy.dart`
- Modify: `mobile/packages/fd_domain/lib/src/decision/decision_policy.dart` (+ `decideCase`)
- Modify: `mobile/packages/fd_domain/lib/src/cases/case_rules.dart` (+ asks, default ask, describe rules, problem ids)
- Modify: `mobile/packages/fd_domain/lib/fd_domain.dart` (exports)
- Test: `mobile/packages/fd_domain/test/decision/{evidence_policy,describe_scorer}_test.dart` (new), `test/decision/decision_policy_test.dart`, `test/follow_up/follow_up_policy_test.dart` (new), `test/cases/case_rules_test.dart`

**Interfaces:**
- Consumes (Task 2): `InferenceResult`, `Candidate`, `ConfidenceBand`, `AbstainReason`, `EvidenceType`, `ScoredEvidence`; `CaseEvent`, `EventCodec`, `FollowUpScheduled {treatmentId, dueOn}`, `OutcomeRecorded`, `CaseClosed`; `dhakaDate(DateTime)`, `dhakaOffset`.
- Produces:
  - `const healthyProblemId = 'healthy'` (moves here from `result_screen.dart`, Task 8);
  - `EvidenceAsk({required EvidenceType evidenceType, required String promptKey, required String exampleKey, Set<String> between = const {}})`;
  - `sealed class NextEvidence` = `AskFor(EvidenceAsk ask)` | `EnoughEvidence(EnoughReason reason)`; `enum EnoughReason { verySure, stopped, capReached, noAsk, outOfScope, notANamedProblem }`;
  - `EvidencePolicy({required int maxExtraAsks, List<EvidenceAsk> asks, EvidenceAsk? defaultAsk, required Set<String> namedProblems})` with `NextEvidence next({required InferenceResult result, required int extraAsks, required bool stopped})`;
  - `DescribeSymptom({required String id, required String part, required Map<String, double> scores})`, `DescribeQuestion({required String id, Map<String, double> yes, Map<String, double> no})`, `DescribeRules({required double floor, required double fairlySureAt, required List<DescribeSymptom> symptoms, required List<DescribeQuestion> questions})`;
  - `DescribeScorer({required DescribeRules rules, required String contentVersion, required Set<String> candidateIds})` with `InferenceResult score({String? symptomId, Map<String, bool> answers})`, and `static bool isDescribed(InferenceResult)`;
  - `FollowUpCase {caseId, profileId, treatmentId, dueOn, answered, closed, contentVersion, open}`, `FollowUpReminder {caseId, notificationId, at}`;
  - `FollowUpPolicy.fromEvents(Iterable<CaseEvent>)`, `.due(Iterable<FollowUpCase>, DateTime now)`, `.reminders(Iterable<FollowUpCase>, DateTime now)`, `.notificationId(CaseId, int n)`;
  - `DecisionPolicy.decideCase(List<ScoredEvidence>)`;
  - `CaseRules(... asks, defaultAsk, describe, problemIds)` and `CaseRules.evidencePolicy({required String outOfScopeId})`.

- [ ] **Step 1: Write the failing evidence-policy tests**

`mobile/packages/fd_domain/test/decision/evidence_policy_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

final margin = EvidenceAsk(
  evidenceType: EvidenceType.lesionMargin,
  promptKey: 'ask.lesion_margin',
  exampleKey: 'photo.blb.2',
  between: {'bacterial_leaf_blight', 'brown_spot'},
);
final anotherLeaf = EvidenceAsk(
  evidenceType: EvidenceType.leafCloseup,
  promptKey: 'ask.leaf_closeup',
  exampleKey: 'photo.blb.1',
);

InferenceResult result(
  List<(String, double)> scores, {
  ConfidenceBand band = ConfidenceBand.fairlySure,
  AbstainReason? abstain,
}) => InferenceResult(
  modelVersion: 'placeholder-0.1.0',
  contentVersion: 'fixture-rice@0.1.0',
  candidates: [for (final (id, score) in scores) Candidate(id, score)],
  band: abstain != null ? ConfidenceBand.dontKnow : band,
  abstainReason: abstain,
  observedSigns: const [],
  evidenceCount: 1,
);

final lookAlike = result([
  ('bacterial_leaf_blight', 0.6),
  ('brown_spot', 0.3),
  ('tungro', 0.1),
]);

EvidencePolicy policy({
  List<EvidenceAsk>? asks,
  EvidenceAsk? defaultAsk,
  int cap = 3,
}) => EvidencePolicy(
  maxExtraAsks: cap,
  asks: asks ?? [margin],
  defaultAsk: defaultAsk,
  namedProblems: {'bacterial_leaf_blight', 'brown_spot', 'tungro'},
);

Matcher asksFor(EvidenceAsk ask) =>
    isA<AskFor>().having((a) => a.ask, 'ask', ask);

Matcher enough(EnoughReason reason) =>
    isA<EnoughEvidence>().having((e) => e.reason, 'reason', reason);

void main() {
  test('asks for the shot that separates the top two candidates', () {
    expect(
      policy().next(result: lookAlike, extraAsks: 0, stopped: false),
      asksFor(margin),
    );
  });

  test('the pair matches in either order', () {
    final flipped = result([('brown_spot', 0.6), ('bacterial_leaf_blight', 0.3)]);
    expect(
      policy().next(result: flipped, extraAsks: 0, stopped: false),
      asksFor(margin),
    );
  });

  test('a pair the pack has no ask for falls back to the default ask', () {
    final other = result([('tungro', 0.6), ('brown_spot', 0.3)]);
    expect(
      policy(
        defaultAsk: anotherLeaf,
      ).next(result: other, extraAsks: 0, stopped: false),
      asksFor(anotherLeaf),
    );
    expect(
      policy().next(result: other, extraAsks: 0, stopped: false),
      enough(EnoughReason.noAsk),
    );
  });

  test('"very sure" needs nothing more', () {
    final sure = result([
      ('bacterial_leaf_blight', 0.9),
      ('brown_spot', 0.05),
    ], band: ConfidenceBand.verySure);
    expect(
      policy().next(result: sure, extraAsks: 0, stopped: false),
      enough(EnoughReason.verySure),
    );
  });

  test('the cap ends the loop, and a pack may lower it', () {
    expect(
      policy().next(result: lookAlike, extraAsks: 3, stopped: false),
      enough(EnoughReason.capReached),
    );
    expect(
      policy(cap: 1).next(result: lookAlike, extraAsks: 1, stopped: false),
      enough(EnoughReason.capReached),
    );
  });

  test('the farmer stopping ends it', () {
    expect(
      policy().next(result: lookAlike, extraAsks: 0, stopped: true),
      enough(EnoughReason.stopped),
    );
  });

  test('out of scope never asks', () {
    final notRice = result([
      ('not_rice_leaf', 0.7),
      ('bacterial_leaf_blight', 0.1),
    ], abstain: AbstainReason.outOfScope);
    expect(
      policy(
        defaultAsk: anotherLeaf,
      ).next(result: notRice, extraAsks: 0, stopped: false),
      enough(EnoughReason.outOfScope),
    );
  });

  test('below the floor offers the default ask, or nothing', () {
    final unsure = result([
      ('bacterial_leaf_blight', 0.3),
      ('brown_spot', 0.28),
    ], abstain: AbstainReason.belowClassFloor);
    expect(
      policy(
        defaultAsk: anotherLeaf,
      ).next(result: unsure, extraAsks: 0, stopped: false),
      asksFor(anotherLeaf),
    );
    expect(
      policy().next(result: unsure, extraAsks: 0, stopped: false),
      enough(EnoughReason.noAsk),
    );
  });

  test('healthy, or a label the pack has no content for, asks nothing', () {
    for (final top in ['healthy', 'leaf_blast']) {
      expect(
        policy(defaultAsk: anotherLeaf).next(
          result: result([(top, 0.7), ('brown_spot', 0.2)]),
          extraAsks: 0,
          stopped: false,
        ),
        enough(EnoughReason.notANamedProblem),
        reason: top,
      );
    }
  });

  test('an ask names two problems, or none', () {
    expect(
      () => EvidenceAsk(
        evidenceType: EvidenceType.lesionMargin,
        promptKey: 'ask.lesion_margin',
        exampleKey: 'photo.blb.2',
        between: {'brown_spot'},
      ),
      throwsArgumentError,
    );
  });
}
```

- [ ] **Step 2: Write the failing describe-scorer tests**

`mobile/packages/fd_domain/test/decision/describe_scorer_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

// The fixture pack's rules (content/packs/fixture-rice/describe/rules.yaml, Task 4).
final rules = DescribeRules(
  floor: 0.5,
  fairlySureAt: 0.65,
  symptoms: [
    DescribeSymptom(
      id: 'margin_streaks',
      part: 'leaf',
      scores: {
        'bacterial_leaf_blight': 0.6,
        'brown_spot': 0.15,
        'tungro': 0.15,
        'healthy': 0.1,
      },
    ),
    DescribeSymptom(
      id: 'certain',
      part: 'leaf',
      scores: {'bacterial_leaf_blight': 1.0},
    ),
  ],
  questions: [
    DescribeQuestion(
      id: 'spread_fast',
      yes: {'bacterial_leaf_blight': 1.5, 'tungro': 1.3},
      no: {'brown_spot': 1.3, 'healthy': 1.2},
    ),
    DescribeQuestion(
      id: 'neighbours_affected',
      yes: {'bacterial_leaf_blight': 1.3, 'tungro': 1.5, 'brown_spot': 1.2},
      no: {'healthy': 1.5},
    ),
    DescribeQuestion(
      id: 'rain_or_flood',
      yes: {'bacterial_leaf_blight': 1.6},
      no: {'brown_spot': 1.2},
    ),
  ],
);

final scorer = DescribeScorer(
  rules: rules,
  contentVersion: 'fixture-rice@0.1.0',
  candidateIds: {'bacterial_leaf_blight', 'brown_spot', 'tungro', 'healthy'},
);

const allYes = {
  'spread_fast': true,
  'neighbours_affected': true,
  'rain_or_flood': true,
};
const allNo = {
  'spread_fast': false,
  'neighbours_affected': false,
  'rain_or_flood': false,
};

void main() {
  test('answers that fit one disease reach "fairly sure"', () {
    final r = scorer.score(symptomId: 'margin_streaks', answers: allYes);

    // 0.6·1.5·1.3·1.6 = 1.872 of a total 2.4445.
    expect(r.top.problemId, 'bacterial_leaf_blight');
    expect(r.top.score, closeTo(0.7658, 0.0001));
    expect(r.band, ConfidenceBand.fairlySure);
    expect(r.abstain, isFalse);
  });

  test('a certain rule is still capped at "fairly sure"', () {
    final r = scorer.score(symptomId: 'certain', answers: allYes);

    expect(r.top.score, 1.0);
    expect(r.band, ConfidenceBand.fairlySure);
  });

  test('a weak fit is "unsure"', () {
    final r = scorer.score(symptomId: 'margin_streaks', answers: allNo);

    // 0.6 of a total 1.164.
    expect(r.top.score, closeTo(0.5155, 0.0001));
    expect(r.band, ConfidenceBand.unsure);
  });

  test('when no picture matched, it abstains whatever the answers', () {
    final r = scorer.score(answers: allYes);

    expect(r.abstainReason, AbstainReason.belowClassFloor);
    expect(r.band, ConfidenceBand.dontKnow);
    expect([for (final c in r.candidates) c.score], everyElement(0.25));
    expect(r.evidenceCount, 1);
  });

  test('it says it came from the describe rules, and counts each answer', () {
    final r = scorer.score(symptomId: 'margin_streaks', answers: allYes);

    expect(r.modelVersion, 'describe-rules@fixture-rice@0.1.0');
    expect(DescribeScorer.isDescribed(r), isTrue);
    expect(r.contentVersion, 'fixture-rice@0.1.0');
    expect(r.evidenceCount, 4);
    expect(r.observedSigns, isEmpty);
    expect(
      [for (final c in r.candidates) c.score].reduce((a, b) => a + b),
      closeTo(1, 1e-9),
    );
  });

  test('the floor sits below "fairly sure"', () {
    expect(
      () => DescribeRules(
        floor: 0.7,
        fairlySureAt: 0.65,
        symptoms: rules.symptoms,
        questions: rules.questions,
      ),
      throwsArgumentError,
    );
  });
}
```

- [ ] **Step 3: Write the failing follow-up-policy tests**

`mobile/packages/fd_domain/test/follow_up/follow_up_policy_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

var _seq = 0;

CaseEvent event(String caseSuffix, CasePayload payload) => CaseEvent.create(
  eventId: EventId(
    '01920000-0000-7000-8000-${(++_seq).toString().padLeft(12, '0')}',
  ),
  caseId: CaseId('01920000-0000-7000-8000-0000000000$caseSuffix'),
  profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
  organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: const DeviceId('01920000-0000-7000-8000-0000000000d1'),
  deviceSeq: _seq,
  type: payload.type,
  deviceTime: DateTime.utc(2026, 10, 5, 8),
  contentVersion: 'fixture-rice@0.1.0',
  payload: payload.toJson(),
);

FollowUpScheduled dueOn(int day) => FollowUpScheduled(
  treatmentId: 'blb_standard',
  dueOn: DateTime.utc(2026, 10, day),
);

void main() {
  test('a follow-up is due from the start of its day in Dhaka', () {
    final cases = FollowUpPolicy.fromEvents([event('c1', dueOn(8))]);

    // 23:59 on 7 October in Dhaka, then midnight on the 8th.
    expect(FollowUpPolicy.due(cases, DateTime.utc(2026, 10, 7, 17, 59)), isEmpty);
    expect(
      [for (final c in FollowUpPolicy.due(cases, DateTime.utc(2026, 10, 7, 18))) c.caseId],
      [const CaseId('01920000-0000-7000-8000-0000000000c1')],
    );
  });

  test('an answered or closed follow-up is never due', () {
    final answered = FollowUpPolicy.fromEvents([
      event('c1', dueOn(8)),
      event('c1', const OutcomeRecorded(outcome: Outcome.worse, treatmentId: 'blb_standard')),
    ]);
    final closed = FollowUpPolicy.fromEvents([
      event('c2', dueOn(8)),
      event('c2', const CaseClosed()),
    ]);
    final later = DateTime.utc(2026, 10, 20);

    expect(FollowUpPolicy.due(answered, later), isEmpty);
    expect(FollowUpPolicy.due(closed, later), isEmpty);
    expect(FollowUpPolicy.reminders([...answered, ...closed], DateTime.utc(2026, 10, 5)), isEmpty);
  });

  test('09:00 in Dhaka on the day, one reminder two days later, then quiet', () {
    final cases = FollowUpPolicy.fromEvents([event('c1', dueOn(8))]);

    expect(
      [for (final r in FollowUpPolicy.reminders(cases, DateTime.utc(2026, 10, 5))) r.at],
      [DateTime.utc(2026, 10, 8, 3), DateTime.utc(2026, 10, 10, 3)],
    );
  });

  test('a time already past is not scheduled again, but the card stays (F5)', () {
    final cases = FollowUpPolicy.fromEvents([event('c1', dueOn(8))]);

    expect(
      [for (final r in FollowUpPolicy.reminders(cases, DateTime.utc(2026, 10, 9))) r.at],
      [DateTime.utc(2026, 10, 10, 3)],
    );
    expect(FollowUpPolicy.reminders(cases, DateTime.utc(2026, 10, 11)), isEmpty);
    expect(FollowUpPolicy.due(cases, DateTime.utc(2026, 10, 11)), hasLength(1));
  });

  test('notification ids are stable, distinct, and fit in 31 bits (F7)', () {
    const a = CaseId('01920000-0000-7000-8000-0000000000c1');
    const b = CaseId('01920000-0000-7000-8000-0000000000c2');
    final ids = {
      FollowUpPolicy.notificationId(a, 0),
      FollowUpPolicy.notificationId(a, 1),
      FollowUpPolicy.notificationId(b, 0),
      FollowUpPolicy.notificationId(b, 1),
    };

    expect(ids, hasLength(4));
    expect(FollowUpPolicy.notificationId(a, 0), FollowUpPolicy.notificationId(a, 0));
    expect(ids, everyElement(inInclusiveRange(0, (1 << 31) - 1)));
  });

  test('the earliest follow-up comes first', () {
    final cases = FollowUpPolicy.fromEvents([
      event('c2', dueOn(9)),
      event('c1', dueOn(8)),
    ]);

    expect([for (final c in cases) c.dueOn.day], [8, 9]);
    expect(cases.first.treatmentId, 'blb_standard');
    expect(cases.first.contentVersion, 'fixture-rice@0.1.0');
  });
}
```

- [ ] **Step 4: Add failing tests for `decideCase` and the new `CaseRules` fields**

Append a group to `mobile/packages/fd_domain/test/decision/decision_policy_test.dart`'s `main()` (the file's `shot`, `confident`, `notRice`, `firstLook` and `sharpMargin` already exist):

```dart
  group('deciding a case (phase-2b P2b-19)', () {
    final policy = DecisionPolicy(
      calibration: _calibration,
      modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
      contentVersion: 'fixture-rice@0.1.0',
    );

    test('combines every photo of rice', () {
      final photos = [
        shot(firstLook),
        shot(sharpMargin, type: EvidenceType.lesionMargin),
      ];

      final result = policy.decideCase(photos);

      expect(result.evidenceCount, 2);
      expect(result.top.score, policy.decide(photos).top.score);
    });

    test('a photo that is not a rice leaf leaves the combination', () {
      final result = policy.decideCase([shot(notRice), shot(confident)]);

      expect(result.abstainReason, isNull);
      expect(result.top.problemId, 'bacterial_leaf_blight');
      expect(result.evidenceCount, 1);
    });

    test('a newest photo that is not a rice leaf is out of scope on its own', () {
      final result = policy.decideCase([shot(confident), shot(notRice)]);

      expect(result.abstainReason, AbstainReason.outOfScope);
      expect(result.evidenceCount, 1);
    });
  });
```

Append to `mobile/packages/fd_domain/test/cases/case_rules_test.dart`'s `main()`:

```dart
  final margin = EvidenceAsk(
    evidenceType: EvidenceType.lesionMargin,
    promptKey: 'ask.lesion_margin',
    exampleKey: 'photo.blb.2',
    between: {'bacterial_leaf_blight', 'brown_spot'},
  );

  test('an ask must be for evidence the model scores', () {
    expect(
      () => CaseRules(modelEligible: {EvidenceType.leafCloseup}, asks: [margin]),
      throwsArgumentError,
    );
  });

  test('the evidence policy names each pack problem but healthy and out of scope', () {
    final rules = CaseRules(
      modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
      asks: [margin],
      problemIds: ['bacterial_leaf_blight', 'brown_spot', 'healthy', 'not_rice_leaf'],
      maxExtraAsks: 2,
    );

    final policy = rules.evidencePolicy(outOfScopeId: 'not_rice_leaf');

    expect(policy.namedProblems, {'bacterial_leaf_blight', 'brown_spot'});
    expect(policy.maxExtraAsks, 2);
    expect(policy.asks, [margin]);
  });
```

- [ ] **Step 5: Run the domain tests to verify they fail**

Run: `cd mobile/packages/fd_domain && fvm dart test`
Expected: FAIL to compile: `EvidenceAsk`, `DescribeRules`, `FollowUpPolicy` and `decideCase` aren't defined.

- [ ] **Step 6: Write `evidence_policy.dart`**

```dart
import '../evidence/evidence.dart';
import 'inference_result.dart';

// The model class for a healthy plant (plan §7), like Calibration's out-of-scope id.
const healthyProblemId = 'healthy';

// One extra photo the engine can ask for, with the pack's words for it and a picture of
// the shot (plan §3.2 step 4; flows §5.5). An ask without a pair is the pack's default.
final class EvidenceAsk {
  EvidenceAsk({
    required this.evidenceType,
    required this.promptKey,
    required this.exampleKey,
    Set<String> between = const {},
  }) : between = Set.unmodifiable(between) {
    if (between.isNotEmpty && between.length != 2) {
      throw ArgumentError.value(between, 'between', 'must name two problems');
    }
  }

  final EvidenceType evidenceType;
  final String promptKey;

  // An images.lock key: the example photograph shown with the ask.
  final String exampleKey;

  // The two look-alikes this shot tells apart; empty for the default ask.
  final Set<String> between;

  @override
  bool operator ==(Object other) =>
      other is EvidenceAsk &&
      other.evidenceType == evidenceType &&
      other.promptKey == promptKey &&
      other.exampleKey == exampleKey &&
      other.between.length == between.length &&
      other.between.containsAll(between);

  @override
  int get hashCode => Object.hash(
    evidenceType,
    promptKey,
    exampleKey,
    Object.hashAllUnordered(between),
  );

  @override
  String toString() => 'EvidenceAsk(${evidenceType.wire}, $between)';
}

sealed class NextEvidence {
  const NextEvidence();
}

final class AskFor extends NextEvidence {
  const AskFor(this.ask);

  final EvidenceAsk ask;
}

final class EnoughEvidence extends NextEvidence {
  const EnoughEvidence(this.reason);

  final EnoughReason reason;
}

enum EnoughReason {
  verySure,
  stopped,
  capReached,
  noAsk,
  outOfScope,
  notANamedProblem,
}

// Whether one more photo would help, and which one (PRD §10.5; phase-2b P2b-4). The cap
// is the case's: at most 3 extra asks for a farmer (CaseRules).
final class EvidencePolicy {
  EvidencePolicy({
    required this.maxExtraAsks,
    List<EvidenceAsk> asks = const [],
    this.defaultAsk,
    required Set<String> namedProblems,
  }) : asks = List.unmodifiable(asks),
       namedProblems = Set.unmodifiable(namedProblems);

  final int maxExtraAsks;
  final List<EvidenceAsk> asks;
  final EvidenceAsk? defaultAsk;

  // Problems the pack has content for; never healthy or out of scope.
  final Set<String> namedProblems;

  NextEvidence next({
    required InferenceResult result,
    required int extraAsks,
    required bool stopped,
  }) {
    if (stopped) return const EnoughEvidence(EnoughReason.stopped);
    if (result.abstainReason == AbstainReason.outOfScope) {
      return const EnoughEvidence(EnoughReason.outOfScope);
    }
    if (extraAsks >= maxExtraAsks) {
      return const EnoughEvidence(EnoughReason.capReached);
    }
    // Below the floor there's no pair worth separating: a plain second look.
    if (result.abstainReason == AbstainReason.belowClassFloor) {
      return _orDefault();
    }
    if (!namedProblems.contains(result.top.problemId)) {
      return const EnoughEvidence(EnoughReason.notANamedProblem);
    }
    if (result.band == ConfidenceBand.verySure) {
      return const EnoughEvidence(EnoughReason.verySure);
    }
    if (result.candidates.length > 1) {
      final pair = {result.top.problemId, result.candidates[1].problemId};
      for (final ask in asks) {
        if (ask.between.length == 2 && ask.between.containsAll(pair)) {
          return AskFor(ask);
        }
      }
    }
    return _orDefault();
  }

  NextEvidence _orDefault() => switch (defaultAsk) {
    final ask? => AskFor(ask),
    null => const EnoughEvidence(EnoughReason.noAsk),
  };
}
```

- [ ] **Step 7: Write `describe_scorer.dart`**

```dart
import 'inference_result.dart';

final class DescribeSymptom {
  DescribeSymptom({
    required this.id,
    required this.part,
    required Map<String, double> scores,
  }) : scores = Map.unmodifiable(scores);

  final String id;
  final String part;

  // The candidates' scores when this picture is the closest match.
  final Map<String, double> scores;
}

final class DescribeQuestion {
  DescribeQuestion({
    required this.id,
    Map<String, double> yes = const {},
    Map<String, double> no = const {},
  }) : yes = Map.unmodifiable(yes),
       no = Map.unmodifiable(no);

  final String id;

  // Each answer multiplies the named candidates' scores; the others keep theirs.
  final Map<String, double> yes;
  final Map<String, double> no;
}

// The describe path's rules from the case's pack (describe/rules.yaml, plan §4.4).
final class DescribeRules {
  DescribeRules({
    required this.floor,
    required this.fairlySureAt,
    required List<DescribeSymptom> symptoms,
    required List<DescribeQuestion> questions,
  }) : symptoms = List.unmodifiable(symptoms),
       questions = List.unmodifiable(questions) {
    if (floor >= fairlySureAt) {
      throw ArgumentError(
        'floor ($floor) must be below fairly_sure_at ($fairlySureAt)',
      );
    }
    if (questions.isEmpty) {
      throw ArgumentError.value(questions, 'questions', 'must not be empty');
    }
  }

  final double floor;
  final double fairlySureAt;
  final List<DescribeSymptom> symptoms;
  final List<DescribeQuestion> questions;

  DescribeSymptom? symptom(String id) {
    for (final s in symptoms) {
      if (s.id == id) return s;
    }
    return null;
  }
}

// The describe path's rule scorer (plan §3.2): the matched picture's scores, multiplied
// by each yes/no answer, normalised. Its band never goes above "fairly sure" (plan §2.1
// row 12). No matching picture means no guess: it abstains (phase-2b P2b-9).
final class DescribeScorer {
  DescribeScorer({
    required this.rules,
    required this.contentVersion,
    required Set<String> candidateIds,
  }) : candidateIds = Set.unmodifiable(candidateIds);

  static const _prefix = 'describe-rules@';

  static bool isDescribed(InferenceResult result) =>
      result.modelVersion.startsWith(_prefix);

  final DescribeRules rules;
  final String contentVersion;

  // The pack's problems, without the out-of-scope class: a description is of a rice
  // plant by definition.
  final Set<String> candidateIds;

  InferenceResult score({String? symptomId, Map<String, bool> answers = const {}}) {
    final base = symptomId == null ? null : rules.symptom(symptomId)?.scores;
    var scores = {
      for (final id in candidateIds) id: base == null ? 1.0 : (base[id] ?? 0.0),
    };
    if (base != null) {
      for (final question in rules.questions) {
        final answer = answers[question.id];
        if (answer == null) continue;
        final factors = answer ? question.yes : question.no;
        scores = {
          for (final MapEntry(key: id, value: score) in scores.entries)
            id: score * (factors[id] ?? 1.0),
        };
      }
    }
    var total = scores.values.fold<double>(0, (sum, s) => sum + s);
    if (total <= 0) {
      scores = {for (final id in candidateIds) id: 1.0};
      total = candidateIds.length.toDouble();
    }
    final candidates =
        [
          for (final MapEntry(key: id, value: score) in scores.entries)
            Candidate(id, score / total),
        ]..sort((a, b) {
          final byScore = b.score.compareTo(a.score);
          return byScore != 0 ? byScore : a.problemId.compareTo(b.problemId);
        });
    final top = candidates.first;
    final abstain = top.score < rules.floor;
    return InferenceResult(
      modelVersion: '$_prefix$contentVersion',
      contentVersion: contentVersion,
      candidates: candidates,
      band: abstain
          ? ConfidenceBand.dontKnow
          : top.score >= rules.fairlySureAt
          ? ConfidenceBand.fairlySure
          : ConfidenceBand.unsure,
      abstainReason: abstain ? AbstainReason.belowClassFloor : null,
      observedSigns: const [],
      // The picture answer counts, matched or not: the contract needs at least one.
      evidenceCount: 1 + (base == null ? 0 : answers.length),
    );
  }
}
```

- [ ] **Step 8: Write `follow_up_policy.dart`**

```dart
import '../events/case_event.dart';
import '../events/case_payload.dart';
import '../events/event_codec.dart';
import '../ids.dart';
import 'calendar.dart';

// One case's follow-up, as its events say it stands.
final class FollowUpCase {
  const FollowUpCase({
    required this.caseId,
    required this.profileId,
    required this.treatmentId,
    required this.dueOn,
    required this.contentVersion,
    this.answered = false,
    this.closed = false,
  });

  final CaseId caseId;
  final ProfileId profileId;
  final String treatmentId;

  // The Asia/Dhaka calendar date, as a UTC midnight.
  final DateTime dueOn;

  // The pack the case opened with: the follow-up speaks from it (F4).
  final String contentVersion;
  final bool answered;
  final bool closed;

  bool get open => !answered && !closed;
}

final class FollowUpReminder {
  const FollowUpReminder({
    required this.caseId,
    required this.notificationId,
    required this.at,
  });

  final CaseId caseId;
  final int notificationId;
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is FollowUpReminder &&
      other.caseId == caseId &&
      other.notificationId == notificationId &&
      other.at == at;

  @override
  int get hashCode => Object.hash(caseId, notificationId, at);

  @override
  String toString() => 'FollowUpReminder($caseId #$notificationId at $at)';
}

// When a follow-up is due, and when to remind: 09:00 in Dhaka on the due day, one
// reminder two days later, then quiet (PRD §10.10; phase-2b P2b-11). Reminders are a
// projection of the events, rebuilt on every app open (plan §3.2).
abstract final class FollowUpPolicy {
  static const notifyHour = 9;
  static const reminderAfterDays = 2;

  static List<FollowUpCase> fromEvents(
    Iterable<CaseEvent> events, {
    EventCodec codec = const EventCodec(),
  }) {
    final byCase = <CaseId, List<CaseEvent>>{};
    for (final event in events) {
      (byCase[event.caseId] ??= []).add(event);
    }
    return [
      for (final MapEntry(key: caseId, value: caseEvents) in byCase.entries)
        if (_case(caseId, caseEvents, codec) case final followUp?) followUp,
    ]..sort(_byDueDate);
  }

  // Unanswered follow-ups whose day has come: the Home card (flows §10). They stay until
  // answered, even after the reminders go quiet.
  static List<FollowUpCase> due(Iterable<FollowUpCase> cases, DateTime now) {
    final today = dhakaDate(now);
    return [
      for (final c in cases)
        if (c.open && !c.dueOn.isAfter(today)) c,
    ]..sort(_byDueDate);
  }

  // What to schedule now: the due-day notification and its one reminder, each only
  // while it's still ahead (F5).
  static List<FollowUpReminder> reminders(
    Iterable<FollowUpCase> cases,
    DateTime now,
  ) => [
    for (final c in cases)
      if (c.open)
        for (final (n, days) in const [(0, 0), (1, reminderAfterDays)])
          if (_at(c.dueOn, days) case final at when at.isAfter(now))
            FollowUpReminder(
              caseId: c.caseId,
              notificationId: notificationId(c.caseId, n),
              at: at,
            ),
  ];

  // The same number for the same case every run, so a rebuild replaces a case's
  // notifications rather than adding to them (F7). FNV-1a over the case id; two per case.
  static int notificationId(CaseId caseId, int n) {
    var hash = 0x811c9dc5;
    for (final unit in caseId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return (hash & 0x3fffffff) * 2 + n;
  }

  static DateTime _at(DateTime dueOn, int days) => DateTime.utc(
    dueOn.year,
    dueOn.month,
    dueOn.day + days,
    notifyHour,
  ).subtract(dhakaOffset);

  static int _byDueDate(FollowUpCase a, FollowUpCase b) =>
      a.dueOn.compareTo(b.dueOn);

  static FollowUpCase? _case(
    CaseId caseId,
    List<CaseEvent> events,
    EventCodec codec,
  ) {
    FollowUpScheduled? scheduled;
    CaseEvent? scheduledEvent;
    var answered = false;
    var closed = false;
    for (final event in events) {
      switch (codec.decode(event)) {
        case final FollowUpScheduled payload:
          scheduled = payload;
          scheduledEvent = event;
        case OutcomeRecorded():
          answered = true;
        case CaseClosed():
          closed = true;
        default:
          break;
      }
    }
    if (scheduled == null || scheduledEvent == null) return null;
    return FollowUpCase(
      caseId: caseId,
      profileId: scheduledEvent.profileId,
      treatmentId: scheduled.treatmentId,
      dueOn: scheduled.dueOn,
      contentVersion: scheduledEvent.contentVersion,
      answered: answered,
      closed: closed,
    );
  }
}
```

- [ ] **Step 9: Add `decideCase` to `DecisionPolicy`**

In `mobile/packages/fd_domain/lib/src/decision/decision_policy.dart`, add after `decide`:

```dart
  // A case's decision over all its scored photos. A photo that is itself "not a rice
  // leaf" never joins the combination: when the newest photo is one, the case is out of
  // scope on that photo alone; otherwise only the photos of rice count (phase-2b P2b-19).
  InferenceResult decideCase(List<ScoredEvidence> evidence) {
    final eligible = [
      for (final e in evidence)
        if (modelEligible.contains(e.evidenceType)) e,
    ];
    if (eligible.isEmpty) {
      throw ArgumentError('no model-eligible evidence to decide on');
    }
    final newest = decide([eligible.last]);
    if (newest.abstainReason == AbstainReason.outOfScope) return newest;
    return decide([
      for (final e in eligible)
        if (decide([e]).abstainReason != AbstainReason.outOfScope) e,
    ]);
  }
```

- [ ] **Step 10: Give `CaseRules` the asks, the describe rules and the problem ids**

Replace `mobile/packages/fd_domain/lib/src/cases/case_rules.dart` with:

```dart
import '../decision/describe_scorer.dart';
import '../decision/evidence_policy.dart';
import '../evidence/evidence.dart';
import '../treatment/treatment.dart';

// Case rules that come from the content pack the case is pinned to.
final class CaseRules {
  factory CaseRules({
    int maxExtraAsks = farmerExtraAskCap,
    Set<EvidenceType> modelEligible = const {},
    Iterable<TreatmentTemplate> treatments = const [],
    Iterable<EvidenceAsk> asks = const [],
    EvidenceAsk? defaultAsk,
    DescribeRules? describe,
    Iterable<String> problemIds = const [],
  }) {
    if (maxExtraAsks < 0) {
      throw ArgumentError.value(maxExtraAsks, 'maxExtraAsks', 'must be >= 0');
    }
    final byProblem = <String, TreatmentTemplate>{};
    for (final treatment in treatments) {
      if (byProblem.containsKey(treatment.problemId)) {
        throw ArgumentError('two treatments for ${treatment.problemId}');
      }
      byProblem[treatment.problemId] = treatment;
    }
    // An ask for a shot the model can't score adds a step without adding certainty
    // (phase-2b P2b-4). The pack validator refuses it too.
    for (final ask in [...asks, ?defaultAsk]) {
      if (!modelEligible.contains(ask.evidenceType)) {
        throw ArgumentError(
          'ask for ${ask.evidenceType.wire}, which the model does not score',
        );
      }
    }
    // A pack may lower the cap, never raise it (PRD §10.5).
    return CaseRules._(
      maxExtraAsks < farmerExtraAskCap ? maxExtraAsks : farmerExtraAskCap,
      Set.unmodifiable(modelEligible),
      Map.unmodifiable(byProblem),
      List.unmodifiable(asks),
      defaultAsk,
      describe,
      Set.unmodifiable(problemIds),
    );
  }

  const CaseRules._(
    this.maxExtraAsks,
    this.modelEligible,
    this._treatments,
    this.asks,
    this.defaultAsk,
    this.describe,
    this.problemIds,
  );

  static const farmerExtraAskCap = 3;

  final int maxExtraAsks;

  // Evidence types the model may score, as the pack marks them (plan §3.2).
  final Set<EvidenceType> modelEligible;

  final Map<String, TreatmentTemplate> _treatments;

  // The extra photos the engine can ask for (rules/evidence_policy.yaml).
  final List<EvidenceAsk> asks;
  final EvidenceAsk? defaultAsk;

  // Null when the pack has no describe rules.
  final DescribeRules? describe;

  // The pack's problem_ids, including healthy and the out-of-scope class.
  final Set<String> problemIds;

  // The pack's treatment for a problem; null when it has none (e.g. healthy).
  TreatmentTemplate? treatmentFor(String problemId) => _treatments[problemId];

  EvidencePolicy evidencePolicy({required String outOfScopeId}) =>
      EvidencePolicy(
        maxExtraAsks: maxExtraAsks,
        asks: asks,
        defaultAsk: defaultAsk,
        namedProblems: {
          for (final id in problemIds)
            if (id != healthyProblemId && id != outOfScopeId) id,
        },
      );
}
```

In `mobile/packages/fd_domain/lib/fd_domain.dart`, add, in order:

```dart
export 'src/decision/describe_scorer.dart';
export 'src/decision/evidence_policy.dart';
export 'src/follow_up/follow_up_policy.dart';
```

- [ ] **Step 11: Run the domain tests to verify they pass**

Run: `cd mobile/packages/fd_domain && fvm dart test`
Expected: PASS: every existing test, plus the new evidence-policy, describe-scorer, follow-up-policy, `decideCase` and `CaseRules` tests.

Run: `cd mobile && fvm dart analyze packages/fd_domain`
Expected: `No issues found!`

- [ ] **Step 12: Commit**

```bash
git add mobile/packages/fd_domain
git commit -m "feat(domain): the next ask, the describe scorer and follow-up timing; non-rice photos leave a case decision"
```

### Task 4: the pack — asks, example photos, describe rules and the Phase 2b copy

The fixture pack gains its evidence asks and describe rules, the validator and builder learn them, and `fd_content` turns them into `CaseRules` and copy. Every `ui.*` string the Phase 2b screens speak joins the pack here, so each UI task only adds its `UiKeys` constants.

**Files:**
- Modify: `content/src/fasol_content/{validate,build}.py`
- Modify: `content/tests/{test_validate,test_build}.py`
- Modify: `content/packs/fixture-rice/rules/evidence_policy.yaml`
- Create: `content/packs/fixture-rice/describe/rules.yaml`
- Modify: `content/packs/fixture-rice/strings/bn.yaml`, `content/packs/fixture-rice/audio.lock`
- Modify: `mobile/packages/fd_application/lib/src/content/ports/catalogue.dart`
- Modify: `mobile/packages/fd_content/lib/src/built_pack.dart`
- Rebuild: `mobile/packages/fd_content/test/fixtures/baseline/`
- Test: `mobile/packages/fd_content/test/pack_shelf_test.dart`, `mobile/packages/fd_application/test/content/pack_copy_test.dart`

**Interfaces:**
- Consumes: Task 1's pack schemas; Task 3's `CaseRules(asks:, defaultAsk:, describe:, problemIds:)`, `EvidenceAsk`, `DescribeRules`, `DescribeSymptom`, `DescribeQuestion`.
- Produces:
  - `enum DescribeIcon { leaf, stem, panicle, wholePlant }`; `DescribePartCopy {id, nameKey, icon}`, `DescribeSymptomCopy {id, part, nameKey, imageUri}`, `DescribeQuestionCopy {id, key}`, `DescribeCopy {parts, symptoms, questions, symptomsFor(partId)}`;
  - `PackCopy(... Map<String, Uri> images = const {}, DescribeCopy? describe)`, `PackCopy.imageUri(String imageKey)`, `PackCopy.describe`;
  - the pack keys in Step 5, which Tasks 7–11 name in `UiKeys`.

- [ ] **Step 1: Write the failing validator and builder tests**

Append to `content/tests/test_validate.py`:

```python
POLICY = Path("rules") / "evidence_policy.yaml"
DESCRIBE = Path("describe") / "rules.yaml"


def test_an_ask_for_evidence_the_model_cannot_score_fails(pack):
    edit(pack / POLICY, lambda d: d["asks"][0].update(evidence_type="whole_plant"))
    assert any("whole_plant is not model-eligible" in e for e in validate_pack(pack, "dev"))


def test_an_ask_between_unknown_problems_fails(pack):
    edit(pack / POLICY, lambda d: d["asks"][0].update(between=["bacterial_leaf_blight", "rust"]))
    assert any("rust is not in pack.yaml" in e for e in validate_pack(pack, "dev"))


def test_an_ask_example_must_be_in_images_lock(pack):
    edit(pack / POLICY, lambda d: d["default_ask"].update(example_key="photo.none.1"))
    assert "images.lock: missing photo for photo.none.1" in validate_pack(pack, "dev")


def test_ask_prompts_need_text_and_audio(pack):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("ask.lesion_margin"))
    assert "strings/bn.yaml: missing text for ask.lesion_margin" in validate_pack(pack, "dev")


def test_describe_rules_are_required(pack):
    (pack / DESCRIBE).unlink()
    assert "describe/rules.yaml: missing file" in validate_pack(pack, "dev")


def test_a_symptom_for_an_unknown_part_fails(pack):
    edit(pack / DESCRIBE, lambda d: d["symptoms"][0].update(part="root"))
    assert any("names unknown part root" in e for e in validate_pack(pack, "dev"))


def test_a_part_without_symptom_pictures_fails(pack):
    edit(pack / DESCRIBE, lambda d: d["parts"].append(
        {"id": "panicle", "name_key": "describe.part.leaf", "icon": "panicle"}))
    assert "describe/rules.yaml: part panicle has no symptom pictures" in validate_pack(pack, "dev")


def test_describe_scores_name_pack_problems_only(pack):
    edit(pack / DESCRIBE, lambda d: d["symptoms"][0]["scores"].update(not_rice_leaf=0.1))
    assert any(
        "scores not_rice_leaf, which is not a describable problem" in e
        for e in validate_pack(pack, "dev")
    )


def test_describe_floor_sits_below_fairly_sure(pack):
    edit(pack / DESCRIBE, lambda d: d.update(floor=0.7))
    assert "describe/rules.yaml: floor must be below fairly_sure_at" in validate_pack(pack, "dev")


def test_describe_asks_three_to_five_questions(pack):
    edit(pack / DESCRIBE, lambda d: d.update(questions=d["questions"][:2]))
    assert any("describe/rules.yaml: questions" in e for e in validate_pack(pack, "dev"))


def test_none_is_reserved_for_no_matching_picture(pack):
    edit(pack / DESCRIBE, lambda d: d["symptoms"][0].update(id="none"))
    assert any("'none' is reserved" in e for e in validate_pack(pack, "dev"))
```

In `content/tests/test_build.py`, replace the `assert out["evidence_policy"] == {...}` in `test_builds_rules_copy_and_locations_into_one_file` with:

```python
    lock = yaml.safe_load((pack / "images.lock").read_text(encoding="utf-8"))
    policy = out["evidence_policy"]
    assert policy["model_eligible"] == ["leaf_closeup", "lesion_margin"]
    assert policy["max_extra_asks"] == 3
    [margin] = policy["asks"]
    assert margin["between"] == ["bacterial_leaf_blight", "brown_spot"]
    assert margin["example"]["file"] == f"images/{lock['photo.blb.2']['sha256']}.jpg"
    assert (dest / margin["example"]["file"]).is_file()
    assert policy["default_ask"]["example"]["key"] == "photo.blb.1"
```

and append:

```python
def test_builds_the_describe_rules_with_their_pictures(pack, tmp_path):
    dest = build_pack(pack, "dev", tmp_path / "out")
    describe = built(dest)["describe"]
    lock = yaml.safe_load((pack / "images.lock").read_text(encoding="utf-8"))

    assert [p["id"] for p in describe["parts"]] == ["leaf", "whole_plant"]
    stunted = next(s for s in describe["symptoms"] if s["id"] == "stunted")
    assert stunted["image"]["file"] == f"images/{lock['photo.tungro.1']['sha256']}.jpg"
    assert (dest / stunted["image"]["file"]).is_file()
    assert [q["id"] for q in describe["questions"]] == [
        "spread_fast",
        "neighbours_affected",
        "rain_or_flood",
    ]
```

- [ ] **Step 2: Write the fixture pack's asks and describe rules**

Replace `content/packs/fixture-rice/rules/evidence_policy.yaml` with:

```yaml
model_eligible: [leaf_closeup, lesion_margin]
max_extra_asks: 3
# The shot that best separates two look-alikes, with a picture of it (plan §3.2 step 4).
asks:
  - between: [bacterial_leaf_blight, brown_spot]
    evidence_type: lesion_margin
    prompt_key: ask.lesion_margin
    example_key: photo.blb.2
# A plain second look, for any other pair and for an answer below the floor.
default_ask:
  evidence_type: leaf_closeup
  prompt_key: ask.leaf_closeup
  example_key: photo.blb.1
```

Create `content/packs/fixture-rice/describe/rules.yaml`:

```yaml
# Fixture rules for the describe path (plan §4.4; phase-2b decision P2b-9). Not
# agronomist-reviewed: A3 replaces them before any farmer build. The pictures reuse the
# Gallery's development photos.
floor: 0.5
fairly_sure_at: 0.65
parts:
  - {id: leaf, name_key: describe.part.leaf, icon: leaf}
  - {id: whole_plant, name_key: describe.part.whole_plant, icon: whole_plant}
symptoms:
  - id: margin_streaks
    part: leaf
    name_key: describe.symptom.margin_streaks
    image_key: photo.blb.1
    scores: {bacterial_leaf_blight: 0.6, brown_spot: 0.15, tungro: 0.15, healthy: 0.1}
  - id: brown_spots
    part: leaf
    name_key: describe.symptom.brown_spots
    image_key: photo.brown_spot.1
    scores: {brown_spot: 0.6, bacterial_leaf_blight: 0.2, tungro: 0.1, healthy: 0.1}
  - id: yellow_orange
    part: leaf
    name_key: describe.symptom.yellow_orange
    image_key: photo.tungro.1
    scores: {tungro: 0.6, bacterial_leaf_blight: 0.15, brown_spot: 0.15, healthy: 0.1}
  - id: stunted
    part: whole_plant
    name_key: describe.symptom.stunted
    image_key: photo.tungro.1
    scores: {tungro: 0.7, bacterial_leaf_blight: 0.1, brown_spot: 0.1, healthy: 0.1}
questions:
  - id: spread_fast
    key: describe.q.spread_fast
    "yes": {bacterial_leaf_blight: 1.5, tungro: 1.3}
    "no": {brown_spot: 1.3, healthy: 1.2}
  - id: neighbours_affected
    key: describe.q.neighbours_affected
    "yes": {bacterial_leaf_blight: 1.3, tungro: 1.5, brown_spot: 1.2}
    "no": {healthy: 1.5}
  - id: rain_or_flood
    key: describe.q.rain_or_flood
    "yes": {bacterial_leaf_blight: 1.6}
    "no": {brown_spot: 1.2}
```

- [ ] **Step 3: Run the content tests to verify they fail**

Run: `cd content && uv run pytest -q`
Expected: FAIL. `test_fixture_pack_is_valid_for_dev` reports missing text and audio for `ask.lesion_margin` and the `describe.*` keys, and the new tests fail on the missing checks.

- [ ] **Step 4: Teach the validator and the builder**

In `content/src/fasol_content/validate.py`:

1. Add `OUT_OF_SCOPE_ID = "not_rice_leaf"` and `NO_MATCHING_PICTURE = "none"  # ContextAnswered.noSymptom in fd_domain` below `NO_PROBLEM_FILE_NEEDED`.
2. In `validate_pack`, load the describe rules beside the policy, schema-check them, and run the new checks:

```python
    describe, describe_error = _load_optional(
        pack_dir / "describe" / "rules.yaml", "describe/rules.yaml"
    )
```

   add `describe_error` to the tuple of load errors; after the `images` schema check add

```python
    if describe is not None:
        errors += _schema_errors("describe-rules", describe, "describe/rules.yaml")
```

   and after `errors += _check_gallery(...)`:

```python
    errors += _check_asks(pack, policy)
    errors += _check_describe(pack, describe)
    gallery = {key for problem in problems.values() for key in problem.get("gallery_keys", [])}
    errors += _check_other_images(pack_dir, _ask_and_describe_images(policy, describe), gallery, images or {}, flavor)
    keys = _referenced_keys(problems, treatments, locations, policy, describe)
```

   (replacing the existing `keys = _referenced_keys(problems, treatments, locations)` line).

3. Move the per-photo checks out of `_check_gallery` into a helper both use. In `_check_gallery`, the loop body after `owner[key] = name` becomes `errors += _check_image(pack_dir, key, images, flavor)`; add:

```python
def _check_image(pack_dir: Path, key: str, images: dict, flavor: str) -> list[str]:
    entry = images.get(key)
    if entry is None:
        return [f"images.lock: missing photo for {key}"]
    if entry["source"] != IMAGE_PLACEHOLDER_SOURCE:
        return []
    errors = []
    if flavor == "prod":
        errors.append(f"images.lock: {key} is a web-placeholder (not allowed in prod)")
    file = pack_dir / entry["file"]
    if not file.is_file():
        return [*errors, f"images.lock: {key}: {entry['file']} is missing"]
    data = file.read_bytes()
    if hashlib.sha256(data).hexdigest() != entry["sha256"]:
        errors.append(f"images.lock: {key}: {entry['file']} has a different sha256")
    elif len(data) > MAX_PHOTO_BYTES:
        errors.append(f"images.lock: {key}: {entry['file']} is over 200 KB")
    return errors


def _asks(policy: dict) -> list[dict]:
    return [*policy.get("asks", []), *([policy["default_ask"]] if "default_ask" in policy else [])]


def _ask_and_describe_images(policy: dict, describe: dict) -> list[str]:
    return [ask["example_key"] for ask in _asks(policy)] + [
        symptom["image_key"] for symptom in describe["symptoms"]
    ]


# Photos the Gallery already checked aren't checked twice (one error per photo).
def _check_other_images(
    pack_dir: Path, keys: list[str], gallery: set[str], images: dict, flavor: str
) -> list[str]:
    errors, seen = [], set(gallery)
    for key in keys:
        if key not in seen:
            seen.add(key)
            errors += _check_image(pack_dir, key, images, flavor)
    return errors


def _check_asks(pack: dict, policy: dict) -> list[str]:
    errors = []
    eligible = set(policy["model_eligible"])
    for number, ask in enumerate(_asks(policy), start=1):
        where = (
            f"rules/evidence_policy.yaml: ask {number}"
            if "between" in ask
            else "rules/evidence_policy.yaml: default_ask"
        )
        # Asking for a shot the model can't score adds a step without adding certainty.
        if ask["evidence_type"] not in eligible:
            errors.append(f"{where}: {ask['evidence_type']} is not model-eligible")
        errors += [
            f"{where}: {pid} is not in pack.yaml"
            for pid in ask.get("between", [])
            if pid not in pack["problem_ids"]
        ]
    return errors


def _check_describe(pack: dict, describe: dict) -> list[str]:
    where = "describe/rules.yaml"
    errors = []
    if describe["floor"] >= describe["fairly_sure_at"]:
        errors.append(f"{where}: floor must be below fairly_sure_at")
    describable = set(pack["problem_ids"]) - {OUT_OF_SCOPE_ID}
    parts = {part["id"] for part in describe["parts"]}
    for part in sorted(parts - {symptom["part"] for symptom in describe["symptoms"]}):
        errors.append(f"{where}: part {part} has no symptom pictures")
    for symptom in describe["symptoms"]:
        if symptom["id"] == NO_MATCHING_PICTURE:
            errors.append(f"{where}: symptom id 'none' is reserved for no matching picture")
        if symptom["part"] not in parts:
            errors.append(f"{where}: symptom {symptom['id']} names unknown part {symptom['part']}")
        errors += [
            f"{where}: symptom {symptom['id']} scores {pid}, which is not a describable problem"
            for pid in sorted(set(symptom["scores"]) - describable)
        ]
    for question in describe["questions"]:
        for answer in ("yes", "no"):
            errors += [
                f"{where}: question {question['id']} {answer} names {pid}, "
                "which is not a describable problem"
                for pid in sorted(set(question.get(answer, {})) - describable)
            ]
    return errors
```

4. `_referenced_keys` takes the policy and the describe rules too; add at its end, before `return keys`:

```python
    keys.update(ask["prompt_key"] for ask in _asks(policy))
    keys.update(part["name_key"] for part in describe["parts"])
    keys.update(symptom["name_key"] for symptom in describe["symptoms"])
    keys.update(question["key"] for question in describe["questions"])
```

   and change its signature to `def _referenced_keys(problems: dict, treatments: dict, locations: dict, policy: dict, describe: dict) -> set[str]:`.

In `content/src/fasol_content/build.py`, before `built = {`:

```python
    policy = _load(pack_dir / "rules" / "evidence_policy.yaml")
    for ask in [*policy.get("asks", []), *([policy["default_ask"]] if "default_ask" in policy else [])]:
        key = ask["example_key"]
        if photo := _photo(key, images_lock[key], pack_dir, image_dir, dest, problems):
            ask["example"] = photo
    describe = _load(pack_dir / "describe" / "rules.yaml")
    for symptom in describe["symptoms"]:
        key = symptom["image_key"]
        if photo := _photo(key, images_lock[key], pack_dir, image_dir, dest, problems):
            symptom["image"] = photo
```

Move the existing `if problems: shutil.rmtree(dest); raise BuildError(problems)` below this block, so a missing example photo also stops the build. In `built`, `"evidence_policy": policy,` replaces the inline load, and add `"describe": describe,` after it.

- [ ] **Step 5: Add the Phase 2b copy**

Run this from the repo root. It appends each string to `strings/bn.yaml` and a TTS placeholder for it to `audio.lock` (P1b-7), and refuses a key that's already there:

```bash
python3 - <<'EOF'
import json
from pathlib import Path

import yaml

PACK = Path("content/packs/fixture-rice")
COPY = {
    # The engine's asks (rules/evidence_policy.yaml).
    "ask.lesion_margin": "দাগের কিনারা কাছ থেকে দেখান, যেখানে সবুজ অংশ আর দাগ মিলেছে",
    "ask.leaf_closeup": "আরেকটি আক্রান্ত পাতা কাছ থেকে দেখান",
    # The describe path (describe/rules.yaml).
    "describe.part.leaf": "পাতা",
    "describe.part.whole_plant": "পুরো গাছ",
    "describe.symptom.margin_streaks": "পাতার কিনারা থেকে হলদে-সাদা দাগ",
    "describe.symptom.brown_spots": "পাতায় ছোট বাদামি গোল দাগ",
    "describe.symptom.yellow_orange": "পাতা হলুদ-কমলা হয়ে গেছে",
    "describe.symptom.stunted": "গাছ খাটো, কুশি কম",
    "describe.q.spread_fast": "রোগটা কি কয়েক দিনের মধ্যে দ্রুত ছড়িয়েছে?",
    "describe.q.neighbours_affected": "পাশের গাছগুলোতেও কি একই রকম দেখা যাচ্ছে?",
    "describe.q.rain_or_flood": "গত কয়েক দিনে কি ঝড়-বৃষ্টি হয়েছে, বা জমিতে বেশি পানি জমেছে?",
    # Task 7: the evidence loop and incidence.
    "ui.provisional.first_look": "প্রথম দেখায় মনে হচ্ছে",
    "ui.ask.one_more": "আরেকটা ছবি পেলে আরও নিশ্চিত হতে পারি",
    "ui.ask.example": "এমন একটা ছবি",
    "ui.ask.take": "এই ছবিটা তুলুন",
    "ui.ask.enough": "থাক, এখনই বলুন",
    "ui.ask.certainty": "কতটা নিশ্চিত",
    "ui.incidence.intro": "আরও তিন-চারটি গাছ দেখান, তাহলে বলতে পারব কতদূর ছড়িয়েছে।",
    "ui.incidence.plant_1": "প্রথম গাছ: এতেও কি একই দাগ আছে?",
    "ui.incidence.plant_2": "দ্বিতীয় গাছ: এতেও কি একই দাগ আছে?",
    "ui.incidence.plant_3": "তৃতীয় গাছ: এতেও কি একই দাগ আছে?",
    "ui.incidence.plant_4": "চতুর্থ গাছ: এতেও কি একই দাগ আছে?",
    "ui.incidence.yes": "হ্যাঁ, আছে",
    "ui.incidence.no": "না, নেই",
    "ui.incidence.done": "তিনটাই যথেষ্ট",
    "ui.incidence.skip": "গাছ দেখাব না",
    "ui.incidence.0_of_3": "আপনার দেখানো ৩টি গাছের কোনোটিতে রোগ নেই।",
    "ui.incidence.1_of_3": "আপনার দেখানো ৩টি গাছের ১টিতে রোগ আছে।",
    "ui.incidence.2_of_3": "আপনার দেখানো ৩টি গাছের ২টিতে রোগ আছে — ছড়াচ্ছে।",
    "ui.incidence.3_of_3": "আপনার দেখানো ৩টি গাছের সবকটিতে রোগ আছে — ছড়াচ্ছে।",
    "ui.incidence.0_of_4": "আপনার দেখানো ৪টি গাছের কোনোটিতে রোগ নেই।",
    "ui.incidence.1_of_4": "আপনার দেখানো ৪টি গাছের ১টিতে রোগ আছে।",
    "ui.incidence.2_of_4": "আপনার দেখানো ৪টি গাছের ২টিতে রোগ আছে — ছড়াচ্ছে।",
    "ui.incidence.3_of_4": "আপনার দেখানো ৪টি গাছের ৩টিতে রোগ আছে — ছড়াচ্ছে।",
    "ui.incidence.4_of_4": "আপনার দেখানো ৪টি গাছের সবকটিতে রোগ আছে — ছড়াচ্ছে।",
    "ui.urgency.spreading": "ছড়াচ্ছে — আজই কাজ শুরু করুন",
    "ui.urgency.some_plants": "কিছু গাছে আছে — তাড়াতাড়ি কাজ শুরু করুন",
    "ui.urgency.not_spreading": "এখনো ছড়ায়নি — নজর রাখুন",
    "ui.urgency.monitor": "কতদূর ছড়িয়েছে জানি না — জমিতে নজর রাখুন",
    "ui.result.widespread": "কতদূর ছড়িয়েছে",
    "ui.result.provisional": "এখন পর্যন্ত এটাই আমার সবচেয়ে ভালো ধারণা",
    # Task 8: unsure, out of scope, the dispute.
    "ui.unsure.what_to_ask": "ছবিটা একজন মানুষকে দেখিয়ে জিজ্ঞেস করুন এটা কোন রোগ।",
    "ui.unsure.one_more_photo": "আরেকটা ছবি তুলুন",
    "ui.oos.other_crop": "অন্য ফসল",
    "ui.oos.only_rice": "এই অ্যাপ এখন শুধু ধান চেনে। অন্য ফসলের জন্য কল সেন্টারে কথা বলুন।",
    "ui.oos.second": "দুবার ছবিতে ধানের পাতা পাইনি। চলুন একজন মানুষের সাথে কথা বলি।",
    "ui.result.not_right": "এটা ঠিক না",
    "ui.dispute.noted": "আপনার কথা লেখা হলো। এখনই একজন মানুষের সাথে কথা বলতে পারেন।",
    "ui.dispute.new_photo": "নতুন করে ছবি তুলুন",
    # Task 9: the Diagnose entry and the describe path.
    "ui.start.question": "কীভাবে দেখাবেন?",
    "ui.start.photo": "পাতার ছবি তুলুন",
    "ui.start.describe": "ছবি ছাড়া প্রশ্নের উত্তর দিন",
    "ui.describe.part": "গাছের কোন অংশে সমস্যা?",
    "ui.describe.symptom": "কোনটার মতো দেখাচ্ছে?",
    "ui.describe.none": "এর কোনোটার মতো না",
    "ui.describe.yes": "হ্যাঁ",
    "ui.describe.no": "না",
    "ui.describe.lower_ceiling": "ছবি ছাড়া আমি পুরো নিশ্চিত হতে পারি না। একজন মানুষকে জিজ্ঞেস করা ভালো।",
    "ui.capture.denied_describe": "ক্যামেরা ছাড়া আমি গাছ দেখতে পারব না। তবে কয়েকটা প্রশ্নের উত্তর দিলে বলতে পারি কী হতে পারে।",
    # Task 10: the follow-up.
    "ui.follow_up.question": "আপনার ধান এখন কেমন আছে?",
    "ui.follow_up.resolved": "ভালো হয়েছে",
    "ui.follow_up.improving": "ভালো হচ্ছে",
    "ui.follow_up.no_change": "একই আছে",
    "ui.follow_up.worse": "খারাপ হয়েছে",
    "ui.follow_up.will_remind": "কয়েক দিন পরে জানতে চাইব আপনার ধান কেমন আছে। মনে করিয়ে দেওয়ার অনুমতি দিন।",
    "ui.outcome.resolved": "খুব ভালো! আপনার জমির খাতায় লেখা হলো।",
    "ui.outcome.improving": "ভালো খবর। কাজগুলো চালিয়ে যান। খারাপ হলে একজন মানুষের সাথে কথা বলুন।",
    "ui.outcome.no_change": "একটা নতুন ছবি দেখান, আবার দেখি।",
    "ui.outcome.worse": "খারাপ হয়ে থাকলে এখনই একজন মানুষের সাথে কথা বলুন।",
    "ui.home.follow_up_due": "আপনার ধান কেমন আছে, জানান",
    # Task 11: the notification itself.
    "ui.notify.title": "আপনার ধান কেমন আছে?",
    "ui.notify.body": "চাপ দিয়ে জানান",
    "ui.notify.channel": "ধানের খোঁজ মনে করানো",
}
strings = yaml.safe_load((PACK / "strings/bn.yaml").read_text(encoding="utf-8"))
audio = yaml.safe_load((PACK / "audio.lock").read_text(encoding="utf-8"))["bn"]
clash = sorted(set(COPY) & (set(strings) | set(audio)))
assert not clash, f"already in the pack: {clash}"
with (PACK / "strings/bn.yaml").open("a", encoding="utf-8") as f:
    for key, text in COPY.items():
        f.write(f"{key}: {json.dumps(text, ensure_ascii=False)}\n")
with (PACK / "audio.lock").open("a", encoding="utf-8") as f:
    for key in COPY:
        f.write(f"  {key}: *tts\n")
print(f"added {len(COPY)} keys")
EOF
```

Expected: `added 73 keys`. `audio.lock` ends with the `bn:` mapping, so the appended lines join it.

- [ ] **Step 6: Run the content tests to verify they pass**

Run: `cd content && uv run pytest -q && uv run fasol-content validate packs/fixture-rice --flavor dev`
Expected: PASS, then no errors.

Run: `cd content && uv run fasol-content validate packs/fixture-rice --flavor prod`
Expected: exit 1. The errors include the `tts-placeholder` audio and the `web-placeholder` photos, as before, and no new kind of error.

- [ ] **Step 7: Write the failing runtime tests**

Append to `mobile/packages/fd_content/test/pack_shelf_test.dart`'s `main()`:

```dart
  test('rules carry the asks, the describe rules and the problem ids', () async {
    final rules = (await PackAgronomyRules(shelf).forVersion(baselineVersion))!;

    final margin = rules.asks.single;
    expect(margin.between, {'bacterial_leaf_blight', 'brown_spot'});
    expect(margin.evidenceType, EvidenceType.lesionMargin);
    expect(rules.defaultAsk!.evidenceType, EvidenceType.leafCloseup);
    expect(
      [for (final q in rules.describe!.questions) q.id],
      ['spread_fast', 'neighbours_affected', 'rain_or_flood'],
    );
    expect(rules.describe!.symptom('stunted')!.part, 'whole_plant');
    expect(rules.problemIds, containsAll(['bacterial_leaf_blight', 'healthy', 'not_rice_leaf']));
  });

  test("copy has each ask's example photo and the describe pictures", () async {
    final copy = await copyOf(shelf);
    final rules = (await PackAgronomyRules(shelf).forVersion(baselineVersion))!;

    final example = copy.imageUri(rules.asks.single.exampleKey)!;
    expect(File.fromUri(example).existsSync(), isTrue);
    final describe = copy.describe!;
    expect([for (final p in describe.parts) p.icon], [DescribeIcon.leaf, DescribeIcon.wholePlant]);
    expect(
      [for (final s in describe.symptomsFor('leaf')) s.id],
      ['margin_streaks', 'brown_spots', 'yellow_orange'],
    );
    expect(File.fromUri(describe.symptomsFor('whole_plant').single.imageUri).existsSync(), isTrue);
    expect(copy.line('ask.lesion_margin'), isNotNull);
  });

  test('a pack from before Phase 2b has no asks and no describe path', () async {
    final older = await variant(
      (pack) => {
        ...pack,
        'evidence_policy': {
          'model_eligible': ['leaf_closeup'],
          'max_extra_asks': 3,
        },
      }..remove('describe'),
    );
    final olderShelf = await PackShelf.open([older], appVersion: '0.1.0');

    final rules = (await PackAgronomyRules(olderShelf).forVersion(baselineVersion))!;
    expect(rules.asks, isEmpty);
    expect(rules.defaultAsk, isNull);
    expect(rules.describe, isNull);
    expect((await copyOf(olderShelf)).describe, isNull);
  });
```

Append to `mobile/packages/fd_application/test/content/pack_copy_test.dart`'s `main()`:

```dart
  test('pack images are found by key, and describe symptoms by part', () {
    final describe = DescribeCopy(
      parts: const [
        DescribePartCopy(id: 'leaf', nameKey: 'describe.part.leaf', icon: DescribeIcon.leaf),
        DescribePartCopy(id: 'whole_plant', nameKey: 'describe.part.whole_plant', icon: DescribeIcon.wholePlant),
      ],
      symptoms: [
        DescribeSymptomCopy(id: 'brown_spots', part: 'leaf', nameKey: 'describe.symptom.brown_spots', imageUri: Uri.parse('asset:a.jpg')),
        DescribeSymptomCopy(id: 'stunted', part: 'whole_plant', nameKey: 'describe.symptom.stunted', imageUri: Uri.parse('asset:b.jpg')),
      ],
      questions: const [DescribeQuestionCopy(id: 'spread_fast', key: 'describe.q.spread_fast')],
    );
    final copy = PackCopy(
      contentVersion: 'p@1.0.0',
      language: 'bn',
      callCentre: null,
      districts: const [],
      lines: const {},
      problems: const {},
      images: {'photo.blb.1': Uri.parse('asset:blb-1.jpg')},
      describe: describe,
    );

    expect(copy.imageUri('photo.blb.1'), Uri.parse('asset:blb-1.jpg'));
    expect(copy.imageUri('photo.none'), isNull);
    expect([for (final s in copy.describe!.symptomsFor('leaf')) s.id], ['brown_spots']);
    expect(DescribeIcon.fromWire('whole_plant'), DescribeIcon.wholePlant);
  });
```

Run: `cd mobile && fvm flutter test packages/fd_content packages/fd_application/test/content`
Expected: FAIL to compile: `DescribeCopy`, `imageUri` and `rules.asks` aren't defined.

- [ ] **Step 8: Give `PackCopy` the images and the describe copy**

In `mobile/packages/fd_application/lib/src/content/ports/catalogue.dart`, add above `PackCopy`:

```dart
enum DescribeIcon {
  leaf('leaf'),
  stem('stem'),
  panicle('panicle'),
  wholePlant('whole_plant');

  const DescribeIcon(this.wire);

  final String wire;

  static DescribeIcon fromWire(String wire) => values.firstWhere(
    (icon) => icon.wire == wire,
    orElse: () => throw FormatException('unknown describe icon: $wire'),
  );
}

// The describe path's pictures and words (describe/rules.yaml); its scores are rules,
// in CaseRules.describe.
final class DescribePartCopy {
  const DescribePartCopy({required this.id, required this.nameKey, required this.icon});

  final String id;
  final String nameKey;
  final DescribeIcon icon;
}

final class DescribeSymptomCopy {
  const DescribeSymptomCopy({
    required this.id,
    required this.part,
    required this.nameKey,
    required this.imageUri,
  });

  final String id;
  final String part;
  final String nameKey;
  final Uri imageUri;
}

final class DescribeQuestionCopy {
  const DescribeQuestionCopy({required this.id, required this.key});

  final String id;
  final String key;
}

final class DescribeCopy {
  DescribeCopy({
    required List<DescribePartCopy> parts,
    required List<DescribeSymptomCopy> symptoms,
    required List<DescribeQuestionCopy> questions,
  }) : parts = List.unmodifiable(parts),
       symptoms = List.unmodifiable(symptoms),
       questions = List.unmodifiable(questions);

  final List<DescribePartCopy> parts;
  final List<DescribeSymptomCopy> symptoms;
  final List<DescribeQuestionCopy> questions;

  List<DescribeSymptomCopy> symptomsFor(String partId) => [
    for (final s in symptoms)
      if (s.part == partId) s,
  ];
}
```

In `PackCopy`, the constructor gains `Map<String, Uri> images = const {}` and `this.describe`, stored as `_images = Map.unmodifiable(images)`; add the fields and a lookup after `problem()`:

```dart
  // Every photo the pack names, by its images.lock key: Gallery photos, the asks'
  // examples and the describe pictures.
  final Map<String, Uri> _images;

  // Null in a pack from before Phase 2b.
  final DescribeCopy? describe;

  Uri? imageUri(String imageKey) => _images[imageKey];
```

- [ ] **Step 9: Parse the asks and describe rules in `BuiltPack`**

In `mobile/packages/fd_content/lib/src/built_pack.dart`, `BuiltPack._` takes `required Map<String, Uri> images` and `required DescribeCopy? describe` (stored as `_images` and `_describe`) and `copy()` passes `images: _images, describe: _describe` to `PackCopy`. Rewrite `parse` so it collects the photos first:

```dart
  factory BuiltPack.parse(Map<String, Object?> json, PackSource source) {
    if (json['format'] != format) {
      throw FormatException('unsupported pack format: ${json['format']}');
    }
    final policy = _map(json['evidence_policy']);
    final problems = _map(json['problems']);
    final describe = json['describe'] == null ? null : _map(json['describe']);
    final images = <String, Uri>{};
    void keep(Object? photo) {
      if (photo == null) return;
      final p = _map(photo);
      images[p['key']! as String] = source.imageUri(p['file']! as String);
    }

    for (final p in problems.values) {
      ((_map(p)['gallery'] as List?) ?? const []).forEach(keep);
    }
    final askJson = [
      ...((policy['asks'] as List?) ?? const []),
      ?policy['default_ask'],
    ];
    for (final a in askJson) {
      keep(_map(a)['example']);
    }
    for (final s in describe == null ? const [] : _list(describe['symptoms'])) {
      keep(_map(s)['image']);
    }
    return BuiltPack._(
      contentVersion: json['content_version']! as String,
      packId: json['id']! as String,
      version: json['version']! as String,
      minAppVersion: json['min_app_version']! as String,
      rules: CaseRules(
        maxExtraAsks: policy['max_extra_asks']! as int,
        modelEligible: {
          for (final wire in _strings(policy['model_eligible']))
            EvidenceType.fromWire(wire),
        },
        treatments: [
          for (final t in _map(json['treatments']).values) _treatment(_map(t)),
        ],
        asks: [for (final a in (policy['asks'] as List?) ?? const []) _ask(_map(a))],
        defaultAsk: policy['default_ask'] == null ? null : _ask(_map(policy['default_ask'])),
        describe: describe == null ? null : _describeRules(describe),
        problemIds: _strings(json['problem_ids']),
      ),
      callCentre: json['call_centre'] as String?,
      districts: [
        for (final d in _list(json['locations']))
          _place(_map(d), const ['upazilas', 'unions']),
      ],
      problems: {
        for (final MapEntry(key: id, value: p) in problems.entries)
          id: _problem(id, _map(p), source),
      },
      lines: {
        for (final MapEntry(key: language, value: entries) in _map(
          json['strings'],
        ).entries)
          language: {
            for (final MapEntry(key: key, value: entry) in _map(
              entries,
            ).entries)
              key: _line(key, _map(entry), source),
          },
      },
      images: images,
      describe: describe == null ? null : _describeCopy(describe, source),
    );
  }
```

and add the helpers beside `_treatment`:

```dart
  static EvidenceAsk _ask(Map<String, Object?> a) => EvidenceAsk(
    evidenceType: EvidenceType.fromWire(a['evidence_type']! as String),
    promptKey: a['prompt_key']! as String,
    exampleKey: a['example_key']! as String,
    between: a['between'] == null ? const {} : _strings(a['between']).toSet(),
  );

  static DescribeRules _describeRules(Map<String, Object?> d) => DescribeRules(
    floor: (d['floor']! as num).toDouble(),
    fairlySureAt: (d['fairly_sure_at']! as num).toDouble(),
    symptoms: [
      for (final s in _list(d['symptoms']))
        DescribeSymptom(
          id: _map(s)['id']! as String,
          part: _map(s)['part']! as String,
          scores: _numbers(_map(s)['scores']),
        ),
    ],
    questions: [
      for (final q in _list(d['questions']))
        DescribeQuestion(
          id: _map(q)['id']! as String,
          yes: _numbers(_map(q)['yes']),
          no: _numbers(_map(q)['no']),
        ),
    ],
  );

  static DescribeCopy _describeCopy(Map<String, Object?> d, PackSource source) =>
      DescribeCopy(
        parts: [
          for (final p in _list(d['parts']))
            DescribePartCopy(
              id: _map(p)['id']! as String,
              nameKey: _map(p)['name_key']! as String,
              icon: DescribeIcon.fromWire(_map(p)['icon']! as String),
            ),
        ],
        symptoms: [
          for (final s in _list(d['symptoms']))
            DescribeSymptomCopy(
              id: _map(s)['id']! as String,
              part: _map(s)['part']! as String,
              nameKey: _map(s)['name_key']! as String,
              imageUri: source.imageUri(_map(_map(s)['image'])['file']! as String),
            ),
        ],
        questions: [
          for (final q in _list(d['questions']))
            DescribeQuestionCopy(
              id: _map(q)['id']! as String,
              key: _map(q)['key']! as String,
            ),
        ],
      );

  static Map<String, double> _numbers(Object? value) => {
    for (final MapEntry(:key, :value) in ((value as Map?) ?? const {}).entries)
      key as String: (value as num).toDouble(),
  };
```

- [ ] **Step 10: Rebuild the test baseline and the app's baseline**

```bash
cd content && uv run fasol-content build packs/fixture-rice --flavor dev --dest ../mobile/packages/fd_content/test/fixtures/baseline && cd .. && make pack
```

Expected: both finish without errors. The baseline's `pack.json` now has `evidence_policy.asks`, `default_ask` and `describe`; its `images/` folder is unchanged (the asks and describe pictures reuse the Gallery's photos).

- [ ] **Step 11: Run the tests to verify they pass**

Run: `cd mobile && fvm flutter test packages/fd_content packages/fd_application apps/farmer_app/test/pack_has_every_ui_key_test.dart`
Expected: PASS.

Run: `cd mobile && fvm dart analyze`
Expected: `No issues found!`

- [ ] **Step 12: Commit**

```bash
git add content mobile/packages/fd_application/lib/src/content mobile/packages/fd_application/test/content mobile/packages/fd_content
git commit -m "feat(content): the pack's extra-photo asks, describe rules and Phase 2b copy"
```

### Task 5: find events by type across cases

The follow-up projection needs every `follow_up_scheduled`, `outcome_recorded` and `case_closed` on the device. The port, its in-memory fake, the drift adapter and the shared contract change together, so every implementation keeps compiling and passing the same test.

**Files:**
- Modify: `mobile/packages/fd_application/lib/src/cases/ports/case_event_store.dart`
- Modify: `mobile/packages/fd_application/lib/src/testing/in_memory.dart`
- Modify: `mobile/packages/fd_data/lib/src/db/drift_case_event_store.dart`
- Modify: `mobile/packages/fd_port_contracts/lib/src/case_event_store_contract.dart`

**Interfaces:**
- Consumes (Task 2): `FollowUpScheduled`, `CaseClosed`.
- Produces: `CaseEventStore.eventsOfTypes(Set<CaseEventType> types) → Future<List<CaseEvent>>`, in projection order across every case.

- [ ] **Step 1: Write the failing contract tests**

In `mobile/packages/fd_port_contracts/lib/src/case_event_store_contract.dart`, add below `_leaf`:

```dart
final _followUp = FollowUpScheduled(
  treatmentId: 'blb_standard',
  dueOn: DateTime.utc(2026, 10, 1),
);
const _closed = CaseClosed();
```

and inside the contract's `group`:

```dart
    test('eventsOfTypes finds those types in every case, in device_seq order', () async {
      await store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _followUp),
      ]);
      await store.append([
        contractDraft(contractCaseB, _opened),
        contractDraft(contractCaseB, _followUp),
        contractDraft(contractCaseB, _closed),
      ]);

      final events = await store.eventsOfTypes({
        CaseEventType.followUpScheduled,
        CaseEventType.caseClosed,
      });

      expect(
        [for (final e in events) (e.caseId, e.type, e.deviceSeq)],
        [
          (contractCaseA, CaseEventType.followUpScheduled, 2),
          (contractCaseB, CaseEventType.followUpScheduled, 4),
          (contractCaseB, CaseEventType.caseClosed, 5),
        ],
      );
      expect(events.first.payload, _followUp.toJson());
    });

    test('eventsOfTypes with no types finds nothing', () async {
      await store.append([contractDraft(contractCaseA, _opened)]);

      expect(await store.eventsOfTypes({}), isEmpty);
    });
```

- [ ] **Step 2: Run them to verify they fail**

Run: `cd mobile && fvm flutter test packages/fd_port_contracts packages/fd_data/test/db/drift_case_event_store_test.dart`
Expected: FAIL to compile: `eventsOfTypes` isn't defined on `CaseEventStore`.

- [ ] **Step 3: Add the port method and the fake**

In `case_event_store.dart`, add to `CaseEventStore`:

```dart
  // Events of these types from every case, in projection order: the follow-up
  // projection's input (plan §3.2; phase-2b decision P2b-16).
  Future<List<CaseEvent>> eventsOfTypes(Set<CaseEventType> types);
```

In `in_memory.dart`, add to `InMemoryCaseEventStore` after `eventsFor`:

```dart
  @override
  Future<List<CaseEvent>> eventsOfTypes(Set<CaseEventType> types) async =>
      orderForProjection(
        [
          for (final e in _events)
            if (types.contains(e.type)) e,
        ],
        (e) => EventOrderKey(
          eventId: e.eventId,
          deviceSeq: e.deviceSeq,
          serverSeq: _serverSeqs[e.eventId],
        ),
      );
```

- [ ] **Step 4: Implement it in drift**

In `drift_case_event_store.dart`, replace `eventsFor` with a shared reader and the two queries:

```dart
  @override
  Future<List<CaseEvent>> eventsFor(CaseId caseId) => _ordered(
    'SELECT envelope, server_seq FROM case_events WHERE case_id = ?',
    [Variable.withString(caseId)],
  );

  // The type lives inside the envelope; SQLite's JSON functions read it, so schema v1
  // needs no new column (phase-2b decision P2b-16).
  @override
  Future<List<CaseEvent>> eventsOfTypes(Set<CaseEventType> types) async {
    if (types.isEmpty) return const [];
    final wires = [for (final t in types) t.wire];
    return _ordered(
      'SELECT envelope, server_seq FROM case_events '
      "WHERE json_extract(envelope, '\$.type') IN "
      '(${List.filled(wires.length, '?').join(', ')})',
      [for (final w in wires) Variable.withString(w)],
    );
  }

  Future<List<CaseEvent>> _ordered(String sql, List<Variable> variables) async {
    final rows = await _db.customSelect(sql, variables: variables).get();
    final events = [
      for (final row in rows)
        (
          _decode(row.read<String>('envelope')),
          row.readNullable<int>('server_seq'),
        ),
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
```

- [ ] **Step 5: Run the contract on both stores**

Run: `cd mobile && grep -rn "implements" packages apps --include='*.dart' | grep -v '.dart_tool' | grep 'CaseEventStore'`
Expected: only `InMemoryCaseEventStore` and `DriftCaseEventStore`.

Run: `cd mobile && fvm flutter test packages/fd_port_contracts packages/fd_data packages/fd_application`
Expected: PASS. The drift run is also the proof that the bundled SQLite (`sqlite3` 3.5.2) has `json_extract`.

- [ ] **Step 6: Commit**

```bash
git add mobile/packages/fd_application/lib mobile/packages/fd_data/lib mobile/packages/fd_port_contracts
git commit -m "feat(data): find events by type across cases, for the follow-up projection"
```

### Task 6: the use cases

`DiagnoseEvidence` combines a case's photos; new use cases read a case, pick the next step, describe a case, list due follow-ups and rebuild reminders.

**Files:**
- Modify: `mobile/packages/fd_application/lib/src/diagnosis/use_cases/diagnose_evidence.dart`
- Modify: `mobile/packages/fd_application/lib/src/diagnosis/use_cases/diagnose_photo.dart` (+ `followsCaseId`; the field helper moves out)
- Create: `mobile/packages/fd_application/lib/src/cases/use_cases/{read_case,field_for}.dart`
- Create: `mobile/packages/fd_application/lib/src/diagnosis/use_cases/{next_diagnosis_step,describe_case}.dart`
- Modify: `mobile/packages/fd_application/lib/src/cases/use_cases/present_result.dart`
- Create: `mobile/packages/fd_application/lib/src/follow_up/ports/reminder_scheduler.dart`
- Create: `mobile/packages/fd_application/lib/src/follow_up/use_cases/{due_follow_ups,rebuild_reminders}.dart`
- Modify: `mobile/packages/fd_application/lib/fd_application.dart`, `lib/src/testing/in_memory.dart` (+ `FakeReminderScheduler`)
- Test: `mobile/packages/fd_application/test/support/fakes.dart` (+ `SequencedModel`), `test/cases/{diagnose_evidence_test,present_result_test}.dart`, `test/diagnosis/{next_diagnosis_step_test,describe_case_test,diagnose_photo_test}.dart`, `test/follow_up/{due_follow_ups_test,rebuild_reminders_test}.dart`

**Interfaces:**
- Consumes: Tasks 2, 3 and 5.
- Produces:
  - `CaseSnapshot {state, contentVersion, modelVersion, CaseRules? rules}`; `ReadCase({store, rules, models}).call(CaseId)`;
  - `sealed class DiagnosisStep` = `AskForMore(EvidenceAsk ask)` | `CheckIncidence()` | `ShowResult({EvidenceAsk? moreAsk})`; `NextDiagnosisStep({required ReadCase read, required ModelRegistry models}).call(CaseId)`;
  - `sealed class DescribeOutcome` = `Described({caseId, result})` | `DescribeFailed(DescribeFailure)`; `enum DescribeFailure { noProfile, contentPackMissing, noDescribeRules, rejected }`; `DescribeCase({profiles, ids, cases, rules, models}).call({required String partId, String? symptomId, Map<String, bool> answers})`;
  - `DiagnosePhoto.call(... CaseId? followsCaseId)`;
  - `PresentedResult {treatment, doneSteps, incidence, provisional, newFollowUp, disputed}`;
  - `ReminderScheduler.replaceAll(List<FollowUpReminder>) → Future<bool>`; `followUpEventTypes`; `DueFollowUps({store, clock}).call(ProfileId)`; `sealed class RemindersOutcome` = `RemindersRebuilt(int count)` | `RemindersUnavailable()`; `RebuildReminders({store, scheduler, clock}).call()`, serialised (F7);
  - `FakeReminderScheduler` in `testing.dart`.

- [ ] **Step 1: Add the test support**

Append to `mobile/packages/fd_application/test/support/fakes.dart`:

```dart
// Answers each photo with the next scores in turn, then repeats the last.
final class SequencedModel implements DiagnosisModel {
  SequencedModel(this.modelVersion, this.answers);

  @override
  final String modelVersion;
  final List<Map<String, double>> answers;
  final inputs = <ModelInput>[];

  @override
  Future<ModelScores> score(ModelInput input) async {
    inputs.add(input);
    final i = inputs.length - 1;
    return ModelScores(
      modelVersion: modelVersion,
      scores: answers[i < answers.length ? i : answers.length - 1],
    );
  }
}
```

Append to `mobile/packages/fd_application/lib/src/testing/in_memory.dart` (with `import '../follow_up/ports/reminder_scheduler.dart';`):

```dart
final class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.fails = false});

  bool fails;
  final scheduled = <FollowUpReminder>[];
  var calls = 0;

  @override
  Future<bool> replaceAll(List<FollowUpReminder> reminders) async {
    calls++;
    if (fails) return false;
    scheduled
      ..clear()
      ..addAll(reminders);
    return true;
  }
}
```

- [ ] **Step 2: Write the failing `DiagnoseEvidence` tests**

In `mobile/packages/fd_application/test/cases/diagnose_evidence_test.dart`, add the constants below `brownSpot`:

```dart
const notRice = {
  'not_rice_leaf': 0.7,
  'bacterial_leaf_blight': 0.1,
  'brown_spot': 0.1,
  'tungro': 0.05,
  'healthy': 0.05,
};
const lookAlike = {
  'bacterial_leaf_blight': 0.6,
  'brown_spot': 0.3,
  'tungro': 0.05,
  'healthy': 0.03,
  'not_rice_leaf': 0.02,
};
const sharp = {
  'bacterial_leaf_blight': 0.95,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};
```

and append inside `main()`:

```dart
  void answerInTurn(List<Map<String, double>> answers) {
    models.installed[modelV1] = InstalledModel(
      model: SequencedModel(modelV1, answers),
      calibration: calibration,
    );
  }

  test('each photo keeps its raw scores, and later photos are decided together', () async {
    answerInTurn([lookAlike, sharp]);
    await openCase();

    await shoot(EvidenceType.leafCloseup);
    final second = await shoot(EvidenceType.lesionMargin) as Diagnosed;

    expect(second.result.evidenceCount, 2);
    expect(second.result.band, ConfidenceBand.verySure);
    final added = [
      for (final e in store.all)
        if (e.type == CaseEventType.evidenceAdded) const EventCodec().decode(e) as EvidenceAdded,
    ];
    expect([for (final a in added) a.modelScores!.scores], [lookAlike, sharp]);
  });

  test('a decision never scores an earlier photo again (F3)', () async {
    final model = SequencedModel(modelV1, [lookAlike, sharp]);
    models.installed[modelV1] = InstalledModel(model: model, calibration: calibration);
    await openCase();

    await shoot(EvidenceType.leafCloseup);
    await shoot(EvidenceType.lesionMargin);

    expect(model.inputs, hasLength(2));
  });

  test('a photo that is not a rice leaf does not pull the next answer out of scope', () async {
    answerInTurn([notRice, blight]);
    await openCase();

    final first = await shoot(EvidenceType.leafCloseup) as Diagnosed;
    final second = await shoot(EvidenceType.leafCloseup) as Diagnosed;

    expect(first.result.abstainReason, AbstainReason.outOfScope);
    expect(second.result.abstainReason, isNull);
    expect(second.result.top.problemId, 'bacterial_leaf_blight');
  });

  test('a kept low-quality photo is stored with its weight', () async {
    await openCase();

    await diagnose(
      caseId: caseId,
      profileId: profileId,
      imagePath: 'leaf.jpg',
      evidenceType: EvidenceType.leafCloseup,
      qualityWeight: 0.5,
    );

    final added = const EventCodec().decode(
      store.all.firstWhere((e) => e.type == CaseEventType.evidenceAdded),
    ) as EvidenceAdded;
    expect(added.qualityWeight, 0.5);
  });
```

- [ ] **Step 3: Write the failing next-step tests**

`mobile/packages/fd_application/test/diagnosis/next_diagnosis_step_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const pack = 'fixture-rice@0.1.0';
const modelVersion = 'placeholder-0.1.0';
const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const calibration = Calibration(
  temperature: 1,
  defaultFloor: 0.5,
  verySureAt: 0.85,
  fairlySureAt: 0.65,
);

final margin = EvidenceAsk(
  evidenceType: EvidenceType.lesionMargin,
  promptKey: 'ask.lesion_margin',
  exampleKey: 'photo.blb.2',
  between: {'bacterial_leaf_blight', 'brown_spot'},
);
final anotherLeaf = EvidenceAsk(
  evidenceType: EvidenceType.leafCloseup,
  promptKey: 'ask.leaf_closeup',
  exampleKey: 'photo.blb.1',
);

const lookAlike = {
  'bacterial_leaf_blight': 0.6,
  'brown_spot': 0.3,
  'tungro': 0.05,
  'healthy': 0.03,
  'not_rice_leaf': 0.02,
};
// With lookAlike, the combined answer is BLB at 0.852: "very sure".
const sharp = {
  'bacterial_leaf_blight': 0.95,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};
const notRice = {
  'not_rice_leaf': 0.7,
  'bacterial_leaf_blight': 0.1,
  'brown_spot': 0.1,
  'tungro': 0.05,
  'healthy': 0.05,
};
const belowFloor = {
  'bacterial_leaf_blight': 0.3,
  'brown_spot': 0.28,
  'tungro': 0.22,
  'healthy': 0.12,
  'not_rice_leaf': 0.08,
};
const healthy = {
  'healthy': 0.92,
  'bacterial_leaf_blight': 0.04,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'not_rice_leaf': 0.01,
};

void main() {
  late HandleCaseCommand handle;
  late DiagnoseEvidence diagnose;
  late NextDiagnosisStep next;

  void world(List<Map<String, double>> answers) {
    final store = InMemoryCaseEventStore();
    final rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {
        pack: CaseRules(
          modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
          asks: [margin],
          defaultAsk: anotherLeaf,
          problemIds: ['bacterial_leaf_blight', 'brown_spot', 'tungro', 'healthy', 'not_rice_leaf'],
        ),
      },
    );
    final models = InMemoryModelRegistry(
      activeVersion: modelVersion,
      installed: {
        modelVersion: InstalledModel(
          model: SequencedModel(modelVersion, answers),
          calibration: calibration,
        ),
      },
    );
    final clock = FixedClock(DateTime.utc(2026, 9, 28, 8));
    final ids = SequentialIds();
    handle = HandleCaseCommand(store: store, rules: rules, models: models, clock: clock, ids: ids, device: device);
    diagnose = DiagnoseEvidence(store: store, rules: rules, models: models, clock: clock, ids: ids, device: device);
    next = NextDiagnosisStep(read: ReadCase(store: store, rules: rules, models: models), models: models);
  }

  Future<CaseOutcome> command(CaseCommand c) =>
      handle(caseId: caseId, profileId: profileId, command: c);

  Future<void> openAndShoot([EvidenceType type = EvidenceType.leafCloseup]) async {
    await command(const OpenCase(cropId: 'rice', unionId: 'u1'));
    await diagnose(caseId: caseId, profileId: profileId, imagePath: 'leaf.jpg', evidenceType: type);
  }

  Matcher showsResult({EvidenceAsk? moreAsk}) =>
      isA<ShowResult>().having((s) => s.moreAsk, 'moreAsk', moreAsk);

  test('a look-alike asks for the shot that separates them (rows 13–14)', () async {
    world([lookAlike]);
    await openAndShoot();

    expect(await next(caseId), isA<AskForMore>().having((a) => a.ask, 'ask', margin));
  });

  test('the asked-for photo settles it, then incidence (row 16)', () async {
    world([lookAlike, sharp]);
    await openAndShoot();
    await command(const RequestEvidence(evidenceType: EvidenceType.lesionMargin));
    await diagnose(caseId: caseId, profileId: profileId, imagePath: 'margin.jpg', evidenceType: EvidenceType.lesionMargin);

    expect(await next(caseId), isA<CheckIncidence>());
  });

  test('"থাক" goes on to incidence', () async {
    world([lookAlike]);
    await openAndShoot();
    await command(const RequestEvidence(evidenceType: EvidenceType.lesionMargin));
    await command(const SkipEvidence());

    expect(await next(caseId), isA<CheckIncidence>());
  });

  test('once incidence is recorded, the result', () async {
    world([sharp]);
    await openAndShoot();
    expect(await next(caseId), isA<CheckIncidence>());

    await command(const RecordIncidence(Incidence.skipped()));

    expect(await next(caseId), showsResult());
  });

  test('below the floor: the result, with one more photo while the case can ask', () async {
    world([belowFloor]);
    await openAndShoot();
    expect(await next(caseId), showsResult(moreAsk: anotherLeaf));

    for (final type in [EvidenceType.lesionMargin, EvidenceType.leafCloseup, EvidenceType.wholePlant]) {
      await command(RequestEvidence(evidenceType: type));
    }

    expect(await next(caseId), showsResult());
  });

  test('out of scope and healthy go straight to the result', () async {
    for (final scores in [notRice, healthy]) {
      world([scores]);
      await openAndShoot();
      expect(await next(caseId), showsResult(), reason: '$scores');
    }
  });

  test('a describe-path answer goes straight to the result', () async {
    world([sharp]);
    await command(const OpenCase(cropId: 'rice', unionId: 'u1'));
    await command(
      RecordInference(
        InferenceResult(
          modelVersion: 'describe-rules@$pack',
          contentVersion: pack,
          candidates: const [Candidate('bacterial_leaf_blight', 0.7)],
          band: ConfidenceBand.fairlySure,
          abstainReason: null,
          observedSigns: const [],
          evidenceCount: 4,
        ),
      ),
    );

    expect(await next(caseId), showsResult());
  });
}
```

- [ ] **Step 4: Write the failing describe tests**

`mobile/packages/fd_application/test/diagnosis/describe_case_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const farmer = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);
const allYes = {'spread_fast': true, 'neighbours_affected': true, 'rain_or_flood': true};

final describeRules = DescribeRules(
  floor: 0.5,
  fairlySureAt: 0.65,
  symptoms: [
    DescribeSymptom(
      id: 'margin_streaks',
      part: 'leaf',
      scores: {'bacterial_leaf_blight': 0.6, 'brown_spot': 0.15, 'tungro': 0.15, 'healthy': 0.1},
    ),
  ],
  questions: [
    DescribeQuestion(id: 'spread_fast', yes: {'bacterial_leaf_blight': 1.5, 'tungro': 1.3}, no: {'brown_spot': 1.3, 'healthy': 1.2}),
    DescribeQuestion(id: 'neighbours_affected', yes: {'bacterial_leaf_blight': 1.3, 'tungro': 1.5, 'brown_spot': 1.2}, no: {'healthy': 1.5}),
    DescribeQuestion(id: 'rain_or_flood', yes: {'bacterial_leaf_blight': 1.6}, no: {'brown_spot': 1.2}),
  ],
);

void main() {
  late InMemoryCaseEventStore store;
  late InMemoryProfileStore profiles;
  late FakeAgronomyRules rules;
  late DescribeCase describe;

  setUp(() async {
    store = InMemoryCaseEventStore();
    profiles = InMemoryProfileStore();
    await profiles.saveActive(farmer);
    rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {
        pack: CaseRules(
          describe: describeRules,
          problemIds: ['bacterial_leaf_blight', 'brown_spot', 'tungro', 'healthy', 'not_rice_leaf'],
        ),
      },
    );
    final models = InMemoryModelRegistry(activeVersion: 'placeholder-0.1.0', installed: const {});
    final ids = SequentialIds();
    describe = DescribeCase(
      profiles: profiles,
      ids: ids,
      rules: rules,
      models: models,
      cases: HandleCaseCommand(
        store: store,
        rules: rules,
        models: models,
        clock: FixedClock(DateTime.utc(2026, 9, 28, 8)),
        ids: ids,
        device: device,
      ),
    );
  });

  List<CasePayload> payloads() => [for (final e in store.all) const EventCodec().decode(e)];

  test('the answers and a capped answer are recorded together, in a new case', () async {
    final outcome = await describe(partId: 'leaf', symptomId: 'margin_streaks', answers: allYes);

    expect(outcome, isA<Described>());
    final result = (outcome as Described).result;
    expect(result.band, ConfidenceBand.fairlySure);
    expect(DescribeScorer.isDescribed(result), isTrue);
    expect(result.candidates.map((c) => c.problemId), isNot(contains('not_rice_leaf')));
    final events = payloads();
    expect(events.first, isA<CaseOpened>().having((o) => o.fieldId, 'fieldId', isNotNull));
    expect(events.whereType<ContextAnswered>(), [
      const ContextAnswered.part('leaf'),
      const ContextAnswered.symptom('margin_streaks'),
      const ContextAnswered.question('spread_fast', answer: true),
      const ContextAnswered.question('neighbours_affected', answer: true),
      const ContextAnswered.question('rain_or_flood', answer: true),
    ]);
    expect(events.last, InferenceRecorded(result));
    expect(store.all.map((e) => e.caseId).toSet(), {outcome.caseId});
  });

  test('when no picture matched, the questions are skipped and it abstains', () async {
    final outcome = await describe(partId: 'leaf', answers: allYes) as Described;

    expect(outcome.result.abstainReason, AbstainReason.belowClassFloor);
    expect(payloads().whereType<ContextAnswered>(), [
      const ContextAnswered.part('leaf'),
      const ContextAnswered.symptom(ContextAnswered.noSymptom),
    ]);
  });

  test('a pack without describe rules says so, and writes nothing', () async {
    rules.packs[pack] = CaseRules();

    final outcome = await describe(partId: 'leaf', symptomId: 'margin_streaks');

    expect(outcome, isA<DescribeFailed>().having((f) => f.reason, 'reason', DescribeFailure.noDescribeRules));
    expect(store.all, isEmpty);
  });

  test('without a profile it says so', () async {
    final none = InMemoryProfileStore();
    final outcome = await DescribeCase(
      profiles: none,
      ids: SequentialIds(),
      rules: rules,
      models: InMemoryModelRegistry(activeVersion: 'placeholder-0.1.0', installed: const {}),
      cases: describe.cases,
    )(partId: 'leaf');

    expect(outcome, isA<DescribeFailed>().having((f) => f.reason, 'reason', DescribeFailure.noProfile));
  });
}
```

Append to `mobile/packages/fd_application/test/diagnosis/diagnose_photo_test.dart`'s `main()`:

```dart
  test('a photo check after "no change" names the earlier case', () async {
    const earlier = CaseId('01920000-0000-7000-8000-0000000000c2');

    final outcome = await diagnosePhoto(
      imagePath: '/files/evidence/1.jpg',
      followsCaseId: earlier,
    ) as PhotoDiagnosed;

    final opened = const EventCodec().decode(
      (await store.eventsFor(outcome.caseId)).first,
    ) as CaseOpened;
    expect(opened.followsCaseId, earlier);
  });
```

- [ ] **Step 5: Write the failing presentation and follow-up tests**

Append to `mobile/packages/fd_application/test/cases/present_result_test.dart`'s `main()`:

```dart
  test('a treatment\'s first presentation schedules its follow-up, once', () async {
    final confident = answer('bacterial_leaf_blight', ConfidenceBand.verySure);

    final first = await present(caseId: caseId, profileId: profileId, result: confident);
    final again = await present(caseId: caseId, profileId: profileId, result: confident);

    // 08:00 UTC on 28 September is the 28th in Dhaka; the treatment waits 3 days.
    expect(first.newFollowUp?.dueOn, DateTime.utc(2026, 10, 1));
    expect(again.newFollowUp, isNull);
  });

  test('a loop stopped below "very sure" is provisional; incidence comes back', () async {
    await cases(caseId: caseId, profileId: profileId, command: const RequestEvidence(evidenceType: EvidenceType.lesionMargin));
    await cases(caseId: caseId, profileId: profileId, command: const SkipEvidence());
    await cases(caseId: caseId, profileId: profileId, command: RecordIncidence(Incidence(checked: 4, affected: 1)));

    final shown = await present(
      caseId: caseId,
      profileId: profileId,
      result: answer('bacterial_leaf_blight', ConfidenceBand.fairlySure),
    );

    expect(shown.provisional, isTrue);
    expect(shown.incidence, Incidence(checked: 4, affected: 1));
    expect(shown.disputed, isFalse);
  });

  test('a "very sure" answer is never provisional', () async {
    await cases(caseId: caseId, profileId: profileId, command: const RequestEvidence(evidenceType: EvidenceType.lesionMargin));
    await cases(caseId: caseId, profileId: profileId, command: const SkipEvidence());

    final shown = await present(
      caseId: caseId,
      profileId: profileId,
      result: answer('bacterial_leaf_blight', ConfidenceBand.verySure),
    );

    expect(shown.provisional, isFalse);
  });
```

`mobile/packages/fd_application/test/follow_up/rebuild_reminders_test.dart`:

```dart
import 'dart:async';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const caseA = CaseId('01920000-0000-7000-8000-0000000000c1');
const caseB = CaseId('01920000-0000-7000-8000-0000000000c2');
final blb = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [TreatmentStep(key: 'treatment.blb.step.drain', kind: StepKind.free)],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  followUpDays: 3,
);

// Holds its first replaceAll until released, as a slow platform call would.
final class HeldScheduler implements ReminderScheduler {
  final release = Completer<void>();
  final scheduled = <FollowUpReminder>[];
  var calls = 0;

  @override
  Future<bool> replaceAll(List<FollowUpReminder> reminders) async {
    if (++calls == 1) await release.future;
    scheduled
      ..clear()
      ..addAll(reminders);
    return true;
  }
}

void main() {
  late InMemoryCaseEventStore store;
  late HandleCaseCommand cases;
  final now = DateTime.utc(2026, 9, 28, 8);

  setUp(() {
    store = InMemoryCaseEventStore();
    cases = HandleCaseCommand(
      store: store,
      rules: FakeAgronomyRules(activeVersion: pack, packs: {pack: CaseRules(treatments: [blb])}),
      models: InMemoryModelRegistry(activeVersion: 'placeholder-0.1.0', installed: const {}),
      clock: FixedClock(now),
      ids: SequentialIds(),
      device: const DeviceContext(
        organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
      ),
    );
  });

  Future<void> treated(CaseId caseId) async {
    for (final command in [
      const OpenCase(cropId: 'rice', unionId: 'u1'),
      PresentDiagnosis(problemId: 'bacterial_leaf_blight', band: ConfidenceBand.verySure, presentedAt: now),
    ]) {
      await cases(caseId: caseId, profileId: profileId, command: command);
    }
  }

  test('schedules the due-day notification and its one reminder', () async {
    await treated(caseA);
    final scheduler = FakeReminderScheduler();

    final outcome = await RebuildReminders(store: store, scheduler: scheduler, clock: FixedClock(now))();

    expect(outcome, isA<RemindersRebuilt>().having((r) => r.count, 'count', 2));
    expect([for (final r in scheduler.scheduled) r.at], [DateTime.utc(2026, 10, 1, 3), DateTime.utc(2026, 10, 3, 3)]);
    expect([for (final r in scheduler.scheduled) r.notificationId], [
      FollowUpPolicy.notificationId(caseA, 0),
      FollowUpPolicy.notificationId(caseA, 1),
    ]);
  });

  test('an answered follow-up has none left', () async {
    await treated(caseA);
    await cases(caseId: caseA, profileId: profileId, command: const RecordOutcome(Outcome.worse));
    final scheduler = FakeReminderScheduler();

    await RebuildReminders(store: store, scheduler: scheduler, clock: FixedClock(now))();

    expect(scheduler.scheduled, isEmpty);
    expect(scheduler.calls, 1, reason: 'an empty set still cancels what was scheduled');
  });

  test('a scheduler that fails is an outcome, not a crash (F9)', () async {
    await treated(caseA);

    final outcome = await RebuildReminders(
      store: store,
      scheduler: FakeReminderScheduler(fails: true),
      clock: FixedClock(now),
    )();

    expect(outcome, isA<RemindersUnavailable>());
  });

  test('two rebuilds at once end with every reminder scheduled (F7)', () async {
    await treated(caseA);
    final scheduler = HeldScheduler();
    final rebuild = RebuildReminders(store: store, scheduler: scheduler, clock: FixedClock(now));

    final first = rebuild();
    await Future<void>.delayed(Duration.zero);
    await treated(caseB);
    final second = rebuild();
    scheduler.release.complete();
    await Future.wait([first, second]);

    expect({for (final r in scheduler.scheduled) r.caseId}, {caseA, caseB});
  });
}
```

`mobile/packages/fd_application/test/follow_up/due_follow_ups_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const farmer = ProfileId('01920000-0000-7000-8000-0000000000f1');
const neighbour = ProfileId('01920000-0000-7000-8000-0000000000f2');
final blb = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [TreatmentStep(key: 'treatment.blb.step.drain', kind: StepKind.free)],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  followUpDays: 3,
);

void main() {
  test("lists only this farmer's follow-ups, from their day", () async {
    final store = InMemoryCaseEventStore();
    final presented = DateTime.utc(2026, 9, 28, 8);
    final cases = HandleCaseCommand(
      store: store,
      rules: FakeAgronomyRules(activeVersion: pack, packs: {pack: CaseRules(treatments: [blb])}),
      models: InMemoryModelRegistry(activeVersion: 'placeholder-0.1.0', installed: const {}),
      clock: FixedClock(presented),
      ids: SequentialIds(),
      device: const DeviceContext(
        organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
      ),
    );
    for (final (caseId, profile) in [
      (const CaseId('01920000-0000-7000-8000-0000000000c1'), farmer),
      (const CaseId('01920000-0000-7000-8000-0000000000c2'), neighbour),
    ]) {
      await cases(caseId: caseId, profileId: profile, command: const OpenCase(cropId: 'rice', unionId: 'u1'));
      await cases(
        caseId: caseId,
        profileId: profile,
        command: PresentDiagnosis(problemId: 'bacterial_leaf_blight', band: ConfidenceBand.verySure, presentedAt: presented),
      );
    }

    final before = await DueFollowUps(store: store, clock: FixedClock(DateTime.utc(2026, 9, 30, 17)))(farmer);
    final onTheDay = await DueFollowUps(store: store, clock: FixedClock(DateTime.utc(2026, 10, 1, 3)))(farmer);

    expect(before, isEmpty);
    expect([for (final c in onTheDay) c.caseId], [const CaseId('01920000-0000-7000-8000-0000000000c1')]);
  });
}
```

- [ ] **Step 6: Run them to verify they fail**

Run: `cd mobile/packages/fd_application && fvm dart test`
Expected: FAIL to compile: `ReadCase`, `NextDiagnosisStep`, `DescribeCase`, `RebuildReminders`, `DueFollowUps`, `ReminderScheduler` and `PresentedResult.newFollowUp` aren't defined.

- [ ] **Step 7: Combine a case's photos in `DiagnoseEvidence`**

In `diagnose_evidence.dart`, replace everything from `final List<CasePayload> added;` to the end of `call` with:

```dart
    // The decider says whether this case takes evidence before anything is scored.
    if (CaseDecider.decide(
      AddEvidence(evidenceType: evidenceType),
      pinned.state,
      caseRules,
    ) case CaseRejected(:final reason)) {
      return DiagnoseRejected(reason);
    }

    EventDraft draft(CasePayload payload) => pinned.draft(
      eventId: ids.newEventId(),
      caseId: caseId,
      profileId: profileId,
      device: device,
      deviceTime: clock.now(),
      payload: payload,
      mediaPath: payload is EvidenceAdded ? imagePath : null,
    );

    if (!caseRules.modelEligible.contains(evidenceType)) {
      return EvidenceRecorded(
        await store.append([draft(EvidenceAdded(evidenceType: evidenceType))]),
      );
    }

    final scores = await installed.model.score(
      ModelInput(
        imagePath: imagePath,
        cropId: pinned.opening!.cropId,
        evidenceType: evidenceType,
      ),
    );
    final decision = CaseDecider.decide(
      AddEvidence(
        evidenceType: evidenceType,
        modelScores: scores,
        qualityWeight: qualityWeight,
      ),
      pinned.state,
      caseRules,
    );
    if (decision is! CaseAccepted) return const DiagnoseRejected(CaseRejection.notOpen);
    // Every earlier photo counts from its stored scores, never by scoring it again (F3);
    // a photo that isn't a rice leaf stays out of the combination (P2b-19).
    final result = DecisionPolicy(
      calibration: installed.calibration,
      modelEligible: caseRules.modelEligible,
      contentVersion: pinned.contentVersion,
    ).decideCase([
      ...pinned.state.scored,
      ScoredEvidence(evidenceType: evidenceType, scores: scores, qualityWeight: qualityWeight),
    ]);
    final events = await store.append([
      for (final p in decision.events) draft(p),
      draft(InferenceRecorded(result)),
    ]);
    return Diagnosed(events, result);
  }
}
```

and update the class comment to: `// Scores one photo with the case's pinned model, stores its raw scores, decides on every photo in the case with DecisionPolicy, and appends evidence_added + inference_recorded (amendment-01 rev 2 §3.3; phase-2b P2b-2).`

- [ ] **Step 8: Share the silent field, and link a "no change" check**

Create `mobile/packages/fd_application/lib/src/cases/use_cases/field_for.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../profiles/ports/profile_store.dart';
import '../../shared/ports/id_generator.dart';

// The profile's field, made silently at its first case (flows §12).
Future<FieldRecord> fieldFor(
  ProfileStore profiles,
  IdGenerator ids,
  FarmerProfile profile,
) async {
  final existing = await profiles.firstField(profile.id);
  if (existing != null) return existing;
  final field = FieldRecord(
    id: ids.newFieldId(),
    profileId: profile.id,
    cropId: profile.cropId,
    unionId: profile.unionId,
  );
  await profiles.saveField(field);
  return field;
}
```

In `diagnose_photo.dart`, delete `_field`, import `'../../cases/use_cases/field_for.dart'`, add the parameter `CaseId? followsCaseId,` to `call`, and open the case with:

```dart
      final field = await fieldFor(profiles, ids, profile);
      final opened = await cases(
        caseId: id,
        profileId: profile.id,
        command: OpenCase(
          cropId: profile.cropId,
          unionId: profile.unionId,
          fieldId: field.id,
          followsCaseId: followsCaseId,
        ),
      );
```

- [ ] **Step 9: Write `ReadCase` and `NextDiagnosisStep`**

`mobile/packages/fd_application/lib/src/cases/use_cases/read_case.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../content/ports/agronomy_rules.dart';
import '../../diagnosis/ports/model_registry.dart';
import '../pinned_case.dart';
import '../ports/case_event_store.dart';

// A case as its events say it stands, with the rules of the pack it's pinned to.
final class CaseSnapshot {
  const CaseSnapshot({
    required this.state,
    required this.contentVersion,
    required this.modelVersion,
    required this.rules,
  });

  final CaseState state;
  final String contentVersion;
  final String modelVersion;

  // Null when the case's pack isn't installed (F4).
  final CaseRules? rules;
}

final class ReadCase {
  const ReadCase({
    required this.store,
    required this.rules,
    required this.models,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final AgronomyRules rules;
  final ModelRegistry models;
  final EventCodec codec;

  Future<CaseSnapshot> call(CaseId caseId) async {
    final pinned = await PinnedCase.load(
      store: store,
      codec: codec,
      caseId: caseId,
      activeContentVersion: rules.activeVersion,
      activeModelVersion: models.activeVersion,
    );
    return CaseSnapshot(
      state: pinned.state,
      contentVersion: pinned.contentVersion,
      modelVersion: pinned.modelVersion,
      rules: await rules.forVersion(pinned.contentVersion),
    );
  }
}
```

`mobile/packages/fd_application/lib/src/diagnosis/use_cases/next_diagnosis_step.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../cases/use_cases/read_case.dart';
import '../ports/model_registry.dart';

sealed class DiagnosisStep {
  const DiagnosisStep();
}

// One more photo would help: the answer so far, with this ask (rows 13–15).
final class AskForMore extends DiagnosisStep {
  const AskForMore(this.ask);

  final EvidenceAsk ask;
}

// A named answer has settled: how widespread is it? (row 16)
final class CheckIncidence extends DiagnosisStep {
  const CheckIncidence();
}

final class ShowResult extends DiagnosisStep {
  const ShowResult({this.moreAsk});

  // For an answer below the floor, the photo the unsure screen can still ask for
  // (phase-2b decision P2b-7).
  final EvidenceAsk? moreAsk;
}

// Where the photo flow goes after each answer (flows §5.5–5.6; phase-2b P2b-3).
final class NextDiagnosisStep {
  const NextDiagnosisStep({required this.read, required this.models});

  final ReadCase read;
  final ModelRegistry models;

  Future<DiagnosisStep> call(CaseId caseId) async {
    final snapshot = await read(caseId);
    final state = snapshot.state;
    final result = state.latestResult;
    final rules = snapshot.rules;
    if (result == null || rules == null || DescribeScorer.isDescribed(result)) {
      return const ShowResult();
    }
    final outOfScopeId =
        (await models.forVersion(snapshot.modelVersion))?.calibration.outOfScopeId ??
        'not_rice_leaf';
    final next = rules
        .evidencePolicy(outOfScopeId: outOfScopeId)
        .next(result: result, extraAsks: state.extraAsks, stopped: state.stopped);
    if (result.abstain) {
      return ShowResult(
        moreAsk: switch (next) {
          AskFor(:final ask) => ask,
          EnoughEvidence() => null,
        },
      );
    }
    return switch (next) {
      AskFor(:final ask) => AskForMore(ask),
      EnoughEvidence(reason: EnoughReason.notANamedProblem) => const ShowResult(),
      EnoughEvidence() when state.incidence == null => const CheckIncidence(),
      EnoughEvidence() => const ShowResult(),
    };
  }
}
```

- [ ] **Step 10: Write `DescribeCase`**

`mobile/packages/fd_application/lib/src/diagnosis/use_cases/describe_case.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../cases/use_cases/field_for.dart';
import '../../cases/use_cases/handle_case_command.dart';
import '../../content/ports/agronomy_rules.dart';
import '../../profiles/ports/profile_store.dart';
import '../../shared/ports/id_generator.dart';
import '../ports/model_registry.dart';

sealed class DescribeOutcome {
  const DescribeOutcome();
}

final class Described extends DescribeOutcome {
  const Described({required this.caseId, required this.result});

  final CaseId caseId;
  final InferenceResult result;
}

enum DescribeFailure { noProfile, contentPackMissing, noDescribeRules, rejected }

final class DescribeFailed extends DescribeOutcome {
  const DescribeFailed(this.reason);

  final DescribeFailure reason;
}

// The describe path, from its answers to an answer capped at "fairly sure" (flows §7;
// phase-2b decision P2b-9). The answers are written together at the end, so a farmer
// who gives up halfway leaves no half-open case (F2).
final class DescribeCase {
  const DescribeCase({
    required this.profiles,
    required this.ids,
    required this.cases,
    required this.rules,
    required this.models,
  });

  final ProfileStore profiles;
  final IdGenerator ids;
  final HandleCaseCommand cases;
  final AgronomyRules rules;
  final ModelRegistry models;

  Future<DescribeOutcome> call({
    required String partId,
    String? symptomId,
    Map<String, bool> answers = const {},
  }) async {
    final profile = await profiles.activeProfile();
    if (profile == null) return const DescribeFailed(DescribeFailure.noProfile);
    final contentVersion = rules.activeVersion;
    final caseRules = await rules.forVersion(contentVersion);
    if (caseRules == null) {
      return const DescribeFailed(DescribeFailure.contentPackMissing);
    }
    final describe = caseRules.describe;
    if (describe == null) {
      return const DescribeFailed(DescribeFailure.noDescribeRules);
    }
    final outOfScopeId =
        (await models.forVersion(models.activeVersion))?.calibration.outOfScopeId ??
        'not_rice_leaf';
    // With no matching picture, the questions can't point anywhere (P2b-9).
    final asked = symptomId == null ? const <String, bool>{} : answers;
    final result = DescribeScorer(
      rules: describe,
      contentVersion: contentVersion,
      candidateIds: {
        for (final id in caseRules.problemIds)
          if (id != outOfScopeId) id,
      },
    ).score(symptomId: symptomId, answers: asked);

    final caseId = ids.newCaseId();
    final field = await fieldFor(profiles, ids, profile);
    final commands = <CaseCommand>[
      OpenCase(cropId: profile.cropId, unionId: profile.unionId, fieldId: field.id),
      AnswerContext(ContextAnswered.part(partId)),
      AnswerContext(ContextAnswered.symptom(symptomId ?? ContextAnswered.noSymptom)),
      for (final question in describe.questions)
        if (asked[question.id] case final answer?)
          AnswerContext(ContextAnswered.question(question.id, answer: answer)),
      RecordInference(result),
    ];
    for (final command in commands) {
      if (await cases(caseId: caseId, profileId: profile.id, command: command)
          is! CaseUpdated) {
        return const DescribeFailed(DescribeFailure.rejected);
      }
    }
    return Described(caseId: caseId, result: result);
  }
}
```

- [ ] **Step 11: Say what the presentation did**

Replace `mobile/packages/fd_application/lib/src/cases/use_cases/present_result.dart` with:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../ports/case_event_store.dart';
import 'handle_case_command.dart';

final class PresentedResult {
  const PresentedResult({
    required this.treatment,
    required this.doneSteps,
    this.incidence,
    this.provisional = false,
    this.newFollowUp,
    this.disputed = false,
  });

  final TreatmentTemplate? treatment;
  final Set<String> doneSteps;
  final Incidence? incidence;

  // The farmer stopped the loop before "very sure" (flows §5.5).
  final bool provisional;

  // Set only by the presentation that scheduled the follow-up: the result asks for
  // notification permission then (phase-2b decision P2b-14).
  final FollowUpScheduled? newFollowUp;
  final bool disputed;
}

// Records what the farmer is shown (diagnosis_presented, then treatment_issued and its
// follow-up the first time), then reads the case back from its events (flows §5.7).
// An abstained answer is recorded without a problem: the farmer never sees a ranked
// list below the floor (PRD §10.6).
final class PresentResult {
  const PresentResult({
    required this.cases,
    required this.store,
    this.codec = const EventCodec(),
  });

  final HandleCaseCommand cases;
  final CaseEventStore store;
  final EventCodec codec;

  Future<PresentedResult> call({
    required CaseId caseId,
    required ProfileId profileId,
    required InferenceResult result,
  }) async {
    final outcome = await cases(
      caseId: caseId,
      profileId: profileId,
      command: PresentDiagnosis(
        problemId: result.abstain ? null : result.top.problemId,
        band: result.band,
        presentedAt: cases.clock.now(),
      ),
    );
    final newFollowUp = switch (outcome) {
      CaseUpdated(:final events) => [
        for (final e in events) codec.decode(e),
      ].whereType<FollowUpScheduled>().firstOrNull,
      _ => null,
    };
    final state = CaseDecider.replay([
      for (final e in await store.eventsFor(caseId)) codec.decode(e),
    ]);
    return PresentedResult(
      treatment: state.treatment,
      doneSteps: state.doneSteps,
      incidence: state.incidence,
      provisional:
          state.stopped && !result.abstain && result.band != ConfidenceBand.verySure,
      newFollowUp: newFollowUp,
      disputed: state.disputed,
    );
  }
}
```

- [ ] **Step 12: Write the reminder port and the follow-up use cases**

`mobile/packages/fd_application/lib/src/follow_up/ports/reminder_scheduler.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

// The phone's follow-up notifications (plan §3.2). farmer_app binds local
// notifications. A platform failure comes back as false, never as a throw (F9).
abstract interface class ReminderScheduler {
  // Replaces every scheduled follow-up notification with these.
  Future<bool> replaceAll(List<FollowUpReminder> reminders);
}
```

`mobile/packages/fd_application/lib/src/follow_up/use_cases/due_follow_ups.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../cases/ports/case_event_store.dart';
import '../../shared/ports/clock.dart';

// The events the follow-up projection reads.
const followUpEventTypes = {
  CaseEventType.followUpScheduled,
  CaseEventType.outcomeRecorded,
  CaseEventType.caseClosed,
};

// This farmer's follow-ups whose day has come: the Home card (flows §10).
final class DueFollowUps {
  const DueFollowUps({
    required this.store,
    required this.clock,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final Clock clock;
  final EventCodec codec;

  Future<List<FollowUpCase>> call(ProfileId profileId) async => FollowUpPolicy.due(
    [
      for (final c in FollowUpPolicy.fromEvents(
        await store.eventsOfTypes(followUpEventTypes),
        codec: codec,
      ))
        if (c.profileId == profileId) c,
    ],
    clock.now(),
  );
}
```

`mobile/packages/fd_application/lib/src/follow_up/use_cases/rebuild_reminders.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../cases/ports/case_event_store.dart';
import '../../shared/ports/clock.dart';
import '../ports/reminder_scheduler.dart';
import 'due_follow_ups.dart';

sealed class RemindersOutcome {
  const RemindersOutcome();
}

final class RemindersRebuilt extends RemindersOutcome {
  const RemindersRebuilt(this.count);

  final int count;
}

final class RemindersUnavailable extends RemindersOutcome {
  const RemindersUnavailable();
}

// Every follow-up notification, rebuilt from the events: on every app open, and after a
// treatment or an outcome (plan §3.2). One rebuild runs at a time, and each reads the
// events once it's its turn, so a slow earlier rebuild can't undo a later one (F7). Keep
// one instance per app: bootstrap makes it and the screens share it.
final class RebuildReminders {
  RebuildReminders({
    required this.store,
    required this.scheduler,
    required this.clock,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final ReminderScheduler scheduler;
  final Clock clock;
  final EventCodec codec;
  Future<RemindersOutcome> _queue = Future.value(const RemindersRebuilt(0));

  Future<RemindersOutcome> call() => _queue = _queue.then((_) => _rebuild());

  Future<RemindersOutcome> _rebuild() async {
    final reminders = FollowUpPolicy.reminders(
      FollowUpPolicy.fromEvents(await store.eventsOfTypes(followUpEventTypes), codec: codec),
      clock.now(),
    );
    return await scheduler.replaceAll(reminders)
        ? RemindersRebuilt(reminders.length)
        : const RemindersUnavailable();
  }
}
```

In `mobile/packages/fd_application/lib/fd_application.dart`, add, in order:

```dart
export 'src/cases/use_cases/read_case.dart';
export 'src/diagnosis/use_cases/describe_case.dart';
export 'src/diagnosis/use_cases/next_diagnosis_step.dart';
export 'src/follow_up/ports/reminder_scheduler.dart';
export 'src/follow_up/use_cases/due_follow_ups.dart';
export 'src/follow_up/use_cases/rebuild_reminders.dart';
```

- [ ] **Step 13: Run the tests to verify they pass**

Run: `cd mobile && fvm flutter test packages/fd_application packages/fd_farmer_ui apps/farmer_app -x golden`
Expected: PASS. The UI tests don't use the new steps yet; a presented result still reaches the result screen.

Run: `cd mobile && fvm dart analyze`
Expected: `No issues found!`

- [ ] **Step 14: Commit**

```bash
git add mobile/packages/fd_application
git commit -m "feat(application): combine a case's photos, pick the next step, describe a case, rebuild reminders"
```

### Task 7: the provisional answer, the ask, and incidence

After a photo, the app shows its first answer at once, with the one photo that would make it surer and a certainty bar that fills as photos arrive. When the answer settles (or the farmer says "থাক"), one tap per nearby plant says how widespread it is. Reconciliation rows 13, 14, 15 and 16.

**Files:**
- Modify: `mobile/packages/fd_farmer_ui/lib/src/app/{ui_keys,router,providers}.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/features/capture/presentation/{captured_photo,capture_screen,quality_screen}.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/features/diagnose/presentation/diagnose_screen.dart`
- Create: `mobile/packages/fd_farmer_ui/lib/features/evidence/presentation/{provisional_screen,certainty_bar}.dart`
- Create: `mobile/packages/fd_farmer_ui/lib/features/incidence/presentation/incidence_screen.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/features/result/presentation/{result_notifier,diagnosis_view}.dart`
- Test: `mobile/packages/fd_farmer_ui/test/support/harness.dart`; new `test/features/{evidence_loop_test,incidence_test}.dart` and `test/app/ui_keys_test.dart`; updated `test/features/{result_test,restyle_test,floors_test,sync_badge_test,diagnose_test,capture_test}.dart`, `test/goldens/screens_golden_test.dart`, `mobile/apps/farmer_app/test/p1b_vertical_slice_test.dart`

**Interfaces:**
- Consumes: Task 6's `NextDiagnosisStep`, `ReadCase`, `DiagnosisStep`, `DiagnosePhoto(... followsCaseId)`, `PresentedResult.incidence`/`.provisional`; Task 3's `EvidenceAsk`; Task 2's `Incidence`, `Urgency`; Task 4's `PackCopy.imageUri`.
- Produces:
  - `CaptureRequest({CaseId? caseId, EvidenceAsk? ask, CaseId? followsCaseId})` with `evidenceType`; `CapturedPhoto(... CaptureRequest? request)`; `CaptureScreen({CaptureRequest? request})`;
  - `Routes.provisional` (`/provisional`, extra `EvidenceAsk`), `Routes.incidence` (`/incidence`);
  - `readCaseProvider`, `nextDiagnosisStepProvider`;
  - `ResultState.incidence`, `ResultState.provisional`;
  - `UiKeys.incidencePlant(int)`, `UiKeys.incidenceSentence(Incidence)`, `UiKeys.urgency(Urgency)`, and the constants in Step 3;
  - harness: `testMarginAsk`, `testLeafAsk`, `sharpScores`, `testModelsInTurn(...)`, `settleToResult(tester)`.
  - Widget keys: `ask-take`, `ask-enough`, `ask-card`, `ask-example`, `incidence-yes`, `incidence-no`, `incidence-done`, `incidence-skip`, `widespread`.

- [ ] **Step 1: Extend the harness**

In `mobile/packages/fd_farmer_ui/test/support/harness.dart`:

1. Add `'ask.lesion_margin', 'ask.leaf_closeup'` to `testPackKeys`.
2. In `testCopy`, pass `images: {'photo.blb.1': photoUri('blb.1'), 'photo.blb.2': photoUri('blb.2')}` to `PackCopy`.
3. Add below `lookAlikeScores`:

```dart
// A second look at the lesion margin that settles a look-alike: with lookAlikeScores it
// combines to BLB at about 0.90, "very sure".
const sharpScores = {
  'bacterial_leaf_blight': 0.98,
  'brown_spot': 0.005,
  'tungro': 0.005,
  'healthy': 0.005,
  'not_rice_leaf': 0.005,
};

// The fixture pack's asks (content/packs/fixture-rice/rules/evidence_policy.yaml).
final testMarginAsk = EvidenceAsk(
  evidenceType: EvidenceType.lesionMargin,
  promptKey: 'ask.lesion_margin',
  exampleKey: 'photo.blb.2',
  between: {'bacterial_leaf_blight', 'brown_spot'},
);
final testLeafAsk = EvidenceAsk(
  evidenceType: EvidenceType.leafCloseup,
  promptKey: 'ask.leaf_closeup',
  exampleKey: 'photo.blb.1',
);

// Answers each photo with the next scores in turn, then repeats the last.
final class InTurnModel implements DiagnosisModel {
  InTurnModel(this.answers);

  final List<Map<String, double>> answers;
  var _next = 0;

  @override
  String get modelVersion => 'placeholder-0.1.0';

  @override
  Future<ModelScores> score(ModelInput input) async {
    final i = _next < answers.length ? _next : answers.length - 1;
    _next++;
    return ModelScores(modelVersion: modelVersion, scores: answers[i]);
  }
}

ModelRegistry testModelsInTurn(List<Map<String, double>> answers) =>
    InMemoryModelRegistry(
      activeVersion: 'placeholder-0.1.0',
      installed: {
        'placeholder-0.1.0': InstalledModel(
          model: InTurnModel(answers),
          calibration: const Calibration(
            temperature: 1,
            defaultFloor: 0.5,
            verySureAt: 0.85,
            fairlySureAt: 0.65,
          ),
        ),
      },
    );
```

4. `testRules()` becomes:

```dart
AgronomyRules testRules() => FakeAgronomyRules(
  activeVersion: 'fixture-rice@0.1.0',
  packs: {
    'fixture-rice@0.1.0': CaseRules(
      modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
      treatments: [testBlbTreatment],
      asks: [testMarginAsk],
      defaultAsk: testLeafAsk,
      problemIds: const [
        'bacterial_leaf_blight',
        'brown_spot',
        'tungro',
        'healthy',
        'not_rice_leaf',
      ],
    ),
  },
);
```

5. Add below `location`:

```dart
// Walks the photo flow's in-between screens the quickest way: "থাক" at an ask, and
// skip incidence (phase-2b Task 7).
Future<void> settleToResult(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    final key = switch (location(tester)) {
      Routes.provisional => 'ask-enough',
      Routes.incidence => 'incidence-skip',
      _ => null,
    };
    if (key == null) return;
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }
}
```

- [ ] **Step 2: Write the failing tests**

`mobile/packages/fd_farmer_ui/test/features/evidence_loop_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/features/evidence/presentation/certainty_bar.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);

void main() {
  late FakeVoice voice;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    store = InMemoryCaseEventStore();
  });

  Future<void> start(WidgetTester tester, List<Map<String, double>> answers) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      store: store,
      copy: resultCopy(),
      models: testModelsInTurn(answers),
    );
    await go(tester, Routes.diagnose, extra: photo);
  }

  List<CaseEventType> types() => [for (final e in store.all) e.type];

  Future<void> secondPhoto(WidgetTester tester, EvidenceAsk ask) => go(
    tester,
    Routes.diagnose,
    extra: CapturedPhoto(
      path: '/files/evidence/2.jpg',
      problems: const [],
      request: CaptureRequest(caseId: store.all.first.caseId, ask: ask),
    ),
  );

  testWidgets('a look-alike shows the first answer at once, and asks for one shot', (tester) async {
    await start(tester, [lookAlikeScores]);

    expect(location(tester), Routes.provisional);
    expect(
      voice.said,
      containsAllInOrder([
        UiKeys.provisionalFirstLook,
        'problem.blb.name',
        UiKeys.bandUnsure,
        UiKeys.askOneMore,
        'ask.lesion_margin',
      ]),
    );
    expect(find.byKey(ValueKey(photoUri('blb.2'))), findsOneWidget);
    expect(types().last, CaseEventType.evidenceRequested);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('"take this photo" opens the camera for that shot, in the same case', (tester) async {
    await start(tester, [lookAlikeScores]);

    await tester.tap(find.byKey(const Key('ask-take')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.capture);
    final request = tester.widget<CaptureScreen>(find.byType(CaptureScreen)).request!;
    expect(request.caseId, store.all.first.caseId);
    expect(request.evidenceType, EvidenceType.lesionMargin);
    expect(voice.said.last, 'ask.lesion_margin');
    expect(find.byKey(const Key('ask-example')), findsOneWidget);
  });

  testWidgets('the second photo is decided with the first, then incidence, then the result', (tester) async {
    await start(tester, [lookAlikeScores, sharpScores]);
    final caseId = store.all.first.caseId;

    await secondPhoto(tester, testMarginAsk);
    expect(location(tester), Routes.incidence);
    for (final key in ['incidence-yes', 'incidence-yes', 'incidence-yes', 'incidence-no']) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    expect(location(tester), Routes.result);
    expect(
      voice.said,
      containsAllInOrder([UiKeys.bandVerySure, 'ui.incidence.3_of_4', UiKeys.urgency(Urgency.spreading)]),
    );
    expect(find.byKey(const Key('widespread')), findsOneWidget);
    expect({for (final e in store.all) e.caseId}, {caseId});
    expect(
      types(),
      containsAllInOrder([
        CaseEventType.evidenceRequested,
        CaseEventType.evidenceAdded,
        CaseEventType.inferenceRecorded,
        CaseEventType.incidenceRecorded,
        CaseEventType.diagnosisPresented,
      ]),
    );
  });

  testWidgets('"থাক" stops the loop: incidence, then a result labelled provisional', (tester) async {
    await start(tester, [lookAlikeScores]);

    await tester.tap(find.byKey(const Key('ask-enough')));
    await tester.pumpAndSettle();
    expect(location(tester), Routes.incidence);
    await tester.tap(find.byKey(const Key('incidence-skip')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.result);
    expect(voice.said, containsAll([UiKeys.resultProvisional, UiKeys.urgency(Urgency.monitor)]));
    expect(types(), contains(CaseEventType.evidenceSkipped));
  });

  testWidgets('the loop never asks a fourth time (PRD §10.5)', (tester) async {
    await start(tester, [lookAlikeScores]);

    for (var ask = 1; ask <= 3; ask++) {
      expect(location(tester), Routes.provisional, reason: 'ask $ask');
      await secondPhoto(tester, testMarginAsk);
    }

    expect(location(tester), Routes.incidence);
    expect(types().where((t) => t == CaseEventType.evidenceRequested), hasLength(3));
  });

  testWidgets('a double tap on "take this photo" opens one camera (F1)', (tester) async {
    await start(tester, [lookAlikeScores]);

    await tester.tap(find.byKey(const Key('ask-take')));
    await tester.tap(find.byKey(const Key('ask-take')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.byType(CaptureScreen), findsOneWidget);
  });

  testWidgets('the certainty bar gives TalkBack a word, never a number', (tester) async {
    final handle = tester.ensureSemantics();
    await start(tester, [lookAlikeScores]);

    final semantics = tester.getSemantics(find.byType(CertaintyBar));
    expect(semantics.label, bn(UiKeys.askCertainty));
    expect(semantics.value, isEmpty);
    handle.dispose();
  });
}
```

`mobile/packages/fd_farmer_ui/test/features/incidence_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  late FakeVoice voice;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    store = InMemoryCaseEventStore();
  });

  Future<void> reachIncidence(WidgetTester tester) async {
    tallScreen(tester);
    await pumpApp(tester, voice: voice, store: store, copy: resultCopy());
    await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Map<String, Object?> recorded() => store.all.firstWhere((e) => e.type == CaseEventType.incidenceRecorded).payload;

  testWidgets('a "very sure" answer asks about nearby plants, one plant per question', (tester) async {
    await reachIncidence(tester);

    expect(location(tester), Routes.incidence);
    expect(voice.said, containsAllInOrder([UiKeys.incidenceIntro, UiKeys.incidencePlant(1)]));
    await tap(tester, 'incidence-yes');
    expect(voice.said.last, UiKeys.incidencePlant(2));
  });

  testWidgets('the fourth answer records it and opens the result', (tester) async {
    await reachIncidence(tester);

    for (final key in ['incidence-yes', 'incidence-no', 'incidence-yes', 'incidence-yes']) {
      await tap(tester, key);
    }

    expect(location(tester), Routes.result);
    expect(recorded(), {'skipped': false, 'plants_checked': 4, 'plants_affected': 3});
  });

  testWidgets('after three plants, "that\'s enough" records three', (tester) async {
    await reachIncidence(tester);
    expect(find.byKey(const Key('incidence-done')), findsNothing);

    for (final key in ['incidence-yes', 'incidence-no', 'incidence-no']) {
      await tap(tester, key);
    }
    await tap(tester, 'incidence-done');

    expect(recorded(), {'skipped': false, 'plants_checked': 3, 'plants_affected': 1});
  });

  testWidgets('skipping never blocks: the result, with the urgency "monitor"', (tester) async {
    await reachIncidence(tester);

    await tap(tester, 'incidence-skip');

    expect(location(tester), Routes.result);
    expect(recorded(), {'skipped': true});
    expect(voice.said, contains(UiKeys.urgency(Urgency.monitor)));
  });

  testWidgets('a double tap on skip records incidence once (F1)', (tester) async {
    await reachIncidence(tester);

    await tester.tap(find.byKey(const Key('incidence-skip')));
    await tester.tap(find.byKey(const Key('incidence-skip')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(store.all.where((e) => e.type == CaseEventType.incidenceRecorded), hasLength(1));
  });
}
```

`mobile/packages/fd_farmer_ui/test/app/ui_keys_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every key a helper builds is in UiKeys.all, so the pack must have it', () {
    final built = [
      for (var n = 1; n <= Incidence.maxPlants; n++) UiKeys.incidencePlant(n),
      for (var checked = Incidence.minPlants; checked <= Incidence.maxPlants; checked++)
        for (var affected = 0; affected <= checked; affected++)
          UiKeys.incidenceSentence(Incidence(checked: checked, affected: affected)),
      for (final urgency in Urgency.values) UiKeys.urgency(urgency),
    ];

    expect(UiKeys.all, containsAll(built));
    expect(UiKeys.all.toSet(), hasLength(UiKeys.all.length), reason: 'no key twice');
  });
}
```

Run: `cd mobile && fvm flutter test packages/fd_farmer_ui -x golden`
Expected: FAIL to compile: `CaptureRequest`, `Routes.provisional`, `UiKeys.incidencePlant` and `CertaintyBar` aren't defined.

- [ ] **Step 3: Add the keys, routes and providers**

In `mobile/packages/fd_farmer_ui/lib/src/app/ui_keys.dart`, add `import 'package:fd_domain/fd_domain.dart';` and these members:

```dart
  static const provisionalFirstLook = 'ui.provisional.first_look';
  static const askOneMore = 'ui.ask.one_more';
  static const askExample = 'ui.ask.example';
  static const askTake = 'ui.ask.take';
  static const askEnough = 'ui.ask.enough';
  static const askCertainty = 'ui.ask.certainty';
  static const incidenceIntro = 'ui.incidence.intro';
  static const incidenceYes = 'ui.incidence.yes';
  static const incidenceNo = 'ui.incidence.no';
  static const incidenceDone = 'ui.incidence.done';
  static const incidenceSkip = 'ui.incidence.skip';
  static const resultWidespread = 'ui.result.widespread';
  static const resultProvisional = 'ui.result.provisional';
  static const incidencePlants = [
    'ui.incidence.plant_1',
    'ui.incidence.plant_2',
    'ui.incidence.plant_3',
    'ui.incidence.plant_4',
  ];
  // One recorded sentence per answer, because the pack has no digit clips (P2a-7).
  static const incidenceSentences = [
    'ui.incidence.0_of_3',
    'ui.incidence.1_of_3',
    'ui.incidence.2_of_3',
    'ui.incidence.3_of_3',
    'ui.incidence.0_of_4',
    'ui.incidence.1_of_4',
    'ui.incidence.2_of_4',
    'ui.incidence.3_of_4',
    'ui.incidence.4_of_4',
  ];
  static const urgencies = [
    'ui.urgency.spreading',
    'ui.urgency.some_plants',
    'ui.urgency.not_spreading',
    'ui.urgency.monitor',
  ];

  // The question for the nth plant, counting from 1.
  static String incidencePlant(int n) => 'ui.incidence.plant_$n';

  static String incidenceSentence(Incidence incidence) =>
      'ui.incidence.${incidence.affected}_of_${incidence.checked}';

  static String urgency(Urgency urgency) => 'ui.urgency.${urgency.wire}';
```

and to `all`:

```dart
    provisionalFirstLook,
    askOneMore,
    askExample,
    askTake,
    askEnough,
    askCertainty,
    incidenceIntro,
    incidenceYes,
    incidenceNo,
    incidenceDone,
    incidenceSkip,
    resultWidespread,
    resultProvisional,
    ...incidencePlants,
    ...incidenceSentences,
    ...urgencies,
```

In `router.dart`, import the two new screens, `package:fd_domain/fd_domain.dart` and `captured_photo.dart` (already imported); add to `Routes`:

```dart
  static const provisional = '/provisional';
  static const incidence = '/incidence';
```

change the capture route to

```dart
      GoRoute(
        path: Routes.capture,
        builder: (_, state) =>
            CaptureScreen(request: state.extra as CaptureRequest?),
      ),
```

and add, after the result route:

```dart
      GoRoute(
        path: Routes.provisional,
        builder: (_, state) => ProvisionalScreen(ask: state.extra! as EvidenceAsk),
      ),
      GoRoute(path: Routes.incidence, builder: (_, _) => const IncidenceScreen()),
```

In `providers.dart`, add after `presentResultProvider`:

```dart
final readCaseProvider = Provider(
  (ref) => ReadCase(
    store: ref.watch(caseEventStoreProvider),
    rules: ref.watch(agronomyRulesProvider),
    models: ref.watch(modelRegistryProvider),
  ),
);

final nextDiagnosisStepProvider = Provider(
  (ref) => NextDiagnosisStep(
    read: ref.watch(readCaseProvider),
    models: ref.watch(modelRegistryProvider),
  ),
);
```

- [ ] **Step 4: Carry the request from the camera to the diagnosis**

Replace `captured_photo.dart` with:

```dart
import 'package:fd_domain/fd_domain.dart';

// Why the camera is open: the extra photo the engine asked for, another photo in the
// same case (after "not a rice leaf"), or a new check after a "no change" follow-up.
// Null for a plain new check.
final class CaptureRequest {
  const CaptureRequest({this.caseId, this.ask, this.followsCaseId});

  final CaseId? caseId;
  final EvidenceAsk? ask;
  final CaseId? followsCaseId;

  EvidenceType get evidenceType => ask?.evidenceType ?? EvidenceType.leafCloseup;
}

// A kept photo, and what the quality check found wrong with it (empty when nothing).
final class CapturedPhoto {
  const CapturedPhoto({required this.path, required this.problems, this.request});

  final String path;
  final List<QualityProblem> problems;
  final CaptureRequest? request;
}
```

In `capture_screen.dart`:
- `CaptureScreen` gets `const CaptureScreen({super.key, this.request});` and `final CaptureRequest? request;`;
- the camera phase's `lines` become `[widget.request?.ask?.promptKey ?? UiKeys.captureShowLeaf]`;
- the camera `Column`'s children start with `if (widget.request?.ask case final ask?) ...[_AskExample(ask), const SizedBox(height: FasolSize.gap)],`;
- `_take` keeps the request: `extra: CapturedPhoto(path: kept, problems: problems, request: widget.request),`;
- add, with `import '../../../src/app/pack_photo.dart';` and `import 'package:fd_domain/fd_domain.dart';`:

```dart
// The shot being asked for, with its example photograph (flows §5.5; phase-1b
// deviation 8).
class _AskExample extends ConsumerWidget {
  const _AskExample(this.ask);

  final EvidenceAsk ask;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final example = ref.watch(activeCopyProvider).imageUri(ask.exampleKey);
    return FasolCard(
      key: const Key('ask-example'),
      tone: CardTone.alt,
      speak: [ask.promptKey],
      child: Row(
        children: [
          if (example != null) ...[
            SizedBox(width: 96, child: PackPhotoFrame(example, height: 96)),
            const SizedBox(width: FasolSize.gap),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SpokenText(UiKeys.askExample),
                SpokenText(ask.promptKey, speakOnTap: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
```

In `quality_screen.dart`, "retake" keeps the request: `context.pushReplacement(Routes.capture, extra: photo.request);`.

In `diagnose_screen.dart`, `_run` becomes:

```dart
  Future<void> _run() async {
    final request = widget.photo.request;
    final outcome = await ref.read(diagnosePhotoProvider)(
      imagePath: widget.photo.path,
      qualityProblems: widget.photo.problems,
      evidenceType: request?.evidenceType ?? EvidenceType.leafCloseup,
      caseId: request?.caseId,
      followsCaseId: request?.followsCaseId,
    );
    if (!mounted) return;
    switch (outcome) {
      case PhotoDiagnosed():
        ref.read(telemetryProvider).photoToAnswer(_sincePhoto.elapsed);
        ref.read(currentDiagnosisProvider.notifier).set(outcome);
        await _next(outcome.caseId);
      case PhotoFailed():
        setState(() => _failed = true);
    }
  }

  // The first answer is never gated (PRD §10.4): an ask, incidence, or the result.
  Future<void> _next(CaseId caseId) async {
    DiagnosisStep step = const ShowResult();
    try {
      step = await ref.read(nextDiagnosisStepProvider)(caseId);
    } catch (_) {
      // The result screen says what it can (F9).
    }
    if (!mounted) return;
    switch (step) {
      case AskForMore(:final ask):
        context.pushReplacement(Routes.provisional, extra: ask);
      case CheckIncidence():
        context.pushReplacement(Routes.incidence);
      case ShowResult():
        context.pushReplacement(Routes.result);
    }
  }
```

with `import 'package:fd_domain/fd_domain.dart';`.

- [ ] **Step 5: Write the provisional screen and the certainty bar**

`mobile/packages/fd_farmer_ui/lib/features/evidence/presentation/certainty_bar.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

// Rising certainty as a filling bar under a spoken word: never a number, a percentage or
// a step count (flows §5.5; phase-2b decision P2b-5). The progress indicator's own
// semantics would read a percentage aloud, so TalkBack gets the word only.
class CertaintyBar extends StatelessWidget {
  const CertaintyBar({super.key, required this.value, required this.labelKey});

  final double value;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Semantics(
      container: true,
      label: SpokenScope.of(context).line(labelKey).text,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SpokenText(labelKey, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: value.clamp(0.0, 1.0),
                minHeight: 12,
                color: c.accent,
                backgroundColor: c.accentSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

`mobile/packages/fd_farmer_ui/lib/features/evidence/presentation/provisional_screen.dart`:

```dart
import 'dart:async';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../capture/presentation/captured_photo.dart';
import '../../diagnose/presentation/current_diagnosis.dart';
import '../../result/presentation/band.dart';
import '../../result/presentation/other_answers.dart';
import 'certainty_bar.dart';

// The first answer, shown at once (PRD §10.4), with the one photo that would make it
// surer (rows 13–15). The farmer can stop here with "থাক" (flows §5.5).
class ProvisionalScreen extends ConsumerStatefulWidget {
  const ProvisionalScreen({super.key, required this.ask});

  final EvidenceAsk ask;

  @override
  ConsumerState<ProvisionalScreen> createState() => _ProvisionalScreenState();
}

class _ProvisionalScreenState extends ConsumerState<ProvisionalScreen> {
  var _busy = false;

  PhotoDiagnosed get _diagnosis => ref.read(currentDiagnosisProvider)!;

  ProfileId get _profileId => ref.read(activeProfileProvider)!.id;

  @override
  void initState() {
    super.initState();
    unawaited(_recordAsk());
  }

  // Showing the ask records it. The decider records nothing for a second showing, so a
  // rebuilt screen never spends another of the three asks (F1).
  Future<void> _recordAsk() async {
    try {
      await ref.read(handleCaseCommandProvider)(
        caseId: _diagnosis.caseId,
        profileId: _profileId,
        command: RequestEvidence(evidenceType: widget.ask.evidenceType),
      );
    } catch (_) {
      // The photo still helps if it's taken; nothing to show the farmer (F9).
    }
  }

  void _take() {
    if (_busy) return;
    setState(() => _busy = true);
    context.pushReplacement(
      Routes.capture,
      extra: CaptureRequest(caseId: _diagnosis.caseId, ask: widget.ask),
    );
  }

  Future<void> _enough() async {
    if (_busy) return;
    setState(() => _busy = true);
    var next = Routes.result;
    try {
      final caseId = _diagnosis.caseId;
      await ref.read(handleCaseCommandProvider)(
        caseId: caseId,
        profileId: _profileId,
        command: const SkipEvidence(),
      );
      if (await ref.read(nextDiagnosisStepProvider)(caseId) is CheckIncidence) {
        next = Routes.incidence;
      }
    } catch (_) {
      // The result screen says what it can (F9).
    }
    if (mounted) context.pushReplacement(next);
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(currentDiagnosisProvider)!.result;
    final copy = ref.watch(activeCopyProvider);
    final problem = copy.problem(result.top.problemId);
    final example = copy.imageUri(widget.ask.exampleKey);
    final answer = [
      UiKeys.provisionalFirstLook,
      if (problem != null) problem.nameKey,
      bandKey(result.band),
    ];
    return SpokenScreen(
      lines: [...answer, UiKeys.askOneMore, widget.ask.promptKey],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            speak: answer,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SpokenText(
                  UiKeys.provisionalFirstLook,
                  textAlign: TextAlign.center,
                  speakOnTap: true,
                ),
                if (problem != null)
                  SpokenText(
                    problem.nameKey,
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                    speakOnTap: true,
                  ),
                const SizedBox(height: 8),
                BandPicture(
                  filled: bandDots(result.band),
                  labelKey: bandKey(result.band),
                ),
                const SizedBox(height: FasolSize.gap),
                CertaintyBar(value: result.top.score, labelKey: UiKeys.askCertainty),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.gap),
          FasolCard(
            key: const Key('ask-card'),
            tone: CardTone.alt,
            icon: Icons.add_a_photo_outlined,
            titleKey: UiKeys.askOneMore,
            speak: [UiKeys.askOneMore, widget.ask.promptKey],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: FasolSize.gap,
              children: [
                if (example != null) PackPhotoFrame(example, height: 180),
                const SpokenText(UiKeys.askExample),
                SpokenText(widget.ask.promptKey, speakOnTap: true),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('ask-take'),
            textKey: UiKeys.askTake,
            icon: Icons.photo_camera,
            onPressed: _busy ? null : _take,
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('ask-enough'),
            textKey: UiKeys.askEnough,
            icon: Icons.check,
            primary: false,
            onPressed: _busy ? null : _enough,
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            primary: false,
            onPressed: () => askAPerson(ref),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 6: Write the incidence screen**

`mobile/packages/fd_farmer_ui/lib/features/incidence/presentation/incidence_screen.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../diagnose/presentation/current_diagnosis.dart';

// How widespread: one tap per nearby plant, 3 or 4 plants (PRD §10.5; row 16). Each
// plant is its own question. Skipping never blocks; it sets the urgency to "monitor".
class IncidenceScreen extends ConsumerStatefulWidget {
  const IncidenceScreen({super.key});

  @override
  ConsumerState<IncidenceScreen> createState() => _IncidenceScreenState();
}

class _IncidenceScreenState extends ConsumerState<IncidenceScreen> {
  final _answers = <bool>[];
  var _busy = false;

  int get _affected => _answers.where((a) => a).length;

  void _answer(bool affected) {
    if (_busy) return;
    setState(() => _answers.add(affected));
    if (_answers.length == Incidence.maxPlants) {
      _record(Incidence(checked: _answers.length, affected: _affected));
    }
  }

  Future<void> _record(Incidence incidence) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(handleCaseCommandProvider)(
        caseId: ref.read(currentDiagnosisProvider)!.caseId,
        profileId: ref.read(activeProfileProvider)!.id,
        command: RecordIncidence(incidence),
      );
    } catch (_) {
      // The result never waits on this (F9).
    }
    if (mounted) context.pushReplacement(Routes.result);
  }

  @override
  Widget build(BuildContext context) {
    final plant = _answers.length < Incidence.maxPlants
        ? _answers.length + 1
        : Incidence.maxPlants;
    final question = UiKeys.incidencePlant(plant);
    final lines = [if (plant == 1) UiKeys.incidenceIntro, question];
    return SpokenScreen(
      key: ValueKey(plant),
      lines: lines,
      body: ListView(
        children: [
          FasolCard(
            icon: Icons.grass,
            speak: lines,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: FasolSize.gap,
              children: [
                if (plant == 1)
                  const SpokenText(UiKeys.incidenceIntro, speakOnTap: true),
                SpokenText(
                  question,
                  style: Theme.of(context).textTheme.titleLarge,
                  speakOnTap: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('incidence-yes'),
            textKey: UiKeys.incidenceYes,
            icon: Icons.check_circle_outline,
            onPressed: _busy ? null : () => _answer(true),
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('incidence-no'),
            textKey: UiKeys.incidenceNo,
            icon: Icons.cancel_outlined,
            primary: false,
            onPressed: _busy ? null : () => _answer(false),
          ),
          if (_answers.length >= Incidence.minPlants) ...[
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('incidence-done'),
              textKey: UiKeys.incidenceDone,
              icon: Icons.done_all,
              primary: false,
              onPressed: _busy
                  ? null
                  : () => _record(
                      Incidence(checked: _answers.length, affected: _affected),
                    ),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          TextButton(
            key: const Key('incidence-skip'),
            onPressed: _busy ? null : () => _record(const Incidence.skipped()),
            child: const SpokenText(UiKeys.incidenceSkip),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 7: Show how widespread, and "provisional", on the result**

In `result_notifier.dart`, `ResultState` gains two fields, and `withDone` keeps them:

```dart
    this.incidence,
    this.provisional = false,
```

```dart
  // How widespread; null when it wasn't asked (not a named answer, or described).
  final Incidence? incidence;

  // The farmer stopped the loop before "very sure" (flows §5.5).
  final bool provisional;

  ResultState withDone(String stepKey) => ResultState(
    diagnosis: diagnosis,
    copy: copy,
    treatment: treatment,
    doneSteps: {...doneSteps, stepKey},
    incidence: incidence,
    provisional: provisional,
  );
```

and `build` returns `ResultState(..., incidence: shown.incidence, provisional: shown.provisional)`.

In `diagnosis_view.dart`, the spoken `lines` gain, after the `lessCertain` line:

```dart
        if (result.provisional) UiKeys.resultProvisional,
        if (result.incidence case final incidence?) ...[
          if (!incidence.skipped) UiKeys.incidenceSentence(incidence),
          UiKeys.urgency(incidence.urgency),
        ],
```

the answer card, after its `lessCertain` block:

```dart
                if (result.provisional) ...[
                  const SizedBox(height: 8),
                  const SpokenText(
                    UiKeys.resultProvisional,
                    textAlign: TextAlign.center,
                    speakOnTap: true,
                  ),
                ],
```

and after the "also maybe" card:

```dart
          if (result.incidence case final incidence?) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              key: const Key('widespread'),
              titleKey: UiKeys.resultWidespread,
              speak: [
                UiKeys.resultWidespread,
                if (!incidence.skipped) UiKeys.incidenceSentence(incidence),
                UiKeys.urgency(incidence.urgency),
              ],
              child: _Lines([
                if (!incidence.skipped)
                  SpokenText(UiKeys.incidenceSentence(incidence), speakOnTap: true),
                StatusPill(
                  textKey: UiKeys.urgency(incidence.urgency),
                  icon: Icons.trending_up,
                  tone: incidence.urgency == Urgency.spreading
                      ? PillTone.warn
                      : PillTone.gold,
                  speakOnTap: true,
                ),
              ]),
            ),
          ],
```

- [ ] **Step 8: Walk the existing tests through the new screens**

A named answer now passes incidence (and a look-alike, the ask) before the result:
- `test/features/result_test.dart`: in `diagnose()`, after `await go(tester, Routes.diagnose, extra: photo);` add `await settleToResult(tester);`.
- `test/features/restyle_test.dart`: the same line at the end of `result()`.
- `test/features/floors_test.dart`: the same line after the `go(...)` in the results loop; and add two cases to `main()`:

```dart
  testWidgets(
    'the provisional answer and its ask',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: resultCopy(), models: testModels(lookAlikeScores));
      await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
    }),
  );

  testWidgets(
    'incidence',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
    }),
  );
```

- `test/goldens/screens_golden_test.dart`: `await settleToResult(tester);` at the end of `result()`.
- `test/features/sync_badge_test.dart`: add `await settleToResult(tester);` after the `go(...)`; the count becomes `find.text('৮')`, and the comment `// Seven events (opened, evidence, inference, incidence, presented, treatment, follow-up) and one photo.`
- `test/features/diagnose_test.dart`, "a kept photo is diagnosed, written down, and the result opens": after `go(...)`, expect `Routes.incidence` and the list `[caseOpened, evidenceAdded, inferenceRecorded]`; then `await settleToResult(tester);` and expect `Routes.result` and the list `[caseOpened, evidenceAdded, inferenceRecorded, incidenceRecorded, diagnosisPresented, treatmentIssued, followUpScheduled]`. Rename it "a kept photo is diagnosed and written down; incidence, then the result".
- `test/features/capture_test.dart`: in "a usable photo is kept and goes straight to diagnosis" and "\"use anyway\" takes the photo on to diagnosis", `Routes.result` becomes `Routes.incidence`.
- `mobile/apps/farmer_app/test/p1b_vertical_slice_test.dart`: after the shutter's `pumpAndSettle()`, add

```dart
      // How widespread: skipped (Phase 2b).
      await tester.tap(find.byKey(const Key('incidence-skip')));
      await tester.pumpAndSettle();
```

  the pending list gains `CaseEventType.incidenceRecorded,` after `inferenceRecorded`; `waiting()` becomes `9`, and the sync report `(true, 8, 1)`.

- [ ] **Step 9: Run the tests to verify they pass**

Run: `cd mobile && fvm flutter test packages/fd_farmer_ui apps/farmer_app -x golden && fvm dart run tool/check_raw_strings.dart`
Expected: PASS, then `check_raw_strings: OK`.

- [ ] **Step 10: Phone checkpoint**

With the dev build on the emulator or the S23, in aeroplane mode, and `feat/model-litert` merged (so dev runs `rice-v0.1.0`): photograph a rice leaf. Record, in this task's report:
- the first answer shows at once; when it's a look-alike, the ask shows its example photo, and "take this photo" opens the camera with the prompt and the example;
- a second photo raises the certainty bar, or "থাক" goes to incidence;
- incidence asks 3 or 4 plants one at a time, and the result says how widespread;
- TalkBack on the certainty bar reads a word, not a percentage.

- [ ] **Step 11: Commit**

```bash
git add mobile/packages/fd_farmer_ui mobile/apps/farmer_app/test
git commit -m "feat(app): the provisional answer, one more photo with an example, and incidence"
```

### Task 8: the full unsure and out-of-scope screens, and "এটা ঠিক না"

Rows 17, 18 and 19. The interim screens (P1b-11) become the full ones: "not sure" says what to ask a person and offers one more photo while the case can ask; "not a rice leaf" retakes in the same case, and a second one leads with a person; a named result can be disputed.

**Files:**
- Modify: `mobile/packages/fd_farmer_ui/lib/src/app/{ui_keys,router}.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/features/result/presentation/{result_notifier,result_screen,other_answers,diagnosis_view}.dart`
- Create: `mobile/packages/fd_farmer_ui/lib/features/dispute/presentation/dispute_screen.dart`
- Test: new `mobile/packages/fd_farmer_ui/test/features/{unsure_test,out_of_scope_test,dispute_test}.dart`; `test/features/floors_test.dart`

**Interfaces:**
- Consumes: Task 6's `NextDiagnosisStep` (`ShowResult.moreAsk`), `ReadCase` (`state.outOfScopeCount`); Task 2's `RaiseDispute`; Task 3's `healthyProblemId`; Task 7's `CaptureRequest`.
- Produces: `ResultState.outOfScopeCount`, `.moreAsk`, `.disputed`, `copyWith`; `ResultNotifier.dispute() → Future<bool>`; `NotSureView({CaseId? caseId, EvidenceAsk? moreAsk})`, `NotRiceView({CaseId? caseId, bool second})`, `OtherCropScreen`, `DisputeScreen`; `Routes.dispute`, `Routes.otherCrop`; widget keys `one-more-photo`, `other-crop`, `not-right`, `new-photo`.

- [ ] **Step 1: Write the failing tests**

`mobile/packages/fd_farmer_ui/test/features/unsure_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  late FakeVoice voice;
  late FakeDialer dialer;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    dialer = FakeDialer();
    store = InMemoryCaseEventStore();
  });

  Future<void> belowTheFloor(WidgetTester tester) async {
    tallScreen(tester);
    await pumpApp(tester, voice: voice, dialer: dialer, store: store, copy: resultCopy(), models: testModels(belowFloorScores));
    await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
  }

  testWidgets('"not sure": no ranked list, what to ask a person, and a person first', (tester) async {
    await belowTheFloor(tester);

    expect(voice.said, containsAllInOrder([UiKeys.resultNotSure, UiKeys.unsureWhatToAsk]));
    expect(find.text(bn('problem.blb.name')), findsNothing);
    expect(find.text(bn('problem.brown_spot.name')), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(const Key('ask-person'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('one-more-photo'))).dy),
    );
    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
  });

  testWidgets('one more photo asks for the default shot, in the same case', (tester) async {
    await belowTheFloor(tester);

    await tester.tap(find.byKey(const Key('one-more-photo')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.capture);
    final request = tester.widget<CaptureScreen>(find.byType(CaptureScreen)).request!;
    expect(request.caseId, store.all.first.caseId);
    expect(request.ask, testLeafAsk);
    expect(store.all.last.type, CaseEventType.evidenceRequested);
  });

  testWidgets('once the case has asked three times, a new check is offered instead', (tester) async {
    await belowTheFloor(tester);
    final caseId = store.all.first.caseId;

    for (var ask = 1; ask <= 3; ask++) {
      await tester.tap(find.byKey(const Key('one-more-photo')));
      await tester.pumpAndSettle();
      await go(
        tester,
        Routes.diagnose,
        extra: CapturedPhoto(
          path: '/files/evidence/${ask + 1}.jpg',
          problems: const [],
          request: CaptureRequest(caseId: caseId, ask: testLeafAsk),
        ),
      );
    }

    expect(find.byKey(const Key('one-more-photo')), findsNothing);
    expect(find.byKey(const Key('try-again')), findsOneWidget);
  });

  testWidgets('"not sure" is never disputed: there is no named answer', (tester) async {
    await belowTheFloor(tester);

    expect(find.byKey(const Key('not-right')), findsNothing);
  });
}
```

`mobile/packages/fd_farmer_ui/test/features/out_of_scope_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  late FakeVoice voice;
  late FakeDialer dialer;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    dialer = FakeDialer();
    store = InMemoryCaseEventStore();
  });

  Future<void> start(WidgetTester tester, List<Map<String, double>> answers) async {
    tallScreen(tester);
    await pumpApp(tester, voice: voice, dialer: dialer, store: store, copy: resultCopy(), models: testModelsInTurn(answers));
    await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
  }

  Future<void> retake(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('try-again')));
    await tester.pumpAndSettle();
    final request = tester.widget<CaptureScreen>(find.byType(CaptureScreen)).request;
    await go(
      tester,
      Routes.diagnose,
      extra: CapturedPhoto(path: '/files/evidence/2.jpg', problems: const [], request: request),
    );
  }

  testWidgets('not a rice leaf: take it again in the same case, another crop, or a person', (tester) async {
    await start(tester, [notRiceScores]);

    expect(voice.said, contains(UiKeys.resultNotRice));
    for (final key in ['try-again', 'other-crop', 'ask-person']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    await tester.tap(find.byKey(const Key('try-again')));
    await tester.pumpAndSettle();
    final request = tester.widget<CaptureScreen>(find.byType(CaptureScreen)).request!;
    expect(request.caseId, store.all.first.caseId);
    expect(request.ask, isNull);
  });

  testWidgets('another crop says what this app knows, and offers the call centre', (tester) async {
    await start(tester, [notRiceScores]);

    await tester.tap(find.byKey(const Key('other-crop')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.otherCrop);
    expect(voice.said.last, UiKeys.oosOnlyRice);
    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
  });

  testWidgets('a second out-of-scope answer in the case leads with a person (row 19)', (tester) async {
    await start(tester, [notRiceScores, notRiceScores]);

    await retake(tester);

    expect(voice.said.last, UiKeys.oosSecond);
    expect(
      tester.getTopLeft(find.byKey(const Key('ask-person'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('try-again'))).dy),
    );
    final outOfScope = [
      for (final e in store.all)
        if (e.type == CaseEventType.inferenceRecorded && e.payload['abstain_reason'] == 'out_of_scope') e.caseId,
    ];
    expect(outOfScope, hasLength(2));
    expect(outOfScope.toSet(), hasLength(1), reason: 'the same case');
  });

  testWidgets('a good photo after "not a rice leaf" is answered on its own (P2b-19)', (tester) async {
    await start(tester, [notRiceScores, confidentBlb]);

    await retake(tester);

    expect(location(tester), Routes.incidence);
  });
}
```

`mobile/packages/fd_farmer_ui/test/features/dispute_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  late FakeVoice voice;
  late FakeDialer dialer;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    dialer = FakeDialer();
    store = InMemoryCaseEventStore();
  });

  Future<void> confidentResult(WidgetTester tester) async {
    tallScreen(tester);
    await pumpApp(tester, voice: voice, dialer: dialer, store: store, copy: resultCopy());
    await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
    await settleToResult(tester);
  }

  testWidgets('"এটা ঠিক না" records a dispute about what the farmer was shown', (tester) async {
    await confidentResult(tester);

    await tester.tap(find.byKey(const Key('not-right')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.dispute);
    expect(voice.said.last, UiKeys.disputeNoted);
    final dispute = store.all.last;
    expect(dispute.type, CaseEventType.disputeRaised);
    expect(dispute.payload, {'problem_id': 'bacterial_leaf_blight', 'band': 'very_sure'});
  });

  testWidgets('the dispute screen offers a person, then a new check', (tester) async {
    await confidentResult(tester);
    await tester.tap(find.byKey(const Key('not-right')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
    await tester.tap(find.byKey(const Key('new-photo')));
    await tester.pumpAndSettle();
    expect(location(tester), Routes.capture);
    expect(tester.widget<CaptureScreen>(find.byType(CaptureScreen)).request, isNull);
  });

  testWidgets('a double tap records one dispute (F1)', (tester) async {
    await confidentResult(tester);

    await tester.tap(find.byKey(const Key('not-right')));
    await tester.tap(find.byKey(const Key('not-right')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(store.all.where((e) => e.type == CaseEventType.disputeRaised), hasLength(1));
  });
}
```

Append to `mobile/packages/fd_farmer_ui/test/features/floors_test.dart`'s `main()`:

```dart
  for (final (name, scores) in [
    ('not a rice leaf, the second time', notRiceScores),
  ]) {
    testWidgets(
      name,
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        final store = InMemoryCaseEventStore();
        await pumpApp(tester, store: store, copy: resultCopy(), models: testModels(scores));
        await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
        await go(
          tester,
          Routes.diagnose,
          extra: CapturedPhoto(
            path: '/files/evidence/2.jpg',
            problems: const [],
            request: CaptureRequest(caseId: store.all.first.caseId),
          ),
        );
      }),
    );
  }

  testWidgets(
    'the dispute screen',
    (tester) => expectFloorsAfter(tester, () async {
      tallScreen(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, Routes.dispute);
    }),
  );
```

(with `import 'package:fd_application/testing.dart';` at the top of `floors_test.dart`).

Run: `cd mobile && fvm flutter test packages/fd_farmer_ui -x golden`
Expected: FAIL: `Routes.dispute`, `UiKeys.unsureWhatToAsk` and the `one-more-photo` and `not-right` keys don't exist.

- [ ] **Step 2: Add the keys and routes**

In `ui_keys.dart`, add these constants and list each in `all`:

```dart
  static const unsureWhatToAsk = 'ui.unsure.what_to_ask';
  static const unsureOneMorePhoto = 'ui.unsure.one_more_photo';
  static const oosOtherCrop = 'ui.oos.other_crop';
  static const oosOnlyRice = 'ui.oos.only_rice';
  static const oosSecond = 'ui.oos.second';
  static const resultNotRight = 'ui.result.not_right';
  static const disputeNoted = 'ui.dispute.noted';
  static const disputeNewPhoto = 'ui.dispute.new_photo';
```

In `router.dart`, add `static const dispute = '/dispute';` and `static const otherCrop = '/other-crop';` to `Routes`, and

```dart
      GoRoute(path: Routes.dispute, builder: (_, _) => const DisputeScreen()),
      GoRoute(path: Routes.otherCrop, builder: (_, _) => const OtherCropScreen()),
```

importing `dispute_screen.dart` (and `other_answers.dart` for `OtherCropScreen`).

- [ ] **Step 3: The result state says what the case can still do**

Replace `ResultState` and `ResultNotifier` in `result_notifier.dart` with:

```dart
final class ResultState {
  const ResultState({
    required this.diagnosis,
    required this.copy,
    required this.treatment,
    required this.doneSteps,
    this.incidence,
    this.provisional = false,
    this.outOfScopeCount = 0,
    this.moreAsk,
    this.disputed = false,
  });

  final PhotoDiagnosed diagnosis;

  // The copy of the pack the case opened with (plan §3.2).
  final PackCopy copy;
  final TreatmentTemplate? treatment;
  final Set<String> doneSteps;

  // How widespread; null when it wasn't asked (not a named answer, or described).
  final Incidence? incidence;

  // The farmer stopped the loop before "very sure" (flows §5.5).
  final bool provisional;

  // A second out-of-scope answer in the case leads with a person (row 19).
  final int outOfScopeCount;

  // "Not sure" can still ask for this photo (phase-2b decision P2b-7).
  final EvidenceAsk? moreAsk;
  final bool disputed;

  ResultState copyWith({Set<String>? doneSteps, bool? disputed}) => ResultState(
    diagnosis: diagnosis,
    copy: copy,
    treatment: treatment,
    doneSteps: doneSteps ?? this.doneSteps,
    incidence: incidence,
    provisional: provisional,
    outOfScopeCount: outOfScopeCount,
    moreAsk: moreAsk,
    disputed: disputed ?? this.disputed,
  );
}

final resultProvider = AsyncNotifierProvider<ResultNotifier, ResultState>(
  ResultNotifier.new,
);

class ResultNotifier extends AsyncNotifier<ResultState> {
  var _disputing = false;

  ProfileId get _profileId => ref.read(activeProfileProvider)!.id;

  @override
  Future<ResultState> build() async {
    final diagnosis = ref.watch(currentDiagnosisProvider)!;
    final copy = (await ref
        .read(catalogueProvider)
        .forVersion(diagnosis.result.contentVersion))!;
    final shown = await ref.read(presentResultProvider)(
      caseId: diagnosis.caseId,
      profileId: _profileId,
      result: diagnosis.result,
    );
    ref.read(syncTriggerProvider).syncSoon();
    final snapshot = await ref.read(readCaseProvider)(diagnosis.caseId);
    final step = diagnosis.result.abstainReason == AbstainReason.belowClassFloor
        ? await ref.read(nextDiagnosisStepProvider)(diagnosis.caseId)
        : null;
    return ResultState(
      diagnosis: diagnosis,
      copy: copy,
      treatment: shown.treatment,
      doneSteps: shown.doneSteps,
      incidence: shown.incidence,
      provisional: shown.provisional,
      outOfScopeCount: snapshot.state.outOfScopeCount,
      moreAsk: step is ShowResult ? step.moreAsk : null,
      disputed: shown.disputed,
    );
  }

  Future<void> markDone(String stepKey) async {
    final current = state.requireValue;
    final outcome = await ref.read(handleCaseCommandProvider)(
      caseId: current.diagnosis.caseId,
      profileId: _profileId,
      command: TakeAction(stepKey: stepKey),
    );
    if (outcome is CaseUpdated) {
      state = AsyncData(current.copyWith(doneSteps: {...current.doneSteps, stepKey}));
      ref.read(syncTriggerProvider).syncSoon();
    }
  }

  // Whether the dispute is on record. A second tap records nothing more (F1).
  Future<bool> dispute() async {
    final current = state.requireValue;
    if (current.disputed) return true;
    if (_disputing) return false;
    _disputing = true;
    try {
      final outcome = await ref.read(handleCaseCommandProvider)(
        caseId: current.diagnosis.caseId,
        profileId: _profileId,
        command: const RaiseDispute(),
      );
      final recorded =
          outcome is CaseUpdated ||
          (outcome is CaseCommandRejected &&
              outcome.reason == CaseRejection.alreadyDisputed);
      if (recorded) {
        state = AsyncData(current.copyWith(disputed: true));
        ref.read(syncTriggerProvider).syncSoon();
      }
      return recorded;
    } finally {
      _disputing = false;
    }
  }
}
```

- [ ] **Step 4: The full screens**

In `result_screen.dart`, drop the local `healthyProblemId` (it's `fd_domain`'s now) and make `_answer`:

```dart
  Widget _answer(ResultState result) {
    final inference = result.diagnosis.result;
    final caseId = result.diagnosis.caseId;
    return switch (inference.abstainReason) {
      AbstainReason.outOfScope => NotRiceView(
        caseId: caseId,
        second: result.outOfScopeCount >= 2,
      ),
      AbstainReason.belowClassFloor => NotSureView(
        caseId: caseId,
        moreAsk: result.moreAsk,
      ),
      null when inference.top.problemId == healthyProblemId =>
        const HealthyView(),
      null => switch (result.copy.problem(inference.top.problemId)) {
        final problem? => DiagnosisView(result: result, problem: problem),
        null => NotSureView(caseId: caseId),
      },
    };
  }
```

In `other_answers.dart`, replace `NotSureView` and `NotRiceView`, and add `OtherCropScreen` (with imports `package:fd_domain/fd_domain.dart` and `../../capture/presentation/captured_photo.dart`):

```dart
// "I'm not sure what this is": no ranked list below the floor, what to ask a person,
// and a person first (flows §5.9; row 18). One more photo while the case can still ask.
class NotSureView extends ConsumerStatefulWidget {
  const NotSureView({super.key, this.caseId, this.moreAsk});

  final CaseId? caseId;
  final EvidenceAsk? moreAsk;

  @override
  ConsumerState<NotSureView> createState() => _NotSureViewState();
}

class _NotSureViewState extends ConsumerState<NotSureView> {
  var _busy = false;

  Future<void> _oneMorePhoto(CaseId caseId, EvidenceAsk ask) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(handleCaseCommandProvider)(
        caseId: caseId,
        profileId: ref.read(activeProfileProvider)!.id,
        command: RequestEvidence(evidenceType: ask.evidenceType),
      );
    } catch (_) {
      // The photo still helps if it's taken (F9).
    }
    if (mounted) {
      context.pushReplacement(
        Routes.capture,
        extra: CaptureRequest(caseId: caseId, ask: ask),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final caseId = widget.caseId;
    final ask = widget.moreAsk;
    return SpokenScreen(
      lines: const [UiKeys.resultNotSure, UiKeys.unsureWhatToAsk, UiKeys.resultSaved],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            tone: CardTone.alt,
            speak: const [UiKeys.bandDontKnow, UiKeys.resultNotSure],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BandPicture(filled: 0, labelKey: UiKeys.bandDontKnow),
                const SizedBox(height: FasolSize.gap),
                SpokenText(
                  UiKeys.resultNotSure,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                  speakOnTap: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.gap),
          const FasolCard(
            icon: Icons.support_agent,
            speak: [UiKeys.unsureWhatToAsk],
            child: SpokenText(UiKeys.unsureWhatToAsk, speakOnTap: true),
          ),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: FasolSize.gap),
          if (caseId != null && ask != null)
            BigButton(
              key: const Key('one-more-photo'),
              textKey: UiKeys.unsureOneMorePhoto,
              icon: Icons.add_a_photo_outlined,
              primary: false,
              onPressed: _busy ? null : () => _oneMorePhoto(caseId, ask),
            )
          else
            BigButton(
              key: const Key('try-again'),
              textKey: UiKeys.resultTryAgain,
              icon: Icons.photo_camera,
              primary: false,
              onPressed: () => context.pushReplacement(Routes.capture),
            ),
          const SizedBox(height: FasolSize.pad),
          const SavedLine(),
        ],
      ),
    );
  }
}

// "This doesn't look like a rice leaf": never guess (flows §5.10; row 19). Another photo
// stays in the same case; a second out-of-scope answer leads with a person.
class NotRiceView extends ConsumerWidget {
  const NotRiceView({super.key, this.caseId, this.second = false});

  final CaseId? caseId;
  final bool second;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = second ? UiKeys.oosSecond : UiKeys.resultNotRice;
    final askPerson = BigButton(
      key: const Key('ask-person'),
      textKey: UiKeys.resultAskPerson,
      icon: Icons.call,
      primary: second,
      onPressed: () => askAPerson(ref),
    );
    final tryAgain = BigButton(
      key: const Key('try-again'),
      textKey: UiKeys.resultTryAgain,
      icon: Icons.photo_camera,
      primary: !second,
      onPressed: () => context.pushReplacement(
        Routes.capture,
        extra: caseId == null ? null : CaptureRequest(caseId: caseId),
      ),
    );
    return SpokenScreen(
      lines: [line],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            tone: CardTone.alt,
            icon: Icons.help_outline,
            speak: [line],
            child: SpokenText(
              line,
              style: Theme.of(context).textTheme.headlineSmall,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: 24),
          if (second) ...[askPerson, const SizedBox(height: FasolSize.gap), tryAgain]
          else ...[
            tryAgain,
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('other-crop'),
              textKey: UiKeys.oosOtherCrop,
              icon: Icons.grass,
              primary: false,
              onPressed: () => context.push(Routes.otherCrop),
            ),
            const SizedBox(height: FasolSize.gap),
            askPerson,
          ],
        ],
      ),
    );
  }
}

// "Another crop": what this app knows, and the call centre (flows §5.10).
class OtherCropScreen extends ConsumerWidget {
  const OtherCropScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.oosOnlyRice],
    body: ListView(
      children: [
        const FasolCard(
          icon: Icons.grass,
          speak: [UiKeys.oosOnlyRice],
          child: SpokenText(UiKeys.oosOnlyRice, speakOnTap: true),
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          primary: false,
          onPressed: () => context.go(Routes.home),
        ),
      ],
    ),
  );
}
```

Create `mobile/packages/fd_farmer_ui/lib/features/dispute/presentation/dispute_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// After "এটা ঠিক না": the objection is noted, and a person is offered now (plan §2.1;
// phase-2b decision P2b-10). Nothing here says it was sent: Phase 2c routes disputes.
class DisputeScreen extends ConsumerWidget {
  const DisputeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.disputeNoted],
    body: ListView(
      children: [
        const FasolCard(
          icon: Icons.edit_note,
          speak: [UiKeys.disputeNoted],
          child: SpokenText(UiKeys.disputeNoted, speakOnTap: true),
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('new-photo'),
          textKey: UiKeys.disputeNewPhoto,
          icon: Icons.photo_camera,
          primary: false,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          primary: false,
          onPressed: () => context.go(Routes.home),
        ),
      ],
    ),
  );
}
```

In `diagnosis_view.dart`, add after the `ask-person` `BigButton`:

```dart
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('not-right'),
            textKey: UiKeys.resultNotRight,
            icon: Icons.feedback_outlined,
            primary: false,
            onPressed: () async {
              if (await ref.read(resultProvider.notifier).dispute() &&
                  context.mounted) {
                context.push(Routes.dispute);
              }
            },
          ),
```

with `import 'package:go_router/go_router.dart';` and `import '../../../src/app/router.dart';`.

- [ ] **Step 5: Run the tests to verify they pass**

Run: `cd mobile && fvm flutter test packages/fd_farmer_ui -x golden && fvm dart run tool/check_raw_strings.dart`
Expected: PASS, then `check_raw_strings: OK`.

- [ ] **Step 6: Commit**

```bash
git add mobile/packages/fd_farmer_ui
git commit -m "feat(app): the full unsure and out-of-scope screens; a second out-of-scope leads with a person; dispute"
```

### Task 9: the Diagnose entry and the describe path

Rows 7 and 11. Diagnose offers a photo (the default, largest) and "describe it"; the describe path asks the plant part, the closest symptom picture, then 3–5 yes/no questions, and reaches a result capped at "fairly sure" with the person first. "ছবি তুলতে পারছি না" and a denied camera lead here (phase-1b deviation 7).

**Files:**
- Modify: `mobile/packages/fd_farmer_ui/lib/src/app/{ui_keys,router,providers}.dart`
- Create: `mobile/packages/fd_farmer_ui/lib/features/start/presentation/start_screen.dart`
- Create: `mobile/packages/fd_farmer_ui/lib/features/describe/presentation/describe_screen.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/features/shell/presentation/app_shell.dart`, `features/home/presentation/home_screen.dart`, `features/capture/presentation/capture_screen.dart`, `features/result/presentation/{other_answers,diagnosis_view}.dart`, `features/dispute/presentation/dispute_screen.dart`
- Test: `mobile/packages/fd_farmer_ui/test/support/harness.dart`; new `test/features/describe_test.dart`; updated `test/features/{home_test,shell_test,capture_test,floors_test,restyle_test}.dart`, `test/goldens/screens_golden_test.dart`

**Interfaces:**
- Consumes: Task 6's `DescribeCase`, `Described`; Task 4's `DescribeCopy`, `DescribeIcon`; Task 3's `DescribeScorer.isDescribed`.
- Produces: `Routes.start` (`/start`), `Routes.describe` (`/describe`); `describeCaseProvider`; widget keys `start-photo`, `start-describe`, `part-<id>`, `symptom-<id>`, `symptom-none`, `answer-yes`, `answer-no`, `describe-instead`.

- [ ] **Step 1: Extend the harness**

In `harness.dart`:
1. Add to `testPackKeys`: `'describe.part.leaf', 'describe.part.whole_plant', 'describe.symptom.margin_streaks', 'describe.symptom.brown_spots', 'describe.symptom.yellow_orange', 'describe.symptom.stunted', 'describe.q.spread_fast', 'describe.q.neighbours_affected', 'describe.q.rain_or_flood'`.
2. Pass `describe: testDescribeCopy()` to `PackCopy` in `testCopy`, and `describe: testDescribeRules` to the `CaseRules` in `testRules()`.
3. Add:

```dart
// The fixture pack's describe rules (content/packs/fixture-rice/describe/rules.yaml).
final testDescribeRules = DescribeRules(
  floor: 0.5,
  fairlySureAt: 0.65,
  symptoms: [
    DescribeSymptom(id: 'margin_streaks', part: 'leaf', scores: const {'bacterial_leaf_blight': 0.6, 'brown_spot': 0.15, 'tungro': 0.15, 'healthy': 0.1}),
    DescribeSymptom(id: 'brown_spots', part: 'leaf', scores: const {'brown_spot': 0.6, 'bacterial_leaf_blight': 0.2, 'tungro': 0.1, 'healthy': 0.1}),
    DescribeSymptom(id: 'yellow_orange', part: 'leaf', scores: const {'tungro': 0.6, 'bacterial_leaf_blight': 0.15, 'brown_spot': 0.15, 'healthy': 0.1}),
    DescribeSymptom(id: 'stunted', part: 'whole_plant', scores: const {'tungro': 0.7, 'bacterial_leaf_blight': 0.1, 'brown_spot': 0.1, 'healthy': 0.1}),
  ],
  questions: [
    DescribeQuestion(id: 'spread_fast', yes: const {'bacterial_leaf_blight': 1.5, 'tungro': 1.3}, no: const {'brown_spot': 1.3, 'healthy': 1.2}),
    DescribeQuestion(id: 'neighbours_affected', yes: const {'bacterial_leaf_blight': 1.3, 'tungro': 1.5, 'brown_spot': 1.2}, no: const {'healthy': 1.5}),
    DescribeQuestion(id: 'rain_or_flood', yes: const {'bacterial_leaf_blight': 1.6}, no: const {'brown_spot': 1.2}),
  ],
);

DescribeCopy testDescribeCopy() => DescribeCopy(
  parts: const [
    DescribePartCopy(id: 'leaf', nameKey: 'describe.part.leaf', icon: DescribeIcon.leaf),
    DescribePartCopy(id: 'whole_plant', nameKey: 'describe.part.whole_plant', icon: DescribeIcon.wholePlant),
  ],
  symptoms: [
    DescribeSymptomCopy(id: 'margin_streaks', part: 'leaf', nameKey: 'describe.symptom.margin_streaks', imageUri: photoUri('blb.1')),
    DescribeSymptomCopy(id: 'brown_spots', part: 'leaf', nameKey: 'describe.symptom.brown_spots', imageUri: photoUri('brown_spot.1')),
    DescribeSymptomCopy(id: 'yellow_orange', part: 'leaf', nameKey: 'describe.symptom.yellow_orange', imageUri: photoUri('tungro.1')),
    DescribeSymptomCopy(id: 'stunted', part: 'whole_plant', nameKey: 'describe.symptom.stunted', imageUri: photoUri('tungro.1')),
  ],
  questions: const [
    DescribeQuestionCopy(id: 'spread_fast', key: 'describe.q.spread_fast'),
    DescribeQuestionCopy(id: 'neighbours_affected', key: 'describe.q.neighbours_affected'),
    DescribeQuestionCopy(id: 'rain_or_flood', key: 'describe.q.rain_or_flood'),
  ],
);
```

- [ ] **Step 2: Write the failing tests**

`mobile/packages/fd_farmer_ui/test/features/describe_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  late FakeVoice voice;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    store = InMemoryCaseEventStore();
  });

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> openDescribe(WidgetTester tester) async {
    tallScreen(tester);
    await pumpApp(tester, voice: voice, store: store, copy: resultCopy());
    await tap(tester, 'tab-diagnose');
    await tap(tester, 'start-describe');
  }

  List<CaseEventType> types() => [for (final e in store.all) e.type];

  testWidgets('Diagnose offers a photo first and largest, then describing it (row 7)', (tester) async {
    await pumpApp(tester, voice: voice);

    await tap(tester, 'tab-diagnose');

    expect(location(tester), Routes.start);
    expect(voice.said.last, UiKeys.startQuestion);
    final photo = tester.getRect(find.byKey(const Key('start-photo')));
    final describe = tester.getRect(find.byKey(const Key('start-describe')));
    expect(photo.top, lessThan(describe.top));
    await tap(tester, 'start-photo');
    expect(location(tester), Routes.capture);
  });

  testWidgets('part, symptom, three questions, then an answer capped at "fairly sure"', (tester) async {
    await openDescribe(tester);

    expect(voice.said.last, UiKeys.describePart);
    await tap(tester, 'part-leaf');
    expect(voice.said.last, UiKeys.describeSymptom);
    expect(find.byKey(const Key('symptom-stunted')), findsNothing, reason: 'a whole-plant symptom');
    await tap(tester, 'symptom-margin_streaks');
    expect(voice.said.last, 'describe.q.spread_fast');
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'answer-yes');
    }

    expect(location(tester), Routes.result);
    expect(voice.said, containsAllInOrder([UiKeys.resultLikely, 'problem.blb.name', UiKeys.bandFairlySure, UiKeys.describeLowerCeiling]));
    expect(
      tester.getTopLeft(find.byKey(const Key('ask-person'))).dy,
      lessThan(tester.getTopLeft(find.text(bn(UiKeys.resultPlan))).dy),
      reason: 'a person comes first on a described answer',
    );
    expect(types(), [
      CaseEventType.caseOpened,
      CaseEventType.contextAnswered,
      CaseEventType.contextAnswered,
      CaseEventType.contextAnswered,
      CaseEventType.contextAnswered,
      CaseEventType.contextAnswered,
      CaseEventType.inferenceRecorded,
      CaseEventType.diagnosisPresented,
      CaseEventType.treatmentIssued,
      CaseEventType.followUpScheduled,
    ]);
  });

  testWidgets('none of the pictures: no questions, and "not sure"', (tester) async {
    await openDescribe(tester);

    await tap(tester, 'part-leaf');
    await tap(tester, 'symptom-none');

    expect(location(tester), Routes.result);
    expect(voice.said, contains(UiKeys.resultNotSure));
    expect(types(), isNot(contains(CaseEventType.treatmentIssued)));
    expect(types().where((t) => t == CaseEventType.contextAnswered), hasLength(2));
  });

  testWidgets('a double tap on the last answer describes once (F1)', (tester) async {
    await openDescribe(tester);
    await tap(tester, 'part-leaf');
    await tap(tester, 'symptom-margin_streaks');
    await tap(tester, 'answer-no');
    await tap(tester, 'answer-no');

    await tester.tap(find.byKey(const Key('answer-no')));
    await tester.tap(find.byKey(const Key('answer-no')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(types().where((t) => t == CaseEventType.caseOpened), hasLength(1));
  });

  testWidgets('"not sure" offers describing it instead', (tester) async {
    tallScreen(tester);
    await pumpApp(tester, copy: resultCopy(), models: testModels(belowFloorScores));
    await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));

    await tap(tester, 'describe-instead');

    expect(location(tester), Routes.describe);
  });
}
```

In `test/features/home_test.dart`, "Diagnose Now opens the camera" becomes "Diagnose Now asks how to show the plant": it expects `Routes.start`. In `test/features/shell_test.dart`, "Diagnose in the bar opens the camera, not a tab" becomes "Diagnose in the bar asks how to show the plant": it expects `Routes.start`.

In `test/features/capture_test.dart`:
- `openCamera` taps `diagnose-now`, `pumpAndSettle`, then taps `start-photo` and `pumpAndSettle`s again;
- "camera denied: one sentence, and a person to ask" becomes:

```dart
  testWidgets('camera denied: what is lost, then the describe path, and a person', (
    tester,
  ) async {
    final dialer = FakeDialer();
    camera = FakeCaptureCamera(startsWith: CameraStart.denied);
    await pump(tester, dialer: dialer);
    await openCamera(tester);

    expect(voice.said.last, UiKeys.captureDeniedDescribe);
    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
    await tester.tap(find.byKey(const Key('describe-instead')));
    await tester.pumpAndSettle();
    expect(location(tester), Routes.describe);
  });
```

- "\"I can't take a photo\" is always there, and leads to help" becomes "…, and leads to the describe path", expecting `Routes.describe`.

In `test/features/floors_test.dart`, "the camera" and "storage low" also tap `start-photo` after `diagnose-now`; add:

```dart
  testWidgets(
    'the Diagnose choice',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('diagnose-now')));
      await tester.pumpAndSettle();
    }),
  );

  for (final taps in [
    <String>[],
    ['part-leaf'],
    ['part-leaf', 'symptom-margin_streaks'],
  ]) {
    testWidgets(
      'the describe path after ${taps.length} answers',
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        await pumpApp(tester);
        await go(tester, Routes.describe);
        for (final key in taps) {
          await tester.tap(find.byKey(Key(key)));
          await tester.pumpAndSettle();
        }
      }),
    );
  }
```

In `test/features/restyle_test.dart` ("the shutter is a round camera button") and `test/goldens/screens_golden_test.dart` ("camera", "storage low"), tap `start-photo` and `pumpAndSettle` after `diagnose-now`.

Run: `cd mobile && fvm flutter test packages/fd_farmer_ui -x golden`
Expected: FAIL: `Routes.start`, `Routes.describe` and the new keys don't exist.

- [ ] **Step 3: Keys, routes and the provider**

In `ui_keys.dart`, add and list in `all`:

```dart
  static const startQuestion = 'ui.start.question';
  static const startPhoto = 'ui.start.photo';
  static const startDescribe = 'ui.start.describe';
  static const describePart = 'ui.describe.part';
  static const describeSymptom = 'ui.describe.symptom';
  static const describeNone = 'ui.describe.none';
  static const describeYes = 'ui.describe.yes';
  static const describeNo = 'ui.describe.no';
  static const describeLowerCeiling = 'ui.describe.lower_ceiling';
  static const captureDeniedDescribe = 'ui.capture.denied_describe';
```

In `router.dart`, add `static const start = '/start';` and `static const describe = '/describe';`, and

```dart
      GoRoute(path: Routes.start, builder: (_, _) => const StartScreen()),
      GoRoute(path: Routes.describe, builder: (_, _) => const DescribeScreen()),
```

In `providers.dart`, add after `diagnosePhotoProvider`:

```dart
final describeCaseProvider = Provider(
  (ref) => DescribeCase(
    profiles: ref.watch(profileStoreProvider),
    ids: ref.watch(idGeneratorProvider),
    cases: ref.watch(handleCaseCommandProvider),
    rules: ref.watch(agronomyRulesProvider),
    models: ref.watch(modelRegistryProvider),
  ),
);
```

- [ ] **Step 4: The Diagnose choice, and the ways into the describe path**

`mobile/packages/fd_farmer_ui/lib/features/start/presentation/start_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// Diagnose: a photo, the default and the largest; or describing it without one (row 7;
// phase-2b decision P2b-9). Phase 2c adds the voice note here.
class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: const [UiKeys.startQuestion],
    body: ListView(
      children: [
        FasolCard(
          speak: const [UiKeys.startQuestion],
          child: SpokenText(
            UiKeys.startQuestion,
            style: Theme.of(context).textTheme.titleLarge,
            speakOnTap: true,
          ),
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('start-photo'),
          textKey: UiKeys.startPhoto,
          icon: Icons.photo_camera,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('start-describe'),
          textKey: UiKeys.startDescribe,
          icon: Icons.list_alt,
          primary: false,
          onPressed: () => context.pushReplacement(Routes.describe),
        ),
      ],
    ),
  );
}
```

In `app_shell.dart`, `_DiagnoseButton` pushes `Routes.start`, and the class comment becomes `// Home · Gallery · Diagnose · Help · Me (amendment-04; PRD §21 had Khata). Diagnose is a raised centre that asks how to show the plant (row 7); it isn't a tab. ...`. In `home_screen.dart`, `diagnose-now` pushes `Routes.start`.

In `capture_screen.dart`:
- `cant-take-photo` does `context.pushReplacement(Routes.describe)`, and the comment above it becomes `// Never trap someone at the camera (flows §5.2): the describe path (phase-1b deviation 7).`;
- the denied phase becomes:

```dart
    _Phase.denied => SpokenScreen(
      key: const ValueKey('denied'),
      lines: const [UiKeys.captureDeniedDescribe],
      body: ListView(
        children: [
          const FasolCard(
            tone: CardTone.warn,
            icon: Icons.no_photography_outlined,
            speak: [UiKeys.captureDeniedDescribe],
            child: SpokenText(UiKeys.captureDeniedDescribe, speakOnTap: true),
          ),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('describe-instead'),
            textKey: UiKeys.startDescribe,
            icon: Icons.list_alt,
            onPressed: () => context.pushReplacement(Routes.describe),
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            primary: false,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            textKey: UiKeys.goHome,
            icon: Icons.home_outlined,
            primary: false,
            onPressed: () => context.go(Routes.home),
          ),
        ],
      ),
    ),
```

In `NotSureView` (`other_answers.dart`) and `DisputeScreen`, add before the `SavedLine` (NotSureView) or the `go-home` button (DisputeScreen):

```dart
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('describe-instead'),
            textKey: UiKeys.startDescribe,
            icon: Icons.list_alt,
            primary: false,
            onPressed: () => context.pushReplacement(Routes.describe),
          ),
```

- [ ] **Step 5: Write the describe path**

`mobile/packages/fd_farmer_ui/lib/features/describe/presentation/describe_screen.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../diagnose/presentation/current_diagnosis.dart';

// The describe path (flows §7; row 11): the plant part, the closest symptom picture, then
// the pack's yes/no questions, one per screen, answered by tap (phase-2b decision P2b-9).
// The answers are written together at the end (DescribeCase).
class DescribeScreen extends ConsumerStatefulWidget {
  const DescribeScreen({super.key});

  @override
  ConsumerState<DescribeScreen> createState() => _DescribeScreenState();
}

class _DescribeScreenState extends ConsumerState<DescribeScreen> {
  String? _part;
  var _symptomChosen = false;
  String? _symptom;
  final _answers = <String, bool>{};
  var _busy = false;
  var _failed = false;

  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _busy = true);
    DescribeOutcome? outcome;
    try {
      outcome = await ref.read(describeCaseProvider)(
        partId: _part!,
        symptomId: _symptom,
        answers: Map.of(_answers),
      );
    } catch (_) {
      // Said below, with a person to ask (F9).
    }
    if (!mounted) return;
    if (outcome case Described(:final caseId, :final result)) {
      ref
          .read(currentDiagnosisProvider.notifier)
          .set(PhotoDiagnosed(caseId: caseId, result: result, lessCertain: false));
      context.pushReplacement(Routes.result);
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  void _chooseSymptom(String? id) {
    if (_busy || _symptomChosen) return;
    setState(() {
      _symptom = id;
      _symptomChosen = true;
    });
    // No matching picture: the questions can't point anywhere, so none are asked.
    if (id == null) _finish();
  }

  void _answer(DescribeQuestionCopy question, bool yes, int total) {
    if (_busy || _answers.containsKey(question.id)) return;
    setState(() => _answers[question.id] = yes);
    if (_answers.length == total) _finish();
  }

  @override
  Widget build(BuildContext context) {
    final describe = ref.watch(activeCopyProvider).describe;
    if (describe == null || _failed) return _failedScreen();
    if (_part == null) return _partStep(describe);
    if (!_symptomChosen) return _symptomStep(describe);
    final question = describe.questions.firstWhere(
      (q) => !_answers.containsKey(q.id),
      orElse: () => describe.questions.last,
    );
    return _questionStep(question, describe.questions.length);
  }

  Widget _heading(String key) => FasolCard(
    speak: [key],
    child: SpokenText(
      key,
      style: Theme.of(context).textTheme.titleLarge,
      speakOnTap: true,
    ),
  );

  Widget _partStep(DescribeCopy describe) => SpokenScreen(
    key: const ValueKey('part'),
    lines: const [UiKeys.describePart],
    body: ListView(
      children: [
        _heading(UiKeys.describePart),
        const SizedBox(height: FasolSize.gap),
        for (final part in describe.parts)
          ChoiceTile(
            key: Key('part-${part.id}'),
            textKey: part.nameKey,
            icon: _icon(part.icon),
            onTap: () => setState(() => _part = part.id),
          ),
      ],
    ),
  );

  Widget _symptomStep(DescribeCopy describe) => SpokenScreen(
    key: const ValueKey('symptom'),
    lines: const [UiKeys.describeSymptom],
    body: ListView(
      children: [
        _heading(UiKeys.describeSymptom),
        const SizedBox(height: FasolSize.gap),
        for (final symptom in describe.symptomsFor(_part!))
          _SymptomTile(
            key: Key('symptom-${symptom.id}'),
            symptom: symptom,
            onTap: () => _chooseSymptom(symptom.id),
          ),
        ChoiceTile(
          key: const Key('symptom-none'),
          textKey: UiKeys.describeNone,
          icon: Icons.help_outline,
          onTap: () => _chooseSymptom(null),
        ),
      ],
    ),
  );

  Widget _questionStep(DescribeQuestionCopy question, int total) => SpokenScreen(
    key: ValueKey('question-${question.id}'),
    lines: [question.key],
    body: ListView(
      children: [
        _heading(question.key),
        const SizedBox(height: FasolSize.pad),
        BigButton(
          key: const Key('answer-yes'),
          textKey: UiKeys.describeYes,
          icon: Icons.check_circle_outline,
          onPressed: _busy ? null : () => _answer(question, true, total),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('answer-no'),
          textKey: UiKeys.describeNo,
          icon: Icons.cancel_outlined,
          primary: false,
          onPressed: _busy ? null : () => _answer(question, false, total),
        ),
      ],
    ),
  );

  Widget _failedScreen() => SpokenScreen(
    key: const ValueKey('failed'),
    lines: const [UiKeys.diagnoseFailed],
    body: ListView(
      children: [
        const FasolCard(
          tone: CardTone.warn,
          icon: Icons.error_outline,
          speak: [UiKeys.diagnoseFailed],
          child: SpokenText(UiKeys.diagnoseFailed, speakOnTap: true),
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          primary: false,
          onPressed: () => context.go(Routes.home),
        ),
      ],
    ),
  );

  static IconData _icon(DescribeIcon icon) => switch (icon) {
    DescribeIcon.leaf => Icons.eco_outlined,
    DescribeIcon.stem => Icons.linear_scale,
    DescribeIcon.panicle => Icons.grain,
    DescribeIcon.wholePlant => Icons.grass,
  };
}

// A symptom picture and its words: one tap answers the screen (flows §7).
class _SymptomTile extends StatelessWidget {
  const _SymptomTile({super.key, required this.symptom, required this.onTap});

  final DescribeSymptomCopy symptom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FasolSize.cardRadius),
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(FasolSize.gap),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: FasolSize.gap,
              children: [
                PackPhotoFrame(symptom.imageUri, height: 140),
                SpokenText(
                  symptom.nameKey,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 6: A described answer puts a person first**

In `diagnosis_view.dart`, `import 'package:fd_domain/fd_domain.dart';` is already there; at the top of `build` add `final described = DescribeScorer.isDescribed(inference);`. The `lines` gain `if (described) UiKeys.describeLowerCeiling,` after the band. In the answer card, after the band picture:

```dart
                if (described) ...[
                  const SizedBox(height: 8),
                  const SpokenText(
                    UiKeys.describeLowerCeiling,
                    textAlign: TextAlign.center,
                    speakOnTap: true,
                  ),
                ],
```

After the answer card, add

```dart
          if (described) ...[
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('ask-person'),
              textKey: UiKeys.resultAskPerson,
              icon: Icons.call,
              onPressed: () => askAPerson(ref),
            ),
          ],
```

and the bottom `ask-person` button becomes `if (!described) BigButton(...)` (so the key appears once).

- [ ] **Step 7: Run the tests to verify they pass**

Run: `cd mobile && fvm flutter test packages/fd_farmer_ui apps/farmer_app -x golden && fvm dart run tool/check_raw_strings.dart`
Expected: PASS, then `check_raw_strings: OK`. (`first_run_test`'s "three taps reach the camera" is unchanged: first run ends at the camera the farmer just allowed.)

- [ ] **Step 8: Phone checkpoint**

With the dev build in aeroplane mode, record in this task's report: Diagnose asks how to show the plant; the describe path is spoken step by step and reaches a result with "ask a person" first; "ছবি তুলতে পারছি না" and a denied camera (deny it in the app's settings) both lead here; each screen's taps are ≥ 48dp with TalkBack on.

- [ ] **Step 9: Commit**

```bash
git add mobile/packages/fd_farmer_ui
git commit -m "feat(app): Diagnose offers a photo or describing it; the describe path"
```

### Task 10: the follow-up question, its four answers, and the Home card

Rows 5, 24 and 25. A due follow-up shows on Home and opens "আপনার ধান এখন কেমন আছে?" with four picture answers. "Worse" leads with a person, and the case stays open for them; "no change" starts a new photo check linked to the old case. The first treatment asks, once, to allow reminders. A tapped notification opens its follow-up (Task 11 sends them).

**Files:**
- Modify: `mobile/packages/fd_farmer_ui/lib/src/app/{ui_keys,router,providers,fasol_app}.dart`
- Create: `mobile/packages/fd_farmer_ui/lib/src/platform/{notification_permission,follow_up_taps}.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/fd_farmer_ui.dart` (exports)
- Create: `mobile/packages/fd_farmer_ui/lib/features/follow_up/presentation/follow_up_screen.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/features/home/presentation/home_screen.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/features/result/presentation/{result_notifier,diagnosis_view}.dart`
- Test: `mobile/packages/fd_farmer_ui/test/support/harness.dart`; new `test/features/follow_up_test.dart`; `test/features/floors_test.dart`

**Interfaces:**
- Consumes: Task 6's `RebuildReminders`, `DueFollowUps`, `ReminderScheduler`, `FakeReminderScheduler`, `PresentedResult.newFollowUp`; Task 2's `RecordOutcome`, `Outcome`; Task 7's `CaptureRequest`.
- Produces:
  - `NotificationPermission { granted(), request() }` and `NoNotificationPermission`; `FollowUpTaps { launchedWith(), taps }` and `NoFollowUpTaps`;
  - `reminderSchedulerProvider`, `rebuildRemindersProvider`, `dueFollowUpsProvider`, `notificationPermissionProvider`, `followUpTapsProvider`;
  - `Routes.followUp(CaseId)` (`/follow-up/:caseId`); `UiKeys.followUpAnswer(Outcome)`, `UiKeys.outcomeResponse(Outcome)`, `UiKeys.notifyTitle`, `.notifyBody`, `.notifyChannel`;
  - `ResultState.newFollowUp`, `.offerReminders`, `.remindCardOpen`; `ResultNotifier.allowReminders()`, `.notNow()`;
  - widget keys `follow-up-card`, `follow-up-open`, `outcome-<wire>`, `take-photo`, `remind-card`, `remind-allow`, `remind-not-now`.

- [ ] **Step 1: Extend the harness**

In `harness.dart`, add `import 'dart:async';` and:

```dart
final class FakeNotificationPermission implements NotificationPermission {
  FakeNotificationPermission({this.isGranted = false, this.grantsOnRequest = true});

  bool isGranted;
  final bool grantsOnRequest;
  var requests = 0;

  @override
  Future<bool> granted() async => isGranted;

  @override
  Future<bool> request() async {
    requests++;
    isGranted = grantsOnRequest;
    return isGranted;
  }
}

final class FakeFollowUpTaps implements FollowUpTaps {
  FakeFollowUpTaps({this.launched});

  final CaseId? launched;
  final _taps = StreamController<CaseId>.broadcast();

  void tap(CaseId caseId) => _taps.add(caseId);

  @override
  Future<CaseId?> launchedWith() async => launched;

  @override
  Stream<CaseId> get taps => _taps.stream;
}

// A treated case, as the result screen leaves it: due three days after `at`.
Future<CaseId> treatedCase(
  InMemoryCaseEventStore store,
  SequentialIds ids,
  DateTime at,
) async {
  final cases = HandleCaseCommand(
    store: store,
    rules: testRules(),
    models: testModels(),
    clock: FixedClock(at),
    ids: ids,
    device: testDevice,
  );
  final caseId = ids.newCaseId();
  for (final command in [
    const OpenCase(cropId: 'rice', unionId: 'fixture-union-1'),
    PresentDiagnosis(
      problemId: 'bacterial_leaf_blight',
      band: ConfidenceBand.verySure,
      presentedAt: at,
    ),
  ]) {
    await cases(caseId: caseId, profileId: testProfile.id, command: command);
  }
  return caseId;
}
```

`pumpApp` gains `FakeReminderScheduler? reminders, FakeNotificationPermission? permission, FakeFollowUpTaps? followUpTaps` and these overrides:

```dart
        reminderSchedulerProvider.overrideWithValue(reminders ?? FakeReminderScheduler()),
        notificationPermissionProvider.overrideWithValue(permission ?? FakeNotificationPermission()),
        if (followUpTaps != null) followUpTapsProvider.overrideWithValue(followUpTaps),
```

- [ ] **Step 2: Write the failing tests**

`mobile/packages/fd_farmer_ui/test/features/follow_up_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_screen.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

// Presented at 08:00 UTC on 28 September: due on 1 October, from midnight in Dhaka.
final presented = DateTime.utc(2026, 9, 28, 8);
final dueDay = DateTime.utc(2026, 10, 1, 3);

void main() {
  late FakeVoice voice;
  late FakeDialer dialer;
  late InMemoryCaseEventStore store;
  late SequentialIds ids;
  late MutableClock clock;
  late FakeReminderScheduler reminders;

  setUp(() {
    voice = FakeVoice();
    dialer = FakeDialer();
    store = InMemoryCaseEventStore();
    ids = SequentialIds();
    clock = MutableClock()..time = dueDay;
    reminders = FakeReminderScheduler();
  });

  Future<CaseId> pumpWithFollowUp(WidgetTester tester, {FakeFollowUpTaps? taps}) async {
    final caseId = await treatedCase(store, ids, presented);
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      dialer: dialer,
      store: store,
      ids: ids,
      clock: clock,
      copy: resultCopy(),
      reminders: reminders,
      followUpTaps: taps,
    );
    return caseId;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  List<CaseEventType> types(CaseId caseId) => [
    for (final e in store.all)
      if (e.caseId == caseId) e.type,
  ];

  testWidgets('a due follow-up leads Home, and opens its question (rows 5, 24)', (tester) async {
    final caseId = await pumpWithFollowUp(tester);

    expect(find.byKey(const Key('follow-up-card')), findsOneWidget);
    expect(voice.said.first, UiKeys.homeFollowUpDue);
    await tap(tester, 'follow-up-open');

    expect(location(tester), Routes.followUp(caseId));
    expect(voice.said.last, UiKeys.followUpQuestion);
    for (final outcome in Outcome.values) {
      expect(find.byKey(Key('outcome-${outcome.wire}')), findsOneWidget);
    }
  });

  testWidgets('before its day there is no card', (tester) async {
    clock.time = DateTime.utc(2026, 9, 30, 17);
    await pumpWithFollowUp(tester);

    expect(find.byKey(const Key('follow-up-card')), findsNothing);
  });

  testWidgets('"worse" is recorded, the case stays open, and a person comes first (row 25)', (tester) async {
    final caseId = await pumpWithFollowUp(tester);
    await go(tester, Routes.followUp(caseId));

    await tap(tester, 'outcome-worse');

    expect(voice.said.last, UiKeys.outcomeResponse(Outcome.worse));
    expect(types(caseId).last, CaseEventType.outcomeRecorded);
    expect(types(caseId), isNot(contains(CaseEventType.caseClosed)));
    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
    expect(reminders.calls, greaterThanOrEqualTo(1));
    expect(reminders.scheduled, isEmpty, reason: 'an answered follow-up has no reminders');
  });

  testWidgets('"resolved" and "improving" close the case', (tester) async {
    for (final outcome in [Outcome.resolved, Outcome.improving]) {
      store = InMemoryCaseEventStore();
      final caseId = await pumpWithFollowUp(tester);
      await go(tester, Routes.followUp(caseId));

      await tap(tester, 'outcome-${outcome.wire}');

      expect(types(caseId).last, CaseEventType.caseClosed, reason: outcome.wire);
      expect(voice.said.last, UiKeys.outcomeResponse(outcome));
    }
  });

  testWidgets('"no change" closes it and starts a new photo check linked to it', (tester) async {
    final caseId = await pumpWithFollowUp(tester);
    await go(tester, Routes.followUp(caseId));
    await tap(tester, 'outcome-no_change');

    await tap(tester, 'take-photo');
    final request = tester.widget<CaptureScreen>(find.byType(CaptureScreen)).request!;
    expect(request.followsCaseId, caseId);
    expect(request.caseId, isNull);
    await go(tester, Routes.diagnose, extra: CapturedPhoto(path: '/files/evidence/2.jpg', problems: const [], request: request));

    expect(types(caseId).last, CaseEventType.caseClosed);
    final opened = store.all.lastWhere((e) => e.type == CaseEventType.caseOpened);
    expect(opened.caseId, isNot(caseId));
    expect(opened.payload['follows_case_id'], caseId);
  });

  testWidgets('an answered follow-up opens Home instead (F8)', (tester) async {
    final caseId = await pumpWithFollowUp(tester);
    await go(tester, Routes.followUp(caseId));
    await tap(tester, 'outcome-resolved');

    await go(tester, Routes.followUp(caseId));

    expect(location(tester), Routes.home);
  });

  testWidgets('a double tap records one outcome (F1)', (tester) async {
    final caseId = await pumpWithFollowUp(tester);
    await go(tester, Routes.followUp(caseId));

    await tester.tap(find.byKey(const Key('outcome-worse')));
    await tester.tap(find.byKey(const Key('outcome-worse')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(types(caseId).where((t) => t == CaseEventType.outcomeRecorded), hasLength(1));
  });

  testWidgets('a tapped notification opens its follow-up', (tester) async {
    final taps = FakeFollowUpTaps();
    final caseId = await pumpWithFollowUp(tester, taps: taps);

    taps.tap(caseId);
    await tester.pumpAndSettle();

    expect(location(tester), Routes.followUp(caseId));
  });

  testWidgets('a notification that launched the app opens its follow-up', (tester) async {
    final caseId = await treatedCase(store, ids, presented);
    await pumpApp(tester, store: store, ids: ids, clock: clock, copy: resultCopy(), followUpTaps: FakeFollowUpTaps(launched: caseId));

    expect(location(tester), Routes.followUp(caseId));
  });

  testWidgets('the first treatment asks, once, to allow reminders (P2b-14)', (tester) async {
    final permission = FakeNotificationPermission();
    tallScreen(tester);
    await pumpApp(tester, voice: voice, store: store, copy: resultCopy(), reminders: reminders, permission: permission);
    await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
    await settleToResult(tester);

    expect(voice.said, contains(UiKeys.followUpWillRemind));
    expect(reminders.scheduled, hasLength(2));
    await tap(tester, 'remind-allow');

    expect(permission.requests, 1);
    expect(find.byKey(const Key('remind-card')), findsNothing);
  });

  testWidgets('with reminders already allowed, nothing is asked', (tester) async {
    tallScreen(tester);
    await pumpApp(tester, copy: resultCopy(), permission: FakeNotificationPermission(isGranted: true));
    await go(tester, Routes.diagnose, extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []));
    await settleToResult(tester);

    expect(find.byKey(const Key('remind-card')), findsNothing);
  });
}
```

Append to `floors_test.dart`'s `main()`:

```dart
  for (final outcome in [null, ...Outcome.values]) {
    testWidgets(
      'the follow-up, ${outcome?.wire ?? 'asking'}',
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        final store = InMemoryCaseEventStore();
        final ids = SequentialIds();
        final caseId = await treatedCase(store, ids, DateTime.utc(2026, 9, 28, 8));
        await pumpApp(tester, store: store, ids: ids, copy: resultCopy());
        await go(tester, Routes.followUp(caseId));
        if (outcome != null) {
          await tester.tap(find.byKey(Key('outcome-${outcome.wire}')));
          await tester.pumpAndSettle();
        }
      }),
    );
  }

  testWidgets(
    'home with a follow-up due',
    (tester) => expectFloorsAfter(tester, () async {
      final store = InMemoryCaseEventStore();
      final ids = SequentialIds();
      await treatedCase(store, ids, DateTime.utc(2026, 9, 28, 8));
      await pumpApp(tester, store: store, ids: ids, clock: MutableClock()..time = DateTime.utc(2026, 10, 1, 3));
    }),
  );
```

Run: `cd mobile && fvm flutter test packages/fd_farmer_ui -x golden`
Expected: FAIL: `NotificationPermission`, `FollowUpTaps`, `Routes.followUp` and the new keys don't exist.

- [ ] **Step 3: The device interfaces, providers, keys and route**

`mobile/packages/fd_farmer_ui/lib/src/platform/notification_permission.dart`:

```dart
// Asked when the first follow-up is scheduled, with one spoken sentence (flows §0.6;
// phase-2b decision P2b-14). farmer_app binds the notification plugin's own request.
abstract interface class NotificationPermission {
  Future<bool> granted();

  Future<bool> request();
}

// Until farmer_app binds one: never granted, so the Home card carries the follow-up (F6).
final class NoNotificationPermission implements NotificationPermission {
  const NoNotificationPermission();

  @override
  Future<bool> granted() async => false;

  @override
  Future<bool> request() async => false;
}
```

`mobile/packages/fd_farmer_ui/lib/src/platform/follow_up_taps.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

// A tapped follow-up notification opens that case's follow-up (plan §3.2).
abstract interface class FollowUpTaps {
  // The case whose notification launched the app, if one did.
  Future<CaseId?> launchedWith();

  // Taps while the app is running.
  Stream<CaseId> get taps;
}

final class NoFollowUpTaps implements FollowUpTaps {
  const NoFollowUpTaps();

  @override
  Future<CaseId?> launchedWith() async => null;

  @override
  Stream<CaseId> get taps => const Stream.empty();
}
```

Export both from `mobile/packages/fd_farmer_ui/lib/fd_farmer_ui.dart`.

In `providers.dart` (importing both files):

```dart
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => const _NoReminders(),
);

// One per app, so rebuilds queue behind each other (F7).
final rebuildRemindersProvider = Provider(
  (ref) => RebuildReminders(
    store: ref.watch(caseEventStoreProvider),
    scheduler: ref.watch(reminderSchedulerProvider),
    clock: ref.watch(clockProvider),
  ),
);

// This farmer's due follow-ups: the Home card (row 5).
final dueFollowUpsProvider = FutureProvider.autoDispose<List<FollowUpCase>>((
  ref,
) async {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return const [];
  return DueFollowUps(
    store: ref.watch(caseEventStoreProvider),
    clock: ref.watch(clockProvider),
  )(profile.id);
});

final notificationPermissionProvider = Provider<NotificationPermission>(
  (ref) => const NoNotificationPermission(),
);

final followUpTapsProvider = Provider<FollowUpTaps>(
  (ref) => const NoFollowUpTaps(),
);

// Until farmer_app binds local notifications, nothing is scheduled; the Home card still
// shows each due follow-up (F6).
final class _NoReminders implements ReminderScheduler {
  const _NoReminders();

  @override
  Future<bool> replaceAll(List<FollowUpReminder> reminders) async => false;
}
```

In `ui_keys.dart`, add and list in `all`:

```dart
  static const followUpQuestion = 'ui.follow_up.question';
  static const followUpResolved = 'ui.follow_up.resolved';
  static const followUpImproving = 'ui.follow_up.improving';
  static const followUpNoChange = 'ui.follow_up.no_change';
  static const followUpWorse = 'ui.follow_up.worse';
  static const followUpWillRemind = 'ui.follow_up.will_remind';
  static const outcomeResolved = 'ui.outcome.resolved';
  static const outcomeImproving = 'ui.outcome.improving';
  static const outcomeNoChange = 'ui.outcome.no_change';
  static const outcomeWorse = 'ui.outcome.worse';
  static const homeFollowUpDue = 'ui.home.follow_up_due';
  static const notifyTitle = 'ui.notify.title';
  static const notifyBody = 'ui.notify.body';
  static const notifyChannel = 'ui.notify.channel';

  static String followUpAnswer(Outcome outcome) => 'ui.follow_up.${outcome.wire}';

  static String outcomeResponse(Outcome outcome) => 'ui.outcome.${outcome.wire}';
```

and, in `ui_keys_test.dart`'s `built` list, add `for (final outcome in Outcome.values) ...[UiKeys.followUpAnswer(outcome), UiKeys.outcomeResponse(outcome)],`.

In `router.dart`: `static String followUp(CaseId caseId) => '/follow-up/$caseId';` and

```dart
      GoRoute(
        path: '/follow-up/:caseId',
        builder: (_, state) =>
            FollowUpScreen(caseId: CaseId(state.pathParameters['caseId']!)),
      ),
```

- [ ] **Step 4: A tapped notification opens its follow-up**

Replace `mobile/packages/fd_farmer_ui/lib/src/app/fasol_app.dart` with:

```dart
import 'dart:async';

import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'copy_scope.dart';
import 'providers.dart';
import 'router.dart';

class FasolApp extends ConsumerStatefulWidget {
  const FasolApp({super.key});

  @override
  ConsumerState<FasolApp> createState() => _FasolAppState();
}

class _FasolAppState extends ConsumerState<FasolApp> {
  StreamSubscription<CaseId>? _taps;

  @override
  void initState() {
    super.initState();
    final taps = ref.read(followUpTapsProvider);
    _taps = taps.taps.listen(_open);
    // The notification that launched the app, once the router is up.
    taps.launchedWith().then(
      (caseId) {
        if (caseId != null && mounted) _open(caseId);
      },
      onError: (Object _) {},
    );
  }

  void _open(CaseId caseId) =>
      ref.read(routerProvider).push(Routes.followUp(caseId));

  @override
  void dispose() {
    _taps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = ref.watch(activeCopyProvider);
    final voice = ref.watch(voiceProvider);
    return MaterialApp.router(
      theme: fasolTheme(),
      darkTheme: fasolTheme(brightness: Brightness.dark),
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) =>
          CopyScope(copy: copy, voice: voice, child: child!),
    );
  }
}
```

- [ ] **Step 5: The follow-up screen**

`mobile/packages/fd_farmer_ui/lib/features/follow_up/presentation/follow_up_screen.dart`:

```dart
import 'dart:async';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../capture/presentation/captured_photo.dart';

// "How is your rice now?" with four picture answers (PRD §10.10; rows 24–25). It
// doesn't name the farmer or the field yet: neither has a name until Phase 3 (P2b-13).
class FollowUpScreen extends ConsumerStatefulWidget {
  const FollowUpScreen({super.key, required this.caseId});

  final CaseId caseId;

  @override
  ConsumerState<FollowUpScreen> createState() => _FollowUpScreenState();
}

class _FollowUpScreenState extends ConsumerState<FollowUpScreen> {
  var _open = false;
  Outcome? _answered;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    CaseState? state;
    try {
      state = (await ref.read(readCaseProvider)(widget.caseId)).state;
    } catch (_) {
      // Treated as nothing to ask (F9).
    }
    if (!mounted) return;
    // Nothing to ask: no follow-up, already answered, or closed (F8).
    if (state == null ||
        state.followUp == null ||
        state.outcome != null ||
        state.status != CaseStatus.open) {
      context.go(Routes.home);
      return;
    }
    setState(() => _open = true);
  }

  Future<void> _answer(Outcome outcome) async {
    if (_busy) return;
    setState(() => _busy = true);
    CaseOutcome? recorded;
    try {
      recorded = await ref.read(handleCaseCommandProvider)(
        caseId: widget.caseId,
        profileId: ref.read(activeProfileProvider)!.id,
        command: RecordOutcome(outcome),
      );
    } catch (_) {
      // Offered again below (F9).
    }
    if (!mounted) return;
    if (recorded is! CaseUpdated) {
      setState(() => _busy = false);
      return;
    }
    ref.read(syncTriggerProvider).syncSoon();
    ref.invalidate(dueFollowUpsProvider);
    unawaited(
      ref.read(rebuildRemindersProvider)().then<void>((_) {}, onError: (Object _) {}),
    );
    setState(() => _answered = outcome);
  }

  @override
  Widget build(BuildContext context) {
    if (!_open) return const Scaffold(body: SizedBox.expand());
    return switch (_answered) {
      null => _question(),
      final outcome => _response(outcome),
    };
  }

  Widget _question() => SpokenScreen(
    key: const ValueKey('question'),
    lines: const [UiKeys.followUpQuestion],
    body: ListView(
      children: [
        FasolCard(
          icon: Icons.grass,
          speak: const [UiKeys.followUpQuestion],
          child: SpokenText(
            UiKeys.followUpQuestion,
            style: Theme.of(context).textTheme.titleLarge,
            speakOnTap: true,
          ),
        ),
        const SizedBox(height: FasolSize.gap),
        for (final outcome in Outcome.values)
          ChoiceTile(
            key: Key('outcome-${outcome.wire}'),
            textKey: UiKeys.followUpAnswer(outcome),
            icon: _icon(outcome),
            onTap: () => _answer(outcome),
          ),
      ],
    ),
  );

  Widget _response(Outcome outcome) {
    final line = UiKeys.outcomeResponse(outcome);
    final worse = outcome == Outcome.worse;
    final settled = outcome == Outcome.resolved || outcome == Outcome.improving;
    return SpokenScreen(
      key: ValueKey(outcome),
      lines: [line],
      body: ListView(
        children: [
          FasolCard(
            tone: worse ? CardTone.warn : CardTone.accent,
            speak: [line],
            child: SpokenText(
              line,
              style: Theme.of(context).textTheme.titleMedium,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: 24),
          if (outcome == Outcome.noChange) ...[
            BigButton(
              key: const Key('take-photo'),
              textKey: UiKeys.startPhoto,
              icon: Icons.photo_camera,
              onPressed: () => context.pushReplacement(
                Routes.capture,
                extra: CaptureRequest(followsCaseId: widget.caseId),
              ),
            ),
            const SizedBox(height: FasolSize.gap),
          ],
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            primary: worse,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('go-home'),
            textKey: UiKeys.goHome,
            icon: Icons.home_outlined,
            primary: settled,
            onPressed: () => context.go(Routes.home),
          ),
        ],
      ),
    );
  }

  static IconData _icon(Outcome outcome) => switch (outcome) {
    Outcome.resolved => Icons.sentiment_very_satisfied_outlined,
    Outcome.improving => Icons.trending_up,
    Outcome.noChange => Icons.trending_flat,
    Outcome.worse => Icons.trending_down,
  };
}
```

- [ ] **Step 6: The Home card**

Replace `home_screen.dart`'s class with (adding `package:fd_domain/fd_domain.dart`, `flutter_riverpod` and `providers.dart` imports):

```dart
// Home answers "is there anything I need to do now, and if not, how do I start?"
// (flows §4). A due follow-up comes first (row 5); Phase 3 adds the other ranked cards.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followUps = switch (ref.watch(dueFollowUpsProvider)) {
      AsyncData(:final value) => value,
      AsyncError() => const <FollowUpCase>[],
      _ => null,
    };
    // Built once the follow-ups are known, so the lines are spoken once.
    if (followUps == null) return const Scaffold(body: SizedBox.expand());
    return SpokenScreen(
      lines: [
        if (followUps.isNotEmpty) UiKeys.homeFollowUpDue,
        UiKeys.homeAllClear,
        UiKeys.homeTip,
      ],
      actions: const [SyncStatusBadge()],
      body: ListView(
        children: [
          if (followUps.isNotEmpty) ...[
            FasolCard(
              key: const Key('follow-up-card'),
              tone: CardTone.gold,
              icon: Icons.notifications_active_outlined,
              speak: const [UiKeys.homeFollowUpDue],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FasolSize.gap,
                children: [
                  SpokenText(
                    UiKeys.homeFollowUpDue,
                    style: Theme.of(context).textTheme.titleMedium,
                    speakOnTap: true,
                  ),
                  BigButton(
                    key: const Key('follow-up-open'),
                    textKey: UiKeys.followUpQuestion,
                    icon: Icons.arrow_forward,
                    onPressed: () =>
                        context.push(Routes.followUp(followUps.first.caseId)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            tone: CardTone.accent,
            icon: Icons.check_circle_outline,
            speak: const [UiKeys.homeAllClear],
            child: SpokenText(
              UiKeys.homeAllClear,
              style: Theme.of(context).textTheme.titleMedium,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: FasolSize.gap),
          const FasolCard(
            tone: CardTone.alt,
            icon: Icons.lightbulb_outline,
            speak: [UiKeys.homeTip],
            child: SpokenText(UiKeys.homeTip, speakOnTap: true),
          ),
          const SizedBox(height: 20),
          BigButton(
            key: const Key('diagnose-now'),
            textKey: UiKeys.homeDiagnoseNow,
            icon: Icons.photo_camera,
            onPressed: () => context.push(Routes.start),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 7: The result schedules reminders, and asks once to allow them**

In `result_notifier.dart`, add `import 'dart:async';`. `ResultState` gains, with `copyWith` taking `bool? remindCardOpen` and passing the others through:

```dart
    this.newFollowUp,
    this.offerReminders = false,
    this.remindCardOpen = false,
```

```dart
  // Set when this result scheduled the case's follow-up.
  final FollowUpScheduled? newFollowUp;

  // Reminders were off when the follow-up was scheduled: the result says so, once
  // (flows §0.6). Fixed for the screen's life, so its lines are spoken once.
  final bool offerReminders;
  final bool remindCardOpen;
```

In `build`, after `shown`:

```dart
    final offer = shown.newFollowUp != null && !await _remindersGranted();
    if (shown.newFollowUp != null) unawaited(_rebuildReminders());
```

and pass `newFollowUp: shown.newFollowUp, offerReminders: offer, remindCardOpen: offer`. Add to `ResultNotifier`:

```dart
  Future<void> allowReminders() async {
    state = AsyncData(state.requireValue.copyWith(remindCardOpen: false));
    try {
      await ref.read(notificationPermissionProvider).request();
    } catch (_) {
      // The Home card carries the follow-up anyway (F6).
    }
    unawaited(_rebuildReminders());
  }

  void notNow() =>
      state = AsyncData(state.requireValue.copyWith(remindCardOpen: false));

  Future<bool> _remindersGranted() async {
    try {
      return await ref.read(notificationPermissionProvider).granted();
    } catch (_) {
      return false;
    }
  }

  Future<void> _rebuildReminders() async {
    try {
      await ref.read(rebuildRemindersProvider)();
    } catch (_) {
      // Rebuilt again on the next app open (plan §3.2).
    }
  }
```

In `diagnosis_view.dart`, the `lines` gain `if (result.offerReminders) UiKeys.followUpWillRemind,` before `UiKeys.resultSaved`; and before the `SavedLine` add:

```dart
          if (result.remindCardOpen) ...[
            const SizedBox(height: FasolSize.pad),
            FasolCard(
              key: const Key('remind-card'),
              tone: CardTone.alt,
              icon: Icons.notifications_active_outlined,
              speak: const [UiKeys.followUpWillRemind],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FasolSize.gap,
                children: [
                  const SpokenText(UiKeys.followUpWillRemind, speakOnTap: true),
                  BigButton(
                    key: const Key('remind-allow'),
                    textKey: UiKeys.allow,
                    icon: Icons.notifications_active,
                    onPressed: () =>
                        ref.read(resultProvider.notifier).allowReminders(),
                  ),
                  BigButton(
                    key: const Key('remind-not-now'),
                    textKey: UiKeys.notNow,
                    icon: Icons.notifications_off_outlined,
                    primary: false,
                    onPressed: () => ref.read(resultProvider.notifier).notNow(),
                  ),
                ],
              ),
            ),
          ],
```

- [ ] **Step 8: Run the tests to verify they pass**

Run: `cd mobile && fvm flutter test packages/fd_farmer_ui apps/farmer_app -x golden && fvm dart run tool/check_raw_strings.dart`
Expected: PASS, then `check_raw_strings: OK`. `restyle_test`'s "home is an all-clear card and a tip card" still sees two cards: nothing is due in it.

- [ ] **Step 9: Commit**

```bash
git add mobile/packages/fd_farmer_ui
git commit -m "feat(app): the follow-up question and its four answers; the Home card; ask once to allow reminders"
```

### Task 11: local notifications on the phone, and S6

`farmer_app` binds a `LocalNotifications` adapter for the reminder port, the permission and the taps. Reminders are rebuilt after the first frame of every app open. S6's open finding (the alarm fired and nothing showed) is debugged first, on the emulator, before anything relies on it.

**Files:**
- Modify: `mobile/apps/farmer_app/pubspec.yaml`, `mobile/pubspec.lock` (by `pub get`)
- Modify: `mobile/apps/farmer_app/android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`
- Create: `mobile/apps/farmer_app/android/app/src/main/res/drawable/ic_stat_follow_up.xml`
- Create: `mobile/apps/farmer_app/lib/bootstrap/local_notifications.dart`
- Modify: `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`
- Test: `mobile/apps/farmer_app/test/bootstrap/local_notifications_test.dart`

**Interfaces:**
- Consumes: Task 6's `ReminderScheduler`, `RebuildReminders`, `FollowUpReminder`; Task 10's `NotificationPermission`, `FollowUpTaps` and the four providers; Task 4's `ui.notify.*` copy.
- Produces: `NotificationsBackend` (the plugin seam), `PluginNotificationsBackend({required String channelName})`, `LocalNotifications({required NotificationsBackend backend, required String title, required String body})`.

- [ ] **Step 1: Write the failing adapter tests**

`mobile/apps/farmer_app/test/bootstrap/local_notifications_test.dart`:

```dart
import 'package:farmer_app/bootstrap/local_notifications.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakeBackend implements NotificationsBackend {
  FakeBackend({this.fails = false, this.launch});

  final bool fails;
  final String? launch;
  var initialized = 0;
  void Function(String? payload)? onTap;
  final calls = <String>[];
  final scheduled = <({int id, DateTime at, String title, String body, String payload})>[];

  void _maybeFail() {
    if (fails) throw StateError('plugin unavailable');
  }

  @override
  Future<void> initialize(void Function(String? payload) onTap) async {
    initialized++;
    _maybeFail();
    this.onTap = onTap;
  }

  @override
  Future<void> cancelAll() async {
    _maybeFail();
    calls.add('cancelAll');
    scheduled.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
  }) async {
    _maybeFail();
    calls.add('schedule');
    scheduled.add((id: id, at: at, title: title, body: body, payload: payload));
  }

  @override
  Future<bool> enabled() async {
    _maybeFail();
    return true;
  }

  @override
  Future<bool> request() async {
    _maybeFail();
    return true;
  }

  @override
  Future<String?> launchPayload() async => launch;
}

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');

void main() {
  final reminder = FollowUpReminder(
    caseId: caseId,
    notificationId: 42,
    at: DateTime.utc(2026, 10, 1, 3),
  );

  LocalNotifications notifications(FakeBackend backend) =>
      LocalNotifications(backend: backend, title: 'title', body: 'body');

  test('replaces every notification: cancel, then one per reminder, with its case', () async {
    final backend = FakeBackend();

    expect(await notifications(backend).replaceAll([reminder]), isTrue);

    expect(backend.calls, ['cancelAll', 'schedule']);
    expect(backend.scheduled.single, (id: 42, at: reminder.at, title: 'title', body: 'body', payload: caseId));
  });

  test('a plugin that throws is reported as false, never thrown (F9)', () async {
    final local = notifications(FakeBackend(fails: true));

    expect(await local.replaceAll([reminder]), isFalse);
    expect(await local.granted(), isFalse);
    expect(await local.request(), isFalse);
    expect(await local.launchedWith(), isNull);
  });

  test('the plugin is initialised once', () async {
    final backend = FakeBackend();
    final local = notifications(backend);

    await local.replaceAll([]);
    await local.granted();

    expect(backend.initialized, 1);
  });

  test('a tap with a case reaches the taps stream; an empty one does not', () async {
    final backend = FakeBackend();
    final local = notifications(backend);
    final taps = <CaseId>[];
    local.taps.listen(taps.add);
    await local.granted();

    backend.onTap!(caseId);
    backend.onTap!('');
    backend.onTap!(null);
    await Future<void>.delayed(Duration.zero);

    expect(taps, [caseId]);
  });

  test('the notification that launched the app names its case', () async {
    expect(await notifications(FakeBackend(launch: caseId)).launchedWith(), caseId);
    expect(await notifications(FakeBackend()).launchedWith(), isNull);
  });
}
```

Run: `cd mobile/apps/farmer_app && fvm flutter test test/bootstrap/local_notifications_test.dart`
Expected: FAIL to compile: `local_notifications.dart` doesn't exist.

- [ ] **Step 2: Add the pinned dependencies and Android set-up**

In `mobile/apps/farmer_app/pubspec.yaml`, add under `dependencies`:

```yaml
  flutter_local_notifications: 22.3.0
  timezone: 0.11.1
```

Run: `cd mobile && fvm flutter pub get`
Expected: resolves (the dry run on 2026-09-13 added these and 7 transitive packages). Commit the lock change with this task; never hand-edit it.

In `android/app/build.gradle.kts`, inside `compileOptions`, add `isCoreLibraryDesugaringEnabled = true`, and append:

```kotlin
dependencies {
    // flutter_local_notifications' scheduled notifications need it (spikes/RESULTS.md, S6).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

In `android/app/src/main/AndroidManifest.xml`, after the `INTERNET` permission:

```xml
    <!-- Follow-up reminders (phase-2b Task 11): shown on Android 13+ only once granted,
         and rebuilt after a reboot. No exact-alarm permission: inexact is enough. -->
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
```

and inside `<application>`, before the `flutterEmbedding` meta-data:

```xml
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
```

Create `android/app/src/main/res/drawable/ic_stat_follow_up.xml` (a white leaf: Android draws status-bar icons as a silhouette, and a full-colour launcher icon can render as a blank square):

```xml
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFFFFF"
        android:pathData="M17,8C8,10 5.9,16.17 3.82,21.34L5.71,22l1,-2.3A4.49,4.49 0,0 0,8 20C19,20 22,3 22,3C21,5 14,5.25 9,6.25S2,11.5 2,13.5s1.75,3.75 1.75,3.75C7,8 17,8 17,8Z" />
</vector>
```

- [ ] **Step 3: Write the adapter**

`mobile/apps/farmer_app/lib/bootstrap/local_notifications.dart`:

```dart
import 'dart:async';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// What LocalNotifications needs from the plugin, so its own rules are testable.
abstract interface class NotificationsBackend {
  Future<void> initialize(void Function(String? payload) onTap);

  Future<void> cancelAll();

  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
  });

  Future<bool> enabled();

  Future<bool> request();

  Future<String?> launchPayload();
}

final class PluginNotificationsBackend implements NotificationsBackend {
  PluginNotificationsBackend({required String channelName})
    : _details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _icon,
        ),
      );

  static const _channelId = 'follow_ups';
  static const _icon = 'ic_stat_follow_up';

  final _plugin = FlutterLocalNotificationsPlugin();
  final NotificationDetails _details;

  // Asia/Dhaka is UTC+6 all year; FollowUpPolicy already chose each instant
  // (phase-2b decision P2b-11). The location only labels it.
  late final tz.Location _dhaka;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize(void Function(String? payload) onTap) async {
    tz_data.initializeTimeZones();
    _dhaka = tz.getLocation('Asia/Dhaka');
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
      ),
      onDidReceiveNotificationResponse: (response) => onTap(response.payload),
    );
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
  }) => _plugin.zonedSchedule(
    id: id,
    scheduledDate: tz.TZDateTime.from(at, _dhaka),
    notificationDetails: _details,
    // No exact-alarm permission: a reminder minutes late is fine (plan §3.2).
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    title: title,
    body: body,
    payload: payload,
  );

  @override
  Future<bool> enabled() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> request() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp == true
        ? details!.notificationResponse?.payload
        : null;
  }
}

// Follow-up notifications: the reminder port, the permission and the taps in one
// adapter. Nothing here throws to a caller: a phone that can't show a notification
// still has the Home card (F6, F9).
final class LocalNotifications
    implements ReminderScheduler, NotificationPermission, FollowUpTaps {
  LocalNotifications({
    required NotificationsBackend backend,
    required this.title,
    required this.body,
  }) : _backend = backend;

  final NotificationsBackend _backend;
  final String title;
  final String body;
  final _taps = StreamController<CaseId>.broadcast();
  Future<bool>? _ready;

  Future<bool> _init() => _ready ??= _guard('init', () {
    return _backend.initialize((payload) {
      if (payload != null && payload.isNotEmpty) _taps.add(CaseId(payload));
    });
  });

  @override
  Future<bool> replaceAll(List<FollowUpReminder> reminders) async {
    if (!await _init()) return false;
    return _guard('schedule', () async {
      await _backend.cancelAll();
      for (final r in reminders) {
        await _backend.schedule(
          id: r.notificationId,
          at: r.at,
          title: title,
          body: body,
          payload: r.caseId,
        );
      }
    });
  }

  @override
  Future<bool> granted() async => await _init() && await _read(_backend.enabled);

  @override
  Future<bool> request() async => await _init() && await _read(_backend.request);

  @override
  Stream<CaseId> get taps => _taps.stream;

  @override
  Future<CaseId?> launchedWith() async {
    if (!await _init()) return null;
    try {
      final payload = await _backend.launchPayload();
      return payload == null || payload.isEmpty ? null : CaseId(payload);
    } catch (e) {
      _report('launch details', e);
      return null;
    }
  }

  Future<bool> _guard(String what, Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (e) {
      _report(what, e);
      return false;
    }
  }

  Future<bool> _read(Future<bool> Function() read) async {
    try {
      return await read();
    } catch (e) {
      _report('permission', e);
      return false;
    }
  }

  void _report(String what, Object error) {
    final reason = 'notifications: $what failed: $error';
    Sentry.captureMessage(reason, level: SentryLevel.warning);
    debugPrint(reason);
  }
}
```

Run: `cd mobile/apps/farmer_app && fvm flutter test test/bootstrap/local_notifications_test.dart`
Expected: PASS.

- [ ] **Step 4: Bind it in bootstrap**

In `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart` (as it stands after `feat/model-litert`, which already imports `dart:async` and `package:flutter/scheduler.dart`), add `import 'local_notifications.dart';`; after `await scheduler.start();` add:

```dart
  final notifications = LocalNotifications(
    backend: PluginNotificationsBackend(
      channelName: copy.line(UiKeys.notifyChannel)?.text ?? UiKeys.notifyChannel,
    ),
    title: copy.line(UiKeys.notifyTitle)?.text ?? UiKeys.notifyTitle,
    body: copy.line(UiKeys.notifyBody)?.text ?? UiKeys.notifyBody,
  );
  final rebuildReminders = RebuildReminders(
    store: store,
    scheduler: notifications,
    clock: const SystemClock(),
  );
  // Every app open rebuilds the reminders from the events (plan §3.2), after the first
  // frame, so a slow or failing plugin never delays start-up (F9).
  SchedulerBinding.instance.addPostFrameCallback((_) {
    unawaited(rebuildReminders());
  });
```

and add to `overrides`:

```dart
      reminderSchedulerProvider.overrideWithValue(notifications),
      rebuildRemindersProvider.overrideWithValue(rebuildReminders),
      notificationPermissionProvider.overrideWithValue(notifications),
      followUpTapsProvider.overrideWithValue(notifications),
```

Run: `cd mobile && fvm flutter analyze packages apps && fvm flutter test apps/farmer_app`
Expected: `No issues found!`, then PASS.

- [ ] **Step 5: S6 first: does a scheduled notification show at all?**

On the emulator (`fd_lowend_2gb`, API 30, and an API 34 image for the Android 13+ permission path), dev flavor:

```bash
cd mobile/apps/farmer_app && fvm flutter run --flavor dev
```

1. Do a confident diagnosis. On the result, "মনে করিয়ে দেওয়ার অনুমতি দিন" shows; tap allow.
2. `adb shell dumpsys alarm | grep -B1 -A3 fasoldoctor`: two alarms are pending (09:00 in Dhaka on the due day, and two days later).
3. Set the clock to 08:55 in Dhaka on the due day (02:55 UTC): on API 30 `adb root && adb shell date <MMDDhhmmYYYY.ss>`; on API 34 `adb shell cmd alarm set-time <epoch ms>`. Open the app once (it rebuilds), then swipe it away.
4. Within 15 minutes, `adb shell dumpsys notification --noredact | grep -A4 follow_ups` lists it, and it shows in the shade.
5. If it doesn't, find out why before going on, in this order, and record each result:
   - does the shade work at all? `adb shell cmd notification post -S bigtext -t test tag body`;
   - does anything fail when the alarm fires? `adb logcat -s FlutterLocalNotificationsPlugin:V ScheduledNotificationReceiver:V AndroidRuntime:E`;
   - is the channel blocked or silent? `adb shell dumpsys notification | grep -B2 -A10 'follow_ups'` (importance must not be `NONE`);
   - are the app's notifications on? (Settings → Apps → Fasol Dev → Notifications; Android 13+ needs the grant.)
   The spike's call differed from this one in four ways: no permission request, default importance, a launcher icon, and `tz.local` left at UTC. Note which one mattered.
6. Tap the notification: the follow-up screen for that case opens. Swipe the app away and tap a notification again: it opens from a cold start (`launchedWith`).
7. Repeat 1–6 on a release build (`fvm flutter build apk --flavor staging --release`, then `adb install`), because R8 runs only there.

On the S23 (owner): steps 1–4 with the clock set by hand in Settings, then reboot, and the notification still arrives (plan §11 S6; ScheduledNotificationBootReceiver). OEM swipe-kill and battery-saver checks wait for A6.

Record the outcome, including the root cause if one was found, in this task's report. Task 12 copies it into `status.yaml`.

- [ ] **Step 6: Commit**

```bash
git add mobile/apps/farmer_app mobile/pubspec.lock
git commit -m "feat(app): local follow-up notifications, rebuilt on every app open"
```

### Task 12: goldens, the exit test, and closing Phase 2b

Goldens for every new screen state, CI's baselines committed after a look, the end-to-end exit test, a test that no Phase 2b line promises a person, and the docs.

**Files:**
- Modify: `mobile/packages/fd_farmer_ui/test/goldens/screens_golden_test.dart`
- Create (from CI): 15 new baselines in `mobile/packages/fd_farmer_ui/test/goldens/`; 4 changed (Step 3)
- Create: `mobile/packages/fd_data/test/p2b_exit_test.dart`
- Create: `mobile/apps/farmer_app/test/honest_copy_test.dart`
- Modify: `decisions/0004-inference-contract-and-decision-policy.md`, `decisions/0005-case-event-log-and-sync-v1.md`, `decisions/0006-content-and-model-pack-format-v1.md`
- Modify: `docs/ux/reconciliation.md`, `proposals/active/farmer-app-mvp/plan.md` (§2.1), `proposals/active/farmer-app-mvp/status.yaml`, `Project_Status.md`

**Interfaces:**
- Consumes: everything above.
- Produces: the Phase 2b exit evidence.

- [ ] **Step 1: The golden tests**

Append to `screens_golden_test.dart`'s `main()` (with `import 'package:fd_application/testing.dart';`):

```dart
  Future<void> tapAll(WidgetTester tester, List<String> keys) async {
    for (final key in keys) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('the provisional answer and its ask', (tester) async {
    phone(tester, height: 1500);
    await pumpApp(tester, copy: resultCopy(), models: testModels(lookAlikeScores));
    await go(tester, Routes.diagnose, extra: photo);
    await snap(tester, 'provisional');
  });

  testWidgets('incidence, the first plant', (tester) async {
    phone(tester);
    await pumpApp(tester, copy: resultCopy());
    await go(tester, Routes.diagnose, extra: photo);
    await snap(tester, 'incidence');
  });

  testWidgets('result, spreading', (tester) async {
    phone(tester, height: 2800);
    await pumpApp(tester, copy: resultCopy());
    await go(tester, Routes.diagnose, extra: photo);
    await tapAll(tester, ['incidence-yes', 'incidence-yes', 'incidence-yes', 'incidence-no']);
    await snap(tester, 'result_widespread');
  });

  testWidgets('result, provisional', (tester) async {
    phone(tester, height: 2600);
    await pumpApp(tester, copy: resultCopy(), models: testModels(lookAlikeScores));
    await go(tester, Routes.diagnose, extra: photo);
    await tapAll(tester, ['ask-enough', 'incidence-skip']);
    await snap(tester, 'result_provisional');
  });

  testWidgets('not a rice leaf, the second time', (tester) async {
    phone(tester);
    final store = InMemoryCaseEventStore();
    await pumpApp(tester, store: store, copy: resultCopy(), models: testModels(notRiceScores));
    await go(tester, Routes.diagnose, extra: photo);
    await go(
      tester,
      Routes.diagnose,
      extra: CapturedPhoto(
        path: '/files/evidence/2.jpg',
        problems: const [],
        request: CaptureRequest(caseId: store.all.first.caseId),
      ),
    );
    await snap(tester, 'result_not_rice_second');
  });

  for (final (name, route) in [
    ('other_crop', Routes.otherCrop),
    ('dispute', Routes.dispute),
    ('start', Routes.start),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, route);
      await snap(tester, name);
    });
  }

  for (final (name, taps) in [
    ('describe_part', <String>[]),
    ('describe_symptom', ['part-leaf']),
    ('describe_question', ['part-leaf', 'symptom-margin_streaks']),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester, height: 1700);
      await pumpApp(tester, copy: resultCopy());
      await go(tester, Routes.describe);
      await tapAll(tester, taps);
      await snap(tester, name);
    });
  }

  testWidgets('result, described', (tester) async {
    phone(tester, height: 2800);
    await pumpApp(tester, copy: resultCopy());
    await go(tester, Routes.describe);
    await tapAll(tester, ['part-leaf', 'symptom-margin_streaks', 'answer-yes', 'answer-yes', 'answer-yes']);
    await snap(tester, 'result_described');
  });

  for (final (name, taps) in [
    ('follow_up', <String>[]),
    ('follow_up_worse', ['outcome-worse']),
  ]) {
    testWidgets(name, (tester) async {
      phone(tester);
      final store = InMemoryCaseEventStore();
      final ids = SequentialIds();
      final caseId = await treatedCase(store, ids, DateTime.utc(2026, 9, 28, 8));
      await pumpApp(tester, store: store, ids: ids, copy: resultCopy());
      await go(tester, Routes.followUp(caseId));
      await tapAll(tester, taps);
      await snap(tester, name);
    });
  }

  testWidgets('home with a follow-up due', (tester) async {
    phone(tester);
    final store = InMemoryCaseEventStore();
    final ids = SequentialIds();
    await treatedCase(store, ids, DateTime.utc(2026, 9, 28, 8));
    await pumpApp(tester, store: store, ids: ids, clock: MutableClock()..time = DateTime.utc(2026, 10, 1, 3));
    await snap(tester, 'home_follow_up');
  });
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test -x golden`
Expected: `No issues found!`, and every non-golden test passes. Don't run the goldens locally (P1c-4).

- [ ] **Step 2: Commit the tests, and let CI propose the baselines**

```bash
git add mobile/packages/fd_farmer_ui/test/goldens/screens_golden_test.dart
git commit -m "test(app): goldens for the Phase 2b screens"
```

Push the phase branch (with the owner's approval in that session) and open the phase PR. Expected: every job passes except `goldens`, which fails and uploads `goldens-proposed`.

- [ ] **Step 3: Download the proposed images and look at every one that's new or changed**

```bash
run=$(gh run list --repo NeamulMorshed/foshol-doctor --branch "$(git branch --show-current)" \
  --workflow ci --limit 1 --json databaseId -q '.[0].databaseId')
rm -rf /tmp/goldens-proposed
gh run download "$run" --repo NeamulMorshed/foshol-doctor -n goldens-proposed -D /tmp/goldens-proposed
ls /tmp/goldens-proposed/fd_farmer_ui/test/goldens/
```

Open each of these and check it against its screen's rule:
- **New (15):** `provisional` (an answer, dots, a certainty bar with no number, the ask card with its example photo), `incidence`, `result_widespread` (the "how widespread" card with a warning pill), `result_provisional` (the "best guess so far" line), `result_not_rice_second` (a person first), `other_crop`, `dispute`, `start` (the photo button above describe), `describe_part`, `describe_symptom` (each symptom with its photo), `describe_question`, `result_described` (a person first, two dots at most), `follow_up` (four picture answers), `follow_up_worse` (a person first), `home_follow_up` (the follow-up card above the all-clear);
- **Changed (4):** `result_confident_light` and `result_confident_dark` (they now pass incidence, so they show the "monitor" pill, and the reminder card), `result_not_sure` (what to ask a person; one more photo; describe instead), `result_not_rice` (another crop).

Every other baseline must stay the same. If an image is wrong, fix the code, push, and download again. Don't commit a wrong image as the baseline.

- [ ] **Step 4: Commit the baselines**

```bash
for f in provisional incidence result_widespread result_provisional result_not_rice_second \
  other_crop dispute start describe_part describe_symptom describe_question result_described \
  follow_up follow_up_worse home_follow_up \
  result_confident_light result_confident_dark result_not_sure result_not_rice; do
  cp "/tmp/goldens-proposed/fd_farmer_ui/test/goldens/$f.png" mobile/packages/fd_farmer_ui/test/goldens/
done
git status --short mobile/packages/fd_farmer_ui/test/goldens/
git add mobile/packages/fd_farmer_ui/test/goldens/*.png
git commit -m "test(app): golden baselines for the Phase 2b screens, recorded on Linux"
```

Expected: `git status` lists exactly 15 new and 4 modified images. After the push, CI's `goldens` and `ci-ok` pass.

- [ ] **Step 5: The exit test, and no promise of a person**

`mobile/packages/fd_data/test/p2b_exit_test.dart`:

```dart
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_content/fd_content.dart';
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
const _uuid = Uuid();

void main() {
  test(
    'Phase 2b exit: a two-photo case with incidence, a dispute and a "worse" follow-up, '
    'and a described case, all offline, all sync',
    () async {
      final code = _env['FASOL_ENROLMENT_CODE'];
      final org = _env['FASOL_ORG_ID'];
      if (code == null || org == null) {
        fail('set FASOL_ORG_ID and FASOL_ENROLMENT_CODE (phase-2b-plan.md Task 12)');
      }
      final device = DeviceContext(
        organizationId: OrganizationId(org),
        deviceId: DeviceId(_uuid.v7()),
      );
      final dir = await Directory.systemTemp.createTemp('fd_p2b_exit');
      addTearDown(() => dir.delete(recursive: true));
      final dbFile = File('${dir.path}/fasol.sqlite');
      File photo(String name) => File('${dir.path}/$name')
        ..writeAsBytesSync([for (var i = 0; i < 200 * 1024; i++) i % 251]);
      final leaf = photo('leaf.jpg');
      final margin = photo('margin.jpg');
      final rules = PackAgronomyRules(
        await PackShelf.open([
          DirectoryPackSource(Directory('../fd_content/test/fixtures/baseline')),
        ], appVersion: '0.1.0'),
      );
      // A look-alike, then a lesion margin that settles it (contracts/fixtures).
      final models = StaticModelRegistry(
        InstalledModel(
          model: PlaceholderModel.fromJson(
            jsonDecode(
                  File(
                    '../../../contracts/fixtures/v1/placeholder/lookalike_then_margin.json',
                  ).readAsStringSync(),
                )
                as Map<String, Object?>,
          ),
          calibration: const Calibration(
            temperature: 1,
            defaultFloor: 0.5,
            verySureAt: 0.85,
            fairlySureAt: 0.65,
          ),
        ),
      );
      final ids = UuidV7Ids();
      const clock = SystemClock();

      var db = FasolDatabase.file(dbFile);
      var store = DriftCaseEventStore(db);
      final profiles = DriftProfileStore(db);
      final cases = HandleCaseCommand(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      );
      final profile = await CompleteFirstRun(profiles: profiles, ids: ids)(
        role: ProfileRole.farmer,
        language: 'bn',
        unionId: 'fixture-union-1',
        cropId: 'rice',
      );
      final diagnosePhoto = DiagnosePhoto(
        profiles: profiles,
        ids: ids,
        cases: cases,
        diagnose: DiagnoseEvidence(
          store: store,
          rules: rules,
          models: models,
          clock: clock,
          ids: ids,
          device: device,
        ),
      );
      final next = NextDiagnosisStep(
        read: ReadCase(store: store, rules: rules, models: models),
        models: models,
      );
      Future<void> command(CaseId caseId, CaseCommand c) async =>
          expect(await cases(caseId: caseId, profileId: profile.id, command: c), isA<CaseUpdated>());

      // 1. Offline: the first answer asks for the lesion margin; the second photo settles it.
      final first = await diagnosePhoto(imagePath: leaf.path) as PhotoDiagnosed;
      final caseId = first.caseId;
      final ask = (await next(caseId) as AskForMore).ask;
      expect(ask.evidenceType, EvidenceType.lesionMargin);
      await command(caseId, RequestEvidence(evidenceType: ask.evidenceType));
      final second = await diagnosePhoto(
        imagePath: margin.path,
        evidenceType: ask.evidenceType,
        caseId: caseId,
      ) as PhotoDiagnosed;
      expect(second.result.band, ConfidenceBand.verySure);
      expect(second.result.evidenceCount, 2);
      expect(await next(caseId), isA<CheckIncidence>());
      await command(caseId, RecordIncidence(Incidence(checked: 4, affected: 3)));
      final shown = await PresentResult(cases: cases, store: store)(
        caseId: caseId,
        profileId: profile.id,
        result: second.result,
      );
      expect(shown.newFollowUp, isNotNull);
      await command(caseId, const RaiseDispute());

      // 2. The follow-up: two reminders, then none once it's answered.
      final scheduler = FakeReminderScheduler();
      final rebuild = RebuildReminders(store: store, scheduler: scheduler, clock: clock);
      expect(await rebuild(), isA<RemindersRebuilt>().having((r) => r.count, 'count', 2));
      await command(caseId, const RecordOutcome(Outcome.worse));
      expect(await rebuild(), isA<RemindersRebuilt>().having((r) => r.count, 'count', 0));

      // 3. A described case: capped at "fairly sure".
      final described = await DescribeCase(
        profiles: profiles,
        ids: ids,
        cases: cases,
        rules: rules,
        models: models,
      )(
        partId: 'leaf',
        symptomId: 'margin_streaks',
        answers: const {'spread_fast': true, 'neighbours_affected': true, 'rain_or_flood': true},
      ) as Described;
      expect(described.result.band, ConfidenceBand.fairlySure);

      // 4. An app restart: 19 events and 2 photos wait.
      await db.close();
      db = FasolDatabase.file(dbFile);
      store = DriftCaseEventStore(db);
      addTearDown(db.close);
      expect(await store.waiting(), 21);

      // 5. Enrol, then one sync pass drains it.
      final raw = http.Client();
      addTearDown(raw.close);
      final key = EcdsaP256TestKey();
      final credentials = InMemoryCredentialStore();
      await DeviceEnrolmentService(
        client: EnrolmentClient(baseUrl: api, httpClient: raw),
        key: key,
        store: credentials,
        device: device,
        integrityToken: 'local-dev',
      ).enrol(code);
      final authed = AuthenticatedClient(
        raw,
        AuthSession(baseUrl: api, httpClient: raw, store: credentials, key: key),
      );
      final report = await SyncNow(
        push: PushPendingEvents(
          outbox: store,
          gateway: SyncPushClient(baseUrl: api, httpClient: authed, authHeaders: const {}),
          device: device,
        ),
        upload: UploadPendingMedia(
          queue: store,
          gateway: TusClient(endpoint: tus, httpClient: authed),
        ),
        pull: ApplyPulledEvents(
          gateway: SyncPullClient(baseUrl: api, httpClient: authed),
          store: store,
        ),
      )();
      expect(report.complete, isTrue, reason: report.unavailable);
      expect((report.pushed, report.uploaded), (19, 2));
      expect(await store.waiting(), 0);

      // 6. Every Phase 2b type made the trip.
      final synced = {
        for (final e in await store.eventsFor(caseId)) e.type,
        for (final e in await store.eventsFor(described.caseId)) e.type,
      };
      expect(synced, containsAll([
        CaseEventType.evidenceRequested,
        CaseEventType.incidenceRecorded,
        CaseEventType.disputeRaised,
        CaseEventType.followUpScheduled,
        CaseEventType.outcomeRecorded,
        CaseEventType.contextAnswered,
        CaseEventType.inferenceRecorded,
      ]));
    },
  );
}
```

`mobile/apps/farmer_app/test/honest_copy_test.dart`:

```dart
import 'dart:io';

import 'package:fd_content/fd_content.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// Until Phase 2c routes cases to a named person, no Phase 2b line promises one (phase-2b
// decision P2b-1): nothing says it was sent, or that someone will reply.
const _phase2bPrefixes = [
  'ui.provisional.',
  'ui.ask.',
  'ui.incidence.',
  'ui.urgency.',
  'ui.unsure.',
  'ui.oos.',
  'ui.dispute.',
  'ui.start.',
  'ui.describe.',
  'ui.follow_up.',
  'ui.outcome.',
  'ui.notify.',
  'ui.home.follow_up_due',
  'ui.result.not_right',
  'ui.result.widespread',
  'ui.result.provisional',
  'ui.capture.denied_describe',
];

// "sent", "I sent", "sent it", "will let you know", "will answer".
const _promises = ['পাঠানো হয়েছে', 'পাঠিয়েছি', 'পাঠিয়ে দিয়েছি', 'জানাবেন', 'উত্তর দেবেন', 'উত্তর দেবে'];

void main() {
  test('no Phase 2b line promises a person before Phase 2c routes cases', () async {
    final shelf = await PackShelf.open([
      DirectoryPackSource(Directory('../../packages/fd_content/test/fixtures/baseline')),
    ], appVersion: '0.1.0');
    final copy = (await PackCatalogue(shelf).forVersion(shelf.active.contentVersion))!;
    final keys = [
      for (final key in UiKeys.all)
        if (_phase2bPrefixes.any(key.startsWith)) key,
    ];

    expect(keys, hasLength(greaterThanOrEqualTo(62)));
    for (final key in keys) {
      final text = copy.line(key)!.text;
      expect(_promises.where(text.contains), isEmpty, reason: '$key: $text');
    }
  });
}
```

Run: `cd mobile && fvm flutter test apps/farmer_app/test/honest_copy_test.dart`
Expected: PASS.

Run the exit test against the local stack, as CI's `e2e` job does (`dart test -t integration` in `fd_data`): `cd mobile/packages/fd_data && FASOL_ORG_ID=… FASOL_ENROLMENT_CODE=… fvm dart test -t integration test/p2b_exit_test.dart`
Expected: PASS.

- [ ] **Step 6: Record the phase**

Append to `decisions/0004-inference-contract-and-decision-policy.md`'s "As built" list:

```markdown
  - **Phase 2b:** each model-eligible photo's raw scores are stored on its `evidence_added` (`model_scores`), and `DecisionPolicy.decideCase` combines every one in the case, so no decision scores a photo twice. A photo that is itself "not a rice leaf" never joins the combination: when the newest photo is one, the case is out of scope on that photo alone (phase-2b decision P2b-19). The describe path's rule scorer records `model_version: describe-rules@<content_version>`, caps the band at `fairly_sure`, and counts its answers as `evidence_count` (at least 1, as the contract requires).
```

Append to `decisions/0005-case-event-log-and-sync-v1.md`'s Consequences:

```markdown
- **Phase 2b:** ten more payloads are frozen (contracts README). Follow-up reminders are a projection of `follow_up_scheduled`, `outcome_recorded` and `case_closed`, read with `CaseEventStore.eventsOfTypes`, which filters `case_events` on `json_extract(envelope, '$.type')`: schema v1 needed no new column (phase-2b decision P2b-16).
```

Append to `decisions/0006-content-and-model-pack-format-v1.md`'s Consequences:

```markdown
- **Asks and describe rules (Phase 2b):** `rules/evidence_policy.yaml` gains `asks` (a pair of look-alikes → the evidence type that separates them, a prompt key and an example photo) and a `default_ask`; every ask's type must be model-eligible. `describe/rules.yaml` is required: parts, symptom pictures with candidate scores, and 3–5 yes/no questions with multipliers. Example and symptom pictures are `images.lock` keys, built to `images/<sha256>.jpg` like Gallery photos.
```

In `docs/ux/reconciliation.md` §2, replace these rows:

```markdown
| 5 | `home` | Home | Home row | 1 shell · 2 & 3 cards | ◐ · restyled in 1c · the follow-up card in 2b | no | no | A computed ranking with at most 4 cards, a new "worker replied" card, and a spoken empty state (C6). A due follow-up comes first (2b) |
| 7 | `diagnoseEntry` | Diagnose | 3, 12, 13 | 2 | ◐ photo and describe (2b); the voice note is 2c | no | no | Keep all three inputs; the photo is the default and the largest |
| 11 | `symptomQ` | Describe path | 12 | 2 | ● 2b | no | no | Rule scorer, 3–5 questions, picture answers where possible. Taps only; spoken yes/no is deferred (C20) |
| 13 | `provisional` | Provisional result | 5, 9 | 1 core · 2 | ● 2b | no | no | Three dots: 3 = `very_sure`, 2 = `fairly_sure`, 1 = `unsure`; `dont_know` shows none and replaces the screen (C3; decided in phase-1c P1c-3) |
| 14 | `captureAsk` | Evidence loop | 6 | 2 | ● 2b | no | no | An example image with every ask; at most 3 asks; stop at any time |
| 15 | `evidenceLoop` | Evidence loop | 6 | 2 | ● 2b | no | no | A rising-certainty row, as in the prototype. TalkBack reads a word, never a number |
| 16 | `incidence` | Incidence sampling | 7 | 2 | ● 2b | no | no | Skippable; skipping sets the urgency to "monitor". One tap per plant, 3 or 4 plants, no photos (P2b-6) |
| 18 | `resultUnsure` | Unsure screen | 9 | 2 | ● 2b | no | no | Replaces the result. No ranked list below the floor. The call centre stands in for the ladder until 2c |
| 19 | `resultOOS` | Out of scope | 10 | 2 | ● 2b | no | no | A second out-of-scope result in the same case routes to a person. Until 2c: it leads with the call centre |
| 24 | `followUp` | Follow-up | 16 | 2 | ● 2b | no | no | The prompt names the farmer and the field (from Phase 3, C21). One reminder, then quiet |
| 25 | `outcomeRecorded` | Outcome | 16 | 2 | ● 2b (the escalation itself is 2c) | "worse" escalation: queued | no | "খারাপ হয়েছে" escalates immediately, top priority |
```

row 17's notes cell gains ` "এটা ঠিক না" records a dispute (2b).`, and §3 gains:

```markdown
| C20 | PRD §10.2: the describe path's questions by tap or constrained voice, read back | Phase 2b: taps only (phase-2b decision P2b-9) | Constrained voice needs an offline Bangla recogniser and a dependency review. Revisit in Phase 3.5 |
| C21 | Row 24: the follow-up names the farmer and the field | Phase 2b: "আপনার ধান কেমন আছে?" (P2b-13) | Profiles and fields get names in Phase 3 (rows 2 and 22); the notification names them then |
```

In `proposals/active/farmer-app-mvp/plan.md` §2.1, append ` Built in Phase 2b.` to the last cell of rows 6, 7, 10, 12 and 16 and of "This isn't right".

In `proposals/active/farmer-app-mvp/status.yaml`, set `current_phase: phase-2b-honesty-and-outcome   # Phase 2a merged 2026-09-13 (#22, #23); the formal Phase 1 exit (A6) is still pending`, and add under `phase_plans`, after `phase-2a`:

```yaml
  phase-2b:
    file: phase-2b-plan.md
    source: amendment-04 §7 (2b); plan §12 Phase 2, the Diagnosis and Outcome loop bullets
    status: done   # tasks 1-12; goldens baselined from CI; phone checkpoints in the T7, T9 and T11 reports. Next: phase-2c-plan.md
    s6_notification: "<Task 11 Step 5's outcome: shown on the emulator and the S23 after a reboot; the root cause of the spike's silent alarm>"
```

(the `s6_notification` value is Task 11's recorded outcome, copied word for word). Keep the `phase-2a` `open_items` as they are.

In `Project_Status.md`, set `current_phase: phase-2b-honesty-and-outcome` and `next_action: "Phase 2b (the honesty layer and the outcome loop) done: the evidence loop asks for up to 3 more photos with an example each, incidence says how widespread, the full unsure and out-of-scope screens (a second out-of-scope leads with the call centre), the describe path (taps, capped at fairly sure), 'এটা ঠিক না', and follow-ups with local reminders (one reminder, then quiet) and four answers. Every fact is an event that syncs; nothing yet routes to a person. Next: phase-2c-plan.md (voice note, escalation ladder, directory, my sent cases, backend escalation module and review page)."`

```bash
git add decisions docs/ux/reconciliation.md proposals/active/farmer-app-mvp/plan.md \
  proposals/active/farmer-app-mvp/status.yaml Project_Status.md \
  mobile/packages/fd_data/test/p2b_exit_test.dart mobile/apps/farmer_app/test/honest_copy_test.dart
git commit -m "docs(infra): record Phase 2b, the honesty layer and the outcome loop"
```

## Phase 2b exit checklist

- [ ] CI green on the phase PR, including `goldens`, `content`, `e2e` and `ci-ok`.
- [ ] The phone checkpoints in T7, T9 and T11 passed in aeroplane mode, as recorded in their reports.
- [ ] `p2b_exit_test.dart`: a case with two photos, a skipped ask, incidence, a dispute, a follow-up and a "worse" outcome syncs to the local backend, and every 2b event arrives with its frozen payload.
- [ ] A follow-up notification showed on the emulator, and on the S23 after a reboot (S6's open finding is closed or explained).
- [ ] No screen says "sent" or "a person will reply" (a test scans the 2b `UiKeys` copy).
- [ ] The owner has seen the loop, the describe path and a follow-up on a phone.

## Self-review record

- **Spec coverage.** Each Phase 2b item, and where it's built:

  | Spec | Task |
  | --- | --- |
  | plan §2.1 row 6, flows §5.5: the evidence loop (at most 3 asks, stoppable, rising certainty, an example image per ask) | T2 (cap, skip), T3 (`EvidencePolicy`), T4 (asks, examples), T6 (`DiagnoseEvidence`, `NextDiagnosisStep`), T7 |
  | row 7, flows §5.6: incidence (skippable, then "monitor") | T2 (`Incidence`), T7 |
  | row 9, PRD §10.6: the unsure screen, no ranked list | T8 |
  | row 10, flows §5.10: out of scope; the second one routes to a person | T2 (the count), T3 (`decideCase`), T8. The routing itself is 2c (P2b-1) |
  | row 12, flows §7: the describe path (rule scorer, capped band; a denied camera leads here) | T3, T4, T6, T9 |
  | "This isn't right" | T2, T8 |
  | row 16, flows §10: follow-up and outcome (one reminder, then quiet; "worse" escalates) | T2, T3, T5, T6, T10, T11. The escalation is 2c |
  | plan §3.2 "Follow-ups": inexact, rebuilt on boot and on every open, a Home card when permission is denied | T3, T6, T10, T11 |
  | plan §3.2 DecisionPolicy step 4: the shot that best separates the top two | T3, T4 |
  | flows §0.6: notification permission when first needed | T10 |
  | phase-1b deviations 7 (describe from the camera) and 8 (the example image) | T9, T7 |
  | phase-1b final review, recommendation 7: failure modes | the F1–F9 table, each with a test (below) |

- **Failure-mode tests.**
  - F1: the double-tap tests in `evidence_loop_test`, `incidence_test`, `dispute_test`, `describe_test` and `follow_up_test`, and the decider's repeated ask.
  - F2: a known limit, recorded in the table.
  - F3: `diagnose_evidence_test`, "a decision never scores an earlier photo again".
  - F4: rests on P1b-18 (no pack is deleted).
  - F5: `follow_up_policy_test`, "a time already past is not scheduled again", and `calendar_test`.
  - F6: `follow_up_test` (the Home card) and `local_notifications_test`.
  - F7: `rebuild_reminders_test`, "two rebuilds at once end with every reminder scheduled".
  - F8: `follow_up_test`, "an answered follow-up opens Home instead".
  - F9: `local_notifications_test` and `rebuild_reminders_test` (a failing scheduler).
- **Checked while writing (2026-09-13).**
  - Task 1's 12 schemas are well-formed, its 13 fixture payloads validate and carry the hashes both suites compute, and its 11 malformed payloads are refused (a `jsonschema` run over this plan's own blocks).
  - The notification pins resolve against the workspace lock (`flutter pub add --dry-run`).
  - The bundled SQLite (`sqlite3` 3.5.2) has the JSON functions.
  - The envelope's `type` enum and the backend's `DeviceEventType` already list every Phase 2b type.
  - Every `UiKeys` name the tasks use is defined, and every widget key a test taps exists in widget code.
- **Placeholder scan.** No TBD. The values that exist only at run time are named where they're filled: the S6 outcome (Task 11 Step 5, copied in Task 12 Step 6), and the golden images, which CI produces (Task 12).
- **Type consistency.** These names match everywhere they're used:
  - `EvidenceAsk`, `AskFor`, `EnoughEvidence`, `EnoughReason` (T3, T6);
  - `AskForMore`, `CheckIncidence`, `ShowResult(moreAsk:)` (T6–T8);
  - `Incidence`, `Urgency`, `UiKeys.incidenceSentence`, `UiKeys.urgency` (T2, T7);
  - `ContextAnswered.part`, `.symptom`, `.question`, `noSymptom` (T2, T6);
  - `FollowUpScheduled {treatmentId, dueOn}`, `FollowUpCase`, `FollowUpReminder`, `FollowUpPolicy.notificationId` (T2, T3, T5, T6, T11);
  - `CaptureRequest {caseId, ask, followsCaseId}` (T7–T10);
  - `ReminderScheduler.replaceAll`, `NotificationPermission`, `FollowUpTaps` (T6, T10, T11);
  - `PresentedResult {incidence, provisional, newFollowUp, disputed}` (T6–T10).
- **Deliberate deviations,** each recorded where it applies:
  - constrained voice on the describe path is deferred (P2b-9, C20);
  - the follow-up doesn't name the farmer or the field until Phase 3 (P2b-13, C21);
  - the consented before/after photo waits for Phase 3's consent screen (P2b-12);
  - the stale-content marker and the honesty metrics go to 2c (P2b-17).
