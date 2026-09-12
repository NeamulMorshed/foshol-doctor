# Phase 1b final whole-branch review: 1958d88..f396be6 (28 commits)

Reviewer: opus. Read-only on the checkout. Report: `.superpowers/sdd/phase-1b-plan/final-review.md`.

**How the review was done.** I read the code package `review-final-1958d88..f396be6-code.diff` (16,049 lines) in five area passes:
1. contracts, backend and content;
2. fd_domain, fd_application and fd_port_contracts;
3. fd_data, fd_content, fd_inference and fd_platform, including the Kotlin;
4. fd_ui_kit, fd_farmer_ui and farmer_app, including the Android config;
5. ci.yml, mobile/tool, mobile/test, decisions/ and the status files.

For cross-cutting questions I also read files at HEAD that the diff doesn't show: `auth_session.dart`, `authenticated_client.dart`, `enrol_device.py`, `refresh_tokens.py`, and the dead-letter path in `drift_case_event_store.dart`.

**Doubts I checked in framework source.** Two doubts came up while reading. I tried a throwaway widget-test probe, but the vault's project lock blocked it outside the repo, and I removed the scratch copy. I settled both by reading the framework source that ships with this toolchain (Flutter 3.41.7 `navigator.dart`, riverpod 3.3.2). Neither is a finding:
- **`SpokenScreen.dispose()` calling `voice.stop()` does not cut off the next screen's first line** under go_router's `pushReplacement`. `DefaultTransitionDelegate.resolve` marks the replaced page `markForComplete`, with no exit animation. `_disposeRouteEntry` removes its overlay entry in the same frame, so the old `stop()` runs in `finalizeTree` before the new screen's post-frame `_speak`. This would break if a screen ever used an imperative, animated `Navigator.pushReplacement` (Minor M10).
- **A second diagnosis in the same session does not flash or speak the previous result.** On a dependency rebuild, riverpod 3.3.2 calls `asyncTransition(..., seamless: !ref.isReload)`. The state becomes `AsyncLoading` carrying the previous value, and `ResultScreen`'s `AsyncData(...)` pattern doesn't match it.

**What I didn't do.** I re-ran no suites and built no Gradle project, per the brief.

---

### Strengths

- **Pack signing is right end to end.**
  - Both the backend publish path (`content/service.py` `verify`) and the phone (`DirectoryPackInstaller.verify`) check the Ed25519 signature over the exact received bytes before parsing anything.
  - The backend stores and serves the exact signed text.
  - Listed paths are shape-checked against the contract's pattern and then confined by resolved path (`content_cli.py`).
  - Files are content-addressed. Each file's sha256 and size are checked before it is staged. A pack commits with a single rename.
  - `min_app_version` is enforced on both sides.
  - A changed republish is refused atomically, and an identical one is a no-op.
- **The cross-engine sync lease is well engineered** (`fd_data/lib/src/db/sync_lease.dart`).
  - It acquires with one statement: `INSERT … ON CONFLICT DO UPDATE … WHERE expires_at <= ?`. The affected-row count is the only truth.
  - That design avoids WAL's `SQLITE_BUSY_SNAPSHOT` trap, which is the right diagnosis.
  - Release is holder-checked and runs in `finally`.
  - It is tested with two connections on one file.
  - `SyncGraph.run` puts the pack update inside the lease, and a pack failure can never fail the pass.
- **The final secret-error mapping is correct.** Only `AEADBadTagException` means "sealed by a key that is gone"; every other Keystore error is transient and deletes nothing. It took three rounds to get there, but the result is right.
- **The domain model is clean.**
  - `TreatmentIssued` stores the resolved treatment whole, so a later pack can't rewrite advice already given.
  - A gated chemical step is rejected in the decider and has no done tap in the UI.
  - `CaseOpened` leaves out `field_id` when it is null, so Phase 0 and 1a payload hashes don't change.
  - The five frozen payload schemas ship with fixtures and precomputed hashes.
- **Offline-first holds.**
  - Every core flow is local.
  - Sync runs only in WorkManager, and `SyncTrigger` is fire-and-forget.
  - `ResultScreen` maps any load error to `NotSureView` with "ask a person".
  - Capture always resets the shutter and never traps the farmer.
- **Layering and copy are enforced mechanically.**
  - `check_layers` classifies fd_platform as an adapter, with a test.
  - fd_farmer_ui depends on no plugin or adapter.
  - The raw-string check matches across line breaks.
  - `UiKeys.all` is proved against the fixture pack.
  - The validator requires audio for every referenced key, locations included.
  - Prod refuses TTS placeholders.
- **Privacy work is careful.**
  - Backup is disabled, including device-to-device transfer on API 31+, which `allowBackup=false` alone doesn't cover.
  - Sentry runs with `sendDefaultPii = false`.
  - Photos are EXIF-stripped, and the raw camera file is deleted in `finally`.
  - Location is stored at union level only.
- **Tests and documentation are honest.**
  - `p1b_vertical_slice_test.dart` drives the real `FasolApp` over real drift, the real pack, the real frame check and the real decider, faking only the device edges and the network.
  - The new ports have contract suites.
  - The status files and ADR-0002 say plainly what has not run yet: the live exit test and the phone checklist.

---

### Issues

#### Critical (Must Fix)

**C1. `DeviceKeys.ensure()` can replace the enrolment key on a transient Keystore error, and the backend then refuses that device forever.**

Locations: `mobile/packages/fd_platform/android/src/main/kotlin/dev/fasoldoctor/fd_platform/DeviceKeys.kt:17-31` (`containsAlias` at :19, `generateKeyPair` at :27); `backend/src/fasol_api/identity/application/enrol_device.py:80-84`.

- **What's wrong.** Both `publicKeyDer()` and `sign()` call `ensure()`. `sign()` runs on every token refresh in the WorkManager isolate. `ensure()` treats "`containsAlias` returned false" as "no key" and generates a new pair under the same alias, which replaces the old entry. This is the ledger's out-of-scope `Secrets.key()` item, but on the device identity key, and the ledger does not list it.
  - On keystore1 (API 24–30), `engineContainsAlias` is built on `KeyStore.contains()`, which returns false on a daemon `RemoteException`. That is the premise the Task 11 re-review already accepted for `Secrets`.
  - My reading of AOSP is that keystore2's `getKeyMetadata` also returns null on any error other than `KEY_NOT_FOUND`. If so, API 31+ is exposed too. Confirm this on a device.
- **Why it matters.** The server keeps the old public key. The failure is silent, it is permanent, and it can destroy farmer data:
  1. The next refresh fails `bad_signature`, the backend answers 401, and `AuthSession` clears the store.
  2. Staff re-enrol. The `device_id` from `meta` is unchanged but the public key is new, so `EnrolRejected("device_taken")` comes back every time.
  3. The only ways out are an app reinstall, which deletes every unsynced event and photo in the drift DB, or a hand edit of `identity.devices`, which no tool supports.
  The trigger is rare. But the cheapest Android Go phones in the pilot population run API 27–30, and the outcome can't be undone.
- **How to fix.** Never create a key on a path that only reads or signs.
  - After `generateKeyPair`, write a marker such as `filesDir/keys/device_key.created`. Back-fill it when the alias is present and the marker is missing.
  - When the marker exists but the alias looks absent, throw. The exception reaches Dart as the ordinary `fd_platform` error, which is transient.
  - Apply the same rule to `Secrets.key()` (Secrets.kt:20-35), which covers the ledger's Secrets item.
  - Let `Secrets.write` still create the AES key when it is missing, so re-enrolment can recover a genuinely lost key; let reads never create one. Today's "lost key" detection (`getKey` returns null, a fresh key is made, then `AEADBadTagException`) is exactly the mechanism that destroys tokens on a transient error.
  - Add an item to the phone checklist: enrol, reboot, and run a refresh on an API ≤ 30 phone.

#### Important (Should Fix)

**I1. `AuthSession._refresh` loses the rotated token pair when `store.write` fails** (`mobile/packages/fd_data/lib/src/auth/auth_session.dart:76`). This is a ledger item; my verdict is before pilot.
- **The trigger is realistic.** `Secrets.write` writes a temp file (Secrets.kt:58) and fails with ENOSPC on a full 2 GB phone, the very case flows §15 designs for. C1's transient Keystore error on `key()` is another trigger.
- **The consequence.** The next pass reuses the old single-use refresh token, and `refresh_tokens.py` revokes the whole family. That gives a 401, `store.clear()`, and a silent unenrolment.
- **It is recoverable.** Only the token family is revoked, not the device, so staff can re-enrol.
- **How to fix.**
  - On the server, add a short grace window. Accept an already-used refresh token once, with a valid device signature, within about 2 minutes, and return the same successor pair.
  - On the device, keep the new pair in memory and retry the write before returning.

**I2. The backend won't start outside the source tree, or with a malformed pack key.**
- **What's wrong.** `backend/src/fasol_api/content/service.py:20-27` reads `contracts/content/v1/pack-manifest.schema.json` through `Path(__file__).parents[4]` at import time. Separately, `load_public_key` (service.py:46-49), which `create_app` calls at `main.py:107`, decodes `FASOL_PACK_SIGNING_PUBLIC_KEY` without validating it.
- **Why it matters.** Either failure stops the entire API from importing: sync, enrolment and media hooks, not just content. That contradicts the settings comment "Unset: the manifest still serves".
- **Timing.** There is no Dockerfile or deploy path in the repo yet, so this can't happen today. It must be fixed before the first staging deploy.
- **How to fix.**
  - Ship the schema as package data via `importlib.resources`, or keep a copied constant with a test that it equals the contract.
  - Decode the key with `validate=True`, check it is 32 bytes, and on failure log it and treat it as unset.

**I3. Schema v1 is edited in place, and the release pipeline now exists** (`mobile/packages/fd_data/lib/src/db/fasol_database.dart:66,71-99`).
- **What's wrong.** Tasks 7, 8 and 11 edited the v1 statements: `profiles`, `fields`, `sync_lease`, and the `'purged'` media state. PR #15 will add `outbox.retry_after`. The Global Constraint allows this "until the week-6 internal-track release", but Task 12's `mobile-release` job means the first `app-v*` tag puts v1 on real phones.
- **Why it matters.** After that tag, any in-place edit breaks those installs. `schemaVersion` stays 1, so no migration runs, and the missing table or column throws in the UI and in the WorkManager isolate. Nothing enforces the freeze.
- **How to fix.**
  - Record the freeze point now, in status.yaml and a note in ADR-0005.
  - Land PR #15's schema edit before the first tag.
  - Add a CI test that pins a hash of `_schemaV1`, so any change after the freeze must come with `schemaVersion` 2, a drift migration and a migration test.
  - Start the owner's phone checks from a clean install.

**I4. The release job is not gated on tests and does not validate the tag** (`.github/workflows/ci.yml:232-289`, version at :267). I'd fix this before merge because it takes three lines.
- **No test gate.** `mobile-release` has no `needs:`. On a tag push it builds, signs and publishes a GitHub release whatever the other jobs do, and `paths-filter` may skip them anyway.
- **No tag check.** `app-v1.2.3-rc1` gives `FASOL_APP_VERSION=1.2.3-rc1`. That is worse than the ledger's "may break PackShelf's compare". `compareVersions` (fd_domain `versions.dart:14-19`) runs `int.parse('3-rc1')` inside the `PackShelf` constructor, which `bootstrap.dart:37-41` calls with no handler. The app never launches, and every `GET /v1/manifest` would return 422 anyway.
- **How to fix.**
  - Make the job's first step `[[ "$GITHUB_REF_NAME" =~ ^app-v[0-9]+\.[0-9]+\.[0-9]+$ ]]`.
  - Add `needs: [mobile, architecture]`, or check that the tagged commit passed CI.
  - Optionally, validate `AppConfig.appVersion` once at startup.

**I5. Pack and key failures are invisible in release builds, and the background isolate has no Sentry.**
- **What's wrong.** Failures are logged only through `dart:developer`: `sync_graph.dart:30,144` and `pack_shelf.dart:52`. The `UpdateContentPack` outcome is thrown away (`sync_graph.dart:142`). Also, `SentryFlutter.init` runs only in `main()` (`main.dart:15-21`). `fasolBackgroundSync` (`sync_scheduler.dart:13-24`) never initialises it, so Sentry calls there would do nothing anyway.
- **Why it matters.** Several failures would silently cost the pilot its first content correction:
  - a `PackRejected`, which could be tampering or a key mismatch between the app define and the backend;
  - a malformed `FASOL_PACK_PUBLIC_KEY` that turns updates off;
  - an installed pack that is skipped;
  - a download over the 3 MB budget.
  Nobody would ever see any of them.
- **How to fix.** Initialise Sentry in the background entry point with the same no-PII options. Report non-success pack outcomes, key-decode failures, shelf skips and a `downloadedBytes` value over budget as Sentry messages. The ledger's Task 11 minor, where catch-alls swallow `Error`s, belongs in the same change.

**I6. Merge gate: the Phase 1b end-to-end exit test has never run.** `mobile/packages/fd_data/test/p1b_exit_test.dart` is designed to run first in the PR's CI `e2e` job. That run is also the first live exercise of `fasol-publish-pack`, `/v1/manifest`, `/v1/content/files` and the device installer against a real server. Treat a green `e2e` job on the phase PR as a merge condition. It still won't cover `SyncGraph`: the exit test builds `SyncNow` directly, so the gate before enrolment, the lease, pack-update containment and `PlatformCredentialStore` have no automated test beyond an APK build (see Recommendation 1).

**I7. Pack staging isn't durable, and `reuse()` copies clips without re-checking them** (`mobile/packages/fd_content/lib/src/pack_installer.dart:80`, `:114-116`; `mobile/packages/fd_data/lib/src/content/manifest_client.dart:47`). These are ledger items; before pilot.
- **Why it matters.** Power cuts are routine where this pilot runs. Suppose a committed pack ends up with a truncated clip, because the rename wasn't preceded by fsync. `reuse()` copies that clip into every later pack without checking its sha256, so the broken clip spreads for good. A truncated `pack.json` is already handled, because the shelf skips unreadable installed packs.
- **How to fix.**
  - Hash the source in `reuse()` and skip it on a mismatch. Clips are small.
  - Flush the manifest writes.
  - Delete `.staging/*` at the start of each update, under the lease. Resume isn't needed at pilot scale.
  - Cap each download at the signed `size` by checking Content-Length or streaming, instead of buffering an unbounded body.

**I8. An installed pack can silently replace the bundled baseline** (`mobile/packages/fd_content/lib/src/pack_shelf.dart:18`). This is a ledger out-of-scope item; before pilot.
- **How it happens.** The shelf is keyed by `contentVersion`, and later sources win. Suppose staging publishes a `content_version` equal to the baseline's, for example `fixture-rice@0.1.0`. `isInstalled` looks only under `files/packs`, so the phone downloads it, and on the next start it replaces the asset baseline for every case pinned to that version.
- **Why it matters.** It breaks the Global Constraint that "a case pins its content version" whenever the two builds differ.
- **How to fix.**
  - Let the first source win, so the baseline can't be overridden.
  - Have `UpdateContentPack` treat an offer equal to any version on the shelf as installed.
  - Check the unsigned `offer.contentVersion` against the version regex before it reaches the file system (`update_content_pack.dart:53`).
  - Add the untested `StateError` path and the equal-version tie while touching the shelf.

#### Minor (Nice to Have)

- **M1. "Ask a person" can do nothing.** It silently no-ops when the pack has no `call_centre` (`fd_farmer_ui/lib/src/app/ask_a_person.dart:9`); `pack.schema.json:7` doesn't require the field. A `dial` failure, such as no dialer activity, becomes an unhandled async error. Require `call_centre` for staging and prod in the validator, and catch dial failures.
- **M2. Two screens can hang on an unexpected throw.**
  - `DiagnoseScreen._run` (`diagnose_screen.dart:40`) has no catch, so it can stay on "looking…" forever; the back arrow is the only exit.
  - `CaptureScreen._checkStorage` (`capture_screen.dart:41`) stays on a blank scaffold if `freeBytes()` throws.
  Map both to the existing failed and denied views.
- **M3. Double taps have no in-flight guard.**
  - `FirstRunNotifier.chooseUnion` (`first_run_notifier.dart:47`) can create two profiles.
  - The done button (`diagnosis_view.dart:115`) can send two `TakeAction`s.
- **M4. A failed diagnosis leaves an empty case.** `DiagnosePhoto` opens the case before inference (`diagnose_photo.dart:75`, then :105). A failed diagnosis leaves an opened case with no evidence, and "try again" opens another. That's harmless now, but the orphans will show up in khata (Phase 3). Reuse the case id on retry, or close the case.
- **M5. The backend's `verify()` checks less than the manifest schema.** It doesn't check the `content_version` or `pack_id` patterns, or that `content_version == pack_id@version`. A signed but odd manifest either ends in a `KeyError` traceback at `publish` or produces a release whose manifest response fails its own contract pattern. Its `re.match` with `$` also lets a trailing `\n` through, which Dart's `RegExp` rejects; use `re.fullmatch`.
- **M6. `GET /v1/content/files` sends `Cache-Control: public`** on an authenticated response (`content/api/router.py:63`). Use `private, max-age=31536000, immutable`.
- **M7. A WorkManager failure can block app launch.** `bootstrap.dart:61` awaits `scheduler.start()` on the launch path, and `syncSoon()` throws away `registerOneOffTask`'s future. Wrap both.
- **M8. `SyncStatusBadge._load`** (`sync_status_badge.dart:30`) has no error handling inside a periodic `Timer`.
- **M9. No HTTP client has a timeout,** in `ManifestClient` or the Phase 1a clients. A stalled 2G socket holds the lease until WorkManager kills the worker.
- **M10. `SpokenScreen.dispose()` stops the shared `Voice` unconditionally** (`fd_ui_kit/lib/src/spoken_screen.dart:72`). That's correct under go_router's pages API, as explained at the top. Add a comment, or a speaker token, so a future animated imperative replacement doesn't cut off the next screen's first line.

#### Deviations from the plan the owner should confirm

Each of these came out of a review round, and each is an improvement. None is in the approved plan text:
- the `sync_lease` table in schema v1 and `SyncLease`, from the Task 11 Critical;
- the narrowed `secret_unreadable` code in the plugin channel contract;
- `min_app_version` enforced on the device, and `compareVersions` moved to fd_domain;
- `PackShelf` skipping an installed pack it can't read;
- the `DirectoryPackInstaller` checks on key and signature length, and the pack-update containment in `SyncGraph.run`;
- the publish CLI's verify-before-read order and its refusal of a changed republish;
- P1b-17, pack files in Postgres, which is owner-approved and recorded in ADR-0006.

#### Issues with the plan itself

- **The staging AAB can't enrol.** `AppConfig.integrityToken` defaults to `local-dev` in every flavor (`config.dart:28`), and the backend refuses it everywhere except local, so the staging build is offline-only until Play Integrity lands (A7/A13). Every sync item on the phone checklist can therefore run only on a dev build against the laptop backend. The owner should know this before planning internal-track testing.
- **Two plan decisions collide.** The plan keeps schema v1 open until week 6, but also adds a tag-triggered release job in Phase 1b. That is I3.
- **The plan mandated several defects that task reviews had to catch:**
  - WorkManager work names that let two passes run at once;
  - a line-based raw-string check;
  - no error handling in capture, keep and purge;
  - deleting secrets on any error;
  - publish reading files before verifying the signature.
  The Phase 2 plan should get a pre-flight concurrency and failure-mode pass.

---

### Triage of deferred / parked / out-of-scope items

**Fix before merge**
- **T11 out-of-scope, `Secrets.key()` on API 24–30.** Fix it in the same change as C1, since it's the same "never create a key on read" rule. Its outcome, token loss, is recoverable, but the patch is the one you're already writing. Note that this code is not pre-existing: Task 5 (3f53cb8) added it on this branch.
- **T12, the release job doesn't validate the tag shape.** Fold it into I4. A suffixed tag ships an app that crashes at launch.

**Before pilot**
- T11 out-of-scope, `AuthSession._refresh` loses the pair on a failed write: I1. Needs the server grace window plus a device retry; ENOSPC makes it realistic.
- T13, `service.py` reads the schema from the repo layout: I2. Needed before any deploy.
- T13, `load_public_key` without `validate=True`: I2.
- T13, `fasol-publish-pack` uses the migration role (superuser locally, BYPASSRLS DDL role in staging and prod). Create a `fasol_publisher` role with only USAGE on `content`, SELECT plus INSERT on `content.releases` and `content.files`, and no BYPASSRLS, so the RLS `WITH CHECK` actually runs. Local use is fine as it stands.
- T13, `Cache-Control: public` on the file endpoint: M6. One line.
- T13, `re.match` should be `re.fullmatch`: M5. One word, and it keeps server and device validation identical.
- T14, staging is never cleaned or resumed: I7. Clean it; resuming isn't needed.
- T14, durability (copy without flush, no fsync before the rename): I7. The hash check in `reuse` is the load-bearing part.
- T14, `ManifestClient.file` buffers with no cap and no timeout: I7 and M9.
- T14, the update outcome is discarded and `downloadedBytes` never checked: I5.
- T14, release-build logging goes only through `dart:developer`: I5, including Sentry init in the background isolate.
- T14, `verify()`'s catch-all has no log: I5.
- T14 out-of-scope, `PackShelf` keyed by `contentVersion` lets a pack override the baseline: I8.
- T14, unsigned `offer.contentVersion` reaches `isInstalled`: I8, one regex on the same line.
- T3, the `StateError` path is untested: add it with the I8 shelf change.
- T3, an equal-version tie resolves by iteration order: settle it with I8's "first source wins".
- T11, the enrolment-code prefill isn't limited by flavor. Use `flavor == 'prod' ? '' : code`. No prod build exists yet, and the release job passes no code, so it's not urgent before merge.
- T11, `bootstrap` awaits `scheduler.start()` on the launch path: M7. An offline app must always start.
- T11, `SyncStatusBadge._load` has no error handling: M8. The app-lifetime timer is fine.
- T11, `sync_lease` uses the wall clock. Add `OR expires_at > now + ttl` to the acquire; low-end phones often have wrong clocks.
- T11, catch-alls silently swallow `Error`s: log or report them with I5.
- T11, test gaps (the gate before enrolment in `SyncGraph.run`, the MeScreen `ConnectUnavailable` path, `PlatformDeviceKey`): see Recommendation 1.
- T12, `sentry_flutter` shifted native deps (`jni`, `path_provider_android`). Add a camera and WorkManager smoke test on a phone before any `app-v*` tag, as an explicit checklist item.
- T10, the done button has no in-flight guard: M3. Cheap.
- T8, the camera's repeat replays only `captureShowLeaf`. Repeat should say the current instruction. Don't feed the live hint into `lines`, because `didUpdateWidget` would re-speak it; replay `_coach.hintKey` on tap instead.

**Phase 2 or later**
- T2, `do_not_keys` requires `minItems: 1` but the ctor accepts an empty list. Both the pack schema and the validator enforce it at the only source; add a ctor assert at some point.
- T5, `Speech.kt` uses deprecated TTS APIs. It's the dev and staging stand-in only.
- T8, the capture-failure widget tests assert a `said.last` that was already true. Tighten them the next time the capture screen changes; the shutter assertion carries the weight.
- T9, the 1800 ms progress animation can jump. Revisit with real model timing (S2).
- T10, no widget test covers a named diagnosis with a null treatment.
- T11, the scheduler's `keep` policy drops a `syncSoon` asked for mid-pass. The 15-minute periodic run covers it.
- T11, a lease-skipped pass returns success and the one-off is dropped. Same as the item above.
- T11, the DB path and `DeviceContext` construction are duplicated between bootstrap and `sync_graph`. Extract a helper.
- T11, `me_test` never exercises the `finally`.
- T11 out-of-scope, MeScreen shows "not connected" on a transient error. Acceptable; a later "try again later" state would help.
- T12, no unit test for `SentryTelemetry`'s over-budget branch.
- T13, `sign_pack` lists every file, following symlinks and picking up strays. Publish now rejects bad paths loudly; validate against the schema before signing.
- T13, every manifest check reads every release, with no ORDER BY. That's fine at pilot scale.
- T13, test gaps. Keygen's refusal to overwrite is still untested. The `cache_clear` concern is now handled by the `key` fixture.
- T13, keygen ends in a `FileExistsError` traceback, and a failed write leaves a partial key file.
- T13, the `FOR UPDATE` race on a new `content_version`. There's one operator, and no orphan files result.
- T13, the remaining tracebacks: missing `manifest.json` or `.sig`, `IsADirectoryError`, a non-UTF-8 manifest, `KeyError`. See M5.
- T13, confinement is never tested with a symlink.
- T14, `VerifiedManifest.parse` checks less than the schema. Signed input only; the backstop catches it.
- T14, test gaps: commit onto an existing target, and a 200 with missing fields. The wrong-length signature and key tests already landed in the fix round, and leftover staging belongs with I7.
- T14, downloads lengthen the time the lease is held. Packs are tiny at pilot scale; watch it through I5.
- T14 out-of-scope, `VerifiedManifest` can throw `TypeError` and `compareVersions` `FormatException`. Signed input only; backstop.
- T14 out-of-scope, the `!` on `forVersion` in `result_notifier.dart:43`. The ledger's premise is wrong. The `!` throws inside `AsyncNotifier.build`, which becomes `AsyncError` and renders `NotSureView` with "ask a person"; there's no crash. It's also unreachable in Phase 1b, because the current diagnosis always uses the active pack and no old case is ever reopened. Revisit when khata reopens old cases in Phase 3.

**Drop**
- T1, `_strings` sorts keys redundantly.
- T1, the reviewer didn't see `_check_strings_and_audio`. I saw the hunk; the prod placeholder check is unchanged, and a test covers it.
- T2, two `use_null_aware_elements` infos.
- T4, the `ci.yml` architecture step runs `dart test test`. Naming only.
- T4, `spoken_screen` caches `_voice` but `_speak` re-fetches it. It works; see M10 for the real fragility.
- T4, the raw-string check reports the `Text(` line rather than the literal's line.
- T5, `unnecessary_import` infos.
- T5, `FdPlatform.speak` catches only `PlatformException`. Unreachable.
- T6, the `pack_voice.dart` curly-braces info.
- T7, `p0_exit_test` keeps a local `_SystemClock`.
- T7, mixed argument styles in `drift_profile_store`.
- T8, the pubspec.lock churn.
- T8, in `keep()`, a delete error replaces the compression error.
- T8, the `media_queue_contract` test doesn't mix present and missing files. The drift test covers real files.
- T9, the drift "multiple databases" warning in tests.
- T10 parked, `markDone` is a no-op on a rejected `TakeAction`. The ruling is correct; M3's guard removes the only reachable case.
- T10, the typical-signs section lacks an `isNotEmpty` guard.
- T11, `unnecessary_import` info.
- T12, actionlint SC2012.
- T14, two pre-existing analyzer infos.
- T15, the ADR-0002 table repeats "pending" five times.
- T15, status.yaml and Project_Status.md duplicate the pending list. Tidy it at the Phase 1b wrap.

---

### Rulings you'd question

1. **Task 11, round-3 ruling** ("map only `AEADBadTagException`; still covers the lost-key case: getKey null → new key → doFinal AEADBadTagException"). The mapping is right. But the ruling treats "`getKey` returned null, so generate" as the way lost keys are detected, and that is exactly the mechanism that destroys tokens on a transient keystore1 error. The same pattern in `DeviceKeys` is C1. The cost-if-wrong line ("no data loss") holds for Secrets but not for the device key.
2. **Task 11 ledger labels, "out-of-scope (pre-existing …)".** `Secrets.key()` came in with Task 5 (3f53cb8), inside this merge range, so it isn't pre-existing and should be owned by this branch. The label pushed it out of every fix round. Keep "pre-existing" for code outside the merge range.
3. **Task 12 / owner rule "release tags must be exactly app-vX.Y.Z" (ledger line 239), recorded as a minor.** The consequence isn't that it "may break PackShelf's compare": it certainly throws in the `PackShelf` constructor at bootstrap, so the tagged build never launches. A rule with that consequence belongs in CI, not in the ledger (I4).
4. **R8, combined with the owner's deferral of every phone check.** The ruling itself is fine. The combined effect is that no device behaviour on this branch has been checked on a phone: Keystore, sealed secrets, two WorkManager engines sharing the lease, TTS, and the camera after the Sentry dependency shift. The checklist in status.yaml has no Keystore or enrolment-after-reboot item. Add one before the formal exit.

Every other ruling (R1–R7, R9, the rulings for Tasks 2, 4, 6, 8, 10, 13 and 14, the Task 11 lease and round-1 rulings, and the Task 14 containment ruling) looks correct to me.

---

### Recommendations

1. **Give `SyncGraph` a test seam.** Add a constructor that takes `CredentialStore`, `SyncLease`, a `SyncNow`-shaped callable and an optional `UpdateContentPack`. Keep `open()` as the composition. Then unit-test that `run()`:
   - skips before enrolment;
   - skips while the lease is held;
   - always releases the lease;
   - never lets a pack failure fail the pass.
   It is the most safety-relevant untested code on the branch.
2. **Add observability to the background isolate** (I5), for pack outcomes, lease skips, token-refresh failures, and `DeviceNotEnrolled` after a previously enrolled state. With no telemetry, a device that stops syncing is only ever noticed by staff looking at a badge.
3. **Enforce the schema v1 freeze with a CI hash guard** at the first tag (I3).
4. **Extend the phone checklist:**
   - enrol, reboot, and refresh on an API ≤ 30 phone;
   - clear app data and re-enrol;
   - a camera and WorkManager smoke test after the Sentry dependency shift;
   - the staging build's offline-only limitation.
5. **Kotlin tests.** fd_platform has no `src/test`. Keystore behaviour needs a device, but the pure pieces (the secret-name and dial regexes, and the marker logic from C1) can be JVM unit tests. Say plainly in ADR-0002 or ADR-0010 that Keystore semantics are verified on phones only.
6. **Backend follow-ups:** the publisher role, and a validated key with the schema shipped as package data (I2). Do them together before the first staging deploy.
7. **Process:** give the Phase 2 plan a pre-flight review for failure modes and concurrency. Most of Phase 1b's fix rounds were plan-mandated defects.

---

### Assessment

**Ready to merge?** With fixes.

**Reasoning:** The architecture, pack-signing chain, sync lease, offline-first flows and layering are sound and well tested. One irreversible failure mode needs fixing first: `DeviceKeys.ensure()` can replace the device key, and the backend then answers `device_taken` forever. Bundle the `Secrets.key()` equivalent into that change. The release job also needs its tag check and a test gate, since a suffixed tag ships an app that crashes at launch.

Merge once those three changes land and the phase PR's CI `e2e` job runs `p1b_exit_test.dart` green. Everything else can wait until before the pilot or later, as triaged above.
