import hashlib
import json
import shutil
from pathlib import Path
from typing import Any

import yaml

from fasol_content.validate import IMAGE_PLACEHOLDER_SOURCE, validate_pack

FORMAT = 1
PLACEHOLDER_SOURCE = "tts-placeholder"


class BuildError(Exception):
    def __init__(self, errors: list[str]) -> None:
        super().__init__("\n".join(errors))
        self.errors = errors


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

    policy = _load(pack_dir / "rules" / "evidence_policy.yaml")
    default_asks = [policy["default_ask"]] if "default_ask" in policy else []
    for ask in [*policy.get("asks", []), *default_asks]:
        key = ask["example_key"]
        if photo := _photo(key, images_lock[key], pack_dir, image_dir, dest, problems):
            ask["example"] = photo
    describe = _load(pack_dir / "describe" / "rules.yaml")
    for symptom in describe["symptoms"]:
        key = symptom["image_key"]
        if photo := _photo(key, images_lock[key], pack_dir, image_dir, dest, problems):
            symptom["image"] = photo

    if problems:
        shutil.rmtree(dest)
        raise BuildError(problems)

    built = {
        "format": FORMAT,
        "id": pack["id"],
        "version": pack["version"],
        "content_version": f"{pack['id']}@{pack['version']}",
        "languages": pack["languages"],
        "freshness_days": pack["freshness_days"],
        "min_app_version": pack["min_app_version"],
        "call_centre": pack.get("call_centre"),
        "problem_ids": pack["problem_ids"],
        "evidence_policy": policy,
        "describe": describe,
        "locations": _load(pack_dir / "locations.yaml")["districts"],
        "problems": problem_defs,
        "treatments": {t.stem: _load(t) for t in sorted((pack_dir / "treatments").glob("*.yaml"))},
        "strings": strings,
    }
    (dest / "pack.json").write_text(
        json.dumps(built, ensure_ascii=False, sort_keys=True, indent=1) + "\n", encoding="utf-8"
    )
    return dest


def _strings(
    pack_dir: Path,
    lang: str,
    lock: dict,
    audio_dir: Path | None,
    dest: Path,
    problems: list[str],
) -> dict[str, Any]:
    texts = _load(pack_dir / "strings" / f"{lang}.yaml")
    entries = {}
    for key in sorted(texts):
        audio = lock[key]
        file = None
        if audio["source"] != PLACEHOLDER_SOURCE:
            file = _copy_clip(audio["sha256"], audio_dir, dest, f"{lang}/{key}", problems)
        entries[key] = {
            "text": texts[key],
            "audio": {"sha256": audio["sha256"], "source": audio["source"], "file": file},
        }
    return entries


def _copy_clip(
    sha: str, audio_dir: Path | None, dest: Path, where: str, problems: list[str]
) -> str | None:
    source = audio_dir / f"{sha}.opus" if audio_dir else None
    if source is None or not source.is_file():
        problems.append(f"audio.lock: {where} is recorded but {sha}.opus is missing")
        return None
    data = source.read_bytes()
    if hashlib.sha256(data).hexdigest() != sha:
        problems.append(f"audio.lock: {where}: {sha}.opus has a different sha256")
        return None
    (dest / "audio" / f"{sha}.opus").write_bytes(data)
    return f"audio/{sha}.opus"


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


def _load(path: Path) -> Any:
    return yaml.safe_load(path.read_text(encoding="utf-8"))
