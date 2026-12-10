"""Generate the GitHub Pages site from the app's public, bundled content."""
import json
import re
from html import escape
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs"
BASE = "https://talha-ashraf420.github.io/umrah-companion/"
REPO = "https://github.com/Talha-Ashraf420/umrah-companion"
CONTRIBUTE = REPO + "/blob/main/CONTRIBUTING.md#add-a-dua-or-dhikr"
data = json.loads((ROOT / "assets/devotions/library.json").read_text())
version = re.search(r"^version: ([\d.]+)", (ROOT / "pubspec.yaml").read_text(), re.M)[1]
pages = []

def slug(s):
    return re.sub(r"[^a-z0-9]+", "-", s.lower().replace("’", "")).strip("-")

def page(path, title, description, content, schema="WebPage"):
    url = BASE + path
    prefix = "../" * path.count("/") or "./"
    structured = {"@context":"https://schema.org","@type":schema,"name":title,"url":url,"description":description}
    if schema == "MobileApplication":
        structured.update(name="Umrah Companion", operatingSystem="Android, iOS", applicationCategory="TravelApplication",softwareVersion=version, sameAs=REPO)
    h = escape
    html = f'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{h(title)}</title><meta name="description" content="{h(description)}"><link rel="canonical" href="{url}">
<meta property="og:type" content="website"><meta property="og:site_name" content="Umrah Companion"><meta property="og:title" content="{h(title)}">
<meta property="og:description" content="{h(description)}"><meta property="og:url" content="{url}"><meta property="og:image" content="{BASE}images/umrah-guide.jpg">
<meta property="og:image:alt" content="Umrah Companion guide cover illustration"><meta name="twitter:card" content="summary_large_image">
<link rel="stylesheet" href="{prefix}style.css"><script type="application/ld+json">{json.dumps(structured).replace("<", "&lt;")}</script>
</head><body><a class="skip" href="#main">Skip to content</a><header><nav aria-label="Main navigation"><a class="brand" href="{prefix}">Umrah Companion</a><a href="{prefix}duas/">Duas &amp; adhkar</a><a href="{REPO}">GitHub</a></nav></header>
<main id="main">{content}</main><footer><a href="{CONTRIBUTE}">Contribute a sourced entry</a> · <a href="{REPO}/issues">Report a correction</a><p>Independent open-source project. For bookings and permits, visit <a href="https://www.nusuk.sa/">Nusuk</a>.</p></footer></body></html>'''
    dest = OUT / path / "index.html"
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(html + "\n")
    pages.append(url)

groups = list(dict.fromkeys(d["group"] for d in data))
def group_links(prefix):
    return '<ul class="groups">' + ''.join(f'<li><a href="{prefix}{slug(g)}/">{escape(g)}</a></li>' for g in groups) + '</ul>'

page("", "Umrah Companion | Offline Umrah guide and trip planner",
     "Plan an Umrah trip to Makkah and Madinah on Android or iPhone. Browse sourced duas, save hotel details and find prayer times offline.",
     f'''<section class="hero"><div><p class="eyebrow">Android &amp; iOS · Open source</p><h1>Umrah Companion</h1><p class="lead">An offline Umrah guide and trip planner for Makkah and Madinah.</p><p>Keep your itinerary, hotel address and worship guide together, from departure to the journey home.</p>
<a class="button" href="duas/">Read the dua library</a> <a href="{REPO}#run-locally">Build the app from source</a></div><img src="images/umrah-guide.jpg" width="1280" height="853" alt="Illustration from the Umrah rites guide"></section>
<h2>Plan a day in Makkah or Madinah</h2><div class="cards"><section><h3>Flights and hotels</h3><p>Save return flights, transfers and separate hotel cards. Show the Arabic hotel address to a driver or send your family a day plan.</p></section>
<section><h3>City guide and ziyarat</h3><p>Browse local amenities, shops and places to visit offline. Pin your hotel entrance to sort places by distance. Walking directions need internet.</p></section>
<section><h3>Prayer and Umrah rites</h3><p>See calculated prayer start times, log the five prayers and follow the rites with manual Tawaf and Sa‘i counters. Mosque congregation times can differ.</p></section></div>
<h2>Find a dua for the moment</h2><p>Browse {len(data)} entries with Arabic, transliteration, English and Urdu meanings, and links to the Qur’an or hadith.</p>{group_links("duas/")}''',"MobileApplication")
page("duas/", "Umrah duas and daily adhkar in Arabic, English and Urdu | Umrah Companion",
     "Browse the Umrah Companion library by occasion, including travel, morning and evening, after prayer and bedtime. Each entry links to its source.",
     f'<p class="eyebrow">Offline library · {len(data)} entries</p><h1>Duas and adhkar by occasion</h1><p class="lead">Choose an occasion to read the Arabic, follow the transliteration and check the source.</p>{group_links("")}<p>These are the same entries bundled in the mobile app. You can read them here without installing it.</p>',"CollectionPage")

def source_link(url, label):
    u = urlsplit(url)
    if u.scheme != 'https' or u.hostname not in ('quran.com','sunnah.com'):
        raise ValueError(f'Unexpected source URL: {url}')
    return f'<a href="{escape(url, quote=True)}">{escape(label)}</a>'

for group in groups:
    items = [d for d in data if d["group"] == group]
    articles = []
    for d in items:
        label = d["source"]
        if d.get("secondUrl"):
            first, second = label.split(" · ", 1)
            sources = source_link(d["url"], first) + " · " + source_link(d["secondUrl"], second)
        else:
            sources = source_link(d["url"], label)
        repeat = f'<p>Reported repetitions · {int(d["count"])}</p>' if d.get("count") else ""
        articles.append(f'''<article id="{slug(d["id"])}"><h2>{escape(d["title"])}</h2><p class="arabic" lang="ar" dir="rtl">{escape(d["arabic"])}</p>
<p><em>{escape(d["reading"])}</em></p><p>{escape(d["meaning"])}</p><p lang="ur" dir="rtl">{escape(d["urdu"])}</p>{repeat}<p class="source">{sources}</p></article>''')
    related = [d for d in data if d.get("also")==group and d["group"]!=group]
    crosslinks = ''.join(f'<li><a href="../{slug(d["group"])}/#{slug(d["id"])}">{escape(d["title"])}</a></li>' for d in related)
    title = group if group == "Qur’anic duas" else f"{group} · duas and adhkar"
    page(f"duas/{slug(group)}/", title + " | Umrah Companion",
         f'Read {items[0]["title"]} and other selections for {group.lower()}, with Arabic, transliteration, meanings in English and Urdu, and source references.',
         f'<a href="../">← All occasions</a><h1>{escape(title)}</h1><ul class="contents">'+''.join(f'<li><a href="#{slug(d["id"])}">{escape(d["title"])}</a></li>' for d in items) +crosslinks+'</ul>'+''.join(articles),"CollectionPage")

(OUT / ".nojekyll").touch()
(OUT / "sitemap.xml").write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'+''.join(f"  <url><loc>{escape(u)}</loc></url>\n" for u in pages)+"</urlset>\n")
