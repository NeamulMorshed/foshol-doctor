# 0009 — Privacy controls

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) §6.2

## Context

The system holds farmer data on shared handsets. At village scale, small counts and photos can re-identify people. The product promises not to capture land data (`raw/fasol-doctor-architecture-and-build-plan.md` §9).

## Decision

- **Union-level location only.** There are no latitude, longitude, GPS, boundary or tenure columns. A test enforces this (`backend/tests/test_migration.py`, `test_schema_has_no_location_columns`).
- **k-anonymity.** No published count below k = 5. Small cells roll up a level, or show a spoken empty state.
- **Consent withdrawal wins.** It hard-deletes the profile's media and voice, or crypto-shreds their per-profile keys. It drops the profile from rollups, and marks its dataset rows revoked.
- **Faces** are blurred before any image is exported to the dataset. Share cards use the pack's reference image, never the farmer's photo.
- **Access.** Row-level security scopes access to one organisation. Reviewers see only their assigned unions, and an audit log starts in Phase 2.
- **Integration events** carry identifiers and versions only, never farmer personal data ([ADR-0010](0010-clean-architecture.md)).

## Consequences

- Retention periods (N8) must be decided before any real farmer data arrives.
- So must the legal basis and hosting region (A8), and that includes the WhatsApp photo collection.
