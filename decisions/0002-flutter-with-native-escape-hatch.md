# 0002 — Flutter, with a native escape hatch

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) decision D1, §11

## Context

The architecture document recommends native Kotlin. Its reasons are camera control, background work, on-device ML and performance on low-end phones (`raw/fasol-doctor-architecture-and-build-plan.md` §11). The owner chose Flutter.

The plan's reviewers expect native code to be needed for background sync and notifications rather than for the camera or inference (plan D1).

## Decision

- **Flutter 3.41.7** for all UI and flows, pinned with fvm (`.fvmrc`).
- **Domain logic in pure-Dart packages.** `fd_domain` and `fd_application` import no Flutter ([ADR-0010](0010-clean-architecture.md)).
- **Native only on evidence.** A native Kotlin plugin, behind a Dart interface, is written only when a spike misses its pass criterion. Spikes S1–S6 run in week 2 on the day-1 phones, and each records one number and one decision (plan §11).
- **Budget.** The Kotlin-capable engineer's time goes to background sync and notifications first.

## Consequences

- A failed spike swaps in a native implementation behind the same Dart interface. Nothing above that interface changes.
- The results below are the go/no-go record. Phase 1 is planned from them.

## Spike results (week 2)

Filled in by Task 14. Pass criteria are in plan §11 and are measured on the cheapest (2 GB / Android Go) phone.

2026-09-12: none of S1, S4 and S5 are measured on a day-1 phone yet — the owner has deferred every phone check until Phase 1b is complete (task-15-brief.md's phone checklist, `status.yaml` → `phase_plans.phase-1b.phone_checklist`). Task 14 (amendment-02) ran S1 and S5 on the `fd_lowend_2gb` emulator only, as an informational smoke test, not the pass signal this table records:

| Spike | Measured | Pass? | Decision |
|---|---|---|---|
| S1 — live capture coaching in Dart | emulator only (`fd_lowend_2gb`): 27 analysed fps — informational, not the day-1-phone signal | pending | pending — day-1 phone check deferred by owner |
| S2 — LiteRT inference on an isolate | **debug build** (`assembleDevDebug`, Dart JIT) on the emulator only (`fd_lowend_2gb`, Task 5, amendment-05): on a **320x240 fixture** (`synthetic-1.jpg`) — cold, a stopwatch around the first `score()` call, which also lazily opens the runner — 181 ms; median of 10 warm scores — the model's own `latencyMs`, downscale + run only, runner already open — 38 ms; `loadModelPack` over app assets 120 ms; all 3 synthetic fixtures agree with onnxruntime within 0.02 (max diff 0.0105). A production-sized (**1600x1200**, generated) cold/warm-median-of-10 timing is also instrumented in `model_litert_test.dart` (final review, item C), scored through `NativeDownscaler`; not yet measured — the final-review session's own attempt to boot a second, read-only `fd_lowend_2gb` instance alongside the one already running failed (`ERROR | Another emulator instance is running. Please close it or run all emulators with -read-only flag.`, since the already-running instance wasn't itself started read-only), and the already-running instance was left untouched rather than force-run through. All of the above is informational, not the day-1-phone signal, and not release-build numbers | pending | pending — day-1 phone check (S23, then the A6) still owed |
| S3 — download size, on-disk size, 16 KB alignment | build-time measurement (not a day-1 phone), on this branch's `flutter build appbundle --release` (Task 5): staging download size (bundletool, `lowend-arm64` device spec) 11.52 MB before this branch (`039063e`) → 25.91 MB after — within the 40 MB budget; prod 18.11 MB, measured with the staging content pack still in `assets/packs/baseline` (`fasol-content` can't build a prod-flavor pack) — shows prod excludes the model, not prod's exact final number; zip alignment (`zipalign -c -P 16 -v 4`) passed on the universal APK; ELF `LOAD` segment `p_align` (`llvm-readelf -l`, all 13 `lib/arm64-v8a/*.so`) is 0x4000 (16384) or higher on every library — 16 KB-page-safe. CI's `mobile-release` job checks download size and zip alignment on every tagged build (Task 12); it doesn't yet check ELF `p_align` | pass (build-time); pending (day-1 phone) | pending — day-1 phone check deferred by owner |
| S4 — background sync on a battery-killer OEM | not run — Task 11 built the WorkManager path; emulator-only so far | pending | pending — day-1 phone check deferred by owner |
| S5 — Bangla rendering and audio auto-play | emulator only (`fd_lowend_2gb`): 182 ms median audio-start latency — informational, not the day-1-phone signal | pending | pending — day-1 phone check deferred by owner |
| S6 — follow-up reminders surviving reboot, OEM kill and clock change | not run — no day-1 phone yet | pending | pending |
