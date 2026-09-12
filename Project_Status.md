---
project: foshol-doctor
started: 2026-09-10
status: active
tier: mewking
stack: flutter
last_session: 2026-09-12
last_wrap: 2026-09-11
session_count: 0
plan_approved: true
current_phase: phase-2a-gallery
repo: https://github.com/NeamulMorshed/foshol-doctor
next_action: "Phase 1c (design foundations) merged to main 2026-09-12: PR #18 (UX track, merge commit de7721c), then PR #20 (merge commit c416b75); main CI green (run 34695040541). It brings the prototype palette, Noto Sans Bengali with a Roboto fallback for Latin and punctuation, kit components, restyled Phase 1 screens and 16 goldens in CI; the final review's parked R20 (a superseded spoken line reported as silent) was fixed in 4a5a563 before the merge. Owner to-do: the S23 checks from Tasks 4–6 (light, dark, daylight, TalkBack). The formal Phase 1 exit is phase-1b's phone checklist on the cheapest phone (A6), now on this UI. amendment-04 (the Gallery tab replaces Khata in slot 2; Khata moves under Me) and phase-2a-plan.md (the Gallery and the disease details page, 6 tasks) were approved 2026-09-12, with a review's fixes F1–F11. New: P2a-12 (prod needs ≥ 3 photos per Gallery disease) and P2a-13 (the details page dials the call centre directly). Next: execute Phase 2a on feat/phase-2a at the owner's go. Phase 2 splits into 2a (Gallery), 2b (honesty layer and outcome loop on the phone) and 2c (human backstop: voice note, escalation ladder, directory, review page); each plan follows the previous one's approval. raw/fasol-doctor-source-of-truth.md is on main (PR #19) — per the owner, the spec for a separate build (React/Supabase/Capacitor demo), not this Flutter plan."
open_threads:
  - "Phase 1b plan approved 2026-09-12 (all decisions P1b-1..P1b-20); executing via subagent-driven-development on branch feat/phase-1b"
  - "PR #8 merged 2026-09-12 with 0 approvals (review gate advisory on GitHub Free; SOLO_MODE on). Post-merge review welcome when a second reviewer exists"
  - "T13: org github.com/foshol-doctor created, plan is free — owner upgrades to Team plan when ready, then T13 resumes at Step 2 (teams)"
  - "A0: hook patch committed in mewvault (b027920), kept local — NeamulMorshed has no push access to mewking2099/MewVault"
  - "Repo on personal free account; transfer to foshol-doctor org after its Team-plan upgrade"
  - "Day-1 non-code items A1, A2, A6, A7, A10 — start not yet confirmed"
  - "T14: S2 (LiteRT inference) needs a stand-in .tflite model and 20 test photos — provide these to unblock, or wait for the ML engineer's model pack"
  - "T14 S4 (background sync): emulator smoke run only, outside amendment-02 (S4 has no emulator option), no Pass recorded — one foreground 'drain now' of 50 seeded events through a raw package:sqlite3 WAL outbox to a local backend, 50/50 returned 200. Not exercised: WorkManager periodic/background execution, the worker and the UI using the database at the same time (the lock-contention check S4 exists for), drift, and the OEM trial matrix. The ≥19/20-trial phone matrix still decides WorkManager in Dart vs the native Kotlin worker fallback (plan §11). (source: https://github.com/NeamulMorshed/foshol-doctor/blob/spike/phase-0/spikes/RESULTS.md)"
  - "T14 S6 (follow-up reminders): open finding — the scheduled alarm's receiver fires (dumpsys alarm) but no OS notification ever surfaces (dumpsys notification empty before and after); the DB-backed 'Due follow-ups' fallback screen works. Root cause unknown (emulator notification-shade quirk, missing small-icon resource, or a scheduling bug) — debug before trusting the notification path. Reboot, swipe-kill and battery-saver checks still need the day-1 phones. (source: https://github.com/NeamulMorshed/foshol-doctor/blob/spike/phase-0/spikes/RESULTS.md)"
  - "Phase 1a final review — owner decision needed: media pre-create hook doesn't verify the authenticated device owns the evidence_id it's uploading (low blast radius today, tusd S3 keys aren't guessable)"
  - "Phase 1a final review — owner decision needed: consent.withdrawn 'publish exactly once' has a race under concurrent arq worker passes (no subscriber built yet, so no observable harm in Phase 1a)"
  - "Phase 1a final review — owner decision needed: server-side outbox has no dead-letter table; a single malformed message would stall the dispatcher forever. Reviewer's top recommendation for next phase's reliability work"
  - "Phase 1a final review — PLAN-LEVEL gap, owner decision needed: a 'forbidden' sync rejection is permanent, but the 'profile owned by another device' cause is actually transient once Phase 2 handover exists. A lost/reinstalled phone today permanently loses events for a profile it can't re-claim. Fix is a wire-contract change (new retryable rejection reason) — needs sign-off before Phase 2 handover ships"
  - "DECIDED 2026-09-12 by owner (all four recommendations approved) — the four 'Phase 1a final review' threads above are answered: (1) media pre-create ownership check: Phase 2, before any feature shows media to people; (2) consent.withdrawn becomes at-least-once, subscribers idempotent per profile, plus a per-profile advisory lock: Phase 2, with the first subscriber; (3) server-side outbox dead-letter (attempts, backoff, dead_lettered_at): before the pilot; (4) new retryable rejection reason profile_claimed, forbidden stays permanent: before the pilot. Also decided: Android backup disabled in farmer_app (Phase 1b Task 6). Details: proposals/active/farmer-app-mvp/status.yaml → phase-1a.final_review_findings.owner_decisions. The four threads stay listed until feat/phase-1b merges so that merge with main stays conflict-free; remove them then."
  - "2026-09-12, Task 15 done (commit 4bd9849): Phase 1b's code, tests and ADRs are complete, but Phase 1 has NOT exited yet (plan §12). Still open: the owner's phone checklist (S23 now; the cheapest phone A6, once it arrives, is the formal Phase 1 exit — deferred by the owner until the phase is complete, nothing attempted); p1b_exit_test.dart's first live run, which is CI's e2e job on the phase PR (the test was only confirmed to compile — no backend was started for Task 15); owner steps A14 (the Play upload key and release environment from Task 12, and the pack-signing keys from Task 13); draft PRs #14 and #15 merging; and the merge of feat/phase-1b into main. Details: proposals/active/farmer-app-mvp/status.yaml → phase_plans.phase-1b"
  - "2026-09-12, UX track: amendment-03 APPROVED by the owner. phase-1c-plan.md (design foundations) was then approved, executed and merged to main (PR #20, c416b75). The amendment adds the connectivity and location rule (offline-first everywhere; internet and coarse, on-device-only location only for share-with-neighbour and share-with-field-worker; ADR-0009 unchanged), Phase 1c design foundations before the Phase 1 exit, and a new Phase 3.5 UI/UX (weeks 12-14) with go-live unchanged. Open for the owner: brand spelling, SMS/dashboard post-MVP, greeting copy. References: docs/ux/README.md, docs/ux/reconciliation.md (source: proposals/active/farmer-app-mvp/amendment-03-ux-track-and-connectivity.md)"
blockers: []
---

# foshol-doctor

Flutter mobile application. Update `next_action` and `last_session` every session.

Use `/plan <feature>` to start work with formal approval gate.
