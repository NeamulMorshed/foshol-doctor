import hashlib
import json
import shutil
from collections.abc import Callable
from pathlib import Path

import pytest
import yaml

from fasol_content.build import BuildError, build_pack
from fasol_content.cli import main

FIXTURE = Path(__file__).resolve().parents[1] / "packs" / "fixture-rice"
PLACEHOLDER = "0" * 64


@pytest.fixture
def pack(tmp_path: Path) -> Path:
    destination = tmp_path / "pack"
    shutil.copytree(FIXTURE, destination)
    return destination


def edit(path: Path, change: Callable[[dict], None]) -> None:
    doc = yaml.safe_load(path.read_text(encoding="utf-8"))
    change(doc)
    path.write_text(yaml.safe_dump(doc, allow_unicode=True, sort_keys=False), encoding="utf-8")


def built(dest: Path) -> dict:
    return json.loads((dest / "pack.json").read_text(encoding="utf-8"))


def test_builds_rules_copy_and_locations_into_one_file(pack, tmp_path):
    dest = build_pack(pack, "dev", tmp_path / "out")
    out = built(dest)

    assert out["format"] == 1
    assert out["content_version"] == "fixture-rice@0.1.0"
    assert out["call_centre"] == "16123"
    assert out["evidence_policy"] == {
        "model_eligible": ["leaf_closeup", "lesion_margin"],
        "max_extra_asks": 3,
    }
    assert out["treatments"]["blb_standard"]["act_within_key"] == "treatment.blb.act_within"
    assert out["problems"]["bacterial_leaf_blight"]["treatment_id"] == "blb_standard"
    [district] = out["locations"]
    [upazila] = district["upazilas"]
    assert [u["id"] for u in upazila["unions"]] == ["fixture-union-1", "fixture-union-2"]
    assert out["strings"]["bn"]["ui.home.diagnose_now"] == {
        "text": "এখনই রোগ দেখুন",
        "audio": {"sha256": PLACEHOLDER, "source": "tts-placeholder", "file": None},
    }


def test_build_refuses_an_invalid_pack(pack, tmp_path):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("loc.fixture_union_1"))
    with pytest.raises(BuildError) as error:
        build_pack(pack, "dev", tmp_path / "out")
    assert "strings/bn.yaml: missing text for loc.fixture_union_1" in error.value.errors
    assert not (tmp_path / "out").exists()


def test_a_recorded_clip_is_copied_under_its_content_hash(pack, tmp_path):
    clip = b"OggS stand-in opus bytes"
    sha = hashlib.sha256(clip).hexdigest()
    (tmp_path / "clips").mkdir()
    (tmp_path / "clips" / f"{sha}.opus").write_bytes(clip)
    edit(
        pack / "audio.lock",
        lambda d: d["bn"].update({"ui.home.tip": {"sha256": sha, "source": "recorded"}}),
    )

    dest = build_pack(pack, "dev", tmp_path / "out", audio_dir=tmp_path / "clips")

    assert built(dest)["strings"]["bn"]["ui.home.tip"]["audio"]["file"] == f"audio/{sha}.opus"
    assert (dest / "audio" / f"{sha}.opus").read_bytes() == clip


def test_a_recorded_clip_missing_from_the_audio_dir_fails(pack, tmp_path):
    sha = "ab" * 32
    edit(
        pack / "audio.lock",
        lambda d: d["bn"].update({"ui.home.tip": {"sha256": sha, "source": "recorded"}}),
    )
    with pytest.raises(BuildError) as error:
        build_pack(pack, "dev", tmp_path / "out", audio_dir=tmp_path)
    assert error.value.errors == [
        f"audio.lock: bn/ui.home.tip is recorded but {sha}.opus is missing"
    ]


def test_a_recorded_clip_with_the_wrong_hash_fails(pack, tmp_path):
    sha = "ab" * 32
    (tmp_path / f"{sha}.opus").write_bytes(b"other bytes")
    edit(
        pack / "audio.lock",
        lambda d: d["bn"].update({"ui.home.tip": {"sha256": sha, "source": "recorded"}}),
    )
    with pytest.raises(BuildError) as error:
        build_pack(pack, "dev", tmp_path / "out", audio_dir=tmp_path)
    assert error.value.errors == [f"audio.lock: bn/ui.home.tip: {sha}.opus has a different sha256"]


def test_rebuilding_replaces_the_destination(pack, tmp_path):
    dest = tmp_path / "out"
    dest.mkdir()
    (dest / "stale.txt").write_text("old build")
    build_pack(pack, "dev", dest)
    assert not (dest / "stale.txt").exists()


def test_cli_build_prints_the_destination(pack, tmp_path, capsys):
    assert main(["build", str(pack), "--dest", str(tmp_path / "out")]) == 0
    assert capsys.readouterr().out.strip() == str(tmp_path / "out")
