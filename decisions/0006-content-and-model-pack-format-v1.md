# 0006 — Content and model pack format v1

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) §4.4, §5.5

## Context

- **Agronomy changes weekly.** A new crop, district or language should be configuration, not a release (`raw/fasol-doctor-architecture-and-build-plan.md` §8).
- **Every string needs audio**, for low-literacy users (PRD §18).
- **Binaries bloat git.** Audio masters, reference images and model files would weigh the repo down.

## Decision

- **Content packs** are YAML sources with sha256 lock files for audio and images. The binaries live in object storage. There is no Git LFS.
- **Model packs** hold the model, its labels, the calibration tuned for that model, and its eval report. Calibration travels with the model, so a new model never runs on an old model's floors.
- **A validator enforces:**
  - audio for every key in every language;
  - agronomist sign-off on treatments;
  - free steps before purchases, and no purchase steps on share cards.
  - Deferred to Phase 1, once model packs exist: matching problem IDs between the model pack and the content pack, and the 3 MB update budget.
- **Both pack types use semver.** Packs are immutable once released.

## Consequences

- An agronomist's correction is a pack release, not an app release.
- A case pins the content and model versions it opened with, so an update never rewrites advice already given ([ADR-0004](0004-inference-contract-and-decision-policy.md), [ADR-0010](0010-clean-architecture.md)).
- The schema and the validator (`fasol-content validate`) are Task 9 and check only the three content-pack rules above; model-pack cross-checks and the size budget aren't implemented yet. Signing and file-level deltas also arrive in Phase 1.
