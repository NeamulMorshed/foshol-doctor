# Fasol Doctor — Core End-to-End User Flow

Version 1.0 · September 2026
Three user types, one system. Farmer · Field Worker · Institution.

---

## 1. Understanding the product before the flow

Fasol Doctor looks like three products. It is one loop with three entry points, and the loop only closes because all three exist.

- The **farmer** produces the case and the outcome. This is the raw material of everything else, and it is free forever, on every channel, unmetered. The diagnosis is the product's integrity — it cannot sit behind a paywall.
- The **field worker** catches what the model cannot answer, and corrects what it answers wrongly. This is what makes the product trustworthy today and accurate tomorrow.
- The **institution** consumes the aggregate — trends, outbreaks, outcomes, model performance — and pays for it. **Monetisation sits on the aggregate layer, never on a farmer's diagnosis.**

So the flow is not three parallel journeys. It is one case travelling between three people, and the handoffs between them are where the product either works or falls apart.

```
                      ┌──────────────────────────────┐
                      │        INSTITUTION           │
                      │  sees the pattern, funds     │
                      │  the response, pays for it   │
                      └───────┬──────────────▲───────┘
              outbreak alert  │              │  confirmed cases,
              content update  │              │  outcomes, overrides
                              ▼              │
     ┌────────────────┐   escalation   ┌─────┴──────────┐
     │     FARMER     │───────────────►│  FIELD WORKER  │
     │ notices, shows,│                │ reviews, visits,│
     │ acts, reports  │◄───────────────│ overrides, closes│
     └────────────────┘   answer,      └────────────────┘
              │           visit, advice           │
              │                                   │
              └──────────► CASE ◄─────────────────┘
                    one object, three hands
```

---

## 2. The one-line version of each flow

| User | Their end-to-end journey, in one line |
| --- | --- |
| **Farmer** | Something is wrong → show it → get an answer I can act on → do it → say whether it worked |
| **Field Worker** | Start my day → see what needs me → visit or review → decide and correct → close the loop with the farmer |
| **Institution** | Watch my districts → spot what is spreading → trigger a response → measure whether it worked → report and fund the next round |

---

## 3. Flow A — Farmer (end to end)

**Channels:** Android app (primary), SMS/USSD (feature phones), assisted by a field worker in person.
**Constraint:** every step below must complete with no network.

```
① NOTICE
   Something is wrong with the crop
   Entry: opens app  ·  taps a nearby alert  ·  a field worker visits  ·  sends "FASOL" by SMS
        │
        ▼
② IDENTIFY WHO
   >1 profile on this device? ──yes──► profile chooser (photo, name, spoken, no password)
        │ no
        ▼
③ SHOW OR TELL                                    ┌── camera not possible / denied
   ┌────────────┬──────────────┬─────────────┐    │
   │ Take photo │ Match a      │ Record a    │◄───┘
   │ (guided)   │ picture      │ voice note  │
   └─────┬──────┴──────┬───────┴──────┬──────┘
         │             │              │
         │             │              └──► NOT DIAGNOSED. Attached to a case
         │             │                   and routed to a human. → ⑧
         ▼             ▼
④ ADD CONTEXT (only what is missing, one question at a time)
   Which field?  ·  roughly when sown?  ·  roughly how big?
   Each asked once, only at the moment it first changes the answer. All skippable.
        │
        ▼
⑤ PROVISIONAL ANSWER — immediately, on image one, on-device
   ranked candidates + confidence shown as a picture, never a number
        │
        ▼
⑥ BUILD CERTAINTY  ⟲  (max 3 extra asks · stoppable at any point)
   engine requests the shot that most reduces doubt → confidence rises
        │
        ▼
   sample 3–4 plants → INCIDENCE ("3 of 4 affected — spreading")
        │
        ▼
⑦ ANSWER
   ┌─────────────────────────┬──────────────────────┬─────────────────────┐
   │ Confident               │ Unsure (abstains)    │ Not a rice leaf     │
   ├─────────────────────────┼──────────────────────┼─────────────────────┤
   │ diagnosis · what I saw  │ "I am not sure what  │ "That doesn't look  │
   │ · what I ruled out ·    │ this is." No ranked  │ like rice. Try      │
   │ how widespread ·        │ list shown.          │ again?"             │
   │ treatment · window ·    │        │             │        │            │
   │ cost · what NOT to do   │        ▼             │        ▼            │
   │        │                │    → ⑧ ESCALATE     │  retry or → ⑧       │
   └────────┼────────────────┴──────────────────────┴─────────────────────┘
            ▼
⑧ ACT · ESCALATE · SHARE  (all three always available, at every confidence level)
   ┌──────────────────────┐  ┌──────────────────────────────┐  ┌────────────────────┐
   │ ACT                  │  │ ESCALATE                     │  │ SHARE              │
   │ Free steps today     │  │ 1 my field worker → call /   │  │ "প্রতিবেশীকে দেখান"  │
   │ Purchased steps, as  │  │   visit / send my case +     │  │ one tap → a card    │
   │ a QUANTITY not a rate│  │   voice note                 │  │ (image + audio) of  │
   │ Explicit "do not do" │  │ 2 local DAE office           │  │ the problem and the │
   │                      │  │ 3 toll-free call centre      │  │ first free action   │
   └──────────┬───────────┘  └───────────┬──────────────────┘  └─────────┬──────────┘
              │                          │ (worker responds → ⑨)         │
              │                          │                    ┌──────────┴──────────┐
              │                          │                    │ neighbour sees it,  │
              │                          │                    │ checks their own    │
              │                          │                    │ field → back to ①   │
              │                          │                    └─────────────────────┘
              ▼                          ▼
⑨ FOLLOW-UP  (automatic, after the treatment interval, spoken, names the farmer and field)
   "How is your crop?"
   ┌──────────┬───────────┬───────────┬──────────┐
   │ Resolved │ Improving │ No change │  Worse   │
   └────┬─────┴─────┬─────┴─────┬─────┴────┬─────┘
        │           │           │          │
        │           │           ▼          ▼
        │           │      re-diagnose  escalate now, with
        │           │                   the full case history
        ▼           ▼
⑩ OUTCOME RECORDED  (+ optional consented before/after photo)
   → case closes · history keeps it · learning signal leaves the phone
        │
        ▼
⑪ THE RETURN REASON  (why the app gets opened when nothing is wrong)
   nearby alerts · seasonal tips · "this advice worked for 8 of 10 farmers near you" ·
   a card a neighbour shared with me  ← the only farmer-originated entry point
        │
        └──────────────────────────► back to ①
```

**What each stage has to produce, or it does not earn its place:**

| Stage | Must produce |
| --- | --- |
| ③ Show or tell | A usable piece of evidence, or an honest route to a human — never a dead end |
| ⑤ Provisional | An answer within seconds, offline, before any additional ask |
| ⑥ Certainty | Rising confidence the farmer can see, plus an incidence figure that sets urgency |
| ⑦ Answer | A decision, not a label. Name, reason, spread, action, deadline, cost, and the wrong instinct named |
| ⑧ Act · escalate · share | A step they can take today, a named human who will answer, or something they can hand to the farmer next door |
| ⑩ Outcome | The only learning signal in the whole system that no dataset contains |

### Stage ⑧ — the SHARE door

Word of mouth is how this product will actually spread in a village, so it gets a designed path rather than being left to chance.

| | |
| --- | --- |
| **Where** | One button on the result screen, beside the treatment steps. Not buried in a menu. |
| **What it produces** | A single card: the crop, what the problem looks like (one photo), the plain-language name, and the **first free action**. Plus the same content as an audio clip, because the neighbour may not read either. |
| **How it goes out** | The phone's native share sheet — WhatsApp, Imo, Messenger, Bluetooth, SMS. No account, no login, no Fasol Doctor identity required at either end. |
| **What it never contains** | The farmer's name, their field name, their location beyond district, or any purchased or chemical step. Free actions only. |
| **Offline** | The card is generated on the device. Sending is whatever the sharing app does — the app itself queues nothing. |
| **The way back in** | The card carries one line and a link: "আপনার জমিতেও এটা আছে কিনা দেখুন." Tapping it opens the app if installed, or the Play Store listing if not. |

Two deliberate limits for MVP: **no chemical or purchased steps travel in a shared card** — those need the sender's field size and the receiver's own diagnosis, and a dosage passed between neighbours is exactly the over-prescription problem the product exists to fight. And **no referral tracking, no invite mechanics, no reward.** That is growth machinery, and it needs consent and spam rules the pilot has no reason to build yet.

---

## 4. Flow B — Field Worker (end to end)

**Channel:** tablet console, offline-first, syncing whenever connectivity appears.
**Role in the business:** the human backstop that makes low confidence safe, and the source of the correction data that improves the model.

```
① START OF DAY  (often with no network)
   open console → local data already there → sync attempts silently in background
        │
        ▼
② TODAY  — one screen answering "what needs me?"
   ┌──────────────────────────────────────────────────────────────┐
   │ visit list │ escalated cases │ voice notes │ follow-ups due   │
   │ outbreak alerts in my area   │ sync status │ offline queue    │
   └───┬────────────────┬─────────────────────┬───────────────────┘
       │                │                     │
       ▼                ▼                     ▼
③ ASSISTED        ④ REVIEW QUEUE        ⑤ AREA RESPONSE
   DIAGNOSIS         (remote)              (outbreak triggered)
   (in the field)         │                     │
       │                  │                     │
       ▼                  ▼                     ▼
   select farmer      open case             list of farmers with
   → select field     → images, voice       susceptible crop
   → guided capture     note, farmer's      at susceptible stage
     (UNCAPPED          own words           → prioritised visit list
      evidence loop)         │                     │
   → symptom entry          ▼                     │
   → incidence          listen / view              │
       │                    │                      │
       ▼                    ▼                      │
   RESULT              DECIDE                      │
       │              ┌─────────────┐              │
       ▼              │ confirm     │              │
   ┌──────────────┐   │ override    │              │
   │ accept       │   │ escalate to │              │
   │ OVERRIDE ──► │   │ DAE / agro  │              │
   │ (reason is   │   │ request a   │              │
   │  MANDATORY)  │   │ visit       │              │
   └──────┬───────┘   └──────┬──────┘              │
          │                  │                     │
          ▼                  ▼                     ▼
⑥ ADVISE AND RECORD
   adjust the treatment plan · record what was actually advised ·
   attribute the case to the FARMER, never to the worker
        │
        ▼
⑦ CLOSE THE LOOP WITH THE FARMER
   farmer gets a spoken notification · the response appears inside their case ·
   follow-up scheduled
        │
        ▼
⑧ REFERRAL, where it is not ours to answer
   DAE office · agronomist · call centre → logged in the referral log
        │
        ▼
⑨ END OF DAY
   sync drains: cases, overrides, outcomes, referrals, images (wifi-preferred)
   → these become the institution's data
```

**The three things the worker flow must enforce:**

1. **Every override captures a reason.** An override without a reason is a lost training signal, and correction data is most of why this role exists in the system.
2. **Every assisted case attaches to the farmer's record.** If it attaches to the worker, the farmer's history breaks and the institutional denominators are wrong.
3. **The whole day works offline.** Sync status is a first-class element on Today, not a settings detail. A worker's route has no coverage guarantee.

---

## 5. Flow C — Institution (end to end)

**Channel:** web dashboard, online. **Users:** BRAC programme staff first; later DAE, MFIs, insurers, researchers.
**Role in the business:** this is where the money is. Everything here is built on anonymised, consented aggregate — never row-level farmer data.

```
① CONFIGURE  (once, at onboarding)
   districts and unions in scope · crops · users and roles ·
   alert thresholds · consent and anonymisation policy
        │
        ▼
② MONITOR  — the weekly habit
   Overview: cases this week · active outbreak signals · coverage by district ·
   channel split (app / SMS / assisted) · model confidence trend
        │
        ▼
③ INVESTIGATE
   Disease Trends → by crop · by district & union · by week ·
   incidence & severity · spread velocity · compare periods
        │
        ▼
④ DETECT
   threshold crossed in a union?  ──no──► keep monitoring
        │ yes
        ▼
   OUTBREAK SIGNAL RAISED
        │
        ├──────────────────────────────► ⑤a FARMER ALERT
        │                                  targeted: susceptible crop,
        │                                  susceptible stage, within radius
        │                                  → lands in the farmer's Home  → Flow A ①
        │
        └──────────────────────────────► ⑤b FIELD RESPONSE
                                           prioritised visit list to workers
                                           in the affected unions → Flow B ⑤
        │
        ▼
⑥ MEASURE
   alerts sent vs opened · cases in the affected area after the alert ·
   resolution rate by diagnosis and by treatment · chemical vs non-chemical outcomes ·
   follow-up completion · escalation resolution time
        │
        ▼
⑦ WATCH THE MODEL
   accuracy on reviewed cases · confidence calibration · abstention rate ·
   OVERRIDE RATE BY FIELD WORKERS · weak classes needing data
        │
        ├──► weak class identified → prioritise field photo collection → retraining
        │
        ▼
⑧ REPORT AND FUND
   programme reporting · cost per farmer reached · outcome and yield-protection
   indicators · CSV / API export
        │
        └──────────────► justifies the next phase, the next district, the next crop
```

**The institutional flow has one hard rule:** it reads rollups, never live case tables, and it never sees an individual farmer. Consent is filtered at the aggregation boundary, not at read time in a dashboard query.

---

## 6. The three seams — where the flows hand over

The seams are the product. Get these wrong and you have three disconnected tools.

### Seam 1 — Farmer → Field Worker (escalation)

| Trigger | What travels | What the farmer sees | SLA |
| --- | --- | --- | --- |
| Model abstains / below confidence floor | Case, all images, context | "Sent to [name]. She will answer today." | Stated on screen, staffable |
| Out-of-scope image, twice | Case, images | Retry offered first, then routed | Same |
| Farmer records a voice note | Audio, case, field history | "Your words were sent to [name]." | Same |
| Farmer disputes the diagnosis | Case + the dispute | Acknowledged, queued | Same |
| Follow-up says "worse" | Full case history, original treatment | Escalated immediately, no extra taps | Fastest tier |

Return path: worker's answer appears **inside the farmer's original case**, spoken, with a notification naming that farmer. Not a separate inbox.

### Seam 2 — Field Worker → Institution (evidence)

What travels up: confirmed diagnoses · overrides with reasons · escalation resolution times · referrals · outcomes · coverage gaps. Anonymised at the boundary.

This is the seam that turns field labour into an asset the institution pays for. It is also the retraining pipeline's input — overrides are the highest-value label in the entire system, because they are corrections on real field photographs.

### Seam 3 — Institution → Farmer (the return)

What travels down: targeted outbreak alerts · updated treatment content and dosage · updated officer directory · resolution evidence ("this advice worked for 8 of 10 farmers near you").

This is what stops the data layer feeling extractive. The farmer gave a case; the farmer gets an early warning back. Without seam 3, the institutional tier is taking from farmers and giving to partners, and it will be perceived that way.

---

## 7. One case, all three roles — the walkthrough

The clearest test of whether the flows fit together.

| When | Who | What happens |
| --- | --- | --- |
| Tue, 7:40am | Farmer | Notices yellowing tips in the field by the road. Opens the app. No network. |
| 7:41 | Farmer | Guided capture, one leaf. Provisional: Bacterial Leaf Blight, moderate confidence. Also possible: Brown Spot. |
| 7:42 | Farmer | Asked for one lesion close-up. Provides it. Confidence rises. |
| 7:44 | Farmer | Shows four plants. Incidence: 3 of 4 — spreading. Act within 2–3 days. |
| 7:45 | Farmer | Gets three steps. Two are free and done today. Step 3 needs a purchase and says to confirm with the field worker first. "Do not increase urea" is spoken as loudly as the steps. |
| 7:46 | Farmer | Drains the field. Case saved locally. |
| 11:20 | System | Farmer walks past a tower. Case syncs. |
| 11:21 | Institution | Belkuchi union crosses the blight threshold — fifth confirmed case in ten days. Outbreak signal raised. |
| 11:25 | Farmers nearby | Alert lands for farmers with Boro rice at a susceptible stage inside the radius. "Check my field" drops straight into capture. |
| 11:30 | Field Worker | Prioritised visit list appears on Today for the affected unions. |
| Wed, 9:15 | Field Worker | Visits a neighbouring farmer, runs an assisted diagnosis with the uncapped evidence loop, overrides the model to Brown Spot, records the reason: no water-soaked margin, concentric rings present. |
| Wed, 9:20 | Institution | Override lands. Model performance shows blight/brown-spot confusion rising in this district. Flagged as a weak class for the next photo collection round. |
| Fri, 8:00 | Farmer | Follow-up notification, spoken, names the farmer and the field. "Improving." |
| Fri, 8:01 | Farmer | Optional consented photo captured. |
| Following week | Institution | Resolution rate for this treatment in this district updates. It becomes the "worked for 8 of 10 farmers near you" line the next farmer sees at step ⑦. |

That last row is the loop closing. Everything in the architecture exists to make that row possible.

---

## 8. What each role never does

Worth stating, because these are the boundaries that keep the product honest.

| Role | Never |
| --- | --- |
| **Farmer** | Registers land, manages fields, enters dates, reads a number they must interpret, hits a paywall, or gets a confident answer the model was unsure about |
| **Field Worker** | Owns a farmer's case record, overrides without a reason, or depends on connectivity to work |
| **Institution** | Sees an individual farmer, queries raw cases live, influences a diagnosis, or receives data from an unconsented profile |

---

## 9. MVP boundary on these flows

**In:** the full farmer loop ① to ⑪ · assisted diagnosis, review queue, override and referral for the worker · overview, disease trends, model performance and outcomes for the institution · all three seams · SMS as a linear six-message version of the farmer loop.

**Out:** market prices, weather, dose calculator and verified sellers (structure visible, labelled, non-functional) · marketplace · insurance and credit · yield prediction · partner API beyond CSV export · multi-country configuration.

**The three that survive any cut,** per the product definition: the outcome loop, the escalation ladder, and voice output on every screen. Remove any one and the loop above stops closing.
