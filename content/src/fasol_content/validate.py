import hashlib
import json
from pathlib import Path
from typing import Any

import yaml
from jsonschema import Draft202012Validator

SCHEMA_DIR = Path(__file__).resolve().parents[3] / "contracts" / "content-pack" / "v1"
NO_PROBLEM_FILE_NEEDED = {"healthy", "not_rice_leaf"}
OUT_OF_SCOPE_ID = "not_rice_leaf"
NO_MATCHING_PICTURE = "none"  # ContextAnswered.noSymptom in fd_domain
IMAGE_PLACEHOLDER_SOURCE = "web-placeholder"
MAX_PHOTO_BYTES = 200_000
GALLERY_MARKS_NEEDED = 3  # fd_domain GalleryMatch.marksNeeded (phase-2a decision P2a-12)


def validate_pack(pack_dir: Path, flavor: str) -> list[str]:
    pack = _load(pack_dir / "pack.yaml")
    problems = {p.stem: _load(p) for p in sorted((pack_dir / "problems").glob("*.yaml"))}
    treatments = {t.stem: _load(t) for t in sorted((pack_dir / "treatments").glob("*.yaml"))}
    policy, policy_error = _load_optional(
        pack_dir / "rules" / "evidence_policy.yaml", "rules/evidence_policy.yaml"
    )
    describe, describe_error = _load_optional(
        pack_dir / "describe" / "rules.yaml", "describe/rules.yaml"
    )
    locations, locations_error = _load_optional(pack_dir / "locations.yaml", "locations.yaml")
    images, images_error = _load_images_lock(pack_dir, problems)

    errors = _schema_errors("pack", pack, "pack.yaml")
    for name, doc in problems.items():
        errors += _schema_errors("problem", doc, f"problems/{name}.yaml")
    for name, doc in treatments.items():
        errors += _schema_errors("treatment", doc, f"treatments/{name}.yaml")
    errors += [
        error for error in (policy_error, describe_error, locations_error, images_error) if error
    ]
    if policy is not None:
        errors += _schema_errors("evidence-policy", policy, "rules/evidence_policy.yaml")
    if describe is not None:
        errors += _schema_errors("describe-rules", describe, "describe/rules.yaml")
    if locations is not None:
        errors += _schema_errors("locations", locations, "locations.yaml")
    if images is not None:
        errors += _schema_errors("images-lock", images, "images.lock")
    if errors:
        return errors

    errors += _check_problems(pack, problems, treatments)
    errors += _check_treatments(pack, treatments, flavor)
    errors += _check_gallery(pack_dir, problems, images or {}, flavor)
    errors += _check_asks(pack, policy)
    errors += _check_describe(pack, describe)
    gallery = {key for problem in problems.values() for key in problem.get("gallery_keys", [])}
    other_images = _ask_and_describe_images(policy, describe)
    errors += _check_other_images(pack_dir, other_images, gallery, images or {}, flavor)
    keys = _referenced_keys(problems, treatments, locations, policy, describe)
    errors += _check_strings_and_audio(pack_dir, pack, keys, flavor)
    return errors


def _load(path: Path) -> Any:
    return yaml.safe_load(path.read_text(encoding="utf-8"))


def _load_optional(path: Path, where: str) -> tuple[Any, str | None]:
    try:
        text = path.read_text(encoding="utf-8")
    except FileNotFoundError:
        return None, f"{where}: missing file"
    return yaml.safe_load(text), None


def _schema_errors(kind: str, doc: Any, where: str) -> list[str]:
    schema = json.loads((SCHEMA_DIR / f"{kind}.schema.json").read_text(encoding="utf-8"))
    errors = []
    for error in sorted(Draft202012Validator(schema).iter_errors(doc), key=lambda e: e.json_path):
        # Name the failing field, so "[] should be non-empty" says which list.
        field = ".".join(str(part) for part in error.absolute_path)
        errors.append(
            f"{where}: {field}: {error.message}" if field else f"{where}: {error.message}"
        )
    return errors


def _check_problems(pack: dict, problems: dict, treatments: dict) -> list[str]:
    errors = [
        f"problem_ids: {pid} has no problems/{pid}.yaml"
        for pid in pack["problem_ids"]
        if pid not in NO_PROBLEM_FILE_NEEDED and pid not in problems
    ]
    for name, problem in problems.items():
        treatment_id = problem.get("treatment_id")
        if treatment_id and treatment_id not in treatments:
            errors.append(
                f"problems/{name}.yaml: treatment_id {treatment_id} has no treatment file"
            )
    return errors


def _check_treatments(pack: dict, treatments: dict, flavor: str) -> list[str]:
    errors = []
    for name, treatment in treatments.items():
        where = f"treatments/{name}.yaml"
        if treatment["problem_id"] not in pack["problem_ids"]:
            errors.append(f"{where}: problem_id {treatment['problem_id']} is not in pack.yaml")
        if flavor == "prod" and "fixture" in treatment["reviewed_by"].lower():
            errors.append(
                f"{where}: reviewed_by {treatment['reviewed_by']!r} is not an agronomist sign-off"
            )
        seen_purchase = False
        for number, step in enumerate(treatment["steps"], start=1):
            if step.get("shareable") and step["kind"] != "free":
                errors.append(f"{where}: step {number} is shareable but kind is {step['kind']}")
            if step["kind"] == "purchase":
                seen_purchase = True
            elif seen_purchase:
                errors.append(
                    f"{where}: free step {number} comes after a purchase step (free actions first)"
                )
    return errors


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
                    f"problems/{name}.yaml: {key} is already in "
                    f"problems/{owner[key]}.yaml's gallery"
                )
                continue
            owner[key] = name
            errors += _check_image(pack_dir, key, images, flavor)
    return errors


def _check_image(pack_dir: Path, key: str, images: dict, flavor: str) -> list[str]:
    entry = images.get(key)
    if entry is None:
        return [f"images.lock: missing photo for {key}"]
    if entry["source"] != IMAGE_PLACEHOLDER_SOURCE:
        return []
    errors = []
    if flavor == "prod":
        errors.append(f"images.lock: {key} is a web-placeholder (not allowed in prod)")
    file = pack_dir / entry["file"]
    if not file.is_file():
        return [*errors, f"images.lock: {key}: {entry['file']} is missing"]
    data = file.read_bytes()
    if hashlib.sha256(data).hexdigest() != entry["sha256"]:
        errors.append(f"images.lock: {key}: {entry['file']} has a different sha256")
    elif len(data) > MAX_PHOTO_BYTES:
        errors.append(f"images.lock: {key}: {entry['file']} is over 200 KB")
    return errors


def _asks(policy: dict) -> list[dict]:
    return [*policy.get("asks", []), *([policy["default_ask"]] if "default_ask" in policy else [])]


def _ask_and_describe_images(policy: dict, describe: dict) -> list[str]:
    return [ask["example_key"] for ask in _asks(policy)] + [
        symptom["image_key"] for symptom in describe["symptoms"]
    ]


# Photos the Gallery already checked aren't checked twice (one error per photo).
def _check_other_images(
    pack_dir: Path, keys: list[str], gallery: set[str], images: dict, flavor: str
) -> list[str]:
    errors, seen = [], set(gallery)
    for key in keys:
        if key not in seen:
            seen.add(key)
            errors += _check_image(pack_dir, key, images, flavor)
    return errors


def _check_asks(pack: dict, policy: dict) -> list[str]:
    errors = []
    eligible = set(policy["model_eligible"])
    for number, ask in enumerate(_asks(policy), start=1):
        where = (
            f"rules/evidence_policy.yaml: ask {number}"
            if "between" in ask
            else "rules/evidence_policy.yaml: default_ask"
        )
        # Asking for a shot the model can't score adds a step without adding certainty.
        if ask["evidence_type"] not in eligible:
            errors.append(f"{where}: {ask['evidence_type']} is not model-eligible")
        errors += [
            f"{where}: {pid} is not in pack.yaml"
            for pid in ask.get("between", [])
            if pid not in pack["problem_ids"]
        ]
    return errors


def _check_describe(pack: dict, describe: dict) -> list[str]:
    where = "describe/rules.yaml"
    errors = []
    if describe["floor"] >= describe["fairly_sure_at"]:
        errors.append(f"{where}: floor must be below fairly_sure_at")
    describable = set(pack["problem_ids"]) - {OUT_OF_SCOPE_ID}
    parts = {part["id"] for part in describe["parts"]}
    for part in sorted(parts - {symptom["part"] for symptom in describe["symptoms"]}):
        errors.append(f"{where}: part {part} has no symptom pictures")
    for symptom in describe["symptoms"]:
        if symptom["id"] == NO_MATCHING_PICTURE:
            errors.append(f"{where}: symptom id 'none' is reserved for no matching picture")
        if symptom["part"] not in parts:
            errors.append(f"{where}: symptom {symptom['id']} names unknown part {symptom['part']}")
        errors += [
            f"{where}: symptom {symptom['id']} scores {pid}, which is not a describable problem"
            for pid in sorted(set(symptom["scores"]) - describable)
        ]
    for question in describe["questions"]:
        for answer in ("yes", "no"):
            errors += [
                f"{where}: question {question['id']} {answer} names {pid}, "
                "which is not a describable problem"
                for pid in sorted(set(question.get(answer, {})) - describable)
            ]
    return errors


def _check_strings_and_audio(pack_dir: Path, pack: dict, keys: set[str], flavor: str) -> list[str]:
    errors = []
    audio_lock, error = _load_optional(pack_dir / "audio.lock", "audio.lock")
    if error:
        errors.append(error)
        audio_lock = {}
    elif not isinstance(audio_lock, dict):
        errors.append("audio.lock: must be a mapping of language to audio entries")
        audio_lock = {}

    for lang in pack["languages"]:
        where = f"strings/{lang}.yaml"
        strings, error = _load_optional(pack_dir / "strings" / f"{lang}.yaml", where)
        if error:
            errors.append(error)
            strings = {}
        elif not isinstance(strings, dict):
            errors.append(f"{where}: must be a mapping of key to text")
            strings = {}

        audio = audio_lock.get(lang)
        if audio is not None and not isinstance(audio, dict):
            errors.append(f"audio.lock: {lang} must be a mapping of key to audio entry")
            audio = None
        audio = audio or {}

        for key in sorted(keys | set(strings)):
            if key not in strings:
                errors.append(f"strings/{lang}.yaml: missing text for {key}")
            entry = audio.get(key)
            if entry is None:
                errors.append(f"audio.lock: missing {lang} audio for {key}")
            elif flavor == "prod" and entry.get("source") == "tts-placeholder":
                errors.append(
                    f"audio.lock: {lang}/{key} is a tts-placeholder (not allowed in prod)"
                )
    return errors


def _referenced_keys(
    problems: dict, treatments: dict, locations: dict, policy: dict, describe: dict
) -> set[str]:
    keys: set[str] = set()
    for problem in problems.values():
        keys.add(problem["name_key"])
        keys.update(problem["typical_signs_keys"])
        keys.update(look_alike["why_key"] for look_alike in problem["look_alikes"])
        if "description_key" in problem:
            keys.add(problem["description_key"])
    for treatment in treatments.values():
        keys.update(step["key"] for step in treatment["steps"])
        keys.update(treatment["do_not_keys"])
        keys.update(treatment.get("safety_keys", []))
        if "act_within_key" in treatment:
            keys.add(treatment["act_within_key"])
    for district in locations["districts"]:
        keys.add(district["name_key"])
        for upazila in district["upazilas"]:
            keys.add(upazila["name_key"])
            keys.update(union["name_key"] for union in upazila["unions"])
    keys.update(ask["prompt_key"] for ask in _asks(policy))
    keys.update(part["name_key"] for part in describe["parts"])
    keys.update(symptom["name_key"] for symptom in describe["symptoms"])
    keys.update(question["key"] for question in describe["questions"])
    return keys
