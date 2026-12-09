# Contributing to Umrah Companion

Browse the open issues for a task you would enjoy. You can also open an issue to report a map correction, a problem you encountered during a trip, or a suggested change to the guide. [Good first issues](https://github.com/Talha-Ashraf420/umrah-companion/labels/good%20first%20issue) · [All issues](https://github.com/Talha-Ashraf420/umrah-companion/issues)

## Find the right file

| If you want to help with | Start here |
| --- | --- |
| A missing shop, amenity or ziyarat site | [Offline city data](assets/cities) and [data credits](THIRD_PARTY_NOTICES.md) |
| Umrah instructions or a dua | [Guide](lib/guide.dart) and [duas](lib/duas.dart) |
| A trip-planning interaction | [Trip planner](lib/trip_planner.dart) and [widget tests](test) |

For a place correction, include the city, the place name as shown in the app, and a public map link or OpenStreetMap object ID. For a change to religious guidance, include the passage and its source so a reviewer can check the wording.

## Send a change

Fork the repository, create a branch, and follow the local setup instructions. For a code change, run the checks below and mention the result in your pull request. For a documentation correction, a short explanation and the reference you checked are enough. [Local setup](README.md#run-locally)

```sh
flutter analyze
flutter test
```

Open a pull request against `main`. Describe what changes for a pilgrim and link the related issue if there is one.
