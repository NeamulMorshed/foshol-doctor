# Amendment 04 — The Gallery tab (rev 1)

- Status: **approved** (2026-09-12), with the review's fixes. The owner approved in conversation, together with `phase-2a-plan.md`.
- Amends:
  - `plan.md` §2.1: the navigation row ("Home · Khata · Diagnose · Help · Me") and row 19 (history);
  - deviates from IA §3.1, slot 2. The IA stays as written (`raw/` is immutable); reconciliation C19 records the change;
  - amendment-03 §3.1 ("Diagnose, with every input (photo, gallery, match a picture, …)") and decision D3 (photos from the phone's gallery);
  - `docs/ux/reconciliation.md` rows 8c, 9, 21 and 32, and decision C9.
- Tier: MewKing. amendment-03 §8 makes navigation changes MewKing.

## 1. What the owner asked for

The owner, 2026-09-12, on the second tab:

> *"The gallery will only contain pictures of crop diseases, and the user will view them one by one by tapping the Next and Previous buttons to compare them with the disease on their own field crops. As they navigate through, they will mark the images that match their crop's disease. Once 3 matching images are marked, a 'View Disease' button will dynamically become enabled. Tapping this button will take the user to the disease details page for their crop, and below the description on that page, a contact number will be provided to speak with a field worker."*

Then, answering the follow-up questions:

> *"1. the gallery page will be replace by Khata page. change the Khata Lebel to gallery. that will be a gallery page. 2. when a user selects the 3photos from gallery, the app will ditect the similar disease as photo. and then the treatmean or view disease button will be open and it navigates to a details page. you can collect some online random photos for now to develop this page. this will be a different page. 3.always call center number, but we will change the number later. for now it will be a placeholder"*

## 2. What changes

1. **Slot 2 becomes গ্যালারি (Gallery).** It gets a photo-album icon and is spoken "গ্যালারি". The other four slots don't change.
2. **The Gallery holds only crop-disease photos**, and they ship in the content pack:
   - one photo fills the screen at a time, with **Previous** and **Next** buttons;
   - the farmer marks each photo that looks like their crop, and a second tap takes the mark back;
   - three filled circles show how many photos are marked;
   - after **3 marks**, "রোগটি দেখুন" (View Disease) enables, and the app says so.
3. **The app works out the disease from the marked photos.** Each pack photo belongs to exactly one problem, so the problem with the most marks is the answer. When two or more problems share the most marks, a chooser asks "কোনটার সাথে আপনার ফসল বেশি মেলে?" and lists only those problems. Nothing is guessed.
4. **The disease details page is a new page**, separate from the result screen. From top to bottom:
   1. the disease's name and one of its photos;
   2. an honest line: it was matched by pictures, and a leaf photo checks it;
   3. the description;
   4. **directly below the description, the call-centre number**, written in Bangla digits, with a call button;
   5. the typical signs;
   6. what the farmer can do now: the treatment's **free steps only**, plus "ask the call centre whether medicine is needed";
   7. a "take a leaf photo" button that opens the camera.
5. **The number is the pack's `call_centre`.** It's the same field Help dials, and for now it's a placeholder until A9 confirms the real number. Changing it is a pack release, not an app release. The details page dials it directly, never through the escalation ladder that Phase 2c builds (phase-2a P2a-13).
6. **Khata (history) moves under আমি (Me)** as "আমার খাতা". It's still built in Phase 3 (PRD #19, unchanged in scope). Until then, Me opens Khata's labelled coming-soon card.
7. **Picking a photo from the phone's own gallery is withdrawn** (amendment-03 D3, reconciliation C9). After this change only one thing in the app is called গ্যালারি. The camera stays, and so does the describe path for farmers who can't take a photo.
8. **The prototype's "দেখে মিলিয়ে নিন" grid** (reconciliation row 9, `captureMatch`) is replaced by the Gallery tab. The describe path (row 11, PRD #12) stays in Diagnose and is built in Phase 2b.

## 3. What stays true

- **Offline.** The photos, the copy and the number are in the pack, so the Gallery and the details page need no network. Calls use the phone network.
- **Honest.** A Gallery match isn't a diagnosis:
  - it opens no case, writes no event and shows no confidence picture;
  - the details page says the disease was matched by pictures and offers the photo diagnosis;
  - chemical steps appear only inside a case, where they're gated behind the field worker (PRD §10.8).
- **Voice.** Every line on both pages is spoken, and each photo has a TalkBack label. The number itself is shown but not yet spoken, because the pack has no digit clips; Phase 3.5 records them.
- **The accessibility floors and the definition of done** (reconciliation §4) apply to both new pages.

## 4. Photos for development

- **Openly licensed web photos**, per the owner's "collect some online random photos for now":
  - Wikimedia Commons (Bugwood.org and JIRCAS, CC BY 2.0 and 3.0 US);
  - the UCI "Rice Leaf Diseases" dataset (CC BY 4.0).
- **Nine photos:** four of bacterial leaf blight, four of brown spot and one of tungro. That's every openly licensed tungro photo found. Each is resized to 960 px or less and kept under 200 KB.
- **Marked `web-placeholder`** in the pack's new `images.lock`, with author, licence and source URL, and credited in `images/CREDITS.md`.
- **`prod` builds refuse them**, as they refuse text-to-speech placeholders. Real photos come from the A2 photo collection with agronomist labels before any farmer build. Like recorded audio, they go to object storage, keyed by sha256. A `prod` pack also needs at least 3 photos for every disease in the Gallery, so 3 marks can reach each one (phase-2a P2a-12); with one tungro photo, the development pack reaches tungro only through the chooser.
- **Attribution** is in `images.lock`, `images/CREDITS.md` and each photo's `credit` in the built pack. Builds carrying placeholders stay internal (dev and staging). No screen shows the credits; that's needed only if a placeholder ever leaves the team.

## 5. Contract changes (additive, content-pack v1)

- **`problem.schema.json`** gains two optional fields:
  - `description_key`, the details page's paragraph;
  - `gallery_keys`, that problem's photos.
- **New `images-lock.schema.json`** for `images.lock`: key → sha256, source (`web-placeholder` | `photo`), file, credit, licence, url.
- **The built pack stays format 1.** Each problem gains a `gallery` list of `{key, file, credit, licence}`, and `images/<sha256>.jpg` files sit beside `audio/`.

## 6. Decisions

| # | Decision |
| --- | --- |
| G1 | Slot 2 is the Gallery; Khata moves under Me, still Phase 3 |
| G2 | Gallery photos are pack content, one problem per photo |
| G3 | 3 marks enable View Disease; most marks wins; a tie asks the farmer among the tied problems |
| G4 | A Gallery match opens no case and shows no confidence picture; the details page says it was matched by pictures |
| G5 | The details page shows free steps only, and the call-centre number directly below the description |
| G6 | Picking from the phone's own photo gallery is withdrawn |
| G7 | Development photos are openly licensed web photos, marked `web-placeholder`; `prod` refuses them |

## 7. Consequences

- **PRD §21** names the nav "Home · Khata · Diagnose · Help · Me". This amendment proposes PRD amendment #8: slot 2 becomes the Gallery, and Khata moves under Me.
- **The reconciliation doc** is updated when Phase 2a finishes (rows 8c, 9, 21, 32, two new rows, and C19). The IA isn't edited: it lives in `raw/`, which is immutable, so C19 records where the app deviates from IA §3.1.
- **Phase 2 splits in three**, as Phase 1 split in two. 2a isn't in `plan.md` §12's Phase 2: it runs in weeks 1–3 on Phase 1's lead, alongside the Phase 1 exit, and mustn't delay that exit. 2b and 2c keep amendment-03 §4's weeks 4–7 and the week-7 checkpoint:
  - **2a:** the Gallery and the disease details page, now;
  - **2b:** the honesty layer and the outcome loop on the phone: evidence loop, incidence, unsure and out-of-scope screens, describe path, "this isn't right", and follow-up and outcome;
  - **2c:** the human backstop: voice note, escalation ladder, directory, my sent cases, and the backend's escalation module and review page.
- **Gallery use isn't recorded.** Recording it as a learning signal would need a new event type. It's left for Phase 3, if the pilot wants it.
