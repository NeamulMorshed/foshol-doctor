# Amendment 03 — UX track, Phase 3.5, and the connectivity and location rule (rev 1)

- Status: **approved** (2026-09-12). The owner approved in conversation ("approved, commit and open the PR").
- The owner delegated the open choices ("do all of these on your own one by one"), so §9 records the recommended defaults as decisions.
- Amends: `plan.md` §12 (the phase calendar; adds Phase 1c and Phase 3.5), §6.2 (adds the just-in-time location rule), and the weekly rhythm.
- Does **not** amend: the MVP scope (§2), the contracts frozen in Phase 0, ADRs 0001–0010 (ADR-0009 stays exactly as it is), the cut order, the never-cut list, or Phase 4's content.
- References: [`raw/fasol-doctor-information-architecture.md`](../../../raw/fasol-doctor-information-architecture.md), [`docs/ux/reference/fasol-doctor-prototype.html`](../../../docs/ux/reference/fasol-doctor-prototype.html), [`docs/ux/reconciliation.md`](../../../docs/ux/reconciliation.md).

## 1. What doesn't change

- Go-live stays **week 19 = 18 Jan 2027** (§4, option A).
- Every phase exit is still shown on the cheapest phone, in Bangla, with the network off.
- The outcome loop, the escalation ladder and voice on every screen still survive any cut.

## 2. The two references

The information architecture (IA v1.0) and the wireframe prototype are the reference for **what** the app does and **how it flows**: screens, order, states and copy. They're inspiration, not final, and not pixel specs. `docs/ux/reconciliation.md` maps every prototype screen to a plan feature and phase, and lists 18 conflicts with a decision for each. Where a reference conflicts with an ADR or a frozen contract, the ADR or contract wins until a new ADR changes it.

## 3. The connectivity and location rule

The owner, 2026-09-12: *"the location access and internet connection will work on specific feature like sharing, when a user want to share their diagnosis result to neighbour and field worker. otherwise the full app will be offline 1st."*

### 3.1 Offline-first, everywhere

Every farmer-facing feature completes with no network:
- first run;
- Diagnose, with every input (photo, gallery, match a picture, symptom questions, recording a voice note);
- the evidence loop, incidence sampling, and every result, including unsure and out of scope;
- the treatment plan, খাতা, follow-up and outcome, Learn and settings;
- Help. Calls use the phone network, not the internet, and the numbers are cached.

Background sync and pack updates run whenever a network happens to be available (a WorkManager network constraint, `plan.md` §5). They never block a screen.

### 3.2 The internet is used by exactly these actions

| Action | What needs the network | With no network |
| --- | --- | --- |
| **Share with a neighbour** | Delivery through the app the farmer picks (WhatsApp, Imo, Messenger, SMS; Bluetooth needs none). The hosted fallback link opens on the receiver's side | The card is made on the phone and the share sheet always opens. Bluetooth works offline |
| **Share with the field worker**: send case, request a visit, send a voice note | Delivery to the review page | Queued. Shown as "পাঠানোর অপেক্ষায়" until the server accepts it, then "পাঠানো হয়েছে", then "উত্তর এসেছে" |

Things *arriving* (worker replies, nearby alerts, pack updates) come whenever sync runs. Nothing waits for them.

### 3.3 Location is used only inside those share actions

- **Asked just in time**, the first time the farmer shares, with a spoken reason. It's never asked at first run. "এখন না" always works, and the share still goes ahead without location.
- **`ACCESS_COARSE_LOCATION` only.** Never `ACCESS_FINE_LOCATION`, never background location.
- **Used on the phone, then discarded.** The coordinates become a **union**, for field-worker routing, or a **district**, for the neighbour card, using the seeded administrative data for the pilot areas. The coordinates themselves are never stored, logged, synced or sent.
- **Only when it helps.** If the profile already has a union from first run and the farmer is sharing from home, no permission is asked. The permission is offered when the union is missing, or when the farmer says they're somewhere else.
- **ADR-0009 is unchanged:** union-level location only. `test_schema_has_no_location_columns` keeps passing.

### 3.4 What the rule doesn't allow

- Exact location sent to the field worker. If a visit needs directions, the worker calls the farmer; the directory flow already does this. Sending an exact location would need a new ADR plus the legal basis (A8).
- Location on a neighbour card finer than the district (PRD §10.11).
- Location at onboarding, or at any time in the background.

### 3.5 Enforcement

- The Android manifest has no location permission until the Phase 3 share task adds `ACCESS_COARSE_LOCATION`.
- A CI check fails if `ACCESS_FINE_LOCATION` or `ACCESS_BACKGROUND_LOCATION` ever appears in the merged manifest.
- A mobile test checks that no coordinate reaches the event store or the outbox.
- The existing backend schema test stays.

## 4. Calendar (option A)

Phase 1's code (1a and 1b) was finished on 2026-09-12, before week 1 (14 Sep 2026). The plan had it finishing at the end of week 6. That lead pays for Phase 3.5 without moving go-live.

| Phase | Plan today | Amended |
| --- | --- | --- |
| 0 Foundations | weeks 1–2 | weeks 1–2. The spikes that need real phones (S2–S4, S6) continue |
| 1 Offline vertical slice | weeks 3–6 | code done. **1c design foundations** (§5) plus the formal exit on the cheapest phone, by the end of week 3 |
| 2 Honesty layer, human backstop, outcome loop | weeks 7–10 | **weeks 4–7** (same length) |
| 3 Loops and return reasons | weeks 11–14 | **weeks 8–11** (same length) |
| **3.5 UI/UX polish and usability** | — | **weeks 12–14** (new, §7) |
| 4 Model v1, hardening, go-live | weeks 15–19 | weeks 15–19, unchanged. Go-live 18 Jan 2027 |

- **Checkpoint at the end of week 7.** If Phase 2 hasn't exited by the end of week 8, switch to **option B**: Phase 3.5 keeps its 3 weeks and go-live moves by the slip, up to 3 weeks (about 8 Feb 2027). The owner decides at the checkpoint.
- **External critical path** (§12 table): the dates are driven by the pilot and stay the same. Phase 2 needs a *test* reviewer account from week 4. Real BRAC reviewer staffing stays at week 10, and staff OTP stays at week 7.
- **Audio:**
  - Content audio (diseases, treatments, Learn) lives in the pack. It keeps the week-14 deadline and doesn't depend on the UI.
  - UI-string audio: text-to-speech placeholders in development, as today. The final recording happens in week 14, after the Phase 3.5 copy freeze at the end of week 13.
  - `prod` builds still refuse text-to-speech placeholders.

## 5. Phase 1c — design foundations (engineering housekeeping, not a redesign)

Done before the formal Phase 1 exit on the cheapest phone, so the phone checklist runs on the UI the later phases will build on. `phase-1c-plan.md` is written after this amendment is approved.

1. **Tokens.** Move the prototype's CSS tokens into `fd_ui_kit`: colours for light and dark (accent, gold, warn, surfaces, ink), a type scale, corner radii and spacing.
2. **Accessibility floors** (reconciliation C10): touch targets ≥ 48dp, primary actions ≥ 56dp, body text ≥ 16sp, contrast ≥ 4.5:1. The contrast check is a test.
3. **Fonts** (C11): Hind Siliguri and Baloo Da 2 bundled if a conjunct check and the app-size increase pass; otherwise Noto Sans Bengali. The goldens move to whichever ships.
4. **About 8 components:** card, status pill, button variants, speaker button, confidence dots (the 4-band mapping, C3), treatment step, avatar, section label.
5. **Restyle the 8 built screens:** first run, Home, capture, quality, diagnose, result, Help, Me.

## 6. Phases 2 and 3: function first

- Each feature is built to parity with its rows in `docs/ux/reconciliation.md` §2, and meets the definition of done in §4.
- `phase-2-plan.md` and `phase-3-plan.md` cite the reconciliation rows for each task.
- No visual iteration beyond the foundations, unless a Friday demo finds a usability problem that blocks the task.

## 7. Phase 3.5 — UI/UX polish and usability (weeks 12–14)

1. **Heuristic audit** of the running app against IA §1's principles, plus a seventh: physical context (outdoor glare, wet or dirty hands, one hand holding the plant).
2. **Visual design pass,** in Figma (a `design-studio/foshol-doctor` project, created by `mew` command with owner confirmation) or directly in Flutter.
3. **Accessibility:** TalkBack, font scale at 200% with Bangla conjuncts, contrast in sunlight, and band pictures that don't rely on colour alone.
4. **Two usability rounds**, 5–8 pilot farmers each, on the cheapest phone with the network off. Measures: unaided task success on the core loop (diagnose → result → act → follow-up), time to camera (< 90 s), taps to result.
5. **Copy freeze** at the end of week 13, then the UI audio recording in week 14.
6. **Goldens rebaselined,** and store screenshots drafted for Phase 4.

*Exit:* round 2 reaches ≥ 80% unaided success on the core loop (the target is confirmed with BRAC ops before round 1). Every screen passes reconciliation §4. Copy is frozen and the UI audio is recorded.

*Out of scope:* new features, and anything that changes a contract or an ADR.

## 8. Process

- **Wednesday review** gains a UX slot: the reconciliation rows due next week.
- **Tiers:**
  - design-system and navigation changes are **MewKing** (this amendment covers Phase 1c);
  - screen work within the approved IA is **Stalk**;
  - copy and visual tweaks are **Pounce**.
- **`docs/ux/reconciliation.md`** is updated at every phase exit.

## 9. Decisions

Recorded under the owner's delegation, 2026-09-12:

| # | Decision |
| --- | --- |
| D1 | Calendar option A, with the week-7 checkpoint (§4) |
| D2 | Onboarding keeps PRD #1 as built: role, then district → upazila → union, then crop. No GPS and no required name; the name is optional in Phase 3 (reconciliation C1, C2) |
| D3 | Gallery photos are allowed, through the same quality gate (C9) |
| D4 | The connectivity and location rule (§3) |
| D5 | UI/UX runs after the features, as Phase 3.5, with the foundations at Phase 1c |

**Still open for the owner:**
- O1: the brand spelling (C15).
- O2: whether the SMS channel and the dashboard stay post-MVP (C18). Default: yes.
- O3: the greeting copy (C12), at the Wednesday copy review.

## Consequences

- The pilot gets a designed, usability-tested UI *before* hardening, so Phase 4's tests and store assets cover the final UI.
- Phases 2 and 3 start 3 weeks earlier, and a test reviewer account is needed from week 4.
- If the Phase 1 exit or Phase 2 slips, option B moves go-live. That's decided at the week-7 checkpoint, not discovered in week 18.
- Exact location never exists on the server. On the phone it exists only briefly, while it's converted to a union or district inside a share action.
