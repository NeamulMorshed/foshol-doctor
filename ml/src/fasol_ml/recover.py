"""Recovers entries from a (possibly truncated) zip archive without relying on its
end-of-central-directory record.

The ML team's delivered zip has no EOCD: it was cut off mid-write. Python's own
`zipfile` refuses to even open such an archive, since it reads the central directory
from the *end* of the file first. Local file headers, though, are self-describing
and appear in order at the *front* of the file, so walking them directly recovers
whatever is actually complete -- amendment-05 F1.
"""

from __future__ import annotations

import hashlib
import json
import struct
import zlib
from dataclasses import dataclass
from enum import StrEnum
from pathlib import Path

_LOCAL_FILE_HEADER_SIGNATURE = b"PK\x03\x04"
_HEADER_FORMAT = (
    "<HHHHHIIIHH"  # version, flags, method, mtime, mdate, crc32, csize, usize, name_len, extra_len
)
_HEADER_SIZE = struct.calcsize(_HEADER_FORMAT)
_STORED = 0
_DEFLATED = 8
_DATA_DESCRIPTOR_FLAG = 0x08


class EntryStatus(StrEnum):
    OK = "ok"
    TRUNCATED = "truncated"
    CRC_MISMATCH = "crc_mismatch"
    UNSUPPORTED = "unsupported"


@dataclass(frozen=True)
class RecoveredEntry:
    name: str
    status: EntryStatus
    data: bytes | None
    detail: str


def iter_entries(archive: bytes) -> list[RecoveredEntry]:
    """Walks `archive`'s local file headers in order, inflating and CRC-checking
    each entry. Stops at the first entry it can't fully read (a data descriptor, or
    a declared size past the end of the bytes given) -- there's nothing reliable
    past that point in a truncated zip.
    """
    entries: list[RecoveredEntry] = []
    offset = 0
    while archive[offset : offset + 4] == _LOCAL_FILE_HEADER_SIGNATURE:
        header = archive[offset + 4 : offset + 4 + _HEADER_SIZE]
        if len(header) < _HEADER_SIZE:
            break
        _version, flags, method, _mtime, _mdate, crc, csize, usize, name_len, extra_len = (
            struct.unpack(_HEADER_FORMAT, header)
        )
        name_start = offset + 4 + _HEADER_SIZE
        name = archive[name_start : name_start + name_len].decode("utf-8", "replace")
        data_start = name_start + name_len + extra_len
        data_end = data_start + csize

        if flags & _DATA_DESCRIPTOR_FLAG:
            entries.append(
                RecoveredEntry(
                    name,
                    EntryStatus.UNSUPPORTED,
                    None,
                    "uses a streamed data descriptor (sizes unknown up front)",
                )
            )
            break
        if data_end > len(archive):
            available = max(len(archive) - data_start, 0)
            entries.append(
                RecoveredEntry(
                    name,
                    EntryStatus.TRUNCATED,
                    None,
                    f"needs {csize} bytes, {available} available",
                )
            )
            break

        chunk = archive[data_start:data_end]
        if method == _STORED:
            raw: bytes | None = chunk
        elif method == _DEFLATED:
            raw = zlib.decompress(chunk, -15)
        else:
            entries.append(
                RecoveredEntry(name, EntryStatus.UNSUPPORTED, None, f"compression method {method}")
            )
            offset = data_end
            continue

        actual_crc = zlib.crc32(raw) & 0xFFFFFFFF
        if actual_crc != crc or len(raw) != usize:
            entries.append(
                RecoveredEntry(
                    name,
                    EntryStatus.CRC_MISMATCH,
                    None,
                    f"crc32 {actual_crc:08x} != expected {crc:08x}",
                )
            )
        else:
            entries.append(RecoveredEntry(name, EntryStatus.OK, raw, f"{len(raw)} bytes"))
        offset = data_end

    return entries


def recover(zip_path: Path, dest: Path) -> list[RecoveredEntry]:
    """Recovers every complete entry from `zip_path` into `dest` (flat: entries are
    written under their base name, no subdirectories). Returns a report for every
    entry seen, complete or not.

    Also writes `dest/source.json`: the zip's own sha256 and each entry's status,
    so a later `fasol-ml pack` run over this same directory can record where the
    model came from without re-reading the (possibly large, possibly long-gone) zip.
    """
    archive = zip_path.read_bytes()
    entries = iter_entries(archive)
    dest.mkdir(parents=True, exist_ok=True)
    for entry in entries:
        if entry.status is EntryStatus.OK and entry.data is not None:
            (dest / Path(entry.name).name).write_bytes(entry.data)
    manifest = {
        "source_zip_sha256": hashlib.sha256(archive).hexdigest(),
        "entries": {e.name: {"status": e.status.value, "detail": e.detail} for e in entries},
    }
    (dest / "source.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return entries
