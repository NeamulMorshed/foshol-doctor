# fasol-content

Content-pack tooling for Fasol Doctor ([ADR-0006](../decisions/0006-content-and-model-pack-format-v1.md)).

Phase 0 validates packs against `contracts/content-pack/v1/` and the pack rules: audio for every string, agronomist sign-off, free steps first, and shareable steps free only. Building, ed25519 signing and file-level deltas arrive in Phase 1.

```bash
uv run fasol-content validate packs/fixture-rice --flavor dev    # OK
uv run fasol-content validate packs/fixture-rice --flavor prod   # fails by design: fixture reviewer, TTS placeholders
```

`packs/fixture-rice/` is fixture content, not reviewed agronomy.
