# 0008 — The pilot is the first production cohort

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) §8.5, §5.4

## Context

The architecture document lists four environments: local, staging, pilot and production (`raw/fasol-doctor-architecture-and-build-plan.md` §13). A separate pilot environment with its own applicationId would force every pilot farmer to reinstall, and lose their data, when the app moves to production. The Play applicationId can't be changed once published.

## Decision

- **Three backend environments:** `local` → `staging` → `production`.
- **App flavors:** `dev` and `staging` carry applicationId suffixes. `prod` uses the final applicationId.
- **The pilot** runs the `prod` flavor on Play's closed testing track.
- **One versionCode sequence** is issued by CI across all branches, and Play gets AAB builds only.
- **Packs promote independently.** Content and model packs move through the environments separately from app builds.

## Consequences

- Moving from pilot to general availability needs no reinstall and no data migration.
- This deviates from the architecture document's four-environment list (PRD amendment 3, plan §16).
- The applicationId (A11) must be final before the week-6 internal-track release.
