# Contributing to Haramayn Atlas

Browse the open issues for a task you would enjoy. You can also open an issue to report a map correction, a problem you encountered during a trip, or a suggested change to the guide. [Good first issues](https://github.com/Talha-Ashraf420/haramayn-atlas/labels/good%20first%20issue) · [All issues](https://github.com/Talha-Ashraf420/haramayn-atlas/issues)

## Find the right file

| If you want to help with | Start here |
| --- | --- |
| A missing shop, amenity or ziyarat site | [Offline city data](assets/cities) and [data credits](THIRD_PARTY_NOTICES.md) |
| Umrah instructions | [Guide](lib/guide.dart) |
| A dua or dhikr (zikr) | [Offline library](assets/devotions/library.json) and [library tests](test/adhkar_library_test.dart) |
| A trip-planning interaction | [Trip planner](lib/trip_planner.dart) and [widget tests](test) |

For a place correction, include the city, the place name as shown in the app, and a public map link or OpenStreetMap object ID. For a change to religious guidance, include the passage and its source so a reviewer can check the wording.

## Add a dua or dhikr

You can suggest an entry in a [GitHub issue](https://github.com/Talha-Ashraf420/haramayn-atlas/issues/new) without installing Flutter. Include the Arabic wording, when it is recited, and a link to the verse or hadith. Translation and transliteration corrections are welcome too.

To add an entry yourself, edit [library.json](assets/devotions/library.json). The app reads this file directly. For a short example, look for the entry with the ID `istighfar`.

1. Check whether the wording and occasion are already covered. Give a new entry a unique `id`. Keep existing IDs when correcting entries so readers keep their bookmarks.
2. Add a short `title` and an occasion under `group`. Use an existing occasion when it fits. The optional `also` field lists the entry under a second occasion.
3. Enter the Arabic in `arabic`, the transliteration in `reading`, and the English and Urdu meanings in `meaning` and `urdu`. Use your own wording for meanings or identify a translation that permits redistribution.
4. Put the verse or hadith reference in `source` and its direct link in `url`. Existing entries link to Quran.com or Sunnah.com. Include a numerical `count` only when the reference supports that number for that occasion. Otherwise omit it.
5. Run `flutter test test/adhkar_library_test.dart` and include your source in the pull request so reviewers can check both the text and its use.

## Update the Quran reader

Keep the Arabic text and its copyright notice verbatim. Download Tanzil’s [Uthmani XML](https://tanzil.net/pub/download/index.php?quranType=uthmani&outType=xml&marks=true&sajdah=true&tatweel=true&agree=true) and [metadata XML](https://tanzil.net/res/text/metadata/quran-data.xml). From the repository root, run the following with the paths to the downloaded files.

```sh
python3 tool/import_quran.py quran-uthmani.xml quran-data.xml
flutter test test/quran_test.dart
```

The importer checks the surah counts and paraah boundaries. Unnumbered surah openings are displayed separately and excluded from recitation totals.

To refresh the Quran reading aids, download the [numbered Urdu text](https://tanzil.net/trans/?transID=ur.jalandhry&type=txt-2) and [English transliteration](https://quran-json.risanb.com/transliteration/en/quran.json). Run `python3 tool/import_quran_readings.py urdu.txt roman.json`. The importer checks both sets of verse references against the bundled Arabic text before writing either asset.

## Update the public guide

After changing the bundled library or app version, run `python3 tool/build_site.py` from the repository root. Include the updated pages in `docs/` in your pull request. GitHub Pages publishes that directory from `main`.

## Send a change

Fork the repository, create a branch, and follow the local setup instructions. For a code change, run the checks below and mention the result in your pull request. For a documentation correction, a short explanation and the reference you checked are enough. [Local setup](README.md#run-locally)

```sh
flutter analyze
flutter test
```

Open a pull request against `main`. Describe what changes for a pilgrim and link the related issue if there is one.
