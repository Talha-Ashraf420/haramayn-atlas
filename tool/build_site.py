"""Generate the GitHub Pages site from the app's public, bundled content."""
import json
import re
from html import escape
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs"
BASE = "https://talha-ashraf420.github.io/haramayn-atlas/"
REPO = "https://github.com/Talha-Ashraf420/haramayn-atlas"
CONTRIBUTE = REPO + "/blob/main/CONTRIBUTING.md#add-a-dua-or-dhikr"
data = json.loads((ROOT / "assets/devotions/library.json").read_text())
version = re.search(r"^version: ([\d.]+)", (ROOT / "pubspec.yaml").read_text(), re.M)[1]
pages = []

SCREENSHOTS = [
    ('images/screenshots/umrah-guide.png', 'Umrah guide', 'Resume the seven-step guide at Enter ihram.', 1290, 2796),
    ('images/screenshots/tawaf-counter.png', 'Tawaf counter', 'Four of seven circuits recorded, with controls to add or undo a lap.', 1290, 2796),
    ('images/screenshots/prayer-journal.png', 'Prayer journal', 'Five daily prayers checked off above the monthly prayer calendar.', 1290, 2796),
    ('images/screenshots/city-guide.png', 'City guide', 'A list of ziyarat places in Makkah, ordered by distance from Masjid al-Haram.', 1290, 2796),
    ('images/screenshots/makkah-map.png', 'Makkah map', 'Grouped place markers around Masjid al-Haram.', 1290, 2796),
]

def screenshot_gallery():
    return "".join(
        f'<figure><a href="{path}"><img loading="lazy" decoding="async" width="{width}" height="{height}" src="{path}" alt="{escape(alt)}"></a><figcaption>{escape(title)}</figcaption></figure>'
        for path, title, alt, width, height in SCREENSHOTS
    )


def slug(s):
    return re.sub(r"[^a-z0-9]+", "-", s.lower().replace("’", "")).strip("-")

def page(path, title, description, content, schema="WebPage"):
    url = BASE + path
    prefix = "../" * path.count("/") or "./"
    structured = {"@context":"https://schema.org","@type":schema,"name":title,"url":url,"description":description}
    if schema == "MobileApplication":
        structured.update(name="Haramayn Atlas", operatingSystem="Android, iOS", applicationCategory="TravelApplication",softwareVersion=version, alternateName="Umrah Companion",image=BASE+"images/atlas-icon.png",sameAs=REPO, screenshot=[BASE + item[0] for item in SCREENSHOTS])
    h = escape
    html = f'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{h(title)}</title><meta name="description" content="{h(description)}"><link rel="canonical" href="{url}">
<meta property="og:type" content="website"><meta property="og:site_name" content="Haramayn Atlas"><meta property="og:title" content="{h(title)}">
<meta property="og:description" content="{h(description)}"><meta property="og:url" content="{url}"><meta property="og:image" content="{BASE}images/umrah-guide.jpg">
<meta property="og:image:alt" content="Haramayn Atlas guide cover illustration"><meta name="twitter:card" content="summary_large_image">
<link rel="icon" type="image/png" href="{prefix}images/atlas-icon.png"><link rel="apple-touch-icon" href="{prefix}images/atlas-icon.png"><link rel="stylesheet" href="{prefix}style.css"><script type="application/ld+json">{json.dumps(structured).replace("<", "&lt;")}</script>
</head><body><a class="skip" href="#main">Skip to content</a><header><nav aria-label="Main navigation"><a class="brand" href="{prefix}"><img src="{prefix}images/atlas-icon.png" width="32" height="32" alt=""> Haramayn Atlas</a><a href="{prefix}duas/">Duas &amp; adhkar</a><a href="{REPO}">GitHub</a></nav></header>
<main id="main">{content}</main><footer><a href="{CONTRIBUTE}">Contribute a sourced entry</a> · <a href="{REPO}/issues">Report a correction</a><p>Independent open-source project. For bookings and permits, visit <a href="https://www.nusuk.sa/">Nusuk</a>.</p></footer></body></html>'''
    dest = OUT / path / "index.html"
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(html + "\n")
    pages.append(url)

groups = list(dict.fromkeys(d["group"] for d in data))
def group_links(prefix):
    return '<ul class="groups">' + ''.join(f'<li><a href="{prefix}{slug(g)}/">{escape(g)}</a></li>' for g in groups) + '</ul>'

page("", "Haramayn Atlas | Guided Tawaf and offline Quran",
     "A free Umrah companion for iPhone and Android with Guided Tawaf, an offline Quran reader with Urdu and transliteration, and trip planning for Makkah and Madinah.",
     f'''<section class="hero"><div><p class="eyebrow">Android &amp; iOS · Open source</p><h1>Haramayn Atlas</h1><p class="lead">An offline Umrah guide and trip planner for Makkah and Madinah.</p><p>Practise the Tawaf route, follow its duas, and read all 30 paraahs of the Quran offline. Keep your prayer journal, hotel details and itinerary on your phone.</p>
<a class="button" href="duas/">Read the dua library</a> <a href="{REPO}#run-locally">Build the app from source</a></div><img src="images/umrah-guide.jpg" width="1280" height="853" alt="Illustration from the Umrah rites guide"></section>
<section id="worship" aria-labelledby="worship-title"><h2 id="worship-title">Guided Tawaf and the Quran reader</h2><div class="cards">
<section><h3>Guided Tawaf</h3><p>Rehearse on a Kaaba diagram and try one vibration for the dua stretch or two for a lap. Confirm corners manually when GPS is weak. Automatic cues are experimental.</p><a href="{REPO}#test-a-locked-pocket-session-outdoors">How to test pocket cues</a></section>
<section><h3>Offline Quran reader</h3><p>Find any of the 30 paraahs. Read each ayah in Arabic with Urdu translation and English-letter transliteration. Mark your progress as you scroll and resume at the next unread ayah.</p></section>
</div></section>
<section id="screenshots" aria-labelledby="screens-title"><h2 id="screens-title">Inside the app</h2><p>Select an iPhone screenshot to see it full size.</p><div class="screenshots">{screenshot_gallery()}</div><small>Map data © <a href="https://www.openstreetmap.org/copyright">OpenStreetMap contributors</a>.</small></section>
<h2>Plan a day in Makkah or Madinah</h2><div class="cards"><section><h3>Flights and hotels</h3><p>Save return flights, transfers and separate hotel cards. Show the Arabic hotel address to a driver or send your family a day plan.</p></section>
<section><h3>City guide and ziyarat</h3><p>Browse local amenities, shops and places to visit offline. Pin your hotel entrance to sort places by distance. Walking directions need internet.</p></section>
<section><h3>Prayer and Umrah rites</h3><p>See calculated prayer start times, log the five prayers and follow the rites with Tawaf and Sa‘i counters. Mosque congregation times can differ.</p></section></div>
<h2>Find a dua for the moment</h2><p>Browse {len(data)} entries with Arabic, transliteration, English and Urdu meanings, and links to the Qur’an or hadith.</p>{group_links("duas/")}''',"MobileApplication")
page("duas/", "Umrah duas and daily adhkar in Arabic, English and Urdu | Haramayn Atlas",
     "Browse the Haramayn Atlas library by occasion, including travel, morning and evening, after prayer and bedtime. Each entry links to its source.",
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
    page(f"duas/{slug(group)}/", title + " | Haramayn Atlas",
         f'Read {items[0]["title"]} and other selections for {group.lower()}, with Arabic, transliteration, meanings in English and Urdu, and source references.',
         f'<a href="../">← All occasions</a><h1>{escape(title)}</h1><ul class="contents">'+''.join(f'<li><a href="#{slug(d["id"])}">{escape(d["title"])}</a></li>' for d in items) +crosslinks+'</ul>'+''.join(articles),"CollectionPage")

(OUT / ".nojekyll").touch()
(OUT / "sitemap.xml").write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'+''.join(f"  <url><loc>{escape(u)}</loc></url>\n" for u in pages)+"</urlset>\n")
