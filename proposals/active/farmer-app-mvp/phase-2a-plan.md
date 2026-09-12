# Phase 2a — The Gallery tab: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The second tab becomes a **Gallery** of crop-disease photos. The farmer:
1. looks at the photos one at a time with Previous and Next;
2. marks the ones that look like their crop;
3. after three marks, opens the disease those photos point to: a details page with its description, the call-centre number directly below it, the free first steps, and a button to check with a leaf photo.

Khata's "coming soon" card moves under Me. Everything works in aeroplane mode.

**Status:** written 2026-09-12. **Approved by the owner on 2026-09-12**, together with `amendment-04-gallery-tab.md`, after a review that folded in fixes F1–F11 (P2a-12 and P2a-13 are new; see the self-review record). Code starts at the owner's go (MewKing).

**Architecture:**
- **Photos are content-pack files.** Each problem lists its `gallery_keys` in the pack, and a new `images.lock` names each photo's sha256, source and credit. `fasol-content build` copies each photo to `images/<sha256>.jpg`, beside `audio/`. The app reads them in place from the baseline assets, or from an installed update, exactly as it reads audio.
- **The same change widens pack updates.** The manifest contract, the phone's manifest parser and the installer's file reuse all accept photos.
- **fd_content** turns a problem's `gallery` into `GalleryPhoto`s on the existing `PackCopy`.
- **A pure `GalleryMatch`** in `fd_domain` decides which disease the marks point to.
- **The screens** live in `fd_farmer_ui`: the Gallery tab (slot 2), the disease details page, and a chooser for a tie.
- **No case, no event, no confidence picture:** a Gallery match isn't a diagnosis (amendment-04 G4).

**Tech Stack:** Flutter 3.41.7 / Dart 3.11.5 (fvm), Python 3.12 (uv). **No new package dependency** in any package. One authoring-time tool: `uv run --no-project --with pillow==11.3.0` resizes the nine photos once in Task 1. It isn't a project dependency. Nine openly licensed photos, up to about 1.7 MB together, are committed as development placeholders (P2a-3), in two copies: the fixture pack and the fd_content test fixture.

**Spec:**
- `amendment-04-gallery-tab.md` (approved 2026-09-12): the whole document.
- `amendment-03-ux-track-and-connectivity.md` §3 (offline-first) and §6 (function first).
- `docs/ux/reconciliation.md` §2 rows 8c, 9, 21, 32; §3 C4, C9; §4 (definition of done).
- `plan.md` "Global constraints", §4.4 (pack format), §9 (Definition of Done).
- `decisions/0006-content-and-model-pack-format-v1.md` (the pack format; Task 6 adds a Phase 2a note).
- The owner's words, quoted in amendment-04 §1.

## Where things stand (2026-09-12)

| Item | State | Effect on 2a |
|---|---|---|
| `main` | `039063e`: Phase 1c merged (`c416b75`), CI green | 2a branches from here |
| Phase 1 exit | the S23 and cheapest-phone checklists are still owner-run | not blocking. 2a adds its own phone check (Task 5) |
| PRs #14, #15 | drafts; backend outbox and `contracts/sync` | no overlap: 2a touches `contracts/content-pack` and `contracts/content` |
| Content pack | 3 diseases (blb, brown spot, tungro); no photos, no descriptions | Task 1 adds both |
| Pack updates | manifest paths are only `pack.json` and `audio/<sha256>.opus`; the installer reuses only `audio/` | Task 1 widens both, or a pack with photos could never update |
| Slot 2 | "খাতা", a coming-soon card | Task 5: the Gallery; Khata's card moves under Me |
| Real disease photos | not collected (A2) | development placeholders (P2a-3); `prod` refuses them |

**Phone checkpoint.** Task 5 ends with the dev build on the emulator or the owner's S23, in aeroplane mode.

## Global Constraints

Inherited from `plan.md`, `phase-1b-plan.md`, `phase-1c-plan.md` and amendment-03. Every one applies. The ones this phase touches:
- Every core flow completes with **zero network**. Sync is never a gate.
- **No text without audio.** Audio auto-plays on screen entry, with repeat always visible. A line with no sound shows the "sound not available" marker.
- **One question per screen.** No free-text input anywhere in the core loop.
- Confidence is a **picture plus spoken words, never a percentage**. A Gallery match shows no confidence at all (amendment-04 G4).
- **No user-facing literal** in `fd_farmer_ui/lib/features/**`. Every word comes from the pack through `SpokenText(key)`, and the raw-string check enforces it. The keys live in `UiKeys`, and `pack_has_every_ui_key_test.dart` proves the fixture pack has each one.
- **Every screen is a `SpokenScreen`.**
- **Style comes from `fd_ui_kit` only:** `FasolColors.of(context)`, `FasolSize`, the theme's text styles and the kit's components. No hex colour, and no font size below the theme's.
- **Accessibility floors** (reconciliation C10): touch targets ≥ 48dp, the main action ≥ 56dp, body text ≥ 16sp, contrast ≥ 4.5:1. `floors_test.dart` covers every new screen state.
- **Widget keys the tests use stay**, except `tab-khata`, which becomes `tab-gallery` (Task 5). The Phase 1c list: `repeat`, `sound-unavailable`, `sync-badge`, `tab-home`, `tab-diagnose`, `tab-help`, `tab-me`, `diagnose-now`, `shutter`, `retake`, `use-anyway`, `clear-sent`, `continue-anyway`, `cant-take-photo`, `ask-person`, `try-again`, `go-home`, `call-centre`, `enrolment-code`, `connect`, `done-<step>`, `done-mark-<step>`.
- **Contracts stay v1.** Every change is additive (a new optional field, a wider path pattern, a new schema file) and `contracts/` is a sensitive path for the review gate (`.github/scripts/two_approvals.sh`). There's no CODEOWNERS file yet (T13); `SOLO_MODE` makes the gate one approval, and it's advisory on GitHub Free.
- **Golden tests run on Linux only** (phase-1c P1c-4). Locally, run `fvm flutter test -x golden`; CI's `goldens` job proposes baselines.
- **Vault rules:** Claude never auto-commits. Each "Commit" step is run by an engineer, or by Claude only after explicit approval in that session. Pushing needs the owner's approval in that session.
- **Commits:** Conventional Commits; scopes `app`, `domain`, `application`, `data`, `content`, `backend`, `contracts`, `infra`. `ci` is not an allowed scope.

New in Phase 2a:
- **A Gallery match is not a diagnosis.** It opens no case, appends no `CaseEvent`, writes nothing to the outbox, and shows no band picture (amendment-04 G4).
- **The details page never shows a purchase step.** Chemical advice exists only inside a case, gated behind the field worker (PRD §10.8; amendment-04 G5).
- **Photos never come from the network at run time.** They ship in the pack, and pack updates carry them like audio.
- **The details page dials the call centre itself** (P2a-13), never through `askAPerson`, which Phase 2c turns into the escalation ladder.

## Decisions this plan makes (owner to confirm at approval)

Each is the recommended default.

| # | Decision | Why |
|---|---|---|
| P2a-1 | **Phase 2 splits into 2a, 2b and 2c** (amendment-04 §7). 2a is this plan. 2b is the honesty layer and the outcome loop on the phone. 2c is the human backstop with the backend review page. Each gets its own plan when the previous one is approved. | The owner asked for the Gallery first. Phase 1 split into 1a and 1b the same way, 2a isn't in plan §12's Phase 2: it runs in weeks 1–3 on Phase 1's lead, alongside the Phase 1 exit, and mustn't delay it. 2b and 2c keep weeks 4–7 and the week-7 checkpoint (amendment-03 §4). |
| P2a-2 | **Photos are pack files.** A problem lists `gallery_keys`, and `images.lock` maps each key to `{sha256, source, file, credit, licence, url}`. The build copies each photo to `images/<sha256>.jpg` and lists `{key, file, credit, licence}` under the problem. | The same shape as audio (P1b-4): content-addressed, so a pack update downloads only the photos that changed. Known limit: the phone reuses files only from installed updates, not from the baseline in the app's assets, so the first update downloads every photo again. 9 placeholders fit the 3 MB budget (PRD §19); before the A2 photos land, reuse baseline files or split photo updates. |
| P2a-3 | **Development photos are committed in the fixture pack**: 9 files, ≤ 960 px, each ≤ 200 KB, up to about 1.7 MB together (committed twice: the pack source and the fd_content test fixture), marked `source: web-placeholder`, with credits in `images.lock` and `images/CREDITS.md`. `prod` refuses them. Real photos (`source: photo`) come from object storage through `fasol-content build --image-dir`, like recorded clips. | The owner: "collect some online random photos for now". A narrow exception to plan §5.5 ("binaries in object storage"), for fixture placeholders only. The large-file hook (1 MB each) still holds. Attribution is in `images.lock`, `CREDITS.md` and each built photo's `credit`. Builds carrying placeholders stay internal (dev and staging), and no screen shows credits; that's needed only if a placeholder ever leaves the team. Task 1 re-checks every licence at download. |
| P2a-4 | **The rule:** View Disease enables at **3 marks**. The answer is the problem with the most marks. Two or more problems sharing the most marks go to a chooser, in the order they were first marked. A second tap takes a mark back, and more than 3 marks all count. | amendment-04 G3. Honest: a tie is never broken by a guess. |
| P2a-5 | **No case, no event, no band picture** for a Gallery match. The details page says it was matched by pictures and offers "take a leaf photo" (the camera). | amendment-04 G4. Recording Gallery use would need a new event type; it's left for Phase 3 if the pilot wants it. |
| P2a-6 | **The details page shows the treatment's free steps only**, then always "ask the call centre whether medicine is needed". | amendment-04 G5. A purchase step appears only in a case, where it's gated behind the field worker. |
| P2a-7 | **The number is the pack's `call_centre`** (the value Help dials), shown in Bangla digits directly below the description, with the kit's call button. The fixture's `16123` stays as the placeholder until A9. The digits aren't spoken yet: the pack has no digit clips, and Phase 3.5 records ০–৯. The card's title line is spoken. | The owner: "always call center number … for now it will be a placeholder". A pack release changes it, with no app release. |
| P2a-8 | **Screens get photos through `packPhotoProvider`**, a `Widget Function(Uri)`. The app's default shows an `asset:` URI from the assets and a `file:` URI from an installed update, whole (`BoxFit.contain`), on a quiet frame. Tests swap in a plain keyed box. | Image decoding in widget tests is asynchronous and would make goldens flaky; a keyed box also lets a finder tell which photo is on screen. |
| P2a-9 | **Gallery order takes one photo from each problem in turn**, in the pack's problem order, the same every time. | Neighbouring photos differ, which makes comparing easier. A fixed order is memorable and deterministic in tests. |
| P2a-10 | **Marks live in memory** (Riverpod) until "start over" or an app restart. | Nothing to keep or sync, and no personal data. |
| P2a-11 | **Khata's card moves under Me**: a "আমার খাতা" row on Me opens the existing coming-soon screen at `/me/khata`. `ui.nav.khata` leaves the pack; `ui.nav.gallery` and `ui.me.khata` join. | amendment-04 G1. The labelled placeholder stays reachable and honest. |
| P2a-12 | **`prod` needs at least 3 photos for every disease in the Gallery** (`GalleryMatch.marksNeeded`). `dev` allows fewer, so the fixture's single tungro photo stays. | With 1 or 2 photos, a disease can never have the most marks, so 3 marks could never reach it; it would show only in a tie. Added by the review (F3). The A2 photo brief asks for ≥ 3 per disease. |
| P2a-13 | **The details page dials the pack's number itself** (`dialerProvider`), not through `askAPerson`. | `askAPerson` becomes the escalation ladder in Phase 2c (`src/app/ask_a_person.dart`), and the owner asked for the call-centre number here, always. Added by the review (F2). The test "calling dials the pack's number" pins it. |

## File Structure

```
contracts/
  content-pack/v1/problem.schema.json          + description_key, gallery_keys            # T1
  content-pack/v1/images-lock.schema.json      NEW                                         # T1
  content/v1/pack-manifest.schema.json         path pattern + images/<sha256>.jpg          # T1
content/
  src/fasol_content/{validate,build,cli}.py    photos: lock, checks, copy, --image-dir     # T1
  tests/{test_validate,test_build}.py                                                      # T1
  packs/fixture-rice/
    images/{blb-1..4,brown-spot-1..4,tungro-1}.jpg  images/CREDITS.md                      # T1
    images.lock                                                                            # T1
    problems/{bacterial_leaf_blight,brown_spot,tungro}.yaml  strings/bn.yaml  audio.lock   # T1
backend/tests/test_content_cli.py              a pack with photos publishes                # T1
mobile/
  packages/fd_application/lib/src/content/ports/pack_installer.dart  photo paths          # T1
  packages/fd_application/test/content/verified_manifest_test.dart   NEW                  # T1
  packages/fd_content/lib/src/pack_installer.dart   reuse photos too                       # T1
  packages/fd_content/test/pack_installer_test.dart                                        # T1
  packages/fd_content/test/fixtures/baseline/{pack.json, images/*.jpg}  rebuilt            # T1
  apps/farmer_app/pubspec.yaml                 assets/packs/baseline/images/               # T1
  packages/fd_application/lib/src/content/ports/catalogue.dart  GalleryPhoto, gallery     # T2
  packages/fd_application/test/content/pack_copy_test.dart   NEW                           # T2
  packages/fd_content/lib/src/{pack_source,built_pack}.dart                                # T2
  packages/fd_content/test/pack_shelf_test.dart                                            # T2
  apps/farmer_app/lib/bootstrap/asset_pack_source.dart   imageUri                          # T2
  packages/fd_domain/lib/src/gallery/gallery_match.dart   NEW   (+ export)                 # T3
  packages/fd_domain/test/gallery/gallery_match_test.dart NEW                              # T3
  packages/fd_ui_kit/lib/src/digits.dart  test/digits_test.dart   banglaNumerals          # T4
  packages/fd_farmer_ui/lib/
    src/app/{ui_keys,router,providers}.dart  src/app/pack_photo.dart NEW                   # T4, T5
    features/disease/presentation/{disease_screen,which_disease_screen}.dart NEW           # T4
    features/gallery/presentation/{gallery_screen,gallery_marks}.dart NEW                  # T5
    features/shell/presentation/app_shell.dart  features/me/presentation/me_screen.dart    # T5
  packages/fd_farmer_ui/test/
    support/harness.dart                                                                   # T4
    features/{disease,gallery}_test.dart NEW                                               # T4, T5
    features/{shell,me,restyle,floors}_test.dart                                           # T4, T5
    goldens/screens_golden_test.dart  goldens/*.png                                        # T6
.github/workflows/ci.yml                       content job: new fixture files are caught   # T1
docs/ux/reconciliation.md  proposals/active/farmer-app-mvp/status.yaml  Project_Status.md # T6
```

## Task order and parallelism

```
T1 photos in the pack ─► T2 photos reach PackCopy ─┬─► T4 disease details + chooser ─► T5 Gallery tab ─► T6 goldens + exit
T3 GalleryMatch (pure) ────────────────────────────┘
```

- **Solo order:** T1, T2, T3, T4, T5, T6.
- T3 has no dependency and can run any time before T5. T4 needs T2 (`GalleryPhoto`, `descriptionKey`). T5 needs T3 and T4.

---

### Task 1: gallery photos in the content pack, from authoring to a phone's pack update

Photos become pack content with the same guarantees as audio. They're locked by sha256 and credited. `prod` refuses the web placeholders. A signed update can carry them, and the phone accepts and reuses them. The fixture pack gets nine openly licensed development photos, a description for each disease, and every Phase 2a copy key.

**Files:**
- Modify: `contracts/content-pack/v1/problem.schema.json`, `contracts/content/v1/pack-manifest.schema.json`
- Create: `contracts/content-pack/v1/images-lock.schema.json`
- Modify: `content/src/fasol_content/validate.py`, `content/src/fasol_content/build.py`, `content/src/fasol_content/cli.py`
- Test: `content/tests/test_validate.py`, `content/tests/test_build.py`
- Create: `content/packs/fixture-rice/images/` (9 photos, `CREDITS.md`), `content/packs/fixture-rice/images.lock`
- Modify: `content/packs/fixture-rice/problems/{bacterial_leaf_blight,brown_spot,tungro}.yaml`, `content/packs/fixture-rice/strings/bn.yaml`, `content/packs/fixture-rice/audio.lock`
- Modify: `mobile/packages/fd_application/lib/src/content/ports/pack_installer.dart`, `mobile/packages/fd_content/lib/src/pack_installer.dart`
- Test: `mobile/packages/fd_application/test/content/verified_manifest_test.dart` (new), `mobile/packages/fd_content/test/pack_installer_test.dart`, `backend/tests/test_content_cli.py`
- Rebuild: `mobile/packages/fd_content/test/fixtures/baseline/`
- Modify: `mobile/apps/farmer_app/pubspec.yaml`, `.github/workflows/ci.yml`

**Interfaces:**
- Consumes: nothing new.
- Produces:
  - Built pack (format 1, additive): `problems.<id>.description_key` (string, optional); `problems.<id>.gallery`: a list of `{"key", "file": "images/<sha256>.jpg", "credit", "licence"}`, with `gallery_keys` removed from the built output; files `images/<sha256>.jpg`.
  - `fasol-content build … --image-dir DIR` (real photos, named `<sha256>.jpg`).
  - Manifest file paths may be `images/<sha256>.jpg`.
  - Fixture photo keys: `photo.blb.1`–`photo.blb.4`, `photo.brown_spot.1`–`photo.brown_spot.4`, `photo.tungro.1`.
  - Fixture copy keys: `problem.{blb,brown_spot,tungro}.description`, `ui.nav.gallery`, `ui.gallery.{intro,photo,previous,next,match,unmatch,need_three,ready,view_disease,start_over,empty,which}`, `ui.disease.{matched,about,call_centre,first_steps,medicine,take_photo}`, `ui.me.khata`. `ui.nav.khata` is removed.

- [ ] **Step 1: Write the failing content tests**

Add to `content/tests/test_validate.py`. Add `import hashlib` at the top, after `import shutil`:

```python
def test_gallery_photos_need_a_lock_entry(pack):
    edit(pack / "images.lock", lambda d: d.pop("photo.blb.1"))
    assert "images.lock: missing photo for photo.blb.1" in validate_pack(pack, "dev")


def test_images_lock_is_needed_once_a_problem_has_a_gallery(pack):
    (pack / "images.lock").unlink()
    assert "images.lock: missing file (problems list gallery_keys)" in validate_pack(pack, "dev")


def test_prod_rejects_web_placeholder_photos(pack):
    errors = validate_pack(pack, "prod")
    assert "images.lock: photo.blb.1 is a web-placeholder (not allowed in prod)" in errors


def test_a_placeholder_photo_must_match_its_hash(pack):
    (pack / "images" / "blb-1.jpg").write_bytes(b"not the photo")
    assert "images.lock: photo.blb.1: images/blb-1.jpg has a different sha256" in validate_pack(
        pack, "dev"
    )


def test_placeholder_photos_stay_under_200_kb(pack):
    big = b"\xff" * 200_001
    (pack / "images" / "blb-1.jpg").write_bytes(big)
    edit(
        pack / "images.lock",
        lambda d: d["photo.blb.1"].update(sha256=hashlib.sha256(big).hexdigest()),
    )
    assert "images.lock: photo.blb.1: images/blb-1.jpg is over 200 KB" in validate_pack(
        pack, "dev"
    )


def test_a_photo_belongs_to_one_problem(pack):
    edit(pack / "problems" / "brown_spot.yaml", lambda d: d["gallery_keys"].append("photo.blb.1"))
    assert (
        "problems/brown_spot.yaml: photo.blb.1 is already in "
        "problems/bacterial_leaf_blight.yaml's gallery"
    ) in validate_pack(pack, "dev")


def test_a_description_needs_text(pack):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("problem.blb.description"))
    assert "strings/bn.yaml: missing text for problem.blb.description" in validate_pack(
        pack, "dev"
    )


def test_prod_needs_three_photos_per_gallery_problem(pack):
    errors = validate_pack(pack, "prod")
    assert "problems/tungro.yaml: gallery has 1 photo; prod needs at least 3" in errors
    assert not any(
        e.startswith("problems/bacterial_leaf_blight.yaml: gallery has") for e in errors
    )


def test_dev_allows_a_gallery_of_one_photo(pack):
    assert not any("gallery has" in e for e in validate_pack(pack, "dev"))
```

Add to `content/tests/test_build.py`:

```python
def lock(pack: Path) -> dict:
    return yaml.safe_load((pack / "images.lock").read_text(encoding="utf-8"))


def test_gallery_photos_are_copied_under_their_content_hash(pack, tmp_path):
    dest = build_pack(pack, "dev", tmp_path / "out")
    blb = built(dest)["problems"]["bacterial_leaf_blight"]
    entry = lock(pack)["photo.blb.1"]
    sha = entry["sha256"]

    assert blb["description_key"] == "problem.blb.description"
    assert "gallery_keys" not in blb
    assert [photo["key"] for photo in blb["gallery"]] == [
        "photo.blb.1",
        "photo.blb.2",
        "photo.blb.3",
        "photo.blb.4",
    ]
    assert blb["gallery"][0] == {
        "key": "photo.blb.1",
        "file": f"images/{sha}.jpg",
        "credit": entry["credit"],
        "licence": "CC BY 3.0 US",
    }
    assert hashlib.sha256((dest / "images" / f"{sha}.jpg").read_bytes()).hexdigest() == sha
    assert not (dest / "images" / "CREDITS.md").exists()


def test_a_real_photo_comes_from_the_image_dir(pack, tmp_path):
    data = (pack / "images" / "blb-1.jpg").read_bytes()
    sha = hashlib.sha256(data).hexdigest()
    image_dir = tmp_path / "photos"
    image_dir.mkdir()
    (image_dir / f"{sha}.jpg").write_bytes(data)
    edit(pack / "images.lock", lambda d: d["photo.blb.1"].update(source="photo"))
    (pack / "images" / "blb-1.jpg").unlink()

    dest = build_pack(pack, "dev", tmp_path / "out", image_dir=image_dir)

    assert (dest / "images" / f"{sha}.jpg").read_bytes() == data


def test_a_real_photo_missing_from_the_image_dir_fails(pack, tmp_path):
    edit(pack / "images.lock", lambda d: d["photo.blb.1"].update(source="photo"))
    sha = lock(pack)["photo.blb.1"]["sha256"]

    with pytest.raises(BuildError) as error:
        build_pack(pack, "dev", tmp_path / "out")

    assert f"images.lock: photo.blb.1 is a photo but {sha}.jpg is missing" in error.value.errors
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd content && uv run pytest tests/test_validate.py tests/test_build.py -q`
Expected: the new tests FAIL. `images.lock` doesn't exist, and `build_pack()` has no `image_dir` parameter.

- [ ] **Step 3: Collect and prepare the nine development photos**

From the repo root:

```bash
cd content/packs/fixture-rice
mkdir -p images
UA="foshol-doctor fixture photos (https://github.com/NeamulMorshed/foshol-doctor)"
fp=https://commons.wikimedia.org/wiki/Special:FilePath
curl -fsSL -A "$UA" -o images/blb-1.jpg        "$fp/Bacterial_blight_of_rice.jpeg?width=960"
curl -fsSL -A "$UA" -o images/brown-spot-1.jpg "$fp/Cochliobolus_miyabeanus.jpg?width=960"
curl -fsSL -A "$UA" -o images/brown-spot-2.jpg "$fp/Helminthosporium_oryzae_at_Oryza_sativa_(01).jpg?width=960"
curl -fsSL -A "$UA" -o images/tungro-1.jpg     "$fp/Rice_plants_affected_by_tungro_disease1.jpg?width=960"
uci=$(mktemp -d)
curl -fsSL -A "$UA" -o "$uci/rice.zip" "https://archive.ics.uci.edu/static/public/486/rice+leaf+diseases.zip"
unzip -q "$uci/rice.zip" -d "$uci"
cp "$uci/Bacterial leaf blight/DSC_0365.JPG" images/blb-2.jpg
cp "$uci/Bacterial leaf blight/DSC_0366.jpg" images/blb-3.jpg
cp "$uci/Bacterial leaf blight/DSC_0367.JPG" images/blb-4.jpg
cp "$uci/Brown spot/DSC_0104.jpg" images/brown-spot-3.jpg
cp "$uci/Brown spot/DSC_0105.jpg" images/brown-spot-4.jpg
rm -rf "$uci"
```

Resize them: at most 960 px on the long side, plain JPEG, no EXIF, each under 190 KB:

```bash
uv run --no-project --with pillow==11.3.0 python - <<'EOF'
from pathlib import Path

from PIL import Image

# At most 960 px on the long side, plain JPEG, no EXIF, each under 190 KB
# (phase-2a decision P2a-3).
for path in sorted(Path("images").glob("*.jpg")):
    with Image.open(path) as source:
        image = source.convert("RGB")
    image.thumbnail((960, 960))
    for quality in (80, 72, 64, 56):
        image.save(path, "JPEG", quality=quality, optimize=True)
        if path.stat().st_size <= 190_000:
            break
    print(f"{path} {image.size[0]}x{image.size[1]} {path.stat().st_size // 1024} KB")
EOF
```

Expected: 9 lines, each photo ≤ 960 px on its long side and under 190 KB.

Open each photo and check it shows a diseased rice leaf or plant. It must not be a diagram, a microscope slide, or a composite of other crops. If one fails, replace it with another photo from the same source (another `DSC_*` file from the same UCI folder), then repeat the resize.

Then confirm each licence at its source before going on (review F10). Open each Commons file page (the `url` values in Step 4) and the UCI dataset page, and check that the licence and the author match Step 4's `PHOTOS` list. If one differs, use the source's own words in Step 4. If a photo isn't openly licensed, replace it.

- [ ] **Step 4: Write `images.lock` and `images/CREDITS.md`**

From `content/packs/fixture-rice`:

```bash
python3 - <<'EOF'
import hashlib
from pathlib import Path

COMMONS = "https://commons.wikimedia.org/wiki/File:"
UCI = "https://archive.ics.uci.edu/dataset/486/rice+leaf+diseases"
UCI_CREDIT = (
    "Jitesh Shah, Harshadkumar Prajapati and Vipul Dabhi, "
    "Rice Leaf Diseases (UCI Machine Learning Repository)"
)
GROTH = "Donald Groth, Louisiana State University AgCenter, Bugwood.org"
PHOTOS = [
    ("photo.blb.1", "blb-1.jpg", GROTH, "CC BY 3.0 US",
     COMMONS + "Bacterial_blight_of_rice.jpeg"),
    ("photo.blb.2", "blb-2.jpg", UCI_CREDIT, "CC BY 4.0", UCI),
    ("photo.blb.3", "blb-3.jpg", UCI_CREDIT, "CC BY 4.0", UCI),
    ("photo.blb.4", "blb-4.jpg", UCI_CREDIT, "CC BY 4.0", UCI),
    ("photo.brown_spot.1", "brown-spot-1.jpg", GROTH, "CC BY 3.0 US",
     COMMONS + "Cochliobolus_miyabeanus.jpg"),
    ("photo.brown_spot.2", "brown-spot-2.jpg", "William M. Brown Jr., Bugwood.org",
     "CC BY 3.0 US", COMMONS + "Helminthosporium_oryzae_at_Oryza_sativa_(01).jpg"),
    ("photo.brown_spot.3", "brown-spot-3.jpg", UCI_CREDIT, "CC BY 4.0", UCI),
    ("photo.brown_spot.4", "brown-spot-4.jpg", UCI_CREDIT, "CC BY 4.0", UCI),
    ("photo.tungro.1", "tungro-1.jpg", "Nozaki Michio, JIRCAS Photo Archive", "CC BY 2.0",
     COMMONS + "Rice_plants_affected_by_tungro_disease1.jpg"),
]
lock = [
    "# Gallery photos (amendment-04). A web-placeholder is an openly licensed web photo kept",
    "# in images/ for development; prod refuses it (phase-2a decision P2a-3). A real photo",
    "# (source: photo) is fetched by sha256 from `fasol-content build --image-dir`, like audio.",
]
credits = [
    "# Gallery photo credits",
    "",
    "Development placeholders for the fixture pack (amendment-04 §4), resized to 960 px or",
    "less. Every one is openly licensed; prod builds refuse them.",
    "",
]
for key, file, credit, licence, url in PHOTOS:
    sha = hashlib.sha256(Path("images", file).read_bytes()).hexdigest()
    lock += [
        f"{key}:",
        f"  sha256: {sha}",
        "  source: web-placeholder",
        f"  file: images/{file}",
        f'  credit: "{credit}"',
        f"  licence: {licence}",
        f"  url: {url}",
    ]
    credits.append(f"- `{file}`: {credit}. {licence}. <{url}>")
Path("images.lock").write_text("\n".join(lock) + "\n", encoding="utf-8")
Path("images", "CREDITS.md").write_text("\n".join(credits) + "\n", encoding="utf-8")
EOF
```

- [ ] **Step 5: The problems, the copy, and the audio lock**

Append to `content/packs/fixture-rice/problems/bacterial_leaf_blight.yaml`:

```yaml
description_key: problem.blb.description
gallery_keys: [photo.blb.1, photo.blb.2, photo.blb.3, photo.blb.4]
```

Append to `content/packs/fixture-rice/problems/brown_spot.yaml`:

```yaml
description_key: problem.brown_spot.description
gallery_keys: [photo.brown_spot.1, photo.brown_spot.2, photo.brown_spot.3, photo.brown_spot.4]
```

Append to `content/packs/fixture-rice/problems/tungro.yaml`:

```yaml
description_key: problem.tungro.description
gallery_keys: [photo.tungro.1]
```

In `content/packs/fixture-rice/strings/bn.yaml`, after the line `ui.nav.khata: "খাতা"`, add `ui.nav.gallery: "গ্যালারি"`. Keep `ui.nav.khata` until Task 5 removes it from `UiKeys`, so `pack_has_every_ui_key_test` passes after every task. After the line `problem.tungro.sign.yellow_orange: …`, add:

```yaml
problem.blb.description: "ব্যাকটেরিয়াজনিত রোগ। পাতার আগা আর কিনারা থেকে হলদে-সাদা দাগ নিচের দিকে ছড়ায়, পরে পাতা শুকিয়ে যায়। বন্যা, ঝড় আর বেশি ইউরিয়ায় বাড়ে।"
problem.brown_spot.description: "ছত্রাকজনিত রোগ। পাতায় তিলের মতো ছোট বাদামি দাগ, মাঝখানটা ধূসর। দুর্বল আর সারের অভাবে থাকা জমিতে বেশি হয়।"
problem.tungro.description: "ভাইরাসজনিত রোগ, সবুজ পাতাফড়িং ছড়ায়। পাতা হলুদ-কমলা হয়, গাছ খাটো থাকে, কুশি কম হয়।"
```

At the end of the file, add:

```yaml
ui.gallery.intro: "ছবিগুলো একটা একটা করে দেখুন। যে ছবি আপনার ফসলের মতো, সেখানে 'আমার ফসলের মতো' চাপুন। তিনটা মিললে রোগটি দেখতে পারবেন।"
ui.gallery.photo: "রোগের ছবি"
ui.gallery.previous: "আগের ছবি"
ui.gallery.next: "পরের ছবি"
ui.gallery.match: "আমার ফসলের মতো"
ui.gallery.unmatch: "মেলেনি, বাদ দিন"
ui.gallery.need_three: "তিনটা মিলে যাওয়া ছবি বাছাই করুন"
ui.gallery.ready: "তিনটা ছবি মিলেছে। এখন রোগটি দেখুন।"
ui.gallery.view_disease: "রোগটি দেখুন"
ui.gallery.start_over: "আবার শুরু করুন"
ui.gallery.empty: "এখনো কোনো রোগের ছবি নেই"
ui.gallery.which: "কোনটার সাথে আপনার ফসল বেশি মেলে?"
ui.disease.matched: "ছবি মিলিয়ে বাছাই করা। নিশ্চিত হতে পাতার ছবি তুলে দেখুন।"
ui.disease.about: "রোগের বিবরণ"
ui.disease.call_centre: "কল সেন্টারের নম্বর"
ui.disease.first_steps: "এখনই যা করতে পারেন"
ui.disease.medicine: "ওষুধ লাগবে কি না, কল সেন্টারে জিজ্ঞেস করুন।"
ui.disease.take_photo: "পাতার ছবি তুলে দেখুন"
ui.me.khata: "আমার খাতা"
```

In `content/packs/fixture-rice/audio.lock`, under `bn:`, add one line `  <key>: *tts` for each of the 23 keys added above: `ui.nav.gallery`, 3 descriptions, 12 `ui.gallery.*`, 6 `ui.disease.*` and `ui.me.khata`. Keep `  ui.nav.khata: *tts` until Task 5.

- [ ] **Step 6: The contracts**

`contracts/content-pack/v1/problem.schema.json`, inside `"properties"`, after `"treatment_id"`:

```json
    "treatment_id": { "type": "string", "pattern": "^[a-z0-9_]+$" },
    "description_key": { "$ref": "#/$defs/key" },
    "gallery_keys": { "type": "array", "uniqueItems": true, "items": { "$ref": "#/$defs/key" } }
```

Create `contracts/content-pack/v1/images-lock.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "urn:fasol-doctor:contracts:content-pack:v1:images-lock",
  "title": "Gallery photo lock (images.lock), v1",
  "description": "Photo key → sha256, source and credit (amendment-04 §5). A web-placeholder lives in the pack folder; a photo is fetched by sha256 at build time.",
  "type": "object",
  "propertyNames": { "pattern": "^[a-z0-9_]+(\\.[a-z0-9_]+)+$" },
  "additionalProperties": {
    "type": "object",
    "additionalProperties": false,
    "required": ["sha256", "source", "credit", "licence"],
    "properties": {
      "sha256": { "type": "string", "pattern": "^[0-9a-f]{64}$" },
      "source": { "enum": ["web-placeholder", "photo"] },
      "file": { "type": "string", "pattern": "^images/[a-z0-9_.-]+\\.jpg$" },
      "credit": { "type": "string", "minLength": 1 },
      "licence": { "type": "string", "minLength": 1 },
      "url": { "type": "string", "pattern": "^https://" }
    },
    "if": { "properties": { "source": { "const": "web-placeholder" } } },
    "then": { "required": ["file", "url"] }
  }
}
```

`contracts/content/v1/pack-manifest.schema.json`, the `path` pattern:

```json
          "path": { "type": "string", "pattern": "^(pack\\.json|audio/[0-9a-f]{64}\\.opus|images/[0-9a-f]{64}\\.jpg)$" },
```

The backend reads this pattern straight from the schema (`content/service.py`, `_PATH_PATTERN`), so no backend code changes.

- [ ] **Step 7: Validate and build photos**

In `content/src/fasol_content/validate.py`, add `import hashlib` before `import json`, and after `NO_PROBLEM_FILE_NEEDED`:

```python
IMAGE_PLACEHOLDER_SOURCE = "web-placeholder"
MAX_PHOTO_BYTES = 200_000
GALLERY_MARKS_NEEDED = 3  # fd_domain GalleryMatch.marksNeeded (phase-2a decision P2a-12)
```

In `validate_pack`, load the lock after `locations, locations_error = …`:

```python
    images, images_error = _load_images_lock(pack_dir, problems)
```

Change the error-collecting line to:

```python
    errors += [error for error in (policy_error, locations_error, images_error) if error]
```

After `if locations is not None: …`, add:

```python
    if images is not None:
        errors += _schema_errors("images-lock", images, "images.lock")
```

After `errors += _check_treatments(pack, treatments, flavor)`, add:

```python
    errors += _check_gallery(pack_dir, problems, images or {}, flavor)
```

Add these functions after `_check_treatments`:

```python
def _load_images_lock(pack_dir: Path, problems: dict) -> tuple[Any, str | None]:
    path = pack_dir / "images.lock"
    if path.is_file():
        return _load(path), None
    if any(problem.get("gallery_keys") for problem in problems.values()):
        return None, "images.lock: missing file (problems list gallery_keys)"
    return None, None


def _check_gallery(pack_dir: Path, problems: dict, images: dict, flavor: str) -> list[str]:
    errors = []
    owner: dict[str, str] = {}
    for name, problem in problems.items():
        keys = problem.get("gallery_keys", [])
        # With fewer photos than marks, a disease could never have the most marks (P2a-12).
        if flavor == "prod" and 0 < len(keys) < GALLERY_MARKS_NEEDED:
            errors.append(
                f"problems/{name}.yaml: gallery has {len(keys)} photo"
                f"{'' if len(keys) == 1 else 's'}; prod needs at least {GALLERY_MARKS_NEEDED}"
            )
        for key in keys:
            # One problem per photo, or the Gallery's answer would be ambiguous (G2).
            if key in owner:
                errors.append(
                    f"problems/{name}.yaml: {key} is already in problems/{owner[key]}.yaml's gallery"
                )
                continue
            owner[key] = name
            entry = images.get(key)
            if entry is None:
                errors.append(f"images.lock: missing photo for {key}")
                continue
            if entry["source"] != IMAGE_PLACEHOLDER_SOURCE:
                continue
            if flavor == "prod":
                errors.append(f"images.lock: {key} is a web-placeholder (not allowed in prod)")
            file = pack_dir / entry["file"]
            if not file.is_file():
                errors.append(f"images.lock: {key}: {entry['file']} is missing")
                continue
            data = file.read_bytes()
            if hashlib.sha256(data).hexdigest() != entry["sha256"]:
                errors.append(f"images.lock: {key}: {entry['file']} has a different sha256")
            elif len(data) > MAX_PHOTO_BYTES:
                errors.append(f"images.lock: {key}: {entry['file']} is over 200 KB")
    return errors
```

In `_referenced_keys`, inside the `for problem in problems.values():` loop, add:

```python
        if "description_key" in problem:
            keys.add(problem["description_key"])
```

In `content/src/fasol_content/build.py`, change the import to `from fasol_content.validate import IMAGE_PLACEHOLDER_SOURCE, validate_pack`, and change `build_pack`:

```python
def build_pack(
    pack_dir: Path,
    flavor: str,
    dest: Path,
    audio_dir: Path | None = None,
    image_dir: Path | None = None,
) -> Path:
    """Build the runtime pack the app reads (phase-1b decision P1b-4).

    One pack.json holds every rule and string; recorded clips and gallery photos are
    copied under their content hash, so an update downloads only the files that changed.
    """
    errors = validate_pack(pack_dir, flavor)
    if errors:
        raise BuildError(errors)
    pack = _load(pack_dir / "pack.yaml")
    audio_lock = _load(pack_dir / "audio.lock")
    images_path = pack_dir / "images.lock"
    images_lock = _load(images_path) if images_path.is_file() else {}

    if dest.exists():
        shutil.rmtree(dest)
    (dest / "audio").mkdir(parents=True)
    (dest / "images").mkdir()
    problems: list[str] = []
    strings = {
        lang: _strings(pack_dir, lang, audio_lock[lang], audio_dir, dest, problems)
        for lang in pack["languages"]
    }
    problem_defs = {}
    for path in sorted((pack_dir / "problems").glob("*.yaml")):
        problem = _load(path)
        keys = problem.pop("gallery_keys", [])
        if keys:
            problem["gallery"] = [
                photo
                for key in keys
                if (photo := _photo(key, images_lock[key], pack_dir, image_dir, dest, problems))
            ]
        problem_defs[path.stem] = problem
    if problems:
        shutil.rmtree(dest)
        raise BuildError(problems)
```

In the `built = {…}` dict, replace the `"problems": {…}` line with `"problems": problem_defs,`.

After `_copy_clip`, add:

```python
def _photo(
    key: str,
    entry: dict,
    pack_dir: Path,
    image_dir: Path | None,
    dest: Path,
    problems: list[str],
) -> dict | None:
    sha = entry["sha256"]
    if entry["source"] == IMAGE_PLACEHOLDER_SOURCE:
        source: Path | None = pack_dir / entry["file"]
    else:
        source = image_dir / f"{sha}.jpg" if image_dir else None
    if source is None or not source.is_file():
        problems.append(f"images.lock: {key} is a photo but {sha}.jpg is missing")
        return None
    data = source.read_bytes()
    if hashlib.sha256(data).hexdigest() != sha:
        problems.append(f"images.lock: {key}: {source.name} has a different sha256")
        return None
    (dest / "images" / f"{sha}.jpg").write_bytes(data)
    return {
        "key": key,
        "file": f"images/{sha}.jpg",
        "credit": entry["credit"],
        "licence": entry["licence"],
    }
```

In `content/src/fasol_content/cli.py`, after the `--audio-dir` argument:

```python
    build.add_argument("--image-dir", type=Path, help="real gallery photos, named <sha256>.jpg")
```

and change the build call to `dest = build_pack(args.pack_dir, args.flavor, args.dest, args.audio_dir, args.image_dir)`.

- [ ] **Step 8: Run the content tests**

Run: `cd content && uv run pytest -q && uv run ruff check . && uv run ruff format --check . && uv run fasol-content validate packs/fixture-rice --flavor dev`
Expected: every test passes, ruff is clean, and validate prints `packs/fixture-rice: OK`.

- [ ] **Step 9: Write the failing update-path tests**

Create `mobile/packages/fd_application/test/content/verified_manifest_test.dart`:

```dart
import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:test/test.dart';

String manifestWith(String path) => jsonEncode({
  'format': 1,
  'content_version': 'fixture-rice@0.2.0',
  'pack_id': 'fixture-rice',
  'version': '0.2.0',
  'min_app_version': '0.1.0',
  'files': [
    {'path': path, 'sha256': 'a' * 64, 'size': 3},
  ],
});

void main() {
  test('a gallery photo named by its sha256 is a pack file', () {
    final path = 'images/${'b' * 64}.jpg';

    expect(VerifiedManifest.parse(manifestWith(path)).files.single.path, path);
  });

  test('a photo under any other name is refused', () {
    expect(
      () => VerifiedManifest.parse(manifestWith('images/photo.jpg')),
      throwsFormatException,
    );
    expect(
      () => VerifiedManifest.parse(manifestWith('images/${'b' * 64}.png')),
      throwsFormatException,
    );
  });
}
```

Add to `mobile/packages/fd_content/test/pack_installer_test.dart`, inside `main()` after the clip-reuse test:

```dart
  test(
    'a photo an installed pack already has is copied, not downloaded',
    () async {
      final photo = [9, 9, 9];
      final photoPath = 'images/${sha256.convert(photo)}.jpg';
      final first = {'pack.json': await packJson('0.2.0'), photoPath: photo};
      await install(await signer.offer('0.2.0', first), first);

      final second = await signer.offer('0.3.0', {
        'pack.json': await packJson('0.3.0'),
        photoPath: photo,
      });
      final manifest = (await installer.verify(second))!;

      expect(
        await installer.reuse(
          second.contentVersion,
          manifest.files.singleWhere((f) => f.path == photoPath),
        ),
        isTrue,
      );
    },
  );
```

Add to `backend/tests/test_content_cli.py`, after `test_publishes_a_signed_built_pack`:

```python
def test_publishes_a_pack_with_gallery_photos(tmp_path, key, capsys):
    photo = b"\xff\xd8 a photo"
    sha = hashlib.sha256(photo).hexdigest()
    (tmp_path / "images").mkdir()
    (tmp_path / "images" / f"{sha}.jpg").write_bytes(photo)
    content_version = _signed_pack(
        tmp_path,
        key,
        extra_files=[{"path": f"images/{sha}.jpg", "sha256": sha, "size": len(photo)}],
    )

    content_cli.main([str(tmp_path), "--organization-id", str(uuid4())])

    assert capsys.readouterr().out.strip() == content_version
```

- [ ] **Step 10: Run them to see them fail**

Run: `cd mobile/packages/fd_application && fvm dart test test/content/verified_manifest_test.dart`
Expected: FAIL, because `images/<sha>.jpg` is a `FormatException`.

Run: `cd mobile/packages/fd_content && fvm dart test test/pack_installer_test.dart`
Expected: the new test FAILS, because `verify` returns null for a photo path.

The backend test passes already, because Step 6 widened the schema the backend reads. With the local stack running (plan §8.3), run `cd backend && uv run pytest tests/test_content_cli.py -q`. Expected: pass.

- [ ] **Step 11: Accept and reuse photos on the phone**

In `mobile/packages/fd_application/lib/src/content/ports/pack_installer.dart`:

```dart
  static final _path = RegExp(
    r'^(pack\.json|audio/[0-9a-f]{64}\.opus|images/[0-9a-f]{64}\.jpg)$',
  );
```

In `mobile/packages/fd_content/lib/src/pack_installer.dart`, change `reuse`'s first lines:

```dart
  // Clips and photos are named by their content, so only they are shared between packs.
  @override
  Future<bool> reuse(String contentVersion, PackFile file) async {
    if (!file.path.startsWith('audio/') && !file.path.startsWith('images/')) {
      return false;
    }
```

Run: `cd mobile/packages/fd_application && fvm dart test && cd ../fd_content && fvm dart test`
Expected: all pass.

- [ ] **Step 12: Rebuild the fixtures, declare the assets, catch new fixture files in CI**

```bash
cd content
uv run fasol-content build packs/fixture-rice --flavor dev --dest ../mobile/packages/fd_content/test/fixtures/baseline
cd .. && make pack
ls mobile/packages/fd_content/test/fixtures/baseline/images | wc -l
```

Expected: `9`.

In `mobile/apps/farmer_app/pubspec.yaml`, under `assets:`, after `- assets/packs/baseline/`:

```yaml
    - assets/packs/baseline/images/
```

In `.github/workflows/ci.yml`, in the `content` job's "the fd_content test fixture matches the fixture pack" step, add after the `git diff --exit-code …` line:

```yaml
          # A file the build adds (a new photo) isn't in git diff; git status shows it.
          test -z "$(git status --porcelain -- ../mobile/packages/fd_content/test/fixtures)"
```

Run: `cd mobile && fvm flutter analyze packages apps tool test && cd apps/farmer_app && fvm flutter test`
Expected: `No issues found!`, and farmer_app's tests pass, including `pack_has_every_ui_key_test`: the fixture still has `ui.nav.khata` (Step 5), which `UiKeys` keeps until Task 5.

- [ ] **Step 13: Commit**

```bash
git add contracts/content-pack/v1/problem.schema.json contracts/content-pack/v1/images-lock.schema.json \
  contracts/content/v1/pack-manifest.schema.json content/src content/tests content/packs/fixture-rice \
  backend/tests/test_content_cli.py \
  mobile/packages/fd_application/lib/src/content/ports/pack_installer.dart \
  mobile/packages/fd_application/test/content/verified_manifest_test.dart \
  mobile/packages/fd_content/lib/src/pack_installer.dart mobile/packages/fd_content/test \
  mobile/apps/farmer_app/pubspec.yaml .github/workflows/ci.yml
git commit -m "feat(content): gallery photos in the content pack, from authoring to a pack update"
```

---

### Task 2: photos and descriptions reach the app's copy

`PackCopy` gains each problem's description and photos, and a Gallery list that takes one photo from each problem in turn. Pack sources give each photo a URI the screens can show: `asset:` for the baseline, `file:` for an installed update.

**Files:**
- Modify: `mobile/packages/fd_application/lib/src/content/ports/catalogue.dart`
- Test: `mobile/packages/fd_application/test/content/pack_copy_test.dart` (new)
- Modify: `mobile/packages/fd_content/lib/src/pack_source.dart`, `mobile/packages/fd_content/lib/src/built_pack.dart`
- Test: `mobile/packages/fd_content/test/pack_shelf_test.dart`
- Modify: `mobile/apps/farmer_app/lib/bootstrap/asset_pack_source.dart`

**Interfaces:**
- Consumes: Task 1's built pack (`problems.<id>.description_key`, `problems.<id>.gallery`).
- Produces (exported from `package:fd_application/fd_application.dart`):
  - `final class GalleryPhoto { const GalleryPhoto({required String key, required String problemId, required Uri imageUri, required String credit}); }`
  - `ProblemCopy` gains `String? descriptionKey` and `List<GalleryPhoto> photos` (both optional named constructor parameters, default null and `const []`).
  - `PackCopy` gains `List<GalleryPhoto> get gallery`: one photo from each problem in turn, in the pack's problem order.
  - `PackSource` gains `Uri imageUri(String path)`.

- [ ] **Step 1: Write the failing tests**

Create `mobile/packages/fd_application/test/content/pack_copy_test.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:test/test.dart';

GalleryPhoto photo(String problemId, int n) => GalleryPhoto(
  key: 'photo.$problemId.$n',
  problemId: problemId,
  imageUri: Uri.parse('asset:photos/$problemId-$n.jpg'),
  credit: 'test',
);

ProblemCopy problem(String id, int photos) => ProblemCopy(
  problemId: id,
  nameKey: 'problem.$id.name',
  typicalSignsKeys: const ['problem.sign'],
  lookAlikes: const [],
  photos: [for (var n = 1; n <= photos; n++) photo(id, n)],
);

PackCopy copyWith(Map<String, ProblemCopy> problems) => PackCopy(
  contentVersion: 'p@1.0.0',
  language: 'bn',
  callCentre: null,
  districts: const [],
  lines: const {},
  problems: problems,
);

void main() {
  test('the gallery takes one photo from each problem in turn', () {
    final copy = copyWith({
      'a': problem('a', 3),
      'b': problem('b', 1),
      'c': problem('c', 0),
      'd': problem('d', 2),
    });

    expect([for (final p in copy.gallery) p.key], [
      'photo.a.1',
      'photo.b.1',
      'photo.d.1',
      'photo.a.2',
      'photo.d.2',
      'photo.a.3',
    ]);
  });

  test('a pack without photos has an empty gallery', () {
    expect(copyWith({'a': problem('a', 0)}).gallery, isEmpty);
  });

  test('a problem keeps its photos, and has no description unless the pack gives one', () {
    final a = problem('a', 2);

    expect(a.photos.map((p) => p.problemId), everyElement('a'));
    expect(a.descriptionKey, isNull);
  });
}
```

Add to `mobile/packages/fd_content/test/pack_shelf_test.dart`, inside `main()`:

```dart
  test('problems carry a description and their gallery photos', () async {
    final blb = (await copyOf(shelf)).problem('bacterial_leaf_blight')!;

    expect(blb.descriptionKey, 'problem.blb.description');
    expect([for (final p in blb.photos) p.key], [
      'photo.blb.1',
      'photo.blb.2',
      'photo.blb.3',
      'photo.blb.4',
    ]);
    expect(blb.photos.first.problemId, 'bacterial_leaf_blight');
    expect(
      blb.photos.first.imageUri.path,
      matches(RegExp(r'/images/[0-9a-f]{64}\.jpg$')),
    );
    expect(blb.photos.first.credit, endsWith('(CC BY 3.0 US)'));
  });

  test('every gallery photo the baseline lists is in the fixture', () async {
    final copy = await copyOf(shelf);

    expect(copy.gallery, hasLength(9));
    for (final photo in copy.gallery) {
      expect(
        File.fromUri(photo.imageUri).existsSync(),
        isTrue,
        reason: photo.key,
      );
    }
  });

  test('the gallery takes each disease in turn', () async {
    final copy = await copyOf(shelf);

    expect([for (final p in copy.gallery.take(4)) p.problemId], [
      'bacterial_leaf_blight',
      'brown_spot',
      'tungro',
      'bacterial_leaf_blight',
    ]);
  });
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd mobile/packages/fd_application && fvm dart test test/content/pack_copy_test.dart`
Expected: FAIL to compile. `GalleryPhoto` isn't defined.

- [ ] **Step 3: Implement**

Replace `mobile/packages/fd_application/lib/src/content/ports/catalogue.dart` with:

```dart
// Copy for screens: text, audio and the pack's presentation data. Presentation only:
// no use case reads it (amendment-01 rev 2 §3.3). Keyed by version, so a case's screens
// read the pack the case opened with (plan §3.2).
final class CopyLine {
  const CopyLine({
    required this.key,
    required this.text,
    this.audioUri,
    this.placeholderAudio = false,
  });

  final String key;
  final String text;

  // The recorded clip, when the pack ships one: an asset: or file: URI.
  final Uri? audioUri;

  // The pack marks this key's audio as a TTS placeholder (dev and staging only).
  final bool placeholderAudio;
}

final class LookAlike {
  const LookAlike({required this.problemId, required this.whyKey});

  final String problemId;
  final String whyKey;
}

// One Gallery photo (amendment-04 G2). It shows exactly one problem.
final class GalleryPhoto {
  const GalleryPhoto({
    required this.key,
    required this.problemId,
    required this.imageUri,
    required this.credit,
  });

  final String key;
  final String problemId;

  // An asset: or file: URI, like CopyLine.audioUri.
  final Uri imageUri;

  // Who took it, and its licence (the pack's images.lock).
  final String credit;
}

final class ProblemCopy {
  ProblemCopy({
    required this.problemId,
    required this.nameKey,
    required List<String> typicalSignsKeys,
    required List<LookAlike> lookAlikes,
    this.descriptionKey,
    List<GalleryPhoto> photos = const [],
  }) : typicalSignsKeys = List.unmodifiable(typicalSignsKeys),
       lookAlikes = List.unmodifiable(lookAlikes),
       photos = List.unmodifiable(photos);

  final String problemId;
  final String nameKey;
  final List<String> typicalSignsKeys;

  // "What I ruled out, and why" (PRD §10.7).
  final List<LookAlike> lookAlikes;

  // The disease details page's paragraph (amendment-04 §2.4). Null in older packs.
  final String? descriptionKey;

  // This problem's Gallery photos, in the pack's order.
  final List<GalleryPhoto> photos;
}

// A district, upazila or union. Union-level location only (PRD §20).
final class Place {
  Place({
    required this.id,
    required this.nameKey,
    List<Place> children = const [],
  }) : children = List.unmodifiable(children);

  final String id;
  final String nameKey;
  final List<Place> children;
}

final class PackCopy {
  PackCopy({
    required this.contentVersion,
    required this.language,
    required this.callCentre,
    required List<Place> districts,
    required Map<String, CopyLine> lines,
    required Map<String, ProblemCopy> problems,
  }) : districts = List.unmodifiable(districts),
       _lines = Map.unmodifiable(lines),
       _problems = Map.unmodifiable(problems);

  final String contentVersion;
  final String language;
  final String? callCentre;
  final List<Place> districts;
  final Map<String, CopyLine> _lines;
  final Map<String, ProblemCopy> _problems;

  // Every problem's photos, one from each problem in turn, so neighbouring photos show
  // different problems (phase-2a decision P2a-9). The same order every time.
  late final List<GalleryPhoto> gallery = _takeTurns([
    for (final problem in _problems.values) problem.photos,
  ]);

  CopyLine? line(String key) => _lines[key];

  ProblemCopy? problem(String problemId) => _problems[problemId];

  static List<GalleryPhoto> _takeTurns(List<List<GalleryPhoto>> lists) {
    final longest = lists.fold(
      0,
      (most, list) => list.length > most ? list.length : most,
    );
    return List.unmodifiable([
      for (var i = 0; i < longest; i++)
        for (final list in lists)
          if (i < list.length) list[i],
    ]);
  }
}

abstract interface class Catalogue {
  // The pack a new case opens with.
  String get activeVersion;

  // Null when that pack version is not installed on this device.
  Future<PackCopy?> forVersion(String contentVersion);
}
```

In `mobile/packages/fd_content/lib/src/pack_source.dart`, add to `PackSource` after `audioUri`:

```dart
  // Where a screen finds a Gallery photo the pack lists, e.g. images/<sha256>.jpg.
  Uri imageUri(String path);
```

and to `DirectoryPackSource`:

```dart
  @override
  Uri imageUri(String path) => Uri.file('${root.path}/$path');
```

In `mobile/apps/farmer_app/lib/bootstrap/asset_pack_source.dart`, add:

```dart
  @override
  Uri imageUri(String path) => Uri(scheme: 'asset', path: '$root/$path');
```

In `mobile/packages/fd_content/lib/src/built_pack.dart`, change the problems map in `BuiltPack.parse` to pass the source:

```dart
      problems: {
        for (final MapEntry(key: id, value: p) in _map(
          json['problems'],
        ).entries)
          id: _problem(id, _map(p), source),
      },
```

and replace `_problem`:

```dart
  static ProblemCopy _problem(
    String id,
    Map<String, Object?> p,
    PackSource source,
  ) => ProblemCopy(
    problemId: id,
    nameKey: p['name_key']! as String,
    typicalSignsKeys: _strings(p['typical_signs_keys']),
    lookAlikes: [
      for (final l in _list(p['look_alikes']))
        LookAlike(
          problemId: _map(l)['problem_id']! as String,
          whyKey: _map(l)['why_key']! as String,
        ),
    ],
    descriptionKey: p['description_key'] as String?,
    photos: [
      for (final photo in (p['gallery'] as List?) ?? const [])
        GalleryPhoto(
          key: _map(photo)['key']! as String,
          problemId: id,
          imageUri: source.imageUri(_map(photo)['file']! as String),
          credit: '${_map(photo)['credit']} (${_map(photo)['licence']})',
        ),
    ],
  );
```

- [ ] **Step 4: Run the tests**

Run: `cd mobile/packages/fd_application && fvm dart test && cd ../fd_content && fvm dart test && cd ../.. && fvm flutter analyze packages apps tool test`
Expected: all pass; `No issues found!`.

- [ ] **Step 5: Commit**

```bash
git add mobile/packages/fd_application/lib/src/content/ports/catalogue.dart \
  mobile/packages/fd_application/test/content/pack_copy_test.dart \
  mobile/packages/fd_content/lib/src mobile/packages/fd_content/test/pack_shelf_test.dart \
  mobile/apps/farmer_app/lib/bootstrap/asset_pack_source.dart
git commit -m "feat(content): pack photos and descriptions reach the app's copy"
```

---

### Task 3: `GalleryMatch`, which disease the marked photos point to

A pure rule in `fd_domain`: fewer than 3 marks asks for more; otherwise the problem with the most marks wins, and a tie is handed back to the farmer.

**Files:**
- Create: `mobile/packages/fd_domain/lib/src/gallery/gallery_match.dart`
- Modify: `mobile/packages/fd_domain/lib/fd_domain.dart` (export)
- Test: `mobile/packages/fd_domain/test/gallery/gallery_match_test.dart`

**Interfaces:**
- Consumes: `listEquals` from `fd_domain/lib/src/list_equality.dart`.
- Produces (exported from `package:fd_domain/fd_domain.dart`):
  - `sealed class GalleryVerdict`
  - `final class GalleryNeedsMarks extends GalleryVerdict { const GalleryNeedsMarks(int missing); }`
  - `final class GalleryPointsTo extends GalleryVerdict { const GalleryPointsTo(String problemId); }`
  - `final class GalleryTie extends GalleryVerdict { GalleryTie(List<String> problemIds); }` (first-marked first)
  - `abstract final class GalleryMatch { static const marksNeeded = 3; static GalleryVerdict decide(List<String> marked); }`: `marked` is each marked photo's problem id, in marking order.

- [ ] **Step 1: Write the failing test**

`mobile/packages/fd_domain/test/gallery/gallery_match_test.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('asks for more until three photos are marked', () {
    expect(GalleryMatch.decide(const []), const GalleryNeedsMarks(3));
    expect(GalleryMatch.decide(const ['blb', 'blb']), const GalleryNeedsMarks(1));
  });

  test('three marks of one disease point to it', () {
    expect(
      GalleryMatch.decide(const ['blb', 'blb', 'blb']),
      const GalleryPointsTo('blb'),
    );
  });

  test('the disease with the most marks wins', () {
    expect(
      GalleryMatch.decide(const ['blb', 'brown_spot', 'blb']),
      const GalleryPointsTo('blb'),
    );
  });

  test('marks past three count too', () {
    expect(
      GalleryMatch.decide(const [
        'brown_spot',
        'blb',
        'brown_spot',
        'blb',
        'brown_spot',
      ]),
      const GalleryPointsTo('brown_spot'),
    );
  });

  test('three different diseases are a tie, first-marked first', () {
    expect(
      GalleryMatch.decide(const ['tungro', 'blb', 'brown_spot']),
      GalleryTie(const ['tungro', 'blb', 'brown_spot']),
    );
  });

  test('a tie leaves out the diseases with fewer marks', () {
    expect(
      GalleryMatch.decide(const ['blb', 'brown_spot', 'brown_spot', 'blb', 'tungro']),
      GalleryTie(const ['blb', 'brown_spot']),
    );
  });
}
```

- [ ] **Step 2: Run it to see it fail**

Run: `cd mobile/packages/fd_domain && fvm dart test test/gallery/gallery_match_test.dart`
Expected: FAIL to compile. `GalleryMatch` isn't defined.

- [ ] **Step 3: Implement**

`mobile/packages/fd_domain/lib/src/gallery/gallery_match.dart`:

```dart
import 'dart:math' as math;

import '../list_equality.dart';

// Which disease the farmer's marked Gallery photos point to (amendment-04 G3, phase-2a
// decision P2a-4). Each photo shows one problem; the problem with the most marks wins,
// and a tie goes back to the farmer. Not a diagnosis: no case, no band (P2a-5).
sealed class GalleryVerdict {
  const GalleryVerdict();
}

final class GalleryNeedsMarks extends GalleryVerdict {
  const GalleryNeedsMarks(this.missing);

  final int missing;

  @override
  bool operator ==(Object other) =>
      other is GalleryNeedsMarks && other.missing == missing;

  @override
  int get hashCode => missing.hashCode;

  @override
  String toString() => 'GalleryNeedsMarks($missing)';
}

final class GalleryPointsTo extends GalleryVerdict {
  const GalleryPointsTo(this.problemId);

  final String problemId;

  @override
  bool operator ==(Object other) =>
      other is GalleryPointsTo && other.problemId == problemId;

  @override
  int get hashCode => problemId.hashCode;

  @override
  String toString() => 'GalleryPointsTo($problemId)';
}

// Two or more problems share the most marks, in the order each was first marked.
final class GalleryTie extends GalleryVerdict {
  GalleryTie(List<String> problemIds) : problemIds = List.unmodifiable(problemIds);

  final List<String> problemIds;

  @override
  bool operator ==(Object other) =>
      other is GalleryTie && listEquals(other.problemIds, problemIds);

  @override
  int get hashCode => Object.hashAll(problemIds);

  @override
  String toString() => 'GalleryTie($problemIds)';
}

abstract final class GalleryMatch {
  static const marksNeeded = 3;

  // [marked] holds each marked photo's problem id, in the order they were marked.
  static GalleryVerdict decide(List<String> marked) {
    if (marked.length < marksNeeded) {
      return GalleryNeedsMarks(marksNeeded - marked.length);
    }
    // A map keeps insertion order, so ties come out first-marked first.
    final counts = <String, int>{};
    for (final problemId in marked) {
      counts[problemId] = (counts[problemId] ?? 0) + 1;
    }
    final most = counts.values.reduce(math.max);
    final top = [
      for (final MapEntry(:key, :value) in counts.entries)
        if (value == most) key,
    ];
    return top.length == 1 ? GalleryPointsTo(top.single) : GalleryTie(top);
  }
}
```

In `mobile/packages/fd_domain/lib/fd_domain.dart`, add in alphabetical order with the other exports:

```dart
export 'src/gallery/gallery_match.dart';
```

- [ ] **Step 4: Run the tests**

Run: `cd mobile/packages/fd_domain && fvm dart test && fvm dart analyze && cd ../.. && fvm dart run tool/check_layers.dart`
Expected: all pass; no issues; `check_layers: OK`.

- [ ] **Step 5: Commit**

```bash
git add mobile/packages/fd_domain/lib/src/gallery mobile/packages/fd_domain/lib/fd_domain.dart \
  mobile/packages/fd_domain/test/gallery
git commit -m "feat(domain): GalleryMatch decides which disease the marked photos point to"
```

---

### Task 4: the disease details page, and a chooser for a tie

A new page, separate from the result screen, shows these from top to bottom:
1. the disease's name and its first photo;
2. the "matched by pictures" line;
3. the description;
4. directly below it, the call-centre number in Bangla digits, with a call button;
5. the typical signs;
6. the treatment's free steps only, then "ask the call centre whether medicine is needed";
7. a button that opens the camera.

A second page lists only the tied diseases when the marks point to more than one.

**Files:**
- Modify: `mobile/packages/fd_ui_kit/lib/src/digits.dart`, `mobile/packages/fd_ui_kit/test/digits_test.dart`
- Create: `mobile/packages/fd_farmer_ui/lib/src/app/pack_photo.dart`
- Create: `mobile/packages/fd_farmer_ui/lib/features/disease/presentation/disease_screen.dart`, `…/which_disease_screen.dart`
- Modify: `mobile/packages/fd_farmer_ui/lib/src/app/{ui_keys,router,providers}.dart`, `mobile/packages/fd_farmer_ui/lib/fd_farmer_ui.dart`
- Test: `mobile/packages/fd_farmer_ui/test/features/disease_test.dart` (new), `mobile/packages/fd_farmer_ui/test/support/harness.dart`, `mobile/packages/fd_farmer_ui/test/features/floors_test.dart`

**Interfaces:**
- Consumes:
  - `GalleryPhoto`, `ProblemCopy.descriptionKey` and `ProblemCopy.photos` (Task 2);
  - `AgronomyRules.activeVersion`, `AgronomyRules.forVersion`, `CaseRules.treatmentFor`, `TreatmentTemplate.steps`, `StepKind` (existing);
  - `dialerProvider` (existing). Not `askAPerson`, which Phase 2c turns into the escalation ladder (P2a-13).
- Produces:
  - `String banglaNumerals(String s)` (fd_ui_kit);
  - `Routes.disease(String problemId)` → `'/disease/$problemId'`; `Routes.which` = `'/which'`, which takes `extra: List<String>`;
  - `packPhotoProvider`: `Provider<Widget Function(Uri)>`;
  - `class PackPhotoFrame extends ConsumerWidget { const PackPhotoFrame(Uri uri, {Key? key, double? height}); }`;
  - `UiKeys.galleryPhoto`, `galleryWhich`, `galleryEmpty`, `diseaseMatched`, `diseaseAbout`, `diseaseCallCentre`, `diseaseFirstSteps`, `diseaseMedicine`, `diseaseTakePhoto`;
  - the harness's `galleryCopy()`, `galleryPhoto(problemId, name)`, `photoUri(name)`;
  - keys `disease-description`, `disease-call-centre`, `call-centre-number`, `disease-first-steps`, `take-photo`, `which-<problemId>`.

- [ ] **Step 1: Write the failing tests**

In `mobile/packages/fd_ui_kit/test/digits_test.dart`, add inside `main()`:

```dart
  test('writes a phone number in Bangla digits, keeping its leading zero', () {
    expect(banglaNumerals('16123'), '১৬১২৩');
    expect(banglaNumerals('01712'), '০১৭১২');
    expect(banglaNumerals('+880'), '+৮৮০');
  });
```

In `mobile/packages/fd_farmer_ui/test/support/harness.dart`, add after `resultCopy()`:

```dart
// A pack photo as tests see it: a keyed box, so a finder can tell which photo is on
// screen without decoding an image (phase-2a decision P2a-8).
Widget testPhoto(Uri uri) => SizedBox.expand(key: ValueKey(uri));

Uri photoUri(String name) => Uri.parse('asset:photos/$name.jpg');

GalleryPhoto galleryPhoto(String problemId, String name) => GalleryPhoto(
  key: 'photo.$name',
  problemId: problemId,
  imageUri: photoUri(name),
  credit: 'test',
);

// The fixture pack's three diseases with photos (amendment-04). The Gallery shows
// blb.1, brown_spot.1, tungro.1, blb.2, brown_spot.2.
PackCopy galleryCopy() => testCopy(
  extraKeys: const [
    'problem.blb.name',
    'problem.blb.sign.margin',
    'problem.blb.description',
    'problem.brown_spot.name',
    'problem.brown_spot.sign.rings',
    'problem.brown_spot.description',
    'problem.tungro.name',
    'problem.tungro.sign.yellow_orange',
    'problem.tungro.description',
    'treatment.blb.step.drain',
    'treatment.blb.step.remove',
    'treatment.blb.step.copper',
  ],
  problems: {
    'bacterial_leaf_blight': ProblemCopy(
      problemId: 'bacterial_leaf_blight',
      nameKey: 'problem.blb.name',
      typicalSignsKeys: const ['problem.blb.sign.margin'],
      lookAlikes: const [],
      descriptionKey: 'problem.blb.description',
      photos: [
        galleryPhoto('bacterial_leaf_blight', 'blb.1'),
        galleryPhoto('bacterial_leaf_blight', 'blb.2'),
      ],
    ),
    'brown_spot': ProblemCopy(
      problemId: 'brown_spot',
      nameKey: 'problem.brown_spot.name',
      typicalSignsKeys: const ['problem.brown_spot.sign.rings'],
      lookAlikes: const [],
      descriptionKey: 'problem.brown_spot.description',
      photos: [
        galleryPhoto('brown_spot', 'brown_spot.1'),
        galleryPhoto('brown_spot', 'brown_spot.2'),
      ],
    ),
    'tungro': ProblemCopy(
      problemId: 'tungro',
      nameKey: 'problem.tungro.name',
      typicalSignsKeys: const ['problem.tungro.sign.yellow_orange'],
      lookAlikes: const [],
      descriptionKey: 'problem.tungro.description',
      photos: [galleryPhoto('tungro', 'tungro.1')],
    ),
  },
);
```

In `pumpApp`'s `overrides:`, add after `dialerProvider.overrideWithValue(…)`:

```dart
        packPhotoProvider.overrideWithValue(testPhoto),
```

Create `mobile/packages/fd_farmer_ui/test/features/disease_test.dart`:

```dart
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

const blb = 'bacterial_leaf_blight';

Future<void> openDisease(
  WidgetTester tester,
  String problemId, {
  FakeVoice? voice,
  FakeDialer? dialer,
}) async {
  tallScreen(tester);
  await pumpApp(tester, copy: galleryCopy(), voice: voice, dialer: dialer);
  await go(tester, Routes.disease(problemId));
}

void main() {
  testWidgets(
    'says the name, that pictures matched it, the description, then the number',
    (tester) async {
      final voice = FakeVoice();
      await openDisease(tester, blb, voice: voice);

      expect(
        voice.said,
        containsAllInOrder([
          'problem.blb.name',
          UiKeys.diseaseMatched,
          'problem.blb.description',
          UiKeys.diseaseCallCentre,
        ]),
      );
    },
  );

  testWidgets(
    'the call-centre number sits directly below the description, in Bangla digits',
    (tester) async {
      await openDisease(tester, blb);

      final description = tester.getRect(
        find.byKey(const Key('disease-description')),
      );
      final callCentre = tester.getRect(
        find.byKey(const Key('disease-call-centre')),
      );
      expect(callCentre.top, greaterThan(description.bottom));
      expect(
        callCentre.top - description.bottom,
        lessThanOrEqualTo(FasolSize.gap + 1),
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('call-centre-number'))).data,
        '১৬১২৩',
      );
    },
  );

  testWidgets("calling dials the pack's number", (tester) async {
    final dialer = FakeDialer();
    await openDisease(tester, blb, dialer: dialer);

    await tester.tap(find.byKey(const Key('call-centre')));

    expect(dialer.dialled, ['16123']);
  });

  testWidgets('only free steps show, never a medicine to buy', (tester) async {
    await openDisease(tester, blb);

    expect(find.text(bn('treatment.blb.step.drain')), findsOneWidget);
    expect(find.text(bn('treatment.blb.step.remove')), findsOneWidget);
    expect(find.text(bn('treatment.blb.step.copper')), findsNothing);
    expect(find.text(bn(UiKeys.diseaseMedicine)), findsOneWidget);
  });

  testWidgets('a disease without a treatment still points to the call centre', (
    tester,
  ) async {
    await openDisease(tester, 'brown_spot');

    expect(find.byKey(const Key('disease-first-steps')), findsNothing);
    expect(find.text(bn(UiKeys.diseaseMedicine)), findsOneWidget);
    expect(find.byKey(const Key('call-centre')), findsOneWidget);
  });

  testWidgets("shows the disease's first photo", (tester) async {
    await openDisease(tester, blb);

    expect(find.byKey(ValueKey(photoUri('blb.1'))), findsOneWidget);
  });

  testWidgets('shows no confidence picture: it is not a diagnosis', (
    tester,
  ) async {
    await openDisease(tester, blb);

    expect(find.byType(BandPicture), findsNothing);
  });

  testWidgets('"take a leaf photo" opens the camera', (tester) async {
    await openDisease(tester, blb);

    await tester.tap(find.byKey(const Key('take-photo')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.capture);
  });

  testWidgets(
    'a tie lists only the tied diseases, and opens the one picked',
    (tester) async {
      final voice = FakeVoice();
      await pumpApp(tester, copy: galleryCopy(), voice: voice);
      await go(tester, Routes.which, extra: const ['tungro', blb]);

      expect(
        voice.said,
        containsAllInOrder([
          UiKeys.galleryWhich,
          'problem.tungro.name',
          'problem.blb.name',
        ]),
      );
      expect(find.byKey(const Key('which-brown_spot')), findsNothing);

      await tester.tap(find.byKey(const Key('which-$blb')));
      await tester.pumpAndSettle();

      expect(location(tester), Routes.disease(blb));
    },
  );
}
```

In `mobile/packages/fd_farmer_ui/test/features/floors_test.dart`, add at the end of `main()`:

```dart
  for (final problemId in ['bacterial_leaf_blight', 'brown_spot']) {
    testWidgets(
      'the disease details page, $problemId',
      (tester) => expectFloorsAfter(tester, () async {
        tallScreen(tester);
        await pumpApp(tester, copy: galleryCopy());
        await go(tester, Routes.disease(problemId));
      }),
    );
  }

  testWidgets(
    'the which-disease chooser',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester, copy: galleryCopy());
      await go(
        tester,
        Routes.which,
        extra: const ['tungro', 'bacterial_leaf_blight'],
      );
    }),
  );
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden test/features/disease_test.dart`
Expected: FAIL to compile: `Routes.disease`, `Routes.which` and `packPhotoProvider` aren't defined. (`GalleryPhoto` is: `harness.dart` already imports `fd_application`, which exports it since Task 2.)

- [ ] **Step 3: Implement**

`mobile/packages/fd_ui_kit/lib/src/digits.dart`:

```dart
const _bangla = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

String banglaDigits(int n) => banglaNumerals(n.toString());

// A number as written, such as a phone number with a leading zero, in Bangla digits.
// Anything that isn't a digit stays as it is.
String banglaNumerals(String s) => [
  for (final unit in s.codeUnits)
    unit >= 0x30 && unit <= 0x39
        ? _bangla[unit - 0x30]
        : String.fromCharCode(unit),
].join();
```

`mobile/packages/fd_farmer_ui/lib/src/app/pack_photo.dart`:

```dart
import 'dart:io';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'ui_keys.dart';

// How the app shows a pack photo: an asset: URI from the baseline in the app's assets,
// a file: URI from an installed update (like CopyLine.audioUri). The whole photo, never
// cropped (phase-2a decision P2a-8).
Widget packPhoto(Uri uri) {
  final ImageProvider image = uri.scheme == 'asset'
      ? AssetImage(uri.path)
      : FileImage(File.fromUri(uri));
  return Image(
    image: image,
    fit: BoxFit.contain,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) => const Center(
      child: Icon(Icons.image_not_supported_outlined, size: 48),
    ),
  );
}

// A pack photo on a quiet, rounded frame, labelled for TalkBack. With no height it
// fills its parent (the Gallery); with one, it's that tall (the details page).
class PackPhotoFrame extends ConsumerWidget {
  const PackPhotoFrame(this.uri, {super.key, this.height});

  final Uri uri;
  final double? height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FasolColors.of(context);
    return Semantics(
      image: true,
      label: SpokenScope.of(context).line(UiKeys.galleryPhoto).text,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FasolSize.cardRadius),
        child: ColoredBox(
          color: c.surfaceAlt,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: ref.watch(packPhotoProvider)(uri),
          ),
        ),
      ),
    );
  }
}
```

In `mobile/packages/fd_farmer_ui/lib/src/app/providers.dart`, add `import 'package:flutter/widgets.dart';` and `import 'pack_photo.dart';`, and after `dialerProvider`:

```dart
// How a screen shows a pack photo (phase-2a decision P2a-8). Tests swap in a plain box.
final packPhotoProvider = Provider<Widget Function(Uri uri)>(
  (ref) => packPhoto,
);
```

In `mobile/packages/fd_farmer_ui/lib/src/app/ui_keys.dart`, add after `helpCallCentre`:

```dart
  static const galleryPhoto = 'ui.gallery.photo';
  static const galleryWhich = 'ui.gallery.which';
  static const galleryEmpty = 'ui.gallery.empty';
  static const diseaseMatched = 'ui.disease.matched';
  static const diseaseAbout = 'ui.disease.about';
  static const diseaseCallCentre = 'ui.disease.call_centre';
  static const diseaseFirstSteps = 'ui.disease.first_steps';
  static const diseaseMedicine = 'ui.disease.medicine';
  static const diseaseTakePhoto = 'ui.disease.take_photo';
```

and in `all`, after `helpCallCentre,`:

```dart
    galleryPhoto,
    galleryWhich,
    galleryEmpty,
    diseaseMatched,
    diseaseAbout,
    diseaseCallCentre,
    diseaseFirstSteps,
    diseaseMedicine,
    diseaseTakePhoto,
```

`mobile/packages/fd_farmer_ui/lib/features/disease/presentation/disease_screen.dart`:

```dart
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// The active pack's treatment for a problem. The details page shows only its free
// steps (amendment-04 G5).
final diseaseTreatmentProvider =
    FutureProvider.family<TreatmentTemplate?, String>((ref, problemId) async {
      final rules = ref.watch(agronomyRulesProvider);
      final pack = await rules.forVersion(rules.activeVersion);
      return pack?.treatmentFor(problemId);
    });

// A disease, as the Gallery found it (amendment-04 §2.4). Not a diagnosis: no case and
// no confidence picture (G4). Only free steps (G5), and the call centre directly below
// the description (P2a-7).
class DiseaseScreen extends ConsumerWidget {
  const DiseaseScreen({super.key, required this.problemId});

  final String problemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = ref.watch(activeCopyProvider);
    final problem = copy.problem(problemId);
    if (problem == null) {
      return const SpokenScreen(
        lines: [UiKeys.galleryEmpty],
        body: SizedBox.shrink(),
      );
    }
    final description = problem.descriptionKey;
    final number = copy.callCentre;
    final treatment = ref.watch(diseaseTreatmentProvider(problemId)).value;
    final freeSteps = [
      for (final step in treatment?.steps ?? const <TreatmentStep>[])
        if (step.kind == StepKind.free) step,
    ];
    final text = Theme.of(context).textTheme;
    return SpokenScreen(
      lines: [
        problem.nameKey,
        UiKeys.diseaseMatched,
        if (description != null) description,
        if (number != null) UiKeys.diseaseCallCentre,
      ],
      body: ListView(
        children: [
          SpokenText(problem.nameKey, style: text.headlineSmall),
          if (problem.photos.isNotEmpty) ...[
            const SizedBox(height: FasolSize.gap),
            PackPhotoFrame(problem.photos.first.imageUri, height: 200),
          ],
          const SizedBox(height: FasolSize.gap),
          const FasolCard(
            tone: CardTone.gold,
            icon: Icons.photo_library_outlined,
            speak: [UiKeys.diseaseMatched],
            child: SpokenText(UiKeys.diseaseMatched, speakOnTap: true),
          ),
          if (description != null) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              key: const Key('disease-description'),
              titleKey: UiKeys.diseaseAbout,
              icon: Icons.info_outline,
              speak: [UiKeys.diseaseAbout, description],
              child: SpokenText(description, speakOnTap: true),
            ),
          ],
          if (number != null) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              key: const Key('disease-call-centre'),
              tone: CardTone.accent,
              icon: Icons.call,
              titleKey: UiKeys.diseaseCallCentre,
              speak: const [UiKeys.diseaseCallCentre],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FasolSize.gap,
                children: [
                  Text(
                    banglaNumerals(number),
                    key: const Key('call-centre-number'),
                    style: text.headlineMedium,
                  ),
                  BigButton(
                    key: const Key('call-centre'),
                    textKey: UiKeys.helpCallCentre,
                    icon: Icons.call,
                    // Always the call centre, never Phase 2c's escalation ladder (P2a-13).
                    onPressed: () => ref.read(dialerProvider).dial(number),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          FasolCard(
            titleKey: UiKeys.resultTypicalSigns,
            speak: [UiKeys.resultTypicalSigns, ...problem.typicalSignsKeys],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final key in problem.typicalSignsKeys)
                  SpokenText(key, speakOnTap: true),
              ],
            ),
          ),
          if (freeSteps.isNotEmpty) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              key: const Key('disease-first-steps'),
              titleKey: UiKeys.diseaseFirstSteps,
              speak: [
                UiKeys.diseaseFirstSteps,
                for (final step in freeSteps) step.key,
              ],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FasolSize.gap,
                children: [
                  for (final (i, step) in freeSteps.indexed)
                    NumberedStep(
                      number: i + 1,
                      child: SpokenText(step.key, speakOnTap: true),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          const SpokenText(UiKeys.diseaseMedicine, speakOnTap: true),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('take-photo'),
            textKey: UiKeys.diseaseTakePhoto,
            icon: Icons.photo_camera,
            primary: false,
            onPressed: () => context.push(Routes.capture),
          ),
        ],
      ),
    );
  }
}
```

`mobile/packages/fd_farmer_ui/lib/features/disease/presentation/which_disease_screen.dart`:

```dart
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// The marks point to more than one disease equally (amendment-04 G3): the farmer picks.
// Only the tied diseases are listed, first-marked first, and their names are spoken.
class WhichDiseaseScreen extends ConsumerWidget {
  const WhichDiseaseScreen({super.key, required this.problemIds});

  final List<String> problemIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = ref.watch(activeCopyProvider);
    final problems = [
      for (final id in problemIds)
        if (copy.problem(id) case final problem?) problem,
    ];
    return SpokenScreen(
      lines: [UiKeys.galleryWhich, for (final p in problems) p.nameKey],
      body: ListView(
        children: [
          SpokenText(
            UiKeys.galleryWhich,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: FasolSize.gap),
          for (final problem in problems)
            ChoiceTile(
              key: Key('which-${problem.problemId}'),
              textKey: problem.nameKey,
              icon: Icons.eco_outlined,
              onTap: () => context.push(Routes.disease(problem.problemId)),
            ),
        ],
      ),
    );
  }
}
```

In `mobile/packages/fd_farmer_ui/lib/src/app/router.dart`, import both screens:

```dart
import '../../features/disease/presentation/disease_screen.dart';
import '../../features/disease/presentation/which_disease_screen.dart';
```

add to `Routes`:

```dart
  static const which = '/which';

  static String disease(String problemId) => '/disease/$problemId';
```

and, after the `Routes.result` route:

```dart
      GoRoute(
        path: '/disease/:problemId',
        builder: (_, state) =>
            DiseaseScreen(problemId: state.pathParameters['problemId']!),
      ),
      GoRoute(
        path: Routes.which,
        builder: (_, state) =>
            WhichDiseaseScreen(problemIds: state.extra! as List<String>),
      ),
```

In `mobile/packages/fd_farmer_ui/lib/fd_farmer_ui.dart`, add `export 'src/app/pack_photo.dart';` after `export 'src/app/fasol_app.dart';`.

- [ ] **Step 4: Run the tests**

```bash
cd mobile/packages/fd_ui_kit && fvm flutter test -x golden
cd ../fd_farmer_ui && fvm flutter test -x golden
cd ../.. && fvm dart run tool/check_raw_strings.dart && fvm flutter analyze packages apps tool test
cd apps/farmer_app && fvm flutter test
```

Expected: all pass; `check_raw_strings: OK`; `No issues found!`. `pack_has_every_ui_key_test` passes because Task 1 put every key in the fixture.

- [ ] **Step 5: Commit**

```bash
git add mobile/packages/fd_ui_kit/lib/src/digits.dart mobile/packages/fd_ui_kit/test/digits_test.dart \
  mobile/packages/fd_farmer_ui/lib mobile/packages/fd_farmer_ui/test
git commit -m "feat(app): the disease details page, and a chooser for a tie"
```

---

### Task 5: the Gallery tab replaces Khata; Khata's card moves under Me

Slot 2 becomes the Gallery. It shows one photo at a time, with Previous and Next. A mark button toggles "looks like my crop", and three circles fill as photos are marked. After three marks, the app says so and "রোগটি দেখুন" opens the disease, or the chooser for a tie. "Start over" clears the marks. Me gains a "আমার খাতা" row that opens Khata's labelled coming-soon card.

**Files:**
- Create: `mobile/packages/fd_farmer_ui/lib/features/gallery/presentation/gallery_marks.dart`, `…/gallery_screen.dart`
- Modify:
  - `mobile/packages/fd_farmer_ui/lib/src/app/{ui_keys,router}.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/shell/presentation/app_shell.dart`
  - `mobile/packages/fd_farmer_ui/lib/features/me/presentation/me_screen.dart`
  - `content/packs/fixture-rice/strings/bn.yaml` and `audio.lock` (remove `ui.nav.khata`)
  - `mobile/packages/fd_content/test/fixtures/baseline/` (rebuilt)
- Test:
  - `mobile/packages/fd_farmer_ui/test/features/gallery_test.dart` (new);
  - `mobile/packages/fd_farmer_ui/test/features/{shell,me,restyle,floors}_test.dart`.

**Interfaces:**
- Consumes: `GalleryMatch`, `GalleryVerdict` and its three subclasses (Task 3); `PackCopy.gallery` (Task 2); `PackPhotoFrame`, `Routes.disease`, `Routes.which` and the harness helpers (Task 4).
- Produces:
  - `Routes.gallery` = `'/gallery'`; `Routes.meKhata` = `'/me/khata'`. `Routes.khata` is removed.
  - `galleryMarksProvider`: `NotifierProvider<GalleryMarks, List<String>>`, holding photo keys in marking order.
  - `UiKeys.navGallery` replaces `navKhata`. New: `galleryIntro`, `galleryPrevious`, `galleryNext`, `galleryMatch`, `galleryUnmatch`, `galleryNeedThree`, `galleryReady`, `galleryViewDisease`, `galleryStartOver`, `meKhata`.
  - Keys: `tab-gallery`, `gallery-photo`, `gallery-previous`, `gallery-next`, `gallery-mark`, `gallery-marked-badge`, `mark-slot-0`…`mark-slot-2`, `gallery-start-over`, `view-disease`, `me-khata`.

- [ ] **Step 1: Write the failing tests**

Create `mobile/packages/fd_farmer_ui/test/features/gallery_test.dart`:

```dart
import 'package:fd_application/testing.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> openGallery(WidgetTester tester, {FakeVoice? voice}) async {
  await pumpApp(tester, copy: galleryCopy(), voice: voice);
  await tester.tap(find.byKey(const Key('tab-gallery')));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Finder photo(String name) => find.byKey(ValueKey(photoUri(name)));

bool enabled(WidgetTester tester, String key) =>
    tester
        .widget<ButtonStyleButton>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        )
        .onPressed !=
    null;

// Marks blb.1, blb.2 and brown_spot.2: two marks for leaf blight, one for brown spot.
Future<void> markThreeForBlb(WidgetTester tester) async {
  await tapKey(tester, 'gallery-mark');
  for (var i = 0; i < 3; i++) {
    await tapKey(tester, 'gallery-next');
  }
  await tapKey(tester, 'gallery-mark');
  await tapKey(tester, 'gallery-next');
  await tapKey(tester, 'gallery-mark');
}

void main() {
  testWidgets('the second tab is the Gallery, and it says how it works', (
    tester,
  ) async {
    final voice = FakeVoice();
    await openGallery(tester, voice: voice);

    expect(location(tester), Routes.gallery);
    expect(voice.said, contains(UiKeys.galleryIntro));
    expect(photo('blb.1'), findsOneWidget);
  });

  testWidgets('Next and Previous show one photo at a time', (tester) async {
    await openGallery(tester);

    expect(enabled(tester, 'gallery-previous'), isFalse);
    await tapKey(tester, 'gallery-next');
    expect(photo('brown_spot.1'), findsOneWidget);
    expect(photo('blb.1'), findsNothing);

    for (var i = 0; i < 3; i++) {
      await tapKey(tester, 'gallery-next');
    }
    expect(photo('brown_spot.2'), findsOneWidget);
    expect(enabled(tester, 'gallery-next'), isFalse);

    await tapKey(tester, 'gallery-previous');
    expect(photo('blb.2'), findsOneWidget);
  });

  testWidgets('View Disease opens after the third mark, and says so', (
    tester,
  ) async {
    final voice = FakeVoice();
    await openGallery(tester, voice: voice);

    expect(enabled(tester, 'view-disease'), isFalse);
    await markThreeForBlb(tester);

    expect(enabled(tester, 'view-disease'), isTrue);
    expect(voice.said.last, UiKeys.galleryReady);
    await tapKey(tester, 'view-disease');
    expect(location(tester), Routes.disease('bacterial_leaf_blight'));
  });

  testWidgets('a second tap takes a mark back', (tester) async {
    await openGallery(tester);

    await tapKey(tester, 'gallery-mark');
    expect(find.byKey(const Key('gallery-marked-badge')), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byKey(const Key('mark-slot-0'))).icon,
      Icons.check_circle,
    );

    await tapKey(tester, 'gallery-mark');
    expect(find.byKey(const Key('gallery-marked-badge')), findsNothing);
    expect(
      tester.widget<Icon>(find.byKey(const Key('mark-slot-0'))).icon,
      Icons.radio_button_unchecked,
    );
  });

  testWidgets('three photos of three diseases ask which one', (tester) async {
    await openGallery(tester);

    await tapKey(tester, 'gallery-mark');
    await tapKey(tester, 'gallery-next');
    await tapKey(tester, 'gallery-mark');
    await tapKey(tester, 'gallery-next');
    await tapKey(tester, 'gallery-mark');
    await tapKey(tester, 'view-disease');

    expect(location(tester), Routes.which);
    for (final id in ['bacterial_leaf_blight', 'brown_spot', 'tungro']) {
      expect(find.byKey(Key('which-$id')), findsOneWidget, reason: id);
    }
  });

  testWidgets(
    'marks stay while the farmer reads the disease; start over clears them',
    (tester) async {
      await openGallery(tester);
      await markThreeForBlb(tester);
      await tapKey(tester, 'view-disease');

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(enabled(tester, 'view-disease'), isTrue);

      await tapKey(tester, 'gallery-start-over');
      expect(enabled(tester, 'view-disease'), isFalse);
      expect(photo('blb.1'), findsOneWidget);
    },
  );

  testWidgets('with no photos in the pack, the Gallery says so', (
    tester,
  ) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);
    await tapKey(tester, 'tab-gallery');

    expect(voice.said, contains(UiKeys.galleryEmpty));
    expect(find.text(bn(UiKeys.galleryEmpty)), findsOneWidget);
  });

  testWidgets('the Gallery opens no case', (tester) async {
    final store = InMemoryCaseEventStore();
    await pumpApp(tester, copy: galleryCopy(), store: store);
    await tapKey(tester, 'tab-gallery');
    await markThreeForBlb(tester);
    await tapKey(tester, 'view-disease');

    expect(await store.waiting(), 0);
  });
}
```

`InMemoryCaseEventStore.waiting()` (the `SyncBacklog` port) counts events the server hasn't accepted plus photos not yet uploaded, so 0 means the Gallery wrote nothing.

In `mobile/packages/fd_farmer_ui/test/features/shell_test.dart`, replace `'tab-khata'` with `'tab-gallery'` in the first test, rename that test `'the bar has Home, Gallery, Diagnose, Help and Me'`, and replace the last test (`'Khata is labelled, and says it is coming soon'`) with:

```dart
  testWidgets('the second tab is labelled Gallery', (tester) async {
    await pumpApp(tester);

    expect(
      find.descendant(
        of: find.byKey(const Key('tab-gallery')),
        matching: find.text(bn(UiKeys.navGallery)),
      ),
      findsOneWidget,
    );
  });
```

In `mobile/packages/fd_farmer_ui/test/features/me_test.dart`, add inside `main()`:

```dart
  testWidgets('my khata is labelled, and says it is coming soon', (
    tester,
  ) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);
    await openMe(tester);

    await tester.tap(find.byKey(const Key('me-khata')));
    await tester.pumpAndSettle();

    expect(location(tester), Routes.meKhata);
    expect(
      voice.said,
      containsAllInOrder([UiKeys.meKhata, UiKeys.comingSoon]),
    );
  });
```

In `mobile/packages/fd_farmer_ui/test/features/restyle_test.dart`, replace the test `'khata says "coming soon" on a quiet card'` with:

```dart
  testWidgets('my khata says "coming soon" on a quiet card', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab-me')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('me-khata')));
    await tester.pumpAndSettle();

    expect(tester.widget<FasolCard>(find.byType(FasolCard)).tone, CardTone.alt);
  });
```

In `mobile/packages/fd_farmer_ui/test/features/floors_test.dart`, change `for (final tab in ['tab-khata', 'tab-help', 'tab-me'])` to `for (final tab in ['tab-gallery', 'tab-help', 'tab-me'])`, and add at the end of `main()`:

```dart
  testWidgets(
    'the gallery, three photos marked',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester, copy: galleryCopy());
      await tester.tap(find.byKey(const Key('tab-gallery')));
      await tester.pumpAndSettle();
      for (final key in [
        'gallery-mark',
        'gallery-next',
        'gallery-mark',
        'gallery-next',
        'gallery-mark',
      ]) {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }
    }),
  );

  testWidgets(
    'my khata',
    (tester) => expectFloorsAfter(tester, () async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('tab-me')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('me-khata')));
      await tester.pumpAndSettle();
    }),
  );
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden test/features/gallery_test.dart test/features/shell_test.dart test/features/me_test.dart`
Expected: FAIL. There's no `tab-gallery`, no `Routes.gallery`, and no `me-khata`.

- [ ] **Step 3: Implement**

`mobile/packages/fd_farmer_ui/lib/features/gallery/presentation/gallery_marks.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The photos the farmer marked, by key, in the order they were marked. In memory only:
// nothing to keep or sync (phase-2a decision P2a-10). "Start over" or a restart
// clears it.
final galleryMarksProvider = NotifierProvider<GalleryMarks, List<String>>(
  GalleryMarks.new,
);

class GalleryMarks extends Notifier<List<String>> {
  @override
  List<String> build() => const [];

  void toggle(String photoKey) => state = state.contains(photoKey)
      ? [
          for (final key in state)
            if (key != photoKey) key,
        ]
      : [...state, photoKey];

  void clear() => state = const [];
}
```

`mobile/packages/fd_farmer_ui/lib/features/gallery/presentation/gallery_screen.dart`:

```dart
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import 'gallery_marks.dart';

// The second tab (amendment-04): the pack's disease photos, one at a time. The farmer
// marks the ones that look like their crop; three marks open the disease they point
// to. Opens no case and writes no event (P2a-5).
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  var _index = 0;

  void _toggle(GalleryPhoto photo, List<GalleryPhoto> gallery) {
    final marks = ref.read(galleryMarksProvider.notifier);
    final before = _verdict(ref.read(galleryMarksProvider), gallery);
    marks.toggle(photo.key);
    final after = _verdict(ref.read(galleryMarksProvider), gallery);
    // Say so the moment the third mark opens View Disease.
    if (before is GalleryNeedsMarks && after is! GalleryNeedsMarks) {
      SpokenScope.of(context).play(const [UiKeys.galleryReady]);
    }
  }

  void _startOver() {
    ref.read(galleryMarksProvider.notifier).clear();
    setState(() => _index = 0);
  }

  void _viewDisease(GalleryVerdict verdict) {
    switch (verdict) {
      case GalleryNeedsMarks():
        return;
      case GalleryPointsTo(:final problemId):
        context.push(Routes.disease(problemId));
      case GalleryTie(:final problemIds):
        context.push(Routes.which, extra: problemIds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gallery = ref.watch(activeCopyProvider).gallery;
    if (gallery.isEmpty) {
      return const SpokenScreen(
        lines: [UiKeys.galleryEmpty],
        body: FasolCard(
          tone: CardTone.alt,
          icon: Icons.photo_library_outlined,
          speak: [UiKeys.galleryEmpty],
          child: SpokenText(UiKeys.galleryEmpty, speakOnTap: true),
        ),
      );
    }
    final index = _index < gallery.length ? _index : 0;
    final photo = gallery[index];
    final marks = ref.watch(galleryMarksProvider);
    final marked = marks.contains(photo.key);
    final verdict = _verdict(marks, gallery);
    final ready = verdict is! GalleryNeedsMarks;
    return SpokenScreen(
      lines: const [UiKeys.galleryIntro],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                PackPhotoFrame(photo.imageUri, key: const Key('gallery-photo')),
                if (marked)
                  const PositionedDirectional(
                    top: 12,
                    end: 12,
                    child: _MarkedBadge(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.gap),
          Row(
            spacing: FasolSize.gap,
            children: [
              Expanded(
                child: BigButton(
                  key: const Key('gallery-previous'),
                  textKey: UiKeys.galleryPrevious,
                  icon: Icons.chevron_left,
                  primary: false,
                  onPressed: index == 0
                      ? null
                      : () => setState(() => _index = index - 1),
                ),
              ),
              Expanded(
                child: BigButton(
                  key: const Key('gallery-next'),
                  textKey: UiKeys.galleryNext,
                  icon: Icons.chevron_right,
                  primary: false,
                  onPressed: index == gallery.length - 1
                      ? null
                      : () => setState(() => _index = index + 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('gallery-mark'),
            textKey: marked ? UiKeys.galleryUnmatch : UiKeys.galleryMatch,
            icon: marked
                ? Icons.remove_circle_outline
                : Icons.check_circle_outline,
            primary: !marked,
            onPressed: () => _toggle(photo, gallery),
          ),
          const SizedBox(height: FasolSize.gap),
          _MarkCount(
            marks: marks.length,
            ready: ready,
            onStartOver: marks.isEmpty ? null : _startOver,
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('view-disease'),
            textKey: UiKeys.galleryViewDisease,
            icon: Icons.visibility_outlined,
            onPressed: ready ? () => _viewDisease(verdict) : null,
          ),
        ],
      ),
    );
  }
}

GalleryVerdict _verdict(List<String> marks, List<GalleryPhoto> gallery) {
  final problemOf = {for (final p in gallery) p.key: p.problemId};
  return GalleryMatch.decide([
    for (final key in marks)
      if (problemOf[key] case final problemId?) problemId,
  ]);
}

// Three circles fill as photos are marked, beside the words for where the farmer is:
// a picture of progress, not a count to read.
class _MarkCount extends StatelessWidget {
  const _MarkCount({
    required this.marks,
    required this.ready,
    required this.onStartOver,
  });

  final int marks;
  final bool ready;
  final VoidCallback? onStartOver;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final startOver = onStartOver;
    return Row(
      children: [
        for (var i = 0; i < GalleryMatch.marksNeeded; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Icon(
              i < marks ? Icons.check_circle : Icons.radio_button_unchecked,
              key: Key('mark-slot-$i'),
              color: i < marks ? c.accentStrong : c.inkSoft,
              size: 28,
            ),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: SpokenText(
            ready ? UiKeys.galleryReady : UiKeys.galleryNeedThree,
            speakOnTap: true,
          ),
        ),
        if (startOver != null)
          TextButton(
            key: const Key('gallery-start-over'),
            style: TextButton.styleFrom(
              minimumSize: const Size(FasolSize.tap, FasolSize.tap),
            ),
            onPressed: startOver,
            child: const SpokenText(UiKeys.galleryStartOver),
          ),
      ],
    );
  }
}

class _MarkedBadge extends StatelessWidget {
  const _MarkedBadge();

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return DecoratedBox(
      key: const Key('gallery-marked-badge'),
      decoration: BoxDecoration(color: c.accentStrong, shape: BoxShape.circle),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(Icons.check, color: c.onAccent, size: 28),
      ),
    );
  }
}
```

In `mobile/packages/fd_farmer_ui/lib/src/app/ui_keys.dart`:
- replace `static const navKhata = 'ui.nav.khata';` with `static const navGallery = 'ui.nav.gallery';`, and `navKhata,` in `all` with `navGallery,`;
- add after `diseaseTakePhoto`:

```dart
  static const galleryIntro = 'ui.gallery.intro';
  static const galleryPrevious = 'ui.gallery.previous';
  static const galleryNext = 'ui.gallery.next';
  static const galleryMatch = 'ui.gallery.match';
  static const galleryUnmatch = 'ui.gallery.unmatch';
  static const galleryNeedThree = 'ui.gallery.need_three';
  static const galleryReady = 'ui.gallery.ready';
  static const galleryViewDisease = 'ui.gallery.view_disease';
  static const galleryStartOver = 'ui.gallery.start_over';
  static const meKhata = 'ui.me.khata';
```

- and in `all`, after `diseaseTakePhoto,`:

```dart
    galleryIntro,
    galleryPrevious,
    galleryNext,
    galleryMatch,
    galleryUnmatch,
    galleryNeedThree,
    galleryReady,
    galleryViewDisease,
    galleryStartOver,
    meKhata,
```

In `mobile/packages/fd_farmer_ui/lib/src/app/router.dart`:
- import `'../../features/gallery/presentation/gallery_screen.dart'`;
- in `Routes`, replace `static const khata = '/khata';` with:

```dart
  static const gallery = '/gallery';
  static const meKhata = '/me/khata';
```

- replace the second `StatefulShellBranch` (the Khata one) with:

```dart
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.gallery,
                builder: (_, _) => const GalleryScreen(),
              ),
            ],
          ),
```

- replace the Me branch's route with:

```dart
              GoRoute(
                path: Routes.me,
                builder: (_, _) => const MeScreen(),
                routes: [
                  GoRoute(
                    path: 'khata',
                    builder: (_, _) =>
                        const ComingSoonScreen(titleKey: UiKeys.meKhata),
                  ),
                ],
              ),
```

In `mobile/packages/fd_farmer_ui/lib/features/shell/presentation/app_shell.dart`, change the header comment's first line to `// Home · Gallery · Diagnose · Help · Me (amendment-04; PRD §21 had Khata). Diagnose is a`, and replace the Khata `_Tab(…)` with:

```dart
                _Tab(
                  'tab-gallery',
                  Icons.photo_library_outlined,
                  UiKeys.navGallery,
                  shell,
                  1,
                ),
```

In `mobile/packages/fd_farmer_ui/lib/features/me/presentation/me_screen.dart`:
- add `import 'package:go_router/go_router.dart';` and `import '../../../src/app/router.dart';`;
- change the header comment's last line to `// Khata sits here until Phase 3 builds it (amendment-04 G1); settings and profiles are Phase 3.`;
- add at the end of the file:

```dart
// Khata's labelled card, never placeholder data (amendment-04 G1, flows §15).
class _KhataRow extends StatelessWidget {
  const _KhataRow();

  @override
  Widget build(BuildContext context) => ChoiceTile(
    key: const Key('me-khata'),
    textKey: UiKeys.meKhata,
    icon: Icons.menu_book_outlined,
    onTap: () => context.go(Routes.meKhata),
  );
}
```

- in the connected state, make the `ListView` children `[const _KhataRow(), const SizedBox(height: FasolSize.gap), const FasolCard(…)]` (drop the list's `const` and keep the card's);
- in the connect state, add `const _KhataRow(), const SizedBox(height: FasolSize.gap),` as the first two children of its `ListView`.

Remove `ui.nav.khata` from `content/packs/fixture-rice/strings/bn.yaml` and `audio.lock` (Task 1 kept it). Rebuild the fixture:

```bash
cd content && uv run fasol-content build packs/fixture-rice --flavor dev --dest ../mobile/packages/fd_content/test/fixtures/baseline && cd .. && make pack
```

- [ ] **Step 4: Run the tests**

```bash
cd mobile/packages/fd_farmer_ui && fvm flutter test -x golden
cd ../.. && fvm dart run tool/check_raw_strings.dart && fvm flutter analyze packages apps tool test
cd apps/farmer_app && fvm flutter test
cd ../../../content && uv run pytest -q
```

Expected: all pass. The golden test still names `tab-khata`; Task 6 changes it, and it isn't run locally.

- [ ] **Step 5: Phone check (the emulator or the owner's S23), aeroplane mode on**

```bash
make pack
cd mobile/apps/farmer_app && fvm flutter run --flavor dev -d <device>
```

Check, and note the result in the task report:
- slot 2 reads গ্যালারি with a photo-album icon, and the Gallery speaks its intro;
- real photos show whole, one at a time, and Previous and Next work;
- marking three leaf-blight photos says "তিনটা ছবি মিলেছে…", and রোগটি দেখুন opens leaf blight's page;
- the call-centre number sits directly under the description, and "কল সেন্টারে ফোন করুন" opens the dialer with the number, still offline;
- marking one photo each of three diseases opens the chooser;
- আমি → আমার খাতা shows the coming-soon card.

In Android Studio, the `main.dart` run configuration needs **Build flavor: dev**.

- [ ] **Step 6: Commit**

```bash
git add mobile/packages/fd_farmer_ui content/packs/fixture-rice/strings/bn.yaml \
  content/packs/fixture-rice/audio.lock mobile/packages/fd_content/test/fixtures/baseline
git commit -m "feat(app): the Gallery tab replaces Khata; Khata's card moves under Me"
```

---

### Task 6: goldens, and closing Phase 2a

Goldens for every new screen state, CI's baselines committed after a look, and the reconciliation, status, ADR-0006 and `plan.md` docs updated.

**Files:**
- Modify: `mobile/packages/fd_farmer_ui/test/goldens/screens_golden_test.dart`
- Delete: `mobile/packages/fd_farmer_ui/test/goldens/khata.png`
- Create (from CI): `mobile/packages/fd_farmer_ui/test/goldens/{gallery,gallery_ready,gallery_empty,disease,which,me_khata}.png`
- Modify: `docs/ux/reconciliation.md`, `proposals/active/farmer-app-mvp/status.yaml`, `Project_Status.md`, `decisions/0006-content-and-model-pack-format-v1.md`, `proposals/active/farmer-app-mvp/plan.md`

**Interfaces:**
- Consumes: every screen from Tasks 4–5 and the harness helpers.
- Produces: 6 new baselines; `khata.png` is removed.

- [ ] **Step 1: The golden tests**

In `mobile/packages/fd_farmer_ui/test/goldens/screens_golden_test.dart`, change the tab loop's list to `('gallery_empty', 'tab-gallery'), ('help', 'tab-help'), ('me', 'tab-me')`, and add at the end of `main()`:

```dart
  testWidgets('gallery', (tester) async {
    phone(tester);
    await pumpApp(tester, copy: galleryCopy());
    await tester.tap(find.byKey(const Key('tab-gallery')));
    await tester.pumpAndSettle();
    await snap(tester, 'gallery');
  });

  testWidgets('gallery, three photos marked', (tester) async {
    phone(tester);
    await pumpApp(tester, copy: galleryCopy());
    await tester.tap(find.byKey(const Key('tab-gallery')));
    await tester.pumpAndSettle();
    for (final key in [
      'gallery-mark',
      'gallery-next',
      'gallery-next',
      'gallery-next',
      'gallery-mark',
      'gallery-next',
      'gallery-mark',
    ]) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
    await snap(tester, 'gallery_ready');
  });

  testWidgets('disease details', (tester) async {
    phone(tester, height: 1700);
    await pumpApp(tester, copy: galleryCopy());
    await go(tester, Routes.disease('bacterial_leaf_blight'));
    await snap(tester, 'disease');
  });

  testWidgets('which disease', (tester) async {
    phone(tester);
    await pumpApp(tester, copy: galleryCopy());
    await go(
      tester,
      Routes.which,
      extra: const ['tungro', 'bacterial_leaf_blight', 'brown_spot'],
    );
    await snap(tester, 'which');
  });

  testWidgets('my khata', (tester) async {
    phone(tester);
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('tab-me')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('me-khata')));
    await tester.pumpAndSettle();
    await snap(tester, 'me_khata');
  });
```

Delete the old baseline: `git rm mobile/packages/fd_farmer_ui/test/goldens/khata.png`.

Run: `cd mobile/packages/fd_farmer_ui && fvm flutter analyze && fvm flutter test -x golden`
Expected: `No issues found!`, and every non-golden test passes. Don't run the goldens locally (P1c-4).

- [ ] **Step 2: Commit the test, and let CI propose the baselines**

Pushing needs the owner's approval in the session.

```bash
git add mobile/packages/fd_farmer_ui/test/goldens/screens_golden_test.dart
git commit -m "test(app): goldens for the Gallery, the disease details page and my khata"
git push
```

Wait for CI on the phase PR. Expected: every job passes except `goldens`, which fails on the 6 missing baselines and uploads `goldens-proposed`.

- [ ] **Step 3: Download the proposed images and look at every new one**

```bash
run=$(gh run list --repo NeamulMorshed/foshol-doctor --branch "$(git branch --show-current)" \
  --workflow ci.yml --limit 1 --json databaseId --jq '.[0].databaseId')
rm -rf /tmp/goldens-proposed
gh run download "$run" --repo NeamulMorshed/foshol-doctor -n goldens-proposed -D /tmp/goldens-proposed
ls /tmp/goldens-proposed/fd_farmer_ui/test/goldens/
```

Expected: the files include `gallery.png`, `gallery_ready.png`, `gallery_empty.png`, `disease.png`, `which.png` and `me_khata.png`.

Check each new image:
- **gallery:** a large quiet photo frame, Previous and Next side by side, the mark button, three empty circles with their line, and রোগটি দেখুন disabled;
- **gallery_ready:** the check badge on the photo, three filled circles, the "ready" line, start over, and রোগটি দেখুন enabled;
- **disease:** name, photo frame, the gold "matched by pictures" card, the description card, then the accent call-centre card with the number directly below it, then signs, the two free steps, the medicine line and the camera button. No confidence dots, and no copper step;
- **which:** the question and three tiles;
- **me_khata:** the quiet coming-soon card.

The other baselines must be unchanged: the artifact holds them all, but `git status` after the copy below must show only the six new files.

If an image is wrong, fix the code, push, and download again. Don't commit a wrong image as the baseline.

- [ ] **Step 4: Commit the baselines**

```bash
for f in gallery gallery_ready gallery_empty disease which me_khata; do
  cp "/tmp/goldens-proposed/fd_farmer_ui/test/goldens/$f.png" mobile/packages/fd_farmer_ui/test/goldens/
done
git status --short mobile/packages/fd_farmer_ui/test/goldens/
git add mobile/packages/fd_farmer_ui/test/goldens/*.png
git commit -m "test(app): golden baselines for the Gallery and the disease details page, recorded on Linux"
git push
```

Expected: `git status` lists exactly the six new images and the deleted `khata.png`. CI's `goldens` and `ci-ok` pass.

- [ ] **Step 5: Record the phase**

In `docs/ux/reconciliation.md` §2:
- row 8c: change the **Phase** cell to `—`, the **Today** cell to `withdrawn`, and the last cell to `Withdrawn: only the Gallery tab is called গ্যালারি (amendment-04 G6)`;
- row 9: change the **Today** cell to `replaced`, and the last cell to `Replaced by the Gallery tab (amendment-04 §2.8); the describe path keeps row 11`;
- row 21: change the **IA node** cell to `আমি › আমার খাতা`, the **Today** cell to `○ (coming-soon card under Me, 2a)`, and the last cell to `Grouped by field. Moved under Me (amendment-04 G1)`;
- row 32: change the **Today** cell to `◐ (আমার খাতা placeholder, under Me) · restyled in 1c`;
- add before the `| + | *(not in the prototype)* Share preview …` row:

```markdown
| + | *(new, amendment-04)* Gallery tab | slot 2: গ্যালারি | — | 2a | ● | no | no | Pack disease photos one at a time; Previous and Next; mark the matches; 3 marks enable রোগটি দেখুন; most marks wins, and a tie asks the farmer (G3) |
| + | *(new, amendment-04)* Disease details | Gallery › disease | — | 2a | ● | no | no | Name, photo, "matched by pictures", description, the call-centre number directly below it, typical signs, free steps only, take a leaf photo. No confidence picture (G4, G5) |
```

In §3:
- append to C4's decision cell: ` Superseded by the Gallery tab (amendment-04 §2.8).`;
- replace C9's decision cell with `Withdrawn by amendment-04 G6: only the Gallery tab is called গ্যালারি`;
- add after C18:

```markdown
| C19 | The owner (2026-09-12): the second tab becomes a Gallery of disease photos | PRD §21 and IA §3.1: slot 2 is খাতা | amendment-04: slot 2 is the Gallery; Khata moves under Me, still Phase 3 |
```

In `decisions/0006-content-and-model-pack-format-v1.md`, add at the end of **Consequences**:

```markdown
- **Gallery photos (Phase 2a, amendment-04):** photos are pack content, like audio. `images.lock` maps each photo key to its sha256, source, credit and licence; `fasol-content build` copies each photo to `images/<sha256>.jpg`, and the manifest's path pattern accepts that name. Openly licensed web photos (`source: web-placeholder`) are committed in the fixture pack for development only, a narrow exception to this ADR's "binaries live in object storage"; `prod` refuses them, and also refuses a Gallery disease with fewer than 3 photos (P2a-12). Real photos come from object storage through `--image-dir`. Known limit: the phone reuses files only from installed updates, never from the baseline in the app's assets, so the first update downloads every photo again. Before the A2 photos land, reuse baseline files or split photo updates, to stay under the 3 MB budget (PRD §19).
```

In `proposals/active/farmer-app-mvp/plan.md`:
- §2.1, the `| — | **Home**` row: change `**bottom nav Home · Khata · Diagnose · Help · Me** (PRD §21)` to `**bottom nav Home · Gallery · Diagnose · Help · Me** (PRD §21 had Khata; amendment-04)`;
- §2.1, row 19: change `History (khata) grouped by field` to `History (khata, under Me since amendment-04) grouped by field`;
- §12, the phase headings, to amendment-03 §4's calendar (the follow-up amendment-03 left open):
  - Phase 1 `(weeks 3–6)` → `(weeks 3–6; code done early, then Phase 1c and the formal exit by the end of week 3, amendment-03)`;
  - Phase 2 `(weeks 7–10)` → `(weeks 4–7, amendment-03; split into 2a, 2b and 2c by amendment-04, and 2a, the Gallery, runs in weeks 1–3)`;
  - Phase 3 `(weeks 11–14)` → `(weeks 8–11, amendment-03)`;
  - after Phase 3's *Exit:* line, add the paragraph `**Phase 3.5 — UI/UX polish and usability (weeks 12–14).** See amendment-03 §7.`;
- §16, add `8. **Navigation:** slot 2 is the Gallery of pack disease photos, and Khata moves under Me (amendment-04; PRD §21).`

In `proposals/active/farmer-app-mvp/status.yaml`, replace the `phase-2a:` entry's `status:` line with:

```yaml
    status: done   # tasks 1-6; 6 goldens baselined from CI; phone check in Task 5's report. Next: phase-2b-plan.md (honesty layer and outcome loop on the phone)
```

Under `amendment-03-ux-track-and-connectivity:`, after its `follow_ups_after_approval:` line, add:

```yaml
    follow_ups_done: [phase-1c-plan-md, plan-md-section-12-calendar]   # plan.md §12 headings updated in Phase 2a Task 6
```

In `Project_Status.md`, set `next_action` to:

```yaml
next_action: "Phase 2a (the Gallery tab, amendment-04) done: slot 2 is the Gallery of pack disease photos; 3 marks open the disease details page with the call-centre number below the description; Khata's card sits under Me. Development photos are CC BY placeholders that prod refuses; real photos come from A2. Next: phase-2b-plan.md (evidence loop, incidence, unsure and out-of-scope screens, describe path, dispute, follow-up and outcome), then phase-2c-plan.md (voice note, escalation ladder, directory, review page)."
```

Run: `backend/.venv/bin/python -c "import yaml; yaml.safe_load(open('proposals/active/farmer-app-mvp/status.yaml')); yaml.safe_load(open('Project_Status.md').read().split('---')[1]); print('ok')"`
Expected: `ok`.

- [ ] **Step 6: Commit**

```bash
git add docs/ux/reconciliation.md proposals/active/farmer-app-mvp/status.yaml Project_Status.md \
  decisions/0006-content-and-model-pack-format-v1.md proposals/active/farmer-app-mvp/plan.md
git commit -m "docs(infra): record Phase 2a, the Gallery tab"
```

---

## Phase 2a exit checklist

- [ ] CI green on the phase PR, including `goldens`, `content`, `e2e` (the pack 0.2.0 it publishes now carries photos) and `ci-ok`.
- [ ] Task 5's phone check passed in aeroplane mode, as recorded in its report.
- [ ] `fasol-content validate packs/fixture-rice --flavor prod` still fails, and lists every `web-placeholder` photo among its errors (P2a-3), and tungro's single photo (P2a-12).
- [ ] The pack 0.2.0 that the `e2e` job publishes stays under the 3 MB update budget with its photos (`p1b_exit_test.dart`; P2a-2's known limit).
- [ ] No `CaseEvent` or outbox row is written by the Gallery (`gallery_test.dart`, "the Gallery opens no case").
- [ ] The owner has seen the Gallery on a phone. The photos are placeholders; the A2 collection replaces them before any farmer build.

## Self-review record

- **Spec coverage.** Each part of amendment-04 §2, and where it's built:

  | amendment-04 §2 | Task |
  | --- | --- |
  | 1. Slot 2 is the Gallery | T5 |
  | 2. Photos one at a time, Previous and Next, marks | T5 |
  | 3. The rule | T3 |
  | 4. The details page, in order | T4 |
  | 5. The call-centre number | T4 (P2a-7) |
  | 6. Khata's card under Me | T5 |
  | 7. Phone-gallery picking withdrawn | nothing to remove (it was never built); recorded in T6 |
  | 8. The `captureMatch` grid replaced | recorded in T6 |

  §3: offline (no network code), honest (T4 and T5 tests: no band, no case), voice (every line spoken; the digits gap is named in P2a-7).

  §4: the photos (T1 Steps 3–4). §5: the contracts (T1 Step 6). The update path (manifest, parser, installer reuse, backend) is T1 Steps 9–11.
- **Placeholder scan.** No TBD. Steps that depend on real data compute it: `images.lock` hashes are computed in T1 Step 4, and golden images are produced by CI in T6.
- **Type consistency.** These names match everywhere they're used:
  - `GalleryPhoto{key, problemId, imageUri, credit}` (T2, T4, T5);
  - `GalleryNeedsMarks`, `GalleryPointsTo`, `GalleryTie`, `GalleryMatch.decide(List<String>)` and `marksNeeded` (T3, T5);
  - `Routes.disease(String)` and `Routes.which` with a `List<String>` extra (T4, T5, T6);
  - `packPhotoProvider` and `PackPhotoFrame(uri, height:)` (T4, T5);
  - `banglaNumerals` (T4);
  - `UiKeys` names (T4, T5) against the pack keys (T1 Step 5).
- **Ruling recorded in T1 Step 12.** `ui.nav.khata` stays in the fixture until T5 removes it from `UiKeys`, so `pack_has_every_ui_key_test` passes after every task.
- **Review before approval (2026-09-12).** Every code anchor was checked against `main` at `039063e`. Fixes folded in:
  - F1: the IA stays in `raw/` (amendment-04);
  - F2: the details page dials directly (P2a-13, T4);
  - F3: `prod` needs ≥ 3 photos per Gallery disease (P2a-12, T1 Steps 1 and 7);
  - F4: an ADR-0006 note (T6);
  - F5: the baseline-reuse limit (P2a-2, ADR-0006, status.yaml);
  - F6: where 2a's time comes from (P2a-1, amendment-04 §7);
  - F7: plan.md §2.1, §12 and §16 (T6);
  - F8: the review-gate wording (Global Constraints);
  - F9: the photos' size in git (P2a-3);
  - F10: licences re-checked at download (T1 Step 3);
  - F11: attribution in dev builds (P2a-3).
