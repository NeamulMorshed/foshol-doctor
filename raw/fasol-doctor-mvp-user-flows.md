# Fasol Doctor — MVP User Flows

Version 1.0 · September 2026
Scope: farmer Android app (primary), field worker console, SMS/USSD. Institutional dashboard summarised only.

---

## How to read this

Every flow below is written the way it will be built and tested: **what the farmer sees, what is spoken aloud, what they can do, what the system does, and where it branches.** Audio is listed separately from text on purpose — in this product they are two different design surfaces, and audio is the primary one.

Three rules run through all of it, taken straight from the product definition:

- **One question per screen.** Never a form.
- **Nothing is read without being spoken.** Audio auto-plays on screen entry, with a repeat control always visible.
- **Every flow must complete with no network.** Where a step needs connectivity, it degrades — it never blocks.

---

## 1. The MVP flow map

```
FIRST RUN ─────────────────────────────────────────────┐
   │                                                   │
   ▼                                                   │
PROFILE CHOOSER  (only if >1 profile on device)        │
   │                                                   │
   ▼                                                   │
HOME ◄──────────────────────────────────────────────┐  │
   │                                                │  │
   ├─► DIAGNOSE ─┬─► Take photo ──┐                 │  │
   │             ├─► Match picture┤                 │  │
   │             └─► Voice note ──┼─► [routed to person]
   │                              │                 │  │
   │                              ▼                 │  │
   │                    WHICH FIELD? (skippable)    │  │
   │                              │                 │  │
   │                              ▼                 │  │
   │                    PROVISIONAL RESULT          │  │
   │                              │                 │  │
   │                              ▼                 │  │
   │                    EVIDENCE LOOP ⟲ (max 3 asks)│  │
   │                              │                 │  │
   │                              ▼                 │  │
   │                    INCIDENCE SAMPLING          │  │
   │                              │                 │  │
   │                              ▼                 │  │
   │                    RESULT ──► TREATMENT PLAN   │  │
   │                              │                 │  │
   │                              ├─► ASK A PERSON ─┤  │
   │                              └─► SAVED ────────┤  │
   │                                                │  │
   ├─► NEARBY ALERTS ──► CHECK MY FIELD ────────────┤  │
   ├─► FOLLOW-UPS ──► RECORD OUTCOME ───────────────┤  │
   ├─► HISTORY ─────────────────────────────────────┤  │
   ├─► GET HELP ────────────────────────────────────┤  │
   └─► LEARN ───────────────────────────────────────┘  │
                                                       │
   SETTINGS ◄──────────────────────────────────────────┘
```

**Nine destinations in the farmer app.** That is the whole MVP. Anything that would be a tenth needs to justify itself against a low-literacy user's memory.

---

## 2. Flow 0 — First run

The goal here is a completed diagnosis, not a completed profile. Every screen that is not a diagnosis is a screen where someone leaves.

| Step | Screen | Spoken | Input | System |
| --- | --- | --- | --- | --- |
| 0.1 | Language & dialect — three large tiles, each with a spoken sample | "Choose how you would like me to speak to you." Each tile speaks its own sample on tap. | Tap | Sets locale, loads the matching audio pack |
| 0.2 | Who is using this phone? Two large picture buttons: **I am a farmer** / **I am helping a farmer** | "Are you a farmer, or are you helping someone else?" | Tap | Branches profile creation |
| 0.3 | Your name — voice or keypad, skippable | "Tell me your name, or skip this." | Voice / type / skip | Creates farmer profile. Name is optional and can stay blank. |
| 0.4 | Where is your field? District → Upazila → Union, each a searchable picture-and-text list | "Which district?" | Tap | Union-level location only. No GPS prompt, no map. |
| 0.5 | Which crop? Photographs, not names | "Which crop do you want help with?" | Tap | Sets the active crop pack |
| 0.6 | Permissions — camera, then notifications, each explained in one spoken sentence at the moment it is first needed | "I need to use the camera to look at your plant." | Allow / not now | "Not now" is survivable. Camera denied → route to Describe path. |
| 0.7 | **Straight into Diagnose** | "Show me your plant." | — | — |

**Branch — "I am helping a farmer":** step 0.3 becomes "whose crop is this?", and consent is captured against that farmer's profile, not the handset owner's. The handset owner never becomes a farmer record.

**What we never ask at first run:** sowing date, field size, field name, phone number, ownership, anything about land. All of it arrives later, one question at a time, at the moment it first changes an answer.

**Exit criteria:** the farmer reaches the camera in under 90 seconds and under 7 taps.

---

## 3. Flow 1 — Profile chooser

Shown on launch **only when more than one profile exists on the device.**

- Full-screen grid of large tiles: photo (or a coloured initial), name spoken aloud on focus.
- No password, no PIN. A shared handset in a village is not a security perimeter, and a lock here excludes exactly the farmers the product is for.
- Two persistent options at the bottom: **Add another farmer**, **I am helping someone else** (creates a one-off case attached to a new or existing farmer).
- Selecting a profile loads that farmer's fields, history, follow-ups, alert radius and consent state. Nothing from the previous profile persists on screen.

**Edge case:** a follow-up notification arrives while a different profile is active. The notification names its farmer — "রহিমার জন্য" — and tapping it switches profile first, then opens the follow-up. Never show one farmer's case under another's name.

---

## 4. Flow 2 — Home

Home answers one question: **is there anything I need to do right now, and if not, how do I start?**

Vertical order, and this order is the design:

1. **DIAGNOSE NOW** — the largest element on the screen, always one tap from launch, always in the same place.
2. **Nearby alerts** — only when active. "৪ জন কৃষকের জমিতে এই রোগ পাওয়া গেছে" with a **Check my field** action.
3. **Follow-ups due** — only when due. Named, with the field and the problem.
4. **Active problems** — cases where treatment is in progress.
5. **Seasonal advisories / tips** — the habit loop. Something new most weeks, so opening the app when nothing is wrong still pays off.

Empty state, first week, nothing wrong: Diagnose Now, plus one tip, plus "আপনার এলাকায় এখন কোনো সমস্যা নেই" spoken. Never an empty screen with an illustration and no words.

**What Home must never become:** a feed of every case, a dashboard, or a place with a hamburger menu. Navigation to History, Get Help, Learn and Settings sits in a bottom bar of no more than five picture-and-word items.

---

## 5. Flow 3 — Diagnose, photo path (the main flow)

This is the screen people will live in. Everything else in the MVP supports it.

### 5.1 Entry

Tapping **Diagnose Now** opens the camera directly. No intermediate menu, no "choose a method" screen. Two secondary options sit as small persistent buttons at the bottom of the camera view: **ছবি মিলিয়ে নিন** (match a picture) and **বলে জানান** (tell us instead).

### 5.2 Guided capture

The highest-leverage screen in the product, and the one entirely under design control.

| Element | Behaviour |
| --- | --- |
| Live overlay | A simple frame shape with a spoken instruction: "একটি আক্রান্ত পাতা কাছ থেকে দেখান" |
| Coaching, live | Distance, focus, glare and darkness checked continuously on-device. One correction at a time, spoken: "আরেকটু কাছে আসুন" |
| Shutter | Enabled only when the frame is usable. A disabled shutter with a spoken reason beats a rejected photo afterwards. |
| Example image | A small reference thumbnail of what a good shot looks like, tappable to enlarge |
| Escape hatch | "ছবি তুলতে পারছি না" — always visible, routes to the Describe path. Never trap someone at the camera. |

**Post-capture check.** If the image still fails quality thresholds: show it back, say what was wrong in one sentence, offer **আবার তুলুন** and **এটাই ব্যবহার করুন**. The second option must exist. A farmer who cannot produce a clean photo still deserves an answer, clearly labelled as less certain.

### 5.3 Which field?

Shown only when the profile has more than one field record. One question, skippable, picture-and-name tiles using the farmer's own field names. Skipping attaches the case to "not specified" and never blocks.

### 5.4 Provisional result — immediately

**Never gate the first answer.** The moment image one is processed on-device:

```
সম্ভবত:  ব্যাকটেরিয়াল লিফ ব্লাইট        ●●●○  মোটামুটি নিশ্চিত
এটাও হতে পারে:  ব্রাউন স্পট

নিশ্চিত হতে আমাকে দেখান:
   একটি দাগের কিনারা, কাছ থেকে      [ দেখান ]  [ থাক, এখনই বলুন ]
```

Spoken in full. Confidence is a picture (filled dots or a bar), never a percentage number — no free numeric literacy is assumed anywhere in this app.

### 5.5 The evidence loop

```
        ┌─────────────────────────────┐
        │ engine picks the next shot  │
        │ that most reduces doubt     │
        └──────────┬──────────────────┘
                   ▼
          request + example image
                   │
        ┌──────────┴──────────┐
        ▼                     ▼
   farmer shows it      farmer taps "থাক"
        │                     │
        ▼                     ▼
  confidence updates    best current answer,
        │               labelled provisional
        ▼
  enough? ──no──► loop (max 3 additional asks)
        │
       yes
        ▼
   incidence sampling
```

Rules that are not negotiable:

- **Maximum three additional requests.** Every extra ask is an abandonment risk.
- **Progress is shown as rising certainty**, never as "2 of 4". A counter makes it a chore; a filling bar makes it a collaboration.
- **Stop at any point** and still get the best current answer, plainly labelled as provisional.
- Each request comes with an **example photograph** of the shot being asked for, because "lesion margin" is a phrase nobody outside this document uses.
- Field workers get the uncapped version. Farmers do not.

### 5.6 Incidence sampling

"আরও তিন-চারটি গাছ দেখান, তাহলে বলতে পারব কতদূর ছড়িয়েছে।"

A simple counter of plants captured, each one tap. Result: "আপনার দেখানো ৪টি গাছের ৩টিতে রোগ আছে — ছড়াচ্ছে." This is what sets urgency, so it is worth the extra thirty seconds — but it is skippable too, and skipping degrades urgency to "monitor" rather than blocking the result.

### 5.7 Result screen

The anatomy, top to bottom, all spoken:

1. **The diagnosis**, in plain Bangla, with the confidence picture beside it
2. **Other possibilities**, collapsed but present
3. **How widespread** — the incidence sentence
4. **What I saw** — the observed evidence in plain words: water-soaked margins, wavy lesion edge, no ring pattern
5. **What I ruled out, and why** — this is what makes the answer arguable rather than oracular
6. **Treatment plan** (section 6)
7. **Act within** — the window, with what happens if you wait
8. **Cost** — what is free, what needs buying
9. **Did this work for others?** — resolution rate nearby, from consented cases
10. **একজন মানুষের সাথে কথা বলুন** — always present, at every confidence level
11. **প্রতিবেশীকে দেখান** — share the problem with the farmer next door (5.8)
12. Quiet confirmation that it saved: "আপনার জমির খাতায় লেখা হলো"

### 5.8 Show a neighbour (sharing)

Word of mouth is how this app spreads in a village. It gets one designed path and nothing more.

```
Result screen → [ প্রতিবেশীকে দেখান ]
        ↓
Preview: exactly what will be sent, spoken aloud
   · one photo of the symptom
   · the problem name in plain Bangla
   · the FIRST FREE ACTION only
   · one line: "আপনার জমিতেও এটা আছে কিনা দেখুন"
        ↓
[ পাঠান ]  →  native Android share sheet
              WhatsApp · Imo · Messenger · Bluetooth · SMS
        ↓
Neighbour receives an image card + an audio clip
        ↓
Taps the link → opens the app, or the Play Store if not installed
        ↓
Lands on Diagnose, pre-seeded with this problem as a hypothesis  → 5.2
```

| Rule | Why |
| --- | --- |
| **No purchased or chemical steps in the card** | A dosage passed between neighbours is the over-prescription problem this product exists to fight. The receiver needs their own diagnosis and their own field size. |
| **No personal data** | No farmer name, no field name, no location finer than district. The card is about a disease, not a person. |
| **Audio travels with the image** | The neighbour may read no better than the sender |
| **Preview before sending, always** | The farmer sees and hears exactly what leaves their phone |
| **Works offline** | The card is generated on-device. Delivery is the sharing app's problem, not ours. |
| **No accounts, no invites, no rewards** | Referral mechanics need consent and spam rules. Out of MVP. |

### 5.9 The low-confidence branch

When the model abstains or scores below threshold, the result screen is replaced, not decorated:

> "আমি নিশ্চিত নই এটা কী।"
> Here is what I could see. Here is what I would ask a person.
> [ আপনার কৃষি কর্মীকে পাঠান ] [ কৃষি অফিসে ফোন ] [ কল সেন্টার ]

No ranked list is shown when the top candidate is below the floor. A hedged wrong answer is still a wrong answer, and it costs more trust than an honest blank.

### 5.10 The out-of-scope branch

Photograph is not a rice leaf — a hand, a goat, the sky:

> "এটা তো ধানের পাতা মনে হচ্ছে না। আরেকবার চেষ্টা করি?"
> [ আবার ছবি তুলুন ] [ অন্য ফসল ] [ একজনকে জিজ্ঞেস করুন ]

Never guess. This branch is the entire reason the "not a rice leaf" training folder exists.

---

## 6. Flow 4 — Treatment plan and action window

The plan is part of the result screen, not a separate destination. Sequenced, never a list of options to weigh:

| Element | Rule |
| --- | --- |
| Steps in order | Step 1, Step 2, Step 3 — numbered, each with an illustration and audio |
| Free actions first | Draining, removing affected plants, stopping nitrogen — always before anything purchased |
| Quantity, not rate | "আপনার জমির জন্য প্রায় ২০০ গ্রাম" — never "2g per litre". This needs field size, which is asked here, once, in bigha or katha, if it is not already known. |
| The warning | "যা করবেন না" gets equal visual weight to the steps. The common wrong instinct is named explicitly. |
| Safety | Spoken, not a footnote |
| Chemical steps | Gated behind a confirmation with the field worker where the product doc requires it |

**Field size prompt** appears here and nowhere else in the MVP, and only the first time a dose needs it. One question, local units, skippable — skipping keeps the rate and adds "your field worker can tell you how much."

---

## 7. Flow 5 — Describe path (no usable photo)

Reached from the camera escape hatch, from a denied camera permission, or chosen directly. This path must reach a real result, not a dead end.

```
Which part of the plant?     → pictures, not words: leaf / stem / panicle / whole plant
        ↓
What does it look like?      → symptom photographs, tap the closest match
        ↓
Guided yes/no questions      → 3 to 5, one per screen, tap or say যেস/না
   · did it spread fast?
   · are nearby plants affected?
   · has it rained or have you irrigated recently?
        ↓
RESULT — same anatomy, lower confidence ceiling, more prominent "ask a person"
```

Constrained voice input is offered at every question as an equal alternative — "যেস বা না বলুন" — with the recognised answer read back for confirmation before it is acted on. A failed recognition falls through to tap, never to a guess.

---

## 8. Flow 6 — Voice note (the human fallback)

The last layer, and the most important one for trust.

1. Farmer taps **বলে জানান** and records freely, in dialect, for up to 60 seconds.
2. Nothing is transcribed and nothing is diagnosed from it.
3. Confirmation screen: playback, re-record, send.
4. The note is attached to a case and queued for the field worker.
5. Farmer sees: "আপনার কথা [worker name]-এর কাছে পাঠানো হয়েছে। উনি আজকের মধ্যে জানাবেন।" With a fallback time commitment and the call centre number as an immediate alternative.
6. When the worker responds, the farmer gets a spoken notification and the response appears inside that case.

This converts the weakest part of the technology into the strongest part of the service.

---

## 9. Flow 7 — Get help / escalation ladder

Reachable from the result screen, from a follow-up, and from the bottom bar.

| Tier | Screen | Actions |
| --- | --- | --- |
| 1 — My field worker | Name, photo, area | Call · Request a visit · Send my case (images + voice note) |
| 2 — Local agriculture office | Office name, coverage, hours, location, last-verified date | Call office · How to get there |
| 3 — Call centre | Toll-free number | One tap to dial |

Behaviours that matter more than the layout:

- **Closed offices never look open.** Show the next opening time and offer the call centre instead.
- **"এই নম্বরটি ভুল"** on every entry, one tap, no form.
- **Offline:** phone numbers are cached and dialling works. Only "request a visit" queues.
- **My escalated cases** lists what has been sent and what came back, so the farmer is never left wondering.

---

## 10. Flow 8 — Follow-up and outcome

The loop most tools drop, and the one the product doc says not to cut.

```
Treatment issued
      ↓  (interval from the treatment content pack — typically 3 days)
Notification, spoken, naming the farmer and the field
      ↓
"আপনার [field name]-এর ধান কেমন আছে?"
      ↓
Four large picture buttons:
   ভালো হয়েছে  ·  ভালো হচ্ছে  ·  একই আছে  ·  খারাপ হয়েছে
      ↓
 ┌────────────┬─────────────┬────────────┬──────────────┐
 ▼            ▼             ▼            ▼
Resolved   Improving     No change     Worse
 │            │             │            │
 │            │             ▼            ▼
 │            │      "একটি ছবি দেখান"  escalate immediately
 │            │             │            to field worker,
 │            │             ▼            with full case history
 │            │      re-diagnose         │
 ▼            ▼             ▼            ▼
       Case closed / continued · outcome recorded · learning signal sent
```

- **Optional consented photo** at the resolved step. This is what fills the "did this work for others?" evidence library.
- Missed follow-up: one reminder, then it goes quiet and sits in Follow-ups. Never nag.
- Outcomes are captured offline and sync later like everything else.

---

## 11. Flow 9 — Nearby alerts

Entry from Home or a push notification.

1. **What is happening** — "আপনার ৫ কিমির মধ্যে ৪ জন কৃষকের ধানে ব্লাইট পাওয়া গেছে, গত ১০ দিনে"
2. **What to look for** — photographs of the early symptoms, spoken description
3. **Check my field** — drops straight into guided capture, pre-seeded with this disease as a hypothesis
4. **Preventive action now** — what to do before symptoms appear
5. **Alert radius** — adjustable, in settings, with a spoken explanation

Targeting rule: alerts only reach farmers with a susceptible crop at a susceptible stage. Untargeted alerts get muted within two weeks, and a muted channel is worse than no channel.

---

## 12. Flow 10 — Field records, without a field screen

There is **no add-field screen, no field list, and no field management** in the farmer app. The record exists in the data; it is not a place anyone visits.

| Moment | What happens |
| --- | --- |
| First diagnosis | A field record is created silently from the crop and location already known |
| Result screen, first time | Optional: "এই জমিটার একটা নাম দেবেন?" — by voice, skippable, never "Field 1" |
| Second field appears | The "which field is this?" question begins appearing during diagnosis |
| First time growth stage matters | "কখন লাগিয়েছিলেন?" anchored to season or festival, never a date picker |
| First time a dose needs it | "জমিটা কত বড়?" in bigha, katha or decimal — never hectares |
| History screen | Past problems grouped by field, with a rename option |

Every screen a low-literacy user never has to open is a cost avoided.

---

## 13. Field worker console flows (MVP)

The worker is a trained user doing a job, so this interface can be denser and more conventional.

**Daily loop:**
```
TODAY → visit list · escalated cases · voice notes to review · follow-ups due · sync status
   │
   ├─► ASSISTED DIAGNOSIS
   │      select farmer → select field → guided capture (uncapped evidence loop)
   │      → symptom entry → incidence sampling → result
   │      → [accept] or [override diagnosis] → adjust treatment → record what was advised
   │      → attributed to the FARMER, never to the worker
   │
   ├─► REVIEW QUEUE
   │      low-confidence cases · out-of-scope images · voice notes · disputed diagnoses
   │      → listen / view → respond → farmer notified → case closed
   │
   ├─► FARMERS  roster · add farmer · shared-device groups · farmer detail
   └─► DIRECTORY  DAE offices · referral log · flag outdated contact
```

Two requirements that are easy to miss:

- **The override screen must capture a reason.** An override without a reason is a lost training signal, which is most of why the console exists.
- **Everything works offline and queues.** A worker's day happens without connectivity; sync status is a first-class element on the Today screen, not a settings detail.

---

## 14. SMS/USSD flow (feature phones)

Not a reduced app. A separate linear product, six inbound messages maximum.

```
"FASOL" → shortcode
  1. Which crop?              1 ধান  2 সবজি  3 অন্য
  2. Which part?              1 পাতা  2 কাণ্ড  3 শিষ  4 পুরো গাছ
  3. What do you see?         1 হলুদ  2 দাগ  3 নেতিয়ে পড়া  4 ছিদ্র  5 সাদা গুঁড়া  6 অন্য
  4. One branch-specific confirming question
  5. How many plants?         1 কয়েকটি  2 প্রায় অর্ধেক  3 বেশিরভাগ
  6. RESULT — likely problem · first action (free, today) · second action if it continues
  7. Reply 1 full steps · 2 field worker number · 3 call centre · 4 remind me in 3 days
  8. Day 3 auto follow-up: "ভালো হয়েছে? 1 হ্যাঁ  2 না  3 খারাপ"
```

Design constraint: **message 6 must be useful on its own** if the farmer never replies again.

---

## 15. Cross-cutting states

Every screen in the MVP needs all of these designed before build. This is the checklist the Friday demo runs against.

| State | Rule |
| --- | --- |
| **Offline** | Silent and normal. A small persistent marker, never a blocking banner. Nothing in the core loop is disabled. |
| **Syncing / queued** | "৩টি ছবি পাঠানোর অপেক্ষায়" — visible, calm, non-urgent |
| **Loading** | Under 2 seconds of on-device inference, so use a determinate indicator with a spoken line, not a spinner |
| **Model unsure** | Its own screen, not a low score on the normal one (5.9) |
| **Out of scope** | Its own screen (5.10) |
| **Camera denied** | Route to Describe path with one spoken sentence explaining what is lost |
| **Storage full** | Warn before capture, offer to clear synced images |
| **Audio unavailable** | Should never happen — audio is cached with the content pack. If it does, show text and a clear "sound not available" marker |
| **Stale content** | "এই তথ্য পুরোনো হতে পারে" on anything older than the pack's freshness window |
| **Coming Soon** | Labelled, spoken, never with placeholder numbers, with one "tell me when this is ready" tap |
| **Empty** | Always a spoken sentence plus one action. Never an illustration alone. |

---

## 16. MVP screen inventory

| Area | Screens |
| --- | --- |
| First run | 6 |
| Profile chooser | 2 |
| Home | 1 |
| Diagnose — capture, evidence loop, incidence | 6 |
| Diagnose — describe path | 4 |
| Voice note | 3 |
| Result & treatment | 4 (including low-confidence and out-of-scope variants) |
| Share — preview & confirm | 1 |
| Follow-up & outcome | 4 |
| Nearby alerts | 3 |
| History | 2 |
| Get help | 5 |
| Learn | 2 |
| Settings | 6 |
| **Farmer app total** | **~49 screens** including state variants |
| Field worker console | ~18 |
| SMS/USSD | 8 message templates |

Every one of these needs its Bangla audio authored at the same time as its copy. A screen without audio is not a finished screen.

---

## 17. Design order for the team

1. **Result screen** — grade, evidence, treatment, window. People live here; everything else exists to reach it.
2. **Guided capture** — the highest accuracy lever in the product.
3. **The component set** — confidence indicator, evidence row, treatment step, escalation card, audio control.
4. **Home** as a ranked, urgency-grouped list.
5. **Evidence loop** and incidence.
6. **Follow-up and outcome.**
7. **Every empty, loading, error, offline and stale state.**
8. **First run**, last — because it should be shaped by what the rest turned out to need.

Use real disease text from day two. Bangla, mixed with English terms mid-sentence, with local units. Layouts built on placeholder copy break the moment real content lands.

---

## 18. Out of MVP

Field management in the farmer app · market prices, weather, dose calculator and verified sellers as working features (structure only, labelled) · open voice transcription · marketplace · insurance and credit · yield prediction · multi-crop beyond the pilot crop set · institutional dashboard beyond overview, trends, model performance and outcomes.

---

## 19. Open flow questions to settle before build

1. **Is the "which field is this?" question shown before or after the provisional result?** Before is cleaner data; after is fewer steps to a first answer. My inclination is after, so nothing sits between the photo and the answer.
2. **Does the treatment plan gate chemical steps behind field worker confirmation always, or only above a cost or risk threshold?** This changes field worker workload significantly.
3. **How long is the voice-note response commitment?** The screen has to promise something, and the promise has to be staffable.
4. **Does the farmer see other farmers' resolution rates before or after the treatment plan?** Before, it frames the advice as proven. After, it reads as reassurance. Worth testing both in the pilot.
