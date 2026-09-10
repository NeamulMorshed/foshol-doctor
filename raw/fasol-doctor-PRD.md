# Fasol Doctor — Product Requirements Document

Version 1.0 · September 2026 · Status: source of truth
Owner: Nahid · Pilot partner: BRAC · Scope: MVP

> This is the master PRD held in the MewVault wiki. Every silo and every session reads from it. It is written to be accurate, logical and practical — a specification, not a pitch. When reality and this document disagree, update this document; do not let the two drift.

---

## Part I — Foundation

### 1. Summary

Fasol Doctor is an offline-first Android product that lets a smallholder rice farmer in rural Bangladesh photograph a sick plant and receive, within a few minutes and with no internet connection, a spoken diagnosis, a confidence level, an action plan they can act on today, and a clear path to a real human when the system is unsure. It closes the loop by following up on whether the treatment worked, and feeds confirmed outcomes and expert corrections back into an improving model.

It serves three users on one system: the **farmer** who produces cases and outcomes, the **field worker** who catches and corrects what the model cannot, and the **institution** (BRAC first) that consumes the anonymised aggregate — trends, outbreaks, outcomes, model performance — and funds the programme.

The diagnosis is free forever on every channel. Monetisation sits on the aggregate layer, never on a farmer's diagnosis.

### 2. The problem

A smallholder farmer who sees something wrong with a crop has poor options. Extension officers are stretched thin and far away. A wrong guess means a wasted spray, a poisoned field, or a lost harvest. The common failure is over-treatment — applying the wrong chemical, or too much of the right one — which costs money the farmer doesn't have and damages the soil they depend on.

The farmer also faces four constraints that most agricultural apps ignore: intermittent or absent network, a cheap low-storage Android phone, low literacy, and often no personal device at all. Any product that assumes connectivity, reading ability, or one-phone-per-person excludes exactly the people it means to serve.

### 3. Goals and non-goals

**Goals (MVP)**
- A farmer completes a full diagnosis with zero network, in Bangla, spoken aloud, on a cheap handset.
- The system gives an honest answer — including "I don't know" — and always offers a human.
- The treatment plan is actionable today, quantity-based, free-actions-first, with dangerous instincts named.
- The loop closes: follow-up captures whether it worked.
- Every case the model can't handle reaches a named human, and every expert correction is captured as training data.
- The institution sees real trends and can trigger a targeted response.

**Non-goals (MVP)**
- Marketplace, verified-seller commerce, insurance, credit.
- Yield prediction, satellite or drone analysis.
- Open-vocabulary voice transcription or free-text search.
- Multi-country configuration.
- More than the pilot crop and its disease set.
- A partner API beyond CSV export.

### 4. Success metrics

| Metric | What it tells us | MVP target direction |
| --- | --- | --- |
| Time from capture to result | Is it fast enough offline | Under 3 minutes end to end |
| Offline completion rate | Does the core promise hold | The overwhelming majority of diagnoses complete with no live network |
| Diagnosis → action rate | Did the farmer actually do something | Most confident diagnoses lead to a recorded action |
| Follow-up completion rate | Is the loop closing | A meaningful share of cases get an outcome |
| Escalation resolution time | Is the human promise kept | Within the window the app states |
| Field worker override rate | Is the model trustworthy, and improving | Tracked per model version, trending down |
| App retention / storage footprint | Do farmers keep it installed | Install stays under budget; app is not uninstalled for space |
| Resolution rate by treatment | Does the advice work | Established as a baseline in the pilot |

These are directional for MVP because the pilot exists to set the real baselines. What matters is that each is instrumented from day one.

### 5. Users

**Farmer (primary).** Rice smallholder, rural union, cheap Android phone or none, low literacy, intermittent network. May share a handset. Wants: to know what's wrong and what to do, fast, without spending money they don't need to. Speaks and listens far more comfortably than they read.

**Field worker (secondary, essential).** A trained agricultural worker or BRAC field agent covering roughly 60 households in a union. Uses a tablet console. Diagnoses in person, reviews escalations remotely, corrects the model, and is the human the app promises. Works most of the day with no connectivity.

**Institutional user (secondary).** BRAC programme staff first; later DAE, MFIs, insurers, researchers. Uses a web dashboard. Wants: to see what's spreading where, trigger a response, and measure whether it worked. Never needs — and never gets — an individual farmer's data.

---

## Part II — Scope and features

### 6. MVP feature list

Grouped by user surface. Each feature has functional requirements in Part III.

**Farmer app**
1. First-run onboarding (language, role, location, crop)
2. Multi-profile per device with per-profile consent
3. Guided photo capture with on-device quality checks
4. On-device AI diagnosis (behind a frozen inference contract)
5. Provisional result on the first image
6. Evidence loop (up to 3 targeted follow-up shots)
7. Incidence sampling
8. Result screen (diagnosis, confidence, what I saw, what I ruled out, spread)
9. Confidence and uncertainty handling, including abstention
10. Out-of-scope handling ("that isn't rice")
11. Treatment / action plan (ordered, quantity-based, free-first, warnings)
12. Describe path (no usable photo)
13. Voice note to a human
14. Expert escalation ladder (field worker → office → call centre)
15. Emergency / call-centre quick dial
16. Follow-up and outcome capture
17. Nearby outbreak alerts
18. Share with a neighbour
19. History ("khata"), grouped by field
20. Implicit field records (no field-management screen)
21. Disease & prevention library ("Learn")
22. Offline-first sync
23. Full audio (spoken) on every screen
24. Settings (language, alert radius, notifications, data/storage, consent)

**Field worker console**
25. Today (prioritised queue of what needs a human)
26. Assisted diagnosis (uncapped evidence loop, attributed to the farmer)
27. Review queue (low confidence, out-of-scope, voice notes, disputes, worse outcomes)
28. Override with mandatory reason
29. Treatment adjustment
30. Farmer roster and shared-device groups
31. Officer/office directory with referral log
32. Offline-first with visible sync/queue status

**Institutional dashboard**
33. Overview
34. Disease trends with drill-down
35. Outbreak detection and targeted alert trigger
36. Model performance monitoring
37. Outcome tracking
38. Coverage view
39. CSV export
40. Admin (users, roles, thresholds, scope, consent policy)

**SMS/USSD channel**
41. Linear six-message diagnosis flow with day-3 follow-up

**Platform / cross-cutting**
42. Content packs (crop / disease / treatment / language / audio, versioned)
43. Model registry, evaluation gate, staged rollout
44. Feedback capture for retraining (overrides, outcomes, escalated images)
45. Consent and audit
46. Observability and instrumentation

### 7. Explicitly out of MVP (structure only, labelled "coming soon")

Market prices, weather, dose calculator as a standalone tool, verified sellers. These appear as clearly-labelled placeholders with a one-tap "tell me when this is ready," never with fake data. Everything in the non-goals list (§3) has no presence at all.

### 8. The three requirements that survive any cut

If scope must shrink, these are the last to go, because removing any one breaks the loop:

1. **The outcome / follow-up loop** — without it there is no learning signal and no proof anything worked.
2. **The escalation ladder** — without it, "I don't know" is a dead end instead of a handoff.
3. **Voice output on every screen** — without it, the product excludes its own users.

---

## Part III — The end-to-end experience

### 9. The core loop, in one view

```
NOTICE → CAPTURE / DESCRIBE / VOICE
   → AI ANALYSIS (on-device, behind the inference contract)
   → CONFIDENCE & UNCERTAINTY
        ├ confident   → RESULT
        ├ unsure      → ESCALATE (no ranked list shown)
        └ not rice    → RETRY or ESCALATE
   → RESULT (diagnosis · what I saw · what I ruled out · spread)
   → ACTION PLAN (free-first · quantity · window · warnings)
        ├ ACT
        ├ ESCALATE (field worker → office → call centre)  ← always available
        └ SHARE (neighbour)
   → FOLLOW-UP (after the treatment interval)
        └ resolved / improving / no change / worse
   → OUTCOME RECORDED → HISTORY
        └ learning signal → MODEL FEEDBACK
   → RETURN REASON (alerts · tips · a neighbour's shared card)
```

Every stage completes offline. Escalation, sharing and alerts degrade gracefully when there's no signal — they queue, they never block.

### 10. Stage-by-stage functional requirements

#### 10.1 Notice & entry
- Entry points: open app · tap a nearby alert · a field worker visit · send "FASOL" by SMS.
- On launch with more than one profile on the device, show the **profile chooser** (photo/initial, name spoken, no password). Selecting a profile loads that farmer's fields, history, follow-ups, alerts, consent.
- A notification always names its farmer and switches profile before opening.

#### 10.2 Capture / describe / voice
- **Guided capture** is the default. Live on-device coaching for distance, focus, glare and darkness, one correction at a time, spoken. Shutter enabled only when the frame is usable. A reference example shot is available.
- A persistent escape hatch ("ছবি তুলতে পারছি না") routes to the **describe path**; a denied camera permission does the same.
- **Describe path**: plant part (pictures) → symptom (pictures) → 3–5 guided yes/no questions (tap or constrained voice) → result at a lower confidence ceiling.
- **Voice note**: free speech up to 60s, never transcribed, never diagnosed from — attached to a case and routed to a human, with playback/re-record/send and a stated response commitment.
- Post-capture quality failure: show the image back, state what was wrong, offer "retake" and "use anyway." The second option must exist.

#### 10.3 AI analysis
- Runs **on-device**, behind the frozen **inference contract**: image (+ optional crop/stage) → ranked candidates with confidence, an `abstain` flag, `model_version`, and optional observed signs.
- The app never calls a specific model; it calls the contract. See §16 for how the model is trained and swapped in.
- Server-side inference exists only as an upgrade path for field workers and escalated cases, behind the same contract.

#### 10.4 Provisional result
- A first answer appears on **image one**, immediately, before any further ask — a ranked candidate plus a confidence picture. Never gate the first answer.
- Below the confidence floor, do **not** show a provisional ranked list — go straight to uncertainty handling (§10.6).

#### 10.5 Evidence loop & incidence
- The engine requests the single next shot that most reduces doubt, each with an example image.
- **Maximum three additional requests.** Stoppable at any point, always yielding the best current answer labelled provisional.
- Progress is shown as **rising certainty**, never a "2 of 4" counter.
- **Incidence sampling**: capture 3–4 plants, one tap each, producing a spread figure ("3 of 4 affected — spreading") that sets urgency. Skippable; skipping degrades urgency to "monitor" rather than blocking.
- Field workers get the **uncapped** loop; farmers do not.

#### 10.6 Confidence & uncertainty (the honesty layer)
- Confidence is expressed to the farmer as a **picture** (dots/bar) and spoken words ("বেশ নিশ্চিত" / "নিশ্চিত নই"), never a percentage.
- Four bands: **very sure · fairly sure · unsure · don't know (abstain)**. The fourth is a genuine abstention, not a low score.
- **Abstain / below floor** → replace the result screen with the uncertainty screen: "I am not sure what this is," what could be seen, and the escalation ladder. No ranked list.
- **Out of scope** ("not a rice leaf") → its own screen: retry, try another crop, or ask a person. Never guess.
- The abstention threshold is **configuration, tuned per class**, changeable without an app release.

#### 10.7 Result
Anatomy, top to bottom, all spoken:
1. Diagnosis in plain Bangla + confidence picture
2. Other possibilities (collapsed, present)
3. How widespread (incidence)
4. What I saw (observed signs in plain words)
5. What I ruled out, and why (from the look-alikes list — this is what makes it arguable, not oracular)
6. Treatment plan (§10.8)
7. Act within — the window, and what happens if you wait
8. Cost — what's free, what needs buying
9. Did this work for others? — resolution rate nearby, from consented cases
10. Ask a person — present at **every** confidence level
11. Share with a neighbour
12. Quiet save confirmation ("আপনার জমির খাতায় লেখা হলো")

#### 10.8 Action / treatment plan
- **Ordered steps**, numbered, each with an illustration and audio.
- **Free/cultural actions first** (draining, roguing, stopping nitrogen) before anything purchased.
- **Quantity, not rate** — "প্রায় ২০০ গ্রাম for your field," never "2g/litre." Field size is asked here, once, in local units (bigha/katha/decimal), only the first time a dose needs it, and is skippable.
- The **warning** ("যা করবেন না") gets equal weight to the steps; the common wrong instinct is named explicitly.
- Safety is spoken, not a footnote.
- Chemical steps are **gated behind field-worker confirmation** where the content pack marks them so.

#### 10.9 Expert escalation
Three tiers, reachable from the result screen, follow-ups, and Help:
1. **My field worker** — call · request a visit · send my case (images + voice note)
2. **Local agriculture office** — call · hours · directions · flag wrong number
3. **Call centre** — one-tap toll-free dial (this is the emergency/quick-contact path)

Rules: closed offices never look open (show next opening + offer the call centre); "এই নম্বরটি ভুল" on every entry; phone numbers cached and dialling works offline; only "request a visit" queues; the worker's response lands **inside the farmer's original case**, spoken, with a notification naming that farmer — never a separate inbox. "Sent" and "waiting for reply" are visibly different states; anything stuck over a few hours offers the call centre.

#### 10.10 Follow-up & outcome
- Automatic, after the treatment interval (from the content pack), spoken, naming the farmer and field.
- Four large picture answers: **resolved · improving · no change · worse.**
- "No change" → offer re-diagnosis. "Worse" → escalate immediately with full case history, no extra taps.
- Optional consented before/after photo at the resolved step — this fills the "did this work for others?" evidence library.
- Missed follow-up: one reminder, then quiet. Never nag. Captured offline, synced later.

#### 10.11 Share with a neighbour
- One button on the result screen. Generates a card (one symptom photo, plain-language name, **first free action only**) plus an audio clip, sent via the native share sheet.
- **Never** contains: farmer name, field name, location finer than district, or any purchased/chemical step.
- Preview-before-send, always. Works offline (card is generated on-device). No accounts, invites, or rewards in MVP.
- The card links back into Diagnose, pre-seeded with the problem as a hypothesis.

#### 10.12 History ("khata") & implicit fields
- Grouped by field; most farmers have one to three.
- Each case shows what was found, what was advised, what happened, with "diagnose again" (pre-filled) and "ask about this."
- **No add-field, field-list, or field-management screen.** Records are created silently by the first diagnosis. Naming, sowing window and size are each asked once, later, only when they first change an answer, and are always skippable.

#### 10.13 Library ("Learn")
- Browsed by category with photographs, not searched: disease library, prevention, safe spraying.
- Every entry is a content-pack object with spoken audio.
- Read-anytime, fully offline. This is part of the "return reason" that brings farmers back when nothing is wrong.

#### 10.14 Nearby outbreak alerts
- What's happening, what to look for (early-symptom photos + audio), "check my field" (drops into capture pre-seeded), and preventive action.
- Targeted to a **susceptible crop at a susceptible stage within the radius** — untargeted alerts get muted and become noise.
- Radius adjustable in settings with a spoken explanation.

---

## Part IV — The other two roles

### 11. Field worker console

**Purpose in the system:** the human backstop that makes "I don't know" safe, and the source of the correction data that improves the model.

**Today** — one screen answering "what needs me?": visit list, escalated cases, voice notes, follow-ups due, area alerts, and **sync/queue status as a first-class element**. Sorted by how close each item is to breaking the promise the farmer app made ("she will answer today").

**Assisted diagnosis** — select farmer → select field → guided capture with the **uncapped** evidence loop → symptom entry → incidence → result → accept or **override**. Always attributed to the **farmer**, never the worker; the worker is recorded as who performed it and the mode marked assisted.

**Review queue** — five tabs, each mapping to exactly one farmer-side trigger: low confidence · out of scope · voice notes · disputes · worse outcomes. Listen/view → respond → farmer notified → case closed.

**Override** — a first-class screen, not a modal. Captures: what the model said, what it actually is, **why** (controlled vocabulary + free text, mandatory), and the supporting evidence. This is the highest-value data object in the system — every override is a labelled correction on a real field photograph.

**Roster & directory** — add farmers (including device-less ones, whose record lives entirely in the console), shared-device groups, hand-over-profile, and the officer/office directory with a referral log and correction flags.

**Offline** — the whole day works without connectivity; everything queues; sync drains cases, overrides, outcomes, referrals, then images (wifi-preferred) when signal returns.

**Three enforced rules:** every override captures a reason; every assisted case attaches to the farmer; the whole day works offline.

### 12. Institutional dashboard

**Purpose:** the paid aggregate layer. Reads rollups, never live case tables; never sees an individual farmer.

**Sections:** Overview · Disease trends (drill: crop → district → union → week) · Outbreaks (detection + targeted alert trigger) · Model performance (accuracy on reviewed cases, calibration, abstention rate, **override rate by version**, weak classes) · Outcomes (resolution by diagnosis and treatment, chemical vs non-chemical) · Coverage · Exports (CSV) · Admin (users, roles, thresholds, scope, consent policy).

**One persistent filter set** across every section: crop · district→upazila→union · date range · channel · confidence band. This makes drilling one investigation instead of eight screens.

**The hard boundary:** no farmer detail page, no path to one, no ID that could build one. The deepest unit is a **union-week-crop-disease cell**. Consent is filtered in the aggregation job that builds rollups, not at read time — so no query anyone could write reaches an unconsented case.

**Outbreak flow:** threshold crossed in a union → signal raised → (a) targeted farmer alert → lands in Home; (b) prioritised visit list → to workers in affected unions. Then measure: alerts sent vs opened, cases after the alert, resolution rate.

### 13. SMS/USSD channel

A separate linear product, not a reduced app. Six inbound messages maximum: crop → plant part → symptom → one confirming question → how many plants → **result (problem + first free action + second action if it continues)**, then a reply menu (full steps / worker number / call centre / remind in 3 days) and an automatic day-3 follow-up. **Message 6 must be complete and useful on its own**, because most farmers won't reply again.

---

## Part V — Model, data, and platform

### 14. AI model — behaviour requirements

- Produces a **ranked list with per-candidate confidence**, not a single label.
- **Abstains** when the top candidate is below a per-class floor — abstention is a first-class output and the trigger for escalation.
- Detects **out-of-scope** input (not the target crop) via a dedicated "not a rice leaf" class.
- Records `model_version` on every diagnosis.
- Runs on-device (quantised TFLite), within the size budget, fast on cheap chips.

### 15. Rules decide, AI explains

The model produces *candidates and confidence only*. Everything a farmer is told to **do** — treatment, dosage, urgency, safety, escalation, whether a step is gated — comes from the **versioned content pack**, not the model. This keeps advice auditable ("what were we telling farmers in March?"), correctable by an agronomist without retraining, and safe.

### 16. Model training & lifecycle scenarios

**16.1 Building before the model exists.** The whole product is built against the **inference contract**, not a model. A **placeholder model** ships from Phase 1 returning the exact contract shape (crude inside is fine), so every layer above — capture, evidence loop, result, escalation, sync — is built and tested for real while the dataset is still being collected. When the trained model passes the gate, it replaces the placeholder behind the same contract with no change above it.

**16.2 Dataset.** Public datasets plus **field photographs from Bangladesh** (the long-lead item; collection starts week one) plus a deliberate **"not a rice leaf" set** (hands, soil, sky, other crops) that powers out-of-scope detection. Stored in a versioned registry with label, district, date, and collector — never a folder of loose JPEGs.

**16.3 Evaluation gate (code, not a meeting).** No model reaches a device without passing: accuracy on **held-out field photos only**; top-3 accuracy; abstention rate on the out-of-class set; per-class recall with a floor no class may fall below; confidence calibration.

**16.4 Rollout & rollback.** Model packs ship to **5% → 25% → 100%** of devices, watching override rate at each step. Every old pack is kept in the registry; rollback is one config change. A bad model is worse than an old model.

**16.5 The feedback loop (built now, pays off later).** Overrides-with-reasons, confirmed outcomes, and consented escalated/out-of-scope images flow back into the dataset registry. This plumbing is a **Phase 2 obligation** — without it the first retraining round has no data. Overrides are the highest-value label because each is a correction on a real field photograph.

**16.6 Retraining trigger.** The dashboard's model-performance view surfaces weak classes (e.g. two diseases being confused in a district). A weak class prioritises the next round of field-photo collection, which feeds the next training run, which re-enters the gate. This is the improvement engine.

### 17. Data model (core objects)

Organization → FarmerProfile → FieldRecord → Case → {CaseEvidence, CaseEvent (append-only), Diagnosis (ranked, versioned), TreatmentPlan, Outcome}. Plus FieldWorker → Assignment → Visit → Case; ContentPack; ModelVersion → InferenceRun → Case; ConsentRecord; Override; Escalation; Alert.

**Non-negotiable columns** on nearly every table: client-generated **UUID** (offline records never collide), `organization_id` (multi-tenancy from day one even with one tenant), `created/updated/synced/deleted_at` (soft delete only), and `content_version` / `model_version` on anything derived from them.

**Case is an event log.** `CaseEvent` is append-only; current state is a projection of events. This is what makes audit, the learning loop, and "why did we say this?" all work without extra machinery.

### 18. Content packs (the scale lever)

A versioned bundle of crop definitions, disease definitions (symptoms, look-alikes, reference photos), treatment plans (steps, dosage rules, cost bands, safety, gating), urgency rules, all strings in every language, **pre-generated audio for every string**, and symptom-picture sets. New crop = author a pack. New language = a pack variant. New region = a pack set + directory set. No app release, no backend deploy. Packs are immutable and versioned; a correction is a new version. Devices pull deltas against a signed manifest and verify checksums before swap-in. Strings and audio share keys; a missing audio file is a build failure, not a runtime surprise.

### 19. Offline-first sync

- Every write goes to **local SQLite first**; the UI updates immediately, never waiting on network.
- An **outbox** queues writes; a background worker drains it (metadata first, images second, wifi-preferred, compressed to ~1024px, resumable).
- Sync is **cursor-based and resumable** — a drop at 80% resumes at 80%.
- **Direction & conflict:** device-authored data (cases, evidence, outcomes) is append-only and the server accepts it; server-published data (content packs, model packs, directory, alerts) always wins on the device; profile/consent use field-level last-write-wins with device time corrected by a server offset.
- Clock skew is real on cheap phones; never order events by device clock alone.
- **Bundle budget:** first install under 60 MB (content + model + audio); incremental content update under 3 MB.

### 20. Non-functional requirements

| Area | Requirement |
| --- | --- |
| Offline | Every core flow completes with zero network |
| Performance | On-device inference under ~2s on a low-end target device |
| Device | Runs on cheap Android handsets farmers actually carry; tested on real devices, not emulators |
| Size | Install < 60 MB; incremental content < 3 MB |
| Language | Full Bangla, spoken audio on every screen; audio ships with content |
| Accessibility | Low-literacy first: pictures over words, one question per screen, no free-text input required anywhere in the core loop |
| Reliability | No data loss across app kill, storage-full, clock change, or dropped sync |
| Security | Phone-OTP auth for workers/institutions; device-key + profile-chooser for farmers (no farmer password); RLS on `organization_id`; EXIF stripped on upload |
| Privacy | Union-level location only; no GPS/boundary/tenure fields exist in the schema; per-profile consent; anonymisation at the aggregation boundary; audit log on sensitive reads and overrides |
| Observability | Crash rate, sync failure/outbox age, capture→result time, abstention rate, override rate, follow-up completion, pack download success, median case MB — instrumented from day one |

### 21. Information architecture (summary)

Farmer app nav: **Home · Khata (history) · Diagnose (primary, oversized, center) · Help · Me.** Depth capped at 3 levels; core tasks in ≤2 taps. No search box (not a realistic input path); finding is by recency, structure, picture-picking, and constrained voice. Every label has an icon, a written form, and a **spoken form**, and they may differ. Alerts and follow-ups are ranked cards on Home, not nav items. Full IA is a companion doc in the vault; this section is the contract it must satisfy.

---

## Part VI — Delivery

### 22. Release plan (MVP → pilot)

| Phase | Weeks | Delivers |
| --- | --- | --- |
| 0 Foundations | 1 | Silos, North Star, four decisions, skills, CI, crash reporting, cheap phones ordered, **photo collection started**, content-pack schema, **inference + case contracts frozen**, placeholder model |
| 1 Vertical slice + offline core | 2–4 | Capture → on-device inference (behind contract) → result → local save → sync; guided capture; result screen; content-pack + audio loading |
| 2 Evidence engine + human backstop | 5–7 | Evidence loop, incidence, uncertainty/abstention → escalation ladder, voice notes, console (assisted diagnosis, override, review queue), **feedback capture live** |
| 3 Loops | 8–10 | Implicit fields, multi-profile + consent, follow-up/outcome, aggregation + rollups, outbreak alerts, share-with-neighbour |
| 4 Reach + institutional | 11–12 | SMS/USSD, dashboard (overview, trends, model performance, outcomes), CSV export, coming-soon states |
| 5 Model v1 + harden + pilot | 12–14 | Trained model through the gate, staged rollout, low-end device testing, Play Store compliance, pilot launch |

Content authoring, agronomist review, audio recording, field-photo collection and pilot prep run **in parallel from week one** — they are the real critical path, not the code.

### 23. Dependencies & assumptions

- Field workers available to collect photos and staff escalation (BRAC).
- A named agronomist to review every treatment string (non-negotiable).
- A Bangla speaker to record audio.
- Toll-free call-centre number and DAE directory data provided and maintained.
- Pilot union, crop, season and farmer cohort confirmed by BRAC.
- SMS aggregator/shortcode arranged for the SMS channel.

### 24. Risks

| Risk | Impact | Mitigation |
| --- | --- | --- |
| Offline retrofitted instead of built-in | Rewrite | Sync before features; offline in the definition of done |
| Model trained/benchmarked on lab-clean data | Fails in the field | Gate measures held-out field photos only |
| English-first UI, Bangla/audio added late | Excludes users | Real Bangla by week 5; screen-completeness gate |
| Overrides captured without reasons | No training signal | Reason mandatory, enforced |
| Escalation promise unstaffed | Trust collapse | BRAC confirms staffing before launch |
| Field-photo collection slips | No trained model | Starts week one; tracked weekly |
| Invented agronomy (AI or human) | Harmful advice | Every treatment agronomist-reviewed |

### 25. Open decisions (resolve in week one)

1. Expected diagnoses per farmer per season (sets sync/storage/aggregation design).
2. Field worker console: same codebase role-gated, or separate build. (Recommendation: same, role-gated.)
3. Named owners for content and directory data (both rot without a maintainer).
4. Abstention threshold policy and who tunes it (sets escalation volume, which sets field-worker workload BRAC must staff).
5. "Which field is this?" before or after the provisional result (recommendation: after — nothing between photo and first answer).
6. Chemical-step gating: always, or above a cost/risk threshold.
7. Voice-note response-time commitment (must be staffable).

### 26. Glossary

**Abstention** — the model saying "I don't know," a first-class output that triggers escalation. **Confidence band** — very sure / fairly sure / unsure / don't know, shown to farmers as a picture. **Content pack** — versioned bundle of crop/disease/treatment/language/audio. **Evidence loop** — up to three targeted follow-up photos that raise certainty. **Incidence** — how widespread the problem is across sampled plants. **Inference contract** — the fixed input/output shape the app talks to instead of a specific model. **Khata** — the farmer's history, by field. **Override** — a field worker's correction of a diagnosis, with a mandatory reason; the top training signal. **Provisional result** — the first answer, on image one, before any further ask. **Union** — the local administrative area; the finest location the product stores.

---

*This PRD consolidates the architecture, MVP flows, core three-role flows, IA, and model-integration decisions into one source file. Companion docs in the vault (architecture, IA, flows, dev method) expand individual sections but never contradict this one. If they diverge, this PRD wins and the companion is corrected.*
