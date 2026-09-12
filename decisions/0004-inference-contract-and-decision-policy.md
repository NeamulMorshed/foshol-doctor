# 0004 — Inference contract v1 and DecisionPolicy

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) §3.2, §4.1

## Context

- **What the PRD requires:** ranked candidates, an abstain flag and the model version for every diagnosis (`raw/fasol-doctor-PRD.md` §10.3).
- **The model arrives late.** The trained model depends on field photos, so the product must be built against an interface, with a placeholder behind it (`raw/fasol-doctor-architecture-and-build-plan.md` §7A).
- **A reviewer finding.** In rev 1 of the plan, the abstain rule lived in two places.

## Decision

- **The model returns raw scores only.** `DiagnosisModel.score` returns uncalibrated `ModelScores`. `PlaceholderModel` implements it today; `fd_inference_litert` will later.
- **One place decides.** `DecisionPolicy` in `fd_domain` turns a case's evidence into the PRD's `InferenceResult`:
  - only evidence types the pack marks model-eligible count;
  - all counted evidence must come from one model version;
  - calibration (temperature, per-class floors, band cutoffs) comes from the model pack;
  - "not a rice leaf" on top means out of scope, and a top candidate below its class floor means abstain. Both give the band `dont_know`.
- **The contract is frozen.** It lives in `contracts/inference/v1/inference-result.schema.json`, with shared fixtures.

## Consequences

- Swapping the placeholder for the trained model is a model-pack change. Nothing above the interface changes.
- Floors and band cutoffs are configuration, tuned without an app release.
- The contract adds `band` and `content_version` to the PRD shape (PRD amendment 5, plan §16).
- **As built:**
  - `DecisionPolicy` landed in Task 7.
  - `ModelRegistry.forVersion` returns a model together with its pack's calibration, and each case uses the model version it opened with (Task 10).
  - `DiagnoseEvidence` decides on one photo until the Phase 2 evidence loop stores raw scores per photo.
  - `fd_inference_litert` implements `DiagnosisModel` (amendment-05).
