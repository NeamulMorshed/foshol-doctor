# Fasol Doctor — Information Architecture

Version 1.0 · September 2026
End to end: farmer app, field worker console, institutional dashboard, SMS. Plus the taxonomies and content model underneath all three.

---

## 1. The principles this IA is built on

Most IA gets designed for people who can scan. This one can't assume that. Six rules follow from it, and every structural decision below traces back to one of them.

| Principle | Consequence |
| --- | --- |
| **Spoken labels, not just written ones** | Every navigation label has three forms: the icon, the written word, and the spoken word. If it can't be said in two or three plain Bangla words, it's the wrong label. |
| **Depth is the enemy** | Farmer app: nothing more than 3 levels from Home, and every core task reachable in 2 taps or fewer. Console: 4 levels. Dashboard: unlimited, it's a desk tool. |
| **Recognition over recall** | Photographs where words would do. Crops, symptoms, plant parts and fields are all picked from pictures. |
| **The primary action is not a nav item** | Diagnose is a permanent, oversized, always-present action. It sits in the nav bar but isn't a peer of the others. |
| **Status is content, not chrome** | Offline, syncing, stale and unsure are part of what a screen says, not a badge in a corner. |
| **Structure carries the promises** | Land data, farmer-level access and paid diagnosis aren't just absent from the UI — there's nowhere in the IA for them to live. |

---

## 2. The content model everything sits on

The IA is a view onto eleven objects. Knowing what each one owns prevents the same information appearing in three places with three names.

| Object | Key attributes | Appears in |
| --- | --- | --- |
| **FarmerProfile** | name (optional), photo/initial, district–upazila–union, language, consent state, alert radius | All three surfaces (anonymised in the dashboard) |
| **FieldRecord** | farmer name for it, crop, sowing window, rough size, union | Farmer app (only where it does work), console |
| **Case** | status, crop, field, opened date, channel, mode (self / assisted / SMS) | All three |
| **CaseEvidence** | images, symptom selections, incidence count, voice note | Farmer app, console |
| **Diagnosis** | ranked candidates, confidence band, model version, observed signs, ruled-out list | Farmer app, console, dashboard (aggregate) |
| **TreatmentPlan** | ordered steps, action window, cost band, warnings, content version | Farmer app, console |
| **Outcome** | resolved / improving / no change / worse, optional photo, date | All three |
| **Escalation** | tier, target, sent at, responded at, resolution | Farmer app, console, dashboard (times only) |
| **Override** | previous diagnosis, corrected diagnosis, **reason**, worker, date | Console, dashboard |
| **ContentPack** | crop, disease, treatment, language, audio, version | Everywhere, invisibly |
| **Alert** | disease, area, radius, crop, growth stage, expiry | Farmer app, console, dashboard |

**Ownership rule:** each attribute is authored in exactly one place. A field's name is set by the farmer, not the worker. A treatment step is authored in the content pack, never typed into a console. An override lives on the case, never on the worker.

---

## 3. Farmer app — the structure

### 3.1 Global navigation

Five slots. The middle one isn't a peer.

| Slot | Label (Bangla) | Spoken | Icon | What it holds |
| --- | --- | --- | --- | --- |
| 1 | হোম | "হোম" | house | What needs attention today |
| 2 | খাতা | "আপনার খাতা" | notebook | Everything that has happened, by field |
| 3 | **রোগ দেখুন** | "রোগ দেখুন" | camera, raised & largest | The primary action, always |
| 4 | সাহায্য | "সাহায্য" | person | People who can answer |
| 5 | আমি | "আমি" | person circle | Profile, settings, learning |

**What is deliberately *not* in the nav:** alerts and follow-ups. Both are urgent and time-bound, so they surface as cards on Home where they can be dismissed once handled. A nav item that's empty most of the time teaches people to ignore it.

### 3.2 Sitemap

```
▸ PROFILE CHOOSER                                    [L0, only if >1 profile]
   └ profile tile · add another farmer · helping someone else

▸ HOME                                                              [L1]
   ├ ① nearby alert card ─────────────► ALERT DETAIL           [L2]
   │                                       └ check my field ──► DIAGNOSE
   ├ ② follow-up due card ────────────► FOLLOW-UP              [L2]
   │                                       └ record outcome ──► OUTCOME  [L3]
   ├ ③ active problem card ───────────► CASE DETAIL            [L2]
   ├ ④ seasonal tip card ─────────────► TIP DETAIL             [L2]
   └ ⑤ DIAGNOSE NOW (largest element) ► DIAGNOSE

▸ DIAGNOSE                                                          [L1]
   ├ GUIDED CAPTURE                                             [L2]
   │   ├ live coaching · example shot · quality check
   │   ├ "ছবি তুলতে পারছি না" ──────► DESCRIBE PATH
   │   └ "বলে জানান" ───────────────► VOICE NOTE
   ├ WHICH FIELD?              [L2, only if >1 field]
   ├ PROVISIONAL RESULT        [L2]
   ├ EVIDENCE LOOP ⟲           [L2, max 3 asks, exit any time]
   ├ INCIDENCE SAMPLING        [L2, skippable]
   └ RESULT                    [L2]
       ├ TREATMENT PLAN (inline, not a destination)
       ├ WHAT I SAW / WHAT I RULED OUT (expandable, inline)
       ├ ─► SHARE PREVIEW                                       [L3]
       ├ ─► ASK A PERSON                                        [L3] → SAHAYYO
       └ ─► saved to খাতা

   DESCRIBE PATH               [L2]  part → symptom picture → 3–5 questions → RESULT
   VOICE NOTE                  [L2]  record → play back → send → confirmation

▸ খাতা / HISTORY                                                    [L1]
   └ FIELD                                                      [L2]
       ├ rename this field
       └ CASE                                                   [L3]
           ├ what was found · what was advised · what happened
           ├ ─► diagnose again (pre-filled with this field)
           └ ─► ask a person about this

▸ সাহায্য / HELP                                                    [L1]
   ├ MY FIELD WORKER                                            [L2]
   │   └ call · request a visit · send my case · "এই নম্বরটি ভুল"
   ├ AGRICULTURE OFFICE                                         [L2]
   │   └ call · hours · how to get there · flag wrong number
   ├ CALL CENTRE (one tap to dial, no detail page)
   └ MY SENT CASES                                              [L2]
       └ SENT CASE STATUS                                       [L3]

▸ আমি / ME                                                          [L1]
   ├ this profile — name, photo, location, crop
   ├ SWITCH FARMER ──► PROFILE CHOOSER
   ├ ADD ANOTHER FARMER                                         [L2]
   ├ শিখুন / LEARN                                              [L2]
   │   └ TOPIC (disease library, prevention, safe spraying)     [L3]
   ├ SETTINGS                                                   [L2]
   │   ├ language & voice speed
   │   ├ alert radius
   │   ├ notifications (per profile)
   │   ├ data & storage — clear synced images, download over wifi only
   │   ├ consent — what I share, in plain Bangla, revocable
   │   └ about & privacy
   └ SYNC STATUS (plain sentence, not a technical panel)
```

**Depth audit:** diagnose = 1 tap · result = 3 taps · call the field worker = 2 taps · record an outcome = 2 taps from the notification. Nothing in the core loop exceeds 3.

### 3.3 Home — the ranking rule

Home is a priority queue, not a feed. The order is computed, never chronological.

| Rank | Card | Shows when | Disappears when |
| --- | --- | --- | --- |
| 1 | Follow-up marked worse, unresolved | Always until handled | Escalated or resolved |
| 2 | Nearby alert | Active, matching crop **and** growth stage, inside radius | Expired or "checked my field" |
| 3 | Follow-up due | Interval elapsed | Answered, or after one reminder |
| 4 | Active problem | Treatment in progress | Case closed |
| 5 | Seasonal tip | Weekly | Read, or superseded |

Never more than four cards. Beyond that, "আরও দেখুন" — but if that link is being used regularly, the ranking is wrong, not the screen.

**Empty state is still content:** "আপনার এলাকায় এখন কোনো সমস্যা নেই" spoken, one tip, and Diagnose. Never an illustration with no words.

### 3.4 Labelling

Working vocabulary. Every label has a written and a spoken form, and they may differ — spoken forms can be longer and more natural.

| Concept | Written | Spoken | Never say |
| --- | --- | --- | --- |
| Diagnose | রোগ দেখুন | "চলুন, আপনার গাছটা দেখি" | "নির্ণয়", "অ্যানালাইসিস" |
| History | খাতা | "আপনার জমির খাতা" | "রেকর্ড", "হিস্ট্রি", "ড্যাশবোর্ড" |
| Escalate | একজনকে জিজ্ঞেস করুন | "একজন মানুষের সাথে কথা বলুন" | "এসকালেট", "সাপোর্ট টিকেট" |
| Confidence | (dots, no word) | "আমি বেশ নিশ্চিত" / "আমি নিশ্চিত নই" | any percentage |
| Incidence | কতটা ছড়িয়েছে | "৪টার মধ্যে ৩টা গাছে আছে" | "ইনসিডেন্স রেট" |
| Share | প্রতিবেশীকে দেখান | "পাশের কৃষককে দেখান" | "শেয়ার করুন" |
| Offline | (icon + sentence) | "ইন্টারনেট নেই, তাতে সমস্যা নেই" | "অফলাইন মোড" |
| Field | আপনার জমি | the farmer's own name for it | "প্লট", "ল্যান্ড", "Field 1" |

**Rule:** no English loanword in a primary label unless it's the word farmers actually use out loud. Mixed Bangla-English mid-sentence is fine and natural; a made-up formal Bangla term is worse than a borrowed one.

### 3.5 Notification IA

Every notification carries three things: **which farmer**, **which field**, **what to do.** On a shared handset, a notification without a name is unusable.

| Type | Example | Opens | Rules |
| --- | --- | --- | --- |
| Follow-up due | "রহিমার দক্ষিণের জমির ধান কেমন আছে?" | Follow-up, after switching profile | One reminder only. Never nag. |
| Worker replied | "[name] আপনার প্রশ্নের উত্তর দিয়েছেন" | The original case | High priority |
| Nearby alert | "আপনার এলাকায় ব্লাইট দেখা যাচ্ছে" | Alert detail | Crop + stage targeted, or muted within a fortnight |
| Content updated | (silent) | Nothing | Never notify about this |
| Sync problem | Only after 24h stuck | Sync status | Offers the call centre as an alternative |

### 3.6 What replaces search

There is no search box in the farmer app. Typing Bangla on a cheap keypad, at speed, with low literacy, is not a realistic input path. Finding happens by:

- **Recency** — Home holds what's current
- **Structure** — খাতা is grouped by field, and most farmers have one to three
- **Picture-picking** — crops, symptoms, plant parts, fields
- **Voice** — constrained answers only (yes/no, a name), never free-text search

Learn is the exception, and it's browsed by category with photographs, not searched.

---

## 4. Field worker console — the structure

A trained user doing a job. Denser, more conventional, still offline-first.

### 4.1 Global navigation

| Slot | Label | Holds |
| --- | --- | --- |
| 1 | **আজ / Today** | Everything waiting on me |
| 2 | কৃষক / Farmers | Roster, fields, case history |
| 3 | কিউ / Queue | Remote work: escalations, voice notes, disputes |
| 4 | ডিরেক্টরি / Directory | Offices, officers, referral log |
| 5 | আমি / Me | Profile, area, sync, settings |

### 4.2 Sitemap

```
▸ TODAY                                                             [L1]
   ├ sync status + offline queue age          ← first-class, not in settings
   ├ VISITS TODAY ────────────────► VISIT                       [L2]
   ├ ESCALATED CASES ─────────────► CASE REVIEW                 [L2]
   ├ VOICE NOTES ─────────────────► VOICE NOTE REVIEW           [L2]
   ├ FOLLOW-UPS DUE ──────────────► FARMER › CASE               [L3]
   └ AREA ALERTS ─────────────────► PRIORITISED VISIT LIST      [L2]

▸ FARMERS                                                           [L1]
   ├ roster: filter by union · last seen · open cases · no device
   ├ ADD FARMER                                                 [L2]
   ├ SHARED DEVICE GROUPS                                       [L2]
   └ FARMER                                                     [L2]
       ├ profile · consent state · device status
       ├ FIELD                                                  [L3]
       │   └ crop, stage, size, case history for this field
       ├ CASE                                                   [L3]
       │   ├ evidence · diagnosis · confidence · model version
       │   ├ ─► ASSISTED DIAGNOSIS                               [L4]
       │   ├ ─► OVERRIDE (reason mandatory)                      [L4]
       │   ├ ─► ADJUST TREATMENT                                 [L4]
       │   └ ─► REFER                                            [L4]
       └ HAND OVER PROFILE (farmer got their own phone)          [L3]

▸ QUEUE                                                             [L1]
   ├ tabs: low confidence · out of scope · voice notes · disputes · worse outcomes
   ├ sort: oldest promise first          ← the SLA is the sort key
   └ ITEM ──► same case actions as above                        [L2]

▸ DIRECTORY                                                         [L1]
   ├ OFFICE / OFFICER                                           [L2]
   │   └ coverage · hours · last verified · report a correction
   └ REFERRAL LOG                                               [L2]

▸ ME                                                                [L1]
   └ my area · my farmers · sync · outbox detail · settings
```

### 4.3 Console-specific structures

**Queue taxonomy** — five tabs, and each maps to exactly one farmer-side trigger. No tab exists without a trigger behind it.

**Sort key is the promise, not the timestamp.** The farmer app said "she will answer today." The queue sorts by how close each item is to breaking that.

**The override screen** is a first-class destination, not a modal. It captures: what the model said, what it actually is, **why** (required, from a controlled vocabulary plus free text), and what evidence supported the correction. This is the highest-value data object in the whole system.

**Search exists here** — by farmer name, phone, village, or field name. Workers know who they're looking for.

---

## 5. Institutional dashboard — the structure

A desk tool. Depth is fine; ambiguity isn't.

### 5.1 Navigation and URLs

| Section | Path | Answers |
| --- | --- | --- |
| Overview | `/overview` | Is anything happening that needs me this week? |
| Disease trends | `/trends?crop=&district=&union=&from=&to=` | What's spreading, where, how fast? |
| Outbreaks | `/outbreaks` · `/outbreaks/:id` | What was detected, what did we do, did it work? |
| Model performance | `/model` · `/model/:version` | Can we trust the diagnoses? |
| Outcomes | `/outcomes` | Did the advice work? |
| Coverage | `/coverage` | Where are we reaching farmers, and where aren't we? |
| Exports | `/exports` | Get the data out |
| Admin | `/admin` | Users, roles, thresholds, scope |

### 5.2 The filter model

One filter set, persistent across every section, always visible: **crop · district → upazila → union · date range · channel (app / SMS / assisted) · confidence band.** Changing section keeps the filters. This is what makes drilling feel like one investigation instead of eight separate screens.

### 5.3 Drill paths

```
Overview: "blight rising in Sirajganj"
   └► Trends, filtered to that crop + district
        └► Union-level breakdown, week over week
             └► Outbreak detail: cases, spread velocity, alerts sent
                  ├► Response: who was alerted, which workers dispatched
                  └► Outcomes: resolution rate for this treatment, here
                       └► Model: was confidence lower than usual on these?
```

Every path ends somewhere actionable. A drill that dead-ends at a number is an IA failure.

### 5.4 The hard boundary

There is **no farmer detail page**, no path to one, and no ID that could construct one. The deepest unit is a **union-week-crop-disease cell.** Consent filtering happens in the aggregation job that builds the rollups, not in a dashboard query — so there's no query anyone could write that reaches an unconsented case.

---

## 6. SMS / USSD — the menu tree

A separate linear product. Six inbound messages, maximum.

```
"FASOL" → shortcode
 └ 1 ফসল?          1 ধান · 2 সবজি · 3 অন্য
    └ 2 কোন অংশে?   1 পাতা · 2 কাণ্ড · 3 শিষ · 4 পুরো গাছ
       └ 3 কী দেখছেন? 1 হলুদ · 2 দাগ · 3 নেতিয়ে পড়া · 4 ছিদ্র · 5 সাদা গুঁড়া · 6 অন্য
          └ 4 [one branch-specific confirming question]
             └ 5 কত গাছে?  1 কয়েকটি · 2 প্রায় অর্ধেক · 3 বেশিরভাগ
                └ 6 RESULT — problem · first free action today · second action if it continues
                   └ 7 REPLY  1 পুরো নিয়ম · 2 কর্মীর নম্বর · 3 কল সেন্টার · 4 ৩ দিন পর মনে করিয়ে দিন
                      └ 8 DAY-3 FOLLOW-UP  1 ভালো · 2 একই · 3 খারাপ
```

**Constraint:** message 6 must be complete and useful on its own, because most farmers will never reply again.

---

## 7. The shared taxonomies

These are the vocabularies all three surfaces draw on. Defining them once here is what stops the same concept from having three names in three places.

### 7.1 Problem taxonomy

```
CROP
 └ GROWTH STAGE          seedling · tillering · booting · heading · ripening
     └ PROBLEM CATEGORY
         ├ DISEASE          fungal · bacterial · viral
         ├ PEST             insect · rodent · bird
         ├ NUTRIENT         deficiency · excess
         └ ABIOTIC          water · heat · cold · salinity · chemical damage
             └ SPECIFIC PROBLEM
                 ├ names: formal Bangla · local Bangla · English · scientific
                 ├ symptoms, ordered by how visible they are
                 ├ LOOK-ALIKES ──► the ruled-out list on the result screen
                 ├ favouring conditions
                 └ reference photographs, by stage and severity
```

**Nutrient and abiotic are peers of disease, not afterthoughts.** A large share of what farmers photograph isn't a pathogen at all, and an IA that only knows diseases will keep calling water stress a fungus.

### 7.2 Treatment taxonomy

| Facet | Values |
| --- | --- |
| Action type | cultural (free) · biological · chemical |
| Sequence | ordered steps, cultural always first |
| Cost band | free · low · moderate · high |
| Timing | today · within 2–3 days · at next irrigation · monitor only |
| Safety class | none · gloves and mask · re-entry interval · harvest interval |
| Gate | open · **confirm with field worker before purchase** |

### 7.3 Controlled vocabularies

| Vocabulary | Values | Used by |
| --- | --- | --- |
| **Case status** | new · diagnosed · advised · escalated · awaiting follow-up · resolved · not resolved · abandoned | All three |
| **Confidence band** | very sure · fairly sure · unsure · **don't know (abstain)** | Farmer (as dots), console, dashboard |
| **Urgency** | today · 2–3 days · monitor | Farmer, console |
| **Outcome** | resolved · improving · no change · worse | All three |
| **Escalation tier** | field worker · agriculture office · call centre | Farmer, console |
| **Override reason** | wrong disease · right disease wrong severity · not a disease · image unusable · insufficient evidence | Console, dashboard |
| **Channel** | app self-service · app assisted · SMS · voice note | Console, dashboard |

Four words in the confidence band, not five, and the fourth is a genuine "I don't know" rather than a low score. That distinction is load-bearing — it's what triggers the entire escalation ladder.

---

## 8. Content pack IA

How authored content is organised. This is the structure that lets a new crop or language ship without a release.

```
/content
  /packs
    /rice-bn-v3
      manifest.json          version · locale · crop · checksum · size
      /crops                 rice.json — stages, varieties, calendar
      /problems
        bacterial-leaf-blight.json
          names · symptoms · look-alikes · conditions · severity scale
      /treatments
        blight-standard.json
          steps[] · cost band · safety · timing · gate · dosage rules
      /strings
        bn.json              every UI and content string
      /audio
        bn/*.mp3             one file per string, same keys
      /images
        symptoms/ · examples/ · steps/
```

**Rules that keep this working:**

- Strings and audio share the same keys. A missing audio file is a build failure, not a runtime surprise.
- Packs are versioned and immutable. A correction is a new version, never an edit in place.
- Every diagnosis stores the pack version that produced it, so "what were we telling farmers in March?" is always answerable.
- A locale is a pack variant, not a translation file bolted on afterwards.
- Devices download deltas against a signed manifest and verify checksums before swapping in.

---

## 9. Cross-cutting state IA

These states aren't decoration — each has a defined place in the structure of every screen.

| State | Where it lives | Behaviour |
| --- | --- | --- |
| **Offline** | Persistent small marker, top of screen | Never blocks. Never a full-width banner. |
| **Queued** | Inline on the affected object | "৩টি ছবি পাঠানোর অপেক্ষায়" — calm, factual |
| **Sent vs waiting** | On escalations and voice notes | These must be visibly different. Saying "sent" when it's in an outbox is the kind of small lie that ends trust. |
| **Unsure** | Replaces the result screen | Not a low score on the normal one |
| **Out of scope** | Replaces the result screen | Retry offered first |
| **Stale content** | Inline on the content | "এই তথ্য পুরোনো হতে পারে" |
| **Coming soon** | The feature's own slot in the IA | Labelled, spoken, no placeholder numbers, one tap to register interest |
| **Empty** | Every list | A spoken sentence plus one action, always |

---

## 10. What the IA deliberately has no room for

Structure is a promise. These absences are the promise being kept.

| Not in the IA | Why |
| --- | --- |
| Field management section (farmer app) | Records are created implicitly. There's nothing to manage. |
| Any land, GPS, boundary or ownership screen | The columns don't exist in the schema either |
| A farmer detail page in the dashboard | Not reachable by any path, by design |
| A paywall, upgrade prompt or usage counter | Diagnosis is free forever, on every channel |
| A messaging inbox in the farmer app | Replies land inside the original case |
| A search box in the farmer app | Not a realistic input path for this user |
| A settings-buried sync panel in the console | Sync status is on Today, first-class |
| A ranked diagnosis below the confidence floor | The unsure screen exists instead |

---

## 11. Build order for the IA

1. **Controlled vocabularies** (§7.3) — everything else references them, and renaming later is expensive
2. **Content pack schema** (§8) — before any UI, so disease data can't leak into code
3. **Farmer app sitemap and labels** (§3) — with spoken forms authored at the same time
4. **Home ranking rules** (§3.3) — the hardest logic in the farmer app
5. **Console queue taxonomy and override structure** (§4.3)
6. **Dashboard filter model and drill paths** (§5.2–5.3)
7. **SMS tree** (§6) — last, because it's a compression of decisions already made

Ship nothing from step 3 until step 1 is frozen. Half the IA rework on projects like this comes from two teams naming the same thing differently in week four.
