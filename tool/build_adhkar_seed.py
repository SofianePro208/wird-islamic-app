#!/usr/bin/env python3
"""Builds assets/data/adhkar_hisn.json from verified open-source datasets:
1. osamayy/azkar-db (morning & evening adhkar with integer repeat counts, references, virtues)
2. rn0x/hisn_almuslim_json (Hisn al-Muslim chapters with scholarly footnotes/references)
3. Local assets/data/quran_seed.json.gz (verbatim Tanzil Uthmani v1.1 Quranic duas)
"""

from __future__ import annotations

import gzip
import json
import re
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
OUT_PATH = ROOT / "assets" / "data" / "adhkar_hisn.json"
QURAN_SEED = ROOT / "assets" / "data" / "quran_seed.json.gz"
HISN_PATH = Path("/tmp/hisn_src.json")
AZKAR_DB_PATH = Path("/tmp/azkar_db.json")

# Verified Quranic supplications: (surah_id, start_ayah, end_ayah, virtue_ar)
QURANIC_DUAS: list[tuple[int, int, int, str]] = [
    (2, 201, 201, "من أجمع الأدعية القرآنية لخير الدنيا والآخرة والوقاية من النار."),
    (2, 250, 250, "دعاء الثبات والنصر عند لقاء الشدائد."),
    (2, 286, 286, "دعاء العفو والمغفرة ورفع المشقة، وقد قال الله تعالى: قد فعلت."),
    (3, 8, 8, "دعاء الثبات على الهداية وسؤال الرحمة."),
    (3, 16, 16, "دعاء الإيمان والمغفرة والوقاية من النار."),
    (3, 147, 147, "دعاء الاستغفار وطلب الثبات."),
    (3, 193, 194, "دعاء المؤمنين بطلب المغفرة وحسن الخاتمة."),
    (7, 23, 23, "دعاء التوبة والإنابة، وهو دعاء آدم وحواء عليهما السلام."),
    (7, 126, 126, "دعاء الصبر وحسن العاقبة."),
    (14, 40, 41, "دعاء إبراهيم عليه السلام بإقامة الصلاة والمغفرة للوالدين والمؤمنين."),
    (17, 24, 24, "دعاء الرحمة للوالدين والبر بهما."),
    (17, 80, 80, "دعاء صدق المدخل والمخرج وطلب النصير."),
    (18, 10, 10, "دعاء أصحاب الكهف بطلب الرحمة والرشد."),
    (20, 25, 28, "دعاء موسى عليه السلام لشرح الصدر وتيسير الأمر."),
    (20, 114, 114, "دعاء طلب الزيادة من العلم النافع."),
    (21, 83, 83, "دعاء أيوب عليه السلام عند الضر والمرض."),
    (21, 87, 87, "دعاء ذي النون عليه السلام في الكرب؛ ما دعا به مسلم في شيء قط إلا استجاب الله له."),
    (21, 89, 89, "دعاء زكريا عليه السلام في طلب الذرية الصالحة."),
    (23, 109, 109, "دعاء المغفرة والرحمة."),
    (23, 118, 118, "دعاء الاستغفار وسؤال الرحمة."),
    (25, 65, 65, "دعاء صرف عذاب جهنم."),
    (25, 74, 74, "دعاء الصلاح للزوج والذرية."),
    (28, 24, 24, "دعاء موسى عليه السلام بطلب الخير من الله."),
    (59, 10, 10, "دعاء المغفرة للمؤمنين وسلامة الصدر."),
    (66, 8, 8, "دعاء إتمام النور والمغفرة يوم القيامة."),
]


def clean_text(raw: str) -> str:
    text = raw.replace("\r\n", "\n").replace("\r", "\n")
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text.strip()


def infer_repeat_count(text: str) -> int:
    normalized = text
    # Explicit parenthetical or phrase counts in Hisn al-Muslim
    if "مائة مرة" in normalized or "مئة مرة" in normalized or "100 مرة" in normalized:
        return 100
    if "ثلاثاً وثلاثين" in normalized or "ثلاثا وثلاثين" in normalized:
        return 33
    if "سبع مرات" in normalized or "سبعاً" in normalized:
        return 7
    if "أربع مرات" in normalized:
        return 4
    if "ثلاث مرات" in normalized or "ثلاث تكبيرات" in normalized:
        return 3
    if "ثلاثاً" in normalized and "أستغفر الله" in normalized and len(normalized) > 60:
        # "أستغفر الله ثلاثاً .. اللهم أنت السلام..." is recited once as a combined dhikr
        return 1
    if "عشر مرات" in normalized:
        return 10
    return 1


def extract_hisn_items(
    hisn_data: dict[str, Any],
    chapter_names: list[str],
    next_id: int,
    fallback_ref: str = "حصن المسلم",
) -> tuple[list[dict[str, Any]], int]:
    items: list[dict[str, Any]] = []
    for chapter in chapter_names:
        entry = hisn_data.get(chapter)
        if not entry:
            continue
        texts: list[str] = [clean_text(t) for t in entry.get("text", []) if clean_text(t)]
        footnotes: list[str] = [clean_text(f) for f in entry.get("footnote", []) if clean_text(f)]
        # Map footnotes sequentially when counts match; otherwise attach safely
        # without misattributing a wrong footnote to an unrelated dhikr.
        direct_map = len(footnotes) == len(texts)
        for idx, text in enumerate(texts):
            if direct_map:
                ref = footnotes[idx]
            elif idx < len(footnotes) and not footnotes[idx].startswith("*"):
                ref = footnotes[idx]
            else:
                ref = fallback_ref
            # Strip trailing footnote markers like * when not paired with glossary
            ref = ref.lstrip("*").strip() or fallback_ref
            virtue = ""
            if "قالها" in ref or "من قرأ" in ref or "كان النبي" in ref:
                # Some Hisn footnotes mix virtue + source; keep concise reference intact
                pass
            if chapter in {
                "دعاء الهم والحزن",
                "دعاء الكرب",
                "الدعاء قضاء الدين",
                "دعاء صلاة الاستخارة",
                "الاستغفار والتوبة",
                "فضل الصلاة على النبي صلى الله عليه وسلم",
                "كفارة المجلس",
                "دعاء من استصعب عليه أمر",
                "أذكار الآذان",
                "دعاء الذهاب إلى المسجد",
                "دعاء دخول المسجد",
                "دعاء الخروج من المسجد",
                "الذكر عند الخروج من المنزل",
                "الذكر عند الدخول المنزل",
                "الذكر قبل الوضوء",
                "الذكر بعد الفراغ من الوضوء",
                "دعاء ركوب الدابة",
                "دعاء السفر",
                "دعاء دخول القرية أو البلدة",
                "دعاء المسافر للمقيم",
                "دعاء المقيم للمسافر",
                "الدعاء إذا نزل منزلا في سفر أو غيره",
                "ذكر الرجوع من السفر",
            }:
                virtue = chapter
            count = infer_repeat_count(text)
            if chapter == "الأذكار بعد السلام من الصلاة" and idx == 1:
                count = 1
            if chapter == "الأذكار بعد السلام من الصلاة" and "ثلاثاً وثلاثين" in text:
                count = 33
            if chapter == "الأذكار بعد السلام من الصلاة" and "دبر كل صلاة مكتوبة" in text:
                count = 1
            items.append(
                {
                    "id": next_id,
                    "text": text,
                    "count": count,
                    "reference": f"حصن المسلم — {ref}" if "حصن المسلم" not in ref else ref,
                    "virtue": virtue,
                }
            )
            next_id += 1
    return items, next_id


def build_morning_evening(
    azkar_rows: list[list[Any]],
    target_cat: str,
    next_id: int,
) -> tuple[list[dict[str, Any]], int]:
    items: list[dict[str, Any]] = []
    for row in azkar_rows:
        cat, zekr, desc, count, ref, _ = row
        if cat != target_cat:
            continue
        text = clean_text(str(zekr or ""))
        if not text:
            continue
        cnt = count if isinstance(count, int) and count >= 1 else infer_repeat_count(text)
        ref_clean = clean_text(str(ref or "")) or "حصن المسلم (أذكار الصباح والمساء)"
        virtue_clean = clean_text(str(desc or ""))
        items.append(
            {
                "id": next_id,
                "text": text,
                "count": cnt,
                "reference": ref_clean,
                "virtue": virtue_clean,
            }
        )
        next_id += 1
    return items, next_id


def build_quranic_duas(next_id: int) -> tuple[list[dict[str, Any]], int]:
    with gzip.open(QURAN_SEED, "rt", encoding="utf-8") as fh:
        seed = json.load(fh)
    surah_names = {s["id"]: s["nameAr"] for s in seed["surahs"]}
    ayah_lookup: dict[tuple[int, int], str] = {
        (a["s"], a["a"]): a["u"] for a in seed["ayahs"]
    }
    items: list[dict[str, Any]] = []
    for surah_id, start_a, end_a, virtue in QURANIC_DUAS:
        parts = [ayah_lookup[(surah_id, n)] for n in range(start_a, end_a + 1)]
        combined = " ".join(parts)
        ref = (
            f"سورة {surah_names[surah_id]} — الآية {start_a}"
            if start_a == end_a
            else f"سورة {surah_names[surah_id]} — الآيات {start_a}–{end_a}"
        )
        items.append(
            {
                "id": next_id,
                "text": combined,
                "count": 1,
                "reference": ref,
                "virtue": virtue,
            }
        )
        next_id += 1
    return items, next_id


def main() -> None:
    hisn_data = json.loads(HISN_PATH.read_text(encoding="utf-8"))
    azkar_rows = json.loads(AZKAR_DB_PATH.read_text(encoding="utf-8"))["rows"]

    categories: list[dict[str, Any]] = []
    next_id = 1

    # 1. Morning Adhkar
    items, next_id = build_morning_evening(azkar_rows, "أذكار الصباح", next_id)
    categories.append({"id": 1, "titleAr": "أذكار الصباح", "iconKey": "wb_sunny", "sortOrder": 1, "items": items})

    # 2. Evening Adhkar
    items, next_id = build_morning_evening(azkar_rows, "أذكار المساء", next_id)
    categories.append({"id": 2, "titleAr": "أذكار المساء", "iconKey": "nights_stay", "sortOrder": 2, "items": items})

    # 3. After Prayer
    items, next_id = extract_hisn_items(hisn_data, ["الأذكار بعد السلام من الصلاة"], next_id)
    categories.append({"id": 3, "titleAr": "أذكار بعد الصلاة", "iconKey": "mosque", "sortOrder": 3, "items": items})

    # 4. Sleep Adhkar
    items, next_id = extract_hisn_items(
        hisn_data,
        ["أذكار النوم", "الدعاء إذا تقلب ليلاً", "دعاء القلق والفزع في النوم ومن بلي بالوحشة"],
        next_id,
    )
    categories.append({"id": 4, "titleAr": "أذكار النوم", "iconKey": "bedtime", "sortOrder": 4, "items": items})

    # 5. Waking up Adhkar
    items, next_id = extract_hisn_items(hisn_data, ["أذكار الاستيقاظ من النوم"], next_id)
    categories.append({"id": 5, "titleAr": "أذكار الاستيقاظ", "iconKey": "alarm", "sortOrder": 5, "items": items})

    # 6. Verbatim Quranic Duas (from bundled Tanzil v1.1)
    items, next_id = build_quranic_duas(next_id)
    categories.append({"id": 6, "titleAr": "أدعية قرآنية", "iconKey": "menu_book", "sortOrder": 6, "items": items})

    # 7. Prophetic Supplications
    items, next_id = extract_hisn_items(
        hisn_data,
        [
            "دعاء الهم والحزن",
            "دعاء الكرب",
            "الدعاء قضاء الدين",
            "دعاء صلاة الاستخارة",
            "الاستغفار والتوبة",
            "فضل الصلاة على النبي صلى الله عليه وسلم",
            "دعاء من استصعب عليه أمر",
        ],
        next_id,
    )
    categories.append({"id": 7, "titleAr": "أدعية نبوية جامعة", "iconKey": "volunteer_activism", "sortOrder": 7, "items": items})

    # 8. Mosque Adhkar
    items, next_id = extract_hisn_items(
        hisn_data,
        ["دعاء الذهاب إلى المسجد", "دعاء دخول المسجد", "دعاء الخروج من المسجد"],
        next_id,
    )
    categories.append({"id": 8, "titleAr": "أذكار المسجد", "iconKey": "account_balance", "sortOrder": 8, "items": items})

    # 9. Home & Wudu Adhkar
    items, next_id = extract_hisn_items(
        hisn_data,
        [
            "الذكر عند الخروج من المنزل",
            "الذكر عند الدخول المنزل",
            "الذكر قبل الوضوء",
            "الذكر بعد الفراغ من الوضوء",
        ],
        next_id,
    )
    categories.append({"id": 9, "titleAr": "أذكار المنزل والوضوء", "iconKey": "home", "sortOrder": 9, "items": items})

    # 10. Travel Adhkar
    items, next_id = extract_hisn_items(
        hisn_data,
        [
            "دعاء ركوب الدابة",
            "دعاء السفر",
            "دعاء دخول القرية أو البلدة",
            "دعاء المسافر للمقيم",
            "دعاء المقيم للمسافر",
            "الدعاء إذا نزل منزلا في سفر أو غيره",
            "ذكر الرجوع من السفر",
        ],
        next_id,
    )
    categories.append({"id": 10, "titleAr": "أذكار السفر", "iconKey": "flight_takeoff", "sortOrder": 10, "items": items})

    payload = {
        "source": "حصن المسلم (سعيد بن علي بن وهف القحطاني) + أدعية قرآنية من نص Tanzil Uthmani v1.1",
        "categories": categories,
    }

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")

    total = sum(len(c["items"]) for c in categories)
    missing_ref = sum(1 for c in categories for it in c["items"] if not it["reference"].strip())
    bad_cnt = sum(1 for c in categories for it in c["items"] if it["count"] < 1)
    print(f"Wrote {OUT_PATH} ({OUT_PATH.stat().st_size:,} bytes)")
    print(f"Categories: {len(categories)}, Total items: {total}, missing_ref: {missing_ref}, bad_count: {bad_cnt}")
    for c in categories:
        print(f"  {c['id']:2d}. {c['titleAr']}: {len(c['items'])} items")


if __name__ == "__main__":
    main()
