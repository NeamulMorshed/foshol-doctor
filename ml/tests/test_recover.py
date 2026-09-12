"""recover() walks local file headers directly (no reliance on the end-of-central-
directory record, which the delivered zip is missing) and CRC-32-checks every entry
it can fully read."""

import zipfile
from pathlib import Path

from fasol_ml.recover import EntryStatus, recover


def _make_zip(path: Path, entries: list[tuple[str, bytes]]) -> None:
    with zipfile.ZipFile(path, "w", zipfile.ZIP_STORED) as zf:
        for name, data in entries:
            zf.writestr(name, data)


def test_recovers_the_complete_entry_and_reports_the_truncated_one(tmp_path):
    zip_path = tmp_path / "archive.zip"
    _make_zip(
        zip_path,
        [
            ("first.bin", b"hello world" * 4),
            ("second.bin", b"x" * 2000),
        ],
    )
    # Cut the zip short, the way the delivered fasol_doctor_stage1.zip arrived: no
    # end-of-central-directory record, and the last entry's data itself is short.
    truncated = zip_path.read_bytes()[:-200]
    zip_path.write_bytes(truncated)

    dest = tmp_path / "recovered"
    entries = recover(zip_path, dest)

    assert [e.name for e in entries] == ["first.bin", "second.bin"]

    first, second = entries
    assert first.status is EntryStatus.OK
    assert first.data == b"hello world" * 4
    assert (dest / "first.bin").read_bytes() == b"hello world" * 4

    assert second.status is EntryStatus.TRUNCATED
    assert second.data is None
    assert not (dest / "second.bin").exists()


def test_refuses_an_entry_whose_crc_does_not_match(tmp_path):
    zip_path = tmp_path / "archive.zip"
    _make_zip(zip_path, [("only.bin", b"a" * 64)])

    # Flip a byte inside the (stored, so length-preserving) file data. The header's
    # recorded CRC-32 now disagrees with what's actually there.
    raw = bytearray(zip_path.read_bytes())
    marker = raw.index(b"a" * 64)
    raw[marker] ^= 0xFF
    zip_path.write_bytes(bytes(raw))

    dest = tmp_path / "recovered"
    entries = recover(zip_path, dest)

    assert len(entries) == 1
    assert entries[0].status is EntryStatus.CRC_MISMATCH
    assert entries[0].data is None
    assert not (dest / "only.bin").exists()


def test_a_complete_untruncated_zip_recovers_every_entry(tmp_path):
    zip_path = tmp_path / "archive.zip"
    _make_zip(zip_path, [("a.txt", b"alpha"), ("b.txt", b"beta" * 10)])

    dest = tmp_path / "recovered"
    entries = recover(zip_path, dest)

    assert all(e.status is EntryStatus.OK for e in entries)
    assert (dest / "a.txt").read_bytes() == b"alpha"
    assert (dest / "b.txt").read_bytes() == b"beta" * 10
