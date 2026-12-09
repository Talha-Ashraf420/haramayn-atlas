import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:umrah_companion/city_guide.dart';
import 'package:umrah_companion/walking_route.dart';

class _Positions extends GeolocatorPlatform {
  final updates = StreamController<Position>.broadcast();
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      updates.stream;

  void move(double lat, double lon, {DateTime? at, double accuracy = 5}) {
    updates.add(
      Position(
        latitude: lat,
        longitude: lon,
        timestamp: at ?? DateTime.now(),
        accuracy: accuracy,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      ),
    );
  }
}

void main() {
  test('Pedestrian directions decode six-decimal route geometry', () {
    final route = WalkingRoute.fromJson({
      'trip': {
        'summary': {'length': 0.567, 'time': 414.539},
        'legs': [
          {
            'shape': 'uwgtm@kjppjAlBA',
            'maneuvers': [
              {'instruction': 'Walk south on the walkway.'},
            ],
          },
        ],
      },
    });
    expect(route.points.length, 2);
    expect(route.points.first.latitude, closeTo(24.465803, 0.00002));
    expect(route.points.last.latitude, lessThan(route.points.first.latitude));
    expect(route.minutes, 7);
    expect(route.kilometres, 0.567);
    expect(route.steps.single, contains('south'));
  });

  testWidgets(
    'Fractional zoom keeps pins stable while a live fix moves and starts a walking route',
    (t) async {
      final previous = GeolocatorPlatform.instance;
      final gps = _Positions();
      GeolocatorPlatform.instance = gps;
      addTearDown(() async {
        GeolocatorPlatform.instance = previous;
        await gps.updates.close();
      });
      final place = CityPlace({
        'name': 'Test pharmacy',
        'category': 'Pharmacies',
        'city': 'Makkah',
        'lat': 21.423,
        'lon': 39.826,
      });
      final other = CityPlace({
        'name': 'Water',
        'category': 'Water',
        'city': 'Makkah',
        'lat': 21.424,
        'lon': 39.827,
      });
      final requests = <LatLng>[];
      await t.pumpWidget(
        MaterialApp(
          home: CityMap(
            city: 'Makkah',
            filter: 'All places',
            places: [place, other],
            selected: place,
            walkingRouter: (from, to) async {
              requests.add(from);
              return WalkingRoute(
                [from, to],
                ['Follow the footpath.'],
                0.15,
                2,
              );
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final controller = t
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!;
      List<Marker> pins() =>
          t.widget<MarkerLayer>(find.byKey(const ValueKey('places'))).markers;
      final initial = pins();
      controller.move(controller.camera.center, 17.3);
      await t.pump();
      expect(identical(pins(), initial), isTrue);
      gps.move(21.42249, 39.82621);
      await t.pump();
      gps.move(21.42260, 39.82620);
      await t.pump();
      expect(
        t
            .widget<MarkerLayer>(find.byKey(const ValueKey('gps')))
            .markers
            .single
            .point,
        const LatLng(21.42260, 39.82620),
      );
      expect(identical(pins(), initial), isTrue);
      await t.tap(find.text('Directions'));
      await t.pumpAndSettle();
      expect(requests.single, const LatLng(21.42260, 39.82620));
      expect(find.byType(PolylineLayer), findsOneWidget);
      await t.tap(find.text('Steps'));
      await t.pumpAndSettle();
      expect(find.text('Follow the footpath.'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      expect(gps.updates.hasListener, isFalse);
    },
  );
  test(
    'Walk progress advances the turn, ignores weak GPS and recognises arrival',
    () {
      const start = LatLng(24, 39),
          corner = LatLng(24.001, 39),
          end = LatLng(24.001, 39.001);
      final walk = WalkProgress(
        const WalkingRoute(
          [start, corner, end],
          ['Turn right', 'Arrive'],
          0.21,
          3,
          turns: [
            (index: 1, type: 10, instruction: 'Turn right'),
            (index: 2, type: 4, instruction: 'Arrive'),
          ],
        ),
      );
      final now = DateTime.utc(2026, 12, 10);
      walk.update(start, 5, now);
      expect(walk.next.instruction, 'Turn right');
      expect(walk.toTurn, closeTo(111, 2));
      walk.update(
        const LatLng(24.001, 39.0002),
        5,
        now.add(const Duration(seconds: 5)),
      );
      expect(walk.next.index, 2);
      expect(walk.toTurn, closeTo(81, 2));
      final before = walk.remaining;
      expect(
        walk.update(end, 80, now.add(const Duration(seconds: 7))),
        isFalse,
      );
      expect(walk.remaining, before);
      walk.update(end, 5, now.add(const Duration(seconds: 9)));
      expect(walk.arrived, isTrue);
    },
  );

  testWidgets(
    'Wrong turn reroutes once from the current position and ending the walk stops rerouting',
    (t) async {
      final previous = GeolocatorPlatform.instance;
      final gps = _Positions();
      GeolocatorPlatform.instance = gps;
      addTearDown(() async {
        GeolocatorPlatform.instance = previous;
        await gps.updates.close();
      });
      const origin = LatLng(21.4224, 39.8262),
          corner = LatLng(21.4234, 39.8262),
          end = LatLng(21.4234, 39.8272);
      final destination = CityPlace({
        'name': 'Pharmacy',
        'city': 'Makkah',
        'category': 'Pharmacies',
        'lat': end.latitude,
        'lon': end.longitude,
      });
      final calls = <LatLng>[];
      await t.pumpWidget(
        MaterialApp(
          home: CityMap(
            city: 'Makkah',
            filter: 'All places',
            places: [destination],
            selected: destination,
            walkingRouter: (from, to) async {
              calls.add(from);
              return WalkingRoute(
                [from, corner, to],
                ['Turn right', 'Arrive'],
                0.21,
                3,
                turns: [
                  (index: 1, type: 10, instruction: 'Turn right'),
                  (index: 2, type: 4, instruction: 'Arrive'),
                ],
              );
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final base = DateTime.now().subtract(const Duration(seconds: 22));
      gps.move(origin.latitude, origin.longitude, at: base);
      await t.pump();
      await t.tap(find.text('Directions'));
      await t.pumpAndSettle();
      expect(find.textContaining('m · Turn right'), findsOneWidget);
      expect(
        t
            .widget<MarkerLayer>(find.byKey(const ValueKey('next-turn')))
            .markers
            .single
            .point,
        corner,
      );
      gps.move(21.42255, 39.82565, at: base.add(const Duration(seconds: 5)));
      await t.pump();
      expect(calls.length, 1);
      gps.move(21.42255, 39.82560, at: base.add(const Duration(seconds: 12)));
      await t.pumpAndSettle();
      expect(calls, [origin, const LatLng(21.42255, 39.82560)]);
      await t.tap(find.text('End walk'));
      await t.pumpAndSettle();
      gps.move(21.4226, 39.8250, at: base.add(const Duration(seconds: 18)));
      await t.pump();
      expect(calls.length, 2);
      expect(find.byType(PolylineLayer), findsNothing);
      expect(find.byKey(const ValueKey('next-turn')), findsNothing);
      await t.pumpWidget(const SizedBox());
    },
  );
}
