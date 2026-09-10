---
project: foshol-doctor
started: 2026-09-10
status: active
tier: mewking
stack: flutter
last_session: 2026-09-10
last_wrap: null
session_count: 0
plan_approved: true
current_phase: phase-0-foundations
repo: https://github.com/NeamulMorshed/foshol-doctor
next_action: "Phase 0 exit test (T10) passes, also in CI. T1-T12 done; PRs #1-#7 await review; T9 (content tooling) awaits the owner's commit decision. Remaining: T13 (owner), T14 (phones). Details: proposals/active/farmer-app-mvp/status.yaml"
open_threads:
  - "PR #1 (https://github.com/NeamulMorshed/foshol-doctor/pull/1): T1-T6b, open. Merge with rebase or a merge commit, not squash"
  - "PR #2 (https://github.com/NeamulMorshed/foshol-doctor/pull/2): T7 DecisionPolicy, stacked on PR #1. Retarget to main after #1 merges"
  - "PR #3 (https://github.com/NeamulMorshed/foshol-doctor/pull/3): T8 fd_inference, stacked on PR #2"
  - "PR #4 (https://github.com/NeamulMorshed/foshol-doctor/pull/4): T5 sync push + outbox, stacked on PR #3. Run `make migrate` (now runs `make roles` first) before the backend tests"
  - "PR #5 (https://github.com/NeamulMorshed/foshol-doctor/pull/5): T10 Phase 0 exit test, stacked on PR #4. Running it locally needs the backend: make up && make migrate && make api"
  - "PR #6 (https://github.com/NeamulMorshed/foshol-doctor/pull/6): T11 CI, stacked on PR #5. First real CI run all green, including the Phase 0 exit test on a clean runner"
  - "PR #7 (https://github.com/NeamulMorshed/foshol-doctor/pull/7): T12 ADRs 0001-0010, stacked on PR #6. ci-ok green"
  - "Task 9 (content-pack schema v1 + fasol-content validate) done on branch feat/t9-content-pack (stacked on PR #7); not committed. Its PR touches contracts/, so two-approvals stays red until a second person approves"
  - "A0: hook patch committed in mewvault (b027920), kept local — NeamulMorshed has no push access to mewking2099/MewVault"
  - "Repo on personal free account; transfer to GitHub Team org after A15 (plan D6)"
  - "Day-1 non-code items A1, A2, A6, A7, A10, A15 — start not yet confirmed"
blockers: []
---

# foshol-doctor

Flutter mobile application. Update `next_action` and `last_session` every session.

Use `/plan <feature>` to start work with formal approval gate.
