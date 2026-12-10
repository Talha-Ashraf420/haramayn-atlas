"""Index two official offline reading aids against the bundled Quran by surah and ayah."""
import json
import sys
from pathlib import Path

ASSETS = Path(__file__).resolve().parents[1] / "assets/quran"

def add(rows, ref, value):
    if ref in rows or not isinstance(value, str) or not value.strip():
        raise ValueError(f"Duplicate or empty entry at {ref}")
    rows[ref] = value

def main(urdu_path, roman_path):
    urdu, roman = {}, {}
    for line in Path(urdu_path).read_text(encoding="utf-8-sig").splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        surah, ayah, wording = line.split("|", 2)
        add(urdu, f"{int(surah)}:{int(ayah)}", wording)
    for chapter in json.loads(Path(roman_path).read_text(encoding="utf-8")):
        for verse in chapter["verses"]:
            add(roman, f'{chapter["id"]}:{verse["id"]}', verse["transliteration"])
    chapters = json.loads((ASSETS / "uthmani.json").read_text())["surahs"]
    refs = [f"{s}:{a}" for s, chapter in enumerate(chapters, 1)
            for a in range(1, len(chapter["verses"]) + 1)]
    if len(refs) != 6236 or set(refs) != urdu.keys() or set(refs) != roman.keys():
        raise ValueError("Reading aids must cover all 6,236 Arabic verse references exactly")
    for name, contents in [("urdu-jalandhry", urdu), ("roman-en", roman)]:
        (ASSETS / f"{name}.json").write_text(json.dumps(
            {ref: contents[ref] for ref in refs}, ensure_ascii=False,
            separators=(",", ":")) + "\n", encoding="utf-8")

if __name__ == "__main__":
    main(*sys.argv[1:])
