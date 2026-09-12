import hashlib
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
    assert "images.lock: photo.blb.1: images/blb-1.jpg is over 200 KB" in validate_pack(pack, "dev")


def test_a_photo_belongs_to_one_problem(pack):
    edit(pack / "problems" / "brown_spot.yaml", lambda d: d["gallery_keys"].append("photo.blb.1"))
    assert (
        "problems/brown_spot.yaml: photo.blb.1 is already in "
        "problems/bacterial_leaf_blight.yaml's gallery"
    ) in validate_pack(pack, "dev")


def test_a_description_needs_text(pack):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("problem.blb.description"))
    assert "strings/bn.yaml: missing text for problem.blb.description" in validate_pack(pack, "dev")


def test_prod_needs_three_photos_per_gallery_problem(pack):
    errors = validate_pack(pack, "prod")
    assert "problems/tungro.yaml: gallery has 1 photo; prod needs at least 3" in errors
    assert not any(e.startswith("problems/bacterial_leaf_blight.yaml: gallery has") for e in errors)


def test_dev_allows_a_gallery_of_one_photo(pack):
    assert not any("gallery has" in e for e in validate_pack(pack, "dev"))


POLICY = Path("rules") / "evidence_policy.yaml"
DESCRIBE = Path("describe") / "rules.yaml"


def test_an_ask_for_evidence_the_model_cannot_score_fails(pack):
    edit(pack / POLICY, lambda d: d["asks"][0].update(evidence_type="whole_plant"))
    assert any("whole_plant is not model-eligible" in e for e in validate_pack(pack, "dev"))


def test_an_ask_between_unknown_problems_fails(pack):
    edit(pack / POLICY, lambda d: d["asks"][0].update(between=["bacterial_leaf_blight", "rust"]))
    assert any("rust is not in pack.yaml" in e for e in validate_pack(pack, "dev"))


def test_an_ask_example_must_be_in_images_lock(pack):
    edit(pack / POLICY, lambda d: d["default_ask"].update(example_key="photo.none.1"))
    assert "images.lock: missing photo for photo.none.1" in validate_pack(pack, "dev")


def test_ask_prompts_need_text_and_audio(pack):
    edit(pack / "strings" / "bn.yaml", lambda d: d.pop("ask.lesion_margin"))
    assert "strings/bn.yaml: missing text for ask.lesion_margin" in validate_pack(pack, "dev")


def test_describe_rules_are_required(pack):
    (pack / DESCRIBE).unlink()
    assert "describe/rules.yaml: missing file" in validate_pack(pack, "dev")


def test_a_symptom_for_an_unknown_part_fails(pack):
    edit(pack / DESCRIBE, lambda d: d["symptoms"][0].update(part="root"))
    assert any("names unknown part root" in e for e in validate_pack(pack, "dev"))


def test_a_part_without_symptom_pictures_fails(pack):
    edit(
        pack / DESCRIBE,
        lambda d: d["parts"].append(
            {"id": "panicle", "name_key": "describe.part.leaf", "icon": "panicle"}
        ),
    )
    assert "describe/rules.yaml: part panicle has no symptom pictures" in validate_pack(pack, "dev")


def test_describe_scores_name_pack_problems_only(pack):
    edit(pack / DESCRIBE, lambda d: d["symptoms"][0]["scores"].update(not_rice_leaf=0.1))
    assert any(
        "scores not_rice_leaf, which is not a describable problem" in e
        for e in validate_pack(pack, "dev")
    )


def test_describe_floor_sits_below_fairly_sure(pack):
    edit(pack / DESCRIBE, lambda d: d.update(floor=0.7))
    assert "describe/rules.yaml: floor must be below fairly_sure_at" in validate_pack(pack, "dev")


def test_describe_asks_three_to_five_questions(pack):
    edit(pack / DESCRIBE, lambda d: d.update(questions=d["questions"][:2]))
    assert any("describe/rules.yaml: questions" in e for e in validate_pack(pack, "dev"))


def test_none_is_reserved_for_no_matching_picture(pack):
    edit(pack / DESCRIBE, lambda d: d["symptoms"][0].update(id="none"))
    assert any("'none' is reserved" in e for e in validate_pack(pack, "dev"))
