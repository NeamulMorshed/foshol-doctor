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
- **P1b-4, the runtime format (Phase 1b, Tasks 1 and 3):** `fasol-content build` turns a YAML pack into the single JSON the phone reads — `Catalogue` and `AgronomyRules` over it (`fd_content`'s `PackShelf`, `PackCatalogue`, `PackAgronomyRules`). The source-to-runtime split holds: `validate`/`build`/`sign` never touch the phone's copy in place.
- **Ed25519 signing (Phase 1b, Task 13):** `fasol-content sign` writes and signs the manifest (`content_version`, per-file sha256, sizes) with an Ed25519 key; the backend's publish path and the phone's `DirectoryPackInstaller` both verify the signature over the exact received bytes before parsing anything. Deferred at Task 9 is done; a pack the app installs is a signed release, not a trusted download.
- **P1b-17, packs in Postgres (Phase 1b, Task 13 — owner decision 2026-09-12, changes plan §3):** built pack files live in the backend's `content.files` table (bytea), served by the API at `/v1/content/files/{sha256}`, not in S3/SeaweedFS as this ADR's Decision originally said. Object storage stays for evidence photos only (unrelated to packs). Revisit if pack sizes grow past what Postgres storage should carry.
- **Gallery photos (Phase 2a, amendment-04):** photos are pack content, like audio. `images.lock` maps each photo key to its sha256, source, credit and licence; `fasol-content build` copies each photo to `images/<sha256>.jpg`, and the manifest's path pattern accepts that name. Openly licensed web photos (`source: web-placeholder`) are committed in the fixture pack for development only, a narrow exception to this ADR's "binaries live in object storage"; `prod` refuses them, and also refuses a Gallery disease with fewer than 3 photos (P2a-12). Real photos come from object storage through `--image-dir`. Known limit: the phone reuses files only from installed updates, never from the baseline in the app's assets, so the first update downloads every photo again. Before the A2 photos land, reuse baseline files or split photo updates, to stay under the 3 MB budget (PRD §19). Before any app release that can meet a photo pack, gate it with min_app_version: a pre-2a app rejects images/ manifest paths before it reaches the version check, and reports a signature failure.
- **The first model pack (amendment-05):** `rice-v0.1.0` ships in app assets for `dev` and `staging` only; its `.tflite` is rebuilt from `model.lock`. CI's `mobile-release` job builds a staging APK with no `model.tflite` at all — it can't rebuild one, since that needs TensorFlow and the uncommitted zip — so a CI-built staging APK runs the placeholder and reports the refusal to Sentry once per start; the measured 25.91 MB staging download figure is from a local build, not a CI one. Decided 2026-09-13 (owner-delegated): accept that per-start report until Phase 4 delivers downloadable model packs, rather than publishing the model file for CI to fetch. Enabling the model in `prod` later needs three coordinated edits: the `flavors: [dev, staging]` asset entry in `farmer_app/pubspec.yaml`, `chooseModel`'s prod branch in `farmer_app/lib/bootstrap/model_pack.dart`, and a gated pack (`gated: true`).
- **Asks and describe rules (Phase 2b):** `rules/evidence_policy.yaml` gains `asks` (a pair of look-alikes → the evidence type that separates them, a prompt key and an example photo) and a `default_ask`; every ask's type must be model-eligible. `describe/rules.yaml` is required: parts, symptom pictures with candidate scores, and 3–5 yes/no questions with multipliers. Example and symptom pictures are `images.lock` keys, built to `images/<sha256>.jpg` like Gallery photos.
