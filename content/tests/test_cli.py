import shutil
from pathlib import Path

from fasol_content.cli import main

FIXTURE = Path(__file__).resolve().parents[1] / "packs" / "fixture-rice"


def test_valid_pack_exits_zero(capsys):
    assert main(["validate", str(FIXTURE), "--flavor", "dev"]) == 0
    assert "OK" in capsys.readouterr().out


def test_invalid_pack_exits_one_and_lists_errors(tmp_path, capsys):
    broken = tmp_path / "pack"
    shutil.copytree(FIXTURE, broken)
    (broken / "problems" / "tungro.yaml").unlink()
    assert main(["validate", str(broken), "--flavor", "dev"]) == 1
    assert "tungro has no problems/tungro.yaml" in capsys.readouterr().err
