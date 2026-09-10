# Fasol Doctor — Scalable Architecture & Build Plan

Version 1.0 · September 2026
Covers: system architecture, technology choices, phased build guideline, and the working process for the team.

---

## 1. What I understood from the product documents

Fasol Doctor is not an image classifier with an app around it. It is a **diagnosis-to-action service** that happens to use a model for one step. The product docs are clear about this, and the architecture has to protect it.

Four things stood out, and each one pushes the architecture in a specific direction:

| From the product doc | What it forces in the system |
| --- | --- |
| Offline-first, rural Bangladesh, cheap Android handsets | The phone must work fully with no network. The server is a sync target, not a dependency. |
| Diagnosis is assembled from several images, not one | A case is a living object that accumulates evidence, not a single request/response. |
| Voice output on every screen, low literacy | Audio ships as cached assets with the content, not generated at runtime. |
| Several farmers on one handset, consent per farmer | Identity is per farmer profile, not per device or per phone number. |
| Escalation to a real person when the model is unsure | Confidence and abstention are first-class data, and there is a human workflow behind the app. |
| Outcome loop and outbreak alerts | Every case needs a lifecycle, and the aggregate layer needs its own read path. |
| BRAC is the first channel, more partners later | Multi-tenancy from day one, even with one tenant. |

Three surfaces, one system: the **farmer Android app**, the **field worker console** (tablet), and the **institutional dashboard** (web). Plus a fourth channel, **SMS/USSD**, which is a separate linear product sharing the same brain.

---

## 2. The seven constraints that decide everything

Write these on the wall. Every architecture argument later gets settled by pointing at one of them.

1. **The app works with zero network.** Diagnosis, treatment plan, history, audio — all offline. Sync is a background improvement, never a gate.
2. **The model runs on the device.** Server inference exists, but only as an upgrade path for field workers and escalated cases.
3. **A case is an event log, not a row.** Evidence gets added, confidence changes, a human overrides, an outcome arrives weeks later. Nothing overwrites history.
4. **New crop, new district, new language = configuration, not a release.** This is the single biggest scale lever in the product.
5. **Rules decide, AI explains.** Same discipline as the tender product. The model produces a ranked list with confidence; treatment, urgency, dosage and escalation come from a versioned rules and content library.
6. **Consent lives with the farmer profile.** Not the device, not the field worker, not the phone number.
7. **The aggregate layer never queries raw cases live.** Dashboards read from pre-computed rollups, always.

---

## 3. System overview

```
 FARMER APP (Android)      FIELD WORKER CONSOLE       INSTITUTIONAL DASHBOARD
 offline-first             tablet, offline-first      web, online
 on-device model           on-device + server model   read-only analytics
        │                          │                          │
        └──────────┬───────────────┘                          │
                   │  sync (batched, resumable)                │  HTTPS
                   ▼                                           ▼
        ┌──────────────────────────────────────────────────────────────┐
        │                       API GATEWAY                            │
        │   auth (phone OTP + device key) · rate limit · versioning    │
        └──────────────────────────────────────────────────────────────┘
                   │                                    ▲
                   ▼                                    │
        ┌──────────────────────────────────────────────────────────────┐
        │                   APPLICATION CORE                           │
        │  Identity & Profile │ Field Record │ Case (Diagnosis)        │
        │  Content & Rules    │ Escalation   │ Directory               │
        │  Notification       │ Consent & Audit                        │
        └──────────────────────────────────────────────────────────────┘
             │              │               │              │
             ▼              ▼               ▼              ▼
        ┌─────────┐   ┌───────────┐   ┌──────────┐   ┌──────────────┐
        │Postgres │   │  Object   │   │  Redis + │   │  Analytics   │
        │(+PostGIS│   │  storage  │   │  queue   │   │  store       │
        │ , RLS)  │   │  (images) │   │          │   │  (rollups)   │
        └─────────┘   └───────────┘   └──────────┘   └──────────────┘
                              │
                              ▼
        ┌──────────────────────────────────────────────────────────────┐
        │                    ML PLATFORM (separate lifecycle)          │
        │  dataset registry → training → eval gate → model registry    │
        │  → model pack distribution (device) + inference service      │
        │  ← feedback: overrides, disputes, confirmed outcomes         │
        └──────────────────────────────────────────────────────────────┘

        SMS / USSD GATEWAY ──► Session service ──► Content & Rules
```

**One deployable to start.** Build the application core as a modular monolith with hard internal boundaries. Do not start with microservices — you do not have the traffic, and you do not have the team size. Section 10 says exactly when to split, and which piece goes first.

---

## 4. What each module owns

| Module | Owns | Deliberately does not own |
| --- | --- | --- |
| **Identity & Profile** | Farmer profiles, device registrations, field worker accounts, institutional users, roles, org membership | Consent records |
| **Field Record** | Implicitly created fields, crop, sowing window, rough size, union-level location, history links | Any land ownership or boundary data — never captured |
| **Case** | The diagnosis lifecycle: evidence, candidate ranking, confidence, incidence, decision, treatment issued, follow-up, outcome | Model weights or inference |
| **Inference** | Running the model server-side, versioning what ran, abstention thresholds | Deciding treatment |
| **Content & Rules** | Disease library, treatment plans, dosage rules, urgency rules, safety notes, translations, audio assets — all versioned | Anything farmer-specific |
| **Escalation** | Routing a case to a field worker, DAE office, or call centre; the review queue; overrides | Contact data itself |
| **Directory** | Officer/office records, coverage, verification dates, reported corrections | Escalation routing logic |
| **Notification** | Push, SMS, follow-up reminders, outbreak alerts, per-profile addressing | Deciding an outbreak exists |
| **Aggregation** | Rollups, outbreak detection, trend and model-performance metrics | Serving them raw to farmer clients |
| **Consent & Audit** | Per-profile consent state, anonymisation policy, access log | Everything else |

Each module gets its own schema namespace and its own public interface inside the codebase. Cross-module reads go through that interface, never a direct table join. Do this from day one and the eventual split is a week of work instead of a quarter.

---

## 5. Core data model

Nine entities carry almost the whole product.

```
Organization ──< FarmerProfile ──< FieldRecord ──< Case ──< CaseEvidence
                      │                             │
                      │                             ├──< CaseEvent   (append-only)
                      │                             ├──  Diagnosis   (ranked, versioned)
                      │                             ├──  TreatmentPlan
                      │                             └──  Outcome
                      └──  ConsentRecord

FieldWorker ──< Assignment ──< Visit ──< Case
ContentPack (crop / disease / treatment / language / audio, versioned)
ModelVersion ──< InferenceRun ──> Case
```

Non-negotiable columns on nearly every table:

- `id` — UUID **generated on the client**, so offline records never collide on sync.
- `organization_id` — present even while BRAC is the only tenant. Retrofitting this later is a rewrite.
- `created_at`, `updated_at`, `synced_at`, `deleted_at` (soft delete only — a tombstone must be able to travel through sync).
- `content_version` and `model_version` on anything derived from them. When you retrain or edit a treatment, you must still be able to explain what the farmer was told last March.

**Case as an event log.** `CaseEvent` is append-only: evidence added, candidate ranking updated, worker override, escalation raised, treatment issued, follow-up sent, outcome recorded. The current state of a case is a projection of its events. This is what makes the learning loop, the audit trail, and "why did we say this?" all work without extra machinery.

---

## 6. Offline-first sync — the part most teams get wrong

Treat the phone as the source of truth for anything the farmer did, and the server as the source of truth for anything the organisation publishes. That split removes most conflicts before they exist.

| Data | Direction | Conflict rule |
| --- | --- | --- |
| Cases, evidence, outcomes, field records | Device → server | Append-only. Server never rewrites; it accepts. |
| Profiles, consent | Device ↔ server | Last-write-wins on the field level, with `updated_at` from the device clock corrected by a server offset. |
| Content packs, model packs, directory | Server → device | Server wins, always. Versioned download. |
| Outbreak alerts | Server → device | Server wins, expires by timestamp. |

**How it works on the device:**

1. Every write goes to local SQLite first and the UI updates immediately. No spinner ever waits on a network.
2. The write is also placed in an **outbox** table with a status.
3. A background worker drains the outbox when connectivity appears — metadata first (tiny), images second (large, wifi-preferred, resumable, compressed to ~1024px on capture).
4. Sync is **cursor-based and resumable**. A dropped connection at 80% resumes at 80%, not at zero.
5. Clock skew is real on cheap handsets. Stamp everything with device time, and let the server record its own receipt time. Never order events by device clock alone.

Budget a hard number: **a full first-install content + model + audio bundle should be under 60 MB**, and an incremental content update under 3 MB. Say it out loud now, because if you discover it at launch you will be deleting features.

---

## 7. The AI pipeline, and where it sits in the system

The training plan document is already sound. The architectural point is that **model development and product development must be able to move at different speeds.** They connect at exactly two places: a model pack the device downloads, and a feedback stream the pipeline consumes.

```
Public datasets + "not a rice leaf" set + field photos
        ↓
Dataset registry (versioned, deduplicated, hash-checked)
        ↓
Training run (Kaggle / Colab / local GPU) — logged, reproducible
        ↓
Evaluation gate  ← THIS IS THE IMPORTANT BOX
   · accuracy on held-out FIELD photos only
   · top-3 accuracy
   · abstention rate on out-of-class images
   · per-class recall, no class below floor
   · confidence calibration
        ↓
Model registry (version, metrics, changelog)
        ↓
        ├──► Model pack → device (TFLite, quantised, staged rollout)
        └──► Inference service (full model, for field workers & escalations)

Feedback back into the registry:
   field worker overrides · farmer disputes · confirmed outcomes · escalated images
```

Rules that keep this honest:

- **No model reaches a device without passing the gate.** The gate is code, not a meeting.
- **Ship model versions to a percentage of devices first.** 5% → 25% → 100%, watching override rate. A bad model is worse than an old model.
- **The device records which model version produced each diagnosis.** Without this you cannot tell whether accuracy improved or the season changed.
- **Abstention is a feature with a threshold you tune per class**, and it is the trigger for the whole escalation ladder. Build it into the API contract from the first version, even if the first threshold is a guess.
- **Never delete an old model pack from the registry.** Rollback must be one config change.

---

## 7A. Model integration — building the whole product before the model exists

The trained model arrives late — it depends on field photographs that take months and seasons to collect. That is fine, and the architecture is built for it, but only if one thing is true: **the product is built against an inference *interface*, never against a specific model.** Get this wrong and the real model can't drop in without touching twenty files. Get it right and swapping the placeholder for the trained model is a version bump.

### The inference contract, frozen in Phase 1

Before any real model exists, freeze the shape of what inference returns. Everything above it — capture, evidence loop, result screen, escalation, sync — is built and tested against this shape, not against a model.

```
INPUT   an image (+ optional crop / stage context)
OUTPUT  ranked candidates[]  — problem id + confidence score, ordered
        abstain              — true when the top score is below the class floor
        model_version        — what produced this
        observed_signs[]     — optional, for the "what I saw" panel
```

Nothing in the app ever calls "the model." It calls this contract. The placeholder implements it; the trained model implements the same one. This single discipline is what makes "add it later" a drop-in instead of a rebuild.

### The placeholder model is a planned component, not a hack

A stub model ships from Phase 1 and exists on purpose: so every layer above it can be built for real while the dataset is still being collected. Requirements on it:

- It returns the **exact shape** the trained model will — ranked candidates, a confidence score, an abstain flag.
- It can be crude inside (even a rough Teachable Machine export, or a fixed response in the very earliest builds). The inside is irrelevant; the shape is everything.
- It lets the team test the hard paths now — low confidence, abstention, out-of-scope — because those are wired to the *contract*, not to the model's cleverness.

When the trained model passes the gate, it takes the placeholder's place behind the same contract, and the app doesn't know the difference.

### Abstention is config, not code

The placeholder abstains on a crude rule; the trained model abstains on calibrated per-class confidence. Both write the **same `abstain` field**. The threshold lives in configuration, tuned per class, changeable without an app release — because it is the trigger for the entire escalation ladder and will need tuning against real field behaviour.

### Build the feedback seam now, even though it pays off later

The next model is trained on data this product has to start capturing from day one:

- **Overrides with reasons** from the first field worker session — the highest-value label in the system, because each one is a correction on a real field photograph.
- **Confirmed outcomes** from the follow-up loop.
- **Escalated and out-of-scope images**, consented.

If this plumbing isn't in place from the start, the first retraining round has no data to train on. The feedback seam is not a Phase 5 feature — it is a Phase 2 obligation that the model consumes later.

### What this buys you

The dataset collection, model training and the whole product build run **in parallel** instead of in sequence. The app is finished and tested on the placeholder; the trained model arrives, passes the gate, and rolls out at 5% → 25% → 100% behind the contract it already spoke to. No integration scramble, no rewrite, and a clean rollback path if the trained model underperforms the placeholder in the field.

---

## 8. The scale lever: content packs and configuration


This is the difference between "an app for rice in Sirajganj" and "a platform." Nothing about a crop, disease, treatment, language, or region belongs in application code.

A **content pack** is a versioned bundle containing:

- crop definitions and growth stages
- disease definitions, symptom vocabulary, reference photographs
- treatment plans with dosage rules, cost bands, safety notes, non-chemical alternatives
- urgency and action-window rules
- all text in every supported language
- **pre-generated audio for every string**
- the symptom-picture sets used for tap-based input

New crop = author a pack, publish it, devices pull it. New language = a pack variant. New country = a pack set plus a directory set. No app release, no backend deploy.

Two things this buys you immediately: an agronomist can correct a treatment plan on Tuesday and every phone has it by Thursday, and the pilot can add a second crop without touching the codebase.

Store packs in object storage with a signed manifest. The device checks the manifest on any connection, downloads only changed files, and verifies a checksum before swapping in.

---

## 9. Security, privacy, consent

The product docs already take the right position on land data. The system has to enforce it rather than rely on the design.

- **Do not capture what you promised not to capture.** No GPS coordinates, no boundaries, no tenure. Enforce it at schema level — the columns simply do not exist. Union-level location only.
- **Auth**: phone OTP for field workers and institutional users. Farmer profiles on a shared device do **not** need a password — they need a device key plus a fast, dignified profile chooser. Do not put a password between a farmer and a diagnosis.
- **Consent per farmer profile**, stored as an explicit record with a timestamp and a version of the consent text. Aggregation queries filter on it. A phone owner cannot consent for someone else.
- **Anonymisation happens at the aggregation boundary**, not at read time in the dashboard. Institutional users receive rollups; they never get row-level farmer data.
- **Row-level security in Postgres on `organization_id`.** Cheap insurance against a query bug becoming a data breach.
- **Images**: strip EXIF on upload. Field photos should contain plants, not faces or house numbers.
- **Audit log** on every institutional read of anything sensitive, and on every override by a field worker.

---

## 10. The scaling path, with triggers

Do not build stage 3 while you are at stage 0. Do build stage 0 so that stage 3 is possible.

| Stage | Scale | Shape | Move when |
| --- | --- | --- | --- |
| **0 — Pilot** | 1 district, hundreds of farmers | Single modular monolith, one Postgres, object storage, one worker process | — |
| **1 — Programme** | Several districts, tens of thousands | Read replica for dashboards, Redis cache, queue for image processing and notifications, CDN for content packs | Dashboard queries start touching case tables |
| **2 — National** | Hundreds of thousands, multi-crop | Extract **Inference** and **Aggregation** as separate services. Move analytics to a warehouse with nightly rollups. Partition `cases` by month. | Inference load competes with API latency, or rollups take longer than an hour |
| **3 — Platform** | Multiple partners and countries | Extract Content, Notification, Directory. Per-region deployments. Partner API with quotas. | A second organisation needs different content, SLAs, or data residency |

The first thing to break will be image handling, and the second will be dashboard queries. Both are already isolated above, which is the point.

---

## 11. Recommended stack

Chosen for team availability in Dhaka and for boring reliability, not novelty.

| Layer | Choice | Why |
| --- | --- | --- |
| Farmer app + field worker console | **Kotlin, native Android**, single codebase, role-gated builds | Camera control, background sync, on-device inference, and low-end device performance are all worse in cross-platform. This is the one place to spend on native. |
| Local storage | **SQLite via Room**, WorkManager for sync | Standard, well understood, survives process death |
| On-device model | **TensorFlow Lite**, quantised | Small, fast on cheap chips, exports cleanly from the training plan already written |
| Backend | **Python (FastAPI)** or **Node (NestJS)** — pick by team strength, not by benchmark | Python wins if the same people touch the ML pipeline |
| Database | **PostgreSQL** + PostGIS + row-level security | One database does relational, geo, JSON, and full-text. Do not add a second one yet. |
| Object storage | S3-compatible (AWS S3 or local equivalent) | Images and content packs |
| Cache / queue | **Redis** first; a real broker at stage 2 | Do not start with Kafka |
| Institutional dashboard | **Next.js + TypeScript** | Read-heavy, SEO-irrelevant, fine as a SPA |
| SMS/USSD | Local aggregator gateway + a stateless session service | Sessions in Redis with a short TTL |
| Infra | Docker, one managed Postgres, staged environments | Kubernetes is not a stage-0 problem |
| Observability | Structured logs + Sentry + a metrics dashboard from week one | You cannot debug a field failure from a screenshot |

---

## 12. Step-by-step build guideline

### Phase 0 — Decide and prove (1 week)
Runs in parallel with the hackathon work already planned.

1. Settle the four open questions in section 15. They change scope, not just detail.
2. Stand up the repo, environments, CI, and error reporting. Empty but working beats full and unmonitored.
3. Run the Teachable Machine demo from the training plan — proof the classification path works end to end.
4. Freeze the API contract for **case creation and evidence submission**. Everything else can change later; this one is expensive to change.
5. **Freeze the inference contract too** (section 7A) — the shape inference returns, so everything above it is built against the interface and the trained model drops in later. Ship a placeholder model behind it that returns that exact shape.
6. Write the first content pack schema by hand, for one crop and four diseases. Doing this early is what stops disease data leaking into code.

**Exit:** a device can send a case to a server and get a stub diagnosis back, through the same inference contract the trained model will later implement.

### Phase 1 — The core loop, offline (3–4 weeks)
The narrowest path from "my crop is sick" to "here is what to do."

1. Local database, outbox, and sync worker. Build sync **before** features, not after. Retrofitting offline is the most expensive mistake available here.
2. Guided capture with on-device quality checks (blur, darkness, subject distance). Reject and re-request before an image enters a case.
3. On-device inference **behind the frozen contract** — ranked list, confidence, abstention. The placeholder model implements it now; the trained model implements the same contract later, with no change above it.
4. Content pack loading, including audio playback on every screen.
5. Result screen: ranked diagnosis, what the system saw, what it ruled out, treatment plan, action window, cost.
6. Case saved locally, syncing when possible.

**Exit:** a full diagnosis works in aeroplane mode on a cheap handset.

### Phase 2 — Evidence engine and the human backstop (3 weeks)
1. Multi-image loop: the engine requests the next most useful shot, capped at three additional asks, stoppable at any point, confidence shown rather than step counters.
2. Incidence sampling across several plants.
3. Abstention → escalation ladder: field worker, DAE office, call centre. Directory with last-verified dates and a one-tap "this number is wrong."
4. Voice note capture — attached and routed to a person, never transcribed for diagnosis.
5. Field worker console: roster, assisted diagnosis attributed to the farmer, override, review queue.

**Exit:** every case the model cannot handle reaches a named human, and the override is captured as data.

### Phase 3 — Loops that make it improve (2–3 weeks)
1. Field records created implicitly from the first diagnosis. No add-field screen in the farmer app.
2. Multi-profile per device, with per-profile consent and per-profile reminders.
3. Follow-up scheduling and outcome capture — resolved, improving, no change, worse.
4. Aggregation jobs and the first rollups.
5. Outbreak detection rules and nearby alerts, targeted by crop and stage so they do not become noise.

**Exit:** the system produces a learning signal and a reason to open the app when nothing is wrong.

### Phase 4 — Reach and the institutional layer (3 weeks)
1. SMS/USSD flow as its own linear product — six inbound messages maximum, first result useful alone.
2. Institutional dashboard: overview, disease trends, model performance, outcomes.
3. Exports and the first partner API.
4. Coming Soon states with demand-signal capture — labelled clearly, never with placeholder numbers.

### Phase 5 — Harden and release (2 weeks)
1. Low-end device testing on real handsets, not emulators. Buy three cheap phones.
2. Battery, storage, and data-usage measurement under a week of realistic use.
3. Play Store compliance: data safety form, permissions justification, privacy policy in Bangla and English.
4. Staged rollout, rollback rehearsal, on-call rota for pilot weeks.

---

## 13. Step-by-step work process

### Team shape
Smallest team that can actually ship this: one product/design lead, two Android engineers, one backend engineer, one ML engineer (part-time after Phase 1), one agronomy reviewer (part-time, non-negotiable), one field ops lead from BRAC.

### The weekly rhythm
| When | What | Length |
| --- | --- | --- |
| Monday | Planning against the phase exit criteria, not against a task list | 45 min |
| Daily | Standup, written or standing, three lines each | 10 min |
| Wednesday | Design and content review — screens, audio, and treatment text together | 60 min |
| Thursday | Model review during active ML phases: gate metrics, override rate, weak classes | 30 min |
| Friday | Demo on a real cheap phone, in Bangla, with network off | 30 min |

That Friday rule catches more problems than any process document. If it cannot be demoed on the actual target device, it is not done.

### How work moves
1. **Every task starts from a user moment**, written in the farmer's or field worker's words. "The farmer photographs a goat" is a task. "Implement abstention handler" is a subtask of it.
2. **Design, content and audio arrive together.** A screen without its Bangla audio is not ready for build — it will get built silently English-first and stay that way.
3. **Branch per task, PR into `develop`, review by one other engineer.** Two approvals only for schema and sync changes.
4. **Definition of done:** works offline · has audio · has empty, loading, error and stale states · tested on the low-end phone · migration written and reversible · logged and observable.
5. **Weekly release to internal testing**, fortnightly to the pilot group during pilot, behind a feature flag.
6. **Every field observation becomes a written note** with the case ID. The pilot's value is these notes, not the case count.

### Environments
`local` → `staging` (seeded with real anonymised cases) → `pilot` (real farmers, tight monitoring) → `production`. Content packs and model versions promote independently of app builds, which is exactly the point of packs.

### What gets watched from day one
Crash rate on low-end devices · sync failure rate and outbox age · time from capture to result · abstention rate · field worker override rate · follow-up completion rate · content pack download success · median case size in MB.

That last one sounds trivial. It is the one that decides whether farmers keep the app installed.

---

## 14. What not to build yet

Marketplace, insurance or credit integration, yield prediction, satellite or drone analysis, multi-country configuration, real-time inference on the server for farmer traffic, microservices, Kubernetes, a second database, custom TTS at runtime, and open Bangla speech recognition.

Each of these has a real trigger in section 10 or in the product docs. None of them has one now.

---

## 15. Decisions needed in week one

1. **How many diagnoses per farmer per season do we actually expect?** Twenty and two thousand are different products, exactly as the tender doc says about Home. It changes sync design, storage budgets, and the aggregation cadence.
2. **Is the field worker console the same app or a separate build?** My recommendation is one codebase, role-gated, because the assisted-diagnosis flow is 80% shared. Decide before Phase 2 starts.
3. **Who owns the content and directory data, by name?** Both rot without a maintainer, and rotten directory data destroys trust faster than a wrong diagnosis.
4. **What is the abstention threshold policy, and who tunes it?** It sets the escalation volume, which sets the field worker workload, which BRAC has to staff.

---

*Written against the Fasol Doctor product definition (v2.0) and the AI training plan. The TenderSense documents in the same file describe a separate product and need their own architecture — the offline, on-device and audio constraints there are completely different.*
