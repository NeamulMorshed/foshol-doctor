import hashlib
import json
import shutil
from pathlib import Path
from typing import Any

import yaml

from fasol_content.validate import validate_pack

FORMAT = 1
PLACEHOLDER_SOURCE = "tts-placeholder"


class BuildError(Exception):
    def __init__(self, errors: list[str]) -> None:
        super().__init__("\n".join(errors))
        self.errors = errors


def build_pack(pack_dir: Path, flavor: str, dest: Path, audio_dir: Path | None = None) -> Path:
    """Build the runtime pack the app reads (phase-1b decision P1b-4).

    One pack.json holds every rule and string; recorded clips are copied under their
    content hash, so an update downloads only the clips that changed.
    """
    errors = validate_pack(pack_dir, flavor)
    if errors:
        raise BuildError(errors)
    pack = _load(pack_dir / "pack.yaml")
    audio_lock = _load(pack_dir / "audio.lock")

    if dest.exists():
        shutil.rmtree(dest)
    (dest / "audio").mkdir(parents=True)
    problems: list[str] = []
    strings = {
        lang: _strings(pack_dir, lang, audio_lock[lang], audio_dir, dest, problems)
        for lang in pack["languages"]
    }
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
        "evidence_policy": _load(pack_dir / "rules" / "evidence_policy.yaml"),
        "locations": _load(pack_dir / "locations.yaml")["districts"],
        "problems": {p.stem: _load(p) for p in sorted((pack_dir / "problems").glob("*.yaml"))},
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


def _load(path: Path) -> Any:
    return yaml.safe_load(path.read_text(encoding="utf-8"))
