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
    lock = yaml.safe_load((pack / "images.lock").read_text(encoding="utf-8"))
    policy = out["evidence_policy"]
    assert policy["model_eligible"] == ["leaf_closeup", "lesion_margin"]
    assert policy["max_extra_asks"] == 3
    [margin] = policy["asks"]
    assert margin["between"] == ["bacterial_leaf_blight", "brown_spot"]
    assert margin["example"]["file"] == f"images/{lock['photo.blb.2']['sha256']}.jpg"
    assert (dest / margin["example"]["file"]).is_file()
    assert policy["default_ask"]["example"]["key"] == "photo.blb.1"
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


def test_builds_the_describe_rules_with_their_pictures(pack, tmp_path):
    dest = build_pack(pack, "dev", tmp_path / "out")
    describe = built(dest)["describe"]
    lock = yaml.safe_load((pack / "images.lock").read_text(encoding="utf-8"))

    assert [p["id"] for p in describe["parts"]] == ["leaf", "whole_plant"]
    stunted = next(s for s in describe["symptoms"] if s["id"] == "stunted")
    assert stunted["image"]["file"] == f"images/{lock['photo.tungro.1']['sha256']}.jpg"
    assert (dest / stunted["image"]["file"]).is_file()
    assert [q["id"] for q in describe["questions"]] == [
        "spread_fast",
        "neighbours_affected",
        "rain_or_flood",
    ]
