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


def test_missing_evidence_policy_fails(pack):
    (pack / "rules" / "evidence_policy.yaml").unlink()
    assert "rules/evidence_policy.yaml: missing file" in validate_pack(pack, "dev")


def test_evidence_policy_cannot_raise_the_farmer_ask_cap(pack):
    edit(pack / "rules" / "evidence_policy.yaml", lambda d: d.update(max_extra_asks=4))
    assert any(
        e.startswith("rules/evidence_policy.yaml: max_extra_asks:")
        for e in validate_pack(pack, "dev")
    )


def test_evidence_policy_names_real_evidence_types(pack):
    edit(pack / "rules" / "evidence_policy.yaml", lambda d: d.update(model_eligible=["selfie"]))
    assert any(
        e.startswith("rules/evidence_policy.yaml: model_eligible.0:")
        for e in validate_pack(pack, "dev")
    )


def test_missing_locations_fails(pack):
    (pack / "locations.yaml").unlink()
    assert "locations.yaml: missing file" in validate_pack(pack, "dev")


def test_location_names_need_text(pack):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("loc.fixture_union_1"))
    assert "strings/bn.yaml: missing text for loc.fixture_union_1" in validate_pack(pack, "dev")


def test_act_within_line_needs_audio(pack):
    edit(pack / "audio.lock", lambda d: d["bn"].pop("treatment.blb.act_within"))
    assert "audio.lock: missing bn audio for treatment.blb.act_within" in validate_pack(pack, "dev")


def test_call_centre_is_digits_only(pack):
    edit(pack / "pack.yaml", lambda d: d.update(call_centre="16-123"))
    assert any(e.startswith("pack.yaml: call_centre:") for e in validate_pack(pack, "dev"))


def test_every_ui_string_needs_audio(pack):
    edit(pack / "audio.lock", lambda d: d["bn"].pop("ui.home.diagnose_now"))
    assert "audio.lock: missing bn audio for ui.home.diagnose_now" in validate_pack(pack, "dev")
