# 0001 — Monorepo layout

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) §5.1, decision D8

## Context

Four toolchains build Fasol Doctor: Flutter/Dart (the farmer app and its packages), Python/FastAPI (the backend), the content tooling, and the ML pipeline. They share frozen contracts: JSON Schemas and fixtures that both the Dart and the Python test suites run.

The vault's code silo makes each project one git repository (`software-projects/CLAUDE.md`). Its default layout is `src/` + `tests/`.

## Decision

One repository at the project root:

| Folder | Holds |
|---|---|
| `mobile/` | the pub workspace: `apps/farmer_app` and the `packages/fd_*` packages |
| `backend/` | the uv project `fasol-api` and its Alembic migrations |
| `contracts/` | JSON Schemas, `openapi.json`, and the shared fixtures |
| `content/` | content packs and their tooling (Task 9) |
| `ml/` | training, the eval gate and the model registry manifests |
| `infra/` | the local Docker stack and database init scripts |
| `.github/` | CI and review-gate workflows (Task 11) |

- **Vault documents are committed:** `raw/`, `proposals/`, `decisions/`, `wiki/`, `CLAUDE.md` and `Project_Status.md`.
- **Session noise is ignored:** `log.md`, `.obsidian/` and session files are in `.gitignore`.
- **Native test layouts.** Each toolchain keeps its own: `backend/tests/`, and `test/` inside each Dart package. The silo's single `src/` + `tests/` is not used.

## Consequences

- A contract change and both of its implementations land in one pull request.
- CI is path-filtered, so a mobile-only change doesn't run the backend jobs ([ADR-0003](0003-trunk-based-git.md); `.github/workflows/ci.yml`).
- This deviates from the silo's `src/` + `tests/` convention on purpose.
