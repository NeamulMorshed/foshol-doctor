# 0003 — Trunk-based git

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) §5.2–5.4

## Context

The architecture document's process says "PR into `develop`" (`raw/fasol-doctor-architecture-and-build-plan.md` §13). The plan already requires feature flags and fortnightly pilot releases, and a `develop` branch adds nothing to that.

## Decision

- **Protected `main`.** A pull request, linear history, CODEOWNERS review, and the required checks `ci-ok` and `two-approvals` (Task 11 builds them; Task 13's ruleset requires them).
- **Short-lived branches:** `feat/FD-<n>-slug`, `fix/…`, `content/…`, `ml/…`, `chore/…`. They are squash-merged within 2 days.
- **Releases:** release branches `release/app-0.N` are cut from `main`. Fixes land on `main` first and are cherry-picked.
- **Conventional Commits** for PR titles. CI's `pr-title` job enforces them with the scopes `app`, `domain`, `application`, `inference`, `data`, `content`, `backend`, `contracts`, `ml` and `infra`.
- **Two approvals on sensitive paths:** contracts, migrations, sync and decision code (`.github/scripts/two_approvals.sh`).

## Consequences

- There is no `develop` branch. Unfinished work ships dark, behind flags.
- A stack of dependent pull requests, where each branch builds on the one below, merges with rebase or a merge commit instead of squash. Squashing a base branch makes the branch above it conflict. Phase 0's PRs #1–#6 are such a stack.
