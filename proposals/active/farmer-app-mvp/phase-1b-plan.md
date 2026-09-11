# Phase 1b — Offline vertical slice: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A staff tester installs the app, finishes first run in three taps, photographs a rice leaf with live spoken coaching, and hears an honest diagnosis with a free-first treatment plan, all in aeroplane mode. The case then syncs on its own when the network returns, and a newer content pack reaches the phone without an app release.

**Architecture:** The second half of plan §12 Phase 1. Screens live in `fd_farmer_ui` and call only `fd_application` use cases; shared widgets (`SpokenScreen`, `SpokenText`, the band picture) live in `fd_ui_kit`.
- `fd_content` turns a built pack into domain rules and presentation copy.
- `fd_inference` gains a static model registry and the live frame check.
- `fd_data` gains profiles, fields, the sync backlog, device enrolment and the manifest client.
- A new local plugin, `fd_platform`, holds all Kotlin: the Keystore key, an encrypted token file, the dialer and the dev text-to-speech voice.
- `farmer_app` stays the composition root: flavors, Riverpod overrides, the camera, audio and WorkManager.
- The backend adds a simple `content` module that serves a signed pack manifest and the pack's files.

**Tech Stack:**
- **Mobile:** Flutter 3.41.7 / Dart 3.11.5 (fvm). New pins, all checked against 3.41.7 in the Phase 0 dependency review (`spikes/RESULTS.md`): `flutter_riverpod: 3.3.2`, `go_router: 17.5.0`, `camera: 0.12.0+2`, `just_audio: 0.10.6`, `workmanager: 0.10.10`, `flutter_image_compress: 2.5.1`, `sentry_flutter: 9.30.0`, `cryptography: 2.9.0`, `uuid: 4.6.0`. Already present: `drift: 2.35.0`, `http: ^1.6.0`.
- **Content tooling:** `cryptography==50.0.1` (Ed25519 pack signing, the same pin as the backend).
- **Backend:** no new runtime dependency.

**Spec:**
- `proposals/active/farmer-app-mvp/plan.md` (rev 3, approved 2026-09-10): §2.1 rows marked P1, §3.1–3.2, §4.4, §9 Definition of Done, §12 Phase 1.
- `amendment-01-clean-architecture.md` (rev 2): §3.3–3.8.
- `raw/fasol-doctor-mvp-user-flows.md`: §2, §4, §5.1–5.4, §5.7, §5.9–5.10, §6, §15.
- `raw/fasol-doctor-PRD.md`: §10.7–10.8, §18, §21.
- `phase-1a-plan.md`: "Moved to Phase 1b".

## Where things stand (2026-09-12)

| Item | State | Effect on 1b |
|---|---|---|
| PR #8 (T9 content pack) | squash-merged, `1958d88`, by the owner with 0 approvals (the review gate is advisory on GitHub Free) | unblocks Tasks 1 and 3 |
| T14 S1, S5 | pass functionally on the emulator only | Task 8's blur/dark/glare thresholds and Task 4's audio timing stay provisional until the day-1 phones |
| T14 S4 | emulator round trip works; the 20-trial matrix needs phones | Task 11 uses WorkManager in Dart (P1b-2); the Kotlin worker is the fallback |
| T14 S6 | alarm fired on the emulator, notification never shown (open) | not used: follow-ups are Phase 2 |
| T14 S2, S3 | blocked (stand-in model and photos; phones) | 1b stays on `PlaceholderModel`; Task 12 measures size, the budget verdict waits for S3 |
| T13 GitHub org | Free plan, Team upgrade pending | Task 12's `release` environment works on the personal repo until the transfer |
| A6 phones | not bought | the exit checklist runs on the owner's Galaxy S23 now; the cheapest-phone run waits for A6 |
| A1, A7, A9, A11, A14 | open | fixture unions and call-centre number; the internal-track upload waits |

**Phone checkpoints.** Four tasks end with the app on a real phone (the owner's S23 until A6): Task 6 (the shell, speaking), Task 7 (first run), Task 10 (a full diagnosis in aeroplane mode), Task 11 (the case syncs by itself).

## Global Constraints

Inherited from `plan.md` "Global constraints" (every one applies). The ones this phase touches most:
- Every core flow completes with **zero network**. Sync is never a gate.
- **No text without audio.** Audio auto-plays on screen entry, with repeat always visible.
- **One question per screen.** No free-text input anywhere in the core loop. No date entry.
- Confidence is a **picture plus spoken words, never a percentage**. Four bands.
- **Union-level location only.**
- **"Ask a person" is present at every confidence level.**
- `CaseEvent` is **append-only**; a case pins its content and model versions at `case_opened`.

From `phase-0-plan.md` and `phase-1a-plan.md`, unchanged:
- **Flutter** 3.41.7 / **Dart** 3.11.5 via `fvm`; **Python** 3.12 via `uv`.
- **Vault rules:** Claude never auto-commits; each "Commit" step is run by an engineer, or by Claude only after explicit approval in that session. The TDD hook wants `tests/<mirrored>/test_<name>.py` before a backend `src/` file. The secrets hook blocks unquoted password- and key-style assignments.
- **Commits:** Conventional Commits; scopes `app`, `domain`, `application`, `inference`, `data`, `content`, `backend`, `contracts`, `ml`, `infra`.
- **Contracts stay v1**; every change is additive and needs CODEOWNERS review. `SOLO_MODE` currently lowers the sensitive-path gate to one approval (`status.yaml` → `decisions.solo_mode`).
- **Device schema v1 stays open until the week-6 internal-track release.** Tasks edit `FasolDatabase`'s v1 statements in place; a dev install is wiped (`adb uninstall`) after each schema edit.

New in Phase 1b:
- **No user-facing literal** in `fd_farmer_ui/lib/features/**`. Every word comes from the pack through `SpokenText(key)`; the keys live in one `UiKeys` list and a test proves the fixture pack has every one (Tasks 4 and 6).
- **Every screen is a `SpokenScreen`.** Its lines play in order on entry; a line with no sound shows the "sound not available" marker.
- **No screen waits on the network.** Sync runs only in WorkManager. The UI shows a calm backlog badge.
- **`fd_farmer_ui` depends on no plugin and no adapter.** Device services it needs are interfaces in `fd_farmer_ui/lib/src/platform/`, bound in `farmer_app` (P1b-14).
- **Exact pins** for every dependency this phase adds (list above).

## Decisions this plan makes (owner to confirm at approval)

Each is the recommended default. P1b-17 changes an approved plan decision and is called out.

| # | Decision | Why |
|---|---|---|
| P1b-1 | **Stay on Flutter 3.41.7** with the pins above. | The newest `flutter_riverpod`, `go_router`, `camera`, `record` and `app_links` need Flutter ≥ 3.44 or Dart ^3.12 (spike dependency review). Bumping mid-phase risks the build. Revisit at the start of Phase 2. |
| P1b-2 | **Background sync is WorkManager in Dart**, behind a `SyncScheduler` in `farmer_app`. | S4 has only an emulator round trip so far. If the 20-trial matrix fails on the day-1 phones, only that adapter changes (plan §11 fallback: a native Kotlin worker). |
| P1b-3 | **One local plugin, `fd_platform`, holds all Kotlin**: a Keystore P-256 key, a Keystore-encrypted secrets file, the files dir and free space, the dialer, and a dev-only TTS voice. No third-party plugin for these. | `GeneratedPluginRegistrant` registers it, so WorkManager's background engine gets it too; a `MethodChannel` in `MainActivity` would not exist there. |
| P1b-4 | **Built pack = one `pack.json` per pack version** (all text and rules) **plus content-addressed binaries** (`audio/<sha256>.opus`) and a signed manifest (Task 13). YAML stays authoring-only. | The device parses one JSON file with `dart:convert`. Audio, the bulk, is still file-level, so updates stay under 3 MB. |
| P1b-5 | **UI chrome copy lives in the pack** under `ui.*` keys, with audio (plan §4.4: `strings/bn.yaml` holds "UI chrome + agronomic copy"). | Copy and audio fixes ship as pack releases; the app has no Bangla literals. |
| P1b-6 | **Pilot locations and the call-centre number ship in the pack** (`locations.yaml`, `pack.yaml: call_centre`) until the Phase 2 directory module owns them. Fixture values until A1 and A9. | First run needs unions offline; "ask a person" needs a number offline. |
| P1b-7 | **In dev and staging, a key whose audio is a `tts-placeholder` is spoken by the phone's TTS engine** (`bn-BD`). prod never does: `fasol-content validate --flavor prod` already refuses placeholders, and a missing clip shows the "sound not available" marker. | The fixture's placeholders have no files. Real clips arrive with A4. |
| P1b-8 | **1b builds are staff-only (internal track).** Farmer installs wait for the Phase 3 consent screen and A10's consent text. | Consent UI is Phase 3 (plan §2.1 row 2); no real farmer data before A8. |
| P1b-9 | **Profiles and fields are device-local tables** in schema v1. `case_opened` gains an optional `field_id` (additive). Fields sync with the khata in Phase 3. | Flows §12: the field record is created silently at the first diagnosis. |
| P1b-10 | **"Ask a person" dials the call centre in Phase 1** (`ACTION_DIAL`, works offline). Phase 2 replaces it with the escalation ladder. | Keeps "ask a person at every confidence level" true from the first build. |
| P1b-11 | **Abstain and out-of-scope get an interim honest screen**: spoken "not sure" or "not a rice leaf", no ranked list, "try again" and "ask a person". Phase 2's full screens replace it. | Flows §5.9–5.10 rules hold from day one; the describe path and escalation are Phase 2. |
| P1b-12 | **Five payloads are frozen** (additive): `case_opened`, `quality_check_failed`, `diagnosis_presented`, `treatment_issued`, `action_taken`. Treatment templates become domain value objects on `CaseRules`, so the decider resolves them from the case's pinned pack. | `treatment_issued` must store the resolved steps (plan §3.2). |
| P1b-13 | **The model is `PlaceholderModel`** from a bundled model-pack asset, behind a new `StaticModelRegistry`. dev and staging show a "test model" marker on every result. The demo script cycles confident BLB, a look-alike, out-of-scope, brown spot and a below-floor abstain, so testers see each branch. | S2 is blocked; the ML track owns model v1 (Phase 4). |
| P1b-14 | **Device services for screens are interfaces in `fd_farmer_ui`** (`CaptureCamera`, `EvidencePhotos`, `Dialer`, `SyncTrigger`, `Telemetry`) and `fd_ui_kit` (`Voice`), bound in `farmer_app`. | `fd_farmer_ui` stays plugin-free, so every screen is widget-testable. |
| P1b-15 | **Enrolment is a staff-only "connect this phone" screen** under Me, with a text field for the code (outside the core loop). dev can prefill it with `--dart-define`. | The QR scanner (plan §6.1) needs a package the dependency review didn't cover; Phase 2 can add it. |
| P1b-16 | **The dev flavor allows cleartext HTTP** (`network_security_config` in `src/dev` only), so a phone reaches a laptop backend over Wi-Fi. staging and prod: HTTPS only. | Local testing on the S23. |
| P1b-17 | **Changes plan §3:** at pilot scale, content-pack files are stored in Postgres (`content.files`) and served by `GET /v1/content/files/{sha256}`, not from S3. | No S3 SDK or public bucket for a ~5 MB pack. Move to S3 or a CDN when volume needs it; model packs decide in Phase 4. |
| P1b-18 | **A downloaded pack is staged, and becomes active at the next app start.** No pack is deleted in 1b. | "A new pack becomes active only when no case is open on screen" and "old packs stay until every case that references them is closed" (plan §3.2), with the least machinery. |
| P1b-19 | **applicationId stays `dev.fasoldoctor.farmer_app`**, with `.dev` and `.staging` suffixes. The prod flavor exists but isn't built until A11 fixes the final id. | The applicationId is irreversible on Play. |
| P1b-20 | **`organization_id` is a build-time constant per flavor** (P1a-1), from `--dart-define=FASOL_ORG_ID`. The device id is a UUIDv7 made on first launch and kept in `meta`. | Events are written offline before enrolment. |

## File Structure

```
content/
  packs/fixture-rice/{pack.yaml, locations.yaml, rules/evidence_policy.yaml,
                      treatments/blb_standard.yaml, strings/bn.yaml, audio.lock}    # T1
  src/fasol_content/{validate,build,cli}.py  sign.py                                 # T1, T13
  tests/{test_validate,test_build,test_sign}.py
contracts/
  content-pack/v1/{pack,treatment}.schema.json (+fields)  {evidence-policy,locations}.schema.json  # T1
  events/v1/payloads/{case_opened,quality_check_failed,diagnosis_presented,
                      treatment_issued,action_taken}.schema.json                     # T2
  fixtures/v1/events/valid/{case_opened_with_field,quality_check_failed,diagnosis_presented,
                            diagnosis_presented_abstain,treatment_issued,action_taken}.json   # T2
  content/v1/manifest-response.schema.json  fixtures/v1/manifest-response/valid/offer.json    # T13
mobile/
  tool/{check_raw_strings,check_layers}.dart  test/{check_raw_strings,check_layers}_test.dart  # T4
  tool/device-specs/lowend-arm64.json                                                          # T12
  packages/fd_domain/lib/src/{treatment/treatment.dart, profiles/profile.dart,
                              events/case_payload.dart, cases/{case_rules,case_decider}.dart}   # T2, T7
  packages/fd_application/lib/src/
    content/ports/{catalogue,content_updates,pack_installer}.dart                     # T3, T14
    content/use_cases/update_content_pack.dart                                        # T14
    profiles/ports/profile_store.dart  profiles/use_cases/complete_first_run.dart      # T7
    diagnosis/ports/frame_quality_check.dart  diagnosis/use_cases/diagnose_photo.dart  # T8, T9
    sync/ports/{sync_backlog,device_enrolment}.dart  sync/use_cases/{free_up_space,connect_device}.dart  # T8, T11
    shared/ports/id_generator.dart  testing/in_memory.dart                             # T7 and on
  packages/fd_content/lib/src/{pack_source,built_pack,pack_shelf,versions,pack_installer}.dart  # T3, T14
  packages/fd_content/test/fixtures/baseline/pack.json    # built from the fixture pack, checked in CI
  packages/fd_inference/lib/src/{static_model_registry,quality/frame_check}.dart      # T8, T9
  packages/fd_data/lib/src/
    db/{fasol_database,drift_profile_store,drift_sync_backlog,device_identity}.dart   # T7, T11
    ids/uuid_ids.dart  clock/system_clock.dart                                        # T7
    auth/device_enrolment_service.dart  content/manifest_client.dart                  # T11, T14
  packages/fd_port_contracts/lib/src/{profile_store_contract,media_queue_contract}.dart  # T7, T8
  packages/fd_platform/                                   # NEW local plugin (Kotlin), T5
  packages/fd_ui_kit/lib/src/{spoken_line,voice,spoken_scope,spoken_text,spoken_screen,
                              band_picture,choice_tile,big_button,sync_badge}.dart     # T4
  packages/fd_farmer_ui/lib/
    src/app/{providers,router,fasol_app,ui_keys,copy_scope}.dart                       # T6 and on
    src/platform/{dialer,capture_camera,evidence_photos,sync_trigger,telemetry}.dart   # T6, T8, T11, T12
    features/{shell,home,help,coming_soon,first_run,capture,diagnose,result,me}/presentation/…
  apps/farmer_app/
    lib/{main,background}.dart  lib/bootstrap/…           # T6 and on
    assets/models/placeholder/{model,calibration}.json    # T9
    android/app/{build.gradle.kts, src/main/AndroidManifest.xml, src/dev/…}           # T6, T12
backend/
  alembic/versions/0008_content.py
  src/fasol_api/content/{api/router,service,repository}.py  src/fasol_api/content_cli.py  # T13
.github/workflows/ci.yml                                  # T3, T4, T6, T12, T15
Makefile                                                  # T1 (pack)
```

## Task order and parallelism

```
Content:   T1 ─► T3 ─────────────┐
Domain:    T2 ───┘               │
UI kit:    T4 ──────────────────┤
Platform:  T5 ──────────────────┼─► T6 shell ─► T7 first run ─► T8 capture ─► T9 diagnose ─► T10 result ─► T11 sync ─┐
                                 │                                                                                    ├─► T15 exit
Backend:   T13 content module ───┴────────────────────────────────────────────► T14 device pack updates ─────────────┤
Release:                                                                                          T12 (after T11) ───┘
```

- **Solo order:** T1, T2, T3, T4, T5, T6, T7, T8, T9, T10, T11, T12, T13, T14, T15. Tasks 1–5 don't depend on each other except T3 on T1 and T2.
- **Two engineers:** mobile takes T2–T12 and T14; backend takes T1, T13, then pairs on T15.
- T2's contract commit (payload schemas and fixtures) lands before T10 emits the events.
- T13 can start any time after T1.

---

### Task 1: content-pack v1 additions, the Phase 1b copy, and `fasol-content build`

The app needs four things the pack doesn't carry yet:
- which evidence types the model may score (`CaseRules.modelEligible`), and the farmer ask cap;
- the pilot unions for first run;
- the call-centre number for "ask a person";
- a treatment's "act within" line.

All four are additive changes to `contracts/content-pack/v1`: two new optional fields and two new schema files. The fixture pack also gains every UI string the Phase 1b screens speak (P1b-5), each with a TTS-placeholder audio entry. Then `fasol-content build` turns the YAML sources into the runtime format of P1b-4.

**Files:**
- Create:
  - `contracts/content-pack/v1/evidence-policy.schema.json`, `contracts/content-pack/v1/locations.schema.json`
  - `content/packs/fixture-rice/rules/evidence_policy.yaml`, `content/packs/fixture-rice/locations.yaml`
  - `content/src/fasol_content/build.py`
- Modify:
  - `contracts/content-pack/v1/pack.schema.json` (`call_centre`), `contracts/content-pack/v1/treatment.schema.json` (`act_within_key`)
  - `content/packs/fixture-rice/{pack.yaml, treatments/blb_standard.yaml, strings/bn.yaml, audio.lock}`
  - `content/src/fasol_content/{validate,cli}.py`
  - `Makefile` (`pack`)
- Test: `content/tests/test_validate.py`, `content/tests/test_build.py`

**Interfaces:**
- Consumes: `validate_pack` and the three pack schemas (Phase 0 Task 9).
- Produces:
  - `pack.yaml` optional `call_centre` (digits); treatment optional `act_within_key`; `rules/evidence_policy.yaml` (`model_eligible`, `max_extra_asks` ≤ 3); `locations.yaml` (district → upazila → union, each with `id` and `name_key`).
  - `fasol_content.build.build_pack(pack_dir: Path, flavor: str, dest: Path, audio_dir: Path | None = None) -> Path` and `BuildError(errors: list[str])`.
  - CLI `fasol-content build <pack_dir> --flavor <dev|staging|prod> --dest <dir> [--audio-dir <dir>]`, which prints the destination.
  - **Built pack, format 1** (`<dest>/pack.json`, UTF-8, sorted keys):
    `format` (1), `id`, `version`, `content_version` (`<id>@<version>`), `languages`, `freshness_days`, `min_app_version`, `call_centre` (string or null), `problem_ids`, `evidence_policy` (as authored), `locations` (the `districts` list), `problems` (`<id>` → the problem YAML), `treatments` (`<id>` → the treatment YAML), and `strings` (`<lang>` → `<key>` → `{"text", "audio": {"sha256", "source", "file"}}`). `file` is `audio/<sha256>.opus` for a recorded clip and `null` for a TTS placeholder.
  - `make pack`: builds the fixture pack into `mobile/apps/farmer_app/assets/packs/baseline/` (gitignored).
  - The `ui.*`, `crop.*`, `loc.*` and `treatment.blb.act_within` keys in Step 4's `strings/bn.yaml`. Tasks 4–11 use exactly these keys.

- [ ] **Step 1: Write the failing validator tests** — append to `content/tests/test_validate.py`

```python
def test_missing_evidence_policy_fails(pack):
    (pack / "rules" / "evidence_policy.yaml").unlink()
    assert "rules/evidence_policy.yaml: missing file" in validate_pack(pack, "dev")


def test_evidence_policy_cannot_raise_the_farmer_ask_cap(pack):
    edit(pack / "rules" / "evidence_policy.yaml", lambda d: d.update(max_extra_asks=4))
    assert any(
        e.startswith("rules/evidence_policy.yaml: max_extra_asks:") for e in validate_pack(pack, "dev")
    )


def test_evidence_policy_names_real_evidence_types(pack):
    edit(pack / "rules" / "evidence_policy.yaml", lambda d: d.update(model_eligible=["selfie"]))
    assert any(
        e.startswith("rules/evidence_policy.yaml: model_eligible.0:")
        for e in validate_pack(pack, "dev")
    )


def test_missing_locations_fails(pack):
    (pack / "locations.yaml").unlink()
    assert "locations.yaml: missing file" in validate_pack(pack, "dev")


def test_location_names_need_text(pack):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("loc.fixture_union_1"))
    assert "strings/bn.yaml: missing text for loc.fixture_union_1" in validate_pack(pack, "dev")


def test_act_within_line_needs_audio(pack):
    edit(pack / "audio.lock", lambda d: d["bn"].pop("treatment.blb.act_within"))
    assert "audio.lock: missing bn audio for treatment.blb.act_within" in validate_pack(pack, "dev")


def test_call_centre_is_digits_only(pack):
    edit(pack / "pack.yaml", lambda d: d.update(call_centre="16-123"))
    assert any(e.startswith("pack.yaml: call_centre:") for e in validate_pack(pack, "dev"))


def test_every_ui_string_needs_audio(pack):
    edit(pack / "audio.lock", lambda d: d["bn"].pop("ui.home.diagnose_now"))
    assert "audio.lock: missing bn audio for ui.home.diagnose_now" in validate_pack(pack, "dev")
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd content && uv run pytest tests/test_validate.py -v`
Expected: the eight new tests FAIL (no `rules/`, no `locations.yaml`, no `ui.*` keys yet); the existing tests pass.

- [ ] **Step 3: Extend the schemas**

In `contracts/content-pack/v1/pack.schema.json`, add to `properties` (after `problem_ids`):

```json
    "call_centre": { "type": "string", "pattern": "^[0-9]{3,15}$" }
```

In `contracts/content-pack/v1/treatment.schema.json`, add to `properties` (after `safety_keys`):

```json
    "act_within_key": { "$ref": "#/$defs/key" }
```

Create `contracts/content-pack/v1/evidence-policy.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content-pack:v1:evidence-policy",
  "title": "Evidence policy (rules/evidence_policy.yaml), v1",
  "description": "Confusion pairs and example images join in Phase 2 as an additive change.",
  "type": "object",
  "additionalProperties": false,
  "required": ["model_eligible", "max_extra_asks"],
  "properties": {
    "model_eligible": {
      "type": "array", "minItems": 1, "uniqueItems": true,
      "items": {
        "enum": [
          "leaf_closeup", "lesion_margin", "whole_plant", "leaf_underside",
          "stem_base", "field_wide", "incidence_plant"
        ]
      }
    },
    "max_extra_asks": { "type": "integer", "minimum": 0, "maximum": 3 }
  }
}
```

Create `contracts/content-pack/v1/locations.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content-pack:v1:locations",
  "title": "Pilot locations (locations.yaml), v1",
  "description": "Union-level only (PRD §20). Carried by the pack until the Phase 2 directory module owns it (phase-1b decision P1b-6).",
  "type": "object",
  "additionalProperties": false,
  "required": ["districts"],
  "properties": {
    "districts": { "type": "array", "minItems": 1, "items": { "$ref": "#/$defs/district" } }
  },
  "$defs": {
    "key": { "type": "string", "pattern": "^[a-z0-9_]+(\\.[a-z0-9_]+)+$" },
    "id": { "type": "string", "pattern": "^[a-z0-9-]+$" },
    "union": {
      "type": "object", "additionalProperties": false, "required": ["id", "name_key"],
      "properties": { "id": { "$ref": "#/$defs/id" }, "name_key": { "$ref": "#/$defs/key" } }
    },
    "upazila": {
      "type": "object", "additionalProperties": false, "required": ["id", "name_key", "unions"],
      "properties": {
        "id": { "$ref": "#/$defs/id" },
        "name_key": { "$ref": "#/$defs/key" },
        "unions": { "type": "array", "minItems": 1, "items": { "$ref": "#/$defs/union" } }
      }
    },
    "district": {
      "type": "object", "additionalProperties": false, "required": ["id", "name_key", "upazilas"],
      "properties": {
        "id": { "$ref": "#/$defs/id" },
        "name_key": { "$ref": "#/$defs/key" },
        "upazilas": { "type": "array", "minItems": 1, "items": { "$ref": "#/$defs/upazila" } }
      }
    }
  }
}
```

- [ ] **Step 4: Extend the fixture pack**

`content/packs/fixture-rice/pack.yaml` — add one line:

```yaml
call_centre: "16123"   # DAE Krishi Call Centre; A9 verifies before any farmer build
```

`content/packs/fixture-rice/treatments/blb_standard.yaml` — add after `safety_keys`:

```yaml
act_within_key: treatment.blb.act_within
```

Create `content/packs/fixture-rice/rules/evidence_policy.yaml`:

```yaml
model_eligible: [leaf_closeup, lesion_margin]
max_extra_asks: 3
```

Create `content/packs/fixture-rice/locations.yaml`:

```yaml
# Fixture geography until A1 names the pilot unions (phase-1b decision P1b-6).
districts:
  - id: fixture-district
    name_key: loc.fixture_district
    upazilas:
      - id: fixture-upazila
        name_key: loc.fixture_upazila
        unions:
          - id: fixture-union-1
            name_key: loc.fixture_union_1
          - id: fixture-union-2
            name_key: loc.fixture_union_2
```

Replace `content/packs/fixture-rice/strings/bn.yaml` with the full Phase 1b copy. It is fixture copy: the content owner (A3) and the voice workflow (A4) review it before any farmer build.

```yaml
problem.blb.name: "ব্যাকটেরিয়াল লিফ ব্লাইট"
problem.blb.sign.margin: "পাতার কিনারা থেকে পানিভেজা দাগ, ঢেউখেলানো কিনারা"
problem.blb.ruled_out.brown_spot: "গোল দাগের মাঝে রিং নেই, তাই ব্রাউন স্পট কম সম্ভব"
problem.brown_spot.name: "ব্রাউন স্পট"
problem.brown_spot.sign.rings: "বাদামি গোল দাগ, মাঝখানে রিং"
problem.tungro.name: "টুংরো"
problem.tungro.sign.yellow_orange: "পাতা হলুদ-কমলা, গাছ খাটো"
treatment.blb.step.drain: "জমির পানি নামিয়ে ২–৩ সেমি রাখুন, নাইট্রোজেন দেওয়া বন্ধ করুন"
treatment.blb.step.remove: "জমির কিনারার সবচেয়ে আক্রান্ত গাছ তুলে নষ্ট করুন"
treatment.blb.step.copper: "৩ দিনের পরও ছড়ালে কপারযুক্ত ওষুধ লাগতে পারে — কেনার আগে কৃষি কর্মীর সাথে কথা বলুন"
treatment.blb.do_not.urea: "ইউরিয়া বাড়াবেন না — এতে রোগ দ্রুত ছড়ায়"
treatment.blb.safety.gloves: "ওষুধ দেওয়ার সময় হাতে গ্লাভস আর মুখে কাপড় রাখুন"
treatment.blb.act_within: "২ দিনের মধ্যে শুরু করুন। দেরি করলে পাশের গাছে ছড়িয়ে পড়ে।"
crop.rice.name: "ধান"
loc.fixture_district: "নমুনা জেলা"
loc.fixture_upazila: "নমুনা উপজেলা"
loc.fixture_union_1: "নমুনা ইউনিয়ন এক"
loc.fixture_union_2: "নমুনা ইউনিয়ন দুই"
ui.nav.home: "হোম"
ui.nav.khata: "খাতা"
ui.nav.diagnose: "রোগ দেখুন"
ui.nav.help: "সাহায্য"
ui.nav.me: "আমি"
ui.common.repeat: "আবার শুনুন"
ui.common.sound_unavailable: "এই কথার শব্দ পাওয়া যাচ্ছে না"
ui.common.coming_soon: "এই অংশটি শিগগিরই আসছে"
ui.common.allow: "অনুমতি দিন"
ui.common.not_now: "এখন না"
ui.common.go_home: "হোমে ফিরে যান"
ui.common.test_model: "পরীক্ষামূলক মডেল — এটা আসল পরামর্শ নয়"
ui.sync.waiting: "কিছু তথ্য পাঠানোর অপেক্ষায় আছে। ইন্টারনেট পেলে নিজেই চলে যাবে।"
ui.home.diagnose_now: "এখনই রোগ দেখুন"
ui.home.all_clear: "আপনার এলাকায় এখন কোনো সমস্যা নেই"
ui.home.tip: "প্রতিদিন সকালে জমি ঘুরে পাতার রং দেখুন। আগে ধরা পড়লে কম খরচে সারে।"
ui.first_run.language: "কোন ভাষায় কথা বলব, বেছে নিন"
ui.language.bn: "বাংলা"
ui.first_run.role: "আপনি কি কৃষক, নাকি অন্য কাউকে সাহায্য করছেন?"
ui.first_run.role.farmer: "আমি কৃষক"
ui.first_run.role.helper: "আমি একজন কৃষককে সাহায্য করছি"
ui.first_run.district: "আপনার জমি কোন জেলায়?"
ui.first_run.upazila: "কোন উপজেলায়?"
ui.first_run.union: "কোন ইউনিয়নে?"
ui.first_run.crop: "কোন ফসলের জন্য সাহায্য চান?"
ui.first_run.camera: "আপনার গাছ দেখতে আমার ক্যামেরা লাগবে"
ui.capture.show_leaf: "একটি আক্রান্ত পাতা কাছ থেকে দেখান"
ui.capture.hold_steady: "ফোন স্থির রাখুন, পাতার আরেকটু কাছে আনুন"
ui.capture.more_light: "আরও আলোতে যান"
ui.capture.less_glare: "সরাসরি রোদ থেকে একটু সরে ধরুন"
ui.capture.ready: "ঠিক আছে, এখন ছবি তুলুন"
ui.capture.shutter: "ছবি তুলুন"
ui.capture.cant: "ছবি তুলতে পারছি না"
ui.capture.camera_denied: "ক্যামেরা ছাড়া আমি গাছ দেখতে পারব না। একজন মানুষের সাথে কথা বলতে পারেন।"
ui.capture.storage_low: "ফোনে জায়গা কম। আগে পাঠানো ছবিগুলো মুছে জায়গা করা যায়।"
ui.capture.clear_sent: "পাঠানো ছবি মুছুন"
ui.capture.continue_anyway: "তবুও ছবি তুলুন"
ui.quality.blurry: "ছবিটা ঝাপসা হয়েছে"
ui.quality.too_dark: "ছবিটা খুব অন্ধকার হয়েছে"
ui.quality.glare: "ছবিতে বেশি আলো পড়েছে"
ui.quality.retake: "আবার তুলুন"
ui.quality.use_anyway: "এটাই ব্যবহার করুন"
ui.diagnose.looking: "আপনার ছবিটা দেখছি"
ui.diagnose.failed: "কিছু একটা ঠিকমতো হলো না। আবার চেষ্টা করুন।"
ui.result.likely: "সম্ভবত"
ui.result.also_maybe: "এটাও হতে পারে"
ui.result.less_certain: "ছবি পরিষ্কার ছিল না, তাই এই উত্তর কম নিশ্চিত"
ui.result.typical_signs: "এই রোগে সাধারণত দেখা যায়"
ui.result.ruled_out: "যা বাদ দিয়েছি, আর কেন"
ui.result.plan: "এখন যা করবেন"
ui.result.step_done: "করেছি"
ui.result.do_not: "যা করবেন না"
ui.result.safety: "সাবধান"
ui.result.cost_free: "এই কাজগুলো বিনা খরচে করা যায়"
ui.result.cost_purchase: "কিছু জিনিস কিনতে হতে পারে"
ui.result.ask_worker_first: "কেনার আগে কৃষি কর্মীর সাথে কথা বলুন"
ui.result.ask_person: "একজন মানুষের সাথে কথা বলুন"
ui.result.saved: "আপনার জমির খাতায় লেখা হলো"
ui.result.healthy: "গাছটা সুস্থ মনে হচ্ছে"
ui.result.not_sure: "আমি নিশ্চিত নই এটা কী। একজন মানুষকে জিজ্ঞেস করা ভালো।"
ui.result.not_rice: "এটা তো ধানের পাতা মনে হচ্ছে না। আরেকবার চেষ্টা করি?"
ui.result.try_again: "আবার ছবি তুলুন"
ui.band.very_sure: "খুব নিশ্চিত"
ui.band.fairly_sure: "মোটামুটি নিশ্চিত"
ui.band.unsure: "পুরো নিশ্চিত নই"
ui.band.dont_know: "জানি না"
ui.help.intro: "সাহায্য দরকার হলে এখনই কল সেন্টারে কথা বলুন। ফোন ইন্টারনেট ছাড়াও চলে।"
ui.help.call_centre: "কল সেন্টারে ফোন করুন"
ui.me.connect: "এই ফোন যুক্ত করুন"
ui.me.connected: "এই ফোন যুক্ত আছে"
ui.me.code: "কৃষি কর্মীর দেওয়া কোডটি লিখুন"
ui.me.connecting: "যুক্ত করছি"
ui.me.connect_failed: "যুক্ত করা গেল না। কোডটি আবার দেখুন, বা পরে চেষ্টা করুন।"
```

Replace `content/packs/fixture-rice/audio.lock` with one TTS-placeholder entry per key:

```yaml
_placeholder: &tts { sha256: "0000000000000000000000000000000000000000000000000000000000000000", source: tts-placeholder }
bn:
  problem.blb.name: *tts
  problem.blb.sign.margin: *tts
  problem.blb.ruled_out.brown_spot: *tts
  problem.brown_spot.name: *tts
  problem.brown_spot.sign.rings: *tts
  problem.tungro.name: *tts
  problem.tungro.sign.yellow_orange: *tts
  treatment.blb.step.drain: *tts
  treatment.blb.step.remove: *tts
  treatment.blb.step.copper: *tts
  treatment.blb.do_not.urea: *tts
  treatment.blb.safety.gloves: *tts
  treatment.blb.act_within: *tts
  crop.rice.name: *tts
  loc.fixture_district: *tts
  loc.fixture_upazila: *tts
  loc.fixture_union_1: *tts
  loc.fixture_union_2: *tts
  ui.nav.home: *tts
  ui.nav.khata: *tts
  ui.nav.diagnose: *tts
  ui.nav.help: *tts
  ui.nav.me: *tts
  ui.common.repeat: *tts
  ui.common.sound_unavailable: *tts
  ui.common.coming_soon: *tts
  ui.common.allow: *tts
  ui.common.not_now: *tts
  ui.common.go_home: *tts
  ui.common.test_model: *tts
  ui.sync.waiting: *tts
  ui.home.diagnose_now: *tts
  ui.home.all_clear: *tts
  ui.home.tip: *tts
  ui.first_run.language: *tts
  ui.language.bn: *tts
  ui.first_run.role: *tts
  ui.first_run.role.farmer: *tts
  ui.first_run.role.helper: *tts
  ui.first_run.district: *tts
  ui.first_run.upazila: *tts
  ui.first_run.union: *tts
  ui.first_run.crop: *tts
  ui.first_run.camera: *tts
  ui.capture.show_leaf: *tts
  ui.capture.hold_steady: *tts
  ui.capture.more_light: *tts
  ui.capture.less_glare: *tts
  ui.capture.ready: *tts
  ui.capture.shutter: *tts
  ui.capture.cant: *tts
  ui.capture.camera_denied: *tts
  ui.capture.storage_low: *tts
  ui.capture.clear_sent: *tts
  ui.capture.continue_anyway: *tts
  ui.quality.blurry: *tts
  ui.quality.too_dark: *tts
  ui.quality.glare: *tts
  ui.quality.retake: *tts
  ui.quality.use_anyway: *tts
  ui.diagnose.looking: *tts
  ui.diagnose.failed: *tts
  ui.result.likely: *tts
  ui.result.also_maybe: *tts
  ui.result.less_certain: *tts
  ui.result.typical_signs: *tts
  ui.result.ruled_out: *tts
  ui.result.plan: *tts
  ui.result.step_done: *tts
  ui.result.do_not: *tts
  ui.result.safety: *tts
  ui.result.cost_free: *tts
  ui.result.cost_purchase: *tts
  ui.result.ask_worker_first: *tts
  ui.result.ask_person: *tts
  ui.result.saved: *tts
  ui.result.healthy: *tts
  ui.result.not_sure: *tts
  ui.result.not_rice: *tts
  ui.result.try_again: *tts
  ui.band.very_sure: *tts
  ui.band.fairly_sure: *tts
  ui.band.unsure: *tts
  ui.band.dont_know: *tts
  ui.help.intro: *tts
  ui.help.call_centre: *tts
  ui.me.connect: *tts
  ui.me.connected: *tts
  ui.me.code: *tts
  ui.me.connecting: *tts
  ui.me.connect_failed: *tts
```

- [ ] **Step 5: Teach the validator the new files** — in `content/src/fasol_content/validate.py`

Replace `validate_pack` with:

```python
def validate_pack(pack_dir: Path, flavor: str) -> list[str]:
    pack = _load(pack_dir / "pack.yaml")
    problems = {p.stem: _load(p) for p in sorted((pack_dir / "problems").glob("*.yaml"))}
    treatments = {t.stem: _load(t) for t in sorted((pack_dir / "treatments").glob("*.yaml"))}
    policy, policy_error = _load_optional(
        pack_dir / "rules" / "evidence_policy.yaml", "rules/evidence_policy.yaml"
    )
    locations, locations_error = _load_optional(pack_dir / "locations.yaml", "locations.yaml")

    errors = _schema_errors("pack", pack, "pack.yaml")
    for name, doc in problems.items():
        errors += _schema_errors("problem", doc, f"problems/{name}.yaml")
    for name, doc in treatments.items():
        errors += _schema_errors("treatment", doc, f"treatments/{name}.yaml")
    errors += [error for error in (policy_error, locations_error) if error]
    if policy is not None:
        errors += _schema_errors("evidence-policy", policy, "rules/evidence_policy.yaml")
    if locations is not None:
        errors += _schema_errors("locations", locations, "locations.yaml")
    if errors:
        return errors

    errors += _check_problems(pack, problems, treatments)
    errors += _check_treatments(pack, treatments, flavor)
    keys = _referenced_keys(problems, treatments, locations)
    errors += _check_strings_and_audio(pack_dir, pack, keys, flavor)
    return errors
```

Replace `_referenced_keys` with:

```python
def _referenced_keys(problems: dict, treatments: dict, locations: dict) -> set[str]:
    keys: set[str] = set()
    for problem in problems.values():
        keys.add(problem["name_key"])
        keys.update(problem["typical_signs_keys"])
        keys.update(look_alike["why_key"] for look_alike in problem["look_alikes"])
    for treatment in treatments.values():
        keys.update(step["key"] for step in treatment["steps"])
        keys.update(treatment["do_not_keys"])
        keys.update(treatment.get("safety_keys", []))
        if "act_within_key" in treatment:
            keys.add(treatment["act_within_key"])
    for district in locations["districts"]:
        keys.add(district["name_key"])
        for upazila in district["upazilas"]:
            keys.add(upazila["name_key"])
            keys.update(union["name_key"] for union in upazila["unions"])
    return keys
```

`_check_strings_and_audio` already demands audio for every key in `strings/<lang>.yaml`, so the `ui.*` keys need no new rule.

- [ ] **Step 6: Run the validator tests and the CLI**

Run: `cd content && uv run pytest tests/test_validate.py -v && uv run fasol-content validate packs/fixture-rice --flavor dev`
Expected: every test passes; `packs/fixture-rice: OK`.

- [ ] **Step 7: Write the failing build tests** — `content/tests/test_build.py`

```python
import hashlib
import json
import shutil
from collections.abc import Callable
from pathlib import Path

import pytest
import yaml

from fasol_content.build import BuildError, build_pack
from fasol_content.cli import main

FIXTURE = Path(__file__).resolve().parents[1] / "packs" / "fixture-rice"
PLACEHOLDER = "0" * 64


@pytest.fixture
def pack(tmp_path: Path) -> Path:
    destination = tmp_path / "pack"
    shutil.copytree(FIXTURE, destination)
    return destination


def edit(path: Path, change: Callable[[dict], None]) -> None:
    doc = yaml.safe_load(path.read_text(encoding="utf-8"))
    change(doc)
    path.write_text(yaml.safe_dump(doc, allow_unicode=True, sort_keys=False), encoding="utf-8")


def built(dest: Path) -> dict:
    return json.loads((dest / "pack.json").read_text(encoding="utf-8"))


def test_builds_rules_copy_and_locations_into_one_file(pack, tmp_path):
    dest = build_pack(pack, "dev", tmp_path / "out")
    out = built(dest)

    assert out["format"] == 1
    assert out["content_version"] == "fixture-rice@0.1.0"
    assert out["call_centre"] == "16123"
    assert out["evidence_policy"] == {
        "model_eligible": ["leaf_closeup", "lesion_margin"],
        "max_extra_asks": 3,
    }
    assert out["treatments"]["blb_standard"]["act_within_key"] == "treatment.blb.act_within"
    assert out["problems"]["bacterial_leaf_blight"]["treatment_id"] == "blb_standard"
    [district] = out["locations"]
    [upazila] = district["upazilas"]
    assert [u["id"] for u in upazila["unions"]] == ["fixture-union-1", "fixture-union-2"]
    assert out["strings"]["bn"]["ui.home.diagnose_now"] == {
        "text": "এখনই রোগ দেখুন",
        "audio": {"sha256": PLACEHOLDER, "source": "tts-placeholder", "file": None},
    }


def test_build_refuses_an_invalid_pack(pack, tmp_path):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("loc.fixture_union_1"))
    with pytest.raises(BuildError) as error:
        build_pack(pack, "dev", tmp_path / "out")
    assert "strings/bn.yaml: missing text for loc.fixture_union_1" in error.value.errors
    assert not (tmp_path / "out").exists()


def test_a_recorded_clip_is_copied_under_its_content_hash(pack, tmp_path):
    clip = b"OggS stand-in opus bytes"
    sha = hashlib.sha256(clip).hexdigest()
    (tmp_path / "clips").mkdir()
    (tmp_path / "clips" / f"{sha}.opus").write_bytes(clip)
    edit(
        pack / "audio.lock",
        lambda d: d["bn"].update({"ui.home.tip": {"sha256": sha, "source": "recorded"}}),
    )

    dest = build_pack(pack, "dev", tmp_path / "out", audio_dir=tmp_path / "clips")

    assert built(dest)["strings"]["bn"]["ui.home.tip"]["audio"]["file"] == f"audio/{sha}.opus"
    assert (dest / "audio" / f"{sha}.opus").read_bytes() == clip


def test_a_recorded_clip_missing_from_the_audio_dir_fails(pack, tmp_path):
    sha = "ab" * 32
    edit(
        pack / "audio.lock",
        lambda d: d["bn"].update({"ui.home.tip": {"sha256": sha, "source": "recorded"}}),
    )
    with pytest.raises(BuildError) as error:
        build_pack(pack, "dev", tmp_path / "out", audio_dir=tmp_path)
    assert error.value.errors == [f"audio.lock: bn/ui.home.tip is recorded but {sha}.opus is missing"]


def test_a_recorded_clip_with_the_wrong_hash_fails(pack, tmp_path):
    sha = "ab" * 32
    (tmp_path / f"{sha}.opus").write_bytes(b"other bytes")
    edit(
        pack / "audio.lock",
        lambda d: d["bn"].update({"ui.home.tip": {"sha256": sha, "source": "recorded"}}),
    )
    with pytest.raises(BuildError) as error:
        build_pack(pack, "dev", tmp_path / "out", audio_dir=tmp_path)
    assert error.value.errors == [f"audio.lock: bn/ui.home.tip: {sha}.opus has a different sha256"]


def test_rebuilding_replaces_the_destination(pack, tmp_path):
    dest = tmp_path / "out"
    dest.mkdir()
    (dest / "stale.txt").write_text("old build")
    build_pack(pack, "dev", dest)
    assert not (dest / "stale.txt").exists()


def test_cli_build_prints_the_destination(pack, tmp_path, capsys):
    assert main(["build", str(pack), "--dest", str(tmp_path / "out")]) == 0
    assert capsys.readouterr().out.strip() == str(tmp_path / "out")
```

- [ ] **Step 8: Run them to see them fail**

Run: `cd content && uv run pytest tests/test_build.py -v`
Expected: FAIL at collection with `ModuleNotFoundError: No module named 'fasol_content.build'`.

- [ ] **Step 9: Write the builder** — `content/src/fasol_content/build.py`

```python
import hashlib
import json
import shutil
from pathlib import Path
from typing import Any

import yaml

from fasol_content.validate import validate_pack

FORMAT = 1
PLACEHOLDER_SOURCE = "tts-placeholder"


class BuildError(Exception):
    def __init__(self, errors: list[str]) -> None:
        super().__init__("\n".join(errors))
        self.errors = errors


def build_pack(pack_dir: Path, flavor: str, dest: Path, audio_dir: Path | None = None) -> Path:
    """Build the runtime pack the app reads (phase-1b decision P1b-4).

    One pack.json holds every rule and string; recorded clips are copied under their
    content hash, so an update downloads only the clips that changed.
    """
    errors = validate_pack(pack_dir, flavor)
    if errors:
        raise BuildError(errors)
    pack = _load(pack_dir / "pack.yaml")
    audio_lock = _load(pack_dir / "audio.lock")

    if dest.exists():
        shutil.rmtree(dest)
    (dest / "audio").mkdir(parents=True)
    problems: list[str] = []
    strings = {
        lang: _strings(pack_dir, lang, audio_lock[lang], audio_dir, dest, problems)
        for lang in pack["languages"]
    }
    if problems:
        shutil.rmtree(dest)
        raise BuildError(problems)

    built = {
        "format": FORMAT,
        "id": pack["id"],
        "version": pack["version"],
        "content_version": f"{pack['id']}@{pack['version']}",
        "languages": pack["languages"],
        "freshness_days": pack["freshness_days"],
        "min_app_version": pack["min_app_version"],
        "call_centre": pack.get("call_centre"),
        "problem_ids": pack["problem_ids"],
        "evidence_policy": _load(pack_dir / "rules" / "evidence_policy.yaml"),
        "locations": _load(pack_dir / "locations.yaml")["districts"],
        "problems": {p.stem: _load(p) for p in sorted((pack_dir / "problems").glob("*.yaml"))},
        "treatments": {
            t.stem: _load(t) for t in sorted((pack_dir / "treatments").glob("*.yaml"))
        },
        "strings": strings,
    }
    (dest / "pack.json").write_text(
        json.dumps(built, ensure_ascii=False, sort_keys=True, indent=1) + "\n", encoding="utf-8"
    )
    return dest


def _strings(
    pack_dir: Path,
    lang: str,
    lock: dict,
    audio_dir: Path | None,
    dest: Path,
    problems: list[str],
) -> dict[str, Any]:
    texts = _load(pack_dir / "strings" / f"{lang}.yaml")
    entries = {}
    for key in sorted(texts):
        audio = lock[key]
        file = None
        if audio["source"] != PLACEHOLDER_SOURCE:
            file = _copy_clip(audio["sha256"], audio_dir, dest, f"{lang}/{key}", problems)
        entries[key] = {
            "text": texts[key],
            "audio": {"sha256": audio["sha256"], "source": audio["source"], "file": file},
        }
    return entries


def _copy_clip(
    sha: str, audio_dir: Path | None, dest: Path, where: str, problems: list[str]
) -> str | None:
    source = audio_dir / f"{sha}.opus" if audio_dir else None
    if source is None or not source.is_file():
        problems.append(f"audio.lock: {where} is recorded but {sha}.opus is missing")
        return None
    data = source.read_bytes()
    if hashlib.sha256(data).hexdigest() != sha:
        problems.append(f"audio.lock: {where}: {sha}.opus has a different sha256")
        return None
    (dest / "audio" / f"{sha}.opus").write_bytes(data)
    return f"audio/{sha}.opus"


def _load(path: Path) -> Any:
    return yaml.safe_load(path.read_text(encoding="utf-8"))
```

- [ ] **Step 10: Add the `build` command** — replace `content/src/fasol_content/cli.py`

```python
import argparse
import sys
from pathlib import Path

from fasol_content.build import BuildError, build_pack
from fasol_content.validate import validate_pack

FLAVORS = ["dev", "staging", "prod"]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="fasol-content")
    commands = parser.add_subparsers(dest="command", required=True)
    validate = commands.add_parser("validate", help="validate a content pack")
    validate.add_argument("pack_dir", type=Path)
    validate.add_argument("--flavor", choices=FLAVORS, default="dev")
    build = commands.add_parser("build", help="build the runtime pack the app reads")
    build.add_argument("pack_dir", type=Path)
    build.add_argument("--flavor", choices=FLAVORS, default="dev")
    build.add_argument("--dest", type=Path, required=True)
    build.add_argument("--audio-dir", type=Path, help="recorded clips, named <sha256>.opus")
    args = parser.parse_args(argv)

    if args.command == "validate":
        errors = validate_pack(args.pack_dir, args.flavor)
        _report(errors)
        print(f"{args.pack_dir}: {'OK' if not errors else f'{len(errors)} error(s)'}")
        return 1 if errors else 0
    try:
        dest = build_pack(args.pack_dir, args.flavor, args.dest, args.audio_dir)
    except BuildError as error:
        _report(error.errors)
        return 1
    print(dest)
    return 0


def _report(errors: list[str]) -> None:
    for error in errors:
        print(f"ERROR {error}", file=sys.stderr)
```

- [ ] **Step 11: Run the whole content suite**

Run: `cd content && uv run ruff check . && uv run ruff format --check . && uv run pytest -v`
Expected: all tests pass, ruff clean.

- [ ] **Step 12: Add `make pack`** — in `Makefile`

Add `pack` to the `.PHONY` line, then:

```make
# The runtime pack the app bundles (phase-1b decision P1b-4). Gitignored: rebuild it after
# any change under content/packs/.
pack:
	cd content && uv run fasol-content build packs/fixture-rice --flavor dev --dest ../mobile/apps/farmer_app/assets/packs/baseline
```

Run: `make pack && head -c 300 mobile/apps/farmer_app/assets/packs/baseline/pack.json`
Expected: the destination path, then the start of the JSON (`{ "call_centre": "16123", …`).

- [ ] **Step 13: Commit**

```bash
git add contracts/content-pack/v1 content/packs/fixture-rice content/src/fasol_content content/tests Makefile
git commit -m "feat(content): evidence policy, locations, call centre and the Phase 1b copy; build the runtime pack"
```

### Task 2: treatment templates and the Phase 1b case payloads

The result screen issues a treatment and records each step the farmer marks done. Plan §3.2 says `treatment_issued` stores the **resolved** steps, so a later pack never rewrites advice already given. That makes a treatment a domain value object that the decider reads from the case's pinned `CaseRules`, not a UI lookup.

This task freezes five payloads (P1b-12) and adds the decider rules that use them. Every contract change is additive: `case_opened` had an open payload, and its new schema freezes what Phase 0 already sends plus an optional `field_id`.

**Files:**
- Create:
  - `mobile/packages/fd_domain/lib/src/treatment/treatment.dart`
  - `contracts/events/v1/payloads/{case_opened,quality_check_failed,diagnosis_presented,treatment_issued,action_taken}.schema.json`
  - `contracts/fixtures/v1/events/valid/{case_opened_with_field,quality_check_failed,diagnosis_presented,diagnosis_presented_abstain,treatment_issued,action_taken}.json`
- Modify:
  - `mobile/packages/fd_domain/lib/src/{ids.dart, evidence/evidence.dart, decision/inference_result.dart}`
  - `mobile/packages/fd_domain/lib/src/events/{case_payload,event_codec}.dart`
  - `mobile/packages/fd_domain/lib/src/cases/{case_rules,case_decider}.dart`
  - `mobile/packages/fd_domain/lib/fd_domain.dart`
  - `contracts/README.md`
- Test:
  - `mobile/packages/fd_domain/test/cases/treatment_rules_test.dart` (new)
  - `mobile/packages/fd_domain/test/events/{event_codec,case_payload}_test.dart`
  - `backend/tests/contracts/` (runs unchanged and picks up the new files)

**Interfaces:**
- Consumes: `CaseRules`, `CaseDecider`, `CasePayload`, `EventCodec`, `ConfidenceBand`, `EvidenceType` (Phase 0 Tasks 6b and 7).
- Produces (exported from `package:fd_domain/fd_domain.dart`):
  - `extension type const FieldId(String value) implements String {}`
  - `enum QualityProblem { blurry, tooDark, glare }` with `wire` and `fromWire`; `ConfidenceBand.fromWire(String)`
  - `enum StepKind { free, purchase }`; `TreatmentStep({required String key, required StepKind kind, bool requiresWorkerConfirmation = false})` with `fromJson`/`toJson`
  - `TreatmentTemplate({required String treatmentId, required String problemId, required List<TreatmentStep> steps, required List<String> doNotKeys, List<String> safetyKeys = const [], String? actWithinKey, required int followUpDays})` with `fromJson` (the `treatment_issued` payload shape), `toJson`, `bool get needsPurchase`, `TreatmentStep? step(String key)`
  - `CaseRules({int maxExtraAsks, Set<EvidenceType> modelEligible, Iterable<TreatmentTemplate> treatments = const []})` with `TreatmentTemplate? treatmentFor(String problemId)`
  - Payloads: `CaseOpened({cropId, unionId, FieldId? fieldId})`, `QualityCheckFailed({evidenceType, reasons})`, `DiagnosisPresented({String? problemId, ConfidenceBand band})`, `TreatmentIssued(TreatmentTemplate treatment)`, `ActionTaken({treatmentId, stepKey})`
  - Commands: `OpenCase({cropId, unionId, FieldId? fieldId})`, `RecordQualityFailure({evidenceType, reasons})`, `PresentDiagnosis({String? problemId, ConfidenceBand band})`, `TakeAction({stepKey})`
  - `CaseState.treatment` (`TreatmentTemplate?`), `CaseState.doneSteps` (`Set<String>`); new `CaseRejection` values `noTreatment`, `unknownStep`, `stepAlreadyDone`, `needsWorkerConfirmation`

- [ ] **Step 1: Write the failing decider tests** — `mobile/packages/fd_domain/test/cases/treatment_rules_test.dart`

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const drain = 'treatment.blb.step.drain';
const copper = 'treatment.blb.step.copper';

final blb = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [
    TreatmentStep(key: drain, kind: StepKind.free),
    TreatmentStep(key: 'treatment.blb.step.remove', kind: StepKind.free),
    TreatmentStep(
      key: copper,
      kind: StepKind.purchase,
      requiresWorkerConfirmation: true,
    ),
  ],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  safetyKeys: const ['treatment.blb.safety.gloves'],
  actWithinKey: 'treatment.blb.act_within',
  followUpDays: 3,
);

final rules = CaseRules(
  modelEligible: {EvidenceType.leafCloseup},
  treatments: [blb],
);

const opened = CaseOpened(cropId: 'rice', unionId: 'fixture-union-1');
const presentedBlb = DiagnosisPresented(
  problemId: 'bacterial_leaf_blight',
  band: ConfidenceBand.fairlySure,
);

CaseDecision given(List<CasePayload> past, CaseCommand command) =>
    CaseDecider.decide(command, CaseDecider.replay(past), rules);

Matcher accepts(List<CasePayload> events) =>
    isA<CaseAccepted>().having((d) => d.events, 'events', events);

Matcher rejects(CaseRejection reason) =>
    isA<CaseRejected>().having((d) => d.reason, 'reason', reason);

void main() {
  group('CaseRules', () {
    test('finds the pack treatment for a problem', () {
      expect(rules.treatmentFor('bacterial_leaf_blight'), blb);
      expect(rules.treatmentFor('brown_spot'), isNull);
    });

    test('refuses two treatments for one problem', () {
      expect(() => CaseRules(treatments: [blb, blb]), throwsArgumentError);
    });
  });

  group('TreatmentTemplate', () {
    test('knows its steps and whether anything must be bought', () {
      expect(blb.needsPurchase, isTrue);
      expect(blb.step(copper)!.requiresWorkerConfirmation, isTrue);
      expect(blb.step('treatment.nope'), isNull);
    });

    test('round-trips through the treatment_issued payload shape', () {
      expect(TreatmentTemplate.fromJson(blb.toJson()), blb);
    });
  });

  group('presenting a diagnosis', () {
    test('issues the pinned pack treatment with it', () {
      expect(
        given(
          [opened],
          const PresentDiagnosis(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.fairlySure,
          ),
        ),
        accepts([presentedBlb, TreatmentIssued(blb)]),
      );
    });

    test('an abstained diagnosis issues no treatment', () {
      expect(
        given(
          [opened],
          const PresentDiagnosis(problemId: null, band: ConfidenceBand.dontKnow),
        ),
        accepts([
          const DiagnosisPresented(
            problemId: null,
            band: ConfidenceBand.dontKnow,
          ),
        ]),
      );
    });

    test('a problem without a pack treatment issues none', () {
      expect(
        given(
          [opened],
          const PresentDiagnosis(
            problemId: 'brown_spot',
            band: ConfidenceBand.verySure,
          ),
        ),
        accepts([
          const DiagnosisPresented(
            problemId: 'brown_spot',
            band: ConfidenceBand.verySure,
          ),
        ]),
      );
    });

    test('the same treatment is not issued twice', () {
      expect(
        given(
          [opened, presentedBlb, TreatmentIssued(blb)],
          const PresentDiagnosis(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.verySure,
          ),
        ),
        accepts([
          const DiagnosisPresented(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.verySure,
          ),
        ]),
      );
    });

    test('needs an open case', () {
      expect(
        given(
          const [],
          const PresentDiagnosis(problemId: null, band: ConfidenceBand.dontKnow),
        ),
        rejects(CaseRejection.notOpen),
      );
    });
  });

  group('marking a step done', () {
    final issued = <CasePayload>[opened, presentedBlb, TreatmentIssued(blb)];

    test('records a free step', () {
      expect(
        given(issued, const TakeAction(stepKey: drain)),
        accepts([
          const ActionTaken(treatmentId: 'blb_standard', stepKey: drain),
        ]),
      );
    });

    test('a step is done once', () {
      expect(
        given([
          ...issued,
          const ActionTaken(treatmentId: 'blb_standard', stepKey: drain),
        ], const TakeAction(stepKey: drain)),
        rejects(CaseRejection.stepAlreadyDone),
      );
    });

    test('a gated purchase step waits for the field worker (Phase 2)', () {
      expect(
        given(issued, const TakeAction(stepKey: copper)),
        rejects(CaseRejection.needsWorkerConfirmation),
      );
    });

    test('a step outside the issued treatment is rejected', () {
      expect(
        given(issued, const TakeAction(stepKey: 'treatment.nope')),
        rejects(CaseRejection.unknownStep),
      );
    });

    test('nothing to mark before a treatment is issued', () {
      expect(
        given([opened], const TakeAction(stepKey: drain)),
        rejects(CaseRejection.noTreatment),
      );
    });
  });

  group('quality failures', () {
    test('record their reasons', () {
      expect(
        given(
          [opened],
          const RecordQualityFailure(
            evidenceType: EvidenceType.leafCloseup,
            reasons: [QualityProblem.blurry],
          ),
        ),
        accepts([
          QualityCheckFailed(
            evidenceType: EvidenceType.leafCloseup,
            reasons: const [QualityProblem.blurry],
          ),
        ]),
      );
    });

    test('need at least one reason', () {
      expect(
        () => QualityCheckFailed(
          evidenceType: EvidenceType.leafCloseup,
          reasons: const [],
        ),
        throwsArgumentError,
      );
    });
  });

  test('a case can open on a field', () {
    const field = FieldId('01920000-0000-7000-8000-0000000000e1');
    expect(
      given(
        const [],
        const OpenCase(cropId: 'rice', unionId: 'fixture-union-1', fieldId: field),
      ),
      accepts([
        const CaseOpened(
          cropId: 'rice',
          unionId: 'fixture-union-1',
          fieldId: field,
        ),
      ]),
    );
  });
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd mobile/packages/fd_domain && fvm dart test test/cases/treatment_rules_test.dart`
Expected: compile errors (`TreatmentTemplate`, `FieldId`, `QualityProblem` … undefined).

- [ ] **Step 3: Add the small types**

`mobile/packages/fd_domain/lib/src/ids.dart` — append:

```dart
extension type const FieldId(String value) implements String {}
```

`mobile/packages/fd_domain/lib/src/evidence/evidence.dart` — append:

```dart
// Why a kept photo failed the quality check (flows §5.2).
enum QualityProblem {
  blurry('blurry'),
  tooDark('too_dark'),
  glare('glare');

  const QualityProblem(this.wire);

  final String wire;

  static QualityProblem fromWire(String wire) => values.firstWhere(
    (problem) => problem.wire == wire,
    orElse: () => throw FormatException('unknown quality problem: $wire'),
  );
}
```

`mobile/packages/fd_domain/lib/src/decision/inference_result.dart` — inside `enum ConfidenceBand`, after `final String wire;`:

```dart
  static ConfidenceBand fromWire(String wire) => values.firstWhere(
    (band) => band.wire == wire,
    orElse: () => throw FormatException('unknown confidence band: $wire'),
  );
```

- [ ] **Step 4: Create the treatment value objects** — `mobile/packages/fd_domain/lib/src/treatment/treatment.dart`

```dart
enum StepKind {
  free('free'),
  purchase('purchase');

  const StepKind(this.wire);

  final String wire;

  static StepKind fromWire(String wire) => values.firstWhere(
    (kind) => kind.wire == wire,
    orElse: () => throw FormatException('unknown step kind: $wire'),
  );
}

final class TreatmentStep {
  const TreatmentStep({
    required this.key,
    required this.kind,
    this.requiresWorkerConfirmation = false,
  });

  factory TreatmentStep.fromJson(Map<String, Object?> json) => TreatmentStep(
    key: json['key']! as String,
    kind: StepKind.fromWire(json['kind']! as String),
    requiresWorkerConfirmation:
        (json['requires_worker_confirmation'] as bool?) ?? false,
  );

  // The copy key; its text and audio come from the pack.
  final String key;
  final StepKind kind;

  // A gated chemical step: the farmer talks to their field worker first (PRD §10.8).
  final bool requiresWorkerConfirmation;

  Map<String, Object?> toJson() => {
    'key': key,
    'kind': kind.wire,
    'requires_worker_confirmation': requiresWorkerConfirmation,
  };

  @override
  bool operator ==(Object other) =>
      other is TreatmentStep &&
      other.key == key &&
      other.kind == kind &&
      other.requiresWorkerConfirmation == requiresWorkerConfirmation;

  @override
  int get hashCode => Object.hash(key, kind, requiresWorkerConfirmation);

  @override
  String toString() => 'TreatmentStep($key, ${kind.wire})';
}

// A pack treatment, resolved for one problem. treatment_issued stores it whole, so a
// later pack never rewrites advice already given (plan §3.2).
final class TreatmentTemplate {
  TreatmentTemplate({
    required this.treatmentId,
    required this.problemId,
    required List<TreatmentStep> steps,
    required List<String> doNotKeys,
    List<String> safetyKeys = const [],
    this.actWithinKey,
    required this.followUpDays,
  }) : steps = List.unmodifiable(steps),
       doNotKeys = List.unmodifiable(doNotKeys),
       safetyKeys = List.unmodifiable(safetyKeys);

  // The treatment_issued payload (contracts/events/v1/payloads/treatment_issued.schema.json).
  factory TreatmentTemplate.fromJson(Map<String, Object?> json) =>
      TreatmentTemplate(
        treatmentId: json['treatment_id']! as String,
        problemId: json['problem_id']! as String,
        steps: [
          for (final step in json['steps']! as List)
            TreatmentStep.fromJson((step as Map).cast<String, Object?>()),
        ],
        doNotKeys: (json['do_not_keys']! as List).cast<String>(),
        safetyKeys: ((json['safety_keys'] as List?) ?? const []).cast<String>(),
        actWithinKey: json['act_within_key'] as String?,
        followUpDays: json['follow_up_days']! as int,
      );

  final String treatmentId;
  final String problemId;

  // In order; free steps first (the pack validator enforces it).
  final List<TreatmentStep> steps;
  final List<String> doNotKeys;
  final List<String> safetyKeys;
  final String? actWithinKey;
  final int followUpDays;

  bool get needsPurchase => steps.any((s) => s.kind == StepKind.purchase);

  TreatmentStep? step(String key) {
    for (final s in steps) {
      if (s.key == key) return s;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'problem_id': problemId,
    'treatment_id': treatmentId,
    'steps': [for (final s in steps) s.toJson()],
    'do_not_keys': doNotKeys,
    'safety_keys': safetyKeys,
    if (actWithinKey case final key?) 'act_within_key': key,
    'follow_up_days': followUpDays,
  };

  @override
  bool operator ==(Object other) =>
      other is TreatmentTemplate &&
      other.treatmentId == treatmentId &&
      other.problemId == problemId &&
      _same(other.steps, steps) &&
      _same(other.doNotKeys, doNotKeys) &&
      _same(other.safetyKeys, safetyKeys) &&
      other.actWithinKey == actWithinKey &&
      other.followUpDays == followUpDays;

  @override
  int get hashCode => Object.hash(
    treatmentId,
    problemId,
    Object.hashAll(steps),
    Object.hashAll(doNotKeys),
    Object.hashAll(safetyKeys),
    actWithinKey,
    followUpDays,
  );

  @override
  String toString() => 'TreatmentTemplate($treatmentId for $problemId)';
}

bool _same<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
```

- [ ] **Step 5: Carry treatments on `CaseRules`** — replace `mobile/packages/fd_domain/lib/src/cases/case_rules.dart`

```dart
import '../evidence/evidence.dart';
import '../treatment/treatment.dart';

// Case rules that come from the content pack the case is pinned to.
final class CaseRules {
  factory CaseRules({
    int maxExtraAsks = farmerExtraAskCap,
    Set<EvidenceType> modelEligible = const {},
    Iterable<TreatmentTemplate> treatments = const [],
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
    // A pack may lower the cap, never raise it (PRD §10.5).
    return CaseRules._(
      maxExtraAsks < farmerExtraAskCap ? maxExtraAsks : farmerExtraAskCap,
      Set.unmodifiable(modelEligible),
      Map.unmodifiable(byProblem),
    );
  }

  const CaseRules._(this.maxExtraAsks, this.modelEligible, this._treatments);

  static const farmerExtraAskCap = 3;

  final int maxExtraAsks;

  // Evidence types the model may score, as the pack marks them (plan §3.2).
  final Set<EvidenceType> modelEligible;

  final Map<String, TreatmentTemplate> _treatments;

  // The pack's treatment for a problem; null when it has none (e.g. healthy).
  TreatmentTemplate? treatmentFor(String problemId) => _treatments[problemId];
}
```

- [ ] **Step 6: Add the payloads** — in `mobile/packages/fd_domain/lib/src/events/case_payload.dart`

Add these imports below the existing ones:

```dart
import '../decision/inference_result.dart';
import '../ids.dart';
import '../treatment/treatment.dart';
```

Replace `CaseOpened` with:

```dart
final class CaseOpened extends CasePayload {
  const CaseOpened({required this.cropId, required this.unionId, this.fieldId});

  factory CaseOpened.fromJson(Map<String, Object?> json) => CaseOpened(
    cropId: _string(json, 'crop_id'),
    unionId: _string(json, 'union_id'),
    fieldId: switch (json['field_id']) {
      null => null,
      final String id => FieldId(id),
      _ => throw const FormatException('payload field "field_id" must be a string'),
    },
  );

  final String cropId;
  final String unionId;

  // The device-local field record (decision P1b-9). Left out of the payload when null,
  // so Phase 0 and 1a events keep their hashes.
  final FieldId? fieldId;

  @override
  CaseEventType get type => CaseEventType.caseOpened;

  @override
  Map<String, Object?> toJson() => {
    'crop_id': cropId,
    'union_id': unionId,
    if (fieldId case final id?) 'field_id': id,
  };

  @override
  bool operator ==(Object other) =>
      other is CaseOpened &&
      other.cropId == cropId &&
      other.unionId == unionId &&
      other.fieldId == fieldId;

  @override
  int get hashCode => Object.hash(cropId, unionId, fieldId);

  @override
  String toString() =>
      'CaseOpened(cropId: $cropId, unionId: $unionId, fieldId: $fieldId)';
}
```

Append, after `ConsentWithdrawn` and before `_string`:

```dart
// A photo the farmer kept after it failed the quality check (flows §5.2, "use anyway").
final class QualityCheckFailed extends CasePayload {
  QualityCheckFailed({
    required this.evidenceType,
    required List<QualityProblem> reasons,
  }) : reasons = List.unmodifiable(reasons) {
    if (reasons.isEmpty) {
      throw ArgumentError.value(reasons, 'reasons', 'must not be empty');
    }
  }

  factory QualityCheckFailed.fromJson(Map<String, Object?> json) =>
      QualityCheckFailed(
        evidenceType: EvidenceType.fromWire(_string(json, 'evidence_type')),
        reasons: [
          for (final r in _strings(json, 'reasons')) QualityProblem.fromWire(r),
        ],
      );

  final EvidenceType evidenceType;
  final List<QualityProblem> reasons;

  @override
  CaseEventType get type => CaseEventType.qualityCheckFailed;

  @override
  Map<String, Object?> toJson() => {
    'evidence_type': evidenceType.wire,
    'reasons': [for (final r in reasons) r.wire],
  };

  @override
  bool operator ==(Object other) =>
      other is QualityCheckFailed &&
      other.evidenceType == evidenceType &&
      _sameList(other.reasons, reasons);

  @override
  int get hashCode => Object.hash(evidenceType, Object.hashAll(reasons));

  @override
  String toString() => 'QualityCheckFailed($evidenceType, $reasons)';
}

// What the farmer was shown.
final class DiagnosisPresented extends CasePayload {
  const DiagnosisPresented({required this.problemId, required this.band});

  factory DiagnosisPresented.fromJson(Map<String, Object?> json) =>
      DiagnosisPresented(
        problemId: switch (json['problem_id']) {
          null => null,
          final String id => id,
          _ => throw const FormatException(
            'payload field "problem_id" must be a string or null',
          ),
        },
        band: ConfidenceBand.fromWire(_string(json, 'band')),
      );

  // Null when the app abstained: the farmer heard "not sure", never a ranked list
  // (PRD §10.6).
  final String? problemId;
  final ConfidenceBand band;

  @override
  CaseEventType get type => CaseEventType.diagnosisPresented;

  @override
  Map<String, Object?> toJson() => {'problem_id': problemId, 'band': band.wire};

  @override
  bool operator ==(Object other) =>
      other is DiagnosisPresented &&
      other.problemId == problemId &&
      other.band == band;

  @override
  int get hashCode => Object.hash(problemId, band);

  @override
  String toString() => 'DiagnosisPresented($problemId, ${band.wire})';
}

final class TreatmentIssued extends CasePayload {
  const TreatmentIssued(this.treatment);

  factory TreatmentIssued.fromJson(Map<String, Object?> json) =>
      TreatmentIssued(TreatmentTemplate.fromJson(json));

  final TreatmentTemplate treatment;

  @override
  CaseEventType get type => CaseEventType.treatmentIssued;

  @override
  Map<String, Object?> toJson() => treatment.toJson();

  @override
  bool operator ==(Object other) =>
      other is TreatmentIssued && other.treatment == treatment;

  @override
  int get hashCode => treatment.hashCode;

  @override
  String toString() => 'TreatmentIssued($treatment)';
}

// The farmer tapped "done" on a treatment step (PRD §6 feature 11).
final class ActionTaken extends CasePayload {
  const ActionTaken({required this.treatmentId, required this.stepKey});

  factory ActionTaken.fromJson(Map<String, Object?> json) => ActionTaken(
    treatmentId: _string(json, 'treatment_id'),
    stepKey: _string(json, 'step_key'),
  );

  final String treatmentId;
  final String stepKey;

  @override
  CaseEventType get type => CaseEventType.actionTaken;

  @override
  Map<String, Object?> toJson() => {
    'treatment_id': treatmentId,
    'step_key': stepKey,
  };

  @override
  bool operator ==(Object other) =>
      other is ActionTaken &&
      other.treatmentId == treatmentId &&
      other.stepKey == stepKey;

  @override
  int get hashCode => Object.hash(treatmentId, stepKey);

  @override
  String toString() => 'ActionTaken($treatmentId, $stepKey)';
}
```

Append after `_string`:

```dart
List<String> _strings(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final List<Object?> list when list.every((e) => e is String) =>
        list.cast<String>(),
      _ => throw FormatException('payload field "$key" must be a list of strings'),
    };

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
```

- [ ] **Step 7: Teach the decider** — replace `mobile/packages/fd_domain/lib/src/cases/case_decider.dart`

```dart
import '../decision/inference_result.dart';
import '../events/case_payload.dart';
import '../evidence/evidence.dart';
import '../ids.dart';
import '../treatment/treatment.dart';
import 'case_rules.dart';

enum CaseStatus { notOpened, open, closed }

final class CaseState {
  const CaseState({
    this.status = CaseStatus.notOpened,
    this.evidenceCount = 0,
    this.extraAsks = 0,
    this.treatment,
    this.doneSteps = const {},
  });

  final CaseStatus status;
  final int evidenceCount;
  final int extraAsks;

  // The treatment issued in this case, resolved from its pinned pack (plan §3.2).
  final TreatmentTemplate? treatment;

  // Keys of the issued treatment's steps the farmer marked done.
  final Set<String> doneSteps;

  CaseState copyWith({
    CaseStatus? status,
    int? evidenceCount,
    int? extraAsks,
    TreatmentTemplate? treatment,
    Set<String>? doneSteps,
  }) => CaseState(
    status: status ?? this.status,
    evidenceCount: evidenceCount ?? this.evidenceCount,
    extraAsks: extraAsks ?? this.extraAsks,
    treatment: treatment ?? this.treatment,
    doneSteps: doneSteps ?? this.doneSteps,
  );
}

sealed class CaseCommand {
  const CaseCommand();
}

final class OpenCase extends CaseCommand {
  const OpenCase({required this.cropId, required this.unionId, this.fieldId});

  final String cropId;
  final String unionId;
  final FieldId? fieldId;
}

final class AddEvidence extends CaseCommand {
  const AddEvidence({required this.evidenceType});

  final EvidenceType evidenceType;
}

final class RequestEvidence extends CaseCommand {
  const RequestEvidence({required this.evidenceType});

  final EvidenceType evidenceType;
}

final class RecordQualityFailure extends CaseCommand {
  const RecordQualityFailure({
    required this.evidenceType,
    required this.reasons,
  });

  final EvidenceType evidenceType;
  final List<QualityProblem> reasons;
}

final class PresentDiagnosis extends CaseCommand {
  const PresentDiagnosis({required this.problemId, required this.band});

  // Null when the app abstained.
  final String? problemId;
  final ConfidenceBand band;
}

final class TakeAction extends CaseCommand {
  const TakeAction({required this.stepKey});

  final String stepKey;
}

final class CloseCase extends CaseCommand {
  const CloseCase();
}

enum CaseRejection {
  alreadyOpened,
  notOpen,
  closed,
  extraAskCapReached,
  noTreatment,
  unknownStep,
  stepAlreadyDone,
  needsWorkerConfirmation,
}

sealed class CaseDecision {
  const CaseDecision();
}

final class CaseAccepted extends CaseDecision {
  const CaseAccepted(this.events);

  final List<CasePayload> events;
}

final class CaseRejected extends CaseDecision {
  const CaseRejected(this.reason);

  final CaseRejection reason;
}

// The case aggregate as a pure decider: replay past events into state, then
// decide which new events a command produces (amendment-01 rev 2 §3.6).
abstract final class CaseDecider {
  static CaseState evolve(CaseState state, CasePayload event) =>
      switch (event) {
        CaseOpened() => state.copyWith(status: CaseStatus.open),
        EvidenceAdded() => state.copyWith(
          evidenceCount: state.evidenceCount + 1,
        ),
        EvidenceRequested() => state.copyWith(extraAsks: state.extraAsks + 1),
        TreatmentIssued(:final treatment) => state.copyWith(
          treatment: treatment,
          doneSteps: const {},
        ),
        ActionTaken(:final stepKey) => state.copyWith(
          doneSteps: {...state.doneSteps, stepKey},
        ),
        CaseClosed() => state.copyWith(status: CaseStatus.closed),
        QualityCheckFailed() || DiagnosisPresented() => state,
        ConsentGranted() || ConsentWithdrawn() => state,
        UntypedPayload() => state,
      };

  static CaseState replay(Iterable<CasePayload> events) =>
      events.fold(const CaseState(), evolve);

  static CaseDecision decide(
    CaseCommand command,
    CaseState state,
    CaseRules rules,
  ) => switch ((command, state.status)) {
    (OpenCase c, CaseStatus.notOpened) => CaseAccepted([
      CaseOpened(cropId: c.cropId, unionId: c.unionId, fieldId: c.fieldId),
    ]),
    (OpenCase(), _) => const CaseRejected(CaseRejection.alreadyOpened),
    (_, CaseStatus.notOpened) => const CaseRejected(CaseRejection.notOpen),
    (_, CaseStatus.closed) => const CaseRejected(CaseRejection.closed),
    (AddEvidence c, _) => CaseAccepted([
      EvidenceAdded(evidenceType: c.evidenceType),
    ]),
    (RequestEvidence(), _) when state.extraAsks >= rules.maxExtraAsks =>
      const CaseRejected(CaseRejection.extraAskCapReached),
    (RequestEvidence c, _) => CaseAccepted([
      EvidenceRequested(evidenceType: c.evidenceType),
    ]),
    (RecordQualityFailure c, _) => CaseAccepted([
      QualityCheckFailed(evidenceType: c.evidenceType, reasons: c.reasons),
    ]),
    (PresentDiagnosis c, _) => CaseAccepted([
      DiagnosisPresented(problemId: c.problemId, band: c.band),
      if (_toIssue(c, state, rules) case final treatment?)
        TreatmentIssued(treatment),
    ]),
    (TakeAction c, _) => _takeAction(c, state),
    (CloseCase(), _) => const CaseAccepted([CaseClosed()]),
  };

  // The pack treatment for the presented problem, unless it's already issued. An
  // abstained diagnosis gets none (PRD §10.6).
  static TreatmentTemplate? _toIssue(
    PresentDiagnosis command,
    CaseState state,
    CaseRules rules,
  ) {
    final problemId = command.problemId;
    if (problemId == null || command.band == ConfidenceBand.dontKnow) {
      return null;
    }
    final treatment = rules.treatmentFor(problemId);
    if (treatment == null ||
        state.treatment?.treatmentId == treatment.treatmentId) {
      return null;
    }
    return treatment;
  }

  static CaseDecision _takeAction(TakeAction command, CaseState state) {
    final treatment = state.treatment;
    if (treatment == null) return const CaseRejected(CaseRejection.noTreatment);
    final step = treatment.step(command.stepKey);
    if (step == null) return const CaseRejected(CaseRejection.unknownStep);
    // Phase 2 unlocks these with the reviewer's chemical_step_confirmed (plan §6.3).
    if (step.requiresWorkerConfirmation) {
      return const CaseRejected(CaseRejection.needsWorkerConfirmation);
    }
    if (state.doneSteps.contains(command.stepKey)) {
      return const CaseRejected(CaseRejection.stepAlreadyDone);
    }
    return CaseAccepted([
      ActionTaken(treatmentId: treatment.treatmentId, stepKey: command.stepKey),
    ]);
  }
}
```

- [ ] **Step 8: Decode the new payloads, and export the new library**

In `mobile/packages/fd_domain/lib/src/events/event_codec.dart`, replace the final `return switch` with:

```dart
    return switch (event.type) {
      CaseEventType.caseOpened => CaseOpened.fromJson(payload),
      CaseEventType.evidenceAdded => EvidenceAdded.fromJson(payload),
      CaseEventType.evidenceRequested => EvidenceRequested.fromJson(payload),
      CaseEventType.qualityCheckFailed => QualityCheckFailed.fromJson(payload),
      CaseEventType.diagnosisPresented => DiagnosisPresented.fromJson(payload),
      CaseEventType.treatmentIssued => TreatmentIssued.fromJson(payload),
      CaseEventType.actionTaken => ActionTaken.fromJson(payload),
      CaseEventType.caseClosed => const CaseClosed(),
      CaseEventType.consentGranted => ConsentGranted.fromJson(payload),
      CaseEventType.consentWithdrawn => const ConsentWithdrawn(),
      final type => UntypedPayload(type, payload),
    };
```

In `mobile/packages/fd_domain/lib/fd_domain.dart`, add `export 'src/treatment/treatment.dart';` after the `ids.dart` export.

- [ ] **Step 9: Run the domain suite**

Run: `cd mobile/packages/fd_domain && fvm dart analyze && fvm dart test`
Expected: analyzer clean; every test passes, including the 17 new ones. If the analyzer reports a non-exhaustive `switch` over `CasePayload` anywhere else in the workspace, add the four new types to that switch's no-op arm, as `evolve` does.

- [ ] **Step 10: Freeze the payload schemas**

`contracts/events/v1/payloads/case_opened.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:case_opened",
  "title": "case_opened payload, v1",
  "type": "object",
  "additionalProperties": false,
  "required": ["crop_id", "union_id"],
  "properties": {
    "crop_id": { "type": "string", "pattern": "^[a-z_]+$" },
    "union_id": { "type": "string", "minLength": 1, "maxLength": 64 },
    "field_id": {
      "type": "string", "format": "uuid",
      "description": "The device-local field record (phase-1b decision P1b-9). Absent when the case has none."
    }
  }
}
```

`contracts/events/v1/payloads/quality_check_failed.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:quality_check_failed",
  "title": "quality_check_failed payload, v1",
  "description": "The farmer kept a photo that failed the quality check (flows §5.2, \"use anyway\").",
  "type": "object",
  "additionalProperties": false,
  "required": ["evidence_type", "reasons"],
  "properties": {
    "evidence_type": {
      "enum": [
        "leaf_closeup", "lesion_margin", "whole_plant", "leaf_underside",
        "stem_base", "field_wide", "incidence_plant"
      ]
    },
    "reasons": {
      "type": "array", "minItems": 1, "uniqueItems": true,
      "items": { "enum": ["blurry", "too_dark", "glare"] }
    }
  }
}
```

`contracts/events/v1/payloads/diagnosis_presented.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:diagnosis_presented",
  "title": "diagnosis_presented payload, v1",
  "description": "What the farmer was shown. problem_id is null when the app abstained: no ranked list (PRD §10.6).",
  "type": "object",
  "additionalProperties": false,
  "required": ["problem_id", "band"],
  "properties": {
    "problem_id": { "type": ["string", "null"], "pattern": "^[a-z_]+$" },
    "band": { "enum": ["very_sure", "fairly_sure", "unsure", "dont_know"] }
  }
}
```

`contracts/events/v1/payloads/treatment_issued.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:treatment_issued",
  "title": "treatment_issued payload, v1",
  "description": "The treatment resolved from the case's pinned pack, stored whole so a later pack never rewrites advice already given (plan §3.2).",
  "type": "object",
  "additionalProperties": false,
  "required": ["problem_id", "treatment_id", "steps", "do_not_keys", "safety_keys", "follow_up_days"],
  "properties": {
    "problem_id": { "type": "string", "pattern": "^[a-z_]+$" },
    "treatment_id": { "type": "string", "pattern": "^[a-z0-9_]+$" },
    "steps": {
      "type": "array", "minItems": 1,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["key", "kind", "requires_worker_confirmation"],
        "properties": {
          "key": { "$ref": "#/$defs/key" },
          "kind": { "enum": ["free", "purchase"] },
          "requires_worker_confirmation": { "type": "boolean" }
        }
      }
    },
    "do_not_keys": { "type": "array", "minItems": 1, "items": { "$ref": "#/$defs/key" } },
    "safety_keys": { "type": "array", "items": { "$ref": "#/$defs/key" } },
    "act_within_key": { "$ref": "#/$defs/key" },
    "follow_up_days": { "type": "integer", "minimum": 1, "maximum": 30 }
  },
  "$defs": { "key": { "type": "string", "pattern": "^[a-z0-9_]+(\\.[a-z0-9_]+)+$" } }
}
```

`contracts/events/v1/payloads/action_taken.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:events:v1:payloads:action_taken",
  "title": "action_taken payload, v1",
  "description": "The farmer tapped \"done\" on a step of the issued treatment (PRD §6 feature 11).",
  "type": "object",
  "additionalProperties": false,
  "required": ["treatment_id", "step_key"],
  "properties": {
    "treatment_id": { "type": "string", "pattern": "^[a-z0-9_]+$" },
    "step_key": { "$ref": "#/$defs/key" }
  },
  "$defs": { "key": { "type": "string", "pattern": "^[a-z0-9_]+(\\.[a-z0-9_]+)+$" } }
}
```

- [ ] **Step 11: Add the shared fixtures** — in `contracts/fixtures/v1/events/valid/`

Each `payload_sha256` is the canonical hash of its payload (`contracts/README.md`).

`case_opened_with_field.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000021",
  "case_id": "01920000-0000-7000-8000-0000000000c2",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 21,
  "type": "case_opened",
  "schema_version": 1,
  "device_time": "2026-09-28T08:00:00.000Z",
  "content_version": "fixture-rice@0.1.0",
  "model_version": "placeholder-0.1.0",
  "payload": { "crop_id": "rice", "union_id": "fixture-union-1", "field_id": "01920000-0000-7000-8000-0000000000e1" },
  "payload_sha256": "2051038b45583e6c6898a4b18bff819bccf4a57e91e40a8e039734feca939259"
}
```

`quality_check_failed.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000022",
  "case_id": "01920000-0000-7000-8000-0000000000c2",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 22,
  "type": "quality_check_failed",
  "schema_version": 1,
  "device_time": "2026-09-28T08:00:04.000Z",
  "content_version": "fixture-rice@0.1.0",
  "model_version": "placeholder-0.1.0",
  "payload": { "evidence_type": "leaf_closeup", "reasons": ["blurry"] },
  "payload_sha256": "c5a4b89d672490fbcd9c0930fefc90d99e30c6f130add608a89a282ba0e58e64"
}
```

`diagnosis_presented.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000023",
  "case_id": "01920000-0000-7000-8000-0000000000c2",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 23,
  "type": "diagnosis_presented",
  "schema_version": 1,
  "device_time": "2026-09-28T08:00:07.000Z",
  "content_version": "fixture-rice@0.1.0",
  "model_version": "placeholder-0.1.0",
  "payload": { "problem_id": "bacterial_leaf_blight", "band": "fairly_sure" },
  "payload_sha256": "f18b71b6261082f0b252864f1fa32648d84212d7ff344ca9d585c97b1eb49a8a"
}
```

`diagnosis_presented_abstain.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000024",
  "case_id": "01920000-0000-7000-8000-0000000000c3",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 24,
  "type": "diagnosis_presented",
  "schema_version": 1,
  "device_time": "2026-09-28T08:05:00.000Z",
  "content_version": "fixture-rice@0.1.0",
  "model_version": "placeholder-0.1.0",
  "payload": { "problem_id": null, "band": "dont_know" },
  "payload_sha256": "0edc0d670cf559cee98eb8fbc7a9f52737e019aa9afe87446bc9ad99ec945711"
}
```

`treatment_issued.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000025",
  "case_id": "01920000-0000-7000-8000-0000000000c2",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 25,
  "type": "treatment_issued",
  "schema_version": 1,
  "device_time": "2026-09-28T08:00:07.000Z",
  "content_version": "fixture-rice@0.1.0",
  "model_version": "placeholder-0.1.0",
  "payload": {
    "problem_id": "bacterial_leaf_blight",
    "treatment_id": "blb_standard",
    "steps": [
      { "key": "treatment.blb.step.drain", "kind": "free", "requires_worker_confirmation": false },
      { "key": "treatment.blb.step.remove", "kind": "free", "requires_worker_confirmation": false },
      { "key": "treatment.blb.step.copper", "kind": "purchase", "requires_worker_confirmation": true }
    ],
    "do_not_keys": ["treatment.blb.do_not.urea"],
    "safety_keys": ["treatment.blb.safety.gloves"],
    "act_within_key": "treatment.blb.act_within",
    "follow_up_days": 3
  },
  "payload_sha256": "3ffc2457e26806f0c58c8cdb169482292beac3694852f9a036136873b53c2726"
}
```

`action_taken.json`:

```json
{
  "event_id": "01920000-0000-7000-8000-000000000026",
  "case_id": "01920000-0000-7000-8000-0000000000c2",
  "profile_id": "01920000-0000-7000-8000-0000000000f1",
  "organization_id": "01920000-0000-7000-8000-0000000000a1",
  "device_id": "01920000-0000-7000-8000-0000000000d1",
  "device_seq": 26,
  "type": "action_taken",
  "schema_version": 1,
  "device_time": "2026-09-28T08:03:00.000Z",
  "content_version": "fixture-rice@0.1.0",
  "model_version": "placeholder-0.1.0",
  "payload": { "treatment_id": "blb_standard", "step_key": "treatment.blb.step.drain" },
  "payload_sha256": "d7c52579e59b90f985fd8a2f2b42ca1d0480d04f0cc3fadaddc2a00790fbaa0c"
}
```

In `contracts/README.md`, append:

```markdown
- Phase 1b froze `case_opened` (with an optional `field_id`), `quality_check_failed`,
  `diagnosis_presented`, `treatment_issued` and `action_taken`. `treatment_issued` carries the
  resolved steps, so a later pack never rewrites advice already given (plan §3.2).
```

- [ ] **Step 12: Prove Dart decodes every new fixture to its typed payload, hash intact**

In `mobile/packages/fd_domain/test/events/event_codec_test.dart`, add above `void main()`:

```dart
final blbTreatment = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [
    TreatmentStep(key: 'treatment.blb.step.drain', kind: StepKind.free),
    TreatmentStep(key: 'treatment.blb.step.remove', kind: StepKind.free),
    TreatmentStep(
      key: 'treatment.blb.step.copper',
      kind: StepKind.purchase,
      requiresWorkerConfirmation: true,
    ),
  ],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  safetyKeys: const ['treatment.blb.safety.gloves'],
  actWithinKey: 'treatment.blb.act_within',
  followUpDays: 3,
);
```

and inside `main()`:

```dart
  test('Phase 1b fixtures decode to typed payloads and keep their hashes', () {
    final expected = <String, CasePayload>{
      'case_opened_with_field.json': const CaseOpened(
        cropId: 'rice',
        unionId: 'fixture-union-1',
        fieldId: FieldId('01920000-0000-7000-8000-0000000000e1'),
      ),
      'quality_check_failed.json': QualityCheckFailed(
        evidenceType: EvidenceType.leafCloseup,
        reasons: const [QualityProblem.blurry],
      ),
      'diagnosis_presented.json': const DiagnosisPresented(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.fairlySure,
      ),
      'diagnosis_presented_abstain.json': const DiagnosisPresented(
        problemId: null,
        band: ConfidenceBand.dontKnow,
      ),
      'treatment_issued.json': TreatmentIssued(blbTreatment),
      'action_taken.json': const ActionTaken(
        treatmentId: 'blb_standard',
        stepKey: 'treatment.blb.step.drain',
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

In `mobile/packages/fd_domain/test/events/case_payload_test.dart`, change `const payloads = <CasePayload>[` to `final payloads = <CasePayload>[` and add these entries to the list:

```dart
      const CaseOpened(
        cropId: 'rice',
        unionId: 'u1',
        fieldId: FieldId('01920000-0000-7000-8000-0000000000e1'),
      ),
      QualityCheckFailed(
        evidenceType: EvidenceType.leafCloseup,
        reasons: const [QualityProblem.glare, QualityProblem.tooDark],
      ),
      const DiagnosisPresented(problemId: null, band: ConfidenceBand.dontKnow),
      TreatmentIssued(
        TreatmentTemplate(
          treatmentId: 't1',
          problemId: 'p',
          steps: const [TreatmentStep(key: 'a.b', kind: StepKind.free)],
          doNotKeys: const ['c.d'],
          followUpDays: 3,
        ),
      ),
      const ActionTaken(treatmentId: 't1', stepKey: 'a.b'),
```

- [ ] **Step 13: Run both languages' contract suites**

Run: `cd mobile/packages/fd_domain && fvm dart test && cd ../../../backend && uv run pytest tests/contracts -v`
Expected: Dart all green. Python: the payload-schema and fixture tests now cover five frozen types; the six new fixtures validate against the envelope and their payload schemas; no skip for `case_opened` any more.

- [ ] **Step 14: Commit** — the contract first, so it can be reviewed on its own

```bash
git add contracts/events/v1/payloads contracts/fixtures/v1/events/valid contracts/README.md
git commit -m "feat(contracts): freeze case_opened, quality_check_failed, diagnosis_presented, treatment_issued and action_taken"
git add mobile/packages/fd_domain
git commit -m "feat(domain): treatment templates, and the decider rules that issue and complete them"
```

### Task 3: the `fd_content` runtime — `Catalogue`, `AgronomyRules`, and the pack shelf

The first real adapter for `AgronomyRules` (a Phase 0 port) and for `Catalogue`, the presentation-only copy port that amendment-01 §3.3 lists for Phase 1. A `PackShelf` holds every installed pack version:
- the baseline, read in place from app assets (plan §4.4);
- any update Task 14 installs.

A new case opens with the newest compatible pack, and an old case keeps reading the version it opened with (plan §3.2). Rules and copy are separate ports on purpose: rules drive decisions, copy drives screens.

**Files:**
- Create:
  - `mobile/packages/fd_application/lib/src/content/ports/catalogue.dart`
  - `mobile/packages/fd_content/lib/src/{versions,pack_source,built_pack,pack_shelf}.dart`
  - `mobile/packages/fd_content/test/fixtures/baseline/pack.json` (generated, committed)
- Modify:
  - `mobile/packages/fd_application/lib/fd_application.dart`, `mobile/packages/fd_application/lib/src/testing/in_memory.dart`
  - `mobile/packages/fd_content/{pubspec.yaml, lib/fd_content.dart}`
  - `.github/workflows/ci.yml` (the content job rebuilds the fixture and diffs it)
- Test: `mobile/packages/fd_content/test/{pack_shelf,versions}_test.dart`

**Interfaces:**
- Consumes: the built pack format 1 (Task 1); `CaseRules`, `TreatmentTemplate`, `TreatmentStep`, `EvidenceType` (Task 2); `AgronomyRules` (Phase 0).
- Produces (exported from `package:fd_application/fd_application.dart`):
  - `final class CopyLine({required String key, required String text, Uri? audioUri, bool placeholderAudio = false})`
  - `final class LookAlike({required String problemId, required String whyKey})`
  - `final class ProblemCopy({required String problemId, required String nameKey, required List<String> typicalSignsKeys, required List<LookAlike> lookAlikes})`
  - `final class Place({required String id, required String nameKey, List<Place> children = const []})`
  - `final class PackCopy({required String contentVersion, required String language, required String? callCentre, required List<Place> districts, required Map<String, CopyLine> lines, required Map<String, ProblemCopy> problems})` with `CopyLine? line(String key)` and `ProblemCopy? problem(String problemId)`
  - `abstract interface class Catalogue { String get activeVersion; Future<PackCopy?> forVersion(String contentVersion); }`
  - In `package:fd_application/testing.dart`: `FakeCatalogue(PackCopy copy)`
- Produces (exported from `package:fd_content/fd_content.dart`):
  - `abstract interface class PackSource { Future<String> readString(String path); Uri audioUri(String path); }`; `DirectoryPackSource(Directory root)`
  - `BuiltPack.parse(Map<String, Object?> json, PackSource source)` with `contentVersion`, `packId`, `version`, `minAppVersion`, `rules` (`CaseRules`), `PackCopy? copy(String language)`
  - `PackShelf(Iterable<BuiltPack> packs, {required String appVersion, String language = 'bn'})`; `static Future<PackShelf> open(List<PackSource> sources, {required String appVersion, String language = 'bn'})`; `BuiltPack active`; `BuiltPack? byVersion(String contentVersion)`
  - `PackAgronomyRules(PackShelf) implements AgronomyRules`; `PackCatalogue(PackShelf) implements Catalogue`
  - `int compareVersions(String a, String b)` (semver `major.minor.patch`)

- [ ] **Step 1: Build the test fixture from the fixture pack**

```bash
cd content && uv run fasol-content build packs/fixture-rice --flavor dev --dest ../mobile/packages/fd_content/test/fixtures/baseline
```

Expected: prints the destination. `pack.json` is committed. The empty `audio/` folder isn't tracked by git, and no test needs it.

- [ ] **Step 2: Declare the `Catalogue` port** — `mobile/packages/fd_application/lib/src/content/ports/catalogue.dart`

```dart
// Copy for screens: text, audio and the pack's presentation data. Presentation only:
// no use case reads it (amendment-01 rev 2 §3.3). Keyed by version, so a case's screens
// read the pack the case opened with (plan §3.2).
final class CopyLine {
  const CopyLine({
    required this.key,
    required this.text,
    this.audioUri,
    this.placeholderAudio = false,
  });

  final String key;
  final String text;

  // The recorded clip, when the pack ships one: an asset: or file: URI.
  final Uri? audioUri;

  // The pack marks this key's audio as a TTS placeholder (dev and staging only).
  final bool placeholderAudio;
}

final class LookAlike {
  const LookAlike({required this.problemId, required this.whyKey});

  final String problemId;
  final String whyKey;
}

final class ProblemCopy {
  ProblemCopy({
    required this.problemId,
    required this.nameKey,
    required List<String> typicalSignsKeys,
    required List<LookAlike> lookAlikes,
  }) : typicalSignsKeys = List.unmodifiable(typicalSignsKeys),
       lookAlikes = List.unmodifiable(lookAlikes);

  final String problemId;
  final String nameKey;
  final List<String> typicalSignsKeys;

  // "What I ruled out, and why" (PRD §10.7).
  final List<LookAlike> lookAlikes;
}

// A district, upazila or union. Union-level location only (PRD §20).
final class Place {
  Place({required this.id, required this.nameKey, List<Place> children = const []})
    : children = List.unmodifiable(children);

  final String id;
  final String nameKey;
  final List<Place> children;
}

final class PackCopy {
  PackCopy({
    required this.contentVersion,
    required this.language,
    required this.callCentre,
    required List<Place> districts,
    required Map<String, CopyLine> lines,
    required Map<String, ProblemCopy> problems,
  }) : districts = List.unmodifiable(districts),
       _lines = Map.unmodifiable(lines),
       _problems = Map.unmodifiable(problems);

  final String contentVersion;
  final String language;
  final String? callCentre;
  final List<Place> districts;
  final Map<String, CopyLine> _lines;
  final Map<String, ProblemCopy> _problems;

  CopyLine? line(String key) => _lines[key];

  ProblemCopy? problem(String problemId) => _problems[problemId];
}

abstract interface class Catalogue {
  // The pack a new case opens with.
  String get activeVersion;

  // Null when that pack version is not installed on this device.
  Future<PackCopy?> forVersion(String contentVersion);
}
```

In `mobile/packages/fd_application/lib/fd_application.dart`, add `export 'src/content/ports/catalogue.dart';` after the `agronomy_rules.dart` export.

In `mobile/packages/fd_application/lib/src/testing/in_memory.dart`, add `import '../content/ports/catalogue.dart';` and append:

```dart
final class FakeCatalogue implements Catalogue {
  FakeCatalogue(this.copy);

  final PackCopy copy;

  @override
  String get activeVersion => copy.contentVersion;

  @override
  Future<PackCopy?> forVersion(String contentVersion) async =>
      contentVersion == copy.contentVersion ? copy : null;
}
```

- [ ] **Step 3: Give `fd_content` its dependencies** — replace `mobile/packages/fd_content/pubspec.yaml`

```yaml
name: fd_content
description: Content-pack runtime for Fasol Doctor. Built packs to domain rules and presentation copy (plan §3.1).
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

dev_dependencies:
  lints: ^6.0.0
  test: ^1.25.6
```

Run: `cd mobile && fvm dart pub get`

- [ ] **Step 4: Write the failing tests**

`mobile/packages/fd_content/test/versions_test.dart`:

```dart
import 'package:fd_content/fd_content.dart';
import 'package:test/test.dart';

void main() {
  test('orders by major, then minor, then patch', () {
    expect(compareVersions('0.1.0', '0.1.0'), 0);
    expect(compareVersions('0.2.0', '0.10.0'), lessThan(0));
    expect(compareVersions('1.0.0', '0.9.9'), greaterThan(0));
  });

  test('refuses anything but major.minor.patch', () {
    expect(() => compareVersions('1.0', '1.0.0'), throwsFormatException);
  });
}
```

`mobile/packages/fd_content/test/pack_shelf_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_content/fd_content.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const baselineVersion = 'fixture-rice@0.1.0';
final baseline = DirectoryPackSource(Directory('test/fixtures/baseline'));

// A copy of the baseline pack.json, changed, in its own temporary directory.
Future<DirectoryPackSource> variant(
  Map<String, Object?> Function(Map<String, Object?> pack) change,
) async {
  final dir = await Directory.systemTemp.createTemp('fd_pack');
  addTearDown(() => dir.delete(recursive: true));
  final json =
      jsonDecode(await baseline.readString('pack.json')) as Map<String, Object?>;
  await File('${dir.path}/pack.json').writeAsString(jsonEncode(change(json)));
  return DirectoryPackSource(dir);
}

Future<PackCopy> copyOf(PackShelf shelf, [String version = baselineVersion]) async =>
    (await PackCatalogue(shelf).forVersion(version))!;

void main() {
  late PackShelf shelf;

  setUp(() async {
    shelf = await PackShelf.open([baseline], appVersion: '0.1.0');
  });

  test('the baseline is the active pack for rules and copy', () {
    expect(PackAgronomyRules(shelf).activeVersion, baselineVersion);
    expect(PackCatalogue(shelf).activeVersion, baselineVersion);
  });

  test('rules come from the evidence policy and the treatments', () async {
    final rules = (await PackAgronomyRules(shelf).forVersion(baselineVersion))!;

    expect(rules.modelEligible, {
      EvidenceType.leafCloseup,
      EvidenceType.lesionMargin,
    });
    expect(rules.maxExtraAsks, 3);
    final blb = rules.treatmentFor('bacterial_leaf_blight')!;
    expect([for (final s in blb.steps) s.key], [
      'treatment.blb.step.drain',
      'treatment.blb.step.remove',
      'treatment.blb.step.copper',
    ]);
    expect(blb.steps.last.requiresWorkerConfirmation, isTrue);
    expect(blb.actWithinKey, 'treatment.blb.act_within');
    expect(rules.treatmentFor('brown_spot'), isNull);
  });

  test('copy lines carry text, and whether their audio is a placeholder', () async {
    final copy = await copyOf(shelf);
    final line = copy.line('ui.home.diagnose_now')!;

    expect(line.text, 'এখনই রোগ দেখুন');
    expect(line.placeholderAudio, isTrue);
    expect(line.audioUri, isNull);
    expect(copy.line('ui.not.a_key'), isNull);
    expect(copy.callCentre, '16123');
    expect(copy.language, 'bn');
  });

  test('problem copy lists typical signs and look-alikes', () async {
    final blb = (await copyOf(shelf)).problem('bacterial_leaf_blight')!;

    expect(blb.nameKey, 'problem.blb.name');
    expect(blb.typicalSignsKeys, ['problem.blb.sign.margin']);
    expect(
      [for (final l in blb.lookAlikes) (l.problemId, l.whyKey)],
      [('brown_spot', 'problem.blb.ruled_out.brown_spot')],
    );
  });

  test('locations are a district, upazila, union tree', () async {
    final [district] = (await copyOf(shelf)).districts;
    final [upazila] = district.children;

    expect(district.nameKey, 'loc.fixture_district');
    expect([for (final u in upazila.children) u.id], [
      'fixture-union-1',
      'fixture-union-2',
    ]);
    expect(upazila.children.first.children, isEmpty);
  });

  test('a version that is not installed has no rules and no copy', () async {
    expect(await PackAgronomyRules(shelf).forVersion('fixture-rice@9.9.9'), isNull);
    expect(await PackCatalogue(shelf).forVersion('fixture-rice@9.9.9'), isNull);
  });

  test('a recorded clip resolves inside its pack', () async {
    final sha = 'ab' * 32;
    final source = await variant((pack) {
      final bn = ((pack['strings']! as Map)['bn'] as Map).cast<String, Object?>();
      bn['ui.home.tip'] = {
        'text': 'x',
        'audio': {'sha256': sha, 'source': 'recorded', 'file': 'audio/$sha.opus'},
      };
      return pack;
    });
    final copy = await copyOf(
      await PackShelf.open([source], appVersion: '0.1.0'),
    );

    expect(
      copy.line('ui.home.tip')!.audioUri,
      Uri.file('${source.root.path}/audio/$sha.opus'),
    );
    expect(copy.line('ui.home.tip')!.placeholderAudio, isFalse);
  });

  test('the newest compatible pack becomes active; old versions stay', () async {
    final newer = await variant(
      (p) => {...p, 'version': '0.2.0', 'content_version': 'fixture-rice@0.2.0'},
    );
    final needsNewerApp = await variant(
      (p) => {
        ...p,
        'version': '0.3.0',
        'content_version': 'fixture-rice@0.3.0',
        'min_app_version': '9.0.0',
      },
    );

    final s = await PackShelf.open(
      [baseline, newer, needsNewerApp],
      appVersion: '0.1.0',
    );

    expect(PackAgronomyRules(s).activeVersion, 'fixture-rice@0.2.0');
    expect(
      await PackAgronomyRules(s).forVersion(baselineVersion),
      isNotNull,
      reason: 'a case opened on 0.1.0 keeps its pack',
    );
  });

  test('an unknown pack format is refused', () async {
    final future = await variant((p) => {...p, 'format': 2});
    expect(PackShelf.open([future], appVersion: '0.1.0'), throwsFormatException);
  });
}
```

Run: `cd mobile/packages/fd_content && fvm dart test`
Expected: compile errors (`DirectoryPackSource`, `PackShelf` … undefined).

- [ ] **Step 5: Semver ordering** — `mobile/packages/fd_content/lib/src/versions.dart`

```dart
// Orders "major.minor.patch" versions of packs and of the app (plan §4.4).
int compareVersions(String a, String b) {
  final left = _parts(a);
  final right = _parts(b);
  for (var i = 0; i < 3; i++) {
    final c = left[i].compareTo(right[i]);
    if (c != 0) return c;
  }
  return 0;
}

List<int> _parts(String version) {
  final parts = version.split('.');
  if (parts.length != 3) {
    throw FormatException('not a major.minor.patch version: $version');
  }
  return [for (final p in parts) int.parse(p)];
}
```

- [ ] **Step 6: Where a pack's files come from** — `mobile/packages/fd_content/lib/src/pack_source.dart`

```dart
import 'dart:io';

// Where a built pack's files are read from (decision P1b-4). The baseline is read in
// place from app assets (plan §4.4), through a source farmer_app provides; installed
// updates live in a directory.
abstract interface class PackSource {
  Future<String> readString(String path);

  // Where the player finds a clip the pack lists, e.g. audio/<sha256>.opus.
  Uri audioUri(String path);
}

final class DirectoryPackSource implements PackSource {
  DirectoryPackSource(this.root);

  final Directory root;

  @override
  Future<String> readString(String path) =>
      File('${root.path}/$path').readAsString();

  @override
  Uri audioUri(String path) => Uri.file('${root.path}/$path');
}
```

- [ ] **Step 7: One built pack** — `mobile/packages/fd_content/lib/src/built_pack.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'pack_source.dart';

// One built pack version, format 1 (content/src/fasol_content/build.py). This adapter
// owns the mapping from the pack's JSON to domain rules and presentation copy
// (amendment-01 rev 2 §3.4).
final class BuiltPack {
  BuiltPack._({
    required this.contentVersion,
    required this.packId,
    required this.version,
    required this.minAppVersion,
    required this.rules,
    required String? callCentre,
    required List<Place> districts,
    required Map<String, ProblemCopy> problems,
    required Map<String, Map<String, CopyLine>> lines,
  }) : _callCentre = callCentre,
       _districts = districts,
       _problems = problems,
       _lines = lines;

  static const format = 1;

  factory BuiltPack.parse(Map<String, Object?> json, PackSource source) {
    if (json['format'] != format) {
      throw FormatException('unsupported pack format: ${json['format']}');
    }
    final policy = _map(json['evidence_policy']);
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
      ),
      callCentre: json['call_centre'] as String?,
      districts: [
        for (final d in _list(json['locations']))
          _place(_map(d), const ['upazilas', 'unions']),
      ],
      problems: {
        for (final MapEntry(key: id, value: p) in _map(json['problems']).entries)
          id: _problem(id, _map(p)),
      },
      lines: {
        for (final MapEntry(key: language, value: entries)
            in _map(json['strings']).entries)
          language: {
            for (final MapEntry(key: key, value: entry) in _map(entries).entries)
              key: _line(key, _map(entry), source),
          },
      },
    );
  }

  final String contentVersion;
  final String packId;
  final String version;
  final String minAppVersion;
  final CaseRules rules;
  final String? _callCentre;
  final List<Place> _districts;
  final Map<String, ProblemCopy> _problems;
  final Map<String, Map<String, CopyLine>> _lines;
  final _copies = <String, PackCopy>{};

  // Null when the pack has no copy in that language.
  PackCopy? copy(String language) {
    final lines = _lines[language];
    if (lines == null) return null;
    return _copies[language] ??= PackCopy(
      contentVersion: contentVersion,
      language: language,
      callCentre: _callCentre,
      districts: _districts,
      lines: lines,
      problems: _problems,
    );
  }

  static TreatmentTemplate _treatment(Map<String, Object?> t) =>
      TreatmentTemplate(
        treatmentId: t['id']! as String,
        problemId: t['problem_id']! as String,
        steps: [for (final s in _list(t['steps'])) TreatmentStep.fromJson(_map(s))],
        doNotKeys: _strings(t['do_not_keys']),
        safetyKeys: t['safety_keys'] == null ? const [] : _strings(t['safety_keys']),
        actWithinKey: t['act_within_key'] as String?,
        followUpDays: t['follow_up_days']! as int,
      );

  static ProblemCopy _problem(String id, Map<String, Object?> p) => ProblemCopy(
    problemId: id,
    nameKey: p['name_key']! as String,
    typicalSignsKeys: _strings(p['typical_signs_keys']),
    lookAlikes: [
      for (final l in _list(p['look_alikes']))
        LookAlike(
          problemId: _map(l)['problem_id']! as String,
          whyKey: _map(l)['why_key']! as String,
        ),
    ],
  );

  // childLevels names the list under each level: districts hold upazilas, upazilas
  // hold unions, unions hold nothing.
  static Place _place(Map<String, Object?> json, List<String> childLevels) => Place(
    id: json['id']! as String,
    nameKey: json['name_key']! as String,
    children: childLevels.isEmpty
        ? const []
        : [
            for (final child in _list(json[childLevels.first]))
              _place(_map(child), childLevels.sublist(1)),
          ],
  );

  static CopyLine _line(
    String key,
    Map<String, Object?> entry,
    PackSource source,
  ) {
    final audio = _map(entry['audio']);
    final file = audio['file'] as String?;
    return CopyLine(
      key: key,
      text: entry['text']! as String,
      audioUri: file == null ? null : source.audioUri(file),
      placeholderAudio: audio['source'] == 'tts-placeholder',
    );
  }

  static Map<String, Object?> _map(Object? value) =>
      (value! as Map).cast<String, Object?>();

  static List<Object?> _list(Object? value) => (value! as List).cast<Object?>();

  static List<String> _strings(Object? value) => (value! as List).cast<String>();
}
```

- [ ] **Step 8: The shelf and the two ports** — `mobile/packages/fd_content/lib/src/pack_shelf.dart`

```dart
import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'built_pack.dart';
import 'pack_source.dart';
import 'versions.dart';

// The packs installed on this device: the baseline from app assets plus any updates
// (Task 14). A new case opens with the newest pack this app can read; an old case keeps
// the version it opened with, which stays on the shelf (plan §3.2).
final class PackShelf {
  PackShelf(
    Iterable<BuiltPack> packs, {
    required String appVersion,
    this.language = 'bn',
  }) : _packs = {for (final p in packs) p.contentVersion: p} {
    final compatible = [
      for (final p in _packs.values)
        if (compareVersions(p.minAppVersion, appVersion) <= 0) p,
    ];
    if (compatible.isEmpty) {
      throw StateError('no installed pack works with app $appVersion');
    }
    active = compatible.reduce(
      (a, b) => compareVersions(a.version, b.version) >= 0 ? a : b,
    );
  }

  static Future<PackShelf> open(
    List<PackSource> sources, {
    required String appVersion,
    String language = 'bn',
  }) async => PackShelf(
    [
      for (final source in sources)
        BuiltPack.parse(
          jsonDecode(await source.readString('pack.json')) as Map<String, Object?>,
          source,
        ),
    ],
    appVersion: appVersion,
    language: language,
  );

  final String language;
  late final BuiltPack active;
  final Map<String, BuiltPack> _packs;

  BuiltPack? byVersion(String contentVersion) => _packs[contentVersion];
}

final class PackAgronomyRules implements AgronomyRules {
  PackAgronomyRules(this._shelf);

  final PackShelf _shelf;

  @override
  String get activeVersion => _shelf.active.contentVersion;

  @override
  Future<CaseRules?> forVersion(String contentVersion) async =>
      _shelf.byVersion(contentVersion)?.rules;
}

final class PackCatalogue implements Catalogue {
  PackCatalogue(this._shelf);

  final PackShelf _shelf;

  @override
  String get activeVersion => _shelf.active.contentVersion;

  @override
  Future<PackCopy?> forVersion(String contentVersion) async =>
      _shelf.byVersion(contentVersion)?.copy(_shelf.language);
}
```

Replace `mobile/packages/fd_content/lib/fd_content.dart`:

```dart
library;

// PackAgronomyRules and PackCatalogue implement fd_application's AgronomyRules and
// Catalogue ports (amendment-01 rev 2 §3.3).
export 'src/built_pack.dart';
export 'src/pack_shelf.dart';
export 'src/pack_source.dart';
export 'src/versions.dart';
```

- [ ] **Step 9: Run the tests and the layer rules**

Run: `cd mobile/packages/fd_content && fvm dart analyze && fvm dart test && cd ../.. && fvm dart run tool/check_layers.dart`
Expected: 11 tests pass; analyzer clean; `check_layers: OK`.

- [ ] **Step 10: Keep the test fixture honest in CI** — in `.github/workflows/ci.yml`

In the `changes` job's filter, change the `content` line to:

```yaml
            content: ['content/**', 'contracts/content-pack/**', 'mobile/packages/fd_content/test/fixtures/**']
```

In the `content` job, add after "validate every pack (dev flavor)":

```yaml
      - name: the fd_content test fixture matches the fixture pack
        run: |
          uv run fasol-content build packs/fixture-rice --flavor dev --dest ../mobile/packages/fd_content/test/fixtures/baseline
          git diff --exit-code -- ../mobile/packages/fd_content/test/fixtures
```

- [ ] **Step 11: Commit**

```bash
git add mobile/packages/fd_application mobile/packages/fd_content .github/workflows/ci.yml
git commit -m "feat(content): pack shelf, AgronomyRules and the Catalogue copy port"
```

### Task 4: the spoken UI kit, and the raw-string check

`fd_ui_kit` is empty since Task 6b. It gets the widgets every screen is built from, and the console will reuse them (plan §3.1):
- `SpokenScreen` plays its lines in order on entry, keeps a repeat button visible, and shows the "sound not available" marker when a line can't sound (flows §15).
- `SpokenText` shows a pack line for a key.
- `BandPicture` shows confidence as four dots, never a number.
- The big choice tile, the big button and the sync badge.

The kit depends on Flutter only, so it can't see the `Catalogue` port. A `SpokenScope` above the app hands it a key → line lookup and a `Voice`; `fd_farmer_ui` fills both in (Task 6).

The CI check that plan §9 asks for lands here: no `Text('…')` literal under `fd_farmer_ui/lib/features/**`. The mobile job also learns to run `flutter test` for Flutter packages; so far every tested package was pure Dart.

**Files:**
- Create:
  - `mobile/packages/fd_ui_kit/lib/src/{spoken_line,voice,spoken_scope,spoken_text,spoken_screen,band_picture,choice_tile,big_button,sync_badge,digits,theme}.dart`
  - `mobile/tool/check_raw_strings.dart`
- Modify:
  - `mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart`
  - `mobile/tool/check_layers.dart` (`fd_platform` is an adapter), `mobile/test/check_layers_test.dart`
  - `.github/workflows/ci.yml` (Flutter package tests, the raw-string check)
- Test:
  - `mobile/packages/fd_ui_kit/test/support/fake_voice.dart`
  - `mobile/packages/fd_ui_kit/test/{spoken_screen,spoken_text,band_picture,sync_badge,digits}_test.dart`
  - `mobile/test/check_raw_strings_test.dart`

**Interfaces:**
- Consumes: nothing but Flutter.
- Produces (exported from `package:fd_ui_kit/fd_ui_kit.dart`):
  - `final class SpokenLine({required String key, required String text, Uri? audio, bool placeholder = false})`
  - `abstract interface class Voice { Future<bool> say(SpokenLine line); Future<void> stop(); }` (`false` = couldn't sound)
  - `typedef LineLookup = SpokenLine? Function(String key)`; `class SpokenScope extends InheritedWidget({required LineLookup lookup, required Voice voice, required Widget child})` with `static SpokenScope of(BuildContext)` and `SpokenLine line(String key)` (an unknown key falls back to showing the key)
  - `class SpokenText(String textKey, {TextStyle? style, TextAlign? textAlign, bool speakOnTap = false})`
  - `class SpokenScreen({required List<String> lines, required Widget body})`: widget keys `Key('repeat')` and `Key('sound-unavailable')`
  - `class BandPicture({required int filled, required String labelKey})` (0–4 dots)
  - `class ChoiceTile({required String textKey, required IconData icon, required VoidCallback onTap})`
  - `class BigButton({required String textKey, required IconData icon, required VoidCallback? onPressed, bool primary = true})`
  - `class SyncBadge({required int waiting})`: widget key `Key('sync-badge')`; a tap says `ui.sync.waiting`
  - `String banglaDigits(int n)`; `ThemeData fasolTheme()`
- Produces (tooling): `List<String> rawStringViolations(Map<String, String> sources)` in `mobile/tool/check_raw_strings.dart`; `fvm dart run tool/check_raw_strings.dart` prints `check_raw_strings: OK`.

- [ ] **Step 1: A fake voice and a test harness** — `mobile/packages/fd_ui_kit/test/support/fake_voice.dart`

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

// Remembers what it was asked to say. Keys in [silent] can't be sounded.
final class FakeVoice implements Voice {
  FakeVoice({this.silent = const {}});

  final Set<String> silent;
  final said = <String>[];
  var stops = 0;

  @override
  Future<bool> say(SpokenLine line) async {
    said.add(line.key);
    return !silent.contains(line.key);
  }

  @override
  Future<void> stop() async => stops++;
}

Widget harness(
  Widget child, {
  required Voice voice,
  Map<String, String> texts = const {},
}) => MaterialApp(
  home: SpokenScope(
    lookup: (key) =>
        texts.containsKey(key) ? SpokenLine(key: key, text: texts[key]!) : null,
    voice: voice,
    child: child,
  ),
);
```

- [ ] **Step 2: Write the failing widget tests**

`mobile/packages/fd_ui_kit/test/spoken_screen_test.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

const screen = SpokenScreen(lines: ['a.one', 'a.two'], body: SizedBox());

void main() {
  testWidgets('speaks its lines in order on entry', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(harness(screen, voice: voice));
    await tester.pumpAndSettle();

    expect(voice.said, ['a.one', 'a.two']);
  });

  testWidgets('the repeat button is always there and says them again', (
    tester,
  ) async {
    final voice = FakeVoice();
    await tester.pumpWidget(harness(screen, voice: voice));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('repeat')));
    await tester.pumpAndSettle();

    expect(voice.said, ['a.one', 'a.two', 'a.one', 'a.two']);
  });

  testWidgets('a line that cannot sound shows the marker', (tester) async {
    final voice = FakeVoice(silent: {'a.two'});
    await tester.pumpWidget(harness(screen, voice: voice));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sound-unavailable')), findsOneWidget);
  });

  testWidgets('no marker when every line sounds', (tester) async {
    await tester.pumpWidget(harness(screen, voice: FakeVoice()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sound-unavailable')), findsNothing);
  });

  testWidgets('leaving the screen stops the voice', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(harness(screen, voice: voice));
    await tester.pumpAndSettle();
    final before = voice.stops;

    await tester.pumpWidget(harness(const SizedBox(), voice: voice));

    expect(voice.stops, before + 1);
  });
}
```

`mobile/packages/fd_ui_kit/test/spoken_text_test.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

void main() {
  testWidgets('shows the pack text for its key', (tester) async {
    await tester.pumpWidget(
      harness(
        const SpokenText('ui.nav.home'),
        voice: FakeVoice(),
        texts: {'ui.nav.home': 'হোম'},
      ),
    );

    expect(find.text('হোম'), findsOneWidget);
  });

  testWidgets('an unknown key shows itself, so a missing line is visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(const SpokenText('ui.not.a_key'), voice: FakeVoice()),
    );

    expect(find.text('ui.not.a_key'), findsOneWidget);
  });

  testWidgets('with speakOnTap, a tap says the line', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(
      harness(
        const SpokenText('ui.nav.home', speakOnTap: true),
        voice: voice,
        texts: {'ui.nav.home': 'হোম'},
      ),
    );

    await tester.tap(find.text('হোম'));

    expect(voice.said, ['ui.nav.home']);
  });
}
```

`mobile/packages/fd_ui_kit/test/band_picture_test.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

void main() {
  testWidgets('fills one dot per band step, with words and no number', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(
        const BandPicture(filled: 3, labelKey: 'ui.band.fairly_sure'),
        voice: FakeVoice(),
        texts: {'ui.band.fairly_sure': 'মোটামুটি নিশ্চিত'},
      ),
    );

    expect(find.byIcon(Icons.circle), findsNWidgets(3));
    expect(find.byIcon(Icons.circle_outlined), findsNWidgets(1));
    expect(find.text('মোটামুটি নিশ্চিত'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });
}
```

`mobile/packages/fd_ui_kit/test/sync_badge_test.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

void main() {
  testWidgets('hidden when nothing waits', (tester) async {
    await tester.pumpWidget(
      harness(const SyncBadge(waiting: 0), voice: FakeVoice()),
    );

    expect(find.byKey(const Key('sync-badge')), findsNothing);
  });

  testWidgets('counts in Bangla digits, and a tap says why', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(harness(const SyncBadge(waiting: 3), voice: voice));

    expect(find.text('৩'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sync-badge')));
    expect(voice.said, ['ui.sync.waiting']);
  });
}
```

`mobile/packages/fd_ui_kit/test/digits_test.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('writes numbers in Bangla digits', () {
    expect(banglaDigits(0), '০');
    expect(banglaDigits(1203), '১২০৩');
  });
}
```

Run: `cd mobile/packages/fd_ui_kit && fvm flutter test`
Expected: compile errors (`SpokenScreen`, `SpokenScope` … undefined).

- [ ] **Step 3: Lines, the voice port, and the scope**

`mobile/packages/fd_ui_kit/lib/src/spoken_line.dart`:

```dart
import 'package:flutter/foundation.dart';

// One line of copy with its sound (plan global constraints: no text without audio).
@immutable
final class SpokenLine {
  const SpokenLine({
    required this.key,
    required this.text,
    this.audio,
    this.placeholder = false,
  });

  final String key;
  final String text;

  // The recorded clip, when there is one.
  final Uri? audio;

  // No clip yet; dev and staging may speak the text instead (phase-1b decision P1b-7).
  final bool placeholder;
}
```

`mobile/packages/fd_ui_kit/lib/src/voice.dart`:

```dart
import 'spoken_line.dart';

// Plays lines. farmer_app provides it (phase-1b decision P1b-14).
abstract interface class Voice {
  // Completes when the line has finished. False when it couldn't be sounded, so the
  // screen shows the "sound not available" marker (flows §15).
  Future<bool> say(SpokenLine line);

  Future<void> stop();
}
```

`mobile/packages/fd_ui_kit/lib/src/spoken_scope.dart`:

```dart
import 'package:flutter/widgets.dart';

import 'spoken_line.dart';
import 'voice.dart';

typedef LineLookup = SpokenLine? Function(String key);

// Hands the kit its copy and its voice. fd_farmer_ui fills the lookup from the pack
// (the kit can't see fd_application, plan §3.1).
class SpokenScope extends InheritedWidget {
  const SpokenScope({
    super.key,
    required this.lookup,
    required this.voice,
    required super.child,
  });

  final LineLookup lookup;
  final Voice voice;

  static SpokenScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SpokenScope>();
    assert(scope != null, 'no SpokenScope above this widget');
    return scope!;
  }

  // An unknown key shows itself and can't sound. The pack test (Task 6) keeps that from
  // shipping.
  SpokenLine line(String key) => lookup(key) ?? SpokenLine(key: key, text: key);

  @override
  bool updateShouldNotify(SpokenScope oldWidget) =>
      oldWidget.lookup != lookup || oldWidget.voice != voice;
}
```

- [ ] **Step 4: `SpokenText` and `SpokenScreen`**

`mobile/packages/fd_ui_kit/lib/src/spoken_text.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_scope.dart';

// Every user-facing word goes through this (plan §9, the raw-string check).
class SpokenText extends StatelessWidget {
  const SpokenText(
    this.textKey, {
    super.key,
    this.style,
    this.textAlign,
    this.speakOnTap = false,
  });

  final String textKey;
  final TextStyle? style;
  final TextAlign? textAlign;

  // Off inside buttons, where the tap belongs to the button.
  final bool speakOnTap;

  @override
  Widget build(BuildContext context) {
    final scope = SpokenScope.of(context);
    final line = scope.line(textKey);
    final text = Text(line.text, style: style, textAlign: textAlign);
    if (!speakOnTap) return text;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => scope.voice.say(line),
      child: text,
    );
  }
}
```

`mobile/packages/fd_ui_kit/lib/src/spoken_screen.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'spoken_scope.dart';
import 'spoken_text.dart';
import 'voice.dart';

// Every screen is one of these: its lines play in order on entry, a repeat button is
// always visible, and a line that couldn't sound shows the marker (flows §15).
class SpokenScreen extends StatefulWidget {
  const SpokenScreen({super.key, required this.lines, required this.body});

  static const soundUnavailableKey = 'ui.common.sound_unavailable';

  // Keys, spoken in order.
  final List<String> lines;
  final Widget body;

  @override
  State<SpokenScreen> createState() => _SpokenScreenState();
}

class _SpokenScreenState extends State<SpokenScreen> {
  Voice? _voice;
  var _silent = false;

  // Bumped to cancel a sequence in flight (repeat, new lines, or leaving the screen).
  var _run = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speak());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voice = SpokenScope.of(context).voice;
  }

  @override
  void didUpdateWidget(SpokenScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.lines, widget.lines)) _speak();
  }

  Future<void> _speak() async {
    if (!mounted) return;
    final scope = SpokenScope.of(context);
    final run = ++_run;
    await scope.voice.stop();
    var silent = false;
    for (final key in widget.lines) {
      if (!mounted || run != _run) return;
      if (!await scope.voice.say(scope.line(key))) silent = true;
    }
    if (mounted && run == _run) setState(() => _silent = silent);
  }

  @override
  void dispose() {
    _run++;
    _voice?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        if (_silent)
          const Row(
            key: Key('sound-unavailable'),
            children: [
              Icon(Icons.volume_off),
              SizedBox(width: 4),
              SpokenText(SpokenScreen.soundUnavailableKey),
            ],
          ),
        IconButton(
          key: const Key('repeat'),
          iconSize: 32,
          icon: const Icon(Icons.replay),
          onPressed: _speak,
        ),
      ],
    ),
    body: SafeArea(
      child: Padding(padding: const EdgeInsets.all(16), child: widget.body),
    ),
  );
}
```

- [ ] **Step 5: The component set**

`mobile/packages/fd_ui_kit/lib/src/band_picture.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_text.dart';

// Confidence as a picture plus words, never a number (PRD §10.6).
class BandPicture extends StatelessWidget {
  const BandPicture({super.key, required this.filled, required this.labelKey})
    : assert(filled >= 0 && filled <= 4);

  final int filled;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(
              i < filled ? Icons.circle : Icons.circle_outlined,
              size: 20,
              color: color,
            ),
          ),
        const SizedBox(width: 8),
        Flexible(child: SpokenText(labelKey)),
      ],
    );
  }
}
```

`mobile/packages/fd_ui_kit/lib/src/choice_tile.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_text.dart';

// A big picture-and-word answer: one tap answers the screen's one question.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.textKey,
    required this.icon,
    required this.onTap,
  });

  final String textKey;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(icon, size: 40),
            const SizedBox(width: 16),
            Expanded(
              child: SpokenText(
                textKey,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
```

`mobile/packages/fd_ui_kit/lib/src/big_button.dart`:

```dart
import 'package:flutter/material.dart';

import 'spoken_text.dart';

class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.textKey,
    required this.icon,
    required this.onPressed,
    this.primary = true,
  });

  final String textKey;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 28),
        const SizedBox(width: 12),
        Flexible(child: SpokenText(textKey, textAlign: TextAlign.center)),
      ],
    );
    const style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size.fromHeight(64)),
    );
    return primary
        ? FilledButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }
}
```

`mobile/packages/fd_ui_kit/lib/src/digits.dart`:

```dart
const _bangla = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

String banglaDigits(int n) => [
  for (final unit in n.toString().codeUnits)
    unit >= 0x30 && unit <= 0x39 ? _bangla[unit - 0x30] : String.fromCharCode(unit),
].join();
```

`mobile/packages/fd_ui_kit/lib/src/sync_badge.dart`:

```dart
import 'package:flutter/material.dart';

import 'digits.dart';
import 'spoken_scope.dart';

// A calm backlog marker (flows §15): hidden when nothing waits; a tap says why.
class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key, required this.waiting});

  static const lineKey = 'ui.sync.waiting';

  final int waiting;

  @override
  Widget build(BuildContext context) {
    if (waiting == 0) return const SizedBox.shrink();
    final scope = SpokenScope.of(context);
    return IconButton(
      key: const Key('sync-badge'),
      onPressed: () => scope.voice.say(scope.line(lineKey)),
      icon: Badge(
        label: Text(banglaDigits(waiting)),
        child: const Icon(Icons.cloud_upload_outlined),
      ),
    );
  }
}
```

`mobile/packages/fd_ui_kit/lib/src/theme.dart`:

```dart
import 'package:flutter/material.dart';

// Large type and big touch targets for first-time smartphone users.
ThemeData fasolTheme() {
  final base = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32)),
    visualDensity: VisualDensity.comfortable,
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 20),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 18),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontSize: 24),
    ),
  );
}
```

Replace `mobile/packages/fd_ui_kit/lib/fd_ui_kit.dart`:

```dart
library;

export 'src/band_picture.dart';
export 'src/big_button.dart';
export 'src/choice_tile.dart';
export 'src/digits.dart';
export 'src/spoken_line.dart';
export 'src/spoken_scope.dart';
export 'src/spoken_screen.dart';
export 'src/spoken_text.dart';
export 'src/sync_badge.dart';
export 'src/theme.dart';
export 'src/voice.dart';
```

- [ ] **Step 6: Run the kit's tests**

Run: `cd mobile/packages/fd_ui_kit && fvm flutter analyze && fvm flutter test`
Expected: 12 tests pass; analyzer clean.

- [ ] **Step 7: Write the failing raw-string test** — `mobile/test/check_raw_strings_test.dart`

```dart
import 'package:test/test.dart';

import '../tool/check_raw_strings.dart';

void main() {
  test('a Text literal is a violation, with its file and line', () {
    expect(
      rawStringViolations({
        'home.dart': "const x = 1;\n    child: Text('হোম'),",
      }),
      ["home.dart:2: child: Text('হোম'),"],
    );
  });

  test('a TextSpan literal is a violation', () {
    expect(rawStringViolations({'a.dart': "TextSpan(text: 'x')"}), hasLength(1));
  });

  test('SpokenText keys and non-literal Text are fine', () {
    expect(
      rawStringViolations({
        'a.dart': "SpokenText('ui.nav.home')\nText(banglaDigits(count))",
      }),
      isEmpty,
    );
  });
}
```

Run: `cd mobile && fvm dart test test/check_raw_strings_test.dart`
Expected: FAIL (`tool/check_raw_strings.dart` doesn't exist).

- [ ] **Step 8: The check** — `mobile/tool/check_raw_strings.dart`

```dart
// No user-facing literal in fd_farmer_ui's features: every word comes from the pack
// through SpokenText(key) (plan §9). Run from mobile/: fvm dart run tool/check_raw_strings.dart
import 'dart:io';

final _patterns = [
  RegExp(r'''\bText\(\s*r?['"]'''),
  RegExp(r'''\bTextSpan\(\s*text:\s*r?['"]'''),
];

List<String> rawStringViolations(Map<String, String> sources) => [
  for (final MapEntry(key: path, value: source) in sources.entries)
    for (final (i, line) in source.split('\n').indexed)
      if (_patterns.any((p) => p.hasMatch(line)))
        '$path:${i + 1}: ${line.trim()}',
];

void main() {
  final root = Directory('packages/fd_farmer_ui/lib/features');
  final violations = rawStringViolations({
    if (root.existsSync())
      for (final file
          in root
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart')))
        file.path: file.readAsStringSync(),
  });
  if (violations.isEmpty) {
    stdout.writeln('check_raw_strings: OK');
    return;
  }
  for (final violation in violations) {
    stderr.writeln('check_raw_strings: $violation');
  }
  exitCode = 1;
}
```

Run: `cd mobile && fvm dart test test/check_raw_strings_test.dart && fvm dart run tool/check_raw_strings.dart`
Expected: 3 tests pass; `check_raw_strings: OK`.

- [ ] **Step 9: `fd_platform` is an adapter** (Task 5 creates it; no screen may import it)

In `mobile/test/check_layers_test.dart`, add inside `main()`:

```dart
  test('a screen package depending on fd_platform is a violation', () {
    expect(
      checkLayers([
        pkg('fd_farmer_ui', deps: {'fd_application', 'fd_domain', 'fd_ui_kit', 'fd_platform'}),
      ]),
      ['fd_farmer_ui depends on adapter fd_platform'],
    );
  });
```

Run: `cd mobile && fvm dart test test/check_layers_test.dart`
Expected: FAIL on the new test.

In `mobile/tool/check_layers.dart`, add `'fd_platform',` to the `adapters` set.

Run it again. Expected: all tests pass.

- [ ] **Step 10: CI runs Flutter package tests and the raw-string check** — in `.github/workflows/ci.yml`

In the `mobile` job, replace the step named `unit tests (pure Dart packages, integration excluded)` with:

```yaml
      - name: package tests (flutter test for Flutter packages, dart test for the rest; integration excluded)
        run: |
          for p in packages/*; do
            find "$p/test" -name '*_test.dart' 2>/dev/null | grep -q . || continue
            if grep -q 'sdk: flutter' "$p/pubspec.yaml"; then
              (cd "$p" && flutter test) || exit 1
            else
              (cd "$p" && dart test -x integration) || exit 1
            fi
          done
      - run: dart run tool/check_raw_strings.dart
```

In the `architecture` job's `mobile layer rules` step, replace `dart test test/check_layers_test.dart` with `dart test test`.

- [ ] **Step 11: Commit**

```bash
git add mobile/packages/fd_ui_kit mobile/tool mobile/test .github/workflows/ci.yml
git commit -m "feat(app): the spoken UI kit, and a CI check that no screen holds a raw string"
```

### Task 5: `fd_platform` — the one place for Android code

Phase 1a defined `DeviceKey` and `CredentialStore` and left their Android halves for 1b. This task puts all the Kotlin the phase needs into one local Flutter plugin (P1b-3):
- **Device key.** An ECDSA P-256 key in the Android Keystore; it signs, and never leaves the Keystore (P1a-2).
- **Secrets.** Small secrets in the app's files dir, sealed with AES-GCM under a Keystore key. The device token pair lives here.
- **Files dir and free space.** Evidence photos go in the files dir, never the cache, because Android Go clears the cache (plan §3.2). Free space drives the storage-full warning.
- **Dial.** `ACTION_DIAL` works offline and needs no permission.
- **Dev voice.** The phone's TTS engine speaks placeholder lines in dev and staging (P1b-7). A call completes when the utterance ends, so a screen can play its lines in order.

It's a plugin, not a channel in `MainActivity`, because `GeneratedPluginRegistrant` registers plugins in every Flutter engine, including WorkManager's background engine (Task 11). The Dart API is raw calls; `farmer_app` adapts them to the ports (Tasks 6 and 11), so the plugin depends on nothing but Flutter.

**Files:**
- Create: `mobile/packages/fd_platform/` (from the plugin template, then trimmed):
  - `pubspec.yaml`, `lib/fd_platform.dart`
  - `android/src/main/kotlin/dev/fasoldoctor/fd_platform/{FdPlatformPlugin,DeviceKeys,Secrets,Speech}.kt`
- Modify: `mobile/pubspec.yaml` (workspace member), `mobile/apps/farmer_app/pubspec.yaml` (depends on it)
- Test: `mobile/packages/fd_platform/test/fd_platform_test.dart`

**Interfaces:**
- Consumes: nothing.
- Produces (`package:fd_platform/fd_platform.dart`):
  - `class FdPlatform({MethodChannel? channel})`, channel `dev.fasoldoctor/fd_platform`:
    - `Future<String> filesDir()`, `Future<int> freeBytes()`
    - `Future<Uint8List> devicePublicKey()` (SubjectPublicKeyInfo DER), `Future<Uint8List> deviceSign(Uint8List message)` (SHA256withECDSA, DER)
    - `Future<Uint8List?> readSecret(String name)`, `Future<void> writeSecret(String name, Uint8List bytes)`, `Future<void> deleteSecret(String name)`: `name` matches `[a-z_]{1,32}`
    - `Future<void> dial(String number)`
    - `Future<bool> speak(String text, {String language = 'bn-BD'})` (false = not spoken), `Future<void> stopSpeaking()`

- [ ] **Step 1: Generate the plugin, then trim it**

```bash
cd mobile/packages
fvm flutter create --template=plugin --platforms=android --org dev.fasoldoctor \
  --project-name fd_platform -a kotlin fd_platform
cd fd_platform
rm -rf example test android/src/test CHANGELOG.md LICENSE lib/*.dart \
  android/src/main/kotlin/dev/fasoldoctor/fd_platform/*.kt
```

Open the generated `android/build.gradle.kts` (or `android/build.gradle`, if the template made the Groovy file) and set the minimum SDK in `defaultConfig`: `minSdk = 24` in Kotlin DSL, `minSdk 24` in Groovy. Keystore EC keys need API 23, and the app's minSdk is 24 (plan §8.4).

Replace `mobile/packages/fd_platform/pubspec.yaml`:

```yaml
name: fd_platform
description: Fasol Doctor's Android code (phase-1b decision P1b-3). Keystore key, sealed secrets, files dir, dialer, dev TTS. Only farmer_app depends on it.
version: 0.1.0
publish_to: none
resolution: workspace

environment:
  sdk: ^3.11.0
  flutter: ">=3.41.0"

dependencies:
  flutter:
    sdk: flutter

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0

flutter:
  plugin:
    platforms:
      android:
        package: dev.fasoldoctor.fd_platform
        pluginClass: FdPlatformPlugin
```

Replace `mobile/packages/fd_platform/README.md` with one line: `Fasol Doctor's Android platform code. See phase-1b-plan.md Task 5.`

In `mobile/pubspec.yaml`, add `  - packages/fd_platform` to `workspace:`, after `packages/fd_port_contracts`. Then run `cd mobile && fvm dart pub get`.

- [ ] **Step 2: Write the failing channel tests** — `mobile/packages/fd_platform/test/fd_platform_test.dart`

```dart
import 'dart:typed_data';

import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(FdPlatform.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late Object? Function(MethodCall call) answer;
  final platform = FdPlatform();

  setUp(() {
    calls.clear();
    answer = (_) => null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer(call);
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('signs with the Keystore key', () async {
    answer = (_) => Uint8List.fromList([1, 2, 3]);

    expect(await platform.deviceSign(Uint8List.fromList([9])), [1, 2, 3]);
    expect(calls.single.method, 'deviceSign');
    expect(calls.single.arguments, {
      'message': Uint8List.fromList([9]),
    });
  });

  test('reads the public key', () async {
    answer = (_) => Uint8List.fromList([48, 89]);
    expect(await platform.devicePublicKey(), [48, 89]);
  });

  test('a missing secret reads as null', () async {
    expect(await platform.readSecret('device_tokens'), isNull);
    expect(calls.single.arguments, {'name': 'device_tokens'});
  });

  test('writes and deletes a secret by name', () async {
    await platform.writeSecret('device_tokens', Uint8List.fromList([7]));
    await platform.deleteSecret('device_tokens');

    expect([for (final c in calls) c.method], ['writeSecret', 'deleteSecret']);
    expect(calls.first.arguments, {
      'name': 'device_tokens',
      'bytes': Uint8List.fromList([7]),
    });
  });

  test('secret names are checked before they reach Kotlin', () {
    expect(
      () => platform.writeSecret('../escape', Uint8List(0)),
      throwsArgumentError,
    );
    expect(calls, isEmpty);
  });

  test('speak reports whether the line was spoken', () async {
    answer = (_) => true;

    expect(await platform.speak('হোম'), isTrue);
    expect(calls.single.arguments, {'text': 'হোম', 'language': 'bn-BD'});
  });

  test('a platform error while speaking counts as not spoken', () async {
    answer = (_) => throw PlatformException(code: 'fd_platform');
    expect(await platform.speak('হোম'), isFalse);
  });

  test('dials a number, and knows the files dir and free space', () async {
    answer = (call) => switch (call.method) {
      'filesDir' => '/data/user/0/app/files',
      'freeBytes' => 123456789,
      _ => null,
    };

    await platform.dial('16123');
    expect(await platform.filesDir(), '/data/user/0/app/files');
    expect(await platform.freeBytes(), 123456789);
    expect(calls.first.arguments, {'number': '16123'});
  });
}
```

Run: `cd mobile/packages/fd_platform && fvm flutter test`
Expected: compile error (`FdPlatform` undefined).

- [ ] **Step 3: The Dart API** — `mobile/packages/fd_platform/lib/fd_platform.dart`

```dart
import 'dart:typed_data';

import 'package:flutter/services.dart';

// Fasol Doctor's Android code (phase-1b decision P1b-3). farmer_app adapts these calls to
// the ports that need them (DeviceKey, CredentialStore, Voice, Dialer); nothing else
// imports this package.
class FdPlatform {
  FdPlatform({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'dev.fasoldoctor/fd_platform';
  static final _secretName = RegExp(r'^[a-z_]{1,32}$');

  final MethodChannel _channel;

  Future<String> filesDir() async =>
      (await _channel.invokeMethod<String>('filesDir'))!;

  Future<int> freeBytes() async =>
      (await _channel.invokeMethod<int>('freeBytes'))!;

  // SubjectPublicKeyInfo, DER.
  Future<Uint8List> devicePublicKey() async =>
      (await _channel.invokeMethod<Uint8List>('devicePublicKey'))!;

  // SHA256withECDSA over message, DER.
  Future<Uint8List> deviceSign(Uint8List message) async =>
      (await _channel.invokeMethod<Uint8List>('deviceSign', {
        'message': message,
      }))!;

  Future<Uint8List?> readSecret(String name) =>
      _channel.invokeMethod<Uint8List>('readSecret', {'name': _checked(name)});

  Future<void> writeSecret(String name, Uint8List bytes) => _channel
      .invokeMethod<void>('writeSecret', {'name': _checked(name), 'bytes': bytes});

  Future<void> deleteSecret(String name) =>
      _channel.invokeMethod<void>('deleteSecret', {'name': _checked(name)});

  Future<void> dial(String number) =>
      _channel.invokeMethod<void>('dial', {'number': number});

  // Completes when the utterance ends. False when the phone couldn't speak it (no
  // engine, no voice for the language, or an error).
  Future<bool> speak(String text, {String language = 'bn-BD'}) async {
    try {
      return await _channel.invokeMethod<bool>('speak', {
            'text': text,
            'language': language,
          }) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> stopSpeaking() => _channel.invokeMethod<void>('stopSpeaking');

  static String _checked(String name) {
    if (!_secretName.hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'must match [a-z_]{1,32}');
    }
    return name;
  }
}
```

Run: `cd mobile/packages/fd_platform && fvm flutter analyze && fvm flutter test`
Expected: 8 tests pass; analyzer clean.

- [ ] **Step 4: The plugin class** — `mobile/packages/fd_platform/android/src/main/kotlin/dev/fasoldoctor/fd_platform/FdPlatformPlugin.kt`

```kotlin
package dev.fasoldoctor.fd_platform

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.StatFs
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// All of Fasol Doctor's Android code behind one channel (phase-1b decision P1b-3).
// GeneratedPluginRegistrant registers it in every engine, WorkManager's included.
class FdPlatformPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private lateinit var speech: Speech

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        speech = Speech(context)
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        speech.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "filesDir" -> result.success(context.filesDir.absolutePath)
                "freeBytes" -> result.success(StatFs(context.filesDir.absolutePath).availableBytes)
                "devicePublicKey" -> result.success(DeviceKeys.publicKeyDer())
                "deviceSign" -> result.success(DeviceKeys.sign(call.argument<ByteArray>("message")!!))
                "readSecret" -> result.success(Secrets.read(context, secretName(call)))
                "writeSecret" -> {
                    Secrets.write(context, secretName(call), call.argument<ByteArray>("bytes")!!)
                    result.success(null)
                }
                "deleteSecret" -> {
                    Secrets.delete(context, secretName(call))
                    result.success(null)
                }
                "dial" -> {
                    val number = call.argument<String>("number")!!
                    require(number.matches(Regex("[0-9+]{3,15}"))) { "not a phone number" }
                    context.startActivity(
                        Intent(Intent.ACTION_DIAL, Uri.parse("tel:$number"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                    result.success(null)
                }
                "speak" -> speech.speak(
                    call.argument<String>("text")!!,
                    call.argument<String>("language")!!,
                    result,
                )
                "stopSpeaking" -> {
                    speech.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("fd_platform", e.message ?: e.javaClass.simpleName, null)
        }
    }

    private fun secretName(call: MethodCall): String {
        val name = call.argument<String>("name")!!
        require(name.matches(Regex("[a-z_]{1,32}"))) { "bad secret name" }
        return name
    }

    companion object {
        const val CHANNEL = "dev.fasoldoctor/fd_platform"
    }
}
```

- [ ] **Step 5: The Keystore key** — `…/fd_platform/DeviceKeys.kt`

```kotlin
package dev.fasoldoctor.fd_platform

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.Signature
import java.security.spec.ECGenParameterSpec

// The device's enrolment key: ECDSA P-256 in the Android Keystore, never exported
// (decision P1a-2). Made on first use.
internal object DeviceKeys {
    private const val ALIAS = "fasol_device_key"

    @Synchronized
    private fun ensure(): KeyStore {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (!store.containsAlias(ALIAS)) {
            KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore").apply {
                initialize(
                    KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN)
                        .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                        .setDigests(KeyProperties.DIGEST_SHA256)
                        .build(),
                )
                generateKeyPair()
            }
        }
        return store
    }

    // SubjectPublicKeyInfo, DER.
    fun publicKeyDer(): ByteArray = ensure().getCertificate(ALIAS).publicKey.encoded

    // SHA256withECDSA, DER.
    fun sign(message: ByteArray): ByteArray {
        val key = ensure().getKey(ALIAS, null) as PrivateKey
        return Signature.getInstance("SHA256withECDSA").run {
            initSign(key)
            update(message)
            sign()
        }
    }
}
```

- [ ] **Step 6: Sealed secrets** — `…/fd_platform/Secrets.kt`

```kotlin
package dev.fasoldoctor.fd_platform

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

// Small secrets (the device's token pair) in the files dir, sealed with AES-GCM under a
// Keystore key that never leaves the Keystore. File layout: 12-byte IV, then ciphertext.
internal object Secrets {
    private const val ALIAS = "fasol_secrets_key"
    private const val IV_BYTES = 12

    @Synchronized
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as SecretKey?)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(
                    ALIAS,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build(),
            )
            generateKey()
        }
    }

    private fun file(context: Context, name: String): File =
        File(File(context.filesDir, "secrets").apply { mkdirs() }, "$name.bin")

    fun read(context: Context, name: String): ByteArray? {
        val file = file(context, name)
        if (!file.exists()) return null
        val sealed = file.readBytes()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, sealed, 0, IV_BYTES))
        return cipher.doFinal(sealed, IV_BYTES, sealed.size - IV_BYTES)
    }

    // Written to a temp file and renamed over the old one, so a crash never leaves half a
    // token pair.
    fun write(context: Context, name: String, plain: ByteArray) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val sealed = cipher.iv + cipher.doFinal(plain)
        val target = file(context, name)
        val temp = File(target.path + ".tmp")
        temp.writeBytes(sealed)
        check(temp.renameTo(target)) { "could not replace $name" }
    }

    fun delete(context: Context, name: String) {
        file(context, name).delete()
    }
}
```

- [ ] **Step 7: The dev voice** — `…/fd_platform/Speech.kt`

```kotlin
package dev.fasoldoctor.fd_platform

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.UUID

// The dev and staging stand-in for TTS-placeholder audio (phase-1b decision P1b-7).
// A speak call completes when its utterance ends, so screens can play lines in order.
// Everything here runs on the main thread; engine callbacks are posted back to it.
internal class Speech(private val context: Context) {
    private enum class State { OFF, STARTING, READY, FAILED }

    private val main = Handler(Looper.getMainLooper())
    private val pending = HashMap<String, MethodChannel.Result>()
    private val queued = ArrayList<(Boolean) -> Unit>()
    private var engine: TextToSpeech? = null
    private var state = State.OFF

    private val listener = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String) {}

        override fun onDone(utteranceId: String) {
            finish(utteranceId, true)
        }

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String) {
            finish(utteranceId, false)
        }

        // A newer line flushed this one, or the screen stopped it: it counts as heard.
        override fun onStop(utteranceId: String, interrupted: Boolean) {
            finish(utteranceId, true)
        }
    }

    fun speak(text: String, language: String, result: MethodChannel.Result) {
        whenReady { ready -> if (ready) say(text, language, result) else result.success(false) }
    }

    fun stop() {
        engine?.stop()
        val results = pending.values.toList()
        pending.clear()
        results.forEach { it.success(true) }
    }

    fun shutdown() {
        stop()
        engine?.shutdown()
        engine = null
        state = State.OFF
    }

    private fun whenReady(action: (Boolean) -> Unit) {
        when (state) {
            State.READY -> action(true)
            State.FAILED -> action(false)
            State.STARTING -> queued.add(action)
            State.OFF -> {
                state = State.STARTING
                queued.add(action)
                engine = TextToSpeech(context) { status ->
                    main.post {
                        state = if (status == TextToSpeech.SUCCESS) State.READY else State.FAILED
                        if (state == State.READY) engine?.setOnUtteranceProgressListener(listener)
                        val actions = ArrayList(queued)
                        queued.clear()
                        actions.forEach { it(state == State.READY) }
                    }
                }
            }
        }
    }

    private fun say(text: String, language: String, result: MethodChannel.Result) {
        val tts = engine ?: return result.success(false)
        val locale = Locale.forLanguageTag(language)
        if (tts.isLanguageAvailable(locale) < TextToSpeech.LANG_AVAILABLE) {
            return result.success(false)
        }
        tts.language = locale
        val id = UUID.randomUUID().toString()
        pending[id] = result
        if (tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) {
            pending.remove(id)?.success(false)
        }
    }

    private fun finish(id: String, spoke: Boolean) {
        main.post { pending.remove(id)?.success(spoke) }
    }
}
```

- [ ] **Step 8: Compile the Kotlin inside the app**

In `mobile/apps/farmer_app/pubspec.yaml`, under `dependencies:`, add:

```yaml
  fd_platform:
    path: ../../packages/fd_platform
```

Run: `cd mobile && fvm flutter pub get && cd apps/farmer_app && fvm flutter build apk --debug`
Expected: `✓ Built build/app/outputs/flutter-apk/app-debug.apk`. The plugin's Kotlin compiles. Its behaviour on a phone is checked in Task 6 (dial, voice) and Task 11 (key, secrets).

Run: `cd mobile && fvm dart run tool/check_layers.dart`
Expected: `check_layers: OK`: only `farmer_app` depends on `fd_platform`.

- [ ] **Step 9: Commit**

```bash
git add mobile/pubspec.yaml mobile/packages/fd_platform mobile/apps/farmer_app/pubspec.yaml
git commit -m "feat(app): fd_platform plugin — Keystore key, sealed secrets, dialer and dev voice"
```

### Task 6: the app shell — composition root, flavors, Home, Help, and the bottom bar

The first build that runs on a phone and speaks. `farmer_app` stops being the Flutter template: it becomes the composition root, binding each port to its adapter through Riverpod overrides. `fd_farmer_ui` gets the router, the `FasolApp` widget and the first screens:
- the bottom bar (PRD §21): Home · Khata · **Diagnose** (centre, oversized, opens the camera) · Help · Me;
- Home's empty state: Diagnose Now, one tip, and the spoken all-clear (flows §4);
- Help: the call centre, dialled offline (P1b-10);
- Khata and Me: labelled, spoken "coming soon" screens until their phases.

Android gets its three flavors (P1b-19), a dev-only cleartext config (P1b-16), `minSdk 24` and the `INTERNET` permission, which release builds need for sync.

**Files:**
- Create:
  - `mobile/packages/fd_farmer_ui/lib/src/app/{ui_keys,providers,copy_scope,router,fasol_app,ask_a_person}.dart`
  - `mobile/packages/fd_farmer_ui/lib/src/platform/dialer.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/shell/presentation/app_shell.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/home/presentation/home_screen.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/help/presentation/help_screen.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/coming_soon/presentation/coming_soon_screen.dart`
  - `mobile/apps/farmer_app/lib/bootstrap/{config,bootstrap,asset_pack_source,pack_voice,platform_dialer}.dart`
  - `mobile/apps/farmer_app/android/app/src/dev/AndroidManifest.xml`, `…/src/dev/res/xml/network_security_config.xml`
- Modify:
  - `mobile/packages/fd_farmer_ui/{pubspec.yaml, lib/fd_farmer_ui.dart}`
  - `mobile/apps/farmer_app/{pubspec.yaml, lib/main.dart}`
  - `mobile/apps/farmer_app/android/app/build.gradle.kts`, `…/src/main/AndroidManifest.xml`
  - `.github/workflows/ci.yml` (the mobile job builds the pack before `flutter test`)
- Delete: `mobile/apps/farmer_app/test/widget_test.dart` (the template counter test)
- Test:
  - `mobile/packages/fd_farmer_ui/test/support/harness.dart`
  - `mobile/packages/fd_farmer_ui/test/features/{home,shell}_test.dart`
  - `mobile/apps/farmer_app/test/pack_has_every_ui_key_test.dart`

**Interfaces:**
- Consumes: `Catalogue`, `PackCopy`, `CopyLine` (Task 3); `PackShelf`, `PackCatalogue`, `PackSource` (Task 3); every `fd_ui_kit` widget (Task 4); `FdPlatform` (Task 5).
- Produces (exported from `package:fd_farmer_ui/fd_farmer_ui.dart`):
  - `abstract final class UiKeys`: one `static const` per `ui.*` key the screens use, and `static const List<String> all`
  - `abstract final class Routes { home = '/home', khata = '/khata', help = '/help', me = '/me', capture = '/capture' }`
  - `abstract interface class Dialer { Future<void> dial(String number); }`
  - Providers, each bound by `farmer_app`: `catalogueProvider` (`Catalogue`), `activeCopyProvider` (`PackCopy`), `voiceProvider` (`Voice`), `dialerProvider` (`Dialer`); `routerProvider` (`GoRouter`)
  - `class FasolApp extends ConsumerWidget`; `class CopyScope({required PackCopy copy, required Voice voice, required Widget child})`; `Future<void> askAPerson(WidgetRef ref)`
  - Widget keys: `tab-home`, `tab-khata`, `tab-diagnose`, `tab-help`, `tab-me`, `diagnose-now`, `call-centre`
- Produces (`farmer_app`):
  - `AppConfig` (`flavor`, `appVersion`, `apiUrl`, `tusUrl`, `organizationId`, `enrolmentCode`, `sentryDsn`, `speaksPlaceholders`, `showsTestModel`), all from `--dart-define` and the flavor
  - `Future<Widget> bootstrap()`, which returns the `ProviderScope` with every override
  - `AssetPackSource`, `PackVoice`, `PlatformDialer`

- [ ] **Step 1: Dependencies**

Replace the `dependencies:` block of `mobile/packages/fd_farmer_ui/pubspec.yaml` with:

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_riverpod: 3.3.2
  go_router: 17.5.0
  fd_application:
    path: ../fd_application
  fd_domain:
    path: ../fd_domain
  fd_ui_kit:
    path: ../fd_ui_kit
```

Replace `mobile/apps/farmer_app/pubspec.yaml`:

```yaml
name: farmer_app
description: Fasol Doctor farmer app — the composition root (amendment-01 rev 2 §3.1). Screens live in fd_farmer_ui.
publish_to: 'none'
version: 0.1.0+1

resolution: workspace

environment:
  sdk: ^3.11.0

dependencies:
  flutter:
    sdk: flutter
  flutter_riverpod: 3.3.2
  just_audio: 0.10.6
  fd_application:
    path: ../../packages/fd_application
  fd_content:
    path: ../../packages/fd_content
  fd_domain:
    path: ../../packages/fd_domain
  fd_farmer_ui:
    path: ../../packages/fd_farmer_ui
  fd_platform:
    path: ../../packages/fd_platform
  fd_ui_kit:
    path: ../../packages/fd_ui_kit

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0

flutter:
  uses-material-design: true
  assets:
    # Built by `make pack` (gitignored). Add assets/packs/baseline/audio/ when recorded
    # clips land (A4).
    - assets/packs/baseline/
```

Run: `cd mobile && fvm flutter pub get && git rm apps/farmer_app/test/widget_test.dart`

- [ ] **Step 2: A test harness for screens** — `mobile/packages/fd_farmer_ui/test/support/harness.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakeVoice implements Voice {
  final said = <String>[];

  @override
  Future<bool> say(SpokenLine line) async {
    said.add(line.key);
    return true;
  }

  @override
  Future<void> stop() async {}
}

final class FakeDialer implements Dialer {
  final dialled = <String>[];

  @override
  Future<void> dial(String number) async => dialled.add(number);
}

const testPackKeys = [
  'loc.fixture_district',
  'loc.fixture_upazila',
  'loc.fixture_union_1',
  'loc.fixture_union_2',
];

// Every line's text is "bn:<key>", so tests find copy without knowing Bangla.
PackCopy testCopy({
  List<String> extraKeys = const [],
  Map<String, ProblemCopy> problems = const {},
}) => PackCopy(
  contentVersion: 'fixture-rice@0.1.0',
  language: 'bn',
  callCentre: '16123',
  districts: [
    Place(
      id: 'fixture-district',
      nameKey: 'loc.fixture_district',
      children: [
        Place(
          id: 'fixture-upazila',
          nameKey: 'loc.fixture_upazila',
          children: [
            Place(id: 'fixture-union-1', nameKey: 'loc.fixture_union_1'),
            Place(id: 'fixture-union-2', nameKey: 'loc.fixture_union_2'),
          ],
        ),
      ],
    ),
  ],
  lines: {
    for (final key in [...UiKeys.all, ...testPackKeys, ...extraKeys])
      key: CopyLine(key: key, text: 'bn:$key'),
  },
  problems: problems,
);

Future<void> pumpApp(
  WidgetTester tester, {
  FakeVoice? voice,
  FakeDialer? dialer,
  PackCopy? copy,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeCopyProvider.overrideWithValue(copy ?? testCopy()),
        voiceProvider.overrideWithValue(voice ?? FakeVoice()),
        dialerProvider.overrideWithValue(dialer ?? FakeDialer()),
      ],
      child: const FasolApp(),
    ),
  );
  await tester.pumpAndSettle();
}

String location(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(FasolApp)),
).read(routerProvider).routerDelegate.currentConfiguration.uri.path;

String bn(String key) => 'bn:$key';
```

- [ ] **Step 3: Write the failing screen tests**

`mobile/packages/fd_farmer_ui/test/features/home_test.dart`:

```dart
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  testWidgets('home speaks the all-clear, then the tip, on entry', (tester) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);

    expect(voice.said, [UiKeys.homeAllClear, UiKeys.homeTip]);
    expect(find.text(bn(UiKeys.homeDiagnoseNow)), findsOneWidget);
  });

  testWidgets('Diagnose Now opens the camera', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('diagnose-now')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.capture);
  });
}
```

`mobile/packages/fd_farmer_ui/test/features/shell_test.dart`:

```dart
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  testWidgets('the bar has Home, Khata, Diagnose, Help and Me', (tester) async {
    await pumpApp(tester);

    for (final tab in ['tab-home', 'tab-khata', 'tab-diagnose', 'tab-help', 'tab-me']) {
      expect(find.byKey(Key(tab)), findsOneWidget, reason: tab);
    }
  });

  testWidgets('Diagnose in the bar opens the camera, not a tab', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('tab-diagnose')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.capture);
  });

  testWidgets('Help dials the call centre from the pack', (tester) async {
    final dialer = FakeDialer();
    await pumpApp(tester, dialer: dialer);

    await tester.tap(find.byKey(const Key('tab-help')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('call-centre')));

    expect(dialer.dialled, ['16123']);
  });

  testWidgets('Khata is labelled, and says it is coming soon', (tester) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);

    await tester.tap(find.byKey(const Key('tab-khata')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.khata);
    expect(voice.said, containsAllInOrder([UiKeys.navKhata, UiKeys.comingSoon]));
  });
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test`
Expected: compile errors (`FasolApp`, `UiKeys` … undefined).

- [ ] **Step 4: The keys, the ports for device services, the providers**

`mobile/packages/fd_farmer_ui/lib/src/app/ui_keys.dart`:

```dart
// Every ui.* key the screens speak. farmer_app's pack test proves the pack has each one;
// the raw-string check (Task 4) keeps screens from using anything else.
abstract final class UiKeys {
  static const navHome = 'ui.nav.home';
  static const navKhata = 'ui.nav.khata';
  static const navDiagnose = 'ui.nav.diagnose';
  static const navHelp = 'ui.nav.help';
  static const navMe = 'ui.nav.me';
  static const repeat = 'ui.common.repeat';
  static const soundUnavailable = 'ui.common.sound_unavailable';
  static const comingSoon = 'ui.common.coming_soon';
  static const allow = 'ui.common.allow';
  static const notNow = 'ui.common.not_now';
  static const goHome = 'ui.common.go_home';
  static const testModel = 'ui.common.test_model';
  static const syncWaiting = 'ui.sync.waiting';
  static const homeDiagnoseNow = 'ui.home.diagnose_now';
  static const homeAllClear = 'ui.home.all_clear';
  static const homeTip = 'ui.home.tip';
  static const firstRunRole = 'ui.first_run.role';
  static const firstRunRoleFarmer = 'ui.first_run.role.farmer';
  static const firstRunRoleHelper = 'ui.first_run.role.helper';
  static const firstRunDistrict = 'ui.first_run.district';
  static const firstRunUpazila = 'ui.first_run.upazila';
  static const firstRunUnion = 'ui.first_run.union';
  static const firstRunCamera = 'ui.first_run.camera';
  static const captureShowLeaf = 'ui.capture.show_leaf';
  static const captureHoldSteady = 'ui.capture.hold_steady';
  static const captureMoreLight = 'ui.capture.more_light';
  static const captureLessGlare = 'ui.capture.less_glare';
  static const captureReady = 'ui.capture.ready';
  static const captureShutter = 'ui.capture.shutter';
  static const captureCant = 'ui.capture.cant';
  static const captureCameraDenied = 'ui.capture.camera_denied';
  static const captureStorageLow = 'ui.capture.storage_low';
  static const captureClearSent = 'ui.capture.clear_sent';
  static const captureContinueAnyway = 'ui.capture.continue_anyway';
  static const qualityBlurry = 'ui.quality.blurry';
  static const qualityTooDark = 'ui.quality.too_dark';
  static const qualityGlare = 'ui.quality.glare';
  static const qualityRetake = 'ui.quality.retake';
  static const qualityUseAnyway = 'ui.quality.use_anyway';
  static const diagnoseLooking = 'ui.diagnose.looking';
  static const diagnoseFailed = 'ui.diagnose.failed';
  static const resultLikely = 'ui.result.likely';
  static const resultAlsoMaybe = 'ui.result.also_maybe';
  static const resultLessCertain = 'ui.result.less_certain';
  static const resultTypicalSigns = 'ui.result.typical_signs';
  static const resultRuledOut = 'ui.result.ruled_out';
  static const resultPlan = 'ui.result.plan';
  static const resultStepDone = 'ui.result.step_done';
  static const resultDoNot = 'ui.result.do_not';
  static const resultSafety = 'ui.result.safety';
  static const resultCostFree = 'ui.result.cost_free';
  static const resultCostPurchase = 'ui.result.cost_purchase';
  static const resultAskWorkerFirst = 'ui.result.ask_worker_first';
  static const resultAskPerson = 'ui.result.ask_person';
  static const resultSaved = 'ui.result.saved';
  static const resultHealthy = 'ui.result.healthy';
  static const resultNotSure = 'ui.result.not_sure';
  static const resultNotRice = 'ui.result.not_rice';
  static const resultTryAgain = 'ui.result.try_again';
  static const bandVerySure = 'ui.band.very_sure';
  static const bandFairlySure = 'ui.band.fairly_sure';
  static const bandUnsure = 'ui.band.unsure';
  static const bandDontKnow = 'ui.band.dont_know';
  static const helpIntro = 'ui.help.intro';
  static const helpCallCentre = 'ui.help.call_centre';
  static const meConnect = 'ui.me.connect';
  static const meConnected = 'ui.me.connected';
  static const meCode = 'ui.me.code';
  static const meConnecting = 'ui.me.connecting';
  static const meConnectFailed = 'ui.me.connect_failed';

  static const all = [
    navHome, navKhata, navDiagnose, navHelp, navMe, repeat, soundUnavailable,
    comingSoon, allow, notNow, goHome, testModel, syncWaiting, homeDiagnoseNow,
    homeAllClear, homeTip, firstRunRole, firstRunRoleFarmer, firstRunRoleHelper,
    firstRunDistrict, firstRunUpazila, firstRunUnion, firstRunCamera,
    captureShowLeaf, captureHoldSteady, captureMoreLight, captureLessGlare,
    captureReady, captureShutter, captureCant, captureCameraDenied,
    captureStorageLow, captureClearSent, captureContinueAnyway, qualityBlurry,
    qualityTooDark, qualityGlare, qualityRetake, qualityUseAnyway,
    diagnoseLooking, diagnoseFailed, resultLikely, resultAlsoMaybe,
    resultLessCertain, resultTypicalSigns, resultRuledOut, resultPlan,
    resultStepDone, resultDoNot, resultSafety, resultCostFree,
    resultCostPurchase, resultAskWorkerFirst, resultAskPerson, resultSaved,
    resultHealthy, resultNotSure, resultNotRice, resultTryAgain, bandVerySure,
    bandFairlySure, bandUnsure, bandDontKnow, helpIntro, helpCallCentre,
    meConnect, meConnected, meCode, meConnecting, meConnectFailed,
  ];
}
```

`mobile/packages/fd_farmer_ui/lib/src/platform/dialer.dart`:

```dart
// "Ask a person" in Phase 1: the call centre, dialled without a network
// (phase-1b decision P1b-10). farmer_app provides it.
abstract interface class Dialer {
  Future<void> dial(String number);
}
```

`mobile/packages/fd_farmer_ui/lib/src/app/providers.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/dialer.dart';

// Every port and device service a screen needs. farmer_app's bootstrap binds them
// (amendment-01 rev 2 §3.1); tests override them with fakes.
Never _unbound(String what) =>
    throw UnimplementedError('$what is bound in farmer_app/lib/bootstrap');

final catalogueProvider = Provider<Catalogue>((ref) => _unbound('Catalogue'));

// The active pack's copy, loaded before the first frame.
final activeCopyProvider = Provider<PackCopy>((ref) => _unbound('PackCopy'));

final voiceProvider = Provider<Voice>((ref) => _unbound('Voice'));

final dialerProvider = Provider<Dialer>((ref) => _unbound('Dialer'));
```

`mobile/packages/fd_farmer_ui/lib/src/app/copy_scope.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';

// Feeds a pack's copy to the UI kit. The app wraps everything in the active pack's copy;
// a case's screens wrap themselves in the copy of the pack the case opened with.
class CopyScope extends StatelessWidget {
  const CopyScope({
    super.key,
    required this.copy,
    required this.voice,
    required this.child,
  });

  final PackCopy copy;
  final Voice voice;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpokenScope(
    lookup: (key) => switch (copy.line(key)) {
      null => null,
      final line => SpokenLine(
        key: key,
        text: line.text,
        audio: line.audioUri,
        placeholder: line.placeholderAudio,
      ),
    },
    voice: voice,
    child: child,
  );
}
```

`mobile/packages/fd_farmer_ui/lib/src/app/ask_a_person.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

// "Ask a person" is present at every confidence level (plan global constraints). In
// Phase 1 it dials the call centre (P1b-10); Phase 2 opens the escalation ladder.
Future<void> askAPerson(WidgetRef ref) async {
  final number = ref.read(activeCopyProvider).callCentre;
  if (number != null) await ref.read(dialerProvider).dial(number);
}
```

- [ ] **Step 5: The screens**

`mobile/packages/fd_farmer_ui/lib/features/home/presentation/home_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// Home answers "is there anything I need to do now, and if not, how do I start?"
// (flows §4). Phase 1 is its empty state; Phase 3 adds the ranked cards.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: const [UiKeys.homeAllClear, UiKeys.homeTip],
    body: ListView(
      children: [
        BigButton(
          key: const Key('diagnose-now'),
          textKey: UiKeys.homeDiagnoseNow,
          icon: Icons.photo_camera,
          onPressed: () => context.push(Routes.capture),
        ),
        const SizedBox(height: 24),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: SpokenText(UiKeys.homeAllClear, speakOnTap: true),
          ),
        ),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline),
                SizedBox(width: 12),
                Expanded(child: SpokenText(UiKeys.homeTip, speakOnTap: true)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
```

`mobile/packages/fd_farmer_ui/lib/features/help/presentation/help_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';

class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasNumber = ref.watch(activeCopyProvider).callCentre != null;
    return SpokenScreen(
      lines: const [UiKeys.helpIntro],
      body: ListView(
        children: [
          const SpokenText(UiKeys.helpIntro, speakOnTap: true),
          const SizedBox(height: 24),
          if (hasNumber)
            BigButton(
              key: const Key('call-centre'),
              textKey: UiKeys.helpCallCentre,
              icon: Icons.call,
              onPressed: () => askAPerson(ref),
            ),
        ],
      ),
    );
  }
}
```

`mobile/packages/fd_farmer_ui/lib/features/coming_soon/presentation/coming_soon_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

import '../../../src/app/ui_keys.dart';

// Labelled and spoken, never placeholder data (flows §15).
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.titleKey});

  final String titleKey;

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: [titleKey, UiKeys.comingSoon],
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SpokenText(titleKey, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          const SpokenText(UiKeys.comingSoon, speakOnTap: true),
        ],
      ),
    ),
  );
}
```

`mobile/packages/fd_farmer_ui/lib/features/shell/presentation/app_shell.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// Home · Khata · Diagnose · Help · Me (PRD §21). Diagnose is oversized, in the centre,
// and opens the camera directly (flows §5.1); it is not a tab.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: SafeArea(
      child: Row(
        children: [
          _Tab('tab-home', Icons.home_outlined, UiKeys.navHome, shell, 0),
          _Tab('tab-khata', Icons.menu_book_outlined, UiKeys.navKhata, shell, 1),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: FilledButton(
                key: const Key('tab-diagnose'),
                style: const ButtonStyle(
                  minimumSize: WidgetStatePropertyAll(Size.fromHeight(72)),
                ),
                onPressed: () => context.push(Routes.capture),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.photo_camera, size: 32),
                    SpokenText(UiKeys.navDiagnose),
                  ],
                ),
              ),
            ),
          ),
          _Tab('tab-help', Icons.support_agent, UiKeys.navHelp, shell, 2),
          _Tab('tab-me', Icons.person_outline, UiKeys.navMe, shell, 3),
        ],
      ),
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab(this.id, this.icon, this.textKey, this.shell, this.branch);

  final String id;
  final IconData icon;
  final String textKey;
  final StatefulNavigationShell shell;
  final int branch;

  @override
  Widget build(BuildContext context) {
    final selected = shell.currentIndex == branch;
    final color = selected ? Theme.of(context).colorScheme.primary : null;
    return Expanded(
      child: InkWell(
        key: Key(id),
        onTap: () => shell.goBranch(branch),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color),
              SpokenText(textKey, style: TextStyle(color: color, fontSize: 14)),
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 6: The router and the app widget**

`mobile/packages/fd_farmer_ui/lib/src/app/router.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/coming_soon/presentation/coming_soon_screen.dart';
import '../../features/help/presentation/help_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import 'ui_keys.dart';

abstract final class Routes {
  static const home = '/home';
  static const khata = '/khata';
  static const help = '/help';
  static const me = '/me';
  static const capture = '/capture';
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: Routes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.khata,
                builder: (_, _) => const ComingSoonScreen(titleKey: UiKeys.navKhata),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.help, builder: (_, _) => const HelpScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.me,
                builder: (_, _) => const ComingSoonScreen(titleKey: UiKeys.navMe),
              ),
            ],
          ),
        ],
      ),
      // Task 8 replaces this with guided capture.
      GoRoute(
        path: Routes.capture,
        builder: (_, _) => const ComingSoonScreen(titleKey: UiKeys.navDiagnose),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
```

`mobile/packages/fd_farmer_ui/lib/src/app/fasol_app.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'copy_scope.dart';
import 'providers.dart';
import 'router.dart';

class FasolApp extends ConsumerWidget {
  const FasolApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = ref.watch(activeCopyProvider);
    final voice = ref.watch(voiceProvider);
    return MaterialApp.router(
      theme: fasolTheme(),
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) =>
          CopyScope(copy: copy, voice: voice, child: child!),
    );
  }
}
```

Replace `mobile/packages/fd_farmer_ui/lib/fd_farmer_ui.dart`:

```dart
library;

export 'src/app/ask_a_person.dart';
export 'src/app/copy_scope.dart';
export 'src/app/fasol_app.dart';
export 'src/app/providers.dart';
export 'src/app/router.dart';
export 'src/app/ui_keys.dart';
export 'src/platform/dialer.dart';
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test && cd ../.. && fvm dart run tool/check_raw_strings.dart`
Expected: 6 tests pass; analyzer clean; `check_raw_strings: OK`.

- [ ] **Step 7: The pack must have every key the screens speak** — `mobile/apps/farmer_app/test/pack_has_every_ui_key_test.dart`

```dart
import 'dart:io';

import 'package:fd_content/fd_content.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the fixture pack has text for every key the screens speak', () async {
    final shelf = await PackShelf.open([
      DirectoryPackSource(
        Directory('../../packages/fd_content/test/fixtures/baseline'),
      ),
    ], appVersion: '0.1.0');
    final copy = (await PackCatalogue(
      shelf,
    ).forVersion(shelf.active.contentVersion))!;

    expect([
      for (final key in UiKeys.all)
        if (copy.line(key) == null) key,
    ], isEmpty);
  });
}
```

Run: `cd mobile/apps/farmer_app && fvm flutter test`
Expected: 1 test passes.

- [ ] **Step 8: The composition root**

`mobile/apps/farmer_app/lib/bootstrap/config.dart`:

```dart
import 'package:flutter/services.dart';

// Build-time settings (phase-1b decisions P1b-16, P1b-19, P1b-20). Everything comes from
// the flavor and --dart-define; the defaults suit the dev flavor on an emulator.
abstract final class AppConfig {
  static final flavor = appFlavor ?? 'dev';
  static const appVersion = String.fromEnvironment(
    'FASOL_APP_VERSION',
    defaultValue: '0.1.0',
  );
  static const apiUrl = String.fromEnvironment(
    'FASOL_API_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
  static const tusUrl = String.fromEnvironment(
    'FASOL_TUS_URL',
    defaultValue: 'http://10.0.2.2:1080/v1/media/',
  );
  static const organizationId = String.fromEnvironment(
    'FASOL_ORG_ID',
    defaultValue: '01920000-0000-7000-8000-0000000000a1',
  );
  static const enrolmentCode = String.fromEnvironment('FASOL_ENROLMENT_CODE');
  static const sentryDsn = String.fromEnvironment('FASOL_SENTRY_DSN');

  // P1b-7: dev and staging may speak TTS placeholders; prod never does.
  static bool get speaksPlaceholders => flavor != 'prod';

  // P1b-13: every dev and staging result carries the "test model" marker.
  static bool get showsTestModel => flavor != 'prod';
}
```

`mobile/apps/farmer_app/lib/bootstrap/asset_pack_source.dart`:

```dart
import 'package:fd_content/fd_content.dart';
import 'package:flutter/services.dart';

// The baseline pack, read in place from the app's assets (plan §4.4).
final class AssetPackSource implements PackSource {
  AssetPackSource(this.bundle, this.root);

  final AssetBundle bundle;
  final String root;

  @override
  Future<String> readString(String path) => bundle.loadString('$root/$path');

  @override
  Uri audioUri(String path) => Uri(scheme: 'asset', path: '$root/$path');
}
```

`mobile/apps/farmer_app/lib/bootstrap/pack_voice.dart`:

```dart
import 'package:fd_platform/fd_platform.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:just_audio/just_audio.dart';

// Plays a line's recorded clip. With no clip, dev and staging let the phone's TTS voice
// speak the text (phase-1b decision P1b-7); prod reports "couldn't sound" instead.
final class PackVoice implements Voice {
  PackVoice({required this.platform, required this.speaksPlaceholders});

  final FdPlatform platform;
  final bool speaksPlaceholders;
  final _player = AudioPlayer();

  @override
  Future<bool> say(SpokenLine line) async {
    final clip = line.audio;
    if (clip != null) {
      try {
        if (clip.scheme == 'asset') {
          await _player.setAsset(clip.path);
        } else {
          await _player.setFilePath(clip.toFilePath());
        }
        await _player.play();
        return true;
      } on Exception {
        return false;
      }
    }
    if (line.placeholder && speaksPlaceholders) return platform.speak(line.text);
    return false;
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await platform.stopSpeaking();
  }
}
```

`mobile/apps/farmer_app/lib/bootstrap/platform_dialer.dart`:

```dart
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_platform/fd_platform.dart';

final class PlatformDialer implements Dialer {
  PlatformDialer(this._platform);

  final FdPlatform _platform;

  @override
  Future<void> dial(String number) => _platform.dial(number);
}
```

`mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`:

```dart
import 'package:fd_content/fd_content.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'asset_pack_source.dart';
import 'config.dart';
import 'pack_voice.dart';
import 'platform_dialer.dart';

// The composition root: the only place that knows which adapter backs which port
// (amendment-01 rev 2 §3.1). Later tasks add their bindings here.
Future<Widget> bootstrap() async {
  final platform = FdPlatform();
  final shelf = await PackShelf.open([
    AssetPackSource(rootBundle, 'assets/packs/baseline'),
  ], appVersion: AppConfig.appVersion);
  final catalogue = PackCatalogue(shelf);
  final copy = (await catalogue.forVersion(catalogue.activeVersion))!;

  return ProviderScope(
    overrides: [
      catalogueProvider.overrideWithValue(catalogue),
      activeCopyProvider.overrideWithValue(copy),
      voiceProvider.overrideWithValue(
        PackVoice(
          platform: platform,
          speaksPlaceholders: AppConfig.speaksPlaceholders,
        ),
      ),
      dialerProvider.overrideWithValue(PlatformDialer(platform)),
    ],
    child: const FasolApp(),
  );
}
```

Replace `mobile/apps/farmer_app/lib/main.dart`:

```dart
import 'package:flutter/widgets.dart';

import 'bootstrap/bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await bootstrap());
}
```

- [ ] **Step 9: Flavors, `minSdk`, `INTERNET` and the dev network config**

In `mobile/apps/farmer_app/android/app/build.gradle.kts`, replace the `defaultConfig` and `buildTypes` blocks with:

```kotlin
    defaultConfig {
        // Provisional until A11 fixes the final id (phase-1b decision P1b-19).
        applicationId = "dev.fasoldoctor.farmer_app"
        // Provisional, from plan §8.4; the device survey (A6) finalises it.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Fasol Dev")
        }
        create("staging") {
            dimension = "env"
            applicationIdSuffix = ".staging"
            resValue("string", "app_name", "Fasol Staging")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Fasol Doctor")
        }
    }

    buildTypes {
        release {
            // Task 12 replaces this with the upload key from the release environment.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
```

In `mobile/apps/farmer_app/android/app/src/main/AndroidManifest.xml`:
- add `<uses-permission android:name="android.permission.INTERNET" />` as the first child of `<manifest>`;
- change `android:label="farmer_app"` to `android:label="@string/app_name"`.

Create `mobile/apps/farmer_app/android/app/src/dev/AndroidManifest.xml`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- A phone reaches a laptop backend over Wi-Fi (phase-1b decision P1b-16). dev only. -->
    <application android:networkSecurityConfig="@xml/network_security_config" />
</manifest>
```

Create `mobile/apps/farmer_app/android/app/src/dev/res/xml/network_security_config.xml`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <base-config cleartextTrafficPermitted="true" />
</network-security-config>
```

Run: `make pack && cd mobile/apps/farmer_app && fvm flutter build apk --debug --flavor dev`
Expected: `✓ Built build/app/outputs/flutter-apk/app-dev-debug.apk`.

- [ ] **Step 10: CI builds the pack before the app's tests** — in `.github/workflows/ci.yml`

`farmer_app` declares `assets/packs/baseline/`, which is built rather than committed. In the `mobile` job, add after the `subosito/flutter-action` step:

```yaml
      - uses: astral-sh/setup-uv@bec219d24cd3e171d82865faccec33120bb574f4 # v10.1.0
      - name: build the baseline pack into the app's assets
        working-directory: content
        run: uv sync --locked && uv run fasol-content build packs/fixture-rice --flavor dev --dest ../mobile/apps/farmer_app/assets/packs/baseline
```

- [ ] **Step 11: Phone checkpoint — the shell speaks** (Galaxy S23 until A6's phones)

One-time phone setup:
1. Settings → General management → Text-to-speech: preferred engine **Speech Services by Google**. In its settings, install the **Bengali (Bangladesh)** voice. Samsung's own engine has no Bangla voice.
2. Turn on Developer options and USB debugging, and connect the phone.

```bash
make pack
cd mobile/apps/farmer_app && fvm flutter run --flavor dev
```

Check, and note each result in the PR description:
- [ ] The app is named "Fasol Dev" and opens on Home.
- [ ] Home says the all-clear, then the tip, in Bangla; the repeat button says them again.
- [ ] Diagnose (centre) opens the placeholder camera screen, which says "coming soon".
- [ ] Help → call-centre button opens the phone's dialer with 16123, in aeroplane mode too.
- [ ] Khata and Me each say their name, then "coming soon".
- [ ] With the TTS voice uninstalled, a screen shows the "sound not available" marker instead of failing silently.

- [ ] **Step 12: Commit**

```bash
git add mobile/packages/fd_farmer_ui mobile/apps/farmer_app .github/workflows/ci.yml
git commit -m "feat(app): composition root, flavors, and the spoken shell — Home, Help and the bottom bar"
```

### Task 7: profiles, fields, and a three-tap first run

Flows §2: "The goal here is a completed diagnosis, not a completed profile." First run asks one question per screen and **answers for the farmer any question with one possible answer**. With the fixture pack (one district, one upazila, two unions, one crop, one language), that's three taps to the camera:
1. "I am a farmer" or "I am helping a farmer";
2. the union;
3. allow the camera.

The flows' exit criterion is under 7 taps and 90 seconds.

A helper never becomes a farmer record: the profile is the farmer being helped, marked `entered_by = helper` (flows §2, branch). Profiles and fields are device-local tables (P1b-9). This task adds the profile store; the silent field record is written at the first diagnosis (Task 9). Client ids are UUIDv7 everywhere, so `IdGenerator` grows three methods and `fd_data` gets its production `UuidV7Ids` and `SystemClock` (amendment-01 §3.3: "`Clock`, `IdGenerator`: `fd_data` defaults").

Screens stay on the active pack's copy. The MVP has one crop (plan §2.4), so the crop question is always answered for the farmer. A pack-declared crop list comes with the second crop.

**Files:**
- Create:
  - `mobile/packages/fd_domain/lib/src/profiles/profile.dart`
  - `mobile/packages/fd_application/lib/src/profiles/ports/profile_store.dart`, `…/profiles/use_cases/complete_first_run.dart`
  - `mobile/packages/fd_port_contracts/lib/src/profile_store_contract.dart`
  - `mobile/packages/fd_data/lib/src/db/drift_profile_store.dart`, `mobile/packages/fd_data/lib/src/ids/uuid_ids.dart`, `mobile/packages/fd_data/lib/src/clock/system_clock.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/first_run/presentation/{first_run_notifier,first_run_screen}.dart`
- Modify:
  - `mobile/packages/fd_domain/lib/fd_domain.dart`
  - `mobile/packages/fd_application/lib/{fd_application.dart, src/shared/ports/id_generator.dart, src/testing/in_memory.dart}`
  - `mobile/packages/fd_port_contracts/lib/fd_port_contracts.dart`
  - `mobile/packages/fd_data/{pubspec.yaml, lib/fd_data.dart, lib/src/db/fasol_database.dart}`
  - `mobile/packages/fd_data/test/{p0_exit_test,p1a_exit_test}.dart` (their local UUID generators give way to `UuidV7Ids`)
  - `mobile/packages/fd_farmer_ui/lib/src/app/{providers,router}.dart`, `mobile/packages/fd_farmer_ui/test/support/harness.dart`
  - `mobile/apps/farmer_app/{pubspec.yaml, lib/bootstrap/bootstrap.dart}`
- Test:
  - `mobile/packages/fd_application/test/profiles/complete_first_run_test.dart`
  - `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`
  - `mobile/packages/fd_data/test/db/drift_profile_store_test.dart`, `mobile/packages/fd_data/test/ids/uuid_ids_test.dart`
  - `mobile/packages/fd_farmer_ui/test/features/first_run_test.dart`

**Interfaces:**
- Consumes: `PackCopy.districts`, `Place` (Task 3); `activeCopyProvider`, `routerProvider`, `Routes`, `UiKeys` (Task 6); `FasolDatabase` (Phase 1a).
- Produces:
  - `fd_domain`: `enum ProfileRole { farmer, helper }` (`wire`, `fromWire`); `FarmerProfile({required ProfileId id, required ProfileRole enteredBy, required String language, required String unionId, required String cropId})`; `FieldRecord({required FieldId id, required ProfileId profileId, required String cropId, required String unionId})`
  - `fd_application`: `abstract interface class ProfileStore { Future<FarmerProfile?> activeProfile(); Future<void> saveActive(FarmerProfile profile); Future<FieldRecord?> firstField(ProfileId profileId); Future<void> saveField(FieldRecord field); }`; `CompleteFirstRun({required ProfileStore profiles, required IdGenerator ids})` with `call({required ProfileRole role, required String language, required String unionId, required String cropId}) -> Future<FarmerProfile>`; `IdGenerator` gains `CaseId newCaseId()`, `ProfileId newProfileId()`, `FieldId newFieldId()`; testing: `InMemoryProfileStore`
  - `fd_port_contracts`: `void profileStoreContract(String name, Future<ProfileStore> Function() create, {Future<void> Function()? dispose})`
  - `fd_data`: `DriftProfileStore(FasolDatabase db, {DateTime Function()? now}) implements ProfileStore`; schema v1 tables `profiles` and `fields`; `UuidV7Ids implements IdGenerator`; `SystemClock implements Clock`
  - `fd_farmer_ui`: `profileStoreProvider`, `idGeneratorProvider`, `initialProfileProvider` (`FarmerProfile?`), `activeProfileProvider` (`NotifierProvider<ActiveProfile, FarmerProfile?>`), `completeFirstRunProvider`; `Routes.firstRun = '/first-run'`; `const pilotCrop = 'rice'`

- [ ] **Step 1: Profiles in the domain** — `mobile/packages/fd_domain/lib/src/profiles/profile.dart`

```dart
import '../ids.dart';

// Who answered first run (flows §2, step 0.2). A helper never becomes a farmer record:
// the profile is the farmer being helped.
enum ProfileRole {
  farmer('farmer'),
  helper('helper');

  const ProfileRole(this.wire);

  final String wire;

  static ProfileRole fromWire(String wire) => values.firstWhere(
    (role) => role.wire == wire,
    orElse: () => throw FormatException('unknown profile role: $wire'),
  );
}

// A farmer on this device. Union-level location only (PRD §20); no name until Phase 3.
final class FarmerProfile {
  const FarmerProfile({
    required this.id,
    required this.enteredBy,
    required this.language,
    required this.unionId,
    required this.cropId,
  });

  final ProfileId id;
  final ProfileRole enteredBy;
  final String language;
  final String unionId;
  final String cropId;

  @override
  bool operator ==(Object other) =>
      other is FarmerProfile &&
      other.id == id &&
      other.enteredBy == enteredBy &&
      other.language == language &&
      other.unionId == unionId &&
      other.cropId == cropId;

  @override
  int get hashCode => Object.hash(id, enteredBy, language, unionId, cropId);
}

// A field, made silently at the first diagnosis (flows §12). Its name and size come
// later, one question at a time (Phase 3).
final class FieldRecord {
  const FieldRecord({
    required this.id,
    required this.profileId,
    required this.cropId,
    required this.unionId,
  });

  final FieldId id;
  final ProfileId profileId;
  final String cropId;
  final String unionId;

  @override
  bool operator ==(Object other) =>
      other is FieldRecord &&
      other.id == id &&
      other.profileId == profileId &&
      other.cropId == cropId &&
      other.unionId == unionId;

  @override
  int get hashCode => Object.hash(id, profileId, cropId, unionId);
}
```

In `mobile/packages/fd_domain/lib/fd_domain.dart`, add `export 'src/profiles/profile.dart';` after the `ids.dart` export.

- [ ] **Step 2: The port, the id methods, and the in-memory store**

`mobile/packages/fd_application/lib/src/profiles/ports/profile_store.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

abstract interface class ProfileStore {
  // The farmer this device is working for; null before first run.
  Future<FarmerProfile?> activeProfile();

  // Saves the profile and makes it the active one.
  Future<void> saveActive(FarmerProfile profile);

  // The profile's first field, or null before its first diagnosis.
  Future<FieldRecord?> firstField(ProfileId profileId);

  Future<void> saveField(FieldRecord field);
}
```

Replace `mobile/packages/fd_application/lib/src/shared/ports/id_generator.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

// Client-generated ids (PRD §17). UUIDv7 in production (plan §4.2).
abstract interface class IdGenerator {
  EventId newEventId();

  CaseId newCaseId();

  ProfileId newProfileId();

  FieldId newFieldId();
}
```

In `mobile/packages/fd_application/lib/src/testing/in_memory.dart`, add `import '../profiles/ports/profile_store.dart';`. Then replace `SequentialIds` with the version below, and append `InMemoryProfileStore`:

```dart
final class SequentialIds implements IdGenerator {
  var _next = 0;

  String _uuid() =>
      '01920000-0000-7000-8000-${(++_next).toString().padLeft(12, '0')}';

  @override
  EventId newEventId() => EventId(_uuid());

  @override
  CaseId newCaseId() => CaseId(_uuid());

  @override
  ProfileId newProfileId() => ProfileId(_uuid());

  @override
  FieldId newFieldId() => FieldId(_uuid());
}

final class InMemoryProfileStore implements ProfileStore {
  final _profiles = <ProfileId, FarmerProfile>{};
  final _fields = <FieldRecord>[];
  ProfileId? _active;

  @override
  Future<FarmerProfile?> activeProfile() async =>
      _active == null ? null : _profiles[_active];

  @override
  Future<void> saveActive(FarmerProfile profile) async {
    _profiles[profile.id] = profile;
    _active = profile.id;
  }

  @override
  Future<FieldRecord?> firstField(ProfileId profileId) async {
    for (final field in _fields) {
      if (field.profileId == profileId) return field;
    }
    return null;
  }

  @override
  Future<void> saveField(FieldRecord field) async => _fields.add(field);
}
```

- [ ] **Step 3: Write the failing tests**

`mobile/packages/fd_application/test/profiles/complete_first_run_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('first run creates the farmer profile and makes it active', () async {
    final profiles = InMemoryProfileStore();
    final firstRun = CompleteFirstRun(profiles: profiles, ids: SequentialIds());

    final profile = await firstRun(
      role: ProfileRole.helper,
      language: 'bn',
      unionId: 'fixture-union-2',
      cropId: 'rice',
    );

    expect(await profiles.activeProfile(), profile);
    expect(profile.enteredBy, ProfileRole.helper);
    expect(profile.unionId, 'fixture-union-2');
  });
}
```

`mobile/packages/fd_port_contracts/lib/src/profile_store_contract.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const _farmer = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);

FieldRecord _field(String n) => FieldRecord(
  id: FieldId('01920000-0000-7000-8000-0000000000e$n'),
  profileId: _farmer.id,
  cropId: 'rice',
  unionId: 'fixture-union-1',
);

// Every ProfileStore must pass this, the in-memory fake included.
void profileStoreContract(
  String name,
  Future<ProfileStore> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the ProfileStore contract', () {
    late ProfileStore store;

    setUp(() async => store = await create());
    if (dispose != null) tearDown(dispose);

    test('no active profile before first run', () async {
      expect(await store.activeProfile(), isNull);
    });

    test('a saved profile becomes active and reads back whole', () async {
      await store.saveActive(_farmer);
      expect(await store.activeProfile(), _farmer);
    });

    test('saving another profile makes that one active', () async {
      const helped = FarmerProfile(
        id: ProfileId('01920000-0000-7000-8000-0000000000f2'),
        enteredBy: ProfileRole.helper,
        language: 'bn',
        unionId: 'fixture-union-2',
        cropId: 'rice',
      );
      await store.saveActive(_farmer);
      await store.saveActive(helped);
      expect(await store.activeProfile(), helped);
    });

    test('a profile has no field until one is saved', () async {
      await store.saveActive(_farmer);
      expect(await store.firstField(_farmer.id), isNull);

      await store.saveField(_field('1'));
      expect(await store.firstField(_farmer.id), _field('1'));
    });

    test('the first field stays first', () async {
      await store.saveActive(_farmer);
      await store.saveField(_field('1'));
      await store.saveField(_field('2'));
      expect(await store.firstField(_farmer.id), _field('1'));
    });
  });
}
```

In `mobile/packages/fd_port_contracts/lib/fd_port_contracts.dart`, add `export 'src/profile_store_contract.dart';`. In `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`, add inside `main()`:

```dart
  profileStoreContract('InMemoryProfileStore', () async => InMemoryProfileStore());
```

`mobile/packages/fd_data/test/db/drift_profile_store_test.dart`:

```dart
import 'package:fd_data/fd_data.dart';
import 'package:fd_port_contracts/fd_port_contracts.dart';

void main() {
  late FasolDatabase db;

  profileStoreContract(
    'DriftProfileStore',
    () async {
      db = FasolDatabase.memory();
      return DriftProfileStore(db);
    },
    dispose: () => db.close(),
  );
}
```

`mobile/packages/fd_data/test/ids/uuid_ids_test.dart`:

```dart
import 'package:fd_data/fd_data.dart';
import 'package:test/test.dart';

final _v7 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  test('every id is a fresh UUIDv7', () {
    final ids = UuidV7Ids();
    final all = <String>[
      ids.newEventId(),
      ids.newCaseId(),
      ids.newProfileId(),
      ids.newFieldId(),
    ];

    expect(all.every(_v7.hasMatch), isTrue, reason: '$all');
    expect(all.toSet(), hasLength(4));
  });

  test('the system clock is in UTC', () {
    expect(const SystemClock().now().isUtc, isTrue);
  });
}
```

Run: `cd mobile && fvm dart pub get && cd packages/fd_application && fvm dart test test/profiles`
Expected: compile errors (`CompleteFirstRun` undefined).

- [ ] **Step 4: `CompleteFirstRun`** — `mobile/packages/fd_application/lib/src/profiles/use_cases/complete_first_run.dart`

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../shared/ports/id_generator.dart';
import '../ports/profile_store.dart';

// The end of first run: the profile exists and is active. No field yet; the first
// diagnosis makes one silently (flows §12).
final class CompleteFirstRun {
  const CompleteFirstRun({required this.profiles, required this.ids});

  final ProfileStore profiles;
  final IdGenerator ids;

  Future<FarmerProfile> call({
    required ProfileRole role,
    required String language,
    required String unionId,
    required String cropId,
  }) async {
    final profile = FarmerProfile(
      id: ids.newProfileId(),
      enteredBy: role,
      language: language,
      unionId: unionId,
      cropId: cropId,
    );
    await profiles.saveActive(profile);
    return profile;
  }
}
```

In `mobile/packages/fd_application/lib/fd_application.dart`, add:

```dart
export 'src/profiles/ports/profile_store.dart';
export 'src/profiles/use_cases/complete_first_run.dart';
```

Run: `cd mobile/packages/fd_application && fvm dart test && cd ../fd_port_contracts && fvm dart test`
Expected: all pass, including 5 new contract tests against the in-memory store.

- [ ] **Step 5: The drift tables and store; UUIDv7 ids and the clock**

In `mobile/packages/fd_data/lib/src/db/fasol_database.dart`, append to `_schemaV1` (schema v1 is still open, per the Phase 1a rule):

```dart
    '''
    CREATE TABLE profiles (
      profile_id TEXT PRIMARY KEY,
      entered_by TEXT NOT NULL CHECK (entered_by IN ('farmer', 'helper')),
      language   TEXT NOT NULL,
      union_id   TEXT NOT NULL,
      crop_id    TEXT NOT NULL,
      created_at INTEGER NOT NULL
    ) STRICT
    ''',
    '''
    CREATE TABLE fields (
      field_id   TEXT PRIMARY KEY,
      profile_id TEXT NOT NULL REFERENCES profiles (profile_id),
      crop_id    TEXT NOT NULL,
      union_id   TEXT NOT NULL,
      created_at INTEGER NOT NULL
    ) STRICT
    ''',
    'CREATE INDEX fields_profile_id ON fields (profile_id)',
```

`mobile/packages/fd_data/lib/src/db/drift_profile_store.dart`:

```dart
import 'package:drift/drift.dart';
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'fasol_database.dart';

// Device-local profiles and fields (decision P1b-9). The active profile's id lives in
// meta, so switching profile (Phase 3) is one row.
final class DriftProfileStore implements ProfileStore {
  DriftProfileStore(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final FasolDatabase _db;
  final DateTime Function() _now;

  @override
  Future<FarmerProfile?> activeProfile() async {
    final row = await _db
        .customSelect(
          'SELECT p.profile_id, p.entered_by, p.language, p.union_id, p.crop_id '
          "FROM meta m JOIN profiles p ON p.profile_id = m.value WHERE m.key = 'active_profile'",
        )
        .getSingleOrNull();
    if (row == null) return null;
    return FarmerProfile(
      id: ProfileId(row.read<String>('profile_id')),
      enteredBy: ProfileRole.fromWire(row.read<String>('entered_by')),
      language: row.read<String>('language'),
      unionId: row.read<String>('union_id'),
      cropId: row.read<String>('crop_id'),
    );
  }

  @override
  Future<void> saveActive(FarmerProfile profile) => _db.transaction(() async {
    await _db.customStatement(
      'INSERT INTO profiles (profile_id, entered_by, language, union_id, crop_id, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (profile_id) DO UPDATE SET '
      'entered_by = excluded.entered_by, language = excluded.language, '
      'union_id = excluded.union_id, crop_id = excluded.crop_id',
      [
        profile.id,
        profile.enteredBy.wire,
        profile.language,
        profile.unionId,
        profile.cropId,
        _now().millisecondsSinceEpoch,
      ],
    );
    await _db.customStatement(
      "INSERT INTO meta (key, value) VALUES ('active_profile', ?) "
      'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
      [profile.id],
    );
  });

  @override
  Future<FieldRecord?> firstField(ProfileId profileId) async {
    final row = await _db
        .customSelect(
          'SELECT field_id, crop_id, union_id FROM fields WHERE profile_id = ? '
          'ORDER BY created_at, rowid LIMIT 1',
          variables: [Variable.withString(profileId)],
        )
        .getSingleOrNull();
    if (row == null) return null;
    return FieldRecord(
      id: FieldId(row.read<String>('field_id')),
      profileId: profileId,
      cropId: row.read<String>('crop_id'),
      unionId: row.read<String>('union_id'),
    );
  }

  @override
  Future<void> saveField(FieldRecord field) => _db.customStatement(
    'INSERT INTO fields (field_id, profile_id, crop_id, union_id, created_at) '
    'VALUES (?, ?, ?, ?, ?)',
    [
      field.id,
      field.profileId,
      field.cropId,
      field.unionId,
      _now().millisecondsSinceEpoch,
    ],
  );
}
```

`mobile/packages/fd_data/lib/src/ids/uuid_ids.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:uuid/uuid.dart';

// UUIDv7 for every client id (plan §4.2, PRD §17).
final class UuidV7Ids implements IdGenerator {
  static const _uuid = Uuid();

  @override
  EventId newEventId() => EventId(_uuid.v7());

  @override
  CaseId newCaseId() => CaseId(_uuid.v7());

  @override
  ProfileId newProfileId() => ProfileId(_uuid.v7());

  @override
  FieldId newFieldId() => FieldId(_uuid.v7());
}
```

`mobile/packages/fd_data/lib/src/clock/system_clock.dart`:

```dart
import 'package:fd_application/fd_application.dart';

final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now().toUtc();
}
```

In `mobile/packages/fd_data/lib/fd_data.dart`, add:

```dart
export 'src/clock/system_clock.dart';
export 'src/db/drift_profile_store.dart';
export 'src/ids/uuid_ids.dart';
```

Move `uuid` from `dev_dependencies` to `dependencies` in `mobile/packages/fd_data/pubspec.yaml`, pinned: `uuid: 4.6.0`.

`IdGenerator` grew, so every implementation must too. Run `grep -rn "implements IdGenerator" mobile`. Besides `SequentialIds` (done) and `UuidV7Ids` (new), the Phase 0 and 1a exit tests each define a local UUID generator (`UuidIds` in `p1a_exit_test.dart`). Delete those local classes and use `UuidV7Ids()` from `package:fd_data/fd_data.dart` instead.

Run: `cd mobile && fvm dart pub get && cd packages/fd_data && fvm dart analyze && fvm dart test -x integration`
Expected: analyzer clean; all pass, including the 5 contract tests against drift and the 2 id tests.

- [ ] **Step 6: Providers and the router's first-run gate** — in `fd_farmer_ui`

Append to `mobile/packages/fd_farmer_ui/lib/src/app/providers.dart` (and add `import 'package:fd_domain/fd_domain.dart';`):

```dart
final profileStoreProvider = Provider<ProfileStore>(
  (ref) => _unbound('ProfileStore'),
);

final idGeneratorProvider = Provider<IdGenerator>(
  (ref) => _unbound('IdGenerator'),
);

// The profile stored on the device at launch; null means first run.
final initialProfileProvider = Provider<FarmerProfile?>(
  (ref) => _unbound('the stored profile'),
);

final activeProfileProvider = NotifierProvider<ActiveProfile, FarmerProfile?>(
  ActiveProfile.new,
);

class ActiveProfile extends Notifier<FarmerProfile?> {
  @override
  FarmerProfile? build() => ref.watch(initialProfileProvider);

  void set(FarmerProfile profile) => state = profile;
}

final completeFirstRunProvider = Provider(
  (ref) => CompleteFirstRun(
    profiles: ref.watch(profileStoreProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);
```

In `mobile/packages/fd_farmer_ui/lib/src/app/router.dart`:
- add `static const firstRun = '/first-run';` to `Routes`;
- add `import 'package:flutter/foundation.dart';`, `import '../../features/first_run/presentation/first_run_screen.dart';` and `import 'providers.dart';`;
- replace the body of `routerProvider` down to `routes: [` with:

```dart
final routerProvider = Provider<GoRouter>((ref) {
  // Re-run the redirect when first run finishes.
  final refresh = ValueNotifier(0);
  ref.listen(activeProfileProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (_, state) {
      final inFirstRun = state.matchedLocation == Routes.firstRun;
      final hasProfile = ref.read(activeProfileProvider) != null;
      return !hasProfile && !inFirstRun ? Routes.firstRun : null;
    },
    routes: [
      GoRoute(path: Routes.firstRun, builder: (_, _) => const FirstRunScreen()),
```

(the rest of the `routes` list stays), and replace `ref.onDispose(router.dispose);` with:

```dart
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
```

- [ ] **Step 7: Write the failing first-run tests**

In `mobile/packages/fd_farmer_ui/test/support/harness.dart`, add `import 'package:fd_application/testing.dart';` and `import 'package:fd_domain/fd_domain.dart';`, then replace `pumpApp` with:

```dart
const testProfile = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);

Future<void> pumpApp(
  WidgetTester tester, {
  FakeVoice? voice,
  FakeDialer? dialer,
  PackCopy? copy,
  bool firstRun = false,
  InMemoryProfileStore? profiles,
  SequentialIds? ids,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeCopyProvider.overrideWithValue(copy ?? testCopy()),
        voiceProvider.overrideWithValue(voice ?? FakeVoice()),
        dialerProvider.overrideWithValue(dialer ?? FakeDialer()),
        profileStoreProvider.overrideWithValue(
          profiles ?? InMemoryProfileStore(),
        ),
        idGeneratorProvider.overrideWithValue(ids ?? SequentialIds()),
        initialProfileProvider.overrideWithValue(firstRun ? null : testProfile),
      ],
      child: const FasolApp(),
    ),
  );
  await tester.pumpAndSettle();
}
```

`mobile/packages/fd_farmer_ui/test/features/first_run_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> tapText(WidgetTester tester, String key) async {
  await tester.tap(find.text(bn(key)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new install starts at first run, not Home', (tester) async {
    await pumpApp(tester, firstRun: true);

    expect(location(tester), Routes.firstRun);
    expect(find.text(bn(UiKeys.firstRunRole)), findsOneWidget);
  });

  testWidgets('three taps reach the camera: role, union, allow', (tester) async {
    final profiles = InMemoryProfileStore();
    await pumpApp(tester, firstRun: true, profiles: profiles);

    await tapText(tester, UiKeys.firstRunRoleFarmer);
    await tapText(tester, 'loc.fixture_union_2');
    await tapText(tester, UiKeys.allow);

    expect(location(tester), Routes.capture);
    final profile = (await profiles.activeProfile())!;
    expect(
      (profile.enteredBy, profile.language, profile.unionId, profile.cropId),
      (ProfileRole.farmer, 'bn', 'fixture-union-2', 'rice'),
    );
  });

  testWidgets('a question with one answer is answered for the farmer', (
    tester,
  ) async {
    final voice = FakeVoice();
    await pumpApp(tester, firstRun: true, voice: voice);

    await tapText(tester, UiKeys.firstRunRoleFarmer);

    // One district and one upazila in the pack: straight to the union question.
    expect(find.text(bn(UiKeys.firstRunDistrict)), findsNothing);
    expect(find.text(bn(UiKeys.firstRunUnion)), findsOneWidget);
    expect(find.text(bn('loc.fixture_union_1')), findsOneWidget);
    expect(voice.said, [UiKeys.firstRunRole, UiKeys.firstRunUnion]);
  });

  testWidgets("a helper's profile is the farmer being helped", (tester) async {
    final profiles = InMemoryProfileStore();
    await pumpApp(tester, firstRun: true, profiles: profiles);

    await tapText(tester, UiKeys.firstRunRoleHelper);
    await tapText(tester, 'loc.fixture_union_1');

    expect((await profiles.activeProfile())!.enteredBy, ProfileRole.helper);
  });

  testWidgets('"not now" goes Home without the camera', (tester) async {
    await pumpApp(tester, firstRun: true);

    await tapText(tester, UiKeys.firstRunRoleFarmer);
    await tapText(tester, 'loc.fixture_union_1');
    await tapText(tester, UiKeys.notNow);

    expect(location(tester), Routes.home);
  });

  testWidgets('a stored profile skips first run', (tester) async {
    await pumpApp(tester);
    expect(location(tester), Routes.home);
  });
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test test/features/first_run_test.dart`
Expected: compile error (`FirstRunScreen` undefined).

- [ ] **Step 8: The first-run flow**

`mobile/packages/fd_farmer_ui/lib/features/first_run/presentation/first_run_notifier.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/providers.dart';

// The MVP's one crop (plan §2.4). A pack-declared crop list comes with the second crop.
const pilotCrop = 'rice';

enum FirstRunStep { role, district, upazila, union, camera }

final class FirstRunState {
  const FirstRunState(this.step, {this.role, this.district, this.upazila});

  final FirstRunStep step;
  final ProfileRole? role;
  final Place? district;
  final Place? upazila;
}

final firstRunProvider = NotifierProvider<FirstRunNotifier, FirstRunState>(
  FirstRunNotifier.new,
);

// One question per screen (flows §2). A question with one possible answer is answered
// for the farmer: every screen that isn't a diagnosis is a screen where someone leaves.
class FirstRunNotifier extends Notifier<FirstRunState> {
  PackCopy get _copy => ref.read(activeCopyProvider);

  @override
  FirstRunState build() => const FirstRunState(FirstRunStep.role);

  void chooseRole(ProfileRole role) =>
      state = _answerSingles(FirstRunState(FirstRunStep.district, role: role));

  void chooseDistrict(Place district) => state = _answerSingles(
    FirstRunState(FirstRunStep.upazila, role: state.role, district: district),
  );

  void chooseUpazila(Place upazila) => state = FirstRunState(
    FirstRunStep.union,
    role: state.role,
    district: state.district,
    upazila: upazila,
  );

  Future<void> chooseUnion(Place union) async {
    final profile = await ref.read(completeFirstRunProvider)(
      role: state.role!,
      language: _copy.language,
      unionId: union.id,
      cropId: pilotCrop,
    );
    ref.read(activeProfileProvider.notifier).set(profile);
    state = FirstRunState(FirstRunStep.camera, role: state.role);
  }

  FirstRunState _answerSingles(FirstRunState s) => switch (s.step) {
    FirstRunStep.district when _copy.districts.length == 1 => _answerSingles(
      FirstRunState(
        FirstRunStep.upazila,
        role: s.role,
        district: _copy.districts.single,
      ),
    ),
    FirstRunStep.upazila when s.district!.children.length == 1 => FirstRunState(
      FirstRunStep.union,
      role: s.role,
      district: s.district,
      upazila: s.district!.children.single,
    ),
    _ => s,
  };
}
```

`mobile/packages/fd_farmer_ui/lib/features/first_run/presentation/first_run_screen.dart`:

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
import 'first_run_notifier.dart';

class FirstRunScreen extends ConsumerWidget {
  const FirstRunScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(firstRunProvider);
    final flow = ref.read(firstRunProvider.notifier);
    return switch (state.step) {
      FirstRunStep.role => SpokenScreen(
        key: const ValueKey(FirstRunStep.role),
        lines: const [UiKeys.firstRunRole],
        body: ListView(
          children: [
            const _Question(UiKeys.firstRunRole),
            ChoiceTile(
              textKey: UiKeys.firstRunRoleFarmer,
              icon: Icons.agriculture,
              onTap: () => flow.chooseRole(ProfileRole.farmer),
            ),
            ChoiceTile(
              textKey: UiKeys.firstRunRoleHelper,
              icon: Icons.groups,
              onTap: () => flow.chooseRole(ProfileRole.helper),
            ),
          ],
        ),
      ),
      FirstRunStep.district => _places(
        FirstRunStep.district,
        UiKeys.firstRunDistrict,
        ref.read(activeCopyProvider).districts,
        flow.chooseDistrict,
      ),
      FirstRunStep.upazila => _places(
        FirstRunStep.upazila,
        UiKeys.firstRunUpazila,
        state.district!.children,
        flow.chooseUpazila,
      ),
      FirstRunStep.union => _places(
        FirstRunStep.union,
        UiKeys.firstRunUnion,
        state.upazila!.children,
        flow.chooseUnion,
      ),
      FirstRunStep.camera => SpokenScreen(
        key: const ValueKey(FirstRunStep.camera),
        lines: const [UiKeys.firstRunCamera],
        body: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _Question(UiKeys.firstRunCamera),
            const Icon(Icons.photo_camera, size: 96),
            const SizedBox(height: 24),
            BigButton(
              textKey: UiKeys.allow,
              icon: Icons.check,
              onPressed: () {
                context.go(Routes.home);
                context.push(Routes.capture);
              },
            ),
            const SizedBox(height: 12),
            BigButton(
              textKey: UiKeys.notNow,
              icon: Icons.close,
              primary: false,
              onPressed: () => context.go(Routes.home),
            ),
          ],
        ),
      ),
    };
  }

  Widget _places(
    FirstRunStep step,
    String questionKey,
    List<Place> places,
    void Function(Place) choose,
  ) => SpokenScreen(
    key: ValueKey(step),
    lines: [questionKey],
    body: ListView(
      children: [
        _Question(questionKey),
        for (final place in places)
          ChoiceTile(
            textKey: place.nameKey,
            icon: Icons.place_outlined,
            onTap: () => choose(place),
          ),
      ],
    ),
  );
}

// The screen's one question, shown as well as spoken (for a helper who reads).
class _Question extends StatelessWidget {
  const _Question(this.textKey);

  final String textKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: SpokenText(
      textKey,
      style: Theme.of(context).textTheme.headlineSmall,
      speakOnTap: true,
    ),
  );
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test && cd ../.. && fvm dart run tool/check_raw_strings.dart`
Expected: 12 tests pass (Task 6's six, now with a stored profile, plus the six new ones); `check_raw_strings: OK`.

- [ ] **Step 9: Bind the store in the composition root**

In `mobile/apps/farmer_app/pubspec.yaml`, add under `dependencies:`:

```yaml
  fd_data:
    path: ../../packages/fd_data
```

In `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`, add `import 'dart:io';` and `import 'package:fd_data/fd_data.dart';`. After `final platform = FdPlatform();`, add:

```dart
  // One database for the whole app, in the files dir: Android Go clears the cache
  // (plan §3.2).
  final db = FasolDatabase.file(File('${await platform.filesDir()}/fasol.sqlite'));
  final profiles = DriftProfileStore(db);
```

and add to `overrides`:

```dart
      profileStoreProvider.overrideWithValue(profiles),
      idGeneratorProvider.overrideWithValue(UuidV7Ids()),
      initialProfileProvider.overrideWithValue(await profiles.activeProfile()),
```

Run: `cd mobile && fvm flutter pub get && fvm dart run tool/check_layers.dart && cd apps/farmer_app && fvm flutter test`
Expected: `check_layers: OK`; 1 test passes.

- [ ] **Step 10: Phone checkpoint — first run**

```bash
adb uninstall dev.fasoldoctor.farmer_app.dev   # schema v1 changed
make pack && cd mobile/apps/farmer_app && fvm flutter run --flavor dev
```

- [ ] First launch says "are you a farmer, or helping someone?" with two tiles.
- [ ] One tap on a role goes straight to the unions, spoken; district and upazila are skipped.
- [ ] Choosing a union reaches the camera explainer; "allow" opens the placeholder camera screen.
- [ ] Count: three taps from launch to the camera, well under 90 seconds (flows §2 exit criterion).
- [ ] Kill the app and reopen it: it opens on Home, not first run.

- [ ] **Step 11: Commit**

```bash
git add mobile/packages/fd_domain mobile/packages/fd_application mobile/packages/fd_port_contracts \
  mobile/packages/fd_data mobile/packages/fd_farmer_ui mobile/apps/farmer_app
git commit -m "feat(app): profiles, silent-field storage, and a three-tap first run"
```

### Task 8: guided capture — live coaching, the quality screen, and storage-full

"The highest-leverage screen in the product" (flows §5.2):
- the camera opens straight from Diagnose;
- a frame shows where the leaf goes, and one spoken instruction says what to show;
- live coaching speaks **one correction at a time**, and not every frame;
- the shutter waits for a usable frame: "a disabled shutter with a spoken reason beats a rejected photo afterwards";
- "I can't take a photo" is always visible, so nobody is trapped at the camera.

After 8 seconds of unusable frames the shutter unlocks anyway. The photo then goes to the post-capture quality screen, which says what was wrong and offers **retake** and **use anyway**, because "a farmer who cannot produce a clean photo still deserves an answer".

Around the camera:
- **Evidence photos** (plan §3.2): compressed to ~1024 px, EXIF-stripped, in the files dir, and the raw camera file deleted.
- **Storage full** (flows §15): a warning before the camera opens, and an offer to clear photos the server already has.
- **Camera denied**: one spoken sentence about what's lost, then a person to ask. The Phase 2 describe path replaces that.

The frame math is Phase 0's `FrameQuality` (S1). The blur, dark and glare thresholds are **provisional**: they come from the emulator, and S1 on the day-1 phones tunes them.

**Files:**
- Create:
  - `mobile/packages/fd_application/lib/src/diagnosis/ports/frame_quality_check.dart`, `mobile/packages/fd_application/lib/src/sync/use_cases/free_up_space.dart`
  - `mobile/packages/fd_inference/lib/src/quality/frame_check.dart`
  - `mobile/packages/fd_farmer_ui/lib/src/platform/{capture_camera,evidence_photos}.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/capture/presentation/{captured_photo,capture_coach,capture_screen,quality_screen}.dart`
  - `mobile/apps/farmer_app/lib/bootstrap/{plugin_capture_camera,file_evidence_photos}.dart`
- Modify:
  - `mobile/packages/fd_application/lib/{fd_application.dart, src/sync/ports/media_queue.dart, src/testing/in_memory.dart}`
  - `mobile/packages/fd_port_contracts/lib/src/media_queue_contract.dart`
  - `mobile/packages/fd_data/lib/src/db/{fasol_database,drift_case_event_store}.dart`
  - `mobile/packages/fd_inference/lib/fd_inference.dart`
  - `mobile/packages/fd_farmer_ui/lib/{fd_farmer_ui.dart, src/app/providers.dart, src/app/router.dart}`, `mobile/packages/fd_farmer_ui/test/support/harness.dart`
  - `mobile/apps/farmer_app/{pubspec.yaml, lib/bootstrap/bootstrap.dart}`
- Test:
  - `mobile/packages/fd_inference/test/quality/frame_check_test.dart`
  - `mobile/packages/fd_data/test/db/drift_case_event_store_test.dart` (a purge test)
  - `mobile/packages/fd_farmer_ui/test/features/{capture_coach,capture}_test.dart`

**Interfaces:**
- Consumes: `FrameQuality`, `LumaPlane` (Phase 0 Task 8); `QualityProblem` (Task 2); `MediaQueue`, `mediaQueueContract` (Phase 1a Task 12); `UiKeys`, `askAPerson`, the harness (Tasks 6–7).
- Produces:
  - `fd_application`: `abstract interface class FrameQualityCheck { List<QualityProblem> problems({required Uint8List luma, required int width, required int height, required int rowStride}); }` (worst first; empty = usable); `MediaQueue.purgeUploadedFiles() -> Future<int>`; `FreeUpSpace({required MediaQueue queue})` with `call() -> Future<int>`
  - `fd_inference`: `LaplacianFrameCheck({double minSharpness = 40, double minLuma = 55, double maxGlare = 0.10, int step = 4}) implements FrameQualityCheck`
  - `fd_data`: `media_uploads.state` gains `purged`
  - `fd_farmer_ui`:
    - device-service ports: `LumaFrame({bytes, width, height, rowStride})`, `enum CameraStart { started, denied, unavailable }`, `abstract interface class CaptureCamera { Future<CameraStart> start(void Function(LumaFrame) onFrame); Widget preview(); Future<String> takePicture(); Future<void> stop(); }`, `abstract interface class EvidencePhotos { Future<int> freeBytes(); Future<String> keep(String rawPath); Future<void> discard(String path); }`
    - `CapturedPhoto({required String path, required List<QualityProblem> problems})`; `CaptureCoach`; `String hintFor(QualityProblem)`, `String problemKey(QualityProblem)`
    - providers `mediaQueueProvider`, `captureCameraProvider`, `evidencePhotosProvider`, `frameQualityCheckProvider`, `clockProvider`, `freeUpSpaceProvider`
    - `Routes.quality = '/capture/quality'`, `Routes.diagnose = '/diagnose'` (a placeholder until Task 9)
    - widget keys `shutter`, `cant-take-photo`, `retake`, `use-anyway`, `ask-person`, `clear-sent`, `continue-anyway`
    - test harness: `FakeCaptureCamera`, `FakeEvidencePhotos`, `FakeFrameCheck`, `MutableClock`
  - `farmer_app`: `PluginCaptureCamera`, `FileEvidencePhotos`

- [ ] **Step 1: The frame-check port, and freeing space** — in `fd_application`

`mobile/packages/fd_application/lib/src/diagnosis/ports/frame_quality_check.dart`:

```dart
import 'dart:typed_data';

import 'package:fd_domain/fd_domain.dart';

// The live check behind capture coaching (flows §5.2). fd_inference implements it.
abstract interface class FrameQualityCheck {
  // What's wrong with one camera frame's luma plane, worst first; empty when usable.
  List<QualityProblem> problems({
    required Uint8List luma,
    required int width,
    required int height,
    required int rowStride,
  });
}
```

In `mobile/packages/fd_application/lib/src/sync/ports/media_queue.dart`, add to `MediaQueue`:

```dart
  // Deletes the files of photos the server already has, and returns how many (flows §15:
  // storage full, "offer to clear synced images"). Their rows stay, as the record.
  Future<int> purgeUploadedFiles();
```

`mobile/packages/fd_application/lib/src/sync/use_cases/free_up_space.dart`:

```dart
import '../ports/media_queue.dart';

final class FreeUpSpace {
  const FreeUpSpace({required this.queue});

  final MediaQueue queue;

  // Photos the server has; nothing that waits to upload is touched.
  Future<int> call() => queue.purgeUploadedFiles();
}
```

In `mobile/packages/fd_application/lib/fd_application.dart`, add:

```dart
export 'src/diagnosis/ports/frame_quality_check.dart';
export 'src/sync/use_cases/free_up_space.dart';
```

In `InMemoryCaseEventStore` (`mobile/packages/fd_application/lib/src/testing/in_memory.dart`), add:

```dart
  @override
  Future<int> purgeUploadedFiles() async {
    final uploaded = [
      for (final MapEntry(key: id, value: m) in _media.entries)
        if (m.state == 'uploaded') id,
    ];
    for (final id in uploaded) {
      _setState(id, 'purged');
    }
    return uploaded.length;
  }
```

- [ ] **Step 2: The contract test, then the drift adapter**

In `mobile/packages/fd_port_contracts/lib/src/media_queue_contract.dart`, add inside the group:

```dart
    test('uploaded files are purged once; waiting ones stay queued', () async {
      final uploaded = await photo('/files/1.jpg');
      final waiting = await photo('/files/2.jpg');
      await s.media.markUploaded(uploaded);

      expect(await s.media.purgeUploadedFiles(), 1);
      expect(await s.media.purgeUploadedFiles(), 0);
      expect(
        [for (final m in await s.media.pendingMedia(limit: 10)) m.evidenceId],
        [waiting],
      );
    });
```

In `mobile/packages/fd_data/test/db/drift_case_event_store_test.dart`, add inside `main()`:

```dart
  test('purging deletes an uploaded photo from disk', () async {
    final dir = await Directory.systemTemp.createTemp('fd_purge');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/leaf.jpg')..writeAsBytesSync([1, 2, 3]);
    final db = FasolDatabase.memory();
    addTearDown(db.close);
    final store = DriftCaseEventStore(db);
    final [event] = await store.append([
      contractDraft(contractCaseA, leaf, mediaPath: file.path),
    ]);
    await store.markUploaded(event.eventId);

    expect(await store.purgeUploadedFiles(), 1);
    expect(file.existsSync(), isFalse);
  });
```

Run: `cd mobile/packages/fd_port_contracts && fvm dart test && cd ../fd_data && fvm dart test test/db/drift_case_event_store_test.dart`
Expected: the in-memory contract passes; the drift suite fails to compile (`DriftCaseEventStore` doesn't implement `purgeUploadedFiles`).

In `mobile/packages/fd_data/lib/src/db/fasol_database.dart`, change the `media_uploads` state check to:

```sql
      state       TEXT NOT NULL DEFAULT 'pending'
                  CHECK (state IN ('pending', 'uploaded', 'missing', 'purged')),
```

In `mobile/packages/fd_data/lib/src/db/drift_case_event_store.dart`, add `import 'dart:io';` and:

```dart
  @override
  Future<int> purgeUploadedFiles() async {
    final rows = await _db
        .customSelect(
          "SELECT evidence_id, path FROM media_uploads WHERE state = 'uploaded'",
        )
        .get();
    for (final row in rows) {
      final file = File(row.read<String>('path'));
      if (await file.exists()) await file.delete();
      await _setMediaState(EventId(row.read<String>('evidence_id')), 'purged');
    }
    return rows.length;
  }
```

Run: `cd mobile/packages/fd_data && fvm dart test -x integration`
Expected: all pass, including the contract test against drift and the disk purge.

- [ ] **Step 3: The frame check** — test first

`mobile/packages/fd_inference/test/quality/frame_check_test.dart`:

```dart
import 'dart:typed_data';

import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

const size = 64;

Uint8List flat(int luma) => Uint8List(size * size)..fillRange(0, size * size, luma);

// Leaf-like texture: sharp, mid-grey on average, few saturated pixels (a glibc LCG).
Uint8List texture({int scaleTo = 255}) {
  var s = 12345;
  return Uint8List.fromList([
    for (var i = 0; i < size * size; i++)
      (((s = (s * 1103515245 + 12345) & 0x7fffffff) >> 16) & 0xff) * scaleTo ~/ 255,
  ]);
}

List<QualityProblem> check(Uint8List luma) => const LaplacianFrameCheck()
    .problems(luma: luma, width: size, height: size, rowStride: size);

void main() {
  test('a sharp, well-lit frame is usable', () {
    expect(check(texture()), isEmpty);
  });

  test('a flat frame is blurry', () {
    expect(check(flat(128)), [QualityProblem.blurry]);
  });

  test('darkness comes first: it is the one correction to speak', () {
    expect(check(flat(20)), [QualityProblem.tooDark, QualityProblem.blurry]);
  });

  test('a blown-out frame has glare', () {
    expect(check(flat(255)), [QualityProblem.glare, QualityProblem.blurry]);
  });

  test('a sharp but dark frame is only too dark', () {
    expect(check(texture(scaleTo: 40)), [QualityProblem.tooDark]);
  });
}
```

`mobile/packages/fd_inference/lib/src/quality/frame_check.dart`:

```dart
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'frame_quality.dart';

// Blur, darkness and glare on a downscaled grid (spike S1). The thresholds are
// provisional: they come from the emulator, and S1 on the day-1 phones tunes them.
final class LaplacianFrameCheck implements FrameQualityCheck {
  const LaplacianFrameCheck({
    this.minSharpness = 40,
    this.minLuma = 55,
    this.maxGlare = 0.10,
    this.step = 4,
  });

  final double minSharpness;
  final double minLuma;
  final double maxGlare;
  final int step;

  // Worst first: fix the light before the focus (flows §5.2, one correction at a time).
  @override
  List<QualityProblem> problems({
    required Uint8List luma,
    required int width,
    required int height,
    required int rowStride,
  }) {
    final q = FrameQuality.measure(
      LumaPlane(bytes: luma, width: width, height: height, rowStride: rowStride),
      step: step,
    );
    return [
      if (q.meanLuma < minLuma) QualityProblem.tooDark,
      if (q.glareFraction > maxGlare) QualityProblem.glare,
      if (q.sharpness < minSharpness) QualityProblem.blurry,
    ];
  }
}
```

In `mobile/packages/fd_inference/lib/fd_inference.dart`, add `export 'src/quality/frame_check.dart';`.

Run: `cd mobile/packages/fd_inference && fvm dart test`
Expected: all pass, including the 5 new ones.

- [ ] **Step 4: The screen side's ports, the photo, and the coach** — in `fd_farmer_ui`

`mobile/packages/fd_farmer_ui/lib/src/platform/capture_camera.dart`:

```dart
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

final class LumaFrame {
  const LumaFrame({
    required this.bytes,
    required this.width,
    required this.height,
    required this.rowStride,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final int rowStride;
}

enum CameraStart { started, denied, unavailable }

// The camera behind guided capture. farmer_app binds the camera plugin (P1b-14).
abstract interface class CaptureCamera {
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame);

  Widget preview();

  // Stops the frame stream, takes a still, and returns its path.
  Future<String> takePicture();

  Future<void> stop();
}
```

`mobile/packages/fd_farmer_ui/lib/src/platform/evidence_photos.dart`:

```dart
// Evidence photos (plan §3.2): ~1024 px, EXIF-stripped, in the app's files dir (never
// the cache: Android Go clears it). farmer_app implements it.
abstract interface class EvidencePhotos {
  Future<int> freeBytes();

  // Keeps a stripped copy and deletes the raw camera file; returns the copy's path.
  Future<String> keep(String rawPath);

  // A photo the farmer retook.
  Future<void> discard(String path);
}
```

`mobile/packages/fd_farmer_ui/lib/features/capture/presentation/captured_photo.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

// A kept photo, and what the quality check found wrong with it (empty when nothing).
final class CapturedPhoto {
  const CapturedPhoto({required this.path, required this.problems});

  final String path;
  final List<QualityProblem> problems;
}
```

`mobile/packages/fd_farmer_ui/test/features/capture_coach_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_coach.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late CaptureCoach coach;

  void pass(Duration d) => now = now.add(d);

  setUp(() {
    now = DateTime.utc(2026, 9, 28, 8);
    coach = CaptureCoach(now: () => now);
  });

  test('before any frame: the leaf instruction, and no shutter', () {
    expect(coach.hintKey, UiKeys.captureShowLeaf);
    expect(coach.shutterEnabled, isFalse);
  });

  test('a usable frame says ready and enables the shutter', () {
    expect(coach.onFrame(const []), UiKeys.captureReady);
    expect(coach.shutterEnabled, isTrue);
  });

  test('one correction at a time, worst first', () {
    expect(
      coach.onFrame(const [QualityProblem.tooDark, QualityProblem.blurry]),
      UiKeys.captureMoreLight,
    );
    expect(coach.shutterEnabled, isFalse);
  });

  test('the same correction is not repeated', () {
    coach.onFrame(const [QualityProblem.tooDark]);
    pass(const Duration(seconds: 5));
    expect(coach.onFrame(const [QualityProblem.tooDark]), isNull);
  });

  test('a new correction waits for a pause after the last one', () {
    coach.onFrame(const [QualityProblem.tooDark]);
    pass(const Duration(seconds: 1));
    expect(coach.onFrame(const [QualityProblem.glare]), isNull);
    pass(const Duration(seconds: 2));
    expect(coach.onFrame(const [QualityProblem.glare]), UiKeys.captureLessGlare);
  });

  test('after eight unusable seconds the shutter unlocks', () {
    coach.onFrame(const [QualityProblem.blurry]);
    pass(const Duration(seconds: 7));
    coach.onFrame(const [QualityProblem.blurry]);
    expect(coach.shutterEnabled, isFalse);
    pass(const Duration(seconds: 1));
    expect(coach.shutterEnabled, isTrue);
  });

  test('frames are analysed a few times a second, not all of them', () {
    expect(coach.shouldAnalyse(), isTrue);
    pass(const Duration(milliseconds: 100));
    expect(coach.shouldAnalyse(), isFalse);
    pass(const Duration(milliseconds: 60));
    expect(coach.shouldAnalyse(), isTrue);
  });
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test test/features/capture_coach_test.dart`
Expected: compile error (`CaptureCoach` undefined).

`mobile/packages/fd_farmer_ui/lib/features/capture/presentation/capture_coach.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../../src/app/ui_keys.dart';

// Live coaching (flows §5.2). One correction at a time, spoken when it changes, never
// more often than every few seconds. The shutter waits for a usable frame, and unlocks
// after a while so nobody is trapped at the camera; that photo then goes through the
// quality screen ("use anyway").
final class CaptureCoach {
  CaptureCoach({
    required DateTime Function() now,
    this.analyseEvery = const Duration(milliseconds: 150),
    this.speakEvery = const Duration(seconds: 3),
    this.unlockAfter = const Duration(seconds: 8),
  }) : _now = now;

  final DateTime Function() _now;
  final Duration analyseEvery;
  final Duration speakEvery;
  final Duration unlockAfter;

  // The latest analysed frame's problems, worst first.
  List<QualityProblem> problems = const [];

  var _seenFrame = false;
  DateTime? _lastAnalysed;
  DateTime? _unusableSince;
  String? _lastHint;
  DateTime? _lastSpoken;

  // A few frames a second is enough (S1: at least 5 analysed frames/s).
  bool shouldAnalyse() {
    final now = _now();
    if (_lastAnalysed case final last? when now.difference(last) < analyseEvery) {
      return false;
    }
    _lastAnalysed = now;
    return true;
  }

  // Takes one frame's problems; returns the hint to speak now, or null.
  String? onFrame(List<QualityProblem> frameProblems) {
    final now = _now();
    _seenFrame = true;
    problems = frameProblems;
    _unusableSince = frameProblems.isEmpty ? null : (_unusableSince ?? now);
    final hint = hintKey;
    final due =
        _lastSpoken == null || now.difference(_lastSpoken!) >= speakEvery;
    if (hint == _lastHint || !due) return null;
    _lastHint = hint;
    _lastSpoken = now;
    return hint;
  }

  String get hintKey {
    if (!_seenFrame) return UiKeys.captureShowLeaf;
    if (problems.isEmpty) return UiKeys.captureReady;
    return hintFor(problems.first);
  }

  bool get shutterEnabled {
    if (!_seenFrame) return false;
    final since = _unusableSince;
    return since == null || _now().difference(since) >= unlockAfter;
  }
}

String hintFor(QualityProblem problem) => switch (problem) {
  QualityProblem.tooDark => UiKeys.captureMoreLight,
  QualityProblem.glare => UiKeys.captureLessGlare,
  QualityProblem.blurry => UiKeys.captureHoldSteady,
};

// What the quality screen says was wrong (flows §5.2, one sentence).
String problemKey(QualityProblem problem) => switch (problem) {
  QualityProblem.blurry => UiKeys.qualityBlurry,
  QualityProblem.tooDark => UiKeys.qualityTooDark,
  QualityProblem.glare => UiKeys.qualityGlare,
};
```

Run it again. Expected: 7 tests pass.

- [ ] **Step 5: Providers and routes**

Append to `mobile/packages/fd_farmer_ui/lib/src/app/providers.dart` (and import `../platform/capture_camera.dart` and `../platform/evidence_photos.dart`):

```dart
final mediaQueueProvider = Provider<MediaQueue>((ref) => _unbound('MediaQueue'));

final captureCameraProvider = Provider<CaptureCamera>(
  (ref) => _unbound('CaptureCamera'),
);

final evidencePhotosProvider = Provider<EvidencePhotos>(
  (ref) => _unbound('EvidencePhotos'),
);

final frameQualityCheckProvider = Provider<FrameQualityCheck>(
  (ref) => _unbound('FrameQualityCheck'),
);

final clockProvider = Provider<Clock>((ref) => _unbound('Clock'));

final freeUpSpaceProvider = Provider(
  (ref) => FreeUpSpace(queue: ref.watch(mediaQueueProvider)),
);
```

In `mobile/packages/fd_farmer_ui/lib/fd_farmer_ui.dart`, add:

```dart
export 'src/platform/capture_camera.dart';
export 'src/platform/evidence_photos.dart';
```

In `mobile/packages/fd_farmer_ui/lib/src/app/router.dart`:
- add `static const quality = '/capture/quality';` and `static const diagnose = '/diagnose';` to `Routes`;
- import `../../features/capture/presentation/captured_photo.dart`, `../../features/capture/presentation/capture_screen.dart` and `../../features/capture/presentation/quality_screen.dart`;
- replace the placeholder `Routes.capture` route with:

```dart
      GoRoute(path: Routes.capture, builder: (_, _) => const CaptureScreen()),
      GoRoute(
        path: Routes.quality,
        builder: (_, state) => QualityScreen(photo: state.extra! as CapturedPhoto),
      ),
      // Task 9 replaces this with the diagnose screen.
      GoRoute(
        path: Routes.diagnose,
        builder: (_, _) => const ComingSoonScreen(titleKey: UiKeys.diagnoseLooking),
      ),
```

- [ ] **Step 6: Fakes for the camera, the photos, the check and the clock** — in `mobile/packages/fd_farmer_ui/test/support/harness.dart`

Add these imports:

```dart
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
```

Append:

```dart
final class FakeCaptureCamera implements CaptureCamera {
  FakeCaptureCamera({this.startsWith = CameraStart.started});

  final CameraStart startsWith;
  void Function(LumaFrame frame)? _onFrame;
  var starts = 0;
  var stops = 0;
  var pictures = 0;

  @override
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame) async {
    starts++;
    _onFrame = onFrame;
    return startsWith;
  }

  @override
  Widget preview() => const SizedBox(key: Key('fake-preview'));

  @override
  Future<String> takePicture() async => '/cache/raw-${++pictures}.jpg';

  @override
  Future<void> stop() async => stops++;

  // Sends one frame to the screen; FakeFrameCheck decides what's wrong with it.
  void frame() => _onFrame?.call(
    LumaFrame(bytes: Uint8List(16), width: 4, height: 4, rowStride: 4),
  );
}

final class FakeEvidencePhotos implements EvidencePhotos {
  FakeEvidencePhotos({this.free = 1 << 30});

  int free;
  final kept = <String>[];
  final discarded = <String>[];

  @override
  Future<int> freeBytes() async => free;

  @override
  Future<String> keep(String rawPath) async {
    final path = '/files/evidence/${kept.length + 1}.jpg';
    kept.add(path);
    return path;
  }

  @override
  Future<void> discard(String path) async => discarded.add(path);
}

final class FakeFrameCheck implements FrameQualityCheck {
  List<QualityProblem> next = const [];

  @override
  List<QualityProblem> problems({
    required Uint8List luma,
    required int width,
    required int height,
    required int rowStride,
  }) => next;
}

final class MutableClock implements Clock {
  DateTime time = DateTime.utc(2026, 9, 28, 8);

  @override
  DateTime now() => time;

  void pass(Duration d) => time = time.add(d);
}
```

Replace `pumpApp` with:

```dart
Future<void> pumpApp(
  WidgetTester tester, {
  FakeVoice? voice,
  FakeDialer? dialer,
  PackCopy? copy,
  bool firstRun = false,
  InMemoryProfileStore? profiles,
  SequentialIds? ids,
  InMemoryCaseEventStore? store,
  FakeCaptureCamera? camera,
  FakeEvidencePhotos? photos,
  FakeFrameCheck? frameCheck,
  MutableClock? clock,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeCopyProvider.overrideWithValue(copy ?? testCopy()),
        voiceProvider.overrideWithValue(voice ?? FakeVoice()),
        dialerProvider.overrideWithValue(dialer ?? FakeDialer()),
        profileStoreProvider.overrideWithValue(profiles ?? InMemoryProfileStore()),
        idGeneratorProvider.overrideWithValue(ids ?? SequentialIds()),
        initialProfileProvider.overrideWithValue(firstRun ? null : testProfile),
        mediaQueueProvider.overrideWithValue(store ?? InMemoryCaseEventStore()),
        captureCameraProvider.overrideWithValue(camera ?? FakeCaptureCamera()),
        evidencePhotosProvider.overrideWithValue(photos ?? FakeEvidencePhotos()),
        frameQualityCheckProvider.overrideWithValue(frameCheck ?? FakeFrameCheck()),
        clockProvider.overrideWithValue(clock ?? MutableClock()),
      ],
      child: const FasolApp(),
    ),
  );
  await tester.pumpAndSettle();
}
```

- [ ] **Step 7: Write the failing capture tests** — `mobile/packages/fd_farmer_ui/test/features/capture_test.dart`

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> openCamera(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('diagnose-now')));
  await tester.pumpAndSettle();
}

// Frames arrive a little apart, as a camera sends them.
Future<void> sendFrame(
  WidgetTester tester,
  FakeCaptureCamera camera,
  MutableClock clock,
) async {
  clock.pass(const Duration(milliseconds: 200));
  camera.frame();
  await tester.pump();
}

bool shutterEnabled(WidgetTester tester) => tester
    .widget<FilledButton>(
      find.descendant(
        of: find.byKey(const Key('shutter')),
        matching: find.byType(FilledButton),
      ),
    )
    .onPressed !=
    null;

void main() {
  late FakeVoice voice;
  late FakeCaptureCamera camera;
  late FakeEvidencePhotos photos;
  late FakeFrameCheck check;
  late MutableClock clock;

  setUp(() {
    voice = FakeVoice();
    camera = FakeCaptureCamera();
    photos = FakeEvidencePhotos();
    check = FakeFrameCheck();
    clock = MutableClock();
  });

  Future<void> pump(WidgetTester tester, {FakeDialer? dialer}) => pumpApp(
    tester,
    voice: voice,
    camera: camera,
    photos: photos,
    frameCheck: check,
    clock: clock,
    dialer: dialer,
  );

  testWidgets('the camera asks for a leaf and waits for a usable frame', (
    tester,
  ) async {
    await pump(tester);
    await openCamera(tester);

    expect(voice.said, contains(UiKeys.captureShowLeaf));
    expect(shutterEnabled(tester), isFalse);

    await sendFrame(tester, camera, clock);

    expect(shutterEnabled(tester), isTrue);
    expect(voice.said.last, UiKeys.captureReady);
  });

  testWidgets('a dark frame gets one spoken correction and no shutter', (
    tester,
  ) async {
    await pump(tester);
    await openCamera(tester);
    check.next = const [QualityProblem.tooDark, QualityProblem.blurry];

    await sendFrame(tester, camera, clock);

    expect(voice.said.last, UiKeys.captureMoreLight);
    expect(find.text(bn(UiKeys.captureMoreLight)), findsOneWidget);
    expect(shutterEnabled(tester), isFalse);
  });

  testWidgets('a usable photo is kept and goes straight to diagnosis', (
    tester,
  ) async {
    await pump(tester);
    await openCamera(tester);
    await sendFrame(tester, camera, clock);

    await tester.tap(find.byKey(const Key('shutter')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.diagnose);
    expect(photos.kept, ['/files/evidence/1.jpg']);
    expect(camera.stops, greaterThanOrEqualTo(1));
  });

  testWidgets(
    'after eight bad seconds the shutter unlocks, and the photo is checked',
    (tester) async {
      await pump(tester);
      await openCamera(tester);
      check.next = const [QualityProblem.blurry];
      await sendFrame(tester, camera, clock);
      clock.pass(const Duration(seconds: 8));
      await sendFrame(tester, camera, clock);
      expect(shutterEnabled(tester), isTrue);

      await tester.tap(find.byKey(const Key('shutter')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.quality);
      expect(voice.said.last, UiKeys.qualityBlurry);
    },
  );

  Future<void> reachQualityScreen(WidgetTester tester) async {
    await pump(tester);
    await openCamera(tester);
    check.next = const [QualityProblem.blurry];
    await sendFrame(tester, camera, clock);
    clock.pass(const Duration(seconds: 8));
    await sendFrame(tester, camera, clock);
    await tester.tap(find.byKey(const Key('shutter')));
    await tester.pumpAndSettle();
  }

  testWidgets('retake discards the photo and opens the camera again', (
    tester,
  ) async {
    await reachQualityScreen(tester);

    await tester.tap(find.byKey(const Key('retake')));
    await tester.pumpAndSettle();

    expect(photos.discarded, ['/files/evidence/1.jpg']);
    expect(location(tester), Routes.capture);
    expect(camera.starts, 2);
  });

  testWidgets('"use anyway" takes the photo on to diagnosis', (tester) async {
    await reachQualityScreen(tester);

    await tester.tap(find.byKey(const Key('use-anyway')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.diagnose);
    expect(photos.discarded, isEmpty);
  });

  testWidgets('camera denied: one sentence, and a person to ask', (tester) async {
    final dialer = FakeDialer();
    camera = FakeCaptureCamera(startsWith: CameraStart.denied);
    await pump(tester, dialer: dialer);
    await openCamera(tester);

    expect(voice.said.last, UiKeys.captureCameraDenied);
    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
  });

  testWidgets('low storage warns before the camera; clearing sent photos opens it', (
    tester,
  ) async {
    photos.free = 1024 * 1024;
    await pump(tester);
    await openCamera(tester);

    expect(voice.said.last, UiKeys.captureStorageLow);
    expect(camera.starts, 0);

    await tester.tap(find.byKey(const Key('clear-sent')));
    await tester.pumpAndSettle();

    expect(camera.starts, 1);
  });

  testWidgets('"I can\'t take a photo" is always there, and leads to help', (
    tester,
  ) async {
    await pump(tester);
    await openCamera(tester);

    await tester.tap(find.byKey(const Key('cant-take-photo')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.help);
  });
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test test/features/capture_test.dart`
Expected: compile error (`CaptureScreen` undefined).

- [ ] **Step 8: The capture and quality screens**

`mobile/packages/fd_farmer_ui/lib/features/capture/presentation/capture_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../../src/platform/capture_camera.dart';
import 'capture_coach.dart';
import 'captured_photo.dart';

enum _Phase { checking, storageLow, starting, camera, denied }

class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({super.key});

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  // Warn before capture, not after (flows §15). A kept photo is ~200 KB; the margin is
  // for the database and the other apps on a 2 GB phone.
  static const lowStorageBytes = 50 * 1024 * 1024;

  late final CaptureCamera _camera;
  late final CaptureCoach _coach;
  var _phase = _Phase.checking;
  var _taking = false;

  @override
  void initState() {
    super.initState();
    _camera = ref.read(captureCameraProvider);
    _coach = CaptureCoach(now: ref.read(clockProvider).now);
    _checkStorage();
  }

  Future<void> _checkStorage() async {
    final free = await ref.read(evidencePhotosProvider).freeBytes();
    if (!mounted) return;
    if (free < lowStorageBytes) {
      setState(() => _phase = _Phase.storageLow);
      return;
    }
    await _startCamera();
  }

  Future<void> _startCamera() async {
    setState(() => _phase = _Phase.starting);
    final started = await _camera.start(_onFrame);
    if (!mounted) return;
    setState(
      () => _phase = started == CameraStart.started
          ? _Phase.camera
          : _Phase.denied,
    );
  }

  void _onFrame(LumaFrame frame) {
    if (!mounted || _taking || !_coach.shouldAnalyse()) return;
    final problems = ref.read(frameQualityCheckProvider).problems(
      luma: frame.bytes,
      width: frame.width,
      height: frame.height,
      rowStride: frame.rowStride,
    );
    final hint = _coach.onFrame(problems);
    setState(() {});
    if (hint != null) {
      final scope = SpokenScope.of(context);
      scope.voice.say(scope.line(hint));
    }
  }

  Future<void> _take() async {
    setState(() => _taking = true);
    final problems = _coach.problems;
    final raw = await _camera.takePicture();
    await _camera.stop();
    final kept = await ref.read(evidencePhotosProvider).keep(raw);
    if (!mounted) return;
    context.pushReplacement(
      problems.isEmpty ? Routes.diagnose : Routes.quality,
      extra: CapturedPhoto(path: kept, problems: problems),
    );
  }

  Future<void> _freeUpSpace() async {
    await ref.read(freeUpSpaceProvider)();
    await _startCamera();
  }

  @override
  void dispose() {
    _camera.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_phase) {
    _Phase.checking => const Scaffold(body: SizedBox.expand()),
    _Phase.storageLow => SpokenScreen(
      key: const ValueKey('storage'),
      lines: const [UiKeys.captureStorageLow],
      body: ListView(
        children: [
          const SpokenText(UiKeys.captureStorageLow, speakOnTap: true),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('clear-sent'),
            textKey: UiKeys.captureClearSent,
            icon: Icons.delete_sweep_outlined,
            onPressed: _freeUpSpace,
          ),
          const SizedBox(height: 12),
          BigButton(
            key: const Key('continue-anyway'),
            textKey: UiKeys.captureContinueAnyway,
            icon: Icons.photo_camera,
            primary: false,
            onPressed: _startCamera,
          ),
        ],
      ),
    ),
    _Phase.denied => SpokenScreen(
      key: const ValueKey('denied'),
      lines: const [UiKeys.captureCameraDenied],
      body: ListView(
        children: [
          const SpokenText(UiKeys.captureCameraDenied, speakOnTap: true),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: 12),
          BigButton(
            textKey: UiKeys.goHome,
            icon: Icons.home_outlined,
            primary: false,
            onPressed: () => context.go(Routes.home),
          ),
        ],
      ),
    ),
    _Phase.starting || _Phase.camera => SpokenScreen(
      key: const ValueKey('camera'),
      lines: const [UiKeys.captureShowLeaf],
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_phase == _Phase.camera) _camera.preview(),
                // Where the leaf goes.
                Center(
                  child: FractionallySizedBox(
                    widthFactor: 0.8,
                    heightFactor: 0.6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  top: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SpokenText(
                        _coach.hintKey,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 20),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BigButton(
            key: const Key('shutter'),
            textKey: UiKeys.captureShutter,
            icon: Icons.camera,
            onPressed: _phase == _Phase.camera && _coach.shutterEnabled && !_taking
                ? _take
                : null,
          ),
          // Never trap someone at the camera (flows §5.2). The Phase 2 describe path
          // replaces Help here.
          TextButton(
            key: const Key('cant-take-photo'),
            onPressed: () => context.go(Routes.help),
            child: const SpokenText(UiKeys.captureCant),
          ),
        ],
      ),
    ),
  };
}
```

`mobile/packages/fd_farmer_ui/lib/features/capture/presentation/quality_screen.dart`:

```dart
import 'dart:io';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import 'capture_coach.dart';
import 'captured_photo.dart';

// The post-capture check (flows §5.2): show the photo back, say what was wrong in one
// sentence, offer "retake" and "use anyway". The second option must exist.
class QualityScreen extends ConsumerWidget {
  const QualityScreen({super.key, required this.photo});

  final CapturedPhoto photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wrong = problemKey(photo.problems.first);
    return SpokenScreen(
      lines: [wrong],
      body: ListView(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(photo.path),
              height: 280,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 280,
                child: Icon(Icons.image_not_supported_outlined, size: 64),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SpokenText(
            wrong,
            style: Theme.of(context).textTheme.titleLarge,
            speakOnTap: true,
          ),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('retake'),
            textKey: UiKeys.qualityRetake,
            icon: Icons.replay,
            onPressed: () async {
              await ref.read(evidencePhotosProvider).discard(photo.path);
              if (context.mounted) context.pushReplacement(Routes.capture);
            },
          ),
          const SizedBox(height: 12),
          BigButton(
            key: const Key('use-anyway'),
            textKey: UiKeys.qualityUseAnyway,
            icon: Icons.check,
            primary: false,
            onPressed: () => context.pushReplacement(Routes.diagnose, extra: photo),
          ),
        ],
      ),
    );
  }
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test && cd ../.. && fvm dart run tool/check_raw_strings.dart`
Expected: every test passes (Tasks 6–7's, the 7 coach tests and the 9 capture tests); `check_raw_strings: OK`.

- [ ] **Step 9: The camera and the photo store on the phone**

In `mobile/apps/farmer_app/pubspec.yaml`, add under `dependencies:`:

```yaml
  camera: 0.12.0+2
  flutter_image_compress: 2.5.1
  fd_inference:
    path: ../../packages/fd_inference
```

`mobile/apps/farmer_app/lib/bootstrap/plugin_capture_camera.dart`:

```dart
import 'package:camera/camera.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';

// Guided capture's camera: the back camera at 720p. Each YUV frame's luma plane goes to
// the coach, as spike S1 measured it.
final class PluginCaptureCamera implements CaptureCamera {
  CameraController? _controller;

  @override
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame) async {
    final List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } on CameraException {
      return CameraStart.unavailable;
    }
    if (cameras.isEmpty) return CameraStart.unavailable;
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      back,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    try {
      await controller.initialize();
    } on CameraException catch (error) {
      await controller.dispose();
      return error.code.startsWith('CameraAccess')
          ? CameraStart.denied
          : CameraStart.unavailable;
    }
    _controller = controller;
    await controller.startImageStream((image) {
      final luma = image.planes.first;
      onFrame(
        LumaFrame(
          bytes: luma.bytes,
          width: image.width,
          height: image.height,
          rowStride: luma.bytesPerRow,
        ),
      );
    });
    return CameraStart.started;
  }

  @override
  Widget preview() {
    final controller = _controller;
    return controller == null
        ? const SizedBox.shrink()
        : CameraPreview(controller);
  }

  @override
  Future<String> takePicture() async {
    final controller = _controller!;
    if (controller.value.isStreamingImages) await controller.stopImageStream();
    return (await controller.takePicture()).path;
  }

  @override
  Future<void> stop() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}
```

`mobile/apps/farmer_app/lib/bootstrap/file_evidence_photos.dart`:

```dart
import 'dart:io';

import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

// Evidence photos (plan §3.2): compressed to ~1024 px and EXIF-stripped before they're
// stored, in the files dir (never the cache: Android Go clears it). The raw camera file
// is deleted once the stripped copy exists.
final class FileEvidencePhotos implements EvidencePhotos {
  FileEvidencePhotos(this._platform);

  final FdPlatform _platform;

  @override
  Future<int> freeBytes() => _platform.freeBytes();

  @override
  Future<String> keep(String rawPath) async {
    final dir = Directory('${await _platform.filesDir()}/evidence');
    await dir.create(recursive: true);
    final target = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
    final kept = await FlutterImageCompress.compressAndGetFile(
      rawPath,
      target,
      minWidth: 1024,
      minHeight: 1024,
      quality: 85,
      keepExif: false,
    );
    if (kept == null) throw StateError('could not compress the photo');
    await File(rawPath).delete();
    return kept.path;
  }

  @override
  Future<void> discard(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
```

In `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`, add `import 'package:fd_inference/fd_inference.dart';`, `import 'file_evidence_photos.dart';` and `import 'plugin_capture_camera.dart';`. After `final profiles = DriftProfileStore(db);`, add:

```dart
  final store = DriftCaseEventStore(db);
```

and add to `overrides`:

```dart
      mediaQueueProvider.overrideWithValue(store),
      captureCameraProvider.overrideWithValue(PluginCaptureCamera()),
      evidencePhotosProvider.overrideWithValue(FileEvidencePhotos(platform)),
      frameQualityCheckProvider.overrideWithValue(const LaplacianFrameCheck()),
      clockProvider.overrideWithValue(const SystemClock()),
```

Run: `cd mobile && fvm flutter pub get && fvm dart run tool/check_layers.dart && cd apps/farmer_app && fvm flutter build apk --debug --flavor dev`
Expected: `check_layers: OK`; the APK builds.

- [ ] **Step 10: Phone check — the camera coaches**

```bash
adb uninstall dev.fasoldoctor.farmer_app.dev   # media_uploads' check changed
make pack && cd mobile/apps/farmer_app && fvm flutter run --flavor dev
```

- [ ] Diagnose opens the camera; "show me a diseased leaf, up close" is spoken.
- [ ] Under a table: "move to more light" is spoken once, not every second; the shutter is greyed out.
- [ ] A leaf held still in daylight: "ready", and the shutter works. The (placeholder) diagnose screen opens.
- [ ] Keep a bad frame for about 8 s: the shutter unlocks; the photo goes to the quality screen, which says what was wrong. Retake reopens the camera.
- [ ] Deny the camera permission (Settings → Apps → Fasol Dev → Permissions): Diagnose says what's lost and offers the call centre.
- [ ] The kept photo is ~1024 px with no EXIF: `adb exec-out run-as dev.fasoldoctor.farmer_app.dev sh -c 'cat files/evidence/*.jpg' > /tmp/leaf.jpg && sips -g pixelWidth -g pixelHeight /tmp/leaf.jpg`.
- [ ] Note any lighting where the thresholds feel wrong; S1 tunes them on the day-1 phones.

- [ ] **Step 11: Commit**

```bash
git add mobile/packages/fd_application mobile/packages/fd_port_contracts mobile/packages/fd_data \
  mobile/packages/fd_inference mobile/packages/fd_farmer_ui mobile/apps/farmer_app
git commit -m "feat(app): guided capture with live spoken coaching, the quality screen and storage-full"
```

### Task 9: diagnose — one photo, from the camera to an answer

The first photo opens a case on the farmer's field. The field record is created silently the first time (flows §12). A photo the farmer kept after a failed quality check is recorded (`quality_check_failed`), weighs less, and its answer is labelled less certain. Then the Phase 0 `DiagnoseEvidence` scores the photo with the case's pinned model and decides with `DecisionPolicy`.

A new use case, `DiagnosePhoto`, holds that sequence, so the screen holds no rules. While it runs, the screen shows a determinate progress bar with a spoken line, never a spinner (flows §15): inference is under ~2 s (PRD §20).

The model is `PlaceholderModel`, loaded from a bundled model pack through a new `StaticModelRegistry` (P1b-13). Its demo script cycles:
1. confident BLB;
2. a look-alike;
3. out-of-scope;
4. brown spot (which has no pack treatment);
5. a below-floor abstain.

Every write carries this install's device id: a UUIDv7 made on first launch and kept in `meta` (P1b-20).

**Files:**
- Create:
  - `mobile/packages/fd_application/lib/src/diagnosis/use_cases/diagnose_photo.dart`
  - `mobile/packages/fd_inference/lib/src/static_model_registry.dart`
  - `mobile/packages/fd_data/lib/src/db/device_identity.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/diagnose/presentation/{current_diagnosis,diagnose_screen}.dart`
  - `mobile/apps/farmer_app/assets/models/placeholder/{model,calibration}.json`
  - `mobile/apps/farmer_app/lib/bootstrap/model_pack.dart`
- Modify:
  - `mobile/packages/{fd_application,fd_inference,fd_data}/lib/*.dart` (exports)
  - `mobile/packages/fd_farmer_ui/lib/src/app/{providers,router}.dart`, `mobile/packages/fd_farmer_ui/test/support/harness.dart`
  - `mobile/apps/farmer_app/{pubspec.yaml, lib/bootstrap/bootstrap.dart}`
- Test:
  - `mobile/packages/fd_application/test/diagnosis/diagnose_photo_test.dart`
  - `mobile/packages/fd_inference/test/static_model_registry_test.dart`
  - `mobile/packages/fd_data/test/db/device_identity_test.dart`
  - `mobile/packages/fd_farmer_ui/test/features/diagnose_test.dart`

**Interfaces:**
- Consumes:
  - `HandleCaseCommand`, `DiagnoseEvidence` and its outcomes (Phase 0 Task 10).
  - `ProfileStore`, `IdGenerator.newCaseId`/`newFieldId`, `FarmerProfile`, `FieldRecord` (Task 7).
  - `OpenCase(fieldId:)`, `RecordQualityFailure`, `QualityProblem` (Task 2).
  - `CapturedPhoto`, `Routes.diagnose`, `clockProvider`, `mediaQueueProvider` and the capture fakes in the harness (Task 8).
- Produces:
  - `fd_application`: `sealed class PhotoOutcome`; `PhotoDiagnosed({required CaseId caseId, required InferenceResult result, required bool lessCertain})`; `PhotoFailed(PhotoFailure reason)`; `enum PhotoFailure { noProfile, contentPackMissing, modelPackMissing, notModelEligible, rejected }`; `DiagnosePhoto({required ProfileStore profiles, required IdGenerator ids, required HandleCaseCommand cases, required DiagnoseEvidence diagnose})` with `call({required String imagePath, List<QualityProblem> qualityProblems = const [], EvidenceType evidenceType = EvidenceType.leafCloseup, CaseId? caseId}) -> Future<PhotoOutcome>`; `DiagnosePhoto.usedAnywayWeight = 0.5`
  - `fd_inference`: `StaticModelRegistry(InstalledModel installed) implements ModelRegistry`
  - `fd_data`: `abstract final class DeviceIdentity { static Future<DeviceId> load(FasolDatabase db); }`
  - `fd_farmer_ui`: providers `caseEventStoreProvider`, `agronomyRulesProvider`, `modelRegistryProvider`, `deviceContextProvider`, `handleCaseCommandProvider`, `diagnosePhotoProvider`; `currentDiagnosisProvider` (`NotifierProvider<CurrentDiagnosis, PhotoDiagnosed?>`); `Routes.result = '/result'`; `DiagnoseScreen({required CapturedPhoto photo})`
  - Test harness: `FixedModel`, `confidentBlb`, `testModels([scores])`, `testBlbTreatment`, `testRules()`, `testDevice`

- [ ] **Step 1: Write the failing use-case tests** — `mobile/packages/fd_application/test/diagnosis/diagnose_photo_test.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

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

void main() {
  late InMemoryCaseEventStore store;
  late InMemoryProfileStore profiles;
  late DiagnosePhoto diagnosePhoto;

  setUp(() async {
    store = InMemoryCaseEventStore();
    profiles = InMemoryProfileStore();
    await profiles.saveActive(farmer);
    final ids = SequentialIds();
    final clock = FixedClock(DateTime.utc(2026, 9, 28, 8));
    final rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {pack: CaseRules(modelEligible: {EvidenceType.leafCloseup})},
    );
    final models = InMemoryModelRegistry(
      activeVersion: 'placeholder-0.1.0',
      installed: {
        'placeholder-0.1.0': InstalledModel(
          model: ScriptedModel('placeholder-0.1.0', {
            'bacterial_leaf_blight': 0.9,
            'brown_spot': 0.1,
          }),
          calibration: const Calibration(
            temperature: 1,
            defaultFloor: 0.5,
            verySureAt: 0.85,
            fairlySureAt: 0.65,
          ),
        ),
      },
    );
    diagnosePhoto = DiagnosePhoto(
      profiles: profiles,
      ids: ids,
      cases: HandleCaseCommand(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      ),
      diagnose: DiagnoseEvidence(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      ),
    );
  });

  test('the first photo opens a case on a silent new field and answers', () async {
    final outcome = await diagnosePhoto(imagePath: '/files/evidence/1.jpg');

    final diagnosed = outcome as PhotoDiagnosed;
    expect(diagnosed.result.top.problemId, 'bacterial_leaf_blight');
    expect(diagnosed.lessCertain, isFalse);
    final field = (await profiles.firstField(farmer.id))!;
    final events = await store.eventsFor(diagnosed.caseId);
    expect([for (final e in events) e.type], [
      CaseEventType.caseOpened,
      CaseEventType.evidenceAdded,
      CaseEventType.inferenceRecorded,
    ]);
    expect(
      const EventCodec().decode(events.first),
      CaseOpened(cropId: 'rice', unionId: 'fixture-union-1', fieldId: field.id),
    );
    expect(await store.pendingMedia(limit: 5), hasLength(1));
  });

  test('a second case reuses the same field', () async {
    await diagnosePhoto(imagePath: '/files/evidence/1.jpg');
    final field = (await profiles.firstField(farmer.id))!;

    final second = await diagnosePhoto(imagePath: '/files/evidence/2.jpg')
        as PhotoDiagnosed;

    final opened =
        const EventCodec().decode((await store.eventsFor(second.caseId)).first)
            as CaseOpened;
    expect(opened.fieldId, field.id);
  });

  test('a photo kept after a failed check is recorded and less certain', () async {
    final outcome = await diagnosePhoto(
      imagePath: '/files/evidence/1.jpg',
      qualityProblems: const [QualityProblem.blurry],
    ) as PhotoDiagnosed;

    expect(outcome.lessCertain, isTrue);
    expect([for (final e in await store.eventsFor(outcome.caseId)) e.type], [
      CaseEventType.caseOpened,
      CaseEventType.qualityCheckFailed,
      CaseEventType.evidenceAdded,
      CaseEventType.inferenceRecorded,
    ]);
  });

  test('another photo in the same case does not open it again', () async {
    final first = await diagnosePhoto(imagePath: '/files/evidence/1.jpg')
        as PhotoDiagnosed;

    await diagnosePhoto(imagePath: '/files/evidence/2.jpg', caseId: first.caseId);

    expect(
      [for (final e in await store.eventsFor(first.caseId)) e.type]
          .where((t) => t == CaseEventType.caseOpened),
      hasLength(1),
    );
  });

  test('no active profile, no diagnosis', () async {
    final empty = InMemoryProfileStore();
    final outcome = await DiagnosePhoto(
      profiles: empty,
      ids: SequentialIds(),
      cases: diagnosePhoto.cases,
      diagnose: diagnosePhoto.diagnose,
    )(imagePath: '/files/evidence/1.jpg');

    expect(outcome, isA<PhotoFailed>().having((f) => f.reason, 'reason', PhotoFailure.noProfile));
  });
}
```

Run: `cd mobile/packages/fd_application && fvm dart test test/diagnosis/diagnose_photo_test.dart`
Expected: compile error (`DiagnosePhoto` undefined).

- [ ] **Step 2: `DiagnosePhoto`** — `mobile/packages/fd_application/lib/src/diagnosis/use_cases/diagnose_photo.dart`

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../cases/use_cases/handle_case_command.dart';
import '../../profiles/ports/profile_store.dart';
import '../../shared/ports/id_generator.dart';
import 'diagnose_evidence.dart';

enum PhotoFailure {
  noProfile,
  contentPackMissing,
  modelPackMissing,
  notModelEligible,
  rejected,
}

sealed class PhotoOutcome {
  const PhotoOutcome();
}

final class PhotoDiagnosed extends PhotoOutcome {
  const PhotoDiagnosed({
    required this.caseId,
    required this.result,
    required this.lessCertain,
  });

  final CaseId caseId;
  final InferenceResult result;

  // The farmer kept a photo that failed the quality check (flows §5.2): the result
  // screen says so.
  final bool lessCertain;
}

final class PhotoFailed extends PhotoOutcome {
  const PhotoFailed(this.reason);

  final PhotoFailure reason;
}

// One photo, from the camera to an answer (flows §5.2–5.4).
final class DiagnosePhoto {
  const DiagnosePhoto({
    required this.profiles,
    required this.ids,
    required this.cases,
    required this.diagnose,
  });

  // A kept low-quality photo counts for half in DecisionPolicy's weighted mean. With one
  // photo per case (Phase 1) the answer is the same; the weight matters once the Phase 2
  // evidence loop combines photos.
  static const usedAnywayWeight = 0.5;

  final ProfileStore profiles;
  final IdGenerator ids;
  final HandleCaseCommand cases;
  final DiagnoseEvidence diagnose;

  Future<PhotoOutcome> call({
    required String imagePath,
    List<QualityProblem> qualityProblems = const [],
    EvidenceType evidenceType = EvidenceType.leafCloseup,
    CaseId? caseId,
  }) async {
    final profile = await profiles.activeProfile();
    if (profile == null) return const PhotoFailed(PhotoFailure.noProfile);

    final id = caseId ?? ids.newCaseId();
    if (caseId == null) {
      final field = await _field(profile);
      final opened = await cases(
        caseId: id,
        profileId: profile.id,
        command: OpenCase(
          cropId: profile.cropId,
          unionId: profile.unionId,
          fieldId: field.id,
        ),
      );
      switch (opened) {
        case CaseUpdated():
          break;
        case ContentPackMissing():
          return const PhotoFailed(PhotoFailure.contentPackMissing);
        case CaseCommandRejected():
          return const PhotoFailed(PhotoFailure.rejected);
      }
    }

    if (qualityProblems.isNotEmpty) {
      final recorded = await cases(
        caseId: id,
        profileId: profile.id,
        command: RecordQualityFailure(
          evidenceType: evidenceType,
          reasons: qualityProblems,
        ),
      );
      if (recorded is! CaseUpdated) {
        return const PhotoFailed(PhotoFailure.rejected);
      }
    }

    return switch (await diagnose(
      caseId: id,
      profileId: profile.id,
      imagePath: imagePath,
      evidenceType: evidenceType,
      qualityWeight: qualityProblems.isEmpty ? 1.0 : usedAnywayWeight,
    )) {
      Diagnosed(:final result) => PhotoDiagnosed(
        caseId: id,
        result: result,
        lessCertain: qualityProblems.isNotEmpty,
      ),
      EvidenceRecorded() => const PhotoFailed(PhotoFailure.notModelEligible),
      DiagnoseRejected() => const PhotoFailed(PhotoFailure.rejected),
      DiagnosisNeedsContentPack() => const PhotoFailed(
        PhotoFailure.contentPackMissing,
      ),
      DiagnosisNeedsModelPack() => const PhotoFailed(
        PhotoFailure.modelPackMissing,
      ),
    };
  }

  // The first diagnosis makes the profile's field, silently (flows §12).
  Future<FieldRecord> _field(FarmerProfile profile) async {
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
}
```

In `mobile/packages/fd_application/lib/fd_application.dart`, add `export 'src/diagnosis/use_cases/diagnose_photo.dart';`.

Run: `cd mobile/packages/fd_application && fvm dart test`
Expected: all pass, including the 5 new ones.

- [ ] **Step 3: The static model registry** — test first

`mobile/packages/fd_inference/test/static_model_registry_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

void main() {
  final installed = InstalledModel(
    model: PlaceholderModel(
      modelVersion: 'placeholder-0.1.0',
      script: const [
        ModelScores(modelVersion: 'placeholder-0.1.0', scores: {'healthy': 1}),
      ],
    ),
    calibration: const Calibration(
      temperature: 1,
      defaultFloor: 0.5,
      verySureAt: 0.85,
      fairlySureAt: 0.65,
    ),
  );

  test('serves its one model, and only for that version', () async {
    final registry = StaticModelRegistry(installed);

    expect(registry.activeVersion, 'placeholder-0.1.0');
    expect(await registry.forVersion('placeholder-0.1.0'), same(installed));
    expect(await registry.forVersion('rice-v1.0.0'), isNull);
  });
}
```

`mobile/packages/fd_inference/lib/src/static_model_registry.dart`:

```dart
import 'package:fd_application/fd_application.dart';

// One installed model pack (phase-1b decision P1b-13). The registry of real model packs,
// with shadow mode and rollback, arrives with model v1 (plan §7, Phase 4).
final class StaticModelRegistry implements ModelRegistry {
  StaticModelRegistry(this._installed);

  final InstalledModel _installed;

  @override
  String get activeVersion => _installed.model.modelVersion;

  @override
  Future<InstalledModel?> forVersion(String modelVersion) async =>
      modelVersion == activeVersion ? _installed : null;
}
```

In `mobile/packages/fd_inference/lib/fd_inference.dart`, add `export 'src/static_model_registry.dart';`.

Run: `cd mobile/packages/fd_inference && fvm dart test`
Expected: all pass.

- [ ] **Step 4: The device id** — test first

`mobile/packages/fd_data/test/db/device_identity_test.dart`:

```dart
import 'package:fd_data/fd_data.dart';
import 'package:test/test.dart';

void main() {
  test('made once, then kept', () async {
    final db = FasolDatabase.memory();
    addTearDown(db.close);

    final first = await DeviceIdentity.load(db);
    final again = await DeviceIdentity.load(db);

    expect(again, first);
    expect(first, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-7')));
  });

  test('each install gets its own', () async {
    final a = FasolDatabase.memory();
    final b = FasolDatabase.memory();
    addTearDown(a.close);
    addTearDown(b.close);

    expect(await DeviceIdentity.load(a), isNot(await DeviceIdentity.load(b)));
  });
}
```

`mobile/packages/fd_data/lib/src/db/device_identity.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:uuid/uuid.dart';

import 'fasol_database.dart';

// This install's device id: a UUIDv7 made on first launch and kept in meta (decision
// P1b-20). Events carry it from the first offline write, before enrolment (plan §4.3).
abstract final class DeviceIdentity {
  static Future<DeviceId> load(FasolDatabase db) async {
    await db.customStatement(
      "INSERT INTO meta (key, value) VALUES ('device_id', ?) ON CONFLICT (key) DO NOTHING",
      [const Uuid().v7()],
    );
    final row = await db
        .customSelect("SELECT value FROM meta WHERE key = 'device_id'")
        .getSingle();
    return DeviceId(row.read<String>('value'));
  }
}
```

In `mobile/packages/fd_data/lib/fd_data.dart`, add `export 'src/db/device_identity.dart';`.

Run: `cd mobile/packages/fd_data && fvm dart test test/db/device_identity_test.dart`
Expected: 2 tests pass.

- [ ] **Step 5: Providers and the result route** — in `fd_farmer_ui`

Append to `mobile/packages/fd_farmer_ui/lib/src/app/providers.dart`:

```dart
final caseEventStoreProvider = Provider<CaseEventStore>(
  (ref) => _unbound('CaseEventStore'),
);

final agronomyRulesProvider = Provider<AgronomyRules>(
  (ref) => _unbound('AgronomyRules'),
);

final modelRegistryProvider = Provider<ModelRegistry>(
  (ref) => _unbound('ModelRegistry'),
);

final deviceContextProvider = Provider<DeviceContext>(
  (ref) => _unbound('DeviceContext'),
);

final handleCaseCommandProvider = Provider(
  (ref) => HandleCaseCommand(
    store: ref.watch(caseEventStoreProvider),
    rules: ref.watch(agronomyRulesProvider),
    models: ref.watch(modelRegistryProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
    device: ref.watch(deviceContextProvider),
  ),
);

final diagnosePhotoProvider = Provider(
  (ref) => DiagnosePhoto(
    profiles: ref.watch(profileStoreProvider),
    ids: ref.watch(idGeneratorProvider),
    cases: ref.watch(handleCaseCommandProvider),
    diagnose: DiagnoseEvidence(
      store: ref.watch(caseEventStoreProvider),
      rules: ref.watch(agronomyRulesProvider),
      models: ref.watch(modelRegistryProvider),
      clock: ref.watch(clockProvider),
      ids: ref.watch(idGeneratorProvider),
      device: ref.watch(deviceContextProvider),
    ),
  ),
);
```

`mobile/packages/fd_farmer_ui/lib/features/diagnose/presentation/current_diagnosis.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The answer the result screen shows. In memory only: the case itself is in the event
// store, and khata (Phase 3) reads it back from there.
final currentDiagnosisProvider =
    NotifierProvider<CurrentDiagnosis, PhotoDiagnosed?>(CurrentDiagnosis.new);

class CurrentDiagnosis extends Notifier<PhotoDiagnosed?> {
  @override
  PhotoDiagnosed? build() => null;

  void set(PhotoDiagnosed diagnosis) => state = diagnosis;
}
```

In `mobile/packages/fd_farmer_ui/lib/src/app/router.dart`:
- add `static const result = '/result';` to `Routes`;
- import `../../features/diagnose/presentation/diagnose_screen.dart`;
- replace the placeholder `Routes.diagnose` route (Task 8) with:

```dart
      GoRoute(
        path: Routes.diagnose,
        builder: (_, state) => DiagnoseScreen(photo: state.extra! as CapturedPhoto),
      ),
      // Task 10 replaces this with the result screen.
      GoRoute(
        path: Routes.result,
        builder: (_, _) => const ComingSoonScreen(titleKey: UiKeys.resultLikely),
      ),
```

- [ ] **Step 6: Write the failing screen tests**

In `mobile/packages/fd_farmer_ui/test/support/harness.dart`, add these imports:

```dart
import 'package:fd_domain/fd_domain.dart';
```

append the model and rules fakes:

```dart
final class FixedModel implements DiagnosisModel {
  FixedModel(this.scores);

  final Map<String, double> scores;

  @override
  String get modelVersion => 'placeholder-0.1.0';

  @override
  Future<ModelScores> score(ModelInput input) async =>
      ModelScores(modelVersion: modelVersion, scores: scores);
}

const confidentBlb = {
  'bacterial_leaf_blight': 0.9,
  'brown_spot': 0.05,
  'tungro': 0.03,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};

ModelRegistry testModels([Map<String, double> scores = confidentBlb]) =>
    InMemoryModelRegistry(
      activeVersion: 'placeholder-0.1.0',
      installed: {
        'placeholder-0.1.0': InstalledModel(
          model: FixedModel(scores),
          calibration: const Calibration(
            temperature: 1,
            defaultFloor: 0.5,
            verySureAt: 0.85,
            fairlySureAt: 0.65,
          ),
        ),
      },
    );

final testBlbTreatment = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [
    TreatmentStep(key: 'treatment.blb.step.drain', kind: StepKind.free),
    TreatmentStep(key: 'treatment.blb.step.remove', kind: StepKind.free),
    TreatmentStep(
      key: 'treatment.blb.step.copper',
      kind: StepKind.purchase,
      requiresWorkerConfirmation: true,
    ),
  ],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  safetyKeys: const ['treatment.blb.safety.gloves'],
  actWithinKey: 'treatment.blb.act_within',
  followUpDays: 3,
);

AgronomyRules testRules() => FakeAgronomyRules(
  activeVersion: 'fixture-rice@0.1.0',
  packs: {
    'fixture-rice@0.1.0': CaseRules(
      modelEligible: {EvidenceType.leafCloseup},
      treatments: [testBlbTreatment],
    ),
  },
);

const testDevice = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
```

and replace `pumpApp` with this version, which keeps Task 8's parameters and adds the case-writing ones. A test that doesn't start at first run gets `testProfile` stored as well as injected, because `DiagnosePhoto` reads the store:

```dart
Future<void> pumpApp(
  WidgetTester tester, {
  FakeVoice? voice,
  FakeDialer? dialer,
  PackCopy? copy,
  bool firstRun = false,
  InMemoryProfileStore? profiles,
  SequentialIds? ids,
  InMemoryCaseEventStore? store,
  FakeCaptureCamera? camera,
  FakeEvidencePhotos? photos,
  FakeFrameCheck? frameCheck,
  MutableClock? clock,
  AgronomyRules? rules,
  ModelRegistry? models,
}) async {
  final profileStore = profiles ?? InMemoryProfileStore();
  if (!firstRun) await profileStore.saveActive(testProfile);
  final events = store ?? InMemoryCaseEventStore();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeCopyProvider.overrideWithValue(copy ?? testCopy()),
        voiceProvider.overrideWithValue(voice ?? FakeVoice()),
        dialerProvider.overrideWithValue(dialer ?? FakeDialer()),
        profileStoreProvider.overrideWithValue(profileStore),
        idGeneratorProvider.overrideWithValue(ids ?? SequentialIds()),
        initialProfileProvider.overrideWithValue(firstRun ? null : testProfile),
        mediaQueueProvider.overrideWithValue(events),
        captureCameraProvider.overrideWithValue(camera ?? FakeCaptureCamera()),
        evidencePhotosProvider.overrideWithValue(photos ?? FakeEvidencePhotos()),
        frameQualityCheckProvider.overrideWithValue(frameCheck ?? FakeFrameCheck()),
        clockProvider.overrideWithValue(clock ?? MutableClock()),
        caseEventStoreProvider.overrideWithValue(events),
        agronomyRulesProvider.overrideWithValue(rules ?? testRules()),
        modelRegistryProvider.overrideWithValue(models ?? testModels()),
        deviceContextProvider.overrideWithValue(testDevice),
      ],
      child: const FasolApp(),
    ),
  );
  await tester.pumpAndSettle();
}

// Opens a route the way the app does, from outside any screen.
Future<void> go(WidgetTester tester, String route, {Object? extra}) async {
  ProviderScope.containerOf(tester.element(find.byType(FasolApp)))
      .read(routerProvider)
      .push(route, extra: extra);
  await tester.pumpAndSettle();
}
```

`mobile/packages/fd_farmer_ui/test/features/diagnose_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);

void main() {
  testWidgets('a kept photo is diagnosed, written down, and the result opens', (
    tester,
  ) async {
    final store = InMemoryCaseEventStore();
    await pumpApp(tester, store: store);

    await go(tester, Routes.diagnose, extra: photo);

    expect(location(tester), Routes.result);
    expect([for (final e in store.all) e.type], [
      CaseEventType.caseOpened,
      CaseEventType.evidenceAdded,
      CaseEventType.inferenceRecorded,
    ]);
  });

  testWidgets('it says it is looking while the model runs', (tester) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);

    await go(tester, Routes.diagnose, extra: photo);

    expect(voice.said, contains(UiKeys.diagnoseLooking));
  });

  testWidgets('without a model pack it says so and offers a way on', (
    tester,
  ) async {
    await pumpApp(
      tester,
      models: InMemoryModelRegistry(
        activeVersion: 'placeholder-0.1.0',
        installed: const {},
      ),
    );

    await go(tester, Routes.diagnose, extra: photo);

    expect(location(tester), Routes.diagnose);
    expect(find.text(bn(UiKeys.diagnoseFailed)), findsWidgets);
    expect(find.text(bn(UiKeys.resultTryAgain)), findsOneWidget);
    expect(find.text(bn(UiKeys.resultAskPerson)), findsOneWidget);
  });
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test test/features/diagnose_test.dart`
Expected: compile error (`DiagnoseScreen` undefined).

- [ ] **Step 7: The diagnose screen** — `mobile/packages/fd_farmer_ui/lib/features/diagnose/presentation/diagnose_screen.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../capture/presentation/captured_photo.dart';
import 'current_diagnosis.dart';

class DiagnoseScreen extends ConsumerStatefulWidget {
  const DiagnoseScreen({super.key, required this.photo});

  final CapturedPhoto photo;

  @override
  ConsumerState<DiagnoseScreen> createState() => _DiagnoseScreenState();
}

class _DiagnoseScreenState extends ConsumerState<DiagnoseScreen>
    with SingleTickerProviderStateMixin {
  // On-device inference is under ~2 s (PRD §20): a determinate bar, not a spinner
  // (flows §15).
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final outcome = await ref.read(diagnosePhotoProvider)(
      imagePath: widget.photo.path,
      qualityProblems: widget.photo.problems,
    );
    if (!mounted) return;
    switch (outcome) {
      case PhotoDiagnosed():
        ref.read(currentDiagnosisProvider.notifier).set(outcome);
        context.pushReplacement(Routes.result);
      case PhotoFailed():
        setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return SpokenScreen(
        key: const ValueKey('failed'),
        lines: const [UiKeys.diagnoseFailed],
        body: ListView(
          children: [
            const SpokenText(UiKeys.diagnoseFailed, speakOnTap: true),
            const SizedBox(height: 24),
            BigButton(
              textKey: UiKeys.resultTryAgain,
              icon: Icons.photo_camera,
              onPressed: () => context.pushReplacement(Routes.capture),
            ),
            const SizedBox(height: 12),
            BigButton(
              textKey: UiKeys.resultAskPerson,
              icon: Icons.call,
              primary: false,
              onPressed: () => askAPerson(ref),
            ),
          ],
        ),
      );
    }
    return SpokenScreen(
      key: const ValueKey('looking'),
      lines: const [UiKeys.diagnoseLooking],
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SpokenText(UiKeys.diagnoseLooking),
          const SizedBox(height: 24),
          AnimatedBuilder(
            animation: _progress,
            builder: (_, _) =>
                LinearProgressIndicator(value: _progress.value, minHeight: 12),
          ),
        ],
      ),
    );
  }
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test && cd ../.. && fvm dart run tool/check_raw_strings.dart`
Expected: every test passes, including the 3 new ones; `check_raw_strings: OK`.

- [ ] **Step 8: The bundled model pack**

`mobile/apps/farmer_app/assets/models/placeholder/model.json`: the demo script (P1b-13). One entry per photo, cycling:

```json
{
  "model_version": "placeholder-0.1.0",
  "script": [
    { "scores": { "bacterial_leaf_blight": 0.9, "brown_spot": 0.05, "tungro": 0.03, "healthy": 0.01, "not_rice_leaf": 0.01 }, "observed_signs": [] },
    { "scores": { "bacterial_leaf_blight": 0.55, "brown_spot": 0.35, "tungro": 0.05, "healthy": 0.03, "not_rice_leaf": 0.02 }, "observed_signs": [] },
    { "scores": { "not_rice_leaf": 0.7, "bacterial_leaf_blight": 0.1, "brown_spot": 0.1, "tungro": 0.05, "healthy": 0.05 }, "observed_signs": [] },
    { "scores": { "brown_spot": 0.8, "bacterial_leaf_blight": 0.1, "tungro": 0.05, "healthy": 0.03, "not_rice_leaf": 0.02 }, "observed_signs": [] },
    { "scores": { "bacterial_leaf_blight": 0.3, "brown_spot": 0.28, "tungro": 0.22, "healthy": 0.12, "not_rice_leaf": 0.08 }, "observed_signs": [] }
  ]
}
```

`mobile/apps/farmer_app/assets/models/placeholder/calibration.json` (the shape `Calibration.fromJson` reads):

```json
{
  "temperature": 1.0,
  "default_floor": 0.5,
  "bands": { "very_sure": 0.85, "fairly_sure": 0.65 },
  "class_floors": {},
  "out_of_scope_id": "not_rice_leaf"
}
```

With these, the five photos give, in order:
1. BLB, very sure;
2. BLB, not fully sure, with brown spot as another possibility;
3. out of scope;
4. brown spot, fairly sure, with no pack treatment;
5. an abstain below the class floor.

`mobile/apps/farmer_app/lib/bootstrap/model_pack.dart`:

```dart
import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:flutter/services.dart';

// The bundled placeholder model pack (phase-1b decision P1b-13). Model v1 replaces it
// in Phase 4, with its calibration shipped in the same pack (plan §4.4).
Future<InstalledModel> loadPlaceholderModel(AssetBundle bundle) async {
  Future<Map<String, Object?>> json(String name) async =>
      jsonDecode(await bundle.loadString('assets/models/placeholder/$name'))
          as Map<String, Object?>;
  return InstalledModel(
    model: PlaceholderModel.fromJson(await json('model.json')),
    calibration: Calibration.fromJson(await json('calibration.json')),
  );
}
```

- [ ] **Step 9: Bind it all in the composition root**

In `mobile/apps/farmer_app/pubspec.yaml` (Task 8 already added `fd_inference`), add under `flutter: assets:`:

```yaml
    - assets/models/placeholder/
```

In `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`, add `import 'package:fd_application/fd_application.dart';`, `import 'package:fd_domain/fd_domain.dart';` and `import 'model_pack.dart';` (Task 8 already imports `fd_inference`). Task 8 already made `store`; after it, add:

```dart
  final device = DeviceContext(
    organizationId: const OrganizationId(AppConfig.organizationId),
    deviceId: await DeviceIdentity.load(db),
  );
  final models = StaticModelRegistry(await loadPlaceholderModel(rootBundle));
```

and add to `overrides`:

```dart
      caseEventStoreProvider.overrideWithValue(store),
      agronomyRulesProvider.overrideWithValue(PackAgronomyRules(shelf)),
      modelRegistryProvider.overrideWithValue(models),
      deviceContextProvider.overrideWithValue(device),
```

Run: `cd mobile && fvm flutter pub get && fvm dart run tool/check_layers.dart && cd apps/farmer_app && fvm flutter test && fvm flutter build apk --debug --flavor dev`
Expected: `check_layers: OK`; tests pass; the APK builds.

- [ ] **Step 10: Commit**

```bash
git add mobile/packages/fd_application mobile/packages/fd_inference mobile/packages/fd_data \
  mobile/packages/fd_farmer_ui mobile/apps/farmer_app
git commit -m "feat(app): diagnose a photo — the case opens on a silent field, and the placeholder model answers"
```

### Task 10: the result — an honest answer, a free-first plan, and "done" per step

The screen people live in (flows §5.7, §6; PRD §10.7–10.8). Phase 1's parts of the 12-part anatomy:
1. the diagnosis, with the band picture;
2. other possibilities, without numbers;
4. what the disease typically shows, labelled as typical (plan §3.2, "What I saw");
5. what was ruled out, and why;
6. the treatment steps in order, free first, each with a **done** tap (`action_taken`); a gated purchase step says "talk to your field worker first" and has no done tap until Phase 2's confirmation;
7. act within;
8. cost;
10. ask a person;
12. the quiet save confirmation.

The "do not" warning gets equal visual weight to the steps, and safety is spoken.

The screen reads the copy of **the pack the case opened with**, not the newest one (plan §3.2). Entering it records what the farmer was shown, in a new use case, `PresentResult`: `diagnosis_presented`, plus `treatment_issued` the first time. `PresentResult` then reads the case's treatment and done steps back from its events, so the screen never holds a rule.

On entry the screen speaks the answer, the plan, the warning, when to act, the cost and the save. The supporting sections (other possibilities, typical signs, ruled out) play when tapped, so the spoken part stays short enough to hear through.

Three answers get their own screen instead of a decorated normal one (P1b-11):
- **below the floor**: "I'm not sure", no ranked list;
- **out of scope**: "this doesn't look like a rice leaf";
- **healthy**: "the plant looks healthy".

Every one of them has "ask a person". dev and staging show the "test model" marker (P1b-13).

**Files:**
- Create:
  - `mobile/packages/fd_application/lib/src/cases/use_cases/present_result.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/result/presentation/{band,result_notifier,result_screen,diagnosis_view,other_answers}.dart`
- Modify:
  - `mobile/packages/fd_application/lib/fd_application.dart`
  - `mobile/packages/fd_farmer_ui/lib/src/app/{providers,router}.dart`, `mobile/packages/fd_farmer_ui/test/support/harness.dart`
  - `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`
- Test:
  - `mobile/packages/fd_application/test/cases/present_result_test.dart`
  - `mobile/packages/fd_farmer_ui/test/features/result_test.dart`

**Interfaces:**
- Consumes: `PresentDiagnosis`, `TakeAction`, `TreatmentTemplate`, `CaseDecider.replay` (Task 2); `Catalogue`, `PackCopy`, `ProblemCopy` (Task 3); `BandPicture`, `banglaDigits` (Task 4); `askAPerson` (Task 6); `currentDiagnosisProvider`, `PhotoDiagnosed`, `handleCaseCommandProvider`, the harness (Task 9).
- Produces:
  - `fd_application`: `PresentedResult({required TreatmentTemplate? treatment, required Set<String> doneSteps})`; `PresentResult({required HandleCaseCommand cases, required CaseEventStore store, EventCodec codec = const EventCodec()})` with `call({required CaseId caseId, required ProfileId profileId, required InferenceResult result}) -> Future<PresentedResult>`
  - `fd_farmer_ui`: `presentResultProvider`; `showTestModelMarkerProvider` (`bool`); `resultProvider` (`AsyncNotifierProvider<ResultNotifier, ResultState>`) with `markDone(String stepKey)`; `ResultScreen`; `int bandDots(ConfidenceBand)`, `String bandKey(ConfidenceBand)`; widget keys `ask-person`, `try-again`, `go-home`, `done-<step key>`, `done-mark-<step key>`
  - Test harness: `resultCopy()`, `tallScreen(tester)`, and `pumpApp(showTestModel:)`

- [ ] **Step 1: Write the failing use-case tests** — `mobile/packages/fd_application/test/cases/present_result_test.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const drain = 'treatment.blb.step.drain';

final blb = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [TreatmentStep(key: drain, kind: StepKind.free)],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  followUpDays: 3,
);

InferenceResult answer(
  String top,
  ConfidenceBand band, {
  AbstainReason? abstain,
}) => InferenceResult(
  modelVersion: 'placeholder-0.1.0',
  contentVersion: pack,
  candidates: [Candidate(top, 0.9)],
  band: band,
  abstainReason: abstain,
  observedSigns: const [],
  evidenceCount: 1,
);

void main() {
  late InMemoryCaseEventStore store;
  late HandleCaseCommand cases;
  late PresentResult present;

  setUp(() async {
    store = InMemoryCaseEventStore();
    cases = HandleCaseCommand(
      store: store,
      rules: FakeAgronomyRules(
        activeVersion: pack,
        packs: {pack: CaseRules(treatments: [blb])},
      ),
      models: InMemoryModelRegistry(
        activeVersion: 'placeholder-0.1.0',
        installed: const {},
      ),
      clock: FixedClock(DateTime.utc(2026, 9, 28, 8)),
      ids: SequentialIds(),
      device: const DeviceContext(
        organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
      ),
    );
    await cases(
      caseId: caseId,
      profileId: profileId,
      command: const OpenCase(cropId: 'rice', unionId: 'fixture-union-1'),
    );
    present = PresentResult(cases: cases, store: store);
  });

  test('records the answer and hands back the issued treatment', () async {
    final shown = await present(
      caseId: caseId,
      profileId: profileId,
      result: answer('bacterial_leaf_blight', ConfidenceBand.fairlySure),
    );

    expect(shown.treatment, blb);
    expect(shown.doneSteps, isEmpty);
    expect([for (final e in await store.eventsFor(caseId)) e.type], [
      CaseEventType.caseOpened,
      CaseEventType.diagnosisPresented,
      CaseEventType.treatmentIssued,
    ]);
  });

  test('an abstained answer is recorded without a problem, and no treatment', () async {
    final shown = await present(
      caseId: caseId,
      profileId: profileId,
      result: answer(
        'bacterial_leaf_blight',
        ConfidenceBand.dontKnow,
        abstain: AbstainReason.belowClassFloor,
      ),
    );

    expect(shown.treatment, isNull);
    final last = const EventCodec().decode((await store.eventsFor(caseId)).last);
    expect(last, const DiagnosisPresented(problemId: null, band: ConfidenceBand.dontKnow));
  });

  test('steps marked done come back when the result is shown again', () async {
    final confident = answer('bacterial_leaf_blight', ConfidenceBand.verySure);
    await present(caseId: caseId, profileId: profileId, result: confident);
    await cases(
      caseId: caseId,
      profileId: profileId,
      command: const TakeAction(stepKey: drain),
    );

    final again = await present(
      caseId: caseId,
      profileId: profileId,
      result: confident,
    );

    expect(again.doneSteps, {drain});
    expect(again.treatment, blb);
  });
}
```

Run: `cd mobile/packages/fd_application && fvm dart test test/cases/present_result_test.dart`
Expected: compile error (`PresentResult` undefined).

- [ ] **Step 2: `PresentResult`** — `mobile/packages/fd_application/lib/src/cases/use_cases/present_result.dart`

```dart
import 'package:fd_domain/fd_domain.dart';

import '../ports/case_event_store.dart';
import 'handle_case_command.dart';

final class PresentedResult {
  const PresentedResult({required this.treatment, required this.doneSteps});

  final TreatmentTemplate? treatment;
  final Set<String> doneSteps;
}

// Records what the farmer is shown (diagnosis_presented, and treatment_issued the first
// time), then reads the case's treatment and done steps back from its events
// (flows §5.7). An abstained answer is recorded without a problem: the farmer never
// sees a ranked list below the floor (PRD §10.6).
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
    await cases(
      caseId: caseId,
      profileId: profileId,
      command: PresentDiagnosis(
        problemId: result.abstain ? null : result.top.problemId,
        band: result.band,
      ),
    );
    final state = CaseDecider.replay([
      for (final e in await store.eventsFor(caseId)) codec.decode(e),
    ]);
    return PresentedResult(
      treatment: state.treatment,
      doneSteps: state.doneSteps,
    );
  }
}
```

In `mobile/packages/fd_application/lib/fd_application.dart`, add `export 'src/cases/use_cases/present_result.dart';`.

Run: `cd mobile/packages/fd_application && fvm dart test`
Expected: all pass, including the 3 new ones.

- [ ] **Step 3: Providers, the band mapping, and the route** — in `fd_farmer_ui`

Append to `mobile/packages/fd_farmer_ui/lib/src/app/providers.dart`:

```dart
final presentResultProvider = Provider(
  (ref) => PresentResult(
    cases: ref.watch(handleCaseCommandProvider),
    store: ref.watch(caseEventStoreProvider),
  ),
);

// dev and staging mark every result as coming from a test model (P1b-13).
final showTestModelMarkerProvider = Provider<bool>((ref) => false);
```

`mobile/packages/fd_farmer_ui/lib/features/result/presentation/band.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';

import '../../../src/app/ui_keys.dart';

// Confidence as a picture plus spoken words, never a number (PRD §10.6).
int bandDots(ConfidenceBand band) => switch (band) {
  ConfidenceBand.verySure => 4,
  ConfidenceBand.fairlySure => 3,
  ConfidenceBand.unsure => 2,
  ConfidenceBand.dontKnow => 0,
};

String bandKey(ConfidenceBand band) => switch (band) {
  ConfidenceBand.verySure => UiKeys.bandVerySure,
  ConfidenceBand.fairlySure => UiKeys.bandFairlySure,
  ConfidenceBand.unsure => UiKeys.bandUnsure,
  ConfidenceBand.dontKnow => UiKeys.bandDontKnow,
};
```

In `mobile/packages/fd_farmer_ui/lib/src/app/router.dart`, import `../../features/result/presentation/result_screen.dart` and replace the placeholder `Routes.result` route (Task 9) with:

```dart
      GoRoute(path: Routes.result, builder: (_, _) => const ResultScreen()),
```

- [ ] **Step 4: Harness support for result tests** — in `mobile/packages/fd_farmer_ui/test/support/harness.dart`

Add `import 'package:flutter/material.dart';`. In `pumpApp`:
- add the parameter `bool showTestModel = false`;
- add `final packCopy = copy ?? testCopy();` as the first line of the body;
- replace `activeCopyProvider.overrideWithValue(copy ?? testCopy()),` with:

```dart
        activeCopyProvider.overrideWithValue(packCopy),
        catalogueProvider.overrideWithValue(FakeCatalogue(packCopy)),
        showTestModelMarkerProvider.overrideWithValue(showTestModel),
```

Append:

```dart
// The fixture pack's BLB and brown-spot copy, as the result screen reads it.
PackCopy resultCopy() => testCopy(
  extraKeys: const [
    'problem.blb.name',
    'problem.blb.sign.margin',
    'problem.blb.ruled_out.brown_spot',
    'problem.brown_spot.name',
    'problem.brown_spot.sign.rings',
    'treatment.blb.step.drain',
    'treatment.blb.step.remove',
    'treatment.blb.step.copper',
    'treatment.blb.do_not.urea',
    'treatment.blb.safety.gloves',
    'treatment.blb.act_within',
  ],
  problems: {
    'bacterial_leaf_blight': ProblemCopy(
      problemId: 'bacterial_leaf_blight',
      nameKey: 'problem.blb.name',
      typicalSignsKeys: const ['problem.blb.sign.margin'],
      lookAlikes: const [
        LookAlike(
          problemId: 'brown_spot',
          whyKey: 'problem.blb.ruled_out.brown_spot',
        ),
      ],
    ),
    'brown_spot': ProblemCopy(
      problemId: 'brown_spot',
      nameKey: 'problem.brown_spot.name',
      typicalSignsKeys: const ['problem.brown_spot.sign.rings'],
      lookAlikes: const [],
    ),
  },
);

// Lays out the whole result list, so every section is on screen for finders.
void tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 5000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}
```

- [ ] **Step 5: Write the failing screen tests** — `mobile/packages/fd_farmer_ui/test/features/result_test.dart`

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const photo = CapturedPhoto(path: '/files/evidence/1.jpg', problems: []);
const drain = 'treatment.blb.step.drain';
const copper = 'treatment.blb.step.copper';

const lookAlike = {
  'bacterial_leaf_blight': 0.55,
  'brown_spot': 0.35,
  'tungro': 0.05,
  'healthy': 0.03,
  'not_rice_leaf': 0.02,
};
const belowFloor = {
  'bacterial_leaf_blight': 0.3,
  'brown_spot': 0.28,
  'tungro': 0.22,
  'healthy': 0.12,
  'not_rice_leaf': 0.08,
};
const notRice = {
  'not_rice_leaf': 0.7,
  'bacterial_leaf_blight': 0.1,
  'brown_spot': 0.1,
  'tungro': 0.05,
  'healthy': 0.05,
};
const healthy = {
  'healthy': 0.92,
  'bacterial_leaf_blight': 0.04,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'not_rice_leaf': 0.01,
};

void main() {
  late FakeVoice voice;
  late FakeDialer dialer;
  late InMemoryCaseEventStore store;

  setUp(() {
    voice = FakeVoice();
    dialer = FakeDialer();
    store = InMemoryCaseEventStore();
  });

  Future<void> diagnose(
    WidgetTester tester, {
    Map<String, double> scores = confidentBlb,
    bool showTestModel = false,
  }) async {
    tallScreen(tester);
    await pumpApp(
      tester,
      voice: voice,
      dialer: dialer,
      store: store,
      copy: resultCopy(),
      models: testModels(scores),
      showTestModel: showTestModel,
    );
    await go(tester, Routes.diagnose, extra: photo);
  }

  List<CaseEventType> types() => [for (final e in store.all) e.type];

  testWidgets('a confident answer is spoken with its plan, and saved', (
    tester,
  ) async {
    await diagnose(tester);

    expect(location(tester), Routes.result);
    expect(
      voice.said,
      containsAllInOrder([
        UiKeys.resultLikely,
        'problem.blb.name',
        UiKeys.bandVerySure,
        UiKeys.resultPlan,
        drain,
        UiKeys.resultDoNot,
        'treatment.blb.do_not.urea',
        'treatment.blb.act_within',
        UiKeys.resultCostPurchase,
        UiKeys.resultSaved,
      ]),
    );
    expect(find.byIcon(Icons.circle), findsNWidgets(4));
    expect(
      types(),
      containsAllInOrder([
        CaseEventType.diagnosisPresented,
        CaseEventType.treatmentIssued,
      ]),
    );
  });

  testWidgets('free steps have "done"; the gated purchase step names the worker', (
    tester,
  ) async {
    await diagnose(tester);

    expect(find.byKey(const Key('done-$drain')), findsOneWidget);
    expect(find.byKey(const Key('done-$copper')), findsNothing);
    expect(find.text(bn(UiKeys.resultAskWorkerFirst)), findsOneWidget);
  });

  testWidgets('"done" records action_taken and shows the step done', (
    tester,
  ) async {
    await diagnose(tester);

    await tester.tap(find.byKey(const Key('done-$drain')));
    await tester.pumpAndSettle();

    expect(types().last, CaseEventType.actionTaken);
    expect(find.byKey(const Key('done-mark-$drain')), findsOneWidget);
    expect(find.byKey(const Key('done-$drain')), findsNothing);
  });

  testWidgets('a look-alike is named as another possibility, with no numbers', (
    tester,
  ) async {
    await diagnose(tester, scores: lookAlike);

    expect(voice.said, contains(UiKeys.bandUnsure));
    expect(find.text(bn(UiKeys.resultAlsoMaybe)), findsOneWidget);
    expect(find.text(bn('problem.brown_spot.name')), findsWidgets);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('what was ruled out, and why, plays when tapped', (tester) async {
    await diagnose(tester);

    await tester.tap(find.text(bn('problem.blb.ruled_out.brown_spot')));

    expect(voice.said.last, 'problem.blb.ruled_out.brown_spot');
    expect(find.text(bn('problem.blb.sign.margin')), findsOneWidget);
  });

  testWidgets('below the floor: "not sure", no ranked list, a person to ask', (
    tester,
  ) async {
    await diagnose(tester, scores: belowFloor);

    expect(voice.said, contains(UiKeys.resultNotSure));
    expect(find.text(bn('problem.blb.name')), findsNothing);
    await tester.tap(find.byKey(const Key('ask-person')));
    expect(dialer.dialled, ['16123']);
    expect(types(), isNot(contains(CaseEventType.treatmentIssued)));
  });

  testWidgets('not a rice leaf: says so and offers another photo', (tester) async {
    await diagnose(tester, scores: notRice);

    expect(voice.said, contains(UiKeys.resultNotRice));
    await tester.tap(find.byKey(const Key('try-again')));
    await tester.pumpAndSettle();
    expect(location(tester), Routes.capture);
  });

  testWidgets('a healthy leaf gets no treatment, and still a person to ask', (
    tester,
  ) async {
    await diagnose(tester, scores: healthy);

    expect(voice.said, contains(UiKeys.resultHealthy));
    expect(find.byKey(const Key('ask-person')), findsOneWidget);
    expect(types(), isNot(contains(CaseEventType.treatmentIssued)));
  });

  testWidgets('"ask a person" is on the confident result too', (tester) async {
    await diagnose(tester);

    await tester.tap(find.byKey(const Key('ask-person')));

    expect(dialer.dialled, ['16123']);
  });

  testWidgets('dev and staging mark the answer as a test model', (tester) async {
    await diagnose(tester, showTestModel: true);

    expect(find.text(bn(UiKeys.testModel)), findsOneWidget);
  });
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test test/features/result_test.dart`
Expected: compile error (`ResultScreen` undefined).

- [ ] **Step 6: The state behind the screen** — `mobile/packages/fd_farmer_ui/lib/features/result/presentation/result_notifier.dart`

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/providers.dart';
import '../../diagnose/presentation/current_diagnosis.dart';

final class ResultState {
  const ResultState({
    required this.diagnosis,
    required this.copy,
    required this.treatment,
    required this.doneSteps,
  });

  final PhotoDiagnosed diagnosis;

  // The copy of the pack the case opened with (plan §3.2).
  final PackCopy copy;
  final TreatmentTemplate? treatment;
  final Set<String> doneSteps;

  ResultState withDone(String stepKey) => ResultState(
    diagnosis: diagnosis,
    copy: copy,
    treatment: treatment,
    doneSteps: {...doneSteps, stepKey},
  );
}

final resultProvider = AsyncNotifierProvider<ResultNotifier, ResultState>(
  ResultNotifier.new,
);

class ResultNotifier extends AsyncNotifier<ResultState> {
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
    return ResultState(
      diagnosis: diagnosis,
      copy: copy,
      treatment: shown.treatment,
      doneSteps: shown.doneSteps,
    );
  }

  Future<void> markDone(String stepKey) async {
    final current = state.requireValue;
    final outcome = await ref.read(handleCaseCommandProvider)(
      caseId: current.diagnosis.caseId,
      profileId: _profileId,
      command: TakeAction(stepKey: stepKey),
    );
    if (outcome is CaseUpdated) state = AsyncData(current.withDone(stepKey));
  }
}
```

- [ ] **Step 7: The screens**

`mobile/packages/fd_farmer_ui/lib/features/result/presentation/result_screen.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/copy_scope.dart';
import '../../../src/app/providers.dart';
import 'diagnosis_view.dart';
import 'other_answers.dart';
import 'result_notifier.dart';

// The model class for a healthy plant (plan §7), like Calibration's out-of-scope id.
const healthyProblemId = 'healthy';

class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(voiceProvider);
    return switch (ref.watch(resultProvider)) {
      AsyncData(value: final result) => CopyScope(
        copy: result.copy,
        voice: voice,
        child: _answer(result),
      ),
      // Nothing to show honestly: say so, and offer a person (P1b-11).
      AsyncError() => const NotSureView(),
      _ => const Scaffold(body: SizedBox.expand()),
    };
  }

  // Low confidence and out-of-scope replace the result screen; they don't decorate it
  // (flows §5.9–5.10).
  Widget _answer(ResultState result) {
    final inference = result.diagnosis.result;
    return switch (inference.abstainReason) {
      AbstainReason.outOfScope => const NotRiceView(),
      AbstainReason.belowClassFloor => const NotSureView(),
      null when inference.top.problemId == healthyProblemId =>
        const HealthyView(),
      null => switch (result.copy.problem(inference.top.problemId)) {
        final problem? => DiagnosisView(result: result, problem: problem),
        null => const NotSureView(),
      },
    };
  }
}
```

`mobile/packages/fd_farmer_ui/lib/features/result/presentation/other_answers.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// "I'm not sure what this is." No ranked list below the floor: a hedged wrong answer
// is still a wrong answer (flows §5.9).
class NotSureView extends ConsumerWidget {
  const NotSureView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultNotSure, UiKeys.resultSaved],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) const TestModelMarker(),
        const BandPicture(filled: 0, labelKey: UiKeys.bandDontKnow),
        const SizedBox(height: 16),
        SpokenText(
          UiKeys.resultNotSure,
          style: Theme.of(context).textTheme.headlineSmall,
          speakOnTap: true,
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: 12),
        BigButton(
          key: const Key('try-again'),
          textKey: UiKeys.resultTryAgain,
          icon: Icons.photo_camera,
          primary: false,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: 16),
        const SavedLine(),
      ],
    ),
  );
}

// "This doesn't look like a rice leaf." Never guess (flows §5.10).
class NotRiceView extends ConsumerWidget {
  const NotRiceView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultNotRice],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) const TestModelMarker(),
        SpokenText(
          UiKeys.resultNotRice,
          style: Theme.of(context).textTheme.headlineSmall,
          speakOnTap: true,
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('try-again'),
          textKey: UiKeys.resultTryAgain,
          icon: Icons.photo_camera,
          onPressed: () => context.pushReplacement(Routes.capture),
        ),
        const SizedBox(height: 12),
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

class HealthyView extends ConsumerWidget {
  const HealthyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultHealthy, UiKeys.resultSaved],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) const TestModelMarker(),
        const Icon(Icons.eco_outlined, size: 72),
        SpokenText(
          UiKeys.resultHealthy,
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
          speakOnTap: true,
        ),
        const SizedBox(height: 24),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          primary: false,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: 12),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          onPressed: () => context.go(Routes.home),
        ),
        const SizedBox(height: 16),
        const SavedLine(),
      ],
    ),
  );
}

class TestModelMarker extends StatelessWidget {
  const TestModelMarker({super.key});

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.tertiaryContainer,
    child: const Padding(
      padding: EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(Icons.science_outlined),
          SizedBox(width: 8),
          Expanded(child: SpokenText(UiKeys.testModel)),
        ],
      ),
    ),
  );
}

// "Written in your field's khata" (PRD §10.7, part 12): quiet, at the bottom.
class SavedLine extends StatelessWidget {
  const SavedLine({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Icon(Icons.check_circle_outline),
      SizedBox(width: 8),
      Expanded(child: SpokenText(UiKeys.resultSaved, speakOnTap: true)),
    ],
  );
}
```

`mobile/packages/fd_farmer_ui/lib/features/result/presentation/diagnosis_view.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';
import 'band.dart';
import 'other_answers.dart';
import 'result_notifier.dart';

// A candidate below this isn't worth naming as "it could also be" (flows §5.4).
const otherPossibilityFloor = 0.1;

class DiagnosisView extends ConsumerWidget {
  const DiagnosisView({super.key, required this.result, required this.problem});

  final ResultState result;
  final ProblemCopy problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inference = result.diagnosis.result;
    final copy = result.copy;
    final treatment = result.treatment;
    final others = [
      for (final c in inference.candidates.skip(1))
        if (c.score >= otherPossibilityFloor && copy.problem(c.problemId) != null)
          copy.problem(c.problemId)!,
    ].take(2).toList();
    final costKey = treatment == null
        ? null
        : treatment.needsPurchase
        ? UiKeys.resultCostPurchase
        : UiKeys.resultCostFree;

    return SpokenScreen(
      // The answer, the plan, the warning, when to act, the cost and the save. The
      // supporting sections play when tapped.
      lines: [
        UiKeys.resultLikely,
        problem.nameKey,
        bandKey(inference.band),
        if (result.diagnosis.lessCertain) UiKeys.resultLessCertain,
        if (treatment != null) ...[
          UiKeys.resultPlan,
          for (final step in treatment.steps) step.key,
          UiKeys.resultDoNot,
          ...treatment.doNotKeys,
          ?treatment.actWithinKey,
          ?costKey,
        ],
        UiKeys.resultSaved,
      ],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) const TestModelMarker(),
          const SpokenText(UiKeys.resultLikely, speakOnTap: true),
          SpokenText(
            problem.nameKey,
            style: Theme.of(context).textTheme.headlineMedium,
            speakOnTap: true,
          ),
          const SizedBox(height: 8),
          BandPicture(
            filled: bandDots(inference.band),
            labelKey: bandKey(inference.band),
          ),
          if (result.diagnosis.lessCertain) ...[
            const SizedBox(height: 8),
            const SpokenText(UiKeys.resultLessCertain, speakOnTap: true),
          ],
          if (others.isNotEmpty)
            _Section(
              titleKey: UiKeys.resultAlsoMaybe,
              children: [
                for (final other in others)
                  SpokenText(other.nameKey, speakOnTap: true),
              ],
            ),
          _Section(
            titleKey: UiKeys.resultTypicalSigns,
            children: [
              for (final key in problem.typicalSignsKeys)
                SpokenText(key, speakOnTap: true),
            ],
          ),
          if (problem.lookAlikes.isNotEmpty)
            _Section(
              titleKey: UiKeys.resultRuledOut,
              children: [
                for (final lookAlike in problem.lookAlikes) ...[
                  if (copy.problem(lookAlike.problemId) case final other?)
                    SpokenText(
                      other.nameKey,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      speakOnTap: true,
                    ),
                  SpokenText(lookAlike.whyKey, speakOnTap: true),
                ],
              ],
            ),
          if (treatment != null) ...[
            _Section(
              titleKey: UiKeys.resultPlan,
              children: [
                for (final (i, step) in treatment.steps.indexed)
                  _StepRow(
                    number: i + 1,
                    step: step,
                    done: result.doneSteps.contains(step.key),
                    onDone: () =>
                        ref.read(resultProvider.notifier).markDone(step.key),
                  ),
              ],
            ),
            // Equal visual weight to the steps: the common wrong instinct, named (PRD §10.8).
            _Section(
              titleKey: UiKeys.resultDoNot,
              warning: true,
              children: [
                for (final key in treatment.doNotKeys)
                  SpokenText(key, speakOnTap: true),
              ],
            ),
            if (treatment.safetyKeys.isNotEmpty)
              _Section(
                titleKey: UiKeys.resultSafety,
                children: [
                  for (final key in treatment.safetyKeys)
                    SpokenText(key, speakOnTap: true),
                ],
              ),
            if (treatment.actWithinKey case final key?)
              _Section(
                icon: Icons.schedule,
                children: [SpokenText(key, speakOnTap: true)],
              ),
            _Section(
              icon: Icons.payments_outlined,
              children: [SpokenText(costKey!, speakOnTap: true)],
            ),
          ],
          const SizedBox(height: 16),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: 16),
          const SavedLine(),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    this.titleKey,
    this.icon,
    this.warning = false,
    required this.children,
  });

  final String? titleKey;
  final IconData? icon;
  final bool warning;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: warning ? scheme.errorContainer : null,
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[Icon(icon), const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  if (titleKey case final key?)
                    SpokenText(
                      key,
                      style: Theme.of(context).textTheme.titleMedium,
                      speakOnTap: true,
                    ),
                  ...children,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.step,
    required this.done,
    required this.onDone,
  });

  final int number;
  final TreatmentStep step;
  final bool done;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CircleAvatar(radius: 16, child: Text(banglaDigits(number))),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SpokenText(step.key, speakOnTap: true),
            if (step.requiresWorkerConfirmation)
              const SpokenText(UiKeys.resultAskWorkerFirst, speakOnTap: true),
          ],
        ),
      ),
      // A gated purchase step waits for the field worker's confirmation (Phase 2).
      if (!step.requiresWorkerConfirmation)
        done
            ? Icon(Icons.check_circle, key: Key('done-mark-${step.key}'))
            : OutlinedButton(
                key: Key('done-${step.key}'),
                onPressed: onDone,
                child: const SpokenText(UiKeys.resultStepDone),
              ),
    ],
  );
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test && cd ../.. && fvm dart run tool/check_raw_strings.dart`
Expected: every test passes, including the 10 new ones; `check_raw_strings: OK`.

- [ ] **Step 8: dev and staging show the marker** — in `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`

Add to `overrides`:

```dart
      showTestModelMarkerProvider.overrideWithValue(AppConfig.showsTestModel),
```

Run: `cd mobile/apps/farmer_app && fvm flutter test && fvm flutter build apk --debug --flavor dev`
Expected: tests pass; the APK builds.

- [ ] **Step 9: Phone checkpoint — a full diagnosis in aeroplane mode**

```bash
adb uninstall dev.fasoldoctor.farmer_app.dev
make pack && cd mobile/apps/farmer_app && fvm flutter run --flavor dev
```

Turn on aeroplane mode, then:
- [ ] First run, Diagnose, a photo: the result speaks the name, the band, the plan, the "do not", when to act, the cost and "saved", all offline.
- [ ] The "test model" marker is on the result.
- [ ] "Done" on step 1 turns into a tick. The copper step has no "done", and says to talk to the field worker first.
- [ ] Tapping "ruled out" or a typical sign plays that line.
- [ ] "Ask a person" opens the dialer with 16123.
- [ ] Four more photos walk through the demo script: a look-alike ("not fully sure", brown spot named), "not a rice leaf", brown spot with no plan, and "I'm not sure" with no ranked list.
- [ ] Kill the app and reopen it: the events are still on disk:

```bash
adb exec-out run-as dev.fasoldoctor.farmer_app.dev cat files/fasol.sqlite > /tmp/fasol.sqlite
sqlite3 /tmp/fasol.sqlite "SELECT json_extract(envelope, '$.type') FROM case_events ORDER BY device_seq"
```

Expected, for the first photo: `case_opened, evidence_added, inference_recorded, diagnosis_presented, treatment_issued, action_taken`. (WAL: if the file looks empty, close the app first, or also pull `fasol.sqlite-wal`.)

- [ ] **Step 10: Commit**

```bash
git add mobile/packages/fd_application mobile/packages/fd_farmer_ui mobile/apps/farmer_app
git commit -m "feat(app): the result — honest answer, free-first plan with done taps, and the not-sure screens"
```

### Task 11: background sync, staff enrolment, and the backlog badge

The case now leaves the phone by itself. Phase 1a built every piece of one sync pass (`SyncNow`: push the outbox, upload photos over tus, pull), plus the device auth that signs refreshes with the device key. This task runs it where plan §3.2 says: **WorkManager** (P1b-2), with a network constraint, every 15 minutes, and soon after anything new is written. WorkManager runs it even when the app is swiped away, and never on a screen's thread.

The background isolate builds its own copy of the sync graph from the same database file. WAL and `busy_timeout` keep the two connections from failing on each other's short locks; S4's lock check still has to pass on real phones.

The Android halves Phase 1a left for 1b come in through `fd_platform`: the Keystore `DeviceKey`, and the `CredentialStore` sealed with a Keystore key. A staff-only "connect this phone" screen under Me takes the enrolment code (P1b-15). Home gets the calm backlog badge flows §15 asks for: hidden when nothing waits, and a tap says "some things are waiting to be sent".

**Files:**
- Create:
  - `mobile/packages/fd_application/lib/src/sync/ports/{sync_backlog,device_enrolment}.dart`, `…/sync/use_cases/connect_device.dart`
  - `mobile/packages/fd_port_contracts/lib/src/sync_backlog_contract.dart`
  - `mobile/packages/fd_data/lib/src/auth/device_enrolment_service.dart`
  - `mobile/packages/fd_farmer_ui/lib/src/platform/sync_trigger.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/shell/presentation/sync_status_badge.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/me/presentation/me_screen.dart`
  - `mobile/apps/farmer_app/lib/bootstrap/{platform_device_key,platform_credential_store,sync_graph,sync_scheduler}.dart`
- Modify:
  - `mobile/packages/fd_application/lib/{fd_application.dart, src/testing/in_memory.dart}`
  - `mobile/packages/fd_port_contracts/{lib/fd_port_contracts.dart, test/in_memory_contract_test.dart}`
  - `mobile/packages/fd_data/lib/{fd_data.dart, src/auth/credential_store.dart, src/db/drift_case_event_store.dart}`
  - `mobile/packages/fd_ui_kit/lib/src/spoken_screen.dart` (`actions`)
  - `mobile/packages/fd_farmer_ui/lib/{fd_farmer_ui.dart, src/app/providers.dart, src/app/router.dart}`
  - `mobile/packages/fd_farmer_ui/lib/features/{home/presentation/home_screen.dart, result/presentation/result_notifier.dart}`
  - `mobile/packages/fd_farmer_ui/test/support/harness.dart`
  - `mobile/apps/farmer_app/{pubspec.yaml, lib/bootstrap/config.dart, lib/bootstrap/bootstrap.dart}`
- Test:
  - `mobile/packages/fd_application/test/sync/connect_device_test.dart`
  - `mobile/packages/fd_data/test/auth/{device_enrolment_service,credential_store}_test.dart`, `mobile/packages/fd_data/test/db/drift_case_event_store_test.dart`
  - `mobile/packages/fd_ui_kit/test/spoken_screen_test.dart`
  - `mobile/packages/fd_farmer_ui/test/features/{me,sync_badge}_test.dart`
  - `mobile/apps/farmer_app/test/bootstrap/platform_credential_store_test.dart`

**Interfaces:**
- Consumes: `SyncNow`, `PushPendingEvents`, `UploadPendingMedia`, `ApplyPulledEvents`, `SyncFailure`; `SyncPushClient`, `SyncPullClient`, `TusClient`, `EnrolmentClient`, `EnrolmentRejected`, `AuthSession`, `AuthenticatedClient`, `DeviceKey`, `CredentialStore`, `DeviceTokens` (Phase 1a Tasks 7, 12, 13); `FdPlatform` (Task 5); `DeviceIdentity` (Task 9).
- Produces:
  - `fd_application`: `abstract interface class SyncBacklog { Future<int> waiting(); }`; `EnrolmentRefused(String reason)`; `abstract interface class DeviceEnrolment { Future<bool> isEnrolled(); Future<void> enrol(String code); }`; `sealed class ConnectOutcome` (`Connected`, `ConnectRefused(reason)`, `ConnectUnavailable(message)`); `ConnectDevice({required DeviceEnrolment enrolment})` with `call(String code)`; testing: `InMemoryCaseEventStore implements SyncBacklog`, `FakeDeviceEnrolment`
  - `fd_port_contracts`: `syncBacklogContract(String name, Future<BacklogUnderTest> Function() create, {dispose})`
  - `fd_data`: `DeviceTokens.toJson()`; `DeviceEnrolmentService({required EnrolmentClient client, required DeviceKey key, required CredentialStore store, required DeviceContext device, required String integrityToken}) implements DeviceEnrolment`; `DriftCaseEventStore implements SyncBacklog`
  - `fd_ui_kit`: `SpokenScreen({…, List<Widget> actions = const []})`
  - `fd_farmer_ui`: `abstract interface class SyncTrigger { void syncSoon(); }`; providers `syncBacklogProvider`, `deviceEnrolmentProvider`, `connectDeviceProvider`, `syncTriggerProvider`, `enrolmentCodeProvider` (`String`); `SyncStatusBadge`; `MeScreen`; widget keys `enrolment-code`, `connect`
  - `farmer_app`: `PlatformDeviceKey`, `PlatformCredentialStore` (secret `device_tokens`), `SyncGraph.open(FdPlatform)` with `run()` and `close()`, `WorkmanagerSyncScheduler implements SyncTrigger` with `start()`, the top-level `fasolBackgroundSync`; `AppConfig.integrityToken` (`--dart-define=FASOL_INTEGRITY_TOKEN`, default `local-dev`)

- [ ] **Step 1: The ports and `ConnectDevice`** — test first

`mobile/packages/fd_application/test/sync/connect_device_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:test/test.dart';

void main() {
  test('connects with the code as typed, minus spaces', () async {
    final enrolment = FakeDeviceEnrolment();

    final outcome = await ConnectDevice(enrolment: enrolment)(' ABC123 ');

    expect(outcome, isA<Connected>());
    expect(enrolment.codes, ['ABC123']);
    expect(await enrolment.isEnrolled(), isTrue);
  });

  test('a code the server refuses says why', () async {
    final outcome = await ConnectDevice(
      enrolment: FakeDeviceEnrolment(refuse: 'unknown enrolment code'),
    )('ABC123');

    expect(
      outcome,
      isA<ConnectRefused>().having((r) => r.reason, 'reason', 'unknown enrolment code'),
    );
  });

  test('no network is not a refusal', () async {
    final outcome = await ConnectDevice(
      enrolment: FakeDeviceEnrolment(offline: true),
    )('ABC123');

    expect(outcome, isA<ConnectUnavailable>());
  });

  test('an empty code never reaches the server', () async {
    final enrolment = FakeDeviceEnrolment();

    expect(await ConnectDevice(enrolment: enrolment)('   '), isA<ConnectRefused>());
    expect(enrolment.codes, isEmpty);
  });
}
```

Run: `cd mobile/packages/fd_application && fvm dart test test/sync/connect_device_test.dart`
Expected: compile error (`ConnectDevice` undefined).

`mobile/packages/fd_application/lib/src/sync/ports/sync_backlog.dart`:

```dart
// What's waiting to go: events the server hasn't accepted, plus photos not yet uploaded
// (flows §15: "visible, calm, non-urgent").
abstract interface class SyncBacklog {
  Future<int> waiting();
}
```

`mobile/packages/fd_application/lib/src/sync/ports/device_enrolment.dart`:

```dart
// The server refused the enrolment code.
final class EnrolmentRefused implements Exception {
  const EnrolmentRefused(this.reason);

  final String reason;

  @override
  String toString() => 'EnrolmentRefused($reason)';
}

// Enrolling this device with a BRAC enrolment code (plan §6.1). The app works fully
// offline before this; its events queue and sync after (plan §4.3).
abstract interface class DeviceEnrolment {
  Future<bool> isEnrolled();

  // Throws EnrolmentRefused when the server says no, SyncFailure when it can't be reached.
  Future<void> enrol(String code);
}
```

`mobile/packages/fd_application/lib/src/sync/use_cases/connect_device.dart`:

```dart
import '../ports/device_enrolment.dart';
import '../ports/sync_gateway.dart';

sealed class ConnectOutcome {
  const ConnectOutcome();
}

final class Connected extends ConnectOutcome {
  const Connected();
}

final class ConnectRefused extends ConnectOutcome {
  const ConnectRefused(this.reason);

  final String reason;
}

final class ConnectUnavailable extends ConnectOutcome {
  const ConnectUnavailable(this.message);

  final String message;
}

// The staff "connect this phone" step (phase-1b decision P1b-15).
final class ConnectDevice {
  const ConnectDevice({required this.enrolment});

  final DeviceEnrolment enrolment;

  Future<ConnectOutcome> call(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return const ConnectRefused('no code');
    try {
      await enrolment.enrol(trimmed);
      return const Connected();
    } on EnrolmentRefused catch (refused) {
      return ConnectRefused(refused.reason);
    } on SyncFailure catch (failure) {
      return ConnectUnavailable(failure.message);
    }
  }
}
```

In `mobile/packages/fd_application/lib/fd_application.dart`, add:

```dart
export 'src/sync/ports/device_enrolment.dart';
export 'src/sync/ports/sync_backlog.dart';
export 'src/sync/use_cases/connect_device.dart';
```

In `mobile/packages/fd_application/lib/src/testing/in_memory.dart`:
- add the imports `../sync/ports/device_enrolment.dart` and `../sync/ports/sync_backlog.dart`;
- add `SyncBacklog` to `InMemoryCaseEventStore`'s `implements` list, with:

```dart
  @override
  Future<int> waiting() async =>
      (await pending(limit: 1 << 30)).length +
      (await pendingMedia(limit: 1 << 30)).length;
```

- append:

```dart
final class FakeDeviceEnrolment implements DeviceEnrolment {
  FakeDeviceEnrolment({this.enrolled = false, this.refuse, this.offline = false});

  bool enrolled;
  final String? refuse;
  final bool offline;
  final codes = <String>[];

  @override
  Future<bool> isEnrolled() async => enrolled;

  @override
  Future<void> enrol(String code) async {
    codes.add(code);
    if (offline) throw const SyncFailure('offline');
    if (refuse case final reason?) throw EnrolmentRefused(reason);
    enrolled = true;
  }
}
```

Run: `cd mobile/packages/fd_application && fvm dart test`
Expected: all pass, including the 4 new ones.

- [ ] **Step 2: The backlog, against a shared contract**

`mobile/packages/fd_port_contracts/lib/src/sync_backlog_contract.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import 'case_event_store_contract.dart';

typedef BacklogUnderTest = ({
  CaseEventStore store,
  EventOutbox outbox,
  MediaQueue media,
  SyncBacklog backlog,
});

const _opened = CaseOpened(cropId: 'rice', unionId: 'u1');
const _leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);

void syncBacklogContract(
  String name,
  Future<BacklogUnderTest> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the SyncBacklog contract', () {
    late BacklogUnderTest s;

    setUp(() async => s = await create());
    if (dispose != null) tearDown(dispose);

    test('counts events and photos waiting; accepted and uploaded ones leave', () async {
      final [opened, leaf] = await s.store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _leaf, mediaPath: '/files/1.jpg'),
      ]);
      expect(await s.backlog.waiting(), 3);

      await s.outbox.markAccepted([
        AcceptedEvent(eventId: opened.eventId, serverSeq: 1, duplicate: false),
        AcceptedEvent(eventId: leaf.eventId, serverSeq: 2, duplicate: false),
      ]);
      expect(await s.backlog.waiting(), 1);

      await s.media.markUploaded(leaf.eventId);
      expect(await s.backlog.waiting(), 0);
    });

    test('a dead-lettered event is not waiting', () async {
      final [opened] = await s.store.append([contractDraft(contractCaseA, _opened)]);

      await s.outbox.deadLetter([
        RejectedEvent(eventId: opened.eventId, reason: 'forbidden', retryable: false),
      ]);

      expect(await s.backlog.waiting(), 0);
    });
  });
}
```

In `mobile/packages/fd_port_contracts/lib/fd_port_contracts.dart`, add `export 'src/sync_backlog_contract.dart';`. In `mobile/packages/fd_port_contracts/test/in_memory_contract_test.dart`, add:

```dart
  syncBacklogContract('InMemoryCaseEventStore', () async {
    final store = InMemoryCaseEventStore();
    return (store: store, outbox: store, media: store, backlog: store);
  });
```

In `mobile/packages/fd_data/test/db/drift_case_event_store_test.dart`, add inside `main()`:

```dart
  late FasolDatabase backlogDb;

  syncBacklogContract('DriftCaseEventStore', () async {
    backlogDb = FasolDatabase.memory();
    final store = DriftCaseEventStore(backlogDb);
    return (store: store, outbox: store, media: store, backlog: store);
  }, dispose: () => backlogDb.close());
```

Add `SyncBacklog` to `DriftCaseEventStore`'s `implements` list (`mobile/packages/fd_data/lib/src/db/drift_case_event_store.dart`), with:

```dart
  @override
  Future<int> waiting() async {
    final row = await _db
        .customSelect(
          'SELECT (SELECT count(*) FROM outbox) + '
          "(SELECT count(*) FROM media_uploads WHERE state = 'pending') AS waiting",
        )
        .getSingle();
    return row.read<int>('waiting');
  }
```

Run: `cd mobile/packages/fd_port_contracts && fvm dart test && cd ../fd_data && fvm dart test -x integration`
Expected: all pass; the backlog contract runs against both stores.

- [ ] **Step 3: Enrolment in `fd_data`** — tests first

`mobile/packages/fd_data/test/auth/credential_store_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:fd_data/fd_data.dart';
import 'package:test/test.dart';

void main() {
  test('a token pair survives a JSON round trip', () {
    final json =
        jsonDecode(
              File(
                '../../../contracts/fixtures/v1/token-response/valid/issued.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    final tokens = DeviceTokens.fromJson(json);

    final again = DeviceTokens.fromJson(tokens.toJson());

    expect(
      (again.organizationId, again.accessToken, again.refreshToken),
      (tokens.organizationId, tokens.accessToken, tokens.refreshToken),
    );
    expect(again.accessExpiresAt, tokens.accessExpiresAt);
    expect(again.refreshExpiresAt, tokens.refreshExpiresAt);
  });
}
```

`mobile/packages/fd_data/test/auth/device_enrolment_service_test.dart`:

```dart
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import '../support/ecdsa_p256_key.dart';

const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
final issued = File(
  '../../../contracts/fixtures/v1/token-response/valid/issued.json',
).readAsStringSync();

DeviceEnrolmentService service(MockClient http, CredentialStore store) =>
    DeviceEnrolmentService(
      client: EnrolmentClient(baseUrl: Uri.parse('http://api.test'), httpClient: http),
      key: EcdsaP256TestKey(),
      store: store,
      device: device,
      integrityToken: 'local-dev',
    );

void main() {
  test('enrolling stores the token pair; the device is then enrolled', () async {
    final store = InMemoryCredentialStore();
    final enrolment = service(MockClient((_) async => http.Response(issued, 200)), store);

    expect(await enrolment.isEnrolled(), isFalse);
    await enrolment.enrol('ABC123');

    expect(await enrolment.isEnrolled(), isTrue);
    expect(await store.read(), isNotNull);
  });

  test("the server's refusal becomes the port's EnrolmentRefused", () async {
    final store = InMemoryCredentialStore();
    final enrolment = service(
      MockClient((_) async => http.Response('{"detail": "unknown enrolment code"}', 403)),
      store,
    );

    await expectLater(
      enrolment.enrol('WRONG'),
      throwsA(isA<EnrolmentRefused>().having((e) => e.reason, 'reason', 'unknown enrolment code')),
    );
    expect(await store.read(), isNull);
  });
}
```

Run: `cd mobile/packages/fd_data && fvm dart test test/auth`
Expected: compile errors (`toJson`, `DeviceEnrolmentService` undefined).

In `mobile/packages/fd_data/lib/src/auth/credential_store.dart`, add to `DeviceTokens`:

```dart
  Map<String, Object?> toJson() => {
    'organization_id': organizationId,
    'access_token': accessToken,
    'access_expires_at': accessExpiresAt.toUtc().toIso8601String(),
    'refresh_token': refreshToken,
    'refresh_expires_at': refreshExpiresAt.toUtc().toIso8601String(),
  };
```

`mobile/packages/fd_data/lib/src/auth/device_enrolment_service.dart`:

```dart
import 'package:fd_application/fd_application.dart';

import 'credential_store.dart';
import 'device_key.dart';
import 'enrolment_client.dart';

// DeviceEnrolment over the enrolment client, the device key and the token store
// (plan §6.1). The server's refusal becomes the port's EnrolmentRefused.
final class DeviceEnrolmentService implements DeviceEnrolment {
  DeviceEnrolmentService({
    required this.client,
    required this.key,
    required this.store,
    required this.device,
    required this.integrityToken,
  });

  final EnrolmentClient client;
  final DeviceKey key;
  final CredentialStore store;
  final DeviceContext device;

  // Play Integrity is A7/A13's; until then only a local backend accepts 'local-dev'
  // (Phase 1a: enrolment fails closed elsewhere).
  final String integrityToken;

  @override
  Future<bool> isEnrolled() async => await store.read() != null;

  @override
  Future<void> enrol(String code) async {
    final DeviceTokens tokens;
    try {
      tokens = await client.enrol(
        device: device,
        key: key,
        enrolmentCode: code,
        integrityToken: integrityToken,
      );
    } on EnrolmentRejected catch (rejected) {
      throw EnrolmentRefused(rejected.reason);
    }
    await store.write(tokens);
  }
}
```

In `mobile/packages/fd_data/lib/fd_data.dart`, add `export 'src/auth/device_enrolment_service.dart';`.

Run: `cd mobile/packages/fd_data && fvm dart test -x integration`
Expected: all pass.

- [ ] **Step 4: Room for the badge in `SpokenScreen`** — in `fd_ui_kit`

In `mobile/packages/fd_ui_kit/test/spoken_screen_test.dart`, add:

```dart
  testWidgets('extra actions sit beside the repeat button', (tester) async {
    await tester.pumpWidget(
      harness(
        const SpokenScreen(
          lines: [],
          body: SizedBox(),
          actions: [Icon(Icons.cloud, key: Key('extra'))],
        ),
        voice: FakeVoice(),
      ),
    );

    expect(find.byKey(const Key('extra')), findsOneWidget);
    expect(find.byKey(const Key('repeat')), findsOneWidget);
  });
```

In `mobile/packages/fd_ui_kit/lib/src/spoken_screen.dart`, change the constructor to:

```dart
  const SpokenScreen({
    super.key,
    required this.lines,
    required this.body,
    this.actions = const [],
  });
```

add the field:

```dart
  // Status beside the repeat button, such as the sync badge.
  final List<Widget> actions;
```

and make `...widget.actions,` the first entry of the `AppBar`'s `actions`.

Run: `cd mobile/packages/fd_ui_kit && fvm flutter test`
Expected: all pass.

- [ ] **Step 5: The screen side** — in `fd_farmer_ui`

`mobile/packages/fd_farmer_ui/lib/src/platform/sync_trigger.dart`:

```dart
// Asks for a sync as soon as the network allows (plan §3.2). farmer_app binds WorkManager;
// the screen never waits for it.
abstract interface class SyncTrigger {
  void syncSoon();
}
```

Append to `mobile/packages/fd_farmer_ui/lib/src/app/providers.dart` (and import `../platform/sync_trigger.dart`):

```dart
final syncBacklogProvider = Provider<SyncBacklog>(
  (ref) => _unbound('SyncBacklog'),
);

final deviceEnrolmentProvider = Provider<DeviceEnrolment>(
  (ref) => _unbound('DeviceEnrolment'),
);

final connectDeviceProvider = Provider(
  (ref) => ConnectDevice(enrolment: ref.watch(deviceEnrolmentProvider)),
);

final syncTriggerProvider = Provider<SyncTrigger>(
  (ref) => _unbound('SyncTrigger'),
);

// dev builds may prefill the staff enrolment code (--dart-define, P1b-15).
final enrolmentCodeProvider = Provider<String>((ref) => '');
```

In `mobile/packages/fd_farmer_ui/lib/fd_farmer_ui.dart`, add `export 'src/platform/sync_trigger.dart';`.

In `mobile/packages/fd_farmer_ui/lib/features/result/presentation/result_notifier.dart`, ask for a sync once the result is written. In `build`, just before `return ResultState(`, add:

```dart
    ref.read(syncTriggerProvider).syncSoon();
```

and in `markDone`, change the last line to:

```dart
    if (outcome is CaseUpdated) {
      state = AsyncData(current.withDone(stepKey));
      ref.read(syncTriggerProvider).syncSoon();
    }
```

`mobile/packages/fd_farmer_ui/lib/features/shell/presentation/sync_status_badge.dart`:

```dart
import 'dart:async';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/providers.dart';

// The calm backlog marker (flows §15), refreshed while it's on screen.
class SyncStatusBadge extends ConsumerStatefulWidget {
  const SyncStatusBadge({super.key});

  @override
  ConsumerState<SyncStatusBadge> createState() => _SyncStatusBadgeState();
}

class _SyncStatusBadgeState extends ConsumerState<SyncStatusBadge> {
  static const refreshEvery = Duration(seconds: 15);

  Timer? _timer;
  var _waiting = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(refreshEvery, (_) => _load());
  }

  Future<void> _load() async {
    final waiting = await ref.read(syncBacklogProvider).waiting();
    if (mounted && waiting != _waiting) setState(() => _waiting = waiting);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SyncBadge(waiting: _waiting);
}
```

In `mobile/packages/fd_farmer_ui/lib/features/home/presentation/home_screen.dart`, import `../../shell/presentation/sync_status_badge.dart` and give the `SpokenScreen` `actions: const [SyncStatusBadge()],`.

`mobile/packages/fd_farmer_ui/lib/features/me/presentation/me_screen.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';

// Staff only: connect this phone to the server with a BRAC enrolment code
// (phase-1b decision P1b-15). Outside the farmer's core loop, so a text field is fine.
// The rest of Me (settings, profiles) is Phase 3.
class MeScreen extends ConsumerStatefulWidget {
  const MeScreen({super.key});

  @override
  ConsumerState<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends ConsumerState<MeScreen> {
  late final _code = TextEditingController(text: ref.read(enrolmentCodeProvider));
  bool? _enrolled;
  var _connecting = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    ref.read(deviceEnrolmentProvider).isEnrolled().then((enrolled) {
      if (mounted) setState(() => _enrolled = enrolled);
    });
  }

  Future<void> _connect() async {
    setState(() {
      _connecting = true;
      _failed = false;
    });
    final outcome = await ref.read(connectDeviceProvider)(_code.text);
    if (!mounted) return;
    setState(() {
      _connecting = false;
      _enrolled = outcome is Connected;
      _failed = outcome is! Connected;
    });
    if (outcome is Connected) {
      ref.read(syncTriggerProvider).syncSoon();
    } else {
      final scope = SpokenScope.of(context);
      scope.voice.say(scope.line(UiKeys.meConnectFailed));
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enrolled = _enrolled;
    if (enrolled == null) return const Scaffold(body: SizedBox.expand());
    if (enrolled) {
      return const SpokenScreen(
        key: ValueKey('connected'),
        lines: [UiKeys.meConnected],
        body: Row(
          children: [
            Icon(Icons.verified_outlined, size: 40),
            SizedBox(width: 12),
            Expanded(child: SpokenText(UiKeys.meConnected)),
          ],
        ),
      );
    }
    return SpokenScreen(
      key: const ValueKey('connect'),
      lines: const [UiKeys.meConnect],
      body: ListView(
        children: [
          SpokenText(
            UiKeys.meConnect,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          const SpokenText(UiKeys.meCode, speakOnTap: true),
          TextField(
            key: const Key('enrolment-code'),
            controller: _code,
            autocorrect: false,
            enableSuggestions: false,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          BigButton(
            key: const Key('connect'),
            textKey: _connecting ? UiKeys.meConnecting : UiKeys.meConnect,
            icon: Icons.link,
            onPressed: _connecting ? null : _connect,
          ),
          if (_failed) ...[
            const SizedBox(height: 12),
            const SpokenText(UiKeys.meConnectFailed, speakOnTap: true),
          ],
        ],
      ),
    );
  }
}
```

In `mobile/packages/fd_farmer_ui/lib/src/app/router.dart`, import `../../features/me/presentation/me_screen.dart` and replace the Me branch's builder with `(_, _) => const MeScreen()`.

- [ ] **Step 6: Write the failing screen tests**

In `mobile/packages/fd_farmer_ui/test/support/harness.dart`, append:

```dart
final class FakeSyncTrigger implements SyncTrigger {
  var calls = 0;

  @override
  void syncSoon() => calls++;
}
```

In `pumpApp`, add the parameters `FakeDeviceEnrolment? enrolment`, `FakeSyncTrigger? syncTrigger` and `String enrolmentCode = ''`, and add to `overrides` (the event store is already `events`):

```dart
        syncBacklogProvider.overrideWithValue(events),
        deviceEnrolmentProvider.overrideWithValue(enrolment ?? FakeDeviceEnrolment()),
        syncTriggerProvider.overrideWithValue(syncTrigger ?? FakeSyncTrigger()),
        enrolmentCodeProvider.overrideWithValue(enrolmentCode),
```

`mobile/packages/fd_farmer_ui/test/features/me_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> openMe(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('tab-me')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an enrolled phone says it is connected', (tester) async {
    await pumpApp(tester, enrolment: FakeDeviceEnrolment(enrolled: true));
    await openMe(tester);

    expect(find.text(bn(UiKeys.meConnected)), findsOneWidget);
    expect(find.byKey(const Key('enrolment-code')), findsNothing);
  });

  testWidgets('staff connect the phone with a code, and a sync is asked for', (
    tester,
  ) async {
    final enrolment = FakeDeviceEnrolment();
    final trigger = FakeSyncTrigger();
    await pumpApp(tester, enrolment: enrolment, syncTrigger: trigger);
    await openMe(tester);

    await tester.enterText(find.byKey(const Key('enrolment-code')), ' ABC123 ');
    await tester.tap(find.byKey(const Key('connect')));
    await tester.pumpAndSettle();

    expect(enrolment.codes, ['ABC123']);
    expect(find.text(bn(UiKeys.meConnected)), findsOneWidget);
    expect(trigger.calls, 1);
  });

  testWidgets('a refused code says so, and the form stays', (tester) async {
    final voice = FakeVoice();
    await pumpApp(
      tester,
      voice: voice,
      enrolment: FakeDeviceEnrolment(refuse: 'unknown enrolment code'),
    );
    await openMe(tester);

    await tester.enterText(find.byKey(const Key('enrolment-code')), 'WRONG');
    await tester.tap(find.byKey(const Key('connect')));
    await tester.pumpAndSettle();

    expect(voice.said.last, UiKeys.meConnectFailed);
    expect(find.byKey(const Key('enrolment-code')), findsOneWidget);
  });

  testWidgets('a dev build can prefill the code', (tester) async {
    await pumpApp(tester, enrolmentCode: 'DEV-CODE');
    await openMe(tester);

    expect(
      tester.widget<TextField>(find.byKey(const Key('enrolment-code'))).controller!.text,
      'DEV-CODE',
    );
  });
}
```

`mobile/packages/fd_farmer_ui/test/features/sync_badge_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_farmer_ui/features/capture/presentation/captured_photo.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  testWidgets('nothing waiting: no badge', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const Key('sync-badge')), findsNothing);
  });

  testWidgets('after a diagnosis Home shows what waits, and a sync is asked for', (
    tester,
  ) async {
    final store = InMemoryCaseEventStore();
    final trigger = FakeSyncTrigger();
    tallScreen(tester);
    await pumpApp(tester, store: store, copy: resultCopy(), syncTrigger: trigger);

    await go(
      tester,
      Routes.diagnose,
      extra: const CapturedPhoto(path: '/files/evidence/1.jpg', problems: []),
    );
    expect(trigger.calls, 1);

    ProviderScope.containerOf(
      tester.element(find.byType(FasolApp)),
    ).read(routerProvider).go(Routes.home);
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();

    // Five events (opened, evidence, inference, presented, treatment) and one photo.
    expect(find.text('৬'), findsOneWidget);
  });
}
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test && cd ../.. && fvm dart run tool/check_raw_strings.dart`
Expected: every test passes, including the 6 new ones; `check_raw_strings: OK`.

- [ ] **Step 7: The Android halves of device auth** — `farmer_app`, test first

`mobile/apps/farmer_app/test/bootstrap/platform_credential_store_test.dart`:

```dart
import 'dart:typed_data';

import 'package:farmer_app/bootstrap/platform_credential_store.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the token pair round-trips through the sealed secret', () async {
    final secrets = <String, Uint8List>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(FdPlatform.channelName), (
          call,
        ) async {
          final args = (call.arguments as Map).cast<String, Object?>();
          return switch (call.method) {
            'readSecret' => secrets[args['name']],
            'writeSecret' => secrets[args['name']! as String] = args['bytes']! as Uint8List,
            'deleteSecret' => secrets.remove(args['name']),
            _ => null,
          };
        });
    final store = PlatformCredentialStore(FdPlatform());
    final tokens = DeviceTokens(
      organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
      accessToken: 'access',
      accessExpiresAt: DateTime.utc(2026, 9, 28, 9),
      refreshToken: 'refresh',
      refreshExpiresAt: DateTime.utc(2026, 12, 27),
    );

    expect(await store.read(), isNull);
    await store.write(tokens);
    expect((await store.read())!.refreshToken, 'refresh');
    expect(secrets.keys, ['device_tokens']);
    await store.clear();
    expect(await store.read(), isNull);
  });
}
```

`mobile/apps/farmer_app/lib/bootstrap/platform_credential_store.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_data/fd_data.dart';
import 'package:fd_platform/fd_platform.dart';

// The device's token pair, sealed with a Keystore key (Phase 1a Task 13 left this half
// for 1b).
final class PlatformCredentialStore implements CredentialStore {
  PlatformCredentialStore(this._platform);

  static const _name = 'device_tokens';

  final FdPlatform _platform;

  @override
  Future<DeviceTokens?> read() async {
    final bytes = await _platform.readSecret(_name);
    if (bytes == null) return null;
    return DeviceTokens.fromJson(
      jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
    );
  }

  @override
  Future<void> write(DeviceTokens tokens) => _platform.writeSecret(
    _name,
    Uint8List.fromList(utf8.encode(jsonEncode(tokens.toJson()))),
  );

  @override
  Future<void> clear() => _platform.deleteSecret(_name);
}
```

`mobile/apps/farmer_app/lib/bootstrap/platform_device_key.dart`:

```dart
import 'dart:typed_data';

import 'package:fd_data/fd_data.dart';
import 'package:fd_platform/fd_platform.dart';

// The enrolment key in the Android Keystore (decision P1a-2); it never leaves it.
final class PlatformDeviceKey implements DeviceKey {
  PlatformDeviceKey(this._platform);

  final FdPlatform _platform;

  @override
  Future<Uint8List> publicKeyDer() => _platform.devicePublicKey();

  @override
  Future<Uint8List> sign(Uint8List message) => _platform.deviceSign(message);
}
```

Run: `cd mobile/apps/farmer_app && fvm flutter test test/bootstrap`
Expected: 1 test passes.

- [ ] **Step 8: The sync graph and WorkManager**

In `mobile/apps/farmer_app/pubspec.yaml`, add under `dependencies:`:

```yaml
  http: ^1.6.0
  workmanager: 0.10.10
```

In `mobile/apps/farmer_app/lib/bootstrap/config.dart`, add:

```dart
  // Play Integrity waits for A7/A13; a local backend accepts this fixed token, every
  // other environment refuses enrolment (Phase 1a: fail closed).
  static const integrityToken = String.fromEnvironment(
    'FASOL_INTEGRITY_TOKEN',
    defaultValue: 'local-dev',
  );
```

`mobile/apps/farmer_app/lib/bootstrap/sync_graph.dart`:

```dart
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'platform_credential_store.dart';
import 'platform_device_key.dart';

// One sync pass's graph, built in WorkManager's background isolate (P1b-2). It opens the
// same database file as the app; WAL and busy_timeout keep either side from failing on
// the other's short locks (plan §3.2, spike S4).
final class SyncGraph {
  SyncGraph._(this._db, this._credentials, this._http, this._syncNow);

  static Future<SyncGraph> open(FdPlatform platform) async {
    final db = FasolDatabase.file(File('${await platform.filesDir()}/fasol.sqlite'));
    final store = DriftCaseEventStore(db);
    final device = DeviceContext(
      organizationId: const OrganizationId(AppConfig.organizationId),
      deviceId: await DeviceIdentity.load(db),
    );
    final credentials = PlatformCredentialStore(platform);
    final raw = http.Client();
    final api = Uri.parse(AppConfig.apiUrl);
    final authed = AuthenticatedClient(
      raw,
      AuthSession(
        baseUrl: api,
        httpClient: raw,
        store: credentials,
        key: PlatformDeviceKey(platform),
      ),
    );
    return SyncGraph._(
      db,
      credentials,
      raw,
      SyncNow(
        push: PushPendingEvents(
          outbox: store,
          gateway: SyncPushClient(baseUrl: api, httpClient: authed, authHeaders: const {}),
          device: device,
        ),
        upload: UploadPendingMedia(
          queue: store,
          gateway: TusClient(endpoint: Uri.parse(AppConfig.tusUrl), httpClient: authed),
        ),
        pull: ApplyPulledEvents(
          gateway: SyncPullClient(baseUrl: api, httpClient: authed),
          store: store,
        ),
      ),
    );
  }

  final FasolDatabase _db;
  final CredentialStore _credentials;
  final http.Client _http;
  final SyncNow _syncNow;

  // One pass, once the device is enrolled. Before that, events wait (plan §4.3).
  Future<SyncReport?> run() async =>
      await _credentials.read() == null ? null : _syncNow();

  Future<void> close() async {
    _http.close();
    await _db.close();
  }
}
```

`mobile/apps/farmer_app/lib/bootstrap/sync_scheduler.dart`:

```dart
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import 'sync_graph.dart';

const _syncTask = 'fasol-sync';

// WorkManager's entry point: its own isolate and engine, where GeneratedPluginRegistrant
// has registered fd_platform too (P1b-3). Top-level and kept by the compiler.
@pragma('vm:entry-point')
void fasolBackgroundSync() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    final graph = await SyncGraph.open(FdPlatform());
    try {
      await graph.run();
    } finally {
      await graph.close();
    }
    // A pass that stopped early left its work in the stores; the next run carries on.
    return true;
  });
}

// Sync is never a gate (plan global constraints). WorkManager runs it when the network is
// there: every 15 minutes, and soon after something new is written.
final class WorkmanagerSyncScheduler implements SyncTrigger {
  static const _periodic = 'fasol-sync-periodic';
  static const _soon = 'fasol-sync-soon';

  Future<void> start() async {
    await Workmanager().initialize(fasolBackgroundSync);
    await Workmanager().registerPeriodicTask(
      _periodic,
      _syncTask,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
    syncSoon();
  }

  // Several asks while one run waits for the network collapse into that run.
  @override
  void syncSoon() {
    Workmanager().registerOneOffTask(
      _soon,
      _syncTask,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
  }
}
```

In `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`, add `import 'package:http/http.dart' as http;`, `import 'platform_credential_store.dart';`, `import 'platform_device_key.dart';` and `import 'sync_scheduler.dart';`. After `device` is made (Task 9), add:

```dart
  final enrolment = DeviceEnrolmentService(
    client: EnrolmentClient(baseUrl: Uri.parse(AppConfig.apiUrl), httpClient: http.Client()),
    key: PlatformDeviceKey(platform),
    store: PlatformCredentialStore(platform),
    device: device,
    integrityToken: AppConfig.integrityToken,
  );
  final scheduler = WorkmanagerSyncScheduler();
  await scheduler.start();
```

and add to `overrides`:

```dart
      syncBacklogProvider.overrideWithValue(store),
      deviceEnrolmentProvider.overrideWithValue(enrolment),
      syncTriggerProvider.overrideWithValue(scheduler),
      enrolmentCodeProvider.overrideWithValue(AppConfig.enrolmentCode),
```

Run: `cd mobile && fvm flutter pub get && fvm dart run tool/check_layers.dart && cd apps/farmer_app && fvm flutter test && fvm flutter build apk --debug --flavor dev`
Expected: `check_layers: OK`; tests pass; the APK builds.

- [ ] **Step 9: Phone checkpoint — the case syncs by itself** (laptop backend over Wi-Fi)

On the laptop:

```bash
make up && make migrate
cd backend && uv run uvicorn fasol_api.main:app --host 0.0.0.0 --port 8000   # reachable from the phone
make enrolment-code ORG=01920000-0000-7000-8000-0000000000a1                  # prints a code
ipconfig getifaddr en0                                                        # the laptop's LAN IP
```

On the phone (same Wi-Fi):

```bash
adb uninstall dev.fasoldoctor.farmer_app.dev
cd mobile/apps/farmer_app && fvm flutter run --flavor dev \
  --dart-define=FASOL_API_URL=http://<laptop-ip>:8000 \
  --dart-define=FASOL_TUS_URL=http://<laptop-ip>:1080/v1/media/ \
  --dart-define=FASOL_ENROLMENT_CODE=<code>
```

- [ ] Me → "connect this phone" (the code is prefilled) → "this phone is connected".
- [ ] Aeroplane mode on. Diagnose twice. Home shows a badge with a Bangla count; tapping it says things are waiting to be sent.
- [ ] Aeroplane mode off. Within a few minutes the badge goes. The backend log shows `POST /v1/sync/push` 200s, and tusd logs the photo uploads.
- [ ] Aeroplane mode on, diagnose, swipe the app away, aeroplane mode off, wait five minutes, reopen: no badge. WorkManager ran without the app. This is a smoke test on the S23; S4's 20-trial matrix still needs the battery-killer phone (A6).

- [ ] **Step 10: Commit**

```bash
git add mobile/packages/fd_application mobile/packages/fd_port_contracts mobile/packages/fd_data \
  mobile/packages/fd_ui_kit mobile/packages/fd_farmer_ui mobile/apps/farmer_app
git commit -m "feat(app): WorkManager sync, Keystore device auth, staff enrolment and the backlog badge"
```

### Task 12: crash reporting, the timing that matters, and a signed release build

Two things the week-6 internal-track release needs that no screen shows:
- **Observability from day one** (plan §9, PRD §20). Phase 1 reports crashes to Sentry and times each photo from "kept" to "answered", warning when it's over the ~2 s budget. Sentry buffers events offline and sends them later. The rest of the day-one metrics (outbox age, dead-letter count, abstention rate …) are buffered on the device and synced from Phase 2. That is a deliberate deviation, listed at the end of this plan.
- **A signed release build** (plan §5.4, §9 `mobile-release`). A tag `app-vX.Y.Z` on `main` builds an AAB for the staging flavor, signed with the upload key from the protected `release` environment. The versionCode comes from CI, one monotonic sequence. CI checks the download size on a low-end arm64 phone against S3's 40 MB and checks 16 KB page alignment on every native library, then attaches the AAB to a GitHub release.

Uploading to Play's internal track stays owner-run until the Play organisation account exists (A7). The prod flavor isn't built until A11 fixes the final applicationId (P1b-19).

**Files:**
- Create:
  - `mobile/packages/fd_farmer_ui/lib/src/platform/telemetry.dart`
  - `mobile/apps/farmer_app/lib/bootstrap/sentry_telemetry.dart`
  - `mobile/tool/device-specs/lowend-arm64.json`
- Modify:
  - `mobile/packages/fd_farmer_ui/{lib/fd_farmer_ui.dart, lib/src/app/providers.dart, lib/features/diagnose/presentation/diagnose_screen.dart, test/support/harness.dart}`
  - `mobile/apps/farmer_app/{pubspec.yaml, lib/main.dart, lib/bootstrap/bootstrap.dart}`
  - `mobile/apps/farmer_app/android/app/build.gradle.kts` (upload signing)
  - `.github/workflows/ci.yml` (tag trigger, `mobile-release` job)
- Test: `mobile/packages/fd_farmer_ui/test/features/diagnose_test.dart`

**Interfaces:**
- Consumes: `DiagnoseScreen` (Task 9); `AppConfig` (Task 6).
- Produces:
  - `fd_farmer_ui`: `abstract interface class Telemetry { void photoToAnswer(Duration elapsed); }`; `NoTelemetry`; `telemetryProvider` (defaults to `NoTelemetry`)
  - `farmer_app`: `SentryTelemetry`; Sentry initialised when `--dart-define=FASOL_SENTRY_DSN` is set
  - Gradle: release builds sign with the upload key when `FASOL_UPLOAD_KEYSTORE` is set (and with the debug key otherwise, for local release runs)
  - CI: tag `app-v*` → job `mobile-release` → a GitHub release carrying `app-staging-release.aab`
  - Owner-set, in the `release` environment:
    - **secrets:** `FASOL_UPLOAD_KEYSTORE_B64`, `FASOL_UPLOAD_STORE_PASS`, `FASOL_UPLOAD_KEY_PASS`;
    - **variables:** `FASOL_UPLOAD_KEY_ALIAS`, `STAGING_API_URL`, `STAGING_TUS_URL`, `FASOL_ORG_ID`, `SENTRY_DSN_STAGING`, `PACK_PUBLIC_KEY_STAGING` (Task 14), `BUNDLETOOL_SHA256`.

- [ ] **Step 1: Write the failing timing test**

In `mobile/packages/fd_farmer_ui/test/support/harness.dart`, append:

```dart
final class FakeTelemetry implements Telemetry {
  final times = <Duration>[];

  @override
  void photoToAnswer(Duration elapsed) => times.add(elapsed);
}
```

In `pumpApp`, add the parameter `FakeTelemetry? telemetry`, and add to `overrides`:

```dart
        if (telemetry != null) telemetryProvider.overrideWithValue(telemetry),
```

In `mobile/packages/fd_farmer_ui/test/features/diagnose_test.dart`, add:

```dart
  testWidgets('the time from a kept photo to its answer is reported', (
    tester,
  ) async {
    final telemetry = FakeTelemetry();
    await pumpApp(tester, telemetry: telemetry);

    await go(tester, Routes.diagnose, extra: photo);

    expect(telemetry.times, hasLength(1));
  });
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test test/features/diagnose_test.dart`
Expected: compile error (`Telemetry` undefined).

- [ ] **Step 2: The telemetry port, and the measurement**

`mobile/packages/fd_farmer_ui/lib/src/platform/telemetry.dart`:

```dart
// What the team watches from day one (plan §9). Phase 1 reports crashes and the time
// from a kept photo to its answer; the other day-one metrics are buffered and synced
// from Phase 2. farmer_app binds Sentry.
abstract interface class Telemetry {
  void photoToAnswer(Duration elapsed);
}

final class NoTelemetry implements Telemetry {
  const NoTelemetry();

  @override
  void photoToAnswer(Duration elapsed) {}
}
```

Append to `mobile/packages/fd_farmer_ui/lib/src/app/providers.dart` (and import `../platform/telemetry.dart`):

```dart
final telemetryProvider = Provider<Telemetry>((ref) => const NoTelemetry());
```

In `mobile/packages/fd_farmer_ui/lib/fd_farmer_ui.dart`, add `export 'src/platform/telemetry.dart';`.

In `mobile/packages/fd_farmer_ui/lib/features/diagnose/presentation/diagnose_screen.dart`, add a field to `_DiagnoseScreenState`:

```dart
  final _sincePhoto = Stopwatch()..start();
```

and in `_run`, as the first line of the `case PhotoDiagnosed():` branch:

```dart
        ref.read(telemetryProvider).photoToAnswer(_sincePhoto.elapsed);
```

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test`
Expected: all pass.

- [ ] **Step 3: Sentry in the composition root**

In `mobile/apps/farmer_app/pubspec.yaml`, add under `dependencies:`: `sentry_flutter: 9.30.0`.

`mobile/apps/farmer_app/lib/bootstrap/sentry_telemetry.dart`:

```dart
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

// Every answer leaves a breadcrumb; one over the ~2 s budget (PRD §20) is also sent as a
// warning. Sentry keeps events offline and sends them when it can.
final class SentryTelemetry implements Telemetry {
  const SentryTelemetry();

  static const budget = Duration(seconds: 2);

  @override
  void photoToAnswer(Duration elapsed) {
    Sentry.addBreadcrumb(
      Breadcrumb(
        category: 'diagnosis',
        message: 'photo_to_answer',
        data: {'ms': elapsed.inMilliseconds},
      ),
    );
    if (elapsed > budget) {
      Sentry.captureMessage(
        'photo_to_answer over budget: ${elapsed.inMilliseconds} ms',
        level: SentryLevel.warning,
      );
    }
  }
}
```

In `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`, add `import 'sentry_telemetry.dart';` and add to `overrides`:

```dart
      telemetryProvider.overrideWithValue(const SentryTelemetry()),
```

Replace `mobile/apps/farmer_app/lib/main.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'bootstrap/bootstrap.dart';
import 'bootstrap/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.sentryDsn.isEmpty) {
    runApp(await bootstrap());
    return;
  }
  await SentryFlutter.init((options) {
    options.dsn = AppConfig.sentryDsn;
    options.environment = AppConfig.flavor;
    options.release = 'farmer_app@${AppConfig.appVersion}';
    // No personal data leaves the phone with a crash report (PRD §20).
    options.sendDefaultPii = false;
  }, appRunner: () async => runApp(await bootstrap()));
}
```

Run: `cd mobile && fvm flutter pub get && cd apps/farmer_app && fvm flutter test && fvm flutter build apk --debug --flavor dev`
Expected: tests pass; the APK builds. With no DSN the app runs exactly as before.

- [ ] **Step 4: Sign release builds with the upload key** — in `mobile/apps/farmer_app/android/app/build.gradle.kts`

Replace the `buildTypes` block with:

```kotlin
    signingConfigs {
        create("upload") {
            val keystore = System.getenv("FASOL_UPLOAD_KEYSTORE")
            if (keystore != null) {
                storeFile = file(keystore)
                // Quoted templates, so the vault's secrets hook doesn't take the lookups
                // for literal secrets.
                storePassword = "${System.getenv("FASOL_UPLOAD_STORE_PASS")}"
                keyAlias = System.getenv("FASOL_UPLOAD_KEY_ALIAS")
                keyPassword = "${System.getenv("FASOL_UPLOAD_KEY_PASS")}"
            }
        }
    }

    buildTypes {
        release {
            // The upload key in CI's release environment (plan §5.5); the debug key for
            // a local release run.
            signingConfig = if (System.getenv("FASOL_UPLOAD_KEYSTORE") != null) {
                signingConfigs.getByName("upload")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
```

Run: `cd mobile/apps/farmer_app && fvm flutter build appbundle --release --flavor staging`
Expected: `✓ Built build/app/outputs/bundle/stagingRelease/app-staging-release.aab`, signed with the debug key because no upload key is set locally.

- [ ] **Step 5: The low-end phone spec** — `mobile/tool/device-specs/lowend-arm64.json`

The 2 GB, Android Go-class target of plan §8.4, in bundletool's device-spec format:

```json
{
  "supportedAbis": ["arm64-v8a"],
  "supportedLocales": ["bn"],
  "screenDensity": 320,
  "sdkVersion": 30
}
```

- [ ] **Step 6: The release job** — in `.github/workflows/ci.yml`

Under `on: push:`, add `tags: ['app-v*']`, so it reads:

```yaml
  push:
    branches: [main]
    tags: ['app-v*']
```

Add this job (it isn't part of `ci-ok`: it runs only on tags):

```yaml
  # A signed AAB for Play (plan §5.4, §9). Tag app-vX.Y.Z on main. Uploading to Play's
  # internal track stays owner-run until the Play organisation account exists (A7).
  mobile-release:
    if: startsWith(github.ref, 'refs/tags/app-v')
    runs-on: ubuntu-latest
    environment: release
    permissions:
      contents: write
    env:
      AAB: mobile/apps/farmer_app/build/app/outputs/bundle/stagingRelease/app-staging-release.aab
      BUNDLETOOL_VERSION: "1.18.1"
      BUNDLETOOL_SHA256: ${{ vars.BUNDLETOOL_SHA256 }}
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - id: fvm
        run: echo "flutter=$(jq -r .flutter .fvmrc)" >> "$GITHUB_OUTPUT"
      - uses: subosito/flutter-action@1a449444c387b1966244ae4d4f8c696479add0b2 # v2.23.0
        with:
          flutter-version: ${{ steps.fvm.outputs.flutter }}
          channel: stable
          cache: true
      - uses: astral-sh/setup-uv@bec219d24cd3e171d82865faccec33120bb574f4 # v10.1.0
      - name: build the staging pack into the app's assets
        working-directory: content
        run: uv sync --locked && uv run fasol-content build packs/fixture-rice --flavor staging --dest ../mobile/apps/farmer_app/assets/packs/baseline
      - name: the upload key
        env:
          FASOL_UPLOAD_KEYSTORE_B64: ${{ secrets.FASOL_UPLOAD_KEYSTORE_B64 }}
        run: echo "$FASOL_UPLOAD_KEYSTORE_B64" | base64 -d > "$RUNNER_TEMP/upload.jks"
      - name: build the AAB (one versionCode sequence, issued by CI)
        working-directory: mobile/apps/farmer_app
        env:
          FASOL_UPLOAD_KEYSTORE: ${{ runner.temp }}/upload.jks
          FASOL_UPLOAD_STORE_PASS: ${{ secrets.FASOL_UPLOAD_STORE_PASS }}
          FASOL_UPLOAD_KEY_PASS: ${{ secrets.FASOL_UPLOAD_KEY_PASS }}
          FASOL_UPLOAD_KEY_ALIAS: ${{ vars.FASOL_UPLOAD_KEY_ALIAS }}
        run: |
          version="${GITHUB_REF_NAME#app-v}"
          flutter pub get
          flutter build appbundle --release --flavor staging \
            --build-name "$version" --build-number "$((1000 + GITHUB_RUN_NUMBER))" \
            --dart-define=FASOL_APP_VERSION="$version" \
            --dart-define=FASOL_API_URL="${{ vars.STAGING_API_URL }}" \
            --dart-define=FASOL_TUS_URL="${{ vars.STAGING_TUS_URL }}" \
            --dart-define=FASOL_ORG_ID="${{ vars.FASOL_ORG_ID }}" \
            --dart-define=FASOL_SENTRY_DSN="${{ vars.SENTRY_DSN_STAGING }}" \
            --dart-define=FASOL_PACK_PUBLIC_KEY="${{ vars.PACK_PUBLIC_KEY_STAGING }}"
      - name: bundletool, checked against its published sha256
        run: |
          curl -sfL -o "$RUNNER_TEMP/bundletool.jar" \
            "https://github.com/google/bundletool/releases/download/$BUNDLETOOL_VERSION/bundletool-all-$BUNDLETOOL_VERSION.jar"
          echo "$BUNDLETOOL_SHA256  $RUNNER_TEMP/bundletool.jar" | sha256sum -c -
      - name: download size on a low-end arm64 phone (S3 budget, 40 MB)
        run: |
          java -jar "$RUNNER_TEMP/bundletool.jar" build-apks --bundle="$AAB" --output="$RUNNER_TEMP/app.apks"
          java -jar "$RUNNER_TEMP/bundletool.jar" get-size total --apks="$RUNNER_TEMP/app.apks" \
            --device-spec=mobile/tool/device-specs/lowend-arm64.json | tee "$RUNNER_TEMP/size.csv"
          max=$(tail -1 "$RUNNER_TEMP/size.csv" | cut -d, -f2)
          test "$max" -le $((40 * 1024 * 1024))
      - name: 16 KB page alignment of every native library
        run: |
          java -jar "$RUNNER_TEMP/bundletool.jar" build-apks --bundle="$AAB" --mode=universal --output="$RUNNER_TEMP/universal.apks"
          unzip -o "$RUNNER_TEMP/universal.apks" universal.apk -d "$RUNNER_TEMP"
          zipalign="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)/zipalign"
          "$zipalign" -c -P 16 -v 4 "$RUNNER_TEMP/universal.apk"
      - name: attach the AAB to a GitHub release
        env:
          GH_TOKEN: ${{ github.token }}
        run: gh release create "$GITHUB_REF_NAME" "$AAB" --title "$GITHUB_REF_NAME" --notes "Staging build for Play's internal track (A7)."
```

Run: `actionlint .github/workflows/ci.yml`
Expected: no findings.

- [ ] **Step 7: Owner: the upload key and the release environment** (A14; not Claude)

1. Make the upload key. `keytool` prompts for both passwords; none goes on the command line:
   `keytool -genkeypair -v -keystore upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
2. Keep it in the vault: `mew secret set FASOL_UPLOAD_KEYSTORE_B64` (paste `base64 -i upload.jks`), then `mew secret set FASOL_UPLOAD_STORE_PASS` and `mew secret set FASOL_UPLOAD_KEY_PASS`. Delete the local `upload.jks`.
3. In GitHub → Settings → Environments → `release`, with the owner as required reviewer: add the three secrets and the variables listed under Interfaces. `BUNDLETOOL_SHA256` is the sha256 GitHub shows for `bundletool-all-1.18.1.jar` on bundletool's release page.
4. Tag a release candidate on `main`: `git tag app-v0.1.0 && git push origin app-v0.1.0`. Approve the environment when GitHub asks.

- [ ] **Step 8: Commit**

```bash
git add mobile/packages/fd_farmer_ui mobile/apps/farmer_app mobile/tool/device-specs .github/workflows/ci.yml
git commit -m "feat(app): Sentry and photo-to-answer timing; a signed, size-checked release build"
```

### Task 13: pack releases — signing, and the backend `content` module

A correction from the agronomist should be a pack release, not an app release (ADR-0006). This task is the server half:
- **Signing.** `fasol-content sign` writes the pack's manifest: every file with its sha256 and size. It then signs the manifest's exact bytes with an Ed25519 key (plan §4.4, P1b-4).
- **Publishing.** `fasol-publish-pack` verifies the signature against the configured public key and every file against its hash, then stores the release and its files.
- **Serving.** The new simple module `content` answers `GET /v1/manifest?app_version=` with the newest pack this app version can read, for the device's organisation. It returns the manifest as the exact signed text, so the phone checks the signature before it parses anything. `GET /v1/content/files/{sha256}` serves a file.

Files live in Postgres, not S3, at pilot scale (P1b-17, a change to plan §3 for the owner to confirm).

Signing keys never enter the repo:
- the **private key** lives in `mewvault/secrets/` locally and in the `release` environment in CI;
- the **public key** is configuration: `FASOL_PACK_SIGNING_PUBLIC_KEY` for the backend, `--dart-define=FASOL_PACK_PUBLIC_KEY` for the app (Task 14).

**Files:**
- Create:
  - `content/src/fasol_content/sign.py`
  - `contracts/content/v1/{pack-manifest,manifest-response}.schema.json`
  - `backend/alembic/versions/0008_content.py`
  - `backend/src/fasol_api/content/{__init__.py, api/__init__.py, api/router.py, service.py, repository.py}`
  - `backend/src/fasol_api/content_cli.py`
- Modify:
  - `content/{pyproject.toml, src/fasol_content/cli.py}`
  - `backend/{pyproject.toml, src/fasol_api/main.py, src/fasol_api/shared/infrastructure/settings.py}`
  - `infra/.env.example`, `contracts/openapi.json` (regenerated)
- Test:
  - `content/tests/test_sign.py`
  - `backend/tests/content/{test_service.py, test_repository.py, api/test_router.py}`, `backend/tests/test_content_cli.py`; `backend/tests/test_migration.py` runs unchanged and covers 0008

**Interfaces:**
- Consumes: the built pack (Task 1); `device_context` (Phase 1a Task 4); `org_session`; the simple-module shape (`media`, Phase 1a Task 11).
- Produces:
  - `fasol_content.sign`: `sign_pack(built: Path, private_key_pem: bytes) -> dict` (writes `manifest.json` and `manifest.sig`); `new_key() -> tuple[bytes, str]` (PEM private key, base64 raw public key)
  - CLI: `fasol-content sign <built_dir> --key <private.pem>`; `fasol-content keygen --private-out <path>` (prints the public key)
  - **Pack manifest, format 1** (`manifest.json`; compact JSON, sorted keys, newline): `format`, `content_version`, `pack_id`, `version`, `min_app_version`, and `files` as a list of `{path, sha256, size}`. `manifest.sig` holds a base64 Ed25519 signature over those exact bytes.
  - Backend:
    - migration `0008_content`: `content.releases` (organisation-scoped, RLS) and `content.files` (content-addressed, shared)
    - `SqlContentRepository`, `ContentService(repository=, public_key=)` with `latest(device, app_version)`, `file(sha256)` and `publish(organization_id, manifest, signature, files)`; `PublishRejected(reason)`; `load_public_key(b64) -> Ed25519PublicKey | None`
    - `GET /v1/manifest?app_version=X.Y.Z` → 200 `{content_version, manifest, signature}` (contracts/content/v1/manifest-response.schema.json) or 204; `GET /v1/content/files/{sha256}` → the bytes, or 404. Both need a device token.
    - CLI `fasol-publish-pack <built_dir> --organization-id <uuid>`; setting `FASOL_PACK_SIGNING_PUBLIC_KEY`

- [ ] **Step 1: Signing in the content tooling** — test first

In `content/pyproject.toml`, add `"cryptography==50.0.1",` to `dependencies`, then run `cd content && uv lock && uv sync`.

`content/tests/test_sign.py`:

```python
import base64
import hashlib
import json
import shutil
from pathlib import Path

import pytest
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey
from jsonschema import Draft202012Validator

from fasol_content.build import build_pack
from fasol_content.cli import main
from fasol_content.sign import new_key, sign_pack

FIXTURE = Path(__file__).resolve().parents[1] / "packs" / "fixture-rice"
SCHEMA = Path(__file__).resolve().parents[2] / "contracts/content/v1/pack-manifest.schema.json"


@pytest.fixture
def built(tmp_path: Path) -> Path:
    pack = tmp_path / "pack"
    shutil.copytree(FIXTURE, pack)
    return build_pack(pack, "dev", tmp_path / "built")


def public_key(b64: str) -> Ed25519PublicKey:
    return Ed25519PublicKey.from_public_bytes(base64.b64decode(b64))


def test_the_manifest_lists_every_file_and_the_signature_covers_its_bytes(built):
    private_pem, public_b64 = new_key()

    manifest = sign_pack(built, private_pem)

    Draft202012Validator(json.loads(SCHEMA.read_text())).validate(manifest)
    [entry] = manifest["files"]
    assert entry == {
        "path": "pack.json",
        "sha256": hashlib.sha256((built / "pack.json").read_bytes()).hexdigest(),
        "size": (built / "pack.json").stat().st_size,
    }
    assert manifest["content_version"] == "fixture-rice@0.1.0"
    body = (built / "manifest.json").read_bytes()
    signature = base64.b64decode((built / "manifest.sig").read_text())
    public_key(public_b64).verify(signature, body)


def test_a_changed_manifest_no_longer_verifies(built):
    private_pem, public_b64 = new_key()
    sign_pack(built, private_pem)
    tampered = (built / "manifest.json").read_bytes().replace(b"0.1.0", b"0.1.1")
    signature = base64.b64decode((built / "manifest.sig").read_text())

    with pytest.raises(InvalidSignature):
        public_key(public_b64).verify(signature, tampered)


def test_signing_again_does_not_list_the_manifest_itself(built):
    private_pem, _ = new_key()
    sign_pack(built, private_pem)
    manifest = sign_pack(built, private_pem)
    assert [f["path"] for f in manifest["files"]] == ["pack.json"]


def test_a_key_that_is_not_ed25519_is_refused(built):
    other = ec.generate_private_key(ec.SECP256R1()).private_bytes(
        serialization.Encoding.PEM,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )
    with pytest.raises(ValueError, match="Ed25519"):
        sign_pack(built, other)


def test_cli_keygen_then_sign(built, tmp_path, capsys):
    key_path = tmp_path / "pack-signing.pem"
    assert main(["keygen", "--private-out", str(key_path)]) == 0
    public_b64 = capsys.readouterr().out.strip()

    assert main(["sign", str(built), "--key", str(key_path)]) == 0

    signature = base64.b64decode((built / "manifest.sig").read_text())
    public_key(public_b64).verify(signature, (built / "manifest.json").read_bytes())
    assert oct(key_path.stat().st_mode)[-3:] == "600"
```

`contracts/content/v1/pack-manifest.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content:v1:pack-manifest",
  "title": "Signed pack manifest (manifest.json), v1",
  "description": "Every file of one built pack version. manifest.sig is a base64 Ed25519 signature over this file's exact bytes (phase-1b decision P1b-4).",
  "type": "object",
  "additionalProperties": false,
  "required": ["format", "content_version", "pack_id", "version", "min_app_version", "files"],
  "properties": {
    "format": { "const": 1 },
    "content_version": { "type": "string", "pattern": "^[a-z0-9-]+@[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "pack_id": { "type": "string", "pattern": "^[a-z0-9-]+$" },
    "version": { "type": "string", "pattern": "^[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "min_app_version": { "type": "string", "pattern": "^[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "files": {
      "type": "array", "minItems": 1,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": ["path", "sha256", "size"],
        "properties": {
          "path": { "type": "string", "pattern": "^(pack\\.json|audio/[0-9a-f]{64}\\.opus)$" },
          "sha256": { "type": "string", "pattern": "^[0-9a-f]{64}$" },
          "size": { "type": "integer", "minimum": 0 }
        }
      }
    }
  }
}
```

Run: `cd content && uv run pytest tests/test_sign.py -v`
Expected: FAIL (`No module named 'fasol_content.sign'`).

`content/src/fasol_content/sign.py`:

```python
import base64
import hashlib
import json
from pathlib import Path

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

MANIFEST = "manifest.json"
SIGNATURE = "manifest.sig"


def sign_pack(built: Path, private_key_pem: bytes) -> dict:
    """Write manifest.json (every file, its sha256 and size) and manifest.sig, an Ed25519
    signature over the manifest's exact bytes (phase-1b decision P1b-4)."""
    # The key file has no passphrase: it lives in mewvault/secrets/ and the release environment.
    key = serialization.load_pem_private_key(private_key_pem, None)
    if not isinstance(key, Ed25519PrivateKey):
        raise ValueError("the pack-signing key must be Ed25519")
    pack = json.loads((built / "pack.json").read_text(encoding="utf-8"))
    files = [
        {
            "path": path.relative_to(built).as_posix(),
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "size": path.stat().st_size,
        }
        for path in sorted(built.rglob("*"))
        if path.is_file() and path.name not in (MANIFEST, SIGNATURE)
    ]
    manifest = {
        "format": 1,
        "content_version": pack["content_version"],
        "pack_id": pack["id"],
        "version": pack["version"],
        "min_app_version": pack["min_app_version"],
        "files": files,
    }
    body = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    (built / MANIFEST).write_bytes(body)
    (built / SIGNATURE).write_text(base64.b64encode(key.sign(body)).decode() + "\n")
    return manifest


def new_key() -> tuple[bytes, str]:
    """A new pack-signing key: the PEM private key (for mewvault/secrets and the release
    environment) and the raw public key in base64 (backend setting, app --dart-define)."""
    key = Ed25519PrivateKey.generate()
    private_pem = key.private_bytes(
        serialization.Encoding.PEM,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )
    public = key.public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw
    )
    return private_pem, base64.b64encode(public).decode()
```

In `content/src/fasol_content/cli.py`, add `import os` and `from fasol_content.sign import new_key, sign_pack`. Register the two commands after `build`:

```python
    sign = commands.add_parser("sign", help="write and sign the manifest of a built pack")
    sign.add_argument("built_dir", type=Path)
    sign.add_argument("--key", type=Path, required=True, help="Ed25519 private key, PEM")
    keygen = commands.add_parser("keygen", help="make a pack-signing key pair")
    keygen.add_argument("--private-out", type=Path, required=True)
```

and handle them before the `try: dest = build_pack(...)` block:

```python
    if args.command == "sign":
        manifest = sign_pack(args.built_dir, args.key.read_bytes())
        print(manifest["content_version"])
        return 0
    if args.command == "keygen":
        private_pem, public_b64 = new_key()
        # Owner-only, and never over an existing key.
        fd = os.open(args.private_out, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "wb") as out:
            out.write(private_pem)
        print(public_b64)
        return 0
```

Run: `cd content && uv run ruff check . && uv run ruff format --check . && uv run pytest -v`
Expected: all pass.

- [ ] **Step 2: The manifest-response contract** — `contracts/content/v1/manifest-response.schema.json`

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content:v1:manifest-response",
  "title": "GET /v1/manifest response, v1",
  "description": "The newest pack this app version can read, for the device's organisation. manifest is the exact signed text of manifest.json, so the device verifies before it parses (plan §4.3). No compatible pack: HTTP 204.",
  "type": "object",
  "additionalProperties": false,
  "required": ["content_version", "manifest", "signature"],
  "properties": {
    "content_version": { "type": "string", "pattern": "^[a-z0-9-]+@[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "manifest": { "type": "string", "minLength": 2 },
    "signature": { "type": "string", "pattern": "^[A-Za-z0-9+/]+={0,2}$" }
  }
}
```

- [ ] **Step 3: The service** — test first (the TDD hook wants each test file before its source)

`backend/tests/content/test_service.py`:

```python
import base64
import hashlib
import json
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from fasol_api.content.repository import Release
from fasol_api.content.service import ContentService, PublishRejected, load_public_key
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

ORG = OrganizationId(uuid4())
DEVICE = DeviceContext(device_id=DeviceId(uuid4()), organization_id=ORG)
PACK_JSON = b'{"format": 1}'


class FakeRepository:
    def __init__(self, releases=()) -> None:
        self._releases = list(releases)
        self.files: dict[str, bytes] = {}
        self.published: list[tuple] = []

    async def releases(self, organization_id):
        return self._releases

    async def file(self, sha256):
        return self.files.get(sha256)

    async def publish(self, organization_id, release, files):
        self.published.append((organization_id, release))
        self.files.update(files)
        return True


def release(version: str, min_app: str = "0.1.0") -> Release:
    return Release(
        content_version=f"fixture-rice@{version}",
        pack_id="fixture-rice",
        version=version,
        min_app_version=min_app,
        manifest="{}",
        signature="c2ln",
    )


def signed(key: Ed25519PrivateKey, pack_json: bytes = PACK_JSON) -> tuple[bytes, str]:
    manifest = {
        "format": 1,
        "content_version": "fixture-rice@0.2.0",
        "pack_id": "fixture-rice",
        "version": "0.2.0",
        "min_app_version": "0.1.0",
        "files": [
            {
                "path": "pack.json",
                "sha256": hashlib.sha256(pack_json).hexdigest(),
                "size": len(pack_json),
            }
        ],
    }
    body = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    return body, base64.b64encode(key.sign(body)).decode()


def public_b64(key: Ed25519PrivateKey) -> str:
    raw = key.public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw
    )
    return base64.b64encode(raw).decode()


async def test_latest_is_the_newest_pack_this_app_can_read():
    service = ContentService(
        repository=FakeRepository(
            [release("0.2.0"), release("0.10.0"), release("0.11.0", min_app="9.0.0")]
        ),
        public_key=None,
    )

    latest = await service.latest(DEVICE, app_version="0.1.0")

    assert latest.version == "0.10.0"


async def test_no_compatible_pack_means_none():
    service = ContentService(
        repository=FakeRepository([release("0.2.0", min_app="1.0.0")]), public_key=None
    )
    assert await service.latest(DEVICE, app_version="0.1.0") is None


async def test_publish_checks_the_signature_and_every_file_then_stores_them():
    key = Ed25519PrivateKey.generate()
    repository = FakeRepository()
    service = ContentService(repository=repository, public_key=load_public_key(public_b64(key)))
    manifest, signature = signed(key)

    published = await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})

    assert published.content_version == "fixture-rice@0.2.0"
    assert published.manifest == manifest.decode()
    assert repository.files == {hashlib.sha256(PACK_JSON).hexdigest(): PACK_JSON}


async def test_a_signature_from_another_key_is_rejected():
    service = ContentService(
        repository=FakeRepository(),
        public_key=load_public_key(public_b64(Ed25519PrivateKey.generate())),
    )
    manifest, signature = signed(Ed25519PrivateKey.generate())

    with pytest.raises(PublishRejected, match="signature"):
        await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})


async def test_a_file_that_does_not_match_its_hash_is_rejected():
    key = Ed25519PrivateKey.generate()
    service = ContentService(
        repository=FakeRepository(), public_key=load_public_key(public_b64(key))
    )
    manifest, signature = signed(key)

    with pytest.raises(PublishRejected, match="pack.json"):
        await service.publish(ORG, manifest, signature, {"pack.json": b"something else"})


async def test_publishing_needs_a_configured_public_key():
    manifest, signature = signed(Ed25519PrivateKey.generate())
    service = ContentService(repository=FakeRepository(), public_key=None)

    with pytest.raises(PublishRejected, match="FASOL_PACK_SIGNING_PUBLIC_KEY"):
        await service.publish(ORG, manifest, signature, {"pack.json": PACK_JSON})
```

Run: `cd backend && uv run pytest tests/content/test_service.py`
Expected: FAIL (`No module named 'fasol_api.content'`).

`backend/src/fasol_api/content/__init__.py` and `backend/src/fasol_api/content/api/__init__.py`: empty.

`backend/src/fasol_api/content/repository.py`:

```python
from collections.abc import Mapping
from dataclasses import dataclass

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.db import org_session


@dataclass(frozen=True)
class Release:
    content_version: str
    pack_id: str
    version: str
    min_app_version: str
    manifest: str  # the exact signed text
    signature: str  # base64 Ed25519 over manifest


class SqlContentRepository:
    """Pack releases per organisation (RLS), and their content-addressed files. The files
    are shared, because a pack holds nothing personal (phase-1b decision P1b-17)."""

    def __init__(self, factory: async_sessionmaker[AsyncSession]) -> None:
        self._factory = factory

    async def releases(self, organization_id: OrganizationId) -> list[Release]:
        async with org_session(self._factory, organization_id) as session:
            rows = (
                await session.execute(
                    text(
                        "SELECT content_version, pack_id, version, min_app_version, "
                        "manifest, signature FROM content.releases"
                    )
                )
            ).all()
        return [Release(*row) for row in rows]

    async def file(self, sha256: str) -> bytes | None:
        async with self._factory() as session:
            return (
                await session.execute(
                    text("SELECT body FROM content.files WHERE sha256 = :sha"), {"sha": sha256}
                )
            ).scalar_one_or_none()

    async def publish(
        self, organization_id: OrganizationId, release: Release, files: Mapping[str, bytes]
    ) -> bool:
        """Stores the files and the release. Publishing the same version again is a no-op."""
        async with org_session(self._factory, organization_id) as session:
            for sha256, body in files.items():
                await session.execute(
                    text(
                        "INSERT INTO content.files (sha256, size_bytes, body) "
                        "VALUES (:sha, :size, :body) ON CONFLICT (sha256) DO NOTHING"
                    ),
                    {"sha": sha256, "size": len(body), "body": body},
                )
            inserted = await session.execute(
                text(
                    "INSERT INTO content.releases (organization_id, content_version, pack_id, "
                    "version, min_app_version, manifest, signature) VALUES (:org, :cv, :pack, "
                    ":version, :min_app, :manifest, :signature) "
                    "ON CONFLICT (organization_id, content_version) DO NOTHING"
                ),
                {
                    "org": organization_id,
                    "cv": release.content_version,
                    "pack": release.pack_id,
                    "version": release.version,
                    "min_app": release.min_app_version,
                    "manifest": release.manifest,
                    "signature": release.signature,
                },
            )
        return inserted.rowcount == 1
```

`backend/src/fasol_api/content/service.py`:

```python
import base64
import binascii
import hashlib
import json
from collections.abc import Mapping
from typing import Protocol

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey

from fasol_api.content.repository import Release
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.domain.principal import DeviceContext


class ContentRepository(Protocol):
    async def releases(self, organization_id: OrganizationId) -> list[Release]: ...

    async def file(self, sha256: str) -> bytes | None: ...

    async def publish(
        self, organization_id: OrganizationId, release: Release, files: Mapping[str, bytes]
    ) -> bool: ...


class PublishRejected(Exception):
    def __init__(self, reason: str) -> None:
        super().__init__(reason)
        self.reason = reason


def load_public_key(b64: str | None) -> Ed25519PublicKey | None:
    if not b64:
        return None
    return Ed25519PublicKey.from_public_bytes(base64.b64decode(b64))


def _version(value: str) -> tuple[int, ...]:
    return tuple(int(part) for part in value.split("."))


class ContentService:
    """Pack releases for devices (plan §4.3 GET /v1/manifest, §4.4)."""

    def __init__(
        self, *, repository: ContentRepository, public_key: Ed25519PublicKey | None
    ) -> None:
        self._repository = repository
        self._public_key = public_key

    async def latest(self, device: DeviceContext, app_version: str) -> Release | None:
        compatible = [
            r
            for r in await self._repository.releases(device.organization_id)
            if _version(r.min_app_version) <= _version(app_version)
        ]
        return max(compatible, key=lambda r: _version(r.version), default=None)

    async def file(self, sha256: str) -> bytes | None:
        return await self._repository.file(sha256)

    async def publish(
        self,
        organization_id: OrganizationId,
        manifest: bytes,
        signature: str,
        files: Mapping[str, bytes],
    ) -> Release:
        """Verifies the signature and every file before anything is stored."""
        if self._public_key is None:
            raise PublishRejected("FASOL_PACK_SIGNING_PUBLIC_KEY is not set")
        try:
            self._public_key.verify(base64.b64decode(signature, validate=True), manifest)
        except (InvalidSignature, binascii.Error, ValueError) as error:
            raise PublishRejected("the manifest signature does not verify") from error
        parsed = json.loads(manifest)
        by_sha: dict[str, bytes] = {}
        for entry in parsed["files"]:
            body = files.get(entry["path"])
            if body is None or hashlib.sha256(body).hexdigest() != entry["sha256"]:
                raise PublishRejected(f"{entry['path']} is missing or does not match its sha256")
            by_sha[entry["sha256"]] = body
        release = Release(
            content_version=parsed["content_version"],
            pack_id=parsed["pack_id"],
            version=parsed["version"],
            min_app_version=parsed["min_app_version"],
            manifest=manifest.decode(),
            signature=signature,
        )
        await self._repository.publish(organization_id, release, by_sha)
        return release
```

Run: `cd backend && uv run pytest tests/content/test_service.py -v`
Expected: 6 tests pass.

- [ ] **Step 4: The migration and the repository** — test first

`backend/tests/content/test_repository.py`:

```python
from uuid import uuid4

import pytest
from sqlalchemy.ext.asyncio import async_sessionmaker

from fasol_api.content.repository import Release, SqlContentRepository
from fasol_api.shared.domain.ids import OrganizationId

pytestmark = pytest.mark.integration

RELEASE = Release(
    content_version="fixture-rice@0.2.0",
    pack_id="fixture-rice",
    version="0.2.0",
    min_app_version="0.1.0",
    manifest='{"format":1}\n',
    signature="c2ln",
)


@pytest.fixture
def owner_factory(owner_engine):
    # Publishing runs as the owner role; the API's role can only read (migration 0008).
    return async_sessionmaker(owner_engine, expire_on_commit=False)


async def test_a_published_release_is_read_back_by_its_organisation_only(
    owner_factory, session_factory
):
    org, other = OrganizationId(uuid4()), OrganizationId(uuid4())
    sha = uuid4().hex + uuid4().hex

    assert await SqlContentRepository(owner_factory).publish(org, RELEASE, {sha: b"pack"})

    reader = SqlContentRepository(session_factory)
    assert await reader.releases(org) == [RELEASE]
    assert await reader.releases(other) == []
    assert await reader.file(sha) == b"pack"


async def test_publishing_the_same_version_twice_is_a_no_op(owner_factory):
    org = OrganizationId(uuid4())
    repository = SqlContentRepository(owner_factory)

    assert await repository.publish(org, RELEASE, {}) is True
    assert await repository.publish(org, RELEASE, {}) is False


async def test_an_unknown_file_reads_as_none(session_factory):
    assert await SqlContentRepository(session_factory).file("0" * 64) is None
```

`backend/alembic/versions/0008_content.py`:

```python
"""content: pack releases per organisation, and their content-addressed files

Revision ID: 0008
Revises: 0007
"""

from alembic import op

revision = "0008"
down_revision = "0007"
branch_labels = None
depends_on = None

_ORG = "organization_id = NULLIF(current_setting('app.organization_id', true), '')::uuid"


def upgrade() -> None:
    op.execute("CREATE SCHEMA content")
    op.execute(
        """
        CREATE TABLE content.releases (
            organization_id uuid NOT NULL,
            content_version text NOT NULL,
            pack_id         text NOT NULL,
            version         text NOT NULL,
            min_app_version text NOT NULL,
            manifest        text NOT NULL,
            signature       text NOT NULL,
            published_at    timestamptz NOT NULL DEFAULT now(),
            PRIMARY KEY (organization_id, content_version)
        )
        """
    )
    op.execute("ALTER TABLE content.releases ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE content.releases FORCE ROW LEVEL SECURITY")
    op.execute(
        f"CREATE POLICY org_isolation ON content.releases USING ({_ORG}) WITH CHECK ({_ORG})"
    )
    # Content-addressed and shared across organisations: a pack holds nothing personal.
    op.execute(
        """
        CREATE TABLE content.files (
            sha256     text PRIMARY KEY CHECK (sha256 ~ '^[0-9a-f]{64}$'),
            size_bytes integer NOT NULL CHECK (size_bytes >= 0),
            body       bytea NOT NULL
        )
        """
    )
    op.execute("GRANT USAGE ON SCHEMA content TO fasol_app")
    op.execute("GRANT SELECT ON content.releases, content.files TO fasol_app")


def downgrade() -> None:
    op.execute("DROP SCHEMA content CASCADE")
```

Run: `make up && make migrate && cd backend && uv run pytest tests/content -v && uv run alembic downgrade base && uv run alembic upgrade head`
Expected: all pass; the migration round-trips.

- [ ] **Step 5: The router** — test first

`backend/tests/content/api/test_router.py`:

```python
import json
from pathlib import Path
from uuid import uuid4

from fastapi import FastAPI
from fastapi.testclient import TestClient
from jsonschema import Draft202012Validator

from fasol_api.content.api.router import get_content, router
from fasol_api.content.repository import Release
from fasol_api.identity.api.device_context import device_context
from fasol_api.shared.domain.ids import DeviceId, OrganizationId
from fasol_api.shared.domain.principal import DeviceContext

CONTRACTS = Path(__file__).resolve().parents[4] / "contracts"
SCHEMA = json.loads((CONTRACTS / "content/v1/manifest-response.schema.json").read_text())
DEVICE = DeviceContext(device_id=DeviceId(uuid4()), organization_id=OrganizationId(uuid4()))
SHA = "ab" * 32
RELEASE = Release(
    content_version="fixture-rice@0.2.0",
    pack_id="fixture-rice",
    version="0.2.0",
    min_app_version="0.1.0",
    manifest='{"format":1}\n',
    signature="c2ln",
)


class FakeContent:
    def __init__(self, release: Release | None, files: dict[str, bytes]) -> None:
        self.release = release
        self.files = files
        self.asked: list[str] = []

    async def latest(self, device, app_version):
        self.asked.append(app_version)
        return self.release

    async def file(self, sha256):
        return self.files.get(sha256)


def client(content: FakeContent, *, authenticated: bool = True) -> TestClient:
    app = FastAPI()
    app.include_router(router)
    app.dependency_overrides[get_content] = lambda: content
    if authenticated:
        app.dependency_overrides[device_context] = lambda: DEVICE
    return TestClient(app)


def test_manifest_answers_in_contract_shape_with_the_exact_signed_text():
    content = FakeContent(RELEASE, {})

    response = client(content).get("/v1/manifest", params={"app_version": "0.1.0"})

    assert response.status_code == 200
    Draft202012Validator(SCHEMA).validate(response.json())
    assert response.json()["manifest"] == RELEASE.manifest
    assert content.asked == ["0.1.0"]


def test_no_compatible_pack_is_204():
    response = client(FakeContent(None, {})).get("/v1/manifest", params={"app_version": "0.1.0"})
    assert response.status_code == 204


def test_app_version_must_be_semver():
    response = client(FakeContent(None, {})).get("/v1/manifest", params={"app_version": "latest"})
    assert response.status_code == 422


def test_a_file_is_served_by_its_hash_and_cached_forever():
    response = client(FakeContent(None, {SHA: b"pack"})).get(f"/v1/content/files/{SHA}")

    assert response.status_code == 200
    assert response.content == b"pack"
    assert "immutable" in response.headers["cache-control"]


def test_an_unknown_file_is_404_and_a_bad_hash_422():
    c = client(FakeContent(None, {}))
    assert c.get(f"/v1/content/files/{SHA}").status_code == 404
    assert c.get("/v1/content/files/not-a-hash").status_code == 422


def test_both_need_a_device():
    c = client(FakeContent(RELEASE, {SHA: b"pack"}), authenticated=False)
    assert c.get("/v1/manifest", params={"app_version": "0.1.0"}).status_code == 401
    assert c.get(f"/v1/content/files/{SHA}").status_code == 401
```

`backend/src/fasol_api/content/api/router.py`:

```python
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response, status
from fastapi import Path as PathParam
from pydantic import BaseModel

from fasol_api.content.service import ContentService
from fasol_api.identity.api.device_context import device_context
from fasol_api.shared.domain.principal import DeviceContext

router = APIRouter(prefix="/v1", tags=["content"])

SEMVER = r"^[0-9]+\.[0-9]+\.[0-9]+$"
SHA256 = r"^[0-9a-f]{64}$"


class ManifestResponse(BaseModel):
    """contracts/content/v1/manifest-response.schema.json"""

    content_version: str
    manifest: str
    signature: str


def get_content(request: Request) -> ContentService:
    # Wired in main.create_app, the composition root.
    return request.app.state.content


@router.get(
    "/manifest",
    response_model=ManifestResponse,
    responses={204: {"description": "No pack this app version can read"}},
)
async def manifest(
    ctx: Annotated[DeviceContext, Depends(device_context)],
    content: Annotated[ContentService, Depends(get_content)],
    app_version: Annotated[str, Query(pattern=SEMVER)],
) -> ManifestResponse | Response:
    release = await content.latest(ctx, app_version)
    if release is None:
        return Response(status_code=status.HTTP_204_NO_CONTENT)
    return ManifestResponse(
        content_version=release.content_version,
        manifest=release.manifest,
        signature=release.signature,
    )


@router.get("/content/files/{sha256}", response_class=Response)
async def file(
    sha256: Annotated[str, PathParam(pattern=SHA256)],
    _: Annotated[DeviceContext, Depends(device_context)],
    content: Annotated[ContentService, Depends(get_content)],
) -> Response:
    body = await content.file(sha256)
    if body is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "no such file")
    # Content-addressed, so a file never changes.
    return Response(
        body,
        media_type="application/octet-stream",
        headers={"Cache-Control": "public, max-age=31536000, immutable"},
    )
```

Run: `cd backend && uv run pytest tests/content/api -v`
Expected: 6 tests pass. The 401 case uses the real `device_context`: with no `Authorization` header and no `X-Dev-*` headers, it refuses.

- [ ] **Step 6: Settings, wiring, the publish CLI, and the layer rules**

In `backend/src/fasol_api/shared/infrastructure/settings.py`, add to `Settings`:

```python
    # Base64 raw Ed25519 public key that signs content packs (phase-1b Task 13). Unset: the
    # manifest still serves, but nothing can be published.
    pack_signing_public_key: str | None = None
```

In `infra/.env.example`, add the placeholder: `FASOL_PACK_SIGNING_PUBLIC_KEY=""`.

In `backend/src/fasol_api/main.py`, add:

```python
from fasol_api.content.api.router import router as content_router
from fasol_api.content.repository import SqlContentRepository
from fasol_api.content.service import ContentService, load_public_key
```

and in `create_app`, after `app.state.media_hooks = …`:

```python
    app.state.content = ContentService(
        repository=SqlContentRepository(session_factory),
        public_key=load_public_key(settings.pack_signing_public_key),
    )
```

and `app.include_router(content_router)` beside the other routers.

`backend/tests/test_content_cli.py`:

```python
import base64
import hashlib
import json
from uuid import uuid4

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from fasol_api import content_cli
from fasol_api.shared.infrastructure.settings import get_settings

pytestmark = pytest.mark.integration


def test_publishes_a_signed_built_pack(tmp_path, monkeypatch, capsys):
    key = Ed25519PrivateKey.generate()
    public = key.public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw
    )
    monkeypatch.setenv("FASOL_PACK_SIGNING_PUBLIC_KEY", base64.b64encode(public).decode())
    get_settings.cache_clear()
    version = f"0.{uuid4().int % 10_000}.0"
    pack = json.dumps({"content_version": f"cli-test@{version}"}).encode()
    (tmp_path / "pack.json").write_bytes(pack)
    manifest = {
        "format": 1,
        "content_version": f"cli-test@{version}",
        "pack_id": "cli-test",
        "version": version,
        "min_app_version": "0.1.0",
        "files": [
            {"path": "pack.json", "sha256": hashlib.sha256(pack).hexdigest(), "size": len(pack)}
        ],
    }
    body = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    (tmp_path / "manifest.json").write_bytes(body)
    (tmp_path / "manifest.sig").write_text(base64.b64encode(key.sign(body)).decode())

    content_cli.main([str(tmp_path), "--organization-id", str(uuid4())])

    assert capsys.readouterr().out.strip() == f"cli-test@{version}"
    get_settings.cache_clear()
```

`backend/src/fasol_api/content_cli.py`:

```python
import argparse
import asyncio
import json
from pathlib import Path
from uuid import UUID

from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from fasol_api.content.repository import Release, SqlContentRepository
from fasol_api.content.service import ContentService, load_public_key
from fasol_api.shared.domain.ids import OrganizationId
from fasol_api.shared.infrastructure.settings import get_settings


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(
        prog="fasol-publish-pack",
        description="Publish a built, signed content pack (plan §4.4; phase-1b Task 13).",
    )
    parser.add_argument("built_dir", type=Path)
    parser.add_argument("--organization-id", type=UUID, required=True)
    args = parser.parse_args(argv)
    release = asyncio.run(_publish(OrganizationId(args.organization_id), args.built_dir))
    print(release.content_version)


async def _publish(organization_id: OrganizationId, built: Path) -> Release:
    settings = get_settings()
    # The owner role publishes; the API's role can only read content (migration 0008).
    engine = create_async_engine(settings.migration_database_url)
    try:
        service = ContentService(
            repository=SqlContentRepository(async_sessionmaker(engine, expire_on_commit=False)),
            public_key=load_public_key(settings.pack_signing_public_key),
        )
        manifest = (built / "manifest.json").read_bytes()
        files = {
            entry["path"]: (built / entry["path"]).read_bytes()
            for entry in json.loads(manifest)["files"]
        }
        signature = (built / "manifest.sig").read_text().strip()
        return await service.publish(organization_id, manifest, signature, files)
    finally:
        await engine.dispose()
```

In `backend/pyproject.toml`:
- add the script `fasol-publish-pack = "fasol_api.content_cli:main"`;
- in the simple-modules contract, `containers = ["fasol_api.media", "fasol_api.content"]`;
- in the `shared never imports` contract's `forbidden_modules`, add `"fasol_api.content"` and `"fasol_api.content_cli"`;
- in the independence contract, add `"fasol_api.content"` to `modules` and `"fasol_api.content.api.router -> fasol_api.identity.api.device_context"` to `ignore_imports`.

Run:

```bash
cd backend
uv sync
uv run ruff check . && uv run ruff format --check .
uv run lint-imports
uv run pytest
uv run fasol-openapi > ../contracts/openapi.json
```

Expected: ruff and import-linter clean; every test passes; `contracts/openapi.json` gains `/v1/manifest` and `/v1/content/files/{sha256}`.

- [ ] **Step 7: Owner: the pack-signing key** (A14; not Claude)

1. `cd content && uv run fasol-content keygen --private-out ../../../mewvault/secrets/pack-signing-dev.pem`. It prints the public key. `keygen` writes the file with mode 600 and refuses to overwrite one.
2. Put the public key in `backend/.env` as `FASOL_PACK_SIGNING_PUBLIC_KEY="<printed key>"` and keep it for the app's `--dart-define=FASOL_PACK_PUBLIC_KEY` (Task 14).
3. Staging and prod get their own key pairs, made the same way. Each private key goes in the `release` environment; each public key goes in the environment's settings and in `PACK_PUBLIC_KEY_STAGING`.

- [ ] **Step 8: Commit** — the contract first

```bash
git add contracts/content contracts/openapi.json
git commit -m "feat(contracts): signed pack manifest and GET /v1/manifest response, v1"
git add content backend infra/.env.example
git commit -m "feat(backend): content module — signed pack releases, the manifest and pack files"
```

### Task 14: pack updates reach the phone — verify, download what changed, stage for the next start

The device half of pack releases (plan §4.3–4.4, PRD §18: "devices pull deltas against a signed manifest and verify checksums before swap-in"). After each sync pass, the background worker:
1. asks `GET /v1/manifest` for the newest pack this app version can read;
2. **verifies the Ed25519 signature over the manifest's exact text before parsing anything**;
3. downloads only the files no installed pack already has (clips are content-addressed) and checks each against its sha256;
4. moves the finished pack into place with a single rename.

The running app never switches packs: the shelf picks the new version up at the next start, so no case is open on screen when it changes (P1b-18). No pack is deleted.

Each concern sits in its layer (plan §3.1):
- network IO in `fd_data`;
- verification and storage in `fd_content`;
- the sequence in an `fd_application` use case.

**Files:**
- Create:
  - `mobile/packages/fd_application/lib/src/content/ports/{content_updates,pack_installer}.dart`
  - `mobile/packages/fd_application/lib/src/content/use_cases/update_content_pack.dart`
  - `mobile/packages/fd_content/lib/src/pack_installer.dart`
  - `mobile/packages/fd_data/lib/src/content/manifest_client.dart`
- Modify:
  - `mobile/packages/fd_application/lib/{fd_application.dart, src/testing/in_memory.dart}`
  - `mobile/packages/fd_content/{pubspec.yaml, lib/fd_content.dart}`
  - `mobile/packages/fd_data/lib/fd_data.dart`
  - `mobile/apps/farmer_app/lib/bootstrap/{config,bootstrap,sync_graph}.dart`
- Test:
  - `mobile/packages/fd_application/test/content/update_content_pack_test.dart`
  - `mobile/packages/fd_content/test/pack_installer_test.dart`
  - `mobile/packages/fd_data/test/content/manifest_client_test.dart`

**Interfaces:**
- Consumes: the manifest and response contracts (Task 13); `PackShelf`, `DirectoryPackSource` (Task 3); `SyncFailure`, `AuthenticatedClient` (Phase 1a); `SyncGraph` (Task 11).
- Produces:
  - `fd_application`:
    - `PackOffer({required String contentVersion, required String manifest, required String signature})`
    - `abstract interface class ContentUpdates { Future<PackOffer?> latest({required String appVersion}); Future<Uint8List> file(String sha256); }`
    - `PackFile({required String path, required String sha256, required int size})`; `VerifiedManifest({required String contentVersion, required List<PackFile> files})` with `VerifiedManifest.parse(String manifest)` (throws `FormatException`, including for a path outside the pack)
    - `abstract interface class PackInstaller { Future<VerifiedManifest?> verify(PackOffer offer); Future<bool> isInstalled(String contentVersion); Future<bool> reuse(String contentVersion, PackFile file); Future<bool> put(String contentVersion, PackFile file, Uint8List bytes); Future<void> commit(String contentVersion, PackOffer offer); }`
    - `sealed class PackUpdateOutcome` (`NoPackUpdate`, `PackStaged(contentVersion, {downloadedBytes})`, `PackRejected(reason)`, `PackUpdateUnavailable(message)`); `UpdateContentPack({required ContentUpdates updates, required PackInstaller installer, required String appVersion})`
    - testing: `FakeContentUpdates`, `InMemoryPackInstaller`
  - `fd_content`: `DirectoryPackInstaller(Directory root, {required List<int> publicKey}) implements PackInstaller`; `static List<DirectoryPackSource> installedPacks(Directory root)`
  - `fd_data`: `ManifestClient({required Uri baseUrl, required http.Client httpClient}) implements ContentUpdates`
  - `farmer_app`: `AppConfig.packPublicKey` (`--dart-define=FASOL_PACK_PUBLIC_KEY`, base64 raw Ed25519). Without it the phone never downloads a pack.

- [ ] **Step 1: Write the failing use-case tests** — `mobile/packages/fd_application/test/content/update_content_pack_test.dart`

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:test/test.dart';

const version = 'fixture-rice@0.2.0';
final packSha = '1' * 64;
final clipSha = 'a' * 64;
final clipPath = 'audio/$clipSha.opus';
final packJson = Uint8List.fromList(utf8.encode('{"format":1}'));
final clip = Uint8List.fromList([1, 2, 3]);

String manifest({String path = 'pack.json', String contentVersion = version}) => jsonEncode({
  'format': 1,
  'content_version': contentVersion,
  'pack_id': 'fixture-rice',
  'version': '0.2.0',
  'min_app_version': '0.1.0',
  'files': [
    {'path': path, 'sha256': packSha, 'size': packJson.length},
    {'path': clipPath, 'sha256': clipSha, 'size': clip.length},
  ],
});

PackOffer offer() =>
    PackOffer(contentVersion: version, manifest: manifest(), signature: 'c2ln');

UpdateContentPack update(ContentUpdates updates, PackInstaller installer) =>
    UpdateContentPack(updates: updates, installer: installer, appVersion: '0.1.0');

void main() {
  late FakeContentUpdates updates;

  setUp(() {
    updates = FakeContentUpdates(
      offer: offer(),
      files: {packSha: packJson, clipSha: clip},
    );
  });

  test('nothing newer on the server: nothing to do', () async {
    expect(
      await update(FakeContentUpdates(), InMemoryPackInstaller())(),
      isA<NoPackUpdate>(),
    );
  });

  test('a verified pack is downloaded, staged and committed', () async {
    final installer = InMemoryPackInstaller();

    final outcome = await update(updates, installer)();

    expect(
      outcome,
      isA<PackStaged>()
          .having((s) => s.contentVersion, 'contentVersion', version)
          .having((s) => s.downloadedBytes, 'downloadedBytes', packJson.length + clip.length),
    );
    expect(installer.installed[version]!.keys, {'pack.json', clipPath});
  });

  test('an installed version is not downloaded again', () async {
    final installer = InMemoryPackInstaller()..installed[version] = {};

    expect(await update(updates, installer)(), isA<NoPackUpdate>());
    expect(updates.downloaded, isEmpty);
  });

  test('a manifest that does not verify is rejected, and nothing is kept', () async {
    final installer = InMemoryPackInstaller(trusts: false);

    expect(await update(updates, installer)(), isA<PackRejected>());
    expect(installer.installed, isEmpty);
    expect(updates.downloaded, isEmpty);
  });

  test('a file that does not match is rejected, and nothing is committed', () async {
    final installer = InMemoryPackInstaller(rejectsFiles: true);

    expect(await update(updates, installer)(), isA<PackRejected>());
    expect(installer.installed, isEmpty);
  });

  test('a clip another installed pack has is copied, not downloaded', () async {
    final installer = InMemoryPackInstaller()
      ..installed['fixture-rice@0.1.0'] = {clipPath: clip};

    await update(updates, installer)();

    expect(updates.downloaded, [packSha]);
  });

  test('no network is not a rejection', () async {
    expect(
      await update(FakeContentUpdates(offline: true), InMemoryPackInstaller())(),
      isA<PackUpdateUnavailable>(),
    );
  });

  group('VerifiedManifest.parse', () {
    test('reads the pack files', () {
      final parsed = VerifiedManifest.parse(manifest());
      expect(parsed.contentVersion, version);
      expect([for (final f in parsed.files) f.path], ['pack.json', clipPath]);
    });

    test('refuses a path outside the pack', () {
      expect(
        () => VerifiedManifest.parse(manifest(path: '../../escape.json')),
        throwsFormatException,
      );
    });

    test('refuses a content version that could name a directory', () {
      expect(
        () => VerifiedManifest.parse(manifest(contentVersion: '../x@1.0.0')),
        throwsFormatException,
      );
    });
  });
}
```

Run: `cd mobile/packages/fd_application && fvm dart test test/content`
Expected: compile errors (`UpdateContentPack`, `PackOffer` … undefined).

- [ ] **Step 2: The ports, the use case, and the fakes**

`mobile/packages/fd_application/lib/src/content/ports/content_updates.dart`:

```dart
import 'dart:typed_data';

// The newest pack the server has for this app version (contracts/content/v1).
final class PackOffer {
  const PackOffer({
    required this.contentVersion,
    required this.manifest,
    required this.signature,
  });

  final String contentVersion;

  // The exact signed text of manifest.json. Verified before it is parsed.
  final String manifest;

  // Base64 Ed25519 over manifest's UTF-8 bytes.
  final String signature;
}

// The server side of pack updates. fd_data implements it: all network IO lives there
// (plan §3.1). Both calls throw SyncFailure when the answer can't be had.
abstract interface class ContentUpdates {
  // Null when the server has nothing this app version can read.
  Future<PackOffer?> latest({required String appVersion});

  Future<Uint8List> file(String sha256);
}
```

`mobile/packages/fd_application/lib/src/content/ports/pack_installer.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'content_updates.dart';

final class PackFile {
  const PackFile({required this.path, required this.sha256, required this.size});

  final String path;
  final String sha256;
  final int size;
}

// A manifest whose signature verified (contracts/content/v1/pack-manifest.schema.json).
final class VerifiedManifest {
  VerifiedManifest({required this.contentVersion, required List<PackFile> files})
    : files = List.unmodifiable(files);

  static final _contentVersion = RegExp(r'^[a-z0-9-]+@[0-9]+\.[0-9]+\.[0-9]+$');
  static final _path = RegExp(r'^(pack\.json|audio/[0-9a-f]{64}\.opus)$');
  static final _sha = RegExp(r'^[0-9a-f]{64}$');

  // Anything but a format-1 manifest, including a path outside the pack or a content
  // version that could name another directory, is a FormatException.
  factory VerifiedManifest.parse(String manifest) {
    final json = jsonDecode(manifest);
    if (json is! Map<String, Object?> || json['format'] != 1) {
      throw const FormatException('not a format-1 pack manifest');
    }
    final contentVersion = json['content_version'];
    if (contentVersion is! String || !_contentVersion.hasMatch(contentVersion)) {
      throw FormatException('bad content_version: $contentVersion');
    }
    final files = [
      for (final entry in (json['files'] as List?) ?? const [])
        switch (entry) {
          {'path': final String path, 'sha256': final String sha, 'size': final int size}
              when _path.hasMatch(path) && _sha.hasMatch(sha) && size >= 0 =>
            PackFile(path: path, sha256: sha, size: size),
          _ => throw FormatException('bad manifest entry: $entry'),
        },
    ];
    if (files.isEmpty) throw const FormatException('a manifest lists files');
    return VerifiedManifest(contentVersion: contentVersion, files: files);
  }

  final String contentVersion;
  final List<PackFile> files;
}

// Where installed packs live on the device. fd_content implements it.
abstract interface class PackInstaller {
  // The manifest, if its signature verifies against the pack-signing key; else null.
  Future<VerifiedManifest?> verify(PackOffer offer);

  Future<bool> isInstalled(String contentVersion);

  // Stages a file an installed pack already has. False when none does.
  Future<bool> reuse(String contentVersion, PackFile file);

  // Stages a downloaded file. False when its bytes don't match the manifest.
  Future<bool> put(String contentVersion, PackFile file, Uint8List bytes);

  // Moves the staged pack into place; the shelf reads it at the next app start
  // (decision P1b-18).
  Future<void> commit(String contentVersion, PackOffer offer);
}
```

`mobile/packages/fd_application/lib/src/content/use_cases/update_content_pack.dart`:

```dart
import '../../sync/ports/sync_gateway.dart';
import '../ports/content_updates.dart';
import '../ports/pack_installer.dart';

sealed class PackUpdateOutcome {
  const PackUpdateOutcome();
}

final class NoPackUpdate extends PackUpdateOutcome {
  const NoPackUpdate();
}

final class PackStaged extends PackUpdateOutcome {
  const PackStaged(this.contentVersion, {required this.downloadedBytes});

  final String contentVersion;

  // Against the 3 MB incremental budget (PRD §19).
  final int downloadedBytes;
}

final class PackRejected extends PackUpdateOutcome {
  const PackRejected(this.reason);

  final String reason;
}

final class PackUpdateUnavailable extends PackUpdateOutcome {
  const PackUpdateUnavailable(this.message);

  final String message;
}

// Brings the newest signed pack onto the device (plan §4.3–4.4). The signature is checked
// before the manifest is parsed; only files no installed pack has are downloaded; the
// pack is staged for the next app start (decision P1b-18).
final class UpdateContentPack {
  const UpdateContentPack({
    required this.updates,
    required this.installer,
    required this.appVersion,
  });

  final ContentUpdates updates;
  final PackInstaller installer;
  final String appVersion;

  Future<PackUpdateOutcome> call() async {
    try {
      final offer = await updates.latest(appVersion: appVersion);
      if (offer == null || await installer.isInstalled(offer.contentVersion)) {
        return const NoPackUpdate();
      }
      final manifest = await installer.verify(offer);
      if (manifest == null || manifest.contentVersion != offer.contentVersion) {
        return const PackRejected('the manifest signature does not verify');
      }
      var downloaded = 0;
      for (final file in manifest.files) {
        if (await installer.reuse(manifest.contentVersion, file)) continue;
        final bytes = await updates.file(file.sha256);
        if (!await installer.put(manifest.contentVersion, file, bytes)) {
          return PackRejected('${file.path} does not match its sha256');
        }
        downloaded += bytes.length;
      }
      await installer.commit(manifest.contentVersion, offer);
      return PackStaged(manifest.contentVersion, downloadedBytes: downloaded);
    } on SyncFailure catch (failure) {
      return PackUpdateUnavailable(failure.message);
    }
  }
}
```

In `mobile/packages/fd_application/lib/fd_application.dart`, add:

```dart
export 'src/content/ports/content_updates.dart';
export 'src/content/ports/pack_installer.dart';
export 'src/content/use_cases/update_content_pack.dart';
```

In `mobile/packages/fd_application/lib/src/testing/in_memory.dart`, add `import 'dart:typed_data';`, `import '../content/ports/content_updates.dart';` and `import '../content/ports/pack_installer.dart';`, then append:

```dart
final class FakeContentUpdates implements ContentUpdates {
  FakeContentUpdates({this.offer, this.files = const {}, this.offline = false});

  PackOffer? offer;
  final Map<String, Uint8List> files;
  final bool offline;
  final downloaded = <String>[];

  @override
  Future<PackOffer?> latest({required String appVersion}) async {
    if (offline) throw const SyncFailure('offline');
    return offer;
  }

  @override
  Future<Uint8List> file(String sha256) async {
    if (offline) throw const SyncFailure('offline');
    downloaded.add(sha256);
    return files[sha256]!;
  }
}

// The real signature and hash checks are fd_content's; these flags stand in for them.
final class InMemoryPackInstaller implements PackInstaller {
  InMemoryPackInstaller({this.trusts = true, this.rejectsFiles = false});

  final bool trusts;
  final bool rejectsFiles;

  // Content version → path → bytes.
  final installed = <String, Map<String, Uint8List>>{};
  final _staged = <String, Map<String, Uint8List>>{};

  @override
  Future<VerifiedManifest?> verify(PackOffer offer) async =>
      trusts ? VerifiedManifest.parse(offer.manifest) : null;

  @override
  Future<bool> isInstalled(String contentVersion) async =>
      installed.containsKey(contentVersion);

  @override
  Future<bool> reuse(String contentVersion, PackFile file) async {
    if (!file.path.startsWith('audio/')) return false;
    for (final pack in installed.values) {
      if (pack[file.path] case final bytes?) {
        (_staged[contentVersion] ??= {})[file.path] = bytes;
        return true;
      }
    }
    return false;
  }

  @override
  Future<bool> put(String contentVersion, PackFile file, Uint8List bytes) async {
    if (rejectsFiles || bytes.length != file.size) return false;
    (_staged[contentVersion] ??= {})[file.path] = bytes;
    return true;
  }

  @override
  Future<void> commit(String contentVersion, PackOffer offer) async =>
      installed[contentVersion] = _staged.remove(contentVersion) ?? {};
}
```

Run: `cd mobile/packages/fd_application && fvm dart test`
Expected: all pass, including the 10 new ones.

- [ ] **Step 3: The installer on disk** — test first

In `mobile/packages/fd_content/pubspec.yaml`, add under `dependencies:` `crypto: ^3.0.7` (the constraint `fd_domain` already uses) and `cryptography: 2.9.0`. Run `cd mobile && fvm dart pub get`.

`mobile/packages/fd_content/test/pack_installer_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:fd_application/fd_application.dart';
import 'package:fd_content/fd_content.dart';
import 'package:test/test.dart';

final baseline = DirectoryPackSource(Directory('test/fixtures/baseline'));

// Signs offers the way `fasol-content sign` does.
final class Signer {
  Signer._(this._pair, this.publicKey);

  static Future<Signer> make() async {
    final pair = await Ed25519().newKeyPair();
    return Signer._(pair, (await pair.extractPublicKey()).bytes);
  }

  final SimpleKeyPair _pair;
  final List<int> publicKey;

  Future<PackOffer> offer(String version, Map<String, List<int>> files) async {
    final manifest = jsonEncode({
      'format': 1,
      'content_version': 'fixture-rice@$version',
      'pack_id': 'fixture-rice',
      'version': version,
      'min_app_version': '0.1.0',
      'files': [
        for (final MapEntry(key: path, value: bytes) in files.entries)
          {'path': path, 'sha256': '${sha256.convert(bytes)}', 'size': bytes.length},
      ],
    });
    final signature = await Ed25519().sign(utf8.encode(manifest), keyPair: _pair);
    return PackOffer(
      contentVersion: 'fixture-rice@$version',
      manifest: manifest,
      signature: base64Encode(signature.bytes),
    );
  }
}

// The baseline pack.json under a new version.
Future<Uint8List> packJson(String version) async {
  final json =
      jsonDecode(await baseline.readString('pack.json')) as Map<String, Object?>;
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode({...json, 'version': version, 'content_version': 'fixture-rice@$version'}),
    ),
  );
}

void main() {
  late Directory root;
  late Signer signer;
  late DirectoryPackInstaller installer;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fd_packs');
    addTearDown(() => root.delete(recursive: true));
    signer = await Signer.make();
    installer = DirectoryPackInstaller(root, publicKey: signer.publicKey);
  });

  Future<void> install(PackOffer offer, Map<String, List<int>> files) async {
    final manifest = (await installer.verify(offer))!;
    for (final file in manifest.files) {
      final staged = await installer.put(
        offer.contentVersion,
        file,
        Uint8List.fromList(files[file.path]!),
      );
      expect(staged, isTrue);
    }
    await installer.commit(offer.contentVersion, offer);
  }

  test("a signed offer verifies; another key's does not", () async {
    final files = {'pack.json': await packJson('0.2.0')};

    expect(await installer.verify(await signer.offer('0.2.0', files)), isNotNull);
    final stranger = await Signer.make();
    expect(await installer.verify(await stranger.offer('0.2.0', files)), isNull);
  });

  test('a changed manifest does not verify', () async {
    final offer = await signer.offer('0.2.0', {'pack.json': await packJson('0.2.0')});
    final tampered = PackOffer(
      contentVersion: offer.contentVersion,
      manifest: offer.manifest.replaceAll('0.1.0', '9.9.9'),
      signature: offer.signature,
    );

    expect(await installer.verify(tampered), isNull);
  });

  test('a path outside the pack is refused, even when signed', () async {
    expect(
      await installer.verify(await signer.offer('0.2.0', {'../escape.json': [1]})),
      isNull,
    );
  });

  test('bytes that do not match the manifest are not staged', () async {
    final offer = await signer.offer('0.2.0', {'pack.json': await packJson('0.2.0')});
    final [file] = (await installer.verify(offer))!.files;

    expect(await installer.put(offer.contentVersion, file, Uint8List.fromList([0])), isFalse);
  });

  test('a committed pack is on the shelf at the next start', () async {
    final files = {'pack.json': await packJson('0.2.0')};
    await install(await signer.offer('0.2.0', files), files);

    expect(await installer.isInstalled('fixture-rice@0.2.0'), isTrue);
    expect(DirectoryPackInstaller.installedPacks(root), hasLength(1));
    final shelf = await PackShelf.open([
      baseline,
      ...DirectoryPackInstaller.installedPacks(root),
    ], appVersion: '0.1.0');
    expect(PackAgronomyRules(shelf).activeVersion, 'fixture-rice@0.2.0');
  });

  test('a clip an installed pack already has is copied, not downloaded', () async {
    final clip = [7, 7, 7];
    final clipPath = 'audio/${sha256.convert(clip)}.opus';
    final first = {'pack.json': await packJson('0.2.0'), clipPath: clip};
    await install(await signer.offer('0.2.0', first), first);

    final second = await signer.offer('0.3.0', {
      'pack.json': await packJson('0.3.0'),
      clipPath: clip,
    });
    final manifest = (await installer.verify(second))!;

    expect(
      await installer.reuse(
        second.contentVersion,
        manifest.files.singleWhere((f) => f.path == clipPath),
      ),
      isTrue,
    );
    expect(
      await installer.reuse(
        second.contentVersion,
        manifest.files.singleWhere((f) => f.path == 'pack.json'),
      ),
      isFalse,
    );
  });
}
```

Run: `cd mobile/packages/fd_content && fvm dart test test/pack_installer_test.dart`
Expected: compile error (`DirectoryPackInstaller` undefined).

`mobile/packages/fd_content/lib/src/pack_installer.dart`:

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:fd_application/fd_application.dart';

import 'pack_source.dart';

// Installed pack updates under one directory (decision P1b-18):
//   <root>/<content_version>/          a committed pack: pack.json, audio/, manifest.*
//   <root>/.staging/<content_version>/ a pack being downloaded
// A pack moves into place only when every file is there and checked.
final class DirectoryPackInstaller implements PackInstaller {
  DirectoryPackInstaller(this.root, {required List<int> publicKey})
    : _publicKey = SimplePublicKey(publicKey, type: KeyPairType.ed25519);

  static const _staging = '.staging';

  final Directory root;
  final SimplePublicKey _publicKey;

  // The committed packs, for PackShelf.open at app start.
  static List<DirectoryPackSource> installedPacks(Directory root) => [
    if (root.existsSync())
      for (final dir in root.listSync().whereType<Directory>())
        if (!dir.path.endsWith('${Platform.pathSeparator}$_staging') &&
            File('${dir.path}/pack.json').existsSync())
          DirectoryPackSource(dir),
  ];

  @override
  Future<VerifiedManifest?> verify(PackOffer offer) async {
    try {
      final verified = await Ed25519().verify(
        utf8.encode(offer.manifest),
        signature: Signature(base64Decode(offer.signature), publicKey: _publicKey),
      );
      return verified ? VerifiedManifest.parse(offer.manifest) : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<bool> isInstalled(String contentVersion) =>
      Directory(_committed(contentVersion)).exists();

  // Only clips are named by their content, so only clips are shared between packs.
  @override
  Future<bool> reuse(String contentVersion, PackFile file) async {
    if (!file.path.startsWith('audio/')) return false;
    for (final pack in installedPacks(root)) {
      final source = File('${pack.root.path}/${file.path}');
      if (await source.exists()) {
        final target = File('${_staged(contentVersion)}/${file.path}');
        await target.parent.create(recursive: true);
        await source.copy(target.path);
        return true;
      }
    }
    return false;
  }

  @override
  Future<bool> put(String contentVersion, PackFile file, Uint8List bytes) async {
    if (bytes.length != file.size || '${sha256.convert(bytes)}' != file.sha256) {
      return false;
    }
    final target = File('${_staged(contentVersion)}/${file.path}');
    await target.parent.create(recursive: true);
    await target.writeAsBytes(bytes, flush: true);
    return true;
  }

  @override
  Future<void> commit(String contentVersion, PackOffer offer) async {
    final staged = Directory(_staged(contentVersion));
    await File('${staged.path}/manifest.json').writeAsString(offer.manifest);
    await File('${staged.path}/manifest.sig').writeAsString(offer.signature);
    await staged.rename(_committed(contentVersion));
  }

  String _staged(String contentVersion) => '${root.path}/$_staging/$contentVersion';

  String _committed(String contentVersion) => '${root.path}/$contentVersion';
}
```

In `mobile/packages/fd_content/lib/fd_content.dart`, add `export 'src/pack_installer.dart';`.

Run: `cd mobile/packages/fd_content && fvm dart analyze && fvm dart test`
Expected: all pass, including the 6 new ones.

- [ ] **Step 4: The manifest client** — test first

`mobile/packages/fd_data/test/content/manifest_client_test.dart`:

```dart
import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

final api = Uri.parse('http://api.test');
final sha = 'ab' * 32;

ManifestClient client(Future<http.Response> Function(http.Request) answer) =>
    ManifestClient(baseUrl: api, httpClient: MockClient(answer));

void main() {
  test('reads an offer, asking for this app version', () async {
    late Uri asked;
    final offer = (await client((request) async {
      asked = request.url;
      return http.Response(
        jsonEncode({
          'content_version': 'fixture-rice@0.2.0',
          'manifest': '{"format":1}\n',
          'signature': 'c2ln',
        }),
        200,
      );
    }).latest(appVersion: '0.1.0'))!;

    expect(asked.path, '/v1/manifest');
    expect(asked.queryParameters, {'app_version': '0.1.0'});
    expect(
      (offer.contentVersion, offer.manifest, offer.signature),
      ('fixture-rice@0.2.0', '{"format":1}\n', 'c2ln'),
    );
  });

  test('204 means nothing newer', () async {
    expect(
      await client((_) async => http.Response('', 204)).latest(appVersion: '0.1.0'),
      isNull,
    );
  });

  test('a server error or a broken body is a SyncFailure', () async {
    await expectLater(
      client((_) async => http.Response('', 500)).latest(appVersion: '0.1.0'),
      throwsA(isA<SyncFailure>()),
    );
    await expectLater(
      client((_) async => http.Response('not json', 200)).latest(appVersion: '0.1.0'),
      throwsA(isA<SyncFailure>()),
    );
  });

  test('no network is a SyncFailure', () async {
    await expectLater(
      client((_) async => throw http.ClientException('offline')).latest(appVersion: '0.1.0'),
      throwsA(isA<SyncFailure>()),
    );
  });

  test('downloads a file by its hash', () async {
    late Uri asked;
    final bytes = await client((request) async {
      asked = request.url;
      return http.Response.bytes([1, 2, 3], 200);
    }).file(sha);

    expect(asked.path, '/v1/content/files/$sha');
    expect(bytes, [1, 2, 3]);
  });

  test('a missing file is a SyncFailure', () async {
    await expectLater(
      client((_) async => http.Response('', 404)).file(sha),
      throwsA(isA<SyncFailure>()),
    );
  });
}
```

`mobile/packages/fd_data/lib/src/content/manifest_client.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:http/http.dart' as http;

// GET /v1/manifest and GET /v1/content/files/{sha256} (contracts/content/v1). Anything
// but a good answer becomes a SyncFailure, so a bad response never crashes the
// background worker (the Phase 1a fix wave's rule).
final class ManifestClient implements ContentUpdates {
  ManifestClient({required this.baseUrl, required http.Client httpClient})
    : _http = httpClient;

  final Uri baseUrl;
  final http.Client _http;

  @override
  Future<PackOffer?> latest({required String appVersion}) async {
    final response = await _get(
      baseUrl
          .resolve('/v1/manifest')
          .replace(queryParameters: {'app_version': appVersion}),
    );
    if (response.statusCode == 204) return null;
    if (response.statusCode != 200) {
      throw SyncFailure('manifest: HTTP ${response.statusCode}');
    }
    try {
      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
      return PackOffer(
        contentVersion: json['content_version']! as String,
        manifest: json['manifest']! as String,
        signature: json['signature']! as String,
      );
    } on Object {
      throw const SyncFailure('manifest: malformed response');
    }
  }

  @override
  Future<Uint8List> file(String sha256) async {
    final response = await _get(baseUrl.resolve('/v1/content/files/$sha256'));
    if (response.statusCode != 200) {
      throw SyncFailure('pack file $sha256: HTTP ${response.statusCode}');
    }
    return response.bodyBytes;
  }

  Future<http.Response> _get(Uri url) async {
    try {
      return await _http.get(url);
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
  }
}
```

In `mobile/packages/fd_data/lib/fd_data.dart`, add `export 'src/content/manifest_client.dart';`.

Run: `cd mobile/packages/fd_data && fvm dart test -x integration && cd ../.. && fvm dart run tool/check_layers.dart`
Expected: all pass; `check_layers: OK` (fd_content and fd_data still don't depend on each other).

- [ ] **Step 5: Wire it into the app and the background worker**

In `mobile/apps/farmer_app/lib/bootstrap/config.dart`, add:

```dart
  // Base64 raw Ed25519 public key that signs this flavor's packs (Task 13). Empty: the
  // phone never downloads a pack update.
  static const packPublicKey = String.fromEnvironment('FASOL_PACK_PUBLIC_KEY');
```

In `mobile/apps/farmer_app/lib/bootstrap/bootstrap.dart`, add `import 'dart:io';` if it's missing. Make `final files = await platform.filesDir();` the second line (after `platform`). Replace the `PackShelf.open` call with:

```dart
  final shelf = await PackShelf.open([
    AssetPackSource(rootBundle, 'assets/packs/baseline'),
    // Updates staged by the background worker become active here, at app start (P1b-18).
    ...DirectoryPackInstaller.installedPacks(Directory('$files/packs')),
  ], appVersion: AppConfig.appVersion);
```

and make the database line `FasolDatabase.file(File('$files/fasol.sqlite'))`.

In `mobile/apps/farmer_app/lib/bootstrap/sync_graph.dart`:
- add `import 'dart:convert';` and `import 'package:fd_content/fd_content.dart';`;
- add a field and constructor parameter `final UpdateContentPack? _updatePack;`, making the private constructor `SyncGraph._(this._db, this._credentials, this._http, this._syncNow, this._updatePack);`;
- in `open`, take `final files = await platform.filesDir();` first, and open the database with `File('$files/fasol.sqlite')`;
- pass this as the last argument to `SyncGraph._`:

```dart
      AppConfig.packPublicKey.isEmpty
          ? null
          : UpdateContentPack(
              updates: ManifestClient(baseUrl: api, httpClient: authed),
              installer: DirectoryPackInstaller(
                Directory('$files/packs'),
                publicKey: base64Decode(AppConfig.packPublicKey),
              ),
              appVersion: AppConfig.appVersion,
            ),
```

- replace `run` with:

```dart
  // One pass, once the device is enrolled; then any newer signed pack is staged.
  // Before enrolment, events wait (plan §4.3).
  Future<SyncReport?> run() async {
    if (await _credentials.read() == null) return null;
    final report = await _syncNow();
    await _updatePack?.call();
    return report;
  }
```

Run: `cd mobile && fvm dart run tool/check_layers.dart && cd apps/farmer_app && fvm flutter test && fvm flutter build apk --debug --flavor dev`
Expected: `check_layers: OK`; tests pass; the APK builds.

- [ ] **Step 6: Phone check — a pack update without an app release** (laptop backend, as in Task 11)

Publish a 0.2.0 whose Home tip says something new:

```bash
cp -r content/packs/fixture-rice /tmp/pack-0.2.0
sed -i '' 's/^version: 0.1.0$/version: 0.2.0/' /tmp/pack-0.2.0/pack.yaml
# edit ui.home.tip in /tmp/pack-0.2.0/strings/bn.yaml to a new sentence
cd content
uv run fasol-content build /tmp/pack-0.2.0 --flavor dev --dest /tmp/built-0.2.0
uv run fasol-content sign /tmp/built-0.2.0 --key ../../../mewvault/secrets/pack-signing-dev.pem
cd ../backend && uv run fasol-publish-pack /tmp/built-0.2.0 --organization-id 01920000-0000-7000-8000-0000000000a1
```

Run the app with Task 11's `--dart-define`s plus `--dart-define=FASOL_PACK_PUBLIC_KEY=<the dev public key>`, enrolled.
- [ ] Diagnose once, so a sync runs (or wait for the 15-minute run). The backend log shows `GET /v1/manifest` and `GET /v1/content/files/…`.
- [ ] Home still says the old tip: the running app never switches packs.
- [ ] Kill and reopen the app: Home says the new tip.
- [ ] A photo diagnosed before the update, opened again later, still reads the 0.1.0 copy. (Khata, Phase 3, is where this becomes visible to farmers.)

- [ ] **Step 7: Commit**

```bash
git add mobile/packages/fd_application mobile/packages/fd_content mobile/packages/fd_data mobile/apps/farmer_app
git commit -m "feat(content): signed pack updates — verify, download what changed, stage for the next start"
```

### Task 15: the Phase 1b exit test, the phone checklist, and closing Phase 1

Plan §12's Phase 1 exit criterion: **"a full diagnosis works in aeroplane mode on the cheapest phone and syncs when the network returns."** Three proofs:
1. **A vertical slice in `farmer_app`.** A widget test drives the real app from first run to a result with a step marked done. Every adapter is real except the device's edges (camera, photo files, voice, dialer, WorkManager) and the network. It then checks the case is on disk, waiting, and that one sync pass drains it.
2. **End to end against a real backend** (`fd_data`, CI's `e2e` job). An offline case goes through the real use cases and the real fixture pack: first run, diagnosis, result, a step done. Then: restart, enrol, one sync pass. Then a signed pack 0.2.0 that CI published is fetched, verified, staged under the 3 MB budget, and becomes active.
3. **On phones, in Bangla, with the network off.** The owner's S23 now. The cheapest phone (A6) when it arrives; that run is the formal exit.

**Files:**
- Create: `mobile/apps/farmer_app/test/p1b_vertical_slice_test.dart`, `mobile/packages/fd_data/test/p1b_exit_test.dart`
- Modify:
  - `mobile/packages/fd_data/pubspec.yaml` (dev: `fd_content`)
  - `.github/workflows/ci.yml` (`e2e`: sign and publish a pack 0.2.0, run the new exit test)
  - at exit: `decisions/0006-content-and-model-pack-format-v1.md`, `decisions/0002-flutter-with-native-escape-hatch.md`, `proposals/active/farmer-app-mvp/status.yaml`, `Project_Status.md`

**Interfaces:**
- Consumes: everything from Tasks 1–14, and the Phase 1a exit test's helpers (`EcdsaP256TestKey`).
- Produces: the Phase 1b exit tests and the exit checklist below.

- [ ] **Step 1: The vertical slice** — `mobile/apps/farmer_app/test/p1b_vertical_slice_test.dart`

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_content/fd_content.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Real adapters wherever a phone doesn't matter. Fakes only at the device's edges and at
// the network.
final class _Camera implements CaptureCamera {
  void Function(LumaFrame frame)? _onFrame;

  @override
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame) async {
    _onFrame = onFrame;
    return CameraStart.started;
  }

  @override
  Widget preview() => const SizedBox();

  @override
  Future<String> takePicture() async => '/cache/raw.jpg';

  @override
  Future<void> stop() async {}

  // A sharp, well-lit, leaf-like frame (a glibc LCG), for the real frame check.
  void frame() {
    var s = 12345;
    _onFrame?.call(
      LumaFrame(
        bytes: Uint8List.fromList([
          for (var i = 0; i < 64 * 64; i++)
            ((s = (s * 1103515245 + 12345) & 0x7fffffff) >> 16) & 0xff,
        ]),
        width: 64,
        height: 64,
        rowStride: 64,
      ),
    );
  }
}

final class _Photos implements EvidencePhotos {
  @override
  Future<int> freeBytes() async => 1 << 30;

  @override
  Future<String> keep(String rawPath) async => '/files/evidence/1.jpg';

  @override
  Future<void> discard(String path) async {}
}

final class _Voice implements Voice {
  final said = <String>[];

  @override
  Future<bool> say(SpokenLine line) async {
    said.add(line.key);
    return true;
  }

  @override
  Future<void> stop() async {}
}

final class _Dialer implements Dialer {
  @override
  Future<void> dial(String number) async {}
}

final class _Trigger implements SyncTrigger {
  var calls = 0;

  @override
  void syncSoon() => calls++;
}

// Each reading is 200 ms after the last, so the coach analyses every frame.
final class _TickingClock implements Clock {
  var _time = DateTime.utc(2026, 9, 28, 8);

  @override
  DateTime now() => _time = _time.add(const Duration(milliseconds: 200));
}

// The network, once it comes back.
final class _Server implements SyncGateway, MediaGateway, PullGateway {
  var _serverSeq = 0;

  @override
  Future<PushResult> push({
    required DeviceId deviceId,
    required List<CaseEvent> events,
  }) async => PushResult(
    accepted: [
      for (final e in events)
        AcceptedEvent(eventId: e.eventId, serverSeq: ++_serverSeq, duplicate: false),
    ],
    rejected: const [],
  );

  @override
  Future<void> upload(
    PendingMedia media, {
    required Future<void> Function(Uri uploadUrl) onCreated,
  }) => onCreated(Uri.parse('http://tus.test/v1/media/${media.evidenceId}'));

  @override
  Future<PullPage> pull({required int cursor, required int limit}) async => PullPage(
    events: const [],
    nextCursor: cursor,
    hasMore: false,
    serverTime: DateTime.utc(2026, 9, 28, 9),
  );
}

const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);

void main() {
  testWidgets(
    'Phase 1b exit: first run to a written case offline, drained when the network returns',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 5000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // File IO runs outside the test's fake clock.
      final (shelf, installed) = (await tester.runAsync(() async {
        final shelf = await PackShelf.open([
          DirectoryPackSource(
            Directory('../../packages/fd_content/test/fixtures/baseline'),
          ),
        ], appVersion: '0.1.0');
        Map<String, Object?> asset(String name) =>
            jsonDecode(File('assets/models/placeholder/$name').readAsStringSync())
                as Map<String, Object?>;
        return (
          shelf,
          InstalledModel(
            model: PlaceholderModel.fromJson(asset('model.json')),
            calibration: Calibration.fromJson(asset('calibration.json')),
          ),
        );
      }))!;
      final db = FasolDatabase.memory();
      addTearDown(db.close);
      final store = DriftCaseEventStore(db);
      final catalogue = PackCatalogue(shelf);
      final copy = (await catalogue.forVersion(catalogue.activeVersion))!;
      final camera = _Camera();
      final voice = _Voice();
      final trigger = _Trigger();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            catalogueProvider.overrideWithValue(catalogue),
            activeCopyProvider.overrideWithValue(copy),
            voiceProvider.overrideWithValue(voice),
            dialerProvider.overrideWithValue(_Dialer()),
            profileStoreProvider.overrideWithValue(DriftProfileStore(db)),
            idGeneratorProvider.overrideWithValue(UuidV7Ids()),
            initialProfileProvider.overrideWithValue(null),
            mediaQueueProvider.overrideWithValue(store),
            captureCameraProvider.overrideWithValue(camera),
            evidencePhotosProvider.overrideWithValue(_Photos()),
            frameQualityCheckProvider.overrideWithValue(const LaplacianFrameCheck()),
            clockProvider.overrideWithValue(_TickingClock()),
            caseEventStoreProvider.overrideWithValue(store),
            agronomyRulesProvider.overrideWithValue(PackAgronomyRules(shelf)),
            modelRegistryProvider.overrideWithValue(StaticModelRegistry(installed)),
            deviceContextProvider.overrideWithValue(device),
            syncBacklogProvider.overrideWithValue(store),
            deviceEnrolmentProvider.overrideWithValue(
              FakeDeviceEnrolment(enrolled: true),
            ),
            syncTriggerProvider.overrideWithValue(trigger),
          ],
          child: const FasolApp(),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> tapLine(String key) async {
        await tester.tap(find.text(copy.line(key)!.text));
        await tester.pumpAndSettle();
      }

      // First run: three taps to the camera.
      await tapLine(UiKeys.firstRunRoleFarmer);
      await tapLine('loc.fixture_union_1');
      await tapLine(UiKeys.allow);

      // Guided capture: a usable frame, then the shutter.
      camera.frame();
      await tester.pump();
      await tester.tap(find.byKey(const Key('shutter')));
      await tester.pumpAndSettle();

      // The result, spoken, with its plan. Then one step done.
      expect(
        voice.said,
        containsAllInOrder([
          UiKeys.resultLikely,
          'problem.blb.name',
          UiKeys.resultPlan,
          'treatment.blb.step.drain',
          UiKeys.resultSaved,
        ]),
      );
      await tester.tap(find.byKey(const Key('done-treatment.blb.step.drain')));
      await tester.pumpAndSettle();

      // All of it is on the device, waiting. Nothing touched the network.
      expect([for (final e in await store.pending(limit: 50)) e.type], [
        CaseEventType.caseOpened,
        CaseEventType.evidenceAdded,
        CaseEventType.inferenceRecorded,
        CaseEventType.diagnosisPresented,
        CaseEventType.treatmentIssued,
        CaseEventType.actionTaken,
      ]);
      expect(await store.waiting(), 7);
      expect(trigger.calls, greaterThanOrEqualTo(1));

      // The network returns: one pass drains it.
      final server = _Server();
      final report = await SyncNow(
        push: PushPendingEvents(outbox: store, gateway: server, device: device),
        upload: UploadPendingMedia(queue: store, gateway: server),
        pull: ApplyPulledEvents(gateway: server, store: store),
      )();
      expect((report.complete, report.pushed, report.uploaded), (true, 6, 1));
      expect(await store.waiting(), 0);
    },
  );
}
```

Run: `make pack && cd mobile/apps/farmer_app && fvm flutter test test/p1b_vertical_slice_test.dart`
Expected: 1 test passes.

- [ ] **Step 2: End to end against the backend** — `mobile/packages/fd_data/test/p1b_exit_test.dart`

In `mobile/packages/fd_data/pubspec.yaml`, add under `dev_dependencies:`:

```yaml
  fd_content:
    path: ../fd_content
```

```dart
@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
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
    'Phase 1b exit: an offline diagnosis with its plan syncs, and a signed pack update is staged',
    () async {
      final code = _env['FASOL_ENROLMENT_CODE'];
      final org = _env['FASOL_ORG_ID'];
      final packKey = _env['FASOL_PACK_PUBLIC_KEY'];
      if (code == null || org == null || packKey == null) {
        fail(
          'set FASOL_ORG_ID, FASOL_ENROLMENT_CODE and FASOL_PACK_PUBLIC_KEY '
          '(phase-1b-plan.md Task 15)',
        );
      }
      final device = DeviceContext(
        organizationId: OrganizationId(org),
        deviceId: DeviceId(_uuid.v7()),
      );
      final dir = await Directory.systemTemp.createTemp('fd_p1b_exit');
      addTearDown(() => dir.delete(recursive: true));
      final dbFile = File('${dir.path}/fasol.sqlite');
      final photo = File('${dir.path}/leaf.jpg')
        ..writeAsBytesSync([for (var i = 0; i < 200 * 1024; i++) i % 251]);
      final baseline = DirectoryPackSource(
        Directory('../fd_content/test/fixtures/baseline'),
      );
      final rules = PackAgronomyRules(
        await PackShelf.open([baseline], appVersion: '0.1.0'),
      );
      final models = StaticModelRegistry(
        InstalledModel(
          model: PlaceholderModel.fromJson(
            jsonDecode(
                  File(
                    '../../../contracts/fixtures/v1/placeholder/confident_blb.json',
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

      // 1. Offline: first run, a diagnosis, the result, one step done.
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
      final diagnosed =
          await DiagnosePhoto(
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
              )(imagePath: photo.path)
              as PhotoDiagnosed;
      final shown = await PresentResult(cases: cases, store: store)(
        caseId: diagnosed.caseId,
        profileId: profile.id,
        result: diagnosed.result,
      );
      expect(shown.treatment?.treatmentId, 'blb_standard');
      expect(
        await cases(
          caseId: diagnosed.caseId,
          profileId: profile.id,
          command: const TakeAction(stepKey: 'treatment.blb.step.drain'),
        ),
        isA<CaseUpdated>(),
      );

      // 2. An app restart.
      await db.close();
      db = FasolDatabase.file(dbFile);
      store = DriftCaseEventStore(db);
      addTearDown(db.close);
      expect(await store.waiting(), 7);

      // 3. Enrol, then one sync pass.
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
      expect((report.pushed, report.uploaded), (6, 1));
      expect(await store.waiting(), 0);

      // 4. The signed pack 0.2.0 that CI published reaches the device.
      final packs = Directory('${dir.path}/packs');
      final update = await UpdateContentPack(
        updates: ManifestClient(baseUrl: api, httpClient: authed),
        installer: DirectoryPackInstaller(packs, publicKey: base64Decode(packKey)),
        appVersion: '0.1.0',
      )();
      expect(
        update,
        isA<PackStaged>().having((s) => s.contentVersion, 'version', 'fixture-rice@0.2.0'),
      );
      expect(
        (update as PackStaged).downloadedBytes,
        lessThan(3 * 1024 * 1024),
        reason: 'incremental update budget (PRD §19)',
      );
      final next = await PackShelf.open([
        baseline,
        ...DirectoryPackInstaller.installedPacks(packs),
      ], appVersion: '0.1.0');
      expect(PackAgronomyRules(next).activeVersion, 'fixture-rice@0.2.0');
      expect(
        await PackAgronomyRules(next).forVersion('fixture-rice@0.1.0'),
        isNotNull,
        reason: 'the synced case keeps the pack it opened with',
      );
    },
  );
}
```

- [ ] **Step 3: CI publishes a signed pack for it** — in `.github/workflows/ci.yml`, job `e2e`

Run it for content changes too:

```yaml
    if: needs.changes.outputs.mobile == 'true' || needs.changes.outputs.backend == 'true' || needs.changes.outputs.content == 'true'
```

Add this step before `start the backend`:

```yaml
      - name: a signed pack 0.2.0 to publish (a throwaway key that dies with the runner)
        working-directory: content
        run: |
          uv sync --locked
          cp -r packs/fixture-rice "$RUNNER_TEMP/pack"
          sed -i 's/^version: 0.1.0$/version: 0.2.0/' "$RUNNER_TEMP/pack/pack.yaml"
          uv run fasol-content build "$RUNNER_TEMP/pack" --flavor dev --dest "$RUNNER_TEMP/built"
          public_key=$(uv run fasol-content keygen --private-out "$RUNNER_TEMP/pack-signing.pem")
          uv run fasol-content sign "$RUNNER_TEMP/built" --key "$RUNNER_TEMP/pack-signing.pem"
          echo "FASOL_PACK_SIGNING_PUBLIC_KEY=$public_key" >> "$GITHUB_ENV"
          echo "FASOL_PACK_PUBLIC_KEY=$public_key" >> "$GITHUB_ENV"
```

Add this step after `start SeaweedFS and tusd, and issue an enrolment code`:

```yaml
      - name: publish the pack
        working-directory: backend
        run: uv run fasol-publish-pack "$RUNNER_TEMP/built" --organization-id "$FASOL_ORG_ID"
```

Rename the Dart step to `Phase 0, 1a and 1b exit tests`. It already runs `dart test -t integration` in `fd_data`, which now includes `p1b_exit_test.dart`.

Locally, run the same test with the stack from Task 11 plus a published pack (Task 14, Step 6):

```bash
cd mobile/packages/fd_data
FASOL_ORG_ID=01920000-0000-7000-8000-0000000000a1 \
FASOL_ENROLMENT_CODE=<code> FASOL_PACK_PUBLIC_KEY=<dev public key> \
  fvm dart test -t integration test/p1b_exit_test.dart
```

Expected: 1 test passes. Push, and CI's `e2e` passes on a clean runner.

- [ ] **Step 4: Commit**

```bash
git add mobile/apps/farmer_app/test mobile/packages/fd_data .github/workflows/ci.yml
git commit -m "test(app): Phase 1b exit — offline vertical slice, and end to end with a signed pack update"
```

- [ ] **Step 5: The phone checklist** — the S23 now; the cheapest phone (A6) for the formal exit

In Bangla, network off unless the item says otherwise. Note each result in `status.yaml`.
- [ ] Fresh install: three taps and under 90 seconds to the camera (flows §2).
- [ ] Aeroplane mode: five photos walk the demo script, and each answer is spoken in full. "Ask a person" dials the call centre offline.
- [ ] Every screen speaks on entry; repeat works; with the TTS voice uninstalled, the "sound not available" marker shows.
- [ ] Kill the app on the result screen, then reopen it: it opens on Home, and the case is on disk (Task 10, Step 9).
- [ ] Storage nearly full: the warning comes before the camera, and "clear sent photos" frees space. (Hard to stage on the S23; required on the cheapest phone.)
- [ ] Network back: the backlog badge clears within 30 minutes. The backend has every event and the photo.
- [ ] Swipe the app away with a backlog, then bring the network back: it drains without the app being opened.
- [ ] A published pack 0.2.0 shows its new tip after a restart (Task 14, Step 6).
- [ ] Note the photo-to-answer time (Sentry breadcrumb, or `flutter logs`) and the cold-start time.
- [ ] Friday demo on the phone with the network off (plan §12, weekly rhythm).

- [ ] **Step 6: Close the phase**

- In `decisions/0006-content-and-model-pack-format-v1.md`, update "Consequences" for P1b-4 (the runtime format), Ed25519 signing, and P1b-17 (packs in Postgres).
- In `decisions/0002-flutter-with-native-escape-hatch.md`, record S1, S4 and S5 once they are measured on the day-1 phones.
- Update `status.yaml` (`phase_plans.phase-1b`, results, open items), `Project_Status.md` and `log.md`.

## Phase 1b exit checklist

- [ ] The owner has confirmed decisions P1b-1 to P1b-20, or changed them before Task 1 starts. P1b-17 changes plan §3.
- [ ] Tasks 1–15 are merged; `ci-ok` is green on `main`; `e2e` runs the Phase 1b exit test.
- [ ] The vertical-slice test and the end-to-end exit test pass.
- [ ] The phone checklist passes on the S23, and on the cheapest phone once A6 lands. The cheapest-phone run is the formal Phase 1 exit (plan §12).
- [ ] The contract changes merged: content-pack v1 additions, five payload schemas, `content/v1`.
- [ ] `app-v0.1.0` built by `mobile-release`: download ≤ 40 MB on the low-end spec, 16 KB aligned. The owner has done the internal-track dry run (A7) by week 6.
- [ ] The Phase 1a open threads are decided before Phase 2 is planned: media ownership check, consent publish-once race, a server-side dead-letter table, and a retryable "forbidden".
- [ ] ADR-0006 and ADR-0002 are updated; `status.yaml`, `Project_Status.md` and `log.md` are current.
- [ ] `phase-2-plan.md` is written.

---

## Self-review record

**Spec coverage** (plan §12 Phase 1 and §2.1, the parts in 1b):

| Spec item | Task |
|---|---|
| `fd_content` runtime: install and verify, `Catalogue` | T3, T14 |
| `SpokenText`, `SpokenScreen`; full audio on every screen, enforced in CI (#23) | T4 (kit, raw-string check), T1 (validator), T6 (pack has every key) |
| Home shell and bottom nav (PRD §21) | T6 |
| First run, including the role question (#1) | T7 |
| Guided capture and the quality screen (#3) | T8 |
| DecisionPolicy and placeholder; provisional result (#4, #5) | T9 (Phase 0's policy) |
| Result core: diagnosis, band picture, other possibilities, typical signs, treatment steps with `action_taken`, "do not", act within, cost (#8, #9 bands, #11 steps) | T10 (with T1 `act_within_key`, T2 payloads) |
| Silent field record (#20, P1 part) | T7 (store), T9 (made at the first diagnosis) |
| Backend: content | T13 |
| Android Keystore `DeviceKey`, sealed `CredentialStore` (1a → 1b) | T5, T11 |
| WorkManager-driven sync (#22 in the background) | T11 |
| Flutter Sentry; observability (#46, P1 part) | T12 |
| First internal-track release (week 6) | T12 (the build), A7 (owner) |
| "Ask a person" at every confidence level | T6, T8, T10 (P1b-10) |
| Cross-cutting states (flows §15): offline never blocks; syncing count; determinate loading; model unsure and out of scope as their own screens; camera denied; storage full; audio unavailable; spoken empty states | T11, T11, T9, T10, T8, T8, T4, T6 |

**Deliberate deviations** (P1b-17 aside, none changes an approved decision):
1. **Stale-content marker** (flows §15, "older than the pack's freshness window") is not in 1b. A built pack doesn't record its build date yet. Phase 2 adds `built_at` to the built pack and the marker.
2. **Day-one metrics beyond crashes and photo-to-answer time** (outbox age, dead-letter count, abstention rate …) are buffered and synced from Phase 2 (T12).
3. **Component goldens** wait for the Noto Sans Bengali decision (S5 on real phones). Widget tests cover the kit's behaviour now.
4. **The 3 MB update budget** is measured at install, in the exit test (`downloadedBytes`), not refused at build time. A build check becomes meaningful when real audio lands (A4).
5. **Language, crop, district and upazila** are answered for the farmer whenever there is only one choice. The fixture pack has one of each.
6. **"Which field?"** is never asked in 1b: a profile has one field until Phase 3 (flows §5.3 asks only when there is more than one).
7. **"I can't take a photo"** leads to Help, not the describe path (Phase 2).
8. **The example image on the capture screen** (flows §5.2) needs the pack's reference images (`images.lock`); it comes with the Phase 2 evidence loop.
9. **No consent screen, so 1b builds are staff-only** (P1b-8). **Enrolment by typed code**, not QR (P1b-15). **No pack is ever deleted** (P1b-18).

**Placeholder scan.** Every code step has complete code. The deliberate fill-ins are environment values and owner inputs:
- `BUNDLETOOL_SHA256`, copied from bundletool's release page (T12);
- the laptop IP, the enrolment code and the dev public key in the phone checkpoints;
- the fixture call-centre number and unions (A1, A9) and the fixture Bangla copy (A3 and A4 review it);
- the provisional frame-check thresholds, which S1 tunes on the day-1 phones (T8).

**Name consistency** across Tasks 1–15:
- Content tooling: `build_pack`, `BuildError`, `sign_pack`, `new_key`; `fasol-content build | sign | keygen`; `fasol-publish-pack`.
- Domain: `TreatmentTemplate`, `TreatmentStep`, `StepKind`, `CaseRules.treatmentFor`, `QualityProblem`, `FieldId`, `CaseOpened.fieldId`, `QualityCheckFailed`, `DiagnosisPresented`, `TreatmentIssued`, `ActionTaken`, `RecordQualityFailure`, `PresentDiagnosis`, `TakeAction`, `CaseState.treatment` / `doneSteps`, `ProfileRole`, `FarmerProfile`, `FieldRecord`.
- Application: `Catalogue`, `PackCopy`, `CopyLine`, `ProblemCopy`, `LookAlike`, `Place`, `ProfileStore`, `CompleteFirstRun`, `IdGenerator.newCaseId` / `newProfileId` / `newFieldId`, `FrameQualityCheck`, `MediaQueue.purgeUploadedFiles`, `FreeUpSpace`, `DiagnosePhoto` / `PhotoDiagnosed` / `PhotoFailed` / `PhotoFailure`, `PresentResult` / `PresentedResult`, `SyncBacklog`, `DeviceEnrolment`, `EnrolmentRefused`, `ConnectDevice` / `Connected` / `ConnectRefused` / `ConnectUnavailable`, `ContentUpdates`, `PackOffer`, `PackInstaller`, `PackFile`, `VerifiedManifest`, `UpdateContentPack` / `NoPackUpdate` / `PackStaged` / `PackRejected` / `PackUpdateUnavailable`.
- Adapters: `PackSource`, `DirectoryPackSource`, `BuiltPack`, `PackShelf`, `PackAgronomyRules`, `PackCatalogue`, `compareVersions`, `DirectoryPackInstaller`, `LaplacianFrameCheck`, `StaticModelRegistry`, `DriftProfileStore`, `DeviceIdentity`, `UuidV7Ids`, `SystemClock`, `DeviceEnrolmentService`, `ManifestClient`, `FdPlatform`.
- UI: `SpokenLine`, `Voice`, `SpokenScope`, `SpokenText`, `SpokenScreen`, `BandPicture`, `ChoiceTile`, `BigButton`, `SyncBadge`, `banglaDigits`, `fasolTheme`; `UiKeys`, `Routes`, `CopyScope`, `askAPerson`, `Dialer`, `CaptureCamera`, `LumaFrame`, `CameraStart`, `EvidencePhotos`, `SyncTrigger`, `Telemetry`, `CapturedPhoto`, `CaptureCoach`, `currentDiagnosisProvider`, `resultProvider`.
- App: `AppConfig`, `bootstrap`, `AssetPackSource`, `PackVoice`, `PlatformDialer`, `PluginCaptureCamera`, `FileEvidencePhotos`, `PlatformDeviceKey`, `PlatformCredentialStore`, `SyncGraph`, `WorkmanagerSyncScheduler`, `fasolBackgroundSync`, `SentryTelemetry`.
- Backend: `Release`, `SqlContentRepository`, `ContentService`, `PublishRejected`, `load_public_key`, migration `0008_content` (after `0007_media`).
