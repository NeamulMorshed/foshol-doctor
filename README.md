# Fasol Doctor

Offline-first crop diagnosis for smallholder rice farmers (BRAC pilot).
Source of truth: `raw/fasol-doctor-PRD.md`. Build plan: `proposals/active/farmer-app-mvp/plan.md`.

## Getting started

1. Machine setup: `proposals/active/farmer-app-mvp/plan.md` §8.1.
2. `make doctor` — every line must say `ok`.
3. `pre-commit install`
4. Backend: `make up && make migrate && make api` (API on http://localhost:8000).
5. Mobile: `cd mobile && fvm flutter pub get`.
   - `make up` starts Postgres, Redis, SeaweedFS (S3) and tusd, and creates the `fasol-media` bucket.
   - `make worker` runs the outbox dispatcher (consent and other integration events).
   - `make enrolment-code ORG=<organisation uuid>` issues a device enrolment code (local only accepts
     the integrity token `local-dev`).

## Layout

`mobile/` Dart workspace · `backend/` FastAPI · `content/` content packs + tooling ·
`contracts/` frozen schemas + shared fixtures · `ml/` training + evaluation gate ·
`infra/` local stack · `decisions/` ADRs · `raw/` immutable source documents.
