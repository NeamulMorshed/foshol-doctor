---
project: foshol-doctor
started: 2026-09-10
status: active
tier: mewking
stack: flutter
last_session: 2026-09-11
last_wrap: null
session_count: 0
plan_approved: true
current_phase: phase-0-foundations
repo: https://github.com/NeamulMorshed/foshol-doctor
next_action: "PRs #1-#7, #9 and #10 merged to main. PR #8 (T9 content-pack) is open, all code checks green, blocked only on the two-approvals gate. T13 is deferred: the org (github.com/foshol-doctor) exists but is on the Free plan — branch protection rulesets need Team, owner is upgrading billing when ready. T14 in progress on branch spike/phase-0 (never merged except RESULTS.md/ADR-0002): Steps 1-2 done (scaffold, dependency review). S1, S4 and S5 pass functionally on the fd_lowend_2gb emulator per amendment-02 — S4 verified end to end against a real local backend (50/50 events drained). S6 has an open finding: the scheduled alarm fires (confirmed in dumpsys) but no notification surfaces afterward — root cause not found this session. S2 blocked — needs a stand-in .tflite model and 20 test photos, neither available here. S3, the OEM-specific trial matrices for S4/S6, and every real Pass: threshold still need the day-1 phones. Details: proposals/active/farmer-app-mvp/status.yaml"
open_threads:
  - "PR #8 (https://github.com/NeamulMorshed/foshol-doctor/pull/8): T9 content-pack. mobile/backend/content/architecture/e2e/ci-ok all pass. two-approvals fails — needs a second reviewer to approve before merge"
  - "T13: org github.com/foshol-doctor created, plan is free — owner upgrades to Team plan when ready, then T13 resumes at Step 2 (teams)"
  - "A0: hook patch committed in mewvault (b027920), kept local — NeamulMorshed has no push access to mewking2099/MewVault"
  - "Repo on personal free account; transfer to foshol-doctor org after its Team-plan upgrade"
  - "Day-1 non-code items A1, A2, A6, A7, A10 — start not yet confirmed"
  - "T14: S2 (LiteRT inference) needs a stand-in .tflite model and 20 test photos — provide these to unblock, or wait for the ML engineer's model pack"
  - "T14: S6's notification-after-alarm-fires path needs debugging (spikes/RESULTS.md) — the fallback DB screen works, the OS notification itself doesn't surface"
blockers: []
---

# foshol-doctor

Flutter mobile application. Update `next_action` and `last_session` every session.

Use `/plan <feature>` to start work with formal approval gate.
