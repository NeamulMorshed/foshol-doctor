# Phase 0 spike results

Phones: <model / Android version / RAM> ×3 (from plan §8.4)

## Step 2 — Dependency review (plan §11)

Target: Flutter 3.41.7 / Dart 3.11.5 (`.fvmrc`). Checked via the pub.dev API (2026-09-11), not Claude in Chrome, per vault rules. All 16 packages added to `spikes/fd_spikes/pubspec.yaml` together; `flutter analyze` is clean.

| Package | Version chosen | Latest on pub.dev | Last published | Flutter 3.41.7? | Notes |
|---|---|---|---|---|---|
| flutter_riverpod | 3.3.2 | 3.4.3 | 2026-09-03 (latest) | Latest needs Dart `^3.12.0`, incompatible with 3.11.5. 3.3.2 needs `^3.7.0` — compatible. |
| go_router | 17.5.0 | 18.0.1 | 2026-09-02 (latest) | Latest needs Flutter `>=3.44.0`. 17.5.0 needs `>=3.38.0` — compatible. |
| drift | ^2.35.0 | 2.35.0 | 2026-09-09 | Pure Dart, no Flutter constraint; Dart `>=3.10.0` — compatible. |
| workmanager | ^0.10.10 | 0.10.10 | 2026-09-07 | `>=3.38.0` — compatible. Well above the plan's ≥0.9.0+3 floor. |
| camera | 0.12.0+2 | 0.12.1 | 2026-09-03 (latest) | Latest needs Flutter `>=3.44.0`. 0.12.0+2 needs `>=3.38.0` — compatible. |
| just_audio | ^0.10.6 | 0.10.6 | 2026-06-29 | `>=3.27.0` — compatible. |
| record | 6.2.1 | 7.1.1 | 2026-06-29 (latest) | 7.x needs Flutter `>=3.44.0`. 6.2.1 needs `>=3.24.0` — compatible. |
| flutter_local_notifications | ^22.3.0 | 22.3.0 | 2026-08-08 | `>=3.38.1` — compatible. |
| permission_handler | ^13.0.2 | 13.0.2 | 2026-09-04 | `>=3.24.0` — compatible. |
| firebase_messaging | ^16.6.0 | 16.6.0 | 2026-08-24 | `>=3.27.0` — compatible. |
| share_plus | ^13.3.0 | 13.3.0 | 2026-07-23 | `>=3.38.1` — compatible. |
| app_links | 6.4.1 | 7.2.1 | 2026-07-09 (latest) | 7.x needs Flutter `>=3.44.0`. 6.4.1 needs `>=3.24.0` — compatible. |
| flutter_image_compress | ^2.5.1 | 2.5.1 | 2026-07-25 | `>=2.0.0` — compatible. |
| uuid | ^4.6.0 | 4.6.0 | 2026-07-15 | Pure Dart, `>=3.0.0` — compatible. |
| sentry_flutter | ^9.30.0 | 9.30.0 | 2026-09-10 | `>=3.24.0` — compatible. |
| ed25519 library: cryptography | ^2.9.0 | 2.9.0 | 2025-11-21 | Pure Dart, `>=3.3.0` — compatible. Chosen over `ed25519_edwards` (narrower, signing-only) and `pointycastle` (no native-accelerated backend); `cryptography` covers Ed25519 plus whatever else Phase 1 needs from one dependency. |

**Open critical issues:** none found via pub.dev's advisory/score data for any of the above at time of review. Not independently cross-checked against each package's own issue tracker — flag at go/no-go if that matters more than pub.dev's own signal.

**Four packages have a live version-ceiling risk:** `flutter_riverpod`, `go_router`, `camera`, `record`, and `app_links` all shipped a new major/breaking release in the last ~2 months that requires Flutter ≥3.44.0. The project is pinned to 3.41.7 (`.fvmrc`). Either bump `.fvmrc` before Phase 1 starts consuming these packages for real, or accept staying on the older compatible versions above — this should be a Phase 1 planning decision, not a silent pin.

### The three open questions (plan §11)

1. **`tflite_flutter` vs `flutter_litert` vs a thin Kotlin LiteRT plugin.** `tflite_flutter` (0.12.1) was last published 2025-10-28 — over 10 months stale as of this review. `flutter_litert` (3.8.0, published 2026-08-06) is the actively maintained successor under Google's LiteRT rebrand, ships bundled native libraries, and resolves clean against 3.41.7/Dart 3.11.5. **Recommendation: `flutter_litert`.** Added to `fd_spikes/pubspec.yaml`; S2 will confirm it actually loads and infers on-device before this is final.
2. **Does drift now bundle SQLite, making `sqlite3_flutter_libs` unnecessary?** `sqlite3_flutter_libs` is EOL (pub.dev: "Not used anymore, update to version 3.x of package:sqlite3 instead"). `drift` 2.35.0 depends directly on `package:sqlite3 ^3.4.0`, and `sqlite3` 3.x bundles native binary loading itself via `dart:ffi`. **Yes — `sqlite3_flutter_libs` is unnecessary now; don't add it.**
3. **Does a maintained Dart tus client exist?** No. `tus_client` (1.0.2, last published 2021-08-19, doesn't even support Dart 3) and `tus_client_dart` (2.5.0, last published 2023-06-22, over 3 years stale) are both abandoned. **Falls to the plan's own fallback: write ~150 lines in `fd_data` in Phase 1.**

### Build-toolchain findings (found wiring S1, not caught by pub.dev alone)

Two of the reviewed packages resolve and `flutter analyze` clean, but fail at the Gradle build step against this project's toolchain (AGP 8.11.1, Kotlin 2.2.20, Gradle 8.14):

- **`permission_handler_android-14.1.0`**: its `build.gradle.kts` fails to compile (`Unresolved reference: compilerOptions`, deprecated `srcDirs` usage) — a bug in that package version's own build script, not a project misconfiguration. Removed from `fd_spikes/pubspec.yaml` for now since S1 doesn't need it (the `camera` plugin requests its own Android runtime permission). Needs revisiting before whichever spike (S6, most likely) actually exercises a permission_handler-gated flow — try a newer/older `permission_handler_android` pin then.
- **`flutter_local_notifications`**: needs core library desugaring, which `flutter create`'s default `android/app/build.gradle.kts` doesn't enable. Fixed by adding `isCoreLibraryDesugaringEnabled = true` and a `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")` dependency — a one-time, standard fix, now applied.

## Spike results

| Spike | Rig | Phone | Measured | Criterion (plan §11) | Pass? | Notes |
|---|---|---|---|---|---|---|
| S1 — live capture coaching | emulator (fd_lowend_2gb, API 30 arm64) | — | 27.0 analysed fps; p95 analysis 0.14 ms; PSS 142 MB one-shot sample; camera stream → `LumaPlane` → `FrameQuality.measure` → live UI confirmed wired end to end | ≥5 fps, UI ≥50 fps, PSS ≤350 MB, 10 min stable, no GPU artefacts | — (emulator; functional only, amendment-02) | Numbers are informational, not the real signal — host CPU/GPU, not the target Unisoc/PowerVR silicon. Real pass/fail still needs the day-1 phones. UI fps (performance overlay) and the 10-min stability run weren't captured this pass. |
| S5 — Bangla rendering and audio start | emulator (fd_lowend_2gb, API 30 arm64) | — | Conjuncts (`ব্যাকটেরিয়াল`, `ব্লাইট`, `বাড়াবেন`) rendered via the system font with no visible tofu/broken clusters; not confirmed by a fluent Bangla reader. Audio-start latency over 20 runs: median 182 ms, range 90–409 ms (`assets/sample.opus`, `just_audio`, `Navigator.push` to first `playing == true`) | conjuncts correct (system or bundled font), audio start < 300 ms | — (emulator; functional only, amendment-02) | Median clears the 300 ms bar even on emulator, but that's not the real signal — real device audio stack/font rendering (and possible OEM skin substitutions) still need the day-1 phones. Bundled Noto Sans Bengali fallback not tested (no font asset sourced this pass) — only the system font path is covered. Needs a Bangla-reading human to actually judge the conjuncts; flagging that as still open. |
| S4 — background sync on the battery-killer OEM | emulator (fd_lowend_2gb, API 30 arm64) + real local backend | — | Seeded 50 events into a `package:sqlite3`-backed WAL outbox (`PRAGMA journal_mode=WAL`, `busy_timeout=5000`), drained via a foreground "drain now" call against the actual local backend (`uv run uvicorn`, migrations applied) reachable at `10.0.2.2:8000`. All 50 `POST /v1/sync/push` calls returned 200, outbox correctly moved to 50/50 sent | ≥19/20 trials drain within 30 min per phone, zero `database is locked` | — (emulator; functional only, amendment-02) | Full round trip proven end to end: WAL outbox → HTTP push → real backend → 200 → marked sent. Used raw `package:sqlite3` instead of `drift` for the spike (same WAL/busy_timeout locking behaviour under test, without drift's codegen step) — note this if the real app's drift-based outbox needs separate verification. WorkManager's periodic (15 min minimum) registration wasn't exercised beyond a single manual drain; the actual OEM trial matrix (swipe-away/reboot/Doze/battery-saver, network off) needs the day-1 phones. |
| S6 — follow-up reminders survive the real world | emulator (fd_lowend_2gb, API 30 arm64) | — | Scheduled a `zonedSchedule` reminder 10s out (`inexactAllowWhileIdle`) backed by a local `follow_ups` table. `dumpsys alarm`'s history confirms `ScheduledNotificationReceiver` fired (~2m39s after scheduling, not ~10s — inexact alarms are batched/deferred by the OS). The DB-backed "Due follow-ups" fallback screen correctly showed the row once due. **No notification ever appeared in the shade after the alarm fired** — checked via `dumpsys notification` before and after, both empty | fires on 3/3 phones for checks 1–3 (reboot, swipe-kill, clock-forward); fallback works in check 4 | — (emulator; functional only, amendment-02) | **Open finding, not resolved this session:** the fallback-table mechanism works, but the OS notification itself did not surface despite the alarm receiver firing — root cause not identified (could be an emulator notification-shade quirk, a missing/invalid small-icon resource, or a real bug in the scheduling call). Needs debugging before trusting this path, independent of the OEM-specific checks that need real phones anyway. Reboot/swipe-kill/battery-saver behavior and the 3-day real-time wait are untested — no emulator option per amendment-02. |
