import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'typography.dart';
import 'pilgrim_tools.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import 'walking_route.dart';

part 'city_map.dart';

const nusukGuide = 'https://umrah.nusuk.sa/MakkahAndMadinah';
const _osm = 'https://www.openstreetmap.org/copyright';
typedef Point = ({double lat, double lon});
const mosqueCentres = {
  'Makkah': (lat: 21.42249, lon: 39.82621),
  'Madinah': (lat: 24.4672, lon: 39.6112),
};

double distanceMetres(Point a, Point b) =>
    Geolocator.distanceBetween(a.lat, a.lon, b.lat, b.lon);

String? nearbyCity(Point fix) {
  for (final entry in mosqueCentres.entries) {
    if (distanceMetres(fix, entry.value) <= 50000) return entry.key;
  }
  return null;
}

typedef CityFix = ({Point? fix, String? city, String? message});
Future<CityFix> findCityLocation() async {
  String? message;
  Point? position;
  String? detected;
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      message = 'Device location is off. Choose a city or enable location and try again.';
    } else {
      var access = await Geolocator.checkPermission();
      if (access == LocationPermission.denied) {
        access = await Geolocator.requestPermission();
      }
      if (access == LocationPermission.always ||
          access == LocationPermission.whileInUse) {
        final result = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 15),
          ),
        );
        position = (lat: result.latitude, lon: result.longitude);
        detected = nearbyCity(position);
        if (detected == null) {
          message =
              'You are outside the two city areas. Choose a city to explore.';
        }
      } else {
        message = 'Location access is off. Choose a city or allow location in Settings.';
      }
    }
  } catch (_) {
    message = 'Could not get a location. You can retry or choose a city.';
  }
  return (
    fix: detected == null ? null : position,
    city: detected,
    message: message,
  );
}

class CityPlace {
  final String name, city, category, note, source;
  final Point? point;
  final String? osm;
  final bool shopping;
  CityPlace(Map<String, dynamic> data)
    : name = data['name'] as String,
      city = data['city'] as String,
      category = data['category'] as String? ?? '',
      osm = data['osm'] as String?,
      shopping = data['shopping'] == true,
      note = data['note'] as String? ?? '',
      source =
          data['source'] as String? ??
          (data['osm'] == null ? nusukGuide : _osm),
      point = data['lat'] == null
          ? null
          : (
              lat: (data['lat'] as num).toDouble(),
              lon: (data['lon'] as num).toDouble(),
            );
  Map<String, dynamic> toJson() => {
    'name': name,
    'city': city,
    'category': category,
    'lat': point?.lat,
    'lon': point?.lon,
    'osm': osm,
    'shopping': shopping,
    'source': source,
  };
}

Future<List<CityPlace>> loadCityPlaces() async {
  final files = await Future.wait(
    [
      'amenities',
      'shops',
      'ziyarah',
    ].map((name) => rootBundle.loadString('assets/cities/$name.json')),
  );
  final amenitiesData = jsonDecode(files.first)['places'] as List;
  final visits = jsonDecode(files.last) as List;
  return [
    ...amenitiesData,
    ...jsonDecode(files[1])['places'] as List,
    ...visits,
  ].map((p) => CityPlace(p as Map<String, dynamic>)).toList();
}

Future<void> openGuideLink(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } on PlatformException {
    // Offer a copyable address if there is no browser or map handler.
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: const Text('Could not open the link.'),
      action: SnackBarAction(
        label: 'Copy link',
        onPressed: () => Clipboard.setData(ClipboardData(text: uri.toString())),
      ),
    ),
  );
}

class RawdahGuide extends StatelessWidget {
  const RawdahGuide({super.key});
  static const steps = [
    (
      'About the Rawdah',
      'Riyaz ul Jannah, also called Al-Rawdah Al-Sharifah, is the area between the Prophet’s house and his pulpit inside the Prophet’s Mosque. A visit is optional and separate from the rites of Umrah.',
    ),
    (
      'Book your visit',
      'Sign in to the official Nusuk app. Find the service for praying in Al-Rawdah Al-Sharifah, choose the visitor and an available time, then confirm. Check that the permit appears in your bookings. Men’s and women’s visiting periods differ.',
    ),
    (
      'If appointments are full',
      'Check Nusuk again for cancellations. If an instant-access option appears while you are near the mosque, follow its instructions. Availability depends on capacity.',
    ),
    (
      'Before you leave',
      'Open the permit and check the date, time, meeting point and entry route for your booking. Friday and seasonal arrangements can differ. Keep the phone charged. Ask the courtyard service centre for wheelchair or language assistance if needed.',
    ),
    (
      'At the meeting point',
      'Follow the signs for your group, have your permit ready for scanning and wait for staff to admit you. If you miss the slot, check Nusuk for available options.',
    ),
    (
      'Inside the Rawdah',
      'Use your time for prayer and personal dua. Keep your voice low, give others space and follow the exit route when directed. For offering salam, follow the separately marked visitor flow.',
    ),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        const Text('Riyaz ul Jannah', style: displayHeading),
        const SizedBox(height: 16),
        Text(
          steps.first.$2,
          style: const TextStyle(fontSize: 16, height: 1.55),
        ),
        const SizedBox(height: 16),
        const PreparationList(
          storageKey: 'rawdahPrep',
          title: 'Visit checklist',
          tasks: [
            'Find my booking in Nusuk',
            'Check my entry time and meeting point',
            'Keep my permit available',
          ],
        ),
        for (final (title, body) in steps.skip(1)) ...[
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(title),
            childrenPadding: const EdgeInsets.only(bottom: 14),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  body,
                  style: const TextStyle(height: 1.55, fontSize: 16),
                ),
              ),
            ],
          ),
          const Divider(height: 1),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          icon: const Icon(Icons.open_in_new),
          label: const Text('Visit official Nusuk'),
          onPressed: () =>
              openGuideLink(context, Uri.parse('https://www.nusuk.sa/')),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: const Text('Sources'),
          children: [
            for (final (label, link) in const [
              (
                'Official appointment guidance',
                'https://spa.gov.sa/en/w2705557',
              ),
              (
                'Instant access and visitor assistance',
                'https://spa.gov.sa/en/N2459265',
              ),
              ('About the Rawdah', 'https://spa.gov.sa/en/N2536419'),
            ])
              TextButton(
                onPressed: () => openGuideLink(context, Uri.parse(link)),
                child: Text(label),
              ),
          ],
        ),
      ],
    ),
  );
}

class CityGuide extends StatefulWidget {
  final String initialCity;
  final bool showZiyarah;
  const CityGuide({
    super.key,
    this.initialCity = "Makkah",
    this.showZiyarah = false,
  });
  @override
  State<CityGuide> createState() => _CityGuideState();
}

class _CityGuideState extends State<CityGuide> {
  late String city = widget.initialCity;
  String category = 'Toilets', query = '';
  late bool amenities = !widget.showZiyarah;
  bool locating = false;
  int limit = 12;
  int? radius;
  Point? fix;
  String? locationMessage;
  late Future<List<CityPlace>> places = loadCityPlaces();

  Future<void> locate() async {
    setState(() {
      locating = true;
      locationMessage = null;
    });
    final found = await findCityLocation();
    if (!mounted) return;
    setState(() {
      locating = false;
      locationMessage = found.message;
      fix = found.fix;
      if (found.city != null) city = found.city!;
      limit = 12;
    });
  }

  String distanceLabel(double metres) => metres < 1000
      ? '${(metres / 10).round() * 10} m'
      : '${(metres / 1000).toStringAsFixed(1)} km';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('City guide')),
    body: SafeArea(
      child: FutureBuilder<List<CityPlace>>(
        future: places,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => places = loadCityPlaces()),
                child: const Text('Reload city guide'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final reference = fix ?? mosqueCentres[city]!;
          final local = snapshot.requireData.where((p) => p.city == city);
          final categories =
              local
                  .where((p) => p.category.isNotEmpty)
                  .map((p) => p.category)
                  .toSet()
                  .toList()
                ..sort();
          final entries = local
              .where(
                (p) => amenities
                    ? p.category == category
                    : p.category.isEmpty &&
                          p.name.toLowerCase().contains(
                            query.trim().toLowerCase(),
                          ),
              )
              .toList();
          double distance(CityPlace p) => p.point == null
              ? double.infinity
              : distanceMetres(reference, p.point!);
          if (radius != null) entries.removeWhere((p) => distance(p) > radius!);
          entries.sort((a, b) => distance(a).compareTo(distance(b)));
          final anchor = fix != null
              ? 'your location'
              : city == 'Makkah'
              ? 'Masjid al-Haram'
              : 'the Prophet’s Mosque';
          void showMap([CityPlace? selected]) {
            HapticFeedback.selectionClick();
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => CityMap(
                  city: city,
                  fix: fix,
                  places: snapshot.requireData,
                  selected: selected,
                  filter: selected == null
                      ? 'All places'
                      : selected.category.isEmpty
                      ? 'Ziyarah'
                      : selected.category,
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final name in mosqueCentres.keys)
                    ButtonSegment(value: name, label: Text(name)),
                ],
                selected: {city},
                onSelectionChanged: locating
                    ? null
                    : (s) => setState(() {
                        city = s.first;
                        fix = null;
                        locationMessage = null;
                        limit = 12;
                      }),
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.my_location, size: 17),
                    label: Text(
                      locating ? 'Finding your location…' : 'Use my location',
                    ),
                    onPressed: locating ? null : locate,
                  ),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Map'),
                    onPressed: () => showMap(),
                  ),
                ],
              ),
              if (locationMessage != null)
                Text(
                  locationMessage!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (city == 'Madinah')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.mosque_outlined),
                  title: const Text('Riyaz ul Jannah'),
                  subtitle: const Text('Booking and visiting the Rawdah'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const RawdahGuide(),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: true, label: Text('Amenities')),
                  ButtonSegment(value: false, label: Text('Ziyarah')),
                ],
                selected: {amenities},
                onSelectionChanged: (s) => setState(() {
                  amenities = s.first;
                  limit = 12;
                }),
              ),
              const SizedBox(height: 14),
              if (amenities)
                DropdownButtonFormField<String>(
                  key: ValueKey(city),
                  initialValue: category,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Find nearby',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final c in {...categories, category}.toList()..sort())
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() {
                    category = v!;
                    limit = 12;
                  }),
                )
              else
                TextFormField(
                  initialValue: query,
                  onChanged: (v) => setState(() {
                    query = v;
                    limit = 12;
                  }),
                  decoration: const InputDecoration(
                    labelText: 'Search ziyarah sites',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
              const SizedBox(height: 10),
              Text(
                'Straight-line distances from $anchor.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              NearbyRadius(
                value: radius,
                onChanged: (v) => setState(() {
                  radius = v;
                  limit = 12;
                }),
              ),
              if (!amenities)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'These optional visits include regional excursions. Check public access before travelling.',
                  ),
                ),
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    amenities
                        ? 'No places match these filters.'
                        : 'No matching sites.',
                  ),
                ),
              for (final p in entries.take(limit))
                if (amenities)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(p.name),
                    subtitle: Text(distanceLabel(distance(p))),
                    trailing: const Icon(Icons.map_outlined),
                    onTap: () => showMap(p),
                  )
                else
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(p.name),
                    subtitle: p.point == null
                        ? null
                        : Text(distanceLabel(distance(p))),
                    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(p.note, style: const TextStyle(height: 1.5)),
                      Wrap(
                        children: [
                          if (p.point != null)
                            TextButton.icon(
                              onPressed: () => showMap(p),
                              icon: const Icon(Icons.map_outlined),
                              label: const Text('View map'),
                            )
                          else
                            const Padding(
                              padding: EdgeInsets.all(8),
                              child: Text('Map pin unavailable'),
                            ),
                          TextButton(
                            onPressed: () =>
                                openGuideLink(context, Uri.parse(p.source)),
                            child: const Text('Source'),
                          ),
                        ],
                      ),
                    ],
                  ),
              if (entries.length > limit)
                TextButton(
                  onPressed: () => setState(() => limit += 12),
                  child: Text('Show more (${entries.length - limit})'),
                ),
              if (amenities) ...[
                const Divider(),
                const Text(
                  'Saved places around the two holy mosques. Check signs for entrances, floors and current access.',
                ),
                TextButton(
                  onPressed: () => openGuideLink(context, Uri.parse(_osm)),
                  child: const Text('© OpenStreetMap contributors · ODbL'),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}
