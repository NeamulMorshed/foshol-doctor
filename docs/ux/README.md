# UX references

The farmer app is offline-first. This folder holds the design references and the record of how they map onto the plan.

| File | What it is | Status |
| --- | --- | --- |
| [`../../raw/fasol-doctor-information-architecture.md`](../../raw/fasol-doctor-information-architecture.md) | Information architecture v1.0: structure, labels, content model, taxonomies, state rules | Reference, not final. `raw/` is immutable |
| [`reference/fasol-doctor-prototype.html`](reference/fasol-doctor-prototype.html) | Clickable wireframe prototype of the farmer app, 32 screens. Open it in a browser; the right-hand panel jumps to any screen | Reference, not final. A byte-identical copy of the owner's file (SHA-256 `243ceebf7bbdc1f1…`) |
| [`reconciliation.md`](reconciliation.md) | Every prototype screen and IA section mapped to its plan feature, phase, build state and connectivity, plus the changes we're making and why | Living document, updated at every phase exit |
| [`../../proposals/active/farmer-app-mvp/amendment-03-ux-track-and-connectivity.md`](../../proposals/active/farmer-app-mvp/amendment-03-ux-track-and-connectivity.md) | The plan change: the connectivity and location rule, Phase 3.5 (UI/UX), and the design foundations at Phase 1 exit | Approved 2026-09-12 |

## How to use them

- The references say **what** to build and **how it flows**: screens, order, states and copy. They are not pixel specs. Visual polish is Phase 3.5's job.
- Phases 2 and 3 build each feature to **function parity** with the references. A screen is done when it meets [`reconciliation.md` §4](reconciliation.md#4-definition-of-done-for-a-screen-phases-1c-2-and-3).
- When a reference conflicts with an ADR or a frozen contract, the ADR or contract wins until a new ADR changes it. Every known conflict and its decision is in [`reconciliation.md` §3](reconciliation.md#3-conflicts-and-decisions).
- The app is offline-first. Internet and location are used only by the share actions ([amendment-03 §3](../../proposals/active/farmer-app-mvp/amendment-03-ux-track-and-connectivity.md#3-the-connectivity-and-location-rule)).
