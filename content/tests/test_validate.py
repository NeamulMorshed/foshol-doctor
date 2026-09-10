import shutil
from collections.abc import Callable
from pathlib import Path

import pytest
import yaml

from fasol_content.validate import validate_pack

FIXTURE = Path(__file__).resolve().parents[1] / "packs" / "fixture-rice"


@pytest.fixture
def pack(tmp_path: Path) -> Path:
    destination = tmp_path / "pack"
    shutil.copytree(FIXTURE, destination)
    return destination


def edit(path: Path, change: Callable[[dict], None]) -> None:
    doc = yaml.safe_load(path.read_text(encoding="utf-8"))
    change(doc)
    path.write_text(yaml.safe_dump(doc, allow_unicode=True, sort_keys=False), encoding="utf-8")


def test_fixture_pack_is_valid_for_dev(pack):
    assert validate_pack(pack, "dev") == []


def test_prod_rejects_placeholder_audio_and_fixture_reviewers(pack):
    errors = validate_pack(pack, "prod")
    assert any("tts-placeholder" in e for e in errors)
    assert any("not an agronomist sign-off" in e for e in errors)


def test_missing_audio_fails(pack):
    edit(pack / "audio.lock", lambda d: d["bn"].pop("problem.blb.name"))
    assert "audio.lock: missing bn audio for problem.blb.name" in validate_pack(pack, "dev")


def test_missing_text_fails(pack):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("problem.blb.name"))
    assert "strings/bn.yaml: missing text for problem.blb.name" in validate_pack(pack, "dev")


def test_treatment_without_agronomist_signoff_fails(pack):
    edit(pack / "treatments" / "blb_standard.yaml", lambda d: d.pop("reviewed_by"))
    assert any("'reviewed_by' is a required property" in e for e in validate_pack(pack, "dev"))


def test_shareable_purchase_step_fails(pack):
    edit(pack / "treatments" / "blb_standard.yaml", lambda d: d["steps"][2].update(shareable=True))
    assert any("step 3 is shareable but kind is purchase" in e for e in validate_pack(pack, "dev"))


def test_free_step_after_a_purchase_step_fails(pack):
    edit(pack / "treatments" / "blb_standard.yaml", lambda d: d["steps"].reverse())
    assert any("comes after a purchase step" in e for e in validate_pack(pack, "dev"))


def test_problem_without_a_definition_file_fails(pack):
    (pack / "problems" / "tungro.yaml").unlink()
    assert "problem_ids: tungro has no problems/tungro.yaml" in validate_pack(pack, "dev")


def test_treatment_without_a_do_not_warning_fails(pack):
    # The wrong instinct is always named (PRD §10.8); the error says which field failed.
    edit(pack / "treatments" / "blb_standard.yaml", lambda d: d.update(do_not_keys=[]))
    assert any(
        e.startswith("treatments/blb_standard.yaml: do_not_keys:")
        for e in validate_pack(pack, "dev")
    )
