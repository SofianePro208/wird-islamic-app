#!/usr/bin/env python3
"""Deterministic builder converting official Tanzil v1.1 raw files into
assets/data/quran_seed.json.gz for 100% offline SQLite/FTS5 seeding in Wird.

Requires:
  - tool/tanzil_raw/quran-data.xml
  - tool/tanzil_raw/quran-uthmani-marks.txt
  - tool/tanzil_raw/quran-simple-clean.txt
"""

from __future__ import annotations

import gzip
import hashlib
import json
import pathlib
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "tool" / "tanzil_raw"
OUT_GZ = ROOT / "assets" / "data" / "quran_seed.json.gz"
OUT_LICENSE = ROOT / "assets" / "data" / "TANZIL_LICENSE.txt"

UTHMANI_BASMALAH_PREFIXES = (
    "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ",
    "بِّسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ",  # Used in Surahs 95 & 97 in Tanzil v1.1
)
SIMPLE_BASMALAH_PREFIX = "بسم الله الرحمن الرحيم "


def parse_txt(path: pathlib.Path) -> tuple[dict[tuple[int, int], str], list[str]]:
    lines = path.read_text(encoding="utf-8").splitlines()
    comments = [line for line in lines if line.startswith("#")]
    verses: dict[tuple[int, int], str] = {}
    for line in lines:
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split("|", 2)
        if len(parts) != 3:
            raise ValueError(f"Malformed line in {path}: {line!r}")
        surah_id = int(parts[0])
        ayah_num = int(parts[1])
        verses[(surah_id, ayah_num)] = parts[2].strip()
    return verses, comments


def build_boundary_lookup(
    root: ET.Element,
    section: str,
    item_tag: str,
    surah_order: list[tuple[int, int]],
) -> dict[tuple[int, int], int]:
    """Maps every (surah, ayah) to its 1-based section index (page/juz/hizbQuarter)."""
    starts: dict[tuple[int, int], int] = {}
    container = root.find(section)
    assert container is not None, f"Missing <{section}> in quran-data.xml"
    for node in container.findall(item_tag):
        idx = int(node.attrib["index"])
        sura = int(node.attrib["sura"])
        aya = int(node.attrib["aya"])
        starts[(sura, aya)] = idx

    lookup: dict[tuple[int, int], int] = {}
    current = 0
    for key in surah_order:
        if key in starts:
            current = starts[key]
        if current == 0:
            raise AssertionError(f"{section} boundary missing before {key}")
        lookup[key] = current
    return lookup


def main() -> int:
    meta_path = RAW_DIR / "quran-data.xml"
    uthmani_path = RAW_DIR / "quran-uthmani-marks.txt"
    simple_path = RAW_DIR / "quran-simple-clean.txt"

    for p in (meta_path, uthmani_path, simple_path):
        if not p.exists():
            print(f"ERROR: Missing {p}", file=sys.stderr)
            return 1

    uthmani, comments = parse_txt(uthmani_path)
    simple, _ = parse_txt(simple_path)

    xml_root = ET.parse(meta_path).getroot()
    suras_node = xml_root.find("suras")
    sajdas_node = xml_root.find("sajdas")
    assert suras_node is not None and sajdas_node is not None

    sajda_set: set[tuple[int, int]] = set()
    for node in sajdas_node.findall("sajda"):
        sajda_set.add((int(node.attrib["sura"]), int(node.attrib["aya"])))

    surahs: list[dict[str, object]] = []
    ayah_order: list[tuple[int, int]] = []
    for node in suras_node.findall("sura"):
        sid = int(node.attrib["index"])
        ayas = int(node.attrib["ayas"])
        rev = node.attrib["type"].lower()
        assert rev in ("meccan", "medinan"), f"Unexpected type: {rev}"
        surahs.append(
            {
                "id": sid,
                "nameAr": node.attrib["name"],
                "nameTranslit": node.attrib["tname"],
                "rev": rev,
                "count": ayas,
                "startPage": 0,  # filled after page lookup
            }
        )
        for a in range(1, ayas + 1):
            ayah_order.append((sid, a))

    assert len(surahs) == 114, f"Expected 114 surahs, got {len(surahs)}"
    assert len(ayah_order) == 6236, f"Expected 6236 ayahs, got {len(ayah_order)}"
    assert len(uthmani) == 6236, f"Expected 6236 uthmani verses, got {len(uthmani)}"
    assert len(simple) == 6236, f"Expected 6236 simple verses, got {len(simple)}"

    page_map = build_boundary_lookup(xml_root, "pages", "page", ayah_order)
    juz_map = build_boundary_lookup(xml_root, "juzs", "juz", ayah_order)
    hizb_q_map = build_boundary_lookup(xml_root, "hizbs", "quarter", ayah_order)

    # Set each surah's exact starting page.
    for s in surahs:
        s["startPage"] = page_map[(int(s["id"]), 1)]  # type: ignore[arg-type]

    ayahs: list[dict[str, object]] = []
    for sid, aya in ayah_order:
        u_text = uthmani[(sid, aya)]
        s_text = simple[(sid, aya)]

        if aya == 1 and sid != 1 and sid != 9:
            matched_u = False
            for prefix in UTHMANI_BASMALAH_PREFIXES:
                if u_text.startswith(prefix):
                    u_text = u_text[len(prefix) :].strip()
                    matched_u = True
                    break
            assert matched_u, f"Failed to strip Uthmani Basmalah from {sid}:{aya}: {u_text!r}"

            assert s_text.startswith(SIMPLE_BASMALAH_PREFIX), (
                f"Failed to strip Simple Basmalah from {sid}:{aya}: {s_text!r}"
            )
            s_text = s_text[len(SIMPLE_BASMALAH_PREFIX) :].strip()

        assert u_text and s_text, f"Empty verse after Basmalah check at {sid}:{aya}"
        ayahs.append(
            {
                "s": sid,
                "a": aya,
                "p": page_map[(sid, aya)],
                "j": juz_map[(sid, aya)],
                "h": hizb_q_map[(sid, aya)],
                "sj": 1 if (sid, aya) in sajda_set else 0,
                "u": u_text,
                "c": s_text,
            }
        )

    # Strict integrity assertions
    assert len(surahs) == 114
    assert len(ayahs) == 6236
    assert len({a["p"] for a in ayahs}) == 604
    assert len({a["j"] for a in ayahs}) == 30
    assert len({((int(a["h"]) - 1) // 4) + 1 for a in ayahs}) == 60  # type: ignore[arg-type]
    assert sum(int(a["sj"]) for a in ayahs) == 15  # type: ignore[arg-type]

    # Basmalah checks: Surah 1:1 IS Basmalah, Surah 9:1 is NOT, Surah 2/95/97:1 stripped.
    first_by_surah = {a["s"]: a for a in ayahs if a["a"] == 1}
    assert first_by_surah[1]["c"] == "بسم الله الرحمن الرحيم"
    assert not str(first_by_surah[9]["c"]).startswith("بسم الله")
    for sid in range(2, 115):
        if sid == 9:
            continue
        assert not str(first_by_surah[sid]["c"]).startswith("بسم الله الرحمن الرحيم"), (
            f"Duplicate simple Basmalah in {sid}:1"
        )
        for prefix in UTHMANI_BASMALAH_PREFIXES:
            assert not str(first_by_surah[sid]["u"]).startswith(prefix.strip()), (
                f"Duplicate Uthmani Basmalah in {sid}:1"
            )

    payload = {
        "source": "Tanzil Project (https://tanzil.net)",
        "edition": "uthmani v1.1 (with waqf marks) + simple-clean",
        "license": "CC BY 3.0",
        "surahs": surahs,
        "ayahs": ayahs,
    }
    raw_json = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    digest = hashlib.sha256(raw_json).hexdigest()

    OUT_GZ.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(OUT_GZ, "wb", compresslevel=9) as gz:
        gz.write(raw_json)

    OUT_LICENSE.write_text("\n".join(comments) + "\n", encoding="utf-8")

    print(f"OK: surahs={len(surahs)}, ayahs={len(ayahs)}, pages=604, juz=30, hizbs=60, sajdahs=15")
    print(f"Raw JSON: {len(raw_json):,} bytes | Gzipped: {OUT_GZ.stat().st_size:,} bytes")
    print(f"SHA-256 (uncompressed JSON): {digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
