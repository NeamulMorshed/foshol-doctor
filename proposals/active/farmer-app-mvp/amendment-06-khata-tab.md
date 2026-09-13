# Amendment 06 — Khata replaces Me (rev 1)

- Status: **approved** (2026-09-13), by the owner in conversation, as a short chat plan. Tier: Stalk, the owner's choice — amendment-03 §8 would make a navigation change MewKing, but the owner chose the lighter route for this iteration.
- Amends:
  - amendment-04 G1 (Khata under Me, Phase 3) — reversed;
  - `plan.md` §2.1's navigation row;
  - `docs/ux/reconciliation.md` rows 21 and 28, and decision C19;
  - PRD #19's timing (history is now in 2b, automatic, not Phase 3).

## 1. What the owner asked for

The owner, 2026-09-13, on the second tab:

> *"Khata will be a history page, when a user saw their disease they can save it in their history. and no need the profile page from nav bar(me)."*

Then, answering the follow-up questions:

1. Staff enrolment ("connect this phone") moves to Help.
2. Khata lists every diagnosis automatically, newest first — no save button.
3. A short chat plan, not a formal `plan.md` (Stalk tier).

## 2. What changes

1. **Slot 4 is খাতা (Khata).** Me is gone from the bottom nav.
2. **Khata is every case with a presented diagnosis**, newest first, read from the event log via `CaseHistory`/`ListCases` — no new event type. A row shows its title, band and status; there are no dates in v1 (no spoken-date helper exists yet).
3. **A named-disease row opens the disease page.** An out-of-scope or unsure case shows in the list but doesn't route to a disease page.
4. **Staff enrolment ("connect this phone") lives at the bottom of Help**, below the call-centre button, where amendment-04's Me-based coming-soon card used to point.
5. **The coming-soon card is gone.** Nothing in the nav is a placeholder any more.

## 3. What stays true

- **Offline.** Khata reads the local event log; no network.
- **Voice.** Every khata row keeps its speaker, same as every other card.
- **Contracts v1 unchanged.** No new event type, no schema change — `CaseHistory`/`ListCases` read the existing `diagnosisPresented` events.
- **Reopening an old case's full result stays Phase 3** (F4, "diagnose again" / "ask about this").
- **The profile switcher stays Phase 3.** Removing Me from the nav doesn't pull that work forward.

## 4. Consequences

- `docs/ux/reconciliation.md` row 21 (`history`) moves from "◐ (coming-soon card under Me, 2a)" to built in 2b, slot 4, automatic; row 28 (`me`) is removed from the nav; C19 gets a trailing note recording the reversal.
- `plan.md` §2.1's navigation row reads "Home · Gallery · Diagnose · Help · Khata".
- `proposals/active/farmer-app-mvp/status.yaml` and `Project_Status.md` record this as iteration 2 on the same phase-2b PR, alongside the five polish fixes (K5) — nothing here claims the PR has merged.
