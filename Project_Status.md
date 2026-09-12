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
current_phase: phase-1b-offline-vertical-slice
repo: https://github.com/NeamulMorshed/foshol-doctor
next_action: "Phase 1a DONE and merged to main (5016ce3, fast-forward, local merge only — not pushed until now). 14 tasks executed via subagent-driven-development: drift event store + outbox/dead-letter, backend identity (enrolment/rotating tokens/family revocation), device_profiles membership, sync pull with a safe cursor, consent ledger, arq worker, tus/SeaweedFS media uploads, device auth with single-flight refresh. Every task reviewed clean; final whole-branch review (opus) found zero Critical issues, confirmed all safety-critical decisions hold end-to-end; live exit test passed 4x against the real stack. Fix wave applied and re-reviewed clean: tusd hook token now fails closed outside local, mobile/pubspec.lock committed, a mixed-page regression test added, malformed-HTTP-response handling hardened, CI migration check strengthened to a full round-trip. Three Important findings and one plan-level design gap deliberately left for an owner decision (see open_threads). 2026-09-12: PR #8 squash-merged (1958d88). proposals/active/farmer-app-mvp/phase-1b-plan.md written — 15 tasks from the fd_content runtime to a signed release build and pack updates, with phone checkpoints on the owner's S23 at T6, T7, T10, T11. Owner approved all decisions P1b-1..P1b-20 on 2026-09-12 (P1b-17 changes plan §3: pack files in Postgres, not S3). NOW: executing Tasks 1-15 via subagent-driven-development on branch feat/phase-1b (ledger: .superpowers/sdd/phase-1b-plan/progress.md). Details: proposals/active/farmer-app-mvp/status.yaml"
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
blockers: []
---

# foshol-doctor

Flutter mobile application. Update `next_action` and `last_session` every session.

Use `/plan <feature>` to start work with formal approval gate.
