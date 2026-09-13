# Reconciliation: IA and prototype → plan

- Written: 2026-09-12. Update at every phase exit.
- Sources: the IA ([`raw/fasol-doctor-information-architecture.md`](../../raw/fasol-doctor-information-architecture.md), "IA" below); the prototype ([`reference/fasol-doctor-prototype.html`](reference/fasol-doctor-prototype.html)); [`plan.md`](../../proposals/active/farmer-app-mvp/plan.md) §2.1 feature table ("PRD #") and §12 phases; [amendment-03](../../proposals/active/farmer-app-mvp/amendment-03-ux-track-and-connectivity.md).
- Both references are inspiration, not final. We change them where the plan, an ADR, a contract or plain usability says so. Every change is listed in §3 with its reason.

## 1. How the references fit together

- **The IA** fixes the structure: the 5-slot nav with Diagnose raised in the middle, a depth of 3 or fewer levels, the Home priority queue, spoken labels, the controlled vocabularies, the state rules (§9) and the deliberate absences (§10).
- **The prototype** shows the experience: the screens, their order, the copy, and a visual system (colour tokens with a dark mode, Hind Siliguri and Baloo Da 2 fonts, cards, pills, a speaker button beside every line, confidence dots).
- **The app today** is Phase 1b, merged to `main` at `4231175` on 2026-09-12. It works end to end offline, but it's visually bare: the whole theme is one seed colour and a few font sizes (`mobile/packages/fd_ui_kit/lib/src/theme.dart`).

## 2. Screen map

Legend. **Today:** ● built and working (unstyled) · ◐ partly built · ○ not built. **Net:** does the screen need the internet? **Loc:** does it ever read location? Both follow the rule in [amendment-03 §3](../../proposals/active/farmer-app-mvp/amendment-03-ux-track-and-connectivity.md#3-the-connectivity-and-location-rule).

| # | Prototype screen | IA node | PRD # | Phase | Today | Net | Loc | What changes from the prototype |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `splash` | — | — | 3.5 | ○ | no | no | A brand moment only, never a gate. Skipped on later launches |
| 2 | `onboardName` | Me › this profile | 2, 20 | 3 | ○ | no | no | Name is optional and asked later, with the profile chooser; a voice clip or typed. Not part of first run (C1) |
| 3 | `onboardLocation` | first run | 1 | 1 | ● as a list picker · restyled in 1c | no | **no** | Replaced by the district → upazila → union picker that's already built. No GPS at first run (C2) |
| 4 | `profileChooser` | L0 profile chooser | 2 | 3 | ○ | no | no | Only shown when there's more than 1 profile. "Helping someone else" is the role answer from first run |
| 5 | `home` | Home | Home row | 1 shell · 2 & 3 cards | ◐ · restyled in 1c · the follow-up card in 2b | no | no | A computed ranking with at most 4 cards, a new "worker replied" card, and a spoken empty state (C6). A due follow-up comes first (2b) |
| 6 | `alertDetail` | Alert detail | 17 | 3 | ○ | arrives by sync | no | No count below k = 5. "আমার জমি দেখুন" opens Diagnose with this problem as the hypothesis |
| 7 | `diagnoseEntry` | Diagnose | 3, 12, 13 | 2 | ◐ photo and describe (2b); the voice note is 2c | no | no | Keep all three inputs; the photo is the default and the largest |
| 8 | `capturePhoto` · view | Guided capture | 3 | 1 | ● · restyled in 1c | no | no | Checklist chips and the coaching line already match. Restyle only |
| 8b | `capturePhoto` · rejected | Quality check | 3 | 1 | ● quality screen · restyled in 1c | no | no | Keep "use anyway" (PRD #3) |
| 8c | `capturePhoto` · gallery | — | 3 | — | withdrawn | no | no | Withdrawn: only the Gallery tab is called গ্যালারি (amendment-04 G6) |
| 9 | `captureMatch` | Describe path | 12 | 2 | replaced | no | no | Replaced by the Gallery tab (amendment-04 §2.8); the describe path keeps row 11 |
| 10 | `captureVoice` | Voice note | 13 | 2 | ○ | **to send** (queued) | optional at send | 60 s or less, never transcribed. States when a reply will come. Queued, then sent, then answered (C7) |
| 11 | `symptomQ` | Describe path | 12 | 2 | ● 2b | no | no | Rule scorer, 3–5 questions, picture answers where possible. Taps only; spoken yes/no is deferred (C20) |
| 12 | `whichField` | Which field? | 20 | 3 | ○ | no | no | Asked **after** the provisional result, and only with more than 1 field (C5) |
| 13 | `provisional` | Provisional result | 5, 9 | 1 core · 2 | ● 2b | no | no | Three dots: 3 = `very_sure`, 2 = `fairly_sure`, 1 = `unsure`; `dont_know` shows none and replaces the screen (C3; decided in phase-1c P1c-3) |
| 14 | `captureAsk` | Evidence loop | 6 | 2 | ● 2b | no | no | An example image with every ask; at most 3 asks; stop at any time |
| 15 | `evidenceLoop` | Evidence loop | 6 | 2 | ● 2b | no | no | A rising-certainty row, as in the prototype. TalkBack reads a word, never a number |
| 16 | `incidence` | Incidence sampling | 7 | 2 | ● 2b | no | no | Skippable; skipping sets the urgency to "monitor". One tap per plant, 3 or 4 plants, no photos (P2b-6) |
| 17 | `resultConfident` | Result | 8, 11 | 1 core · 2 complete · 3 extras | ◐ · restyled in 1c | no | no | What I saw, what I ruled out, act within, steps with cost, the don't warning, gated chemical steps, a done tap per step. The nearby line, "worked for others" and Share come in Phase 3. "এটা ঠিক না" records a dispute (2b). |
| 18 | `resultUnsure` | Unsure screen | 9 | 2 | ● 2b | no | no | Replaces the result. No ranked list below the floor. The call centre stands in for the ladder until 2c |
| 19 | `resultOOS` | Out of scope | 10 | 2 | ● 2b | no | no | A second out-of-scope result in the same case routes to a person. Until 2c: it leads with the call centre |
| 20 | `escalate` | Ask a person | 14, 15 | 2 | ◐ call-centre dial · restyled in 1c | send case / visit: **yes** (queued). Calls: no (phone network) | optional at send | Add "এই নম্বরটি ভুল". A closed office never looks open (C14) |
| 21 | `history` | খাতা (slot 4) | 19 | 2b | ● 2b | no | no | Every diagnosis, newest first, from the event log (`CaseHistory`/`ListCases`, no new event type). Returns to the nav bar (amendment-06) |
| 22 | `fieldDetail` | Field | 20 | 3 | ○ | no | no | The field's name is a voice clip, never transcribed. No size or GPS entry |
| 23 | `caseDetail` | Case | 19 | 3 | ○ | no | no | What was found, what was advised, what happened. Diagnose again · ask about this |
| 24 | `followUp` | Follow-up | 16 | 2 | ● 2b | no | no | The prompt names the farmer and the field (from Phase 3, C21). One reminder, then quiet |
| 25 | `outcomeRecorded` | Outcome | 16 | 2 | ● 2b (the escalation itself is 2c) | "worse" escalation: queued | no | "খারাপ হয়েছে" escalates immediately, top priority |
| 26 | `help` | সাহায্য | 14, 15 | 2 | ◐ · restyled in 1c | calls: no | no | — |
| 27 | `sentCases` | My sent cases | — | 2 | ○ | status arrives by sync | no | Queued, sent and answered look different (C7) |
| 28 | `me` | আমি | — | 1 · 3 | removed (amendment-06) | no | no | Enrolment under Help |
| 29 | `settings` | Settings | 24 | 3 | ○ | no | no | Consent withdrawal gets its own confirmation screen (C8) |
| 30 | `learn` | শিখুন | 21 | 3 | ○ | no | no | Browsed by picture category. No search |
| 31 | `learnTopic` | Learn topic | 21 | 3 | ○ | no | no | Fully offline, from the content pack |
| 32 | `comingSoon` | Coming soon | — | 3 | ◐ (আমার খাতা placeholder, under Me) · restyled in 1c | no | no | No fake data. The demand tap is queued. First item on the cut list |
| + | *(new, amendment-04)* Gallery tab | slot 2: গ্যালারি | — | 2a | ● | no | no | Pack disease photos one at a time; Previous and Next; mark the matches; 3 marks enable রোগটি দেখুন; most marks wins, and a tie asks the farmer (G3) |
| + | *(new, amendment-04)* Disease details | Gallery › disease | — | 2a | ● | no | no | Name, photo, "matched by pictures", description, the call-centre number directly below it, typical signs, free steps only, take a leaf photo. No confidence picture (G4, G5) |
| + | *(not in the prototype)* Share preview | Share preview (L3) | 18 | 3 | ○ | delivery through the chosen app | optional, **district only** | Replaces the prototype's toast. Always preview before sending. Pack reference image, never the farmer's photo; the first free action only; an audio clip; no name, field or location finer than district (C13) |

## 3. Conflicts and decisions

| # | The reference says | Conflicts with | Decision |
| --- | --- | --- | --- |
| C1 | Prototype: first run asks the farmer to type a name | IA §2 (name optional); PRD #1 (camera in < 90 s and < 7 taps); low literacy | Name is optional and comes later (Phase 3, profile chooser), as a voice clip or typed. First run stays as built |
| C2 | Prototype: first run reads GPS | ADR-0009 (union-level location only, no coordinate columns); IA §10; the owner's rule (amendment-03 §3) | No location at first run. The union comes from the picker. Location is read only in the share actions, converted to a union or district on the phone, then discarded |
| C3 | Prototype: 3 confidence dots | Contract `inference-result` band enum: `very_sure`, `fairly_sure`, `unsure`, `dont_know` | Dots 3, 2, 1 map to the first three. `dont_know` never shows dots; the unsure screen replaces the result |
| C4 | Prototype: "match a picture" leads to a normal result | PRD #12: the describe path is a rule scorer with the band capped at `fairly_sure` | Match-a-picture enters the describe path, and the cap applies. Superseded by the Gallery tab (amendment-04 §2.8). |
| C5 | Prototype: "which field?" comes before the first guess | plan §14 open decision 5 and flows §19 Q1, which both recommend after | After the provisional result, and only with more than 1 field |
| C6 | Prototype: Home shows 4 fixed cards | IA §3.3: a computed priority queue, at most 4 cards, a spoken empty state | Implement the ranking as a pure, tested function in `fd_domain`. Add a "worker replied" card as rank 1 alongside "worse", because IA §3.5 marks a reply as high priority but §3.3 has no card for it |
| C7 | Prototype: "send case" shows "পাঠানো হয়েছে" at once, even offline | IA §9: sent and waiting must look different | Three states: "পাঠানোর অপেক্ষায়" (queued), "পাঠানো হয়েছে" (the server accepted it), "উত্তর এসেছে" (answered) |
| C8 | Prototype: consent is a checkbox in settings | ADR-0009: withdrawal wins and is final (it hard-deletes media and voice) | A dedicated confirmation screen that says, and speaks, what gets deleted |
| C9 | Prototype: pick from the gallery | Not in the plan. The model expects fresh field photos | Withdrawn by amendment-04 G6: only the Gallery tab is called গ্যালারি |
| C10 | Prototype: 34 px speaker button, 11–12.5 px labels | Outdoor use, older users, low literacy | Floors: touch targets ≥ 48dp, primary actions ≥ 56dp, body text ≥ 16sp, contrast ≥ 4.5:1 |
| C11 | Prototype: Hind Siliguri and Baloo Da 2, loaded from Google Fonts | The app must work offline | **Owner's choice (2026-09-12): Noto Sans Bengali**, static Regular and SemiBold, bundled in the app (SIL OFL 1.1). The goldens use it too (phase-1c P1c-2) |
| C12 | Prototype: Home greets with "নমস্কার" | Most pilot farmers are Muslim; "আসসালামু আলাইকুম" would exclude Hindu farmers | A neutral greeting: the name alone, or "স্বাগতম". Confirm at the Wednesday copy review |
| C13 | Prototype: Share is a toast | PRD #18, §10.11 | A full share preview (see the + row in §2) |
| C14 | Prototype: escalation has no "wrong number" | PRD #14 | Add "এই নম্বরটি ভুল" to every directory entry |
| C15 | Prototype says "Foshol Doctor"; the PRD and IA say "Fasol Doctor"; the repo is `foshol-doctor` | Store listing, share cards and audio all need one name | **Open: owner decision** before Phase 3.5 records audio |
| C16 | Prototype has a dark mode | Outdoor sunlight | Keep the dark tokens. Light is the default; dark follows the system setting. Check outdoor contrast in Phase 3.5 |
| C17 | IA §4: a field-worker console | ADR-0007: a review page instead for the MVP; the console is the first post-MVP increment | Carry the console's queue types and override screen over to the Phase 2 review page. Build the console after the MVP |
| C18 | IA §5 institutional dashboard · IA §6 SMS | Neither is in plan §12's phases | Post-MVP unless the owner reopens them. The IA sections stay as the target |
| C19 | The owner (2026-09-12): the second tab becomes a Gallery of disease photos | PRD §21 and IA §3.1: slot 2 is খাতা | amendment-04: slot 2 is the Gallery; Khata moves under Me, still Phase 3. amendment-06 (2026-09-13): Khata returns to the bar in slot 4, Me removed |
| C20 | PRD §10.2: the describe path's questions by tap or constrained voice, read back | Phase 2b: taps only (phase-2b decision P2b-9) | Constrained voice needs an offline Bangla recogniser and a dependency review. Revisit in Phase 3.5 |
| C21 | Row 24: the follow-up names the farmer and the field | Phase 2b: "আপনার ধান কেমন আছে?" (P2b-13) | Profiles and fields get names in Phase 3 (rows 2 and 22); the notification names them then |

## 4. Definition of done for a screen (Phases 1c, 2 and 3)

A screen isn't finished until every item holds:

1. **It works in aeroplane mode.** The only exception is a share action's delivery step, which queues and says so.
2. **Every state exists** (IA §9): offline marker, queued, sent vs waiting, unsure, out of scope, stale content, empty (a spoken sentence and one action), loading, error.
3. **The copy follows** the IA §3.4 vocabulary and the prototype's wording. Every string goes through a `SpokenText` key with an audio key; CI's raw-string check enforces this.
4. **It's built only from `fd_ui_kit`** tokens and components: no one-off colours, sizes or fonts.
5. **It's tested:** unit and widget tests, plus a golden for each state.
6. **It passes the Friday demo** on the cheapest phone, in Bangla, with the network off.
7. **Its row in §2 is updated.**

## 5. IA sections → where they land

| IA section | Where it lands |
| --- | --- |
| §1 Principles | Every phase. Phase 3.5 audits against them, plus a seventh: **physical context** (outdoor glare, wet or dirty hands, one hand holding the plant) |
| §2 Content model | Already in the contracts and the domain model (Phase 0–1). Override, Escalation and Alert objects arrive in Phase 2–3 |
| §3 Farmer app | §2 above |
| §4 Console | Queue and override on the Phase 2 review page (C17); the console after the MVP |
| §5 Dashboard · §6 SMS | After the MVP (C18) |
| §7 Taxonomies | Case status, band and outcome are frozen in the contracts. Override reasons land with the Phase 2 review page; the treatment facets are in the content pack schema (ADR-0006) |
| §8 Content pack IA | Done: ADR-0006, content-pack v1, signed packs (Phase 1b) |
| §9 State IA | §4 item 2, every screen |
| §10 Absences | Enforced: no location columns (a backend test), no search, no paywall, no inbox |
| §11 Build order | Steps 1–2 (vocabularies, pack schema) were done in Phase 0. The farmer sitemap and Home ranking follow §2 above |
