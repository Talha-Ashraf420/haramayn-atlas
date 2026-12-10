"""Build the offline asset from Tanzil's Quran XML and Quran Metadata XML.

Usage: python3 tool/import_quran.py quran-uthmani.xml quran-data.xml
The text fields, separate unnumbered basmalas and original notice are preserved.
"""
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

def build(text_path, meta_path):
    source = Path(text_path).read_text(encoding="utf-8")
    notice = source.split("<!--", 1)[1].split("-->", 1)[0]
    assert "Tanzil Quran Text (Uthmani, Version 1.1)" in notice
    metadata = ET.parse(meta_path).getroot()
    chapters = []
    starts = []
    total = 0
    text_chapters = ET.fromstring(source).findall("sura")
    descriptions = metadata.findall("suras/sura")
    assert len(text_chapters) == len(descriptions) == 114
    for number, (sura, info) in enumerate(zip(text_chapters, descriptions), 1):
        assert int(sura.get("index")) == int(info.get("index")) == number
        assert int(info.get("start")) == total
        verses = []
        for aya in sura.findall("aya"):
            assert int(aya.get("index")) == len(verses) + 1 and aya.get("text")
            verses.append(aya.attrib["text"])
        assert len(verses) == int(info.get("ayas"))
        starts.append(total)
        total += len(verses)
        chapters.append(dict(name=info.attrib["tname"], arabic=sura.attrib["name"],
                             opening=sura[0].get("bismillah"), verses=verses))
    parts = []
    for j in metadata.findall("juzs/juz"):
        n, a = int(j.get("sura")) - 1, int(j.get("aya"))
        assert int(j.get("index")) == len(parts) + 1 and 1 <= a <= len(chapters[n]["verses"])
        parts.append(starts[n] + a - 1)
    assert len(chapters) == 114 and total == 6236 and len(parts) == 30
    assert parts == sorted(set(parts)) and parts[0] == 0 and parts[-1] == starts[77]
    return dict(notice=notice, metadataCredit=metadata.attrib["copyright"],
                surahs=chapters, paraStarts=parts)

if __name__ == "__main__":
    out = Path(__file__).resolve().parents[1] / "assets/quran/uthmani.json"
    data = build(*sys.argv[1:])
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":"))+"\n", encoding="utf-8")
