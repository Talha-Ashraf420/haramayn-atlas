<img src="docs/images/atlas-icon.png" alt="Haramayn Atlas logo" width="72">

# Haramayn Atlas — offline Umrah guide and trip planner

Haramayn Atlas is a free, open-source Umrah companion for iPhone and Android. Plan your trip to Makkah and Madinah, rehearse the route with **Guided Tawaf**, and follow the duas during each circuit. Read all 30 paraahs in the **offline Quran reader** with Urdu translation, English-letter transliteration, and saved recitation progress.

The seven-step Umrah guide, dua and adhkar library, prayer journal, itinerary and city directory also work offline. Map tiles and walking directions need an internet connection.

[Explore the app](https://talha-ashraf420.github.io/haramayn-atlas/) · [Read the dua and adhkar library](https://talha-ashraf420.github.io/haramayn-atlas/duas/) · [Contribute](CONTRIBUTING.md)

## Screenshots

| Umrah guide | Tawaf counter | Prayer journal |
|:---:|:---:|:---:|
| <a href="docs/images/screenshots/umrah-guide.png"><img src="docs/images/screenshots/umrah-guide.png" alt="Resume the seven-step guide at Enter ihram." width="200"></a> | <a href="docs/images/screenshots/tawaf-counter.png"><img src="docs/images/screenshots/tawaf-counter.png" alt="Four of seven circuits recorded, with controls to add or undo a lap." width="200"></a> | <a href="docs/images/screenshots/prayer-journal.png"><img src="docs/images/screenshots/prayer-journal.png" alt="Five daily prayers checked off above the monthly prayer calendar." width="200"></a> |

| City guide | Makkah map |
|:---:|:---:|
| <a href="docs/images/screenshots/city-guide.png"><img src="docs/images/screenshots/city-guide.png" alt="A list of ziyarat places in Makkah, ordered by distance from Masjid al-Haram." width="200"></a> | <a href="docs/images/screenshots/makkah-map.png"><img src="docs/images/screenshots/makkah-map.png" alt="Grouped place markers around Masjid al-Haram." width="200"></a> |

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright).

## What you can do

- Open **Tawaf → Kaaba practice** to rehearse the circuit and try both vibration cues. **Guided Tawaf** shows the dua from Rukn al-Yamani to the Black Stone and supports manual corner confirmation when GPS weakens. Automatic corner and lap cues are experimental.
- Open **Guide → Quran** to read the complete Arabic Quran offline. Choose any of the 30 paraahs (juz), mark the last ayah you recited in that paraah, and resume at the next ayah. Each ayah includes an optional Urdu translation and English-letter transliteration. The reader marks ayahs as you scroll past them in order. Use Reading options to switch to manual marking or choose which reading aids appear. The index shows your totals by paraah and across the Quran. Progress stays on your device. [Text and index source](https://tanzil.net/)

- Open **Guide → Airport to airport** to record outbound and return flights, transfers and separate hotel details for Makkah and Madinah. Choose either city first and resume your stage offline. At your hotel, pin the entrance to sort nearby amenities from there. The driver view shows only the hotel name and address.
- See all five calculated prayer start times for either city, in Saudi time. The timetable uses [Adhan Dart](https://pub.dev/packages/adhan_dart) with Umm al-Qura parameters, a choice of Asr calculation and a manual Ramadan Isha setting for the selected date. Confirm local mosque and congregation times separately.

- Share a dated itinerary with family from the trip planner. Review the message, optionally add saved meeting details, then copy it or choose a messaging app. Recipients do not need Haramayn Atlas.
- Plan either city first, choose how long to stay and build a day around worship, visits, shopping and rest.
- Open the City guide to switch between Makkah and Madinah, search the offline directory, or browse ziyarat, amenities and shops. Tap a place to read its details, view its map pin where available, or add it to a day in that city. Tap **Near me** to sort by your position.
- Attach a shopping checklist to a stop, find nearby amenities and open walking directions on the in-app map. Online tiles and walking directions need a network connection. Route requests send the start and destination coordinates to the routing service.
- Search the offline dua and adhkar library by occasion, Arabic wording, transliteration, English or Urdu. Bookmark entries, count a recitation, or save a personal prayer on the device. The collection lives in [library.json](assets/devotions/library.json).
- Follow the Umrah rites, browse optional amaal with references, and record prayers on a calendar.

## Contribute

[Add a dua or dhikr](CONTRIBUTING.md#add-a-dua-or-dhikr) to the offline library, or suggest one with a source in a GitHub issue. You can also correct a place on the map, check a reference in the guide, or write a Flutter test. The contributor guide points to the files for each task. [Good first issues](https://github.com/Talha-Ashraf420/haramayn-atlas/labels/good%20first%20issue) · [How to contribute](CONTRIBUTING.md)

## Run locally

The app has been built with Flutter 3.47.4 and Dart 3.13.3. For Android, install the Android SDK and JDK 17. For iOS, use macOS with Xcode. Run these commands from the repository root with a simulator or device connected.

```sh
flutter pub get
flutter run
```

For a physical iPhone, select your own team in Xcode or put `DEVELOPMENT_TEAM = YOUR_TEAM_ID` in `ios/Flutter/LocalSigning.xcconfig`. Choose an available bundle identifier for your own signed distribution. The Android release configuration currently uses a development signing key for local testing.

## Test a locked-pocket session outdoors

1. Open **Tawaf → Practise near home → Start an outdoor practice**. Allow precise location and notifications. Wait for a GPS fix.
2. Stand at the center of an open area and mark the loop center.
3. Walk at least 40 metres away. Pick a visible landmark and mark the start line there.
4. Lock the screen and walk a counterclockwise circuit around the center, passing the landmark. Keep a separate count. Continue a few metres past the landmark to allow a fix on its far side.
5. Expect one vibration near the last quarter of the practice loop and two after the start line. Compare the counter and timestamps to your independent record. Use **Copy test log** before starting another session.

At the Kaaba, choose **Start Guided Tawaf at the Kaaba**, confirm when aligned with the Black Stone, and confirm Rukn al-Yamani when you reach it on your first lap. The app learns that line if GPS is precise enough. The dua from that corner to the Black Stone appears in Arabic, transliteration and Urdu. GPS estimates use signed angle and consecutive reliable fixes. Keep to the same level for the test. If GPS pauses, confirm the corners manually or correct your count with **Add lap** and **Undo lap**. Keep an independent count while testing. The Kaaba diagram rehearsal works offline and does not start location tracking.

The app uses native iOS and Android vibration APIs for the pocket cues. Delivery depends on hardware and haptic settings. Test the cue pattern with the screen locked outdoors before using it at the Kaaba. Exact corner detection and lock-screen haptics at the venue still need field testing.

## Meeqat

The first road mode is for travellers specifically stopping at the Dhul Hulayfah mosque on the Madinah route. It issues a preparation notice at start and one-shot proximity notices at 12 km and 3 km of the mosque. These are straight-line distances to a landmark, not reviewed crossing estimates. Flights and other routes have guide content only. Test on an actual journey before relying on delivery. The notification permission, location settings, OS, and device power management affect delivery.

## Verification

Run `flutter analyze`, `flutter test` and, after the first Flutter Android build, run `./gradlew :app:testDebugUnitTest -Ptarget-platform=android-arm64` from the `android` directory. Native tests cover full loops, oscillation near the start, clockwise movement, unreliable positions, and signal loss.

The guide is a draft for religious review. Core references include the Saudi Ministry of Hajj and Umrah Ihram guide, the Nusuk Umrah Journey, Sahih Muslim 713a and 1218a, Sahih al-Bukhari 1549 and 1613, Sunan Abi Dawud 1892, and Qur’an 2:158 and 2:201.

## License and credits

The original app code is available under the MIT License. The city directories and street maps use OpenStreetMap data. The bundled font files retain their SIL Open Font Licenses. See the notices for asset-specific terms and credits. [MIT License](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md)
