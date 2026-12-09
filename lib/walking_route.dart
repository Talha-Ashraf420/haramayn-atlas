import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

typedef WalkingTurn = ({int index, int type, String instruction});

class WalkingRoute {
  final List<LatLng> points;
  final List<String> steps;
  final double kilometres;
  final int minutes;

  final List<WalkingTurn> turns;
  const WalkingRoute(
    this.points,
    this.steps,
    this.kilometres,
    this.minutes, {
    this.turns = const [],
  });

  factory WalkingRoute.fromJson(Map<String, dynamic> json) {
    final trip = json['trip'] as Map<String, dynamic>;
    final summary = trip['summary'] as Map<String, dynamic>;
    final leg = (trip['legs'] as List).single as Map<String, dynamic>;
    final shape = leg['shape'] as String;
    final points = <LatLng>[];
    var index = 0, lat = 0, lon = 0;
    int delta() {
      var value = 0;
      for (var shift = 0; shift <= 30 && index < shape.length; shift += 5) {
        final byte = shape.codeUnitAt(index++) - 63;
        if (byte < 0 || byte > 63) break;
        value |= (byte & 31) << shift;
        if (byte < 32) return value.isOdd ? ~(value >> 1) : value >> 1;
      }
      throw const FormatException('Invalid route geometry');
    }

    while (index < shape.length) {
      lat += delta();
      lon += delta();
      if (lat.abs() > 90000000 || lon.abs() > 180000000) {
        throw const FormatException('Invalid route coordinate');
      }
      points.add(LatLng(lat / 1e6, lon / 1e6));
    }
    if (points.length < 2) throw const FormatException('Empty route');
    final steps = [
      for (final step in leg['maneuvers'] as List)
        if (step['instruction'] is String) step['instruction'] as String,
    ];
    final turns = <WalkingTurn>[];
    for (final step in leg['maneuvers'] as List) {
      final index = step['begin_shape_index'];
      if (index is int &&
          index >= 0 &&
          index < points.length &&
          step['instruction'] is String) {
        turns.add((
          index: index,
          type: step['type'] as int? ?? 0,
          instruction: step['instruction'] as String,
        ));
      }
    }
    return WalkingRoute(
      points,
      steps,
      (summary['length'] as num).toDouble(),
      ((summary['time'] as num) / 60).ceil(),
      turns: turns,
    );
  }
}

// Distances in metres along the pedestrian polyline. Match to segments so a
// long straight path still gives continuous progress between its vertices.
class WalkProgress {
  final WalkingRoute route;
  final List<double> offsets = [0];
  double travelled = 0, furthest = 0;
  bool arrived = false;
  DateTime? offSince, lastAttempt, lastSample;
  static const _distance = Distance(roundResult: false);

  WalkProgress(this.route) {
    for (var i = 1; i < route.points.length; i++) {
      offsets.add(
        offsets.last + _distance(route.points[i - 1], route.points[i]),
      );
    }
  }
  double get remaining => math.max(0, offsets.last - travelled);
  WalkingTurn get next {
    for (final turn in route.turns) {
      if (turn.index > 0 && offsets[turn.index] + 3 > travelled) return turn;
    }
    return (
      index: route.points.length - 1,
      type: 4,
      instruction: 'Arrive at your destination.',
    );
  }

  double get toTurn => math.max(0, offsets[next.index] - travelled);

  bool update(LatLng gps, double accuracy, DateTime time) {
    if (arrived || (lastSample != null && !time.isAfter(lastSample!))) {
      return false;
    }
    if (lastSample != null &&
        time.difference(lastSample!) > const Duration(seconds: 30)) {
      offSince = null;
    }
    lastSample = time;
    if (!accuracy.isFinite || accuracy <= 0 || accuracy > 30) {
      offSince = null;
      return false;
    }
    final lonScale = 111195 * math.cos(gps.latitude * math.pi / 180);
    var bestScore = double.infinity, miss = double.infinity, along = travelled;
    for (var i = 1; i < offsets.length; i++) {
      final a = route.points[i - 1], b = route.points[i];
      final x = (a.longitude - gps.longitude) * lonScale,
          y = (a.latitude - gps.latitude) * 111195;
      final dx = (b.longitude - a.longitude) * lonScale,
          dy = (b.latitude - a.latitude) * 111195;
      final squared = dx * dx + dy * dy;
      if (squared == 0) continue;
      final t = (-(x * dx + y * dy) / squared).clamp(0.0, 1.0);
      final separation = math.sqrt(
        math.pow(x + t * dx, 2) + math.pow(y + t * dy, 2),
      );
      final metres = offsets[i - 1] + t * (offsets[i] - offsets[i - 1]);
      // Prefer the current branch when two parts of a route cross.
      final score =
          separation + math.min(6.0, (metres - travelled).abs() * 0.025);
      if (score < bestScore) {
        bestScore = score;
        miss = separation;
        along = metres;
      }
    }
    final offPath = miss > math.max(24, accuracy * 1.8);
    if (!offPath) {
      travelled = along;
      furthest = math.max(furthest, along);
      arrived = remaining <= 12 && _distance(gps, route.points.last) <= 15;
    }
    if (arrived ||
        (!offPath && furthest - along < math.max(35, accuracy * 2))) {
      offSince = null;
      return false;
    }
    offSince ??= time;
    if (time.difference(offSince!) < const Duration(seconds: 6) ||
        (lastAttempt != null &&
            time.difference(lastAttempt!) < const Duration(seconds: 25))) {
      return false;
    }
    lastAttempt = time;
    return true;
  }
}

Future<WalkingRoute> fetchWalkingRoute(
  LatLng origin,
  LatLng destination,
) async {
  final uri = Uri.https('valhalla1.openstreetmap.de', '/route', {
    'json': jsonEncode({
      'locations': [
        for (final p in [origin, destination])
          {'lat': p.latitude, 'lon': p.longitude},
      ],
      'costing': 'pedestrian',
      'units': 'kilometers',
      'language': 'en-US',
      'shape_format': 'polyline6',
    }),
  });
  final client = HttpClient()..userAgent = 'UmrahCompanion/1.5';
  try {
    return await (() async {
      final response = await (await client.getUrl(uri)).close();
      if (response.statusCode != 200) {
        throw const FormatException('Walking route unavailable');
      }
      final body = await response.transform(utf8.decoder).join();
      return WalkingRoute.fromJson(jsonDecode(body) as Map<String, dynamic>);
    })().timeout(const Duration(seconds: 15));
  } finally {
    client.close(force: true);
  }
}
