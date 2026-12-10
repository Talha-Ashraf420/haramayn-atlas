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

import 'trip_plan.dart';
import 'trip_planner.dart' show TripSetup;

part 'city_map.dart';
part 'city_directory.dart';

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
  final bool showZiyarah, showAmenities;
  final Point? hotelOrigin;
  final VoidCallback? onTripSaved;
  const CityGuide({
    super.key,
    this.initialCity = "Makkah",
    this.showZiyarah = false,
    this.showAmenities = false,
    this.hotelOrigin,
    this.onTripSaved,
  });
  @override
  State<CityGuide> createState() => _CityGuideState();
}
