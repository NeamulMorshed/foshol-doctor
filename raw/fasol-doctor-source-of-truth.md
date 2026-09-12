# Fasol Doctor — Source of Truth (SoT)

**Version:** 1.0
**Status:** Build specification. This document is authoritative.
**Audience:** AI coding agent + human reviewer.

---

## 0. How to use this document

This is the single source of truth for the Fasol Doctor MVP. If anything in this document conflicts with an earlier conversation, a mockup, or an assumption, **this document wins**.

**Rules for the implementing agent:**

1. Do not invent features not specified here. If something is ambiguous, implement the simplest version and list it under "Assumptions made" in your response.
2. Do not invent pesticide names, dosages, or treatment advice. All such values come from the content JSON, authored by a human and reviewed by an agronomist. Where sample content is needed, use the placeholder format in §6.6.
3. Do not invent Bangla strings. All user-facing Bangla is specified in §9 and §17. If a string is needed that is not specified, use the English key and flag it.
4. Every interactive element must have a visible label or icon. No hidden gestures anywhere in this app (no swipe, no long-press, no double-tap).
5. Build in the order given in §18.

---

## 1. Product definition

**Fasol Doctor** is an offline-first Bangla app that lets a Bangladeshi farmer identify a crop pest or disease in under two minutes and get actionable treatment guidance, without waiting for or travelling to a human agricultural expert.

**Primary user:** A smallholder farmer in Bangladesh. Assume: low or no literacy, low technical skill, an entry-level Android phone (2–3GB RAM, Android 9+), limited and intermittent mobile data, and a phone that may be shared.

**Design consequence of that user:** the app must be fully usable by someone who cannot read. Every screen speaks. Every choice is a picture. Nothing is hidden behind a gesture.

**The core mechanic** — and the thing that differentiates this from DAE's existing Krishoker Janala — is the **confirmation gate**: rather than matching against one reference photo per disease, the farmer confirms their plant against multiple photos of a single candidate disease, and must match at least 3 of 6 before the diagnosis unlocks. This raises accuracy, and every yes/no is a labelled training example for a future camera model.

---

## 2. Non-negotiable principles

These are product constraints, not preferences. Do not "optimise" them away.

| # | Principle | Implementation consequence |
|---|---|---|
| P1 | **Audio-first.** Assume the user cannot read. | Every screen has a speaker control. Every label has an associated audio file. |
| P2 | **No hidden gestures.** | Buttons only. No swipe-to-navigate, no long-press, no pull-to-refresh. |
| P3 | **Never dead-end the user.** | Every screen in the diagnosis funnel has an escape to the expert queue. Every queue submission is accepted even if incomplete. |
| P4 | **Offline is the default, not a fallback.** | The entire diagnosis funnel and tips library must work with zero network. Network is required only to submit and to update content. |
| P5 | **Non-chemical control is listed before chemical control.** Always. | Fixed ordering in the treatment screen. Not configurable. |
| P6 | **Active ingredient in advice, brand names only in the ad block.** | The `Problem` schema has no brand field. Brands appear solely in the commerce block (§9.S9), below the treatment, visually separated and labelled `বিজ্ঞাপন`. |
| P6b | **The advertiser never influences the diagnosis.** | Commerce is rendered *after* the diagnosis is resolved, keyed off the already-chosen `active_ingredient_en`. No advertiser data enters the matching logic in §10.1 or the gate in §10.2. |
| P7 | **Pre-harvest interval is mandatory.** | A chemical control entry without `pre_harvest_interval_days` and `source_citation` must fail content validation and not render. |
| P8 | **No accounts, no login, no OTP, no password.** | Phone number is collected as plain text at submission time only. |

---

## 3. Tech stack

| Concern | Choice | Notes |
|---|---|---|
| Framework | **React 18 + Vite** | TypeScript |
| Language | TypeScript, strict mode | |
| Routing | `react-router-dom` v6 | |
| Styling | **Tailwind CSS** | Design tokens in `tailwind.config.js` per §5 |
| State | React Context + `useReducer` for the diagnosis session. No Redux. | Session state is ephemeral; persisted state goes to IndexedDB. |
| Local persistence | **IndexedDB** via `idb` | Saved reports, favourite tips, pending submissions |
| Backend | **Supabase** | One table + one storage bucket. See §7. |
| Offline | **Vite PWA plugin** (`vite-plugin-pwa`), Workbox precache | See §11 |
| Icons | `lucide-react` | Used alongside photos, never instead of them |
| Image format | WebP, ≤1080px longest edge, ≤200KB | |
| Deployment | **Vercel**, static build (`vite build` → `dist`) | No serverless functions needed. Env vars via Vercel dashboard. |
| Android packaging | **Capacitor 6** — set up at scaffold time, step 2 | See §3.2. Not deferred. |
| Native plugins | `@capacitor/camera`, `@capacitor/share`, `@capacitor/filesystem`, `@capacitor/network`, `@capacitor/preferences` | Used through a platform abstraction layer (§3.2) so the web build still works |

### 3.1 Project structure

```
/public
  /content
    problems.json
    tips.json
    crops.json
    products.json        # commerce — brand listings
    dealers.json         # commerce — retail outlets
  /images
    /crops/            rice.webp, potato.webp, maize.webp
    /problems/         {problem_id}_{01..10}.webp
    /symptoms/         leaf.webp, stem.webp, fruit.webp, root.webp, whole.webp,
                       spots.webp, yellowing.webp, wilting.webp, holes.webp,
                       powdery.webp, rot.webp, insect.webp
    /tips/             {tip_id}.webp
  /audio
    /ui/               {string_key}.mp3
    /problems/         {problem_id}_{field}.mp3
    /tips/             {tip_id}.mp3

/src
  /app                 router, providers, layout shell
  /components          AudioButton, PhotoChoiceGrid, BigButton, ProgressDots,
                       EscapeHatch, HelpBlock, ShareCard
  /features
    /diagnosis         screens S2–S10, session reducer, matching logic
    /queue             screens F0–F5, IndexedDB queue, Supabase sync
    /commerce          S9 ad block, product + dealer lookup
    /tips              screens T1–T3, seasonal logic, favourites
    /saved             saved reports + favourites
  /lib
    audio.ts           global audio manager
    content.ts         content loading + validation
    db.ts              IndexedDB wrappers
    supabase.ts        client
    platform.ts        native/web abstraction (§3.2)
    analytics.ts       event logging
  /content-types       TypeScript types mirroring §6
```

### 3.2 Dual-target build (web + Android)

Both targets ship from one codebase, from day one.

| | Web (Vercel) | Android (Capacitor APK) |
|---|---|---|
| Purpose | Demo link, cross-device testing, judge/investor access | Production distribution — SHAREit, Bluetooth, SAAO-led installs, Play Store |
| Assets | Workbox precache (§11) | Bundled natively in the APK — no cache eviction risk |
| Camera | `<input type="file" capture>` fallback | `@capacitor/camera` |
| Share | `navigator.share` fallback | `@capacitor/share` |
| Queue blobs | IndexedDB | IndexedDB (unchanged) |

**Why this is not deferred:** the capture, share and network layers differ between targets. Building web-only and wrapping later means rewriting F1, F2 and §13. Standing Capacitor up at scaffold time also surfaces Android SDK / Gradle problems on day one, when they cost an hour instead of a night.

**Platform abstraction — required.** All native-capable calls go through `src/lib/platform.ts`:

```ts
export const isNative = Capacitor.isNativePlatform();
export async function takePhoto(): Promise<Blob>       // Camera plugin | file input
export async function shareFile(blob, text): Promise<void>  // Share plugin | navigator.share
export function onNetworkChange(cb): () => void        // Network plugin | online/offline events
```

Feature code never imports a Capacitor plugin directly.

**Config notes**
- `capacitor.config.ts`: `webDir: 'dist'`, `server.androidScheme: 'https'`
- Do **not** register the service worker when `isNative` — assets are already local. Guard the `registerSW()` call.
- Rebuild and install the APK at the end of every build step in §18. An APK that has not been installed on a real phone in three days is an unknown quantity.

---

## 4. Information architecture

```
S1  Home
├── S2  Select crop
│   └── S2b Growing location (field / homestead)
│       └── S3  Affected plant part
│           └── S4  Symptom appearance
│               └── S5  Candidate grid
│                   └── S6  Confirmation gate
│                       └── S7  Diagnosis result
│                           └── S8  Treatment  → S10 Save & share
├── F0  Send photo to expert  (also reachable from S3, S4, S5, S6)
│   └── F1 Photos → F2 Voice note → F3 Context (auto) → F4 Phone → F5 Confirmation
├── T1  Tips home
│   ├── T2 Category / crop listing
│   └── T3 Tip detail
└── SV1 Saved (reports + favourite tips)
```

---

## 5. Design system

### 5.1 Tokens

```js
// tailwind.config.js — theme.extend
colors: {
  brand:   { DEFAULT: '#1B7A3E', dark: '#145C2E', light: '#E8F5EC' },
  danger:  { DEFAULT: '#C62828', light: '#FDECEC' },
  confirm: { DEFAULT: '#2E7D32' },
  reject:  { DEFAULT: '#C62828' },
  soil:    { DEFAULT: '#6D4C41' },
  ink:     { DEFAULT: '#1A1A1A', muted: '#5A5A5A' },
  surface: { DEFAULT: '#FFFFFF', alt: '#F5F7F5' },
  ad:      { DEFAULT: '#FFF8E1', border: '#F0C000' }, // commerce block, Phase 2
}
```

### 5.2 Typography

- **Font:** Noto Sans Bengali, self-hosted in `/public/fonts` (woff2). **Do not load from Google Fonts CDN** — it breaks offline.
- Fallback stack: `'Noto Sans Bengali', 'Hind Siliguri', system-ui, sans-serif`

| Role | Size | Weight |
|---|---|---|
| Screen question | 26px | 700 |
| Button / choice label | 22px | 600 |
| Body | 18px | 400 |
| Body long-form (treatment) | 19px, line-height 1.8 | 400 |
| Caption / meta | 15px | 400 |

Never below 15px. Bengali conjuncts become unreadable at small sizes on low-DPI screens.

### 5.3 Interaction rules

- Minimum touch target **64×64px**. Primary action buttons **full-width, ≥72px tall**.
- Maximum **6 choices per screen**. If more are needed, paginate with visible arrow buttons.
- Every choice tile = **photo + Bangla label + speaker icon**. Never icon-only, never text-only.
- Every screen has a visible **back button** (top-left, labelled `← পিছনে`).
- Loading states: a spinner plus the Bangla word `অপেক্ষা করুন…`. Never a blank screen.
- Confirm/reject buttons use both **colour and icon** (green ✓ / red ✗). Colour alone is insufficient.

### 5.4 Layout

- Mobile-first, single column, max-width 480px centred.
- Choice grids: 2 columns on ≥360px, 1 column below.
- Sticky bottom action bar for the primary CTA on scrollable screens.

---

## 6. Content data model

Content is **static JSON in `/public/content`**, loaded at app start and cached by the service worker. There is no CMS in MVP.

### 6.1 `crops.json`

```ts
type Crop = {
  crop_id: string;          // "rice"
  name_bn: string;          // "ধান"
  name_en: string;
  image: string;            // "/images/crops/rice.webp"
  audio_name: string;       // "/audio/ui/crop_rice.mp3"
  pack_size_mb: number;
  active: boolean;
}
```

### 6.2 `problems.json`

```ts
type PlantPart = 'leaf' | 'stem' | 'fruit' | 'root' | 'whole';
type SymptomCategory = 'spots' | 'yellowing' | 'wilting' | 'holes'
                     | 'powdery' | 'rot' | 'insect';

type ChemicalControl = {
  active_ingredient_bn: string;
  active_ingredient_en: string;
  dose_per_shotangsho: string;     // field growers
  dose_per_bigha: string;          // field growers
  dose_per_16l_tank: string;       // field growers
  dose_per_litre: string;          // homestead growers
  pre_harvest_interval_days: number;   // REQUIRED
  source_citation: string;             // REQUIRED
};

type ConfirmationPhoto = {
  src: string;
  typicality_rank: number;   // 1 = most typical presentation. Display order.
  growth_stage: string;
  severity: 'early' | 'mid' | 'advanced';
  plant_part: PlantPart;
  caption_bn?: string;
  source: string;
  licence: string;
};

type Problem = {
  problem_id: string;              // "rice_blast"
  crop_id: string;
  name_bn: string;                 // "পাতা ঝলসানো রোগ"
  folk_names_bn: string[];
  name_en: string;
  scientific_name: string;
  type: 'disease' | 'pest' | 'deficiency' | 'abiotic';

  // --- matching ---
  plant_parts: PlantPart[];
  symptom_categories: SymptomCategory[];
  prevalence_rank: number;         // 1 = most common. Sort order in candidate grid.

  // --- media ---
  hero_photo: string;              // single best photo, used in candidate grid
  confirmation_photos: ConfirmationPhoto[];   // 6–10, ordered by typicality_rank

  // --- content ---
  description_bn: string;          // 2–3 plain sentences on cause
  spread_speed_bn: string;         // e.g. "৩-৫ দিনে পুরো ক্ষেতে ছড়াতে পারে"
  untreated_outcome_bn: string;
  immediate_actions_bn: string[];
  non_chemical_controls_bn: string[];
  chemical_controls: ChemicalControl[];
  safety_notes_bn: string[];

  // --- audio ---
  audio: {
    name: string;
    description: string;
    spread: string;
    immediate: string;
    non_chemical: string;
    chemical: string;
    safety: string;
  };

  // --- meta ---
  seasonality_months: number[];    // 1–12
  related_tip_ids: string[];
  reviewed_by: string;
  reviewed_date: string;           // ISO
  source_refs: string[];
};
```

### 6.3 `tips.json`

```ts
type TipCategory = 'seed' | 'soil' | 'water' | 'prevention'
                 | 'safe_spray' | 'harvest' | 'market' | 'homestead';

type Tip = {
  tip_id: string;
  headline_bn: string;
  body_bn: string;               // 2–4 plain sentences, ONE actionable idea
  image: string;
  audio: string;
  category: TipCategory;
  crop_ids: string[];            // [] = applies to all crops
  season_months: number[];       // 1–12; [] = year-round
  homestead_relevant: boolean;
  related_problem_ids: string[];
  source_ref: string;
  reviewed_by: string;
};
```

### 6.3b `products.json` and `dealers.json` — commerce layer

Commerce data is **keyed off `active_ingredient_en`**, never off `problem_id`. This is the firewall expressed in the schema: a product can only surface because a diagnosis already named an active ingredient.

```ts
type Product = {
  product_id: string;
  brand_name_bn: string;            // e.g. "<ব্র্যান্ড নাম>"
  brand_name_en: string;
  company_bn: string;
  active_ingredient_en: string;     // JOIN KEY — must match ChemicalControl.active_ingredient_en
  formulation: string;              // e.g. "SC", "WP", "EC"
  pack_sizes: { size: string; mrp_bdt: number }[];
  image: string;
  registration_no: string;          // REQUIRED — Pesticides Act 2018 registration
  is_sponsored: boolean;            // paid placement → sorts first, labelled
  data_status: 'sample' | 'verified';   // REQUIRED
};

type Dealer = {
  dealer_id: string;
  name_bn: string;
  upazila: string;
  district: string;
  phone: string;
  lat: number; lng: number;
  stocks_active_ingredients: string[];
  data_status: 'sample' | 'verified';
};
```

**Hard rules**
1. A product with no `registration_no` **never renders**. Unregistered pesticides are illegal to sell under the Pesticides Act 2018.
2. A product whose `active_ingredient_en` is not on any banned list entry renders; maintain `banned_ingredients.json` as a flat array and filter against it at load. A match suppresses the product **and** logs a validation error.
3. Products are **never** filtered to a single brand. If three registered brands share the active ingredient, all three render. Choice is the product.
4. `is_sponsored` affects **sort order only**, never inclusion or exclusion.

### 6.4 Content validation (run at app start, dev mode only)

Fail loudly in console if:
- Any `Problem` has fewer than 6 `confirmation_photos`
- Any `ChemicalControl` is missing `pre_harvest_interval_days` or `source_citation`
- Any referenced image or audio path does not resolve
- Any `related_tip_ids` / `related_problem_ids` points to a non-existent id
- Two problems in the same crop share a `prevalence_rank`
- Any `Product` is missing `registration_no` or `data_status`
- Any `Product.active_ingredient_en` matches no `ChemicalControl` in `problems.json` (orphan listing)
- Any `Product.active_ingredient_en` appears in `banned_ingredients.json`

### 6.5 Local (IndexedDB) stores

```ts
// store: 'saved_reports'
type SavedReport = {
  id: string;                 // uuid
  problem_id: string;
  crop_id: string;
  growing_location: 'field' | 'homestead';
  saved_at: string;
  followup_prompted: boolean;
  followup_worked: boolean | null;
};

// store: 'favourite_tips'  →  { tip_id: string, saved_at: string }

// store: 'pending_submissions'   (see §7.2)
// store: 'analytics_queue'       (see §15)
```

### 6.6 Sample content record (structure reference only)

Use this shape for stubs. **Treatment values are placeholders and must be replaced with agronomist-reviewed data before any release.**

```json
{
  "problem_id": "rice_blast",
  "crop_id": "rice",
  "name_bn": "পাতা ঝলসানো রোগ",
  "folk_names_bn": ["ব্লাস্ট"],
  "name_en": "Rice Blast",
  "scientific_name": "Magnaporthe oryzae",
  "type": "disease",
  "plant_parts": ["leaf", "stem", "whole"],
  "symptom_categories": ["spots", "wilting"],
  "prevalence_rank": 1,
  "hero_photo": "/images/problems/rice_blast_01.webp",
  "confirmation_photos": [
    { "src": "/images/problems/rice_blast_01.webp", "typicality_rank": 1,
      "growth_stage": "tillering", "severity": "mid", "plant_part": "leaf",
      "source": "PENDING", "licence": "PENDING" }
  ],
  "description_bn": "<২-৩ বাক্যে কারণ — কৃষিবিদ কর্তৃক লিখিত>",
  "spread_speed_bn": "<PENDING>",
  "untreated_outcome_bn": "<PENDING>",
  "immediate_actions_bn": ["<PENDING>"],
  "non_chemical_controls_bn": ["<PENDING>"],
  "chemical_controls": [
    {
      "active_ingredient_bn": "<PENDING — কৃষিবিদ অনুমোদিত>",
      "active_ingredient_en": "PENDING",
      "dose_per_shotangsho": "PENDING",
      "dose_per_bigha": "PENDING",
      "dose_per_16l_tank": "PENDING",
      "dose_per_litre": "PENDING",
      "pre_harvest_interval_days": 0,
      "source_citation": "PENDING — BRRI/BARI reference required"
    }
  ],
  "safety_notes_bn": ["<PENDING>"],
  "seasonality_months": [6, 7, 8, 9],
  "related_tip_ids": [],
  "reviewed_by": "PENDING",
  "reviewed_date": "",
  "source_refs": []
}
```

Any record with `"PENDING"` in a chemical control must render the treatment section with a visible notice (`এই তথ্য এখনো যাচাই করা হয়নি`) and must not render dose figures.

---

## 7. Backend — Supabase

### 7.1 Schema

```sql
create table public.submissions (
  id                uuid primary key default gen_random_uuid(),
  created_at        timestamptz not null default now(),

  -- farmer input
  phone             text not null,
  crop_id           text,
  growing_location  text check (growing_location in ('field','homestead')),
  plant_part        text,
  symptom_category  text,
  voice_note_path   text,
  photo_paths       text[] not null default '{}',

  -- auto-attached diagnostic context
  rejected_candidates jsonb not null default '[]'::jsonb,
  gate_responses      jsonb not null default '[]'::jsonb,
  district            text,
  upazila             text,
  app_version         text,

  -- workflow
  status            text not null default 'new'
                    check (status in ('new','in_review','answered','closed')),
  outbreak_group    text,          -- generated: crop_id|upazila|symptom_category
  answer_bn         text,
  answered_by       text,
  answered_at       timestamptz,
  resolved_problem_id text         -- feeds the gallery back-fill loop
);

create index on public.submissions (status, created_at desc);
create index on public.submissions (outbreak_group);

alter table public.submissions enable row level security;

-- Anonymous users may submit, and may never read.
create policy "anon can insert" on public.submissions
  for insert to anon with check (true);
```

Storage bucket: **`submission-media`**, private. Anonymous insert policy only. Path convention `{submission_uuid}/{photo_1|photo_2|photo_3|voice}.{ext}`.

**Do not build an admin panel.** Answers are written through Supabase Studio in MVP.

### 7.2 Submission payload from client

```ts
type PendingSubmission = {
  local_id: string;
  created_at: string;
  phone: string;
  crop_id: string | null;
  growing_location: 'field' | 'homestead' | null;
  plant_part: PlantPart | null;
  symptom_category: SymptomCategory | null;
  photos: Blob[];              // 1–3
  voice_note: Blob | null;
  rejected_candidates: string[];    // problem_ids
  gate_responses: { problem_id: string; photo_src: string; answer: boolean }[];
  district: string | null;
  upazila: string | null;
  attempts: number;
  status: 'pending' | 'uploading' | 'sent' | 'failed';
};
```

---

## 8. Routing

| Path | Screen |
|---|---|
| `/` | S1 Home |
| `/diagnose/crop` | S2 |
| `/diagnose/location` | S2b |
| `/diagnose/part` | S3 |
| `/diagnose/symptom` | S4 |
| `/diagnose/candidates` | S5 |
| `/diagnose/confirm/:problemId` | S6 |
| `/diagnose/result/:problemId` | S7 + S8 (single scrolling screen) |
| `/ask` | F0 → F5 (stepped, single route with internal step state) |
| `/tips` | T1 |
| `/tips/category/:categoryId` | T2 |
| `/tips/:tipId` | T3 |
| `/saved` | SV1 |

Direct navigation to a funnel route without session state redirects to `/diagnose/crop`.

---

## 9. Screen specifications

Every screen: back button top-left, screen-level speaker button top-right that reads the screen's question aloud.

### S1 — Home

**Content:** app logo, four full-width stacked buttons, each with an icon and Bangla label.

| Order | Label (bn) | Action |
|---|---|---|
| 1 | **আমার ফসলের সমস্যা খুঁজুন** | `/diagnose/crop` |
| 2 | **ছবি পাঠিয়ে সমাধান নিন** | `/ask` |
| 3 | **কৃষি টিপস** | `/tips` |
| 4 | **আমার সংরক্ষিত** | `/saved` |

Below the buttons: one rotating **এই সপ্তাহের টিপ** card, selected by current month (see §10.4).

Offline indicator: if `navigator.onLine === false`, show a small persistent chip `অফলাইনে চলছে` — reassuring, not an error.

If pending submissions exist, show a chip: `{n} টি পাঠানোর অপেক্ষায়`.

---

### S2 — Select crop

**Question:** `আপনি কোন ফসল চাষ করছেন?`
**Layout:** 2-column grid of crop tiles (photo + name_bn + speaker icon).
**On select:** set `session.crop_id` → `/diagnose/location`

---

### S2b — Growing location

**Question:** `আপনি কোথায় চাষ করছেন?`
**Options (2 large tiles):**
- `ক্ষেতে` → `growing_location = 'field'`
- `বাড়ির আঙিনায়` → `growing_location = 'homestead'`

**Why this matters (implementation):** this value changes (a) the third photo prompt in F1, (b) which dose units render in S8, and (c) tip filtering emphasis. It does **not** filter problems.

---

### S3 — Affected plant part

**Question:** `গাছের কোন অংশে সমস্যা?`
**Options (5 photo tiles, illustrated on the selected crop where possible):**

| Value | Label (bn) |
|---|---|
| `leaf` | পাতা |
| `stem` | কাণ্ড / ডগা |
| `fruit` | ফল / দানা / কন্দ |
| `root` | শিকড় |
| `whole` | পুরো গাছ |

**Escape hatch (bottom, full width, outlined):** `এর কোনোটাই নয় — ছবি পাঠান →` → `/ask`

---

### S4 — Symptom appearance

**Question:** `দেখতে কেমন লাগছে?`
**Options (7 photo tiles):**

| Value | Label (bn) |
|---|---|
| `spots` | দাগ |
| `yellowing` | হলুদ হয়ে যাচ্ছে |
| `wilting` | ঢলে পড়ছে |
| `holes` | কাটা / ছিদ্র |
| `powdery` | সাদা গুঁড়া |
| `rot` | পচে যাচ্ছে |
| `insect` | পোকা দেখা যাচ্ছে |

Escape hatch as S3.

---

### S5 — Candidate grid

**Question:** `এর মধ্যে কোনটির সাথে বেশি মিল?`

**Above the grid:** full-width button `🔊 সব শুনুন`. Tapping it plays each candidate's `audio.name` in sequence, highlighting the corresponding tile with a 4px brand-coloured ring while it speaks. Tapping it again stops.

**Grid:** 2 columns. Each tile:
- `hero_photo`, square, object-cover
- `name_bn` below, 2 lines max, ellipsis
- speaker icon top-right of the tile → plays `audio.name` only
- tapping anywhere else on the tile selects it

**Candidate count:** up to 8 (see §10.1 for matching logic).

**Escape hatch (always visible, bottom):** `এর কোনোটাই নয় — ছবি পাঠান →`

**On select:** → `/diagnose/confirm/:problemId`

---

### S6 — Confirmation gate

The centrepiece. Handle with care.

**Header:** problem `name_bn` + speaker icon
**Question (spoken on entry):** `আপনার গাছ কি এমন দেখাচ্ছে?`

**Body:** one `confirmation_photo` at a time, displayed large (full width, 4:3), ordered by `typicality_rank` ascending. Optional `caption_bn` below the photo.

**Progress:** dots at top — `●●○○○○`. Answered photos filled, current photo ringed.

**Actions:** two large side-by-side buttons, each ≥80px tall:
- Left: red `✗ না`
- Right: green `✓ হ্যাঁ`

Tapping either records the answer and advances to the next photo.

**Navigation:** visible `← আগের ছবি` / `পরের ছবি →` buttons below. Answers can be changed by going back. **No swipe gestures.**

**Gate logic:** see §10.2.

**On 3rd yes:** a sticky bottom bar appears with `রোগের বিস্তারিত দেখুন →`. The farmer may continue answering remaining photos (more data) or proceed immediately. Both paths are valid.

**On failure (all photos answered, yes count < 3):**
- Show: `মিল পাওয়া যায়নি। অন্য একটি মিলিয়ে দেখুন।`
- Add `problem_id` to `session.rejected_candidates`
- Return to S5 with this candidate removed from the grid
- **If this is the second failed candidate in the session:** route directly to `/ask` with all context attached, message: `চিন্তা করবেন না — ছবি পাঠান, কৃষিবিদ দেখে জানাবেন।`

**Escape hatch:** always available.

---

### S7 + S8 — Result & Treatment (single scrolling screen)

Sections in this exact order. Each section header has its own speaker button.

1. **Identification** — `name_bn`, folk names, `type` badge, hero photo
2. **এটি কী** — `description_bn`
3. **কত দ্রুত ছড়ায়** — `spread_speed_bn`, `untreated_outcome_bn`. Render in a bordered `danger.light` panel. This drives urgency and is the section farmers most want.
4. **আজই যা করবেন** — `immediate_actions_bn`, numbered. No purchase required.
5. **অ-রাসায়নিক নিয়ন্ত্রণ** — `non_chemical_controls_bn`. **Always rendered before section 6.**
6. **রাসায়নিক নিয়ন্ত্রণ (প্রয়োজনে)** — for each `ChemicalControl`:
   - `active_ingredient_bn` as the heading
   - **If `growing_location === 'field'`:** show `dose_per_shotangsho`, `dose_per_bigha`, `dose_per_16l_tank`
   - **If `growing_location === 'homestead'`:** show `dose_per_litre` only. Never show bigha figures to someone with ten plants.
   - Always show `pre_harvest_interval_days` in a bordered panel: `স্প্রে করার পর {n} দিন পর্যন্ত ফসল তুলবেন না।`
   - Footnote: `source_citation`
   - **If any required field is `PENDING` or 0:** suppress the entire chemical block and render `এই তথ্য এখনো যাচাই করা হয়নি।`
7. **নিরাপত্তা** — `safety_notes_bn`. For `homestead`, prepend a fixed emphasis line (§17).
8. **Help block** (§9.HB)
9. **Actions:** `রিপোর্ট সেভ করুন` · `শেয়ার করুন`
10. **সম্পর্কিত টিপস** — up to 2 tips from `related_tip_ids`

**Play-all control:** a persistent floating button `🔊 পুরোটা শুনুন` that plays all section audio in order, auto-scrolling to each section as it plays. This is the primary consumption path for a non-reading user.

---

### S9 — Commerce block (`বিজ্ঞাপন`)

**In scope.** Renders inside S7/S8, as section 8b — **after** the treatment and safety sections, **before** the help block.

**Firewall rules, enforced in code:**
- Renders only when the diagnosis has resolved and at least one `ChemicalControl` passed validation. If the chemical block was suppressed (`PENDING` data), the commerce block does not render either.
- Lookup key is `ChemicalControl.active_ingredient_en`. No other input.
- Nothing here feeds back into §10.1 or §10.2.

**Visual treatment — must be unmistakably separate from advice:**
- Full-width band in `ad.DEFAULT` with a 2px `ad.border` top rule
- Header pill, always visible: **`বিজ্ঞাপন`**
- Subtext under the header: `নিচের পণ্যগুলো বিজ্ঞাপনদাতাদের। কোনটি কিনবেন তা আপনার সিদ্ধান্ত।`
- Never uses `brand` green. Never styled like the treatment sections.

**Block A — `এই ওষুধ যেসব নামে পাওয়া যায়`**

For each matching `Product`:
- Brand name (bn), company, formulation
- `active_ingredient_en` restated in small type — reinforces that the *ingredient* is the advice
- Pack sizes with MRP in ৳
- `registration_no` in caption type
- If `is_sponsored`: a small `প্রচারিত` chip. Sponsored sorts first; nothing is excluded.
- Speaker icon reading brand + pack + price

Minimum two brands rendered where available. If only one registered product exists, show it with the note `এই মুহূর্তে একটি নিবন্ধিত পণ্য পাওয়া গেছে।`

**Block B — `কাছের দোকান`**

Dealers whose `stocks_active_ingredients` includes the ingredient, filtered by the user's `upazila` (from the session or last-known), sorted by distance where coordinates exist.
- Name, upazila, `tel:` call button
- No map in MVP
- Empty state: `আপনার এলাকার দোকানের তথ্য এখনো যোগ করা হয়নি।` — never an empty panel

**Block C — sample-data notice (required until a real partnership exists)**

If **any** rendered product or dealer has `data_status === 'sample'`, a persistent bordered notice sits at the top of the block:

`নমুনা তথ্য — প্রকৃত দাম ও দোকানের তথ্য পরে যুক্ত হবে।`

This is not optional. Shipping unmarked fabricated prices and dealer names is a credibility and legal problem, and saying it out loud in a pitch reads as rigour rather than weakness.

**Pitch note:** the investor-facing point is not that ads exist. It is that the *architecture* makes advice capture impossible — active-ingredient join key, all registered brands shown, sponsorship affects sort not inclusion, non-chemical control ranked above the whole commerce surface. Demo that by opening a diagnosis where the treatment is non-chemical only and showing the ad block correctly stays empty.

### S9b — Outbreak view (optional, `/insights`)

Cheap to build, and the stronger investor story. A single screen reading aggregated `outbreak_group` counts: crop × upazila × symptom over the last 30 days, as a sorted list with counts. No map, no charts library. Build only after §18 step 12.

---

### §9.HB — Help block (shared component)

Rendered at the bottom of S7/S8 and on F5.

```
আরও সাহায্য দরকার?
[ 📞 কল করুন: 01XXX-XXXXXX ]      সকাল ৯টা – সন্ধ্যা ৬টা
[ 📷 ছবি পাঠান বিশেষজ্ঞের কাছে ]
```

- Phone number from `VITE_HELPLINE_NUMBER` env var. Renders as `tel:` link.
- Hours are displayed on the button itself, so an unanswered evening call does not read as abandonment.
- Outside published hours, the call button remains tappable but shows a note: `এখন অফিস বন্ধ — ছবি পাঠান, কাল উত্তর পাবেন।`

---

### F0–F5 — Expert queue

Single route `/ask` with internal step state. A progress bar at top shows `ধাপ {n}/৪`.

**F0 — Intro.** Spoken: `ছবি তুলে পাঠান, আমাদের কৃষিবিদ দেখে উত্তর দেবেন।` One button: `শুরু করুন`.

**F1 — Photos.** Three prompts, one at a time, with a framing overlay and spoken instruction.

| # | Prompt (field) | Prompt (homestead) | Required |
|---|---|---|---|
| 1 | `আক্রান্ত পাতা/ফল — কাছ থেকে ছবি তুলুন` | same | **Yes** |
| 2 | `পুরো গাছের ছবি তুলুন` | same | Skippable |
| 3 | `পুরো ক্ষেতের ছবি তুলুন` | `আশেপাশের গাছগুলোর ছবি তুলুন` | Skippable |

- Skip button label: `এই ছবিটি বাদ দিন`. On skip, play: `ছবি কম হলে উত্তর দিতে বেশি সময় লাগতে পারে।`
- Photo 3 exists because the diagnostic signal is the **pattern across multiple plants**, not land area. A backyard grower with six plants still has that pattern.
- Client-side resize to ≤1080px / WebP / ≤300KB before storing.
- Blur check (Laplacian variance) may prompt a retry, but **must never block submission**.

**F2 — Voice note (optional).** Record up to 60s. Big record button with a visible timer and waveform. Skippable. No transcription.

**F3 — Context.** Not a screen. Auto-attached silently: crop, growing location, plant part, symptom, `rejected_candidates`, `gate_responses`, district/upazila, app version.

> The `rejected_candidates` field is the most diagnostically valuable data in the submission. "It is none of these five" narrows the problem sharply for whoever answers. Never omit it.

**F4 — Phone number.** Numeric keypad, 11 digits, Bangla label `আপনার মোবাইল নম্বর`. Validate `^01[3-9]\d{8}$`. No OTP, no account.

**F5 — Confirmation.**
- Big green check
- `আপনার ছবি পাঠানো হয়েছে।`
- **`আগামীকাল বিকেলের মধ্যে উত্তর পাবেন।`** — a specific promise, never "shortly"
- If offline: `ইন্টারনেট এলে নিজে থেকেই পাঠিয়ে দেবে।`
- Help block
- Button: `হোম-এ ফিরুন`

---

### T1 — Tips home

Three sections in order:

1. **এই মাসের টিপস** — filtered by current month (§10.4). Horizontal scroll of cards.
2. **আপনার ফসলের টিপস** — filtered to crops the user has diagnosed or viewed (from IndexedDB). Hidden if no history.
3. **সব টিপস** — category tiles (8 categories per §6.3).

### T2 — Category listing
Vertical list of tip cards for the chosen category.

### T3 — Tip detail
- Image, `headline_bn`, `body_bn`
- **Auto-play audio on open.** This is the one screen where audio autoplays; tips are consumed passively.
- `⭐ সংরক্ষণ করুন` toggle → IndexedDB `favourite_tips`
- `শেয়ার করুন` → generates a share card (§13)
- If `related_problem_ids` present: `সম্পর্কিত রোগ` links

### SV1 — Saved
Two tabs: `আমার রিপোর্ট` and `প্রিয় টিপস`. Fully offline. Reports show date, crop, problem name, and open S7/S8 for that problem.

---

## 10. Core logic

### 10.1 Candidate matching (S5)

```
input:  crop_id, plant_part, symptom_category
output: Problem[] (max 8)

1. pool = problems.filter(p => p.crop_id === crop_id)
2. exact = pool.filter(p =>
       p.plant_parts.includes(plant_part) &&
       p.symptom_categories.includes(symptom_category))
3. if exact.length >= 3:
       result = exact
   else:
       // relax the symptom filter, keep the plant part
       broad = pool.filter(p => p.plant_parts.includes(plant_part))
       result = dedupe([...exact, ...broad])
       set flag showBroadNotice = true
4. result = result
       .filter(p => !session.rejected_candidates.includes(p.problem_id))
       .sort((a,b) => a.prevalence_rank - b.prevalence_rank)
       .slice(0, 8)
5. if result.length === 0: redirect to /ask with context attached
```

When `showBroadNotice`, display above the grid: `হুবহু মিল পাওয়া যায়নি — কাছাকাছি সম্ভাবনাগুলো দেখুন।`

**Do not use fuzzy scoring, embeddings, or ML in MVP.** Deterministic filtering only. It is debuggable and the content author controls the outcome.

### 10.2 Confirmation gate (S6)

```
state: answers: { photo_src, answer: boolean }[]
       yesCount = answers.filter(a => a.answer).length

PASS  : yesCount >= 3           → unlock, enable navigation to result
FAIL  : all photos answered AND yesCount < 3
        → push problem_id to session.rejected_candidates
        → store answers in session.gate_responses
        → if session.rejected_candidates.length >= 2 → route to /ask
        → else route to /diagnose/candidates
```

- The threshold is **3**, and the photo set is **6–10**. Both are content-controlled; read the count from the array, do not hardcode 6.
- **Every answer is stored regardless of outcome.** `gate_responses` is the labelled dataset that trains the future camera model and identifies bad photos. Persist it on both pass and fail, and attach it to any subsequent submission.

### 10.3 Session state

```ts
type DiagnosisSession = {
  crop_id: string | null;
  growing_location: 'field' | 'homestead' | null;
  plant_part: PlantPart | null;
  symptom_category: SymptomCategory | null;
  rejected_candidates: string[];
  gate_responses: { problem_id: string; photo_src: string; answer: boolean }[];
  started_at: string;
};
```

Held in React Context, reset on returning to S1 or on completing a diagnosis. Survives in-app navigation; does not need to survive app restart.

### 10.4 Seasonal tip selection

```
currentMonth = new Date().getMonth() + 1
seasonal = tips.filter(t =>
    t.season_months.length === 0 || t.season_months.includes(currentMonth))
if user has crop history:
    seasonal.sort(by crop match first, then tip_id)
```

The "এই সপ্তাহের টিপ" on S1 is `seasonal[weekOfYear % seasonal.length]` — deterministic, changes weekly, no randomness.

### 10.5 Offline queue sync

```
Triggers: app start, window 'online' event, successful navigation, manual retry
For each pending submission (status 'pending' or 'failed', attempts < 5):
  1. set status 'uploading'
  2. upload photos + voice to storage bucket under {local_id}/
  3. insert row into submissions with returned paths
  4. on success → status 'sent', delete blobs from IndexedDB, keep a metadata stub
  5. on failure → status 'failed', attempts++, exponential backoff (30s, 2m, 10m, 1h)
```

Never delete a pending submission automatically. Never block the UI on sync.

---

## 11. Offline architecture

**Precache (Workbox, `vite-plugin-pwa`, `injectManifest` or `generateSW`):**
- App shell: all JS, CSS, fonts
- All content JSON
- All images under `/images`
- All audio under `/audio`

**Runtime caching:** none needed — everything is precached.

**Strategy:** `CacheFirst` for all assets. Content updates ship with a new service worker version; on activation, show a non-blocking toast `নতুন তথ্য এসেছে` with a reload button.

**Required to work with zero network:**
S1, S2, S2b, S3, S4, S5, S6, S7, S8, S10, T1, T2, T3, SV1, and F0–F5 up to and including queueing the submission locally.

**Requires network:** submission upload, content update.

**Known limitation to document in the app's About screen:** browser storage can be evicted under storage pressure. The Capacitor APK build (Phase 2) bundles assets natively and removes this risk. Use `navigator.storage.persist()` to request persistent storage on first run.

---

## 12. Audio system

- Single global `AudioManager` singleton. **Only one clip plays at a time**; starting a new clip stops the current one.
- Navigating away stops playback.
- Every speaker button has two visual states (idle / playing) and an accessible label.
- Audio files: MP3, mono, 64kbps, normalised. Target ≤40KB per UI string, ≤200KB per content section.
- Autoplay: **only** on T3 (tip detail) and on the spoken question when entering S6. Everywhere else audio is user-initiated.
- If an audio file is missing, the speaker button renders disabled rather than erroring.
- `playSequence(clips[], onEachStart)` supports S5's "সব শুনুন" and S7's "পুরোটা শুনুন".

---

## 13. Share card generation

Used by S10 and T3.

- Render a 1080×1080 PNG on a `<canvas>`: image, headline in Bangla, 1–2 lines of body, app name and download URL, brand colour band.
- Use the Web Share API (`navigator.share` with `files`) where available; otherwise download the PNG and copy a text caption to clipboard.
- Bengali text must be drawn with the loaded Noto Sans Bengali font — wait for `document.fonts.ready` before drawing.

This is the organic acquisition channel (imo, WhatsApp, Facebook krishi groups). Treat it as a feature, not a nicety.

---

## 14. User stories & acceptance criteria

### Epic A — Diagnose a problem

**A1.** *As a farmer who cannot read, I want every screen read aloud, so I can use the app without help.*
- Every screen has a speaker button in a consistent position.
- Every choice tile has its own speaker control.
- S5 offers "সব শুনুন" that reads all options in sequence with visual highlighting.
- S7/S8 offers "পুরোটা শুনুন" that reads the whole result with auto-scroll.

**A2.** *As a farmer, I want to narrow down my problem by answering simple visual questions, so I don't browse hundreds of pictures.*
- S3 and S4 each present ≤7 photo options.
- After both answers, S5 shows ≤8 candidates.
- If exact matches are fewer than 3, the symptom filter relaxes and a notice is shown.
- If zero candidates result, the user is routed to `/ask`, never to an empty screen.

**A3.** *As a farmer, I want to confirm my identification against several pictures, so I'm not acting on a wrong guess.*
- S6 shows one photo at a time from `confirmation_photos`, ordered by `typicality_rank`.
- Yes/No buttons are ≥80px tall and use both colour and icon.
- The result unlocks at 3 "yes" answers and not before.
- The user can navigate back and change an answer using visible buttons.
- On fewer than 3 yeses after all photos, the candidate is removed and the user returns to S5.
- After two failed candidates, the user is routed to `/ask` with all context attached.
- All answers are persisted whether the gate passes or fails.

**A4.** *As a farmer, I want to know what to do today without buying anything, before I'm told about chemicals.*
- "আজই যা করবেন" and "অ-রাসায়নিক নিয়ন্ত্রণ" always render above "রাসায়নিক নিয়ন্ত্রণ".
- Ordering is fixed in code and not data-driven.

**A5.** *As a backyard grower, I want doses I can actually use.*
- When `growing_location === 'homestead'`, only `dose_per_litre` renders.
- When `growing_location === 'field'`, shotangsho / bigha / 16L tank render.
- Pre-harvest interval renders in both cases, emphasised for homestead.

**A6.** *As a farmer, I want to save the result and look at it later without internet.*
- "রিপোর্ট সেভ করুন" writes to IndexedDB.
- SV1 lists saved reports and opens them fully offline.

### Epic B — Ask an expert

**B1.** *As a farmer whose problem isn't in the gallery, I want to send photos and get a human answer.*
- An escape hatch is present on S3, S4, S5 and S6, and as button 2 on S1.
- Photo 1 is required; photos 2 and 3 are skippable with a spoken warning.
- Photo 3's prompt changes based on growing location.
- Submission succeeds with a single photo.

**B2.** *As a farmer with no signal, I want my submission to send itself later.*
- Submissions queue in IndexedDB when offline, with photos stored as blobs.
- F5 states the offline behaviour explicitly.
- Sync retries on `online` event and app start, with backoff, up to 5 attempts.
- S1 shows a pending-count chip.
- No submission is ever silently dropped.

**B3.** *As the operator, I want enough context to answer without a phone call.*
- Every submission carries crop, location, plant part, symptom, rejected candidates, gate responses, district and timestamp.
- `outbreak_group` is set to `crop_id|upazila|symptom_category` so identical cases can be answered in bulk.

**B4.** *As a farmer, I want a clear promise about when I'll hear back.*
- F5 states a specific time, never "shortly".
- Help block with a real phone number and stated hours appears on F5 and S7/S8.

### Epic C — Learn

**C1.** *As a farmer, I want advice relevant to this month.*
- T1's first section filters tips by the current calendar month.
- S1 shows one deterministic weekly tip.

**C2.** *As a farmer, I want to keep tips I like.*
- T3 has a favourite toggle persisting to IndexedDB.
- SV1 lists favourites and opens them offline.

**C3.** *As a farmer, I want to send a useful tip to my neighbour.*
- T3 generates a 1080×1080 share card with Bangla text correctly rendered and the app's download link.

### Epic D — Trust & safety

**D1.** *As a user, I must never be shown unverified chemical dosage.*
- Any `ChemicalControl` with `PENDING` values or `pre_harvest_interval_days === 0` suppresses the entire chemical block and shows `এই তথ্য এখনো যাচাই করা হয়নি।`
- Content validation logs a console error in dev for any such record.

**D2.** *As a user, I must always be able to reach a human.*
- Help block on S7/S8 and F5.
- Escape hatch on every funnel screen.

### Epic E — Commerce

**E1.** *As a farmer, I want to know which products contain the medicine I was told to use, and what they cost.*
- The block renders only after a diagnosis with a validated chemical control.
- All registered products matching `active_ingredient_en` render, not a subset.
- Each shows brand, company, formulation, pack sizes with MRP, and registration number.

**E2.** *As a farmer, I must be able to tell advice from advertising at a glance.*
- The block sits below treatment and safety, in `ad` colours, under a visible `বিজ্ঞাপন` header.
- It never uses brand green and is never styled like a treatment section.
- Sponsored items carry a `প্রচারিত` chip.

**E3.** *As a farmer, I want to find a nearby shop that stocks it.*
- Dealers filter by stocked active ingredient and the user's upazila.
- Each has a working `tel:` button.
- Empty state renders a Bangla message, never a blank panel.

**E4.** *As the operator, I must not be able to corrupt the advice by selling placement.*
- Commerce lookup is keyed on `active_ingredient_en` only.
- `is_sponsored` changes sort order and nothing else.
- No product, dealer or sponsorship field is readable from the matching logic (§10.1) or the gate (§10.2). Verify by grep: `features/commerce` is never imported from `features/diagnosis`.
- A diagnosis whose chemical control is suppressed renders no commerce block.

**E5.** *As a user, I must never be shown fabricated prices as if they were real.*
- Any rendered product or dealer with `data_status === 'sample'` triggers the sample-data notice.
- Any product without `registration_no` does not render at all.
- Any product on the banned-ingredient list does not render and logs a validation error.

---

## 15. Analytics events

Queue locally in IndexedDB, flush with submissions. No third-party SDK in MVP.

| Event | Payload |
|---|---|
| `funnel_start` | crop_id |
| `location_selected` | growing_location |
| `part_selected` | plant_part |
| `symptom_selected` | symptom_category, candidate_count, broad_notice_shown |
| `candidate_selected` | problem_id, position_in_grid |
| `gate_answer` | problem_id, photo_src, answer |
| `gate_passed` | problem_id, yes_count, total_answered |
| `gate_failed` | problem_id, yes_count |
| `diagnosis_viewed` | problem_id |
| `treatment_section_played` | problem_id, section |
| `report_saved` | problem_id |
| `escape_hatch_used` | from_screen |
| `submission_queued` | photo_count, has_voice |
| `submission_sent` | local_id, attempts |
| `tip_viewed` / `tip_favourited` / `tip_shared` | tip_id |
| `helpline_tapped` | from_screen |
| `commerce_block_viewed` | problem_id, active_ingredient_en, product_count |
| `product_impression` | product_id, position, is_sponsored |
| `product_tapped` | product_id, is_sponsored |
| `dealer_call_tapped` | dealer_id, upazila |

`gate_answer` is the most valuable event in the system. It is the labelled training data and it identifies which photos consistently fail — those are the ones to replace.

---

## 16. Edge cases & error states

| Case | Behaviour |
|---|---|
| No candidates after filtering | Route to `/ask`, never show an empty grid |
| Only 1–2 candidates | Show them, plus the escape hatch, plus broad notice |
| All candidates rejected | Route to `/ask` |
| Camera permission denied | Bangla explanation + button to pick from gallery instead |
| Microphone denied at F2 | Skip voice silently, continue |
| Storage full on queueing | `ফোনের জায়গা কম — পুরনো ছবি মুছে আবার চেষ্টা করুন`, do not lose the text fields |
| Supabase unreachable | Queue locally, no error shown to the farmer |
| Invalid phone number | Inline Bangla error, keep the entered digits |
| Audio file missing | Speaker button disabled, no crash |
| Content JSON fails to load | Full-screen Bangla error with retry; never a blank white screen |
| Direct URL to a funnel screen without session | Redirect to `/diagnose/crop` |
| App opened after long inactivity | Session reset, saved reports and favourites intact |
| Device date wrong (affects seasonal tips) | Fall back to showing all tips, no crash |

---

## 17. Fixed Bangla strings

```
nav.back                = পিছনে
common.wait             = অপেক্ষা করুন…
common.offline          = অফলাইনে চলছে
common.retry            = আবার চেষ্টা করুন
common.skip             = এই ছবিটি বাদ দিন
common.listen_all       = সব শুনুন
common.listen_full      = পুরোটা শুনুন
common.save_report      = রিপোর্ট সেভ করুন
common.share            = শেয়ার করুন
common.home             = হোম-এ ফিরুন

home.b1                 = আমার ফসলের সমস্যা খুঁজুন
home.b2                 = ছবি পাঠিয়ে সমাধান নিন
home.b3                 = কৃষি টিপস
home.b4                 = আমার সংরক্ষিত
home.weekly_tip         = এই সপ্তাহের টিপ
home.pending            = {n} টি পাঠানোর অপেক্ষায়

q.crop                  = আপনি কোন ফসল চাষ করছেন?
q.location              = আপনি কোথায় চাষ করছেন?
q.part                  = গাছের কোন অংশে সমস্যা?
q.symptom               = দেখতে কেমন লাগছে?
q.candidates            = এর মধ্যে কোনটির সাথে বেশি মিল?
q.confirm               = আপনার গাছ কি এমন দেখাচ্ছে?

opt.field               = ক্ষেতে
opt.homestead           = বাড়ির আঙিনায়
opt.yes                 = হ্যাঁ
opt.no                  = না

escape.label            = এর কোনোটাই নয় — ছবি পাঠান
candidates.broad        = হুবহু মিল পাওয়া যায়নি — কাছাকাছি সম্ভাবনাগুলো দেখুন।
gate.prev               = আগের ছবি
gate.next               = পরের ছবি
gate.unlock             = রোগের বিস্তারিত দেখুন
gate.fail               = মিল পাওয়া যায়নি। অন্য একটি মিলিয়ে দেখুন।
gate.fail_final         = চিন্তা করবেন না — ছবি পাঠান, কৃষিবিদ দেখে জানাবেন।

sec.what                = এটি কী
sec.spread              = কত দ্রুত ছড়ায়
sec.immediate           = আজই যা করবেন
sec.nonchem             = অ-রাসায়নিক নিয়ন্ত্রণ
sec.chem                = রাসায়নিক নিয়ন্ত্রণ (প্রয়োজনে)
sec.safety              = নিরাপত্তা
sec.related_tips        = সম্পর্কিত টিপস
chem.unverified         = এই তথ্য এখনো যাচাই করা হয়নি।
chem.phi                = স্প্রে করার পর {n} দিন পর্যন্ত ফসল তুলবেন না।
safety.homestead        = নিজের বাড়ির ফসল — স্প্রে করার পর নির্ধারিত দিন না পেরোলে খাবেন না।

help.title              = আরও সাহায্য দরকার?
help.call               = কল করুন
help.hours              = সকাল ৯টা – সন্ধ্যা ৬টা
help.closed             = এখন অফিস বন্ধ — ছবি পাঠান, কাল উত্তর পাবেন।
help.send_photo         = ছবি পাঠান বিশেষজ্ঞের কাছে

ask.intro               = ছবি তুলে পাঠান, আমাদের কৃষিবিদ দেখে উত্তর দেবেন।
ask.start               = শুরু করুন
ask.photo1              = আক্রান্ত পাতা/ফল — কাছ থেকে ছবি তুলুন
ask.photo2              = পুরো গাছের ছবি তুলুন
ask.photo3_field        = পুরো ক্ষেতের ছবি তুলুন
ask.photo3_homestead    = আশেপাশের গাছগুলোর ছবি তুলুন
ask.skip_warn           = ছবি কম হলে উত্তর দিতে বেশি সময় লাগতে পারে।
ask.voice               = চাইলে মুখে বলে বুঝিয়ে দিন
ask.phone               = আপনার মোবাইল নম্বর
ask.phone_invalid       = সঠিক মোবাইল নম্বর দিন
ask.sent                = আপনার ছবি পাঠানো হয়েছে।
ask.promise             = আগামীকাল বিকেলের মধ্যে উত্তর পাবেন।
ask.offline_note        = ইন্টারনেট এলে নিজে থেকেই পাঠিয়ে দেবে।

tips.this_month         = এই মাসের টিপস
tips.your_crops         = আপনার ফসলের টিপস
tips.all                = সব টিপস
tips.save               = সংরক্ষণ করুন
saved.reports           = আমার রিপোর্ট
saved.tips              = প্রিয় টিপস
```

---

## 18. Build order

Build and verify in this sequence. Do not start a step before the previous one runs.

1. **Scaffold** — Vite + React + TS + Tailwind + router + design tokens + Bangla font self-hosted. Render a styled S1 with dead buttons. Deploy to Vercel.
2. **Capacitor + platform layer** — add Capacitor 6, Android target, the four plugins, and `src/lib/platform.ts` per §3.2. **Build and install the APK on a real phone before writing any feature code.** If Gradle breaks, it breaks now, not on the last night.
3. **Content pipeline** — TS types from §6, JSON loader, dev-mode validation, 2 crops × 4 stub problems + 10 stub tips.
4. **Funnel S2 → S5** — session context, matching logic (§10.1), candidate grid with speaker icons and "সব শুনুন".
5. **Confirmation gate S6** — full logic per §10.2 including both failure paths. Verify with a deliberately failing candidate.
6. **Result S7/S8** — all sections in fixed order, homestead/field dose switching, PENDING suppression, help block.
7. **Audio system** — global manager, all speaker buttons, sequence playback.
8. **Expert queue F0–F5** — uses `platform.takePhoto()`, not a raw file input — capture, resize, IndexedDB queue, Supabase upload, retry with backoff.
9. **Commerce block S9** (§9.S9) — products, dealers, firewall checks, sample-data notice.
10. **Tips T1–T3** — seasonal filter, categories, favourites.
11. **Saved SV1**.
12. **Share cards** (§13) — via `platform.shareFile()`.
13. **PWA / offline** (§11) — web target only; guard SW registration when `isNative`. Verify both targets in airplane mode on a real phone.
14. **Analytics** (§15).
15. **Outbreak view** (§9.S9b) — optional.

**At the end of every step:** `npm run build`, push to Vercel, `npx cap sync android`, rebuild and install the APK. Both targets stay green throughout.

---

## 19. Acceptance checklist

Ship only when every line passes, tested on a real entry-level Android phone.

- [ ] Airplane mode: full funnel from S1 to S8 completes
- [ ] Airplane mode: tips browse, favourite and saved reports all work
- [ ] Airplane mode: a submission queues and shows a pending chip
- [ ] Reconnecting: queued submission uploads and the row appears in Supabase with photos
- [ ] Every screen has a working speaker button
- [ ] "সব শুনুন" on S5 plays every candidate name with visual highlighting
- [ ] "পুরোটা শুনুন" on S7/S8 plays all sections with auto-scroll
- [ ] Gate unlocks at exactly 3 yeses, not before
- [ ] Gate failure removes the candidate and returns to S5
- [ ] Two gate failures route to `/ask` with context attached
- [ ] `rejected_candidates` and `gate_responses` appear on the Supabase row
- [ ] Non-chemical control always renders above chemical control
- [ ] Homestead selection shows per-litre doses only; field shows bigha/shotangsho/tank
- [ ] A record with PENDING chemical data shows the unverified notice and no dose figures
- [ ] Pre-harvest interval renders for every chemical control shown
- [ ] Escape hatch present and working on S3, S4, S5, S6
- [ ] Submission succeeds with only one photo
- [ ] Photo 3 prompt text changes with growing location
- [ ] No swipe, long-press, or double-tap is required anywhere
- [ ] All touch targets ≥64px
- [ ] No text below 15px
- [ ] Bangla renders correctly in the generated share card PNG
- [ ] No blank white screen in any error state
- [ ] `navigator.storage.persist()` requested on first run
- [ ] No pesticide brand name appears anywhere outside the `বিজ্ঞাপন` block
- [ ] Commerce block renders below treatment and safety, above the help block
- [ ] Commerce block does not render when the chemical control is suppressed
- [ ] All registered brands for the active ingredient render, not just sponsored ones
- [ ] A sponsored product sorts first and is chipped `প্রচারিত`
- [ ] A product without `registration_no` does not render
- [ ] Sample-data notice shows whenever any rendered item is `data_status: 'sample'`
- [ ] Dealer empty state renders a Bangla message, not a blank panel
- [ ] `features/diagnosis` contains no import from `features/commerce`
- [ ] APK installs and runs the full offline funnel on a real entry-level Android phone
- [ ] Web build on Vercel runs the full offline funnel after one warm load
- [ ] Camera and share work through `platform.ts` on both targets

---

## 20. Explicitly out of scope

Do not build these. Do not scaffold them "for later".

- Outbreak map with geographic rendering (the list view in §9.S9b is the MVP form)
- Camera-based AI diagnosis
- Bangla voice input / speech recognition
- SMS delivery of answers
- User accounts, login, profiles, settings
- In-app admin panel (use Supabase Studio)
- Real payment, order placement, or checkout — the commerce block links out and calls, it never transacts
- Live price feeds or dealer inventory APIs
- Multi-language support (Bangla only)
- Crops beyond the three defined in `crops.json`
- Weather, market prices, livestock, fisheries
