#!/usr/bin/env python3
"""Converts downloaded King Fahd Complex Al-Muyassar JSON (from alquran.cloud ar.muyassar)
into compact verified assets/data/tafsir_muyassar.json.gz matching quran_seed.json.gz 1:1.
"""

from __future__ import annotations

import gzip
import hashlib
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW_INPUT = pathlib.Path("/tmp/muyassar_test.json")
QURAN_SEED_GZ = ROOT / "assets" / "data" / "quran_seed.json.gz"
OUT_GZ = ROOT / "assets" / "data" / "tafsir_muyassar.json.gz"


def main() -> int:
    if not RAW_INPUT.exists():
        print(f"ERROR: Missing {RAW_INPUT}", file=sys.stderr)
        return 1

    with gzip.open(QURAN_SEED_GZ, "rb") as gz:
        quran_data = json.loads(gz.read().decode("utf-8"))
    expected_keys = {(int(a["s"]), int(a["a"])) for a in quran_data["ayahs"]}
    assert len(expected_keys) == 6236

    raw = json.loads(RAW_INPUT.read_text(encoding="utf-8"))
    surahs = raw["data"]["surahs"]
    assert len(surahs) == 114, f"Expected 114 surahs, got {len(surahs)}"

    entries: list[dict[str, object]] = []
    seen_keys: set[tuple[int, int]] = set()
    for surah in surahs:
        sid = int(surah["number"])
        for ayah in surah["ayahs"]:
            anum = int(ayah["numberInSurah"])
            text = str(ayah["text"]).strip()
            assert text, f"Empty tafsir text at {sid}:{anum}"
            key = (sid, anum)
            assert key not in seen_keys, f"Duplicate key {key}"
            seen_keys.add(key)
            entries.append({"s": sid, "a": anum, "t": text})

    assert seen_keys == expected_keys, (
        f"Key mismatch! missing={len(expected_keys - seen_keys)}, "
        f"extra={len(seen_keys - expected_keys)}"
    )
    assert len(entries) == 6236

    payload = {
        "edition": "ar-muyassar-local",
        "nameAr": "التفسير الميسّر",
        "authorAr": "مجمع الملك فهد لطباعة المصحف الشريف",
        "source": "https://api.alquran.cloud/v1/quran/ar.muyassar",
        "entries": entries,
    }
    encoded = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    digest = hashlib.sha256(encoded).hexdigest()

    OUT_GZ.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(OUT_GZ, "wb", compresslevel=9) as gz:
        gz.write(encoded)

    print(f"OK: Al-Muyassar entries={len(entries)} (100% matched quran_seed)")
    print(f"Raw JSON: {len(encoded):,} bytes | Gzipped: {OUT_GZ.stat().st_size:,} bytes")
    print(f"SHA-256: {digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
