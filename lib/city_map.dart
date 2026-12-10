part of 'city_guide.dart';

LatLng _latLng(Point point) => LatLng(point.lat, point.lon);
const _ink = Color(0xff171717);
const _siteInk = Color(0xff555555);
final _streetBounds = {
  'Makkah': LatLngBounds(
    const LatLng(21.415, 39.819),
    const LatLng(21.430, 39.833),
  ),
  'Madinah': LatLngBounds(
    const LatLng(24.461, 39.602),
    const LatLng(24.475, 39.619),
  ),
};

String _walkDistance(double metres) => metres < 1000
    ? '${metres.round()} m'
    : '${(metres / 1000).toStringAsFixed(1)} km';

IconData _turnIcon(int type) => switch (type) {
  4 || 5 || 6 => Icons.flag_outlined,
  9 || 23 => Icons.turn_slight_right,
  10 || 11 => Icons.turn_right,
  14 || 15 => Icons.turn_left,
  16 || 24 => Icons.turn_slight_left,
  12 => Icons.u_turn_right,
  13 => Icons.u_turn_left,
  8 || 17 || 22 => Icons.straight,
  _ => Icons.directions_walk,
};

class CityMap extends StatefulWidget {
  final String city, filter;
  final Point? fix;
  final List<CityPlace> places;
  final CityPlace? selected;
  final Future<WalkingRoute> Function(LatLng, LatLng) walkingRouter;
  const CityMap({
    super.key,
    required this.city,
    required this.filter,
    required this.places,
    this.fix,
    this.selected,
    this.walkingRouter = fetchWalkingRoute,
  });
  @override
  State<CityMap> createState() => _CityMapState();
}

class _CityMapState extends State<CityMap> with WidgetsBindingObserver {
  final controller = MapController();
  late String city = widget.city, filter = widget.filter;
  late Point? fix = widget.fix;
  late CityPlace? selected = widget.selected;
  StreamSubscription<Position>? subscription;
  Position? reading;
  bool locating = false, following = false, routing = false, active = true;
  bool initiallyCentre = true;
  int generation = 0, requestId = 0;
  WalkingRoute? route;
  WalkProgress? progress;
  String? routeError;
  (String, String, CityPlace?, int)? markerState;
  List<Marker> cachedMarkers = [];

  late final initialCentre = _latLng(
    widget.selected?.point ?? widget.fix ?? mosqueCentres[widget.city]!,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) watchIfAllowed();
    });
  }

  bool valid(int token) => mounted && active && generation == token;
  bool granted(LocationPermission p) =>
      p == LocationPermission.always || p == LocationPermission.whileInUse;

  Future<void> watchIfAllowed() async {
    final token = generation;
    try {
      if (granted(await Geolocator.checkPermission()) && valid(token)) {
        watch(token);
      }
    } catch (_) {
      // Browsing works before location is available.
    }
  }

  void watch(int token) {
    if (subscription != null || !valid(token)) return;
    subscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 3,
          ),
        ).listen(
          (p) {
            if (valid(token)) applyReading(p);
          },
          onError: (Object error) {
            if (!valid(token)) return;
            subscription?.cancel();
            subscription = null;
            setState(() {
              reading = null;
              fix = null;
              following = false;
            });
            notice('Live location paused. Tap My location to retry.');
          },
          cancelOnError: true,
        );
  }

  void applyReading(Position p) {
    if (DateTime.now().difference(p.timestamp) > const Duration(minutes: 1) ||
        (reading != null && p.timestamp.isBefore(reading!.timestamp))) {
      return;
    }
    final next = (lat: p.latitude, lon: p.longitude);
    final centre =
        following ||
        (initiallyCentre && selected == null && nearbyCity(next) == city);
    initiallyCentre = false;
    setState(() {
      fix = next;
      reading = p;
    });
    final trip = progress;
    if (trip != null) {
      final shouldReroute = trip.update(_latLng(next), p.accuracy, p.timestamp);
      if (trip.offSince == null && route != null) routeError = null;
      if (shouldReroute && !routing && selected != null) {
        unawaited(directions(selected!, rerouteFrom: _latLng(next)));
      }
    }
    if (centre) controller.move(_latLng(next), controller.camera.zoom);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !active) {
      active = true;
      watchIfAllowed();
    } else if (active &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      active = false;
      generation++;
      requestId++;
      subscription?.cancel();
      subscription = null;
      setState(() {
        locating = false;
        routing = false;
        reading = null;
        fix = null;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    subscription?.cancel();
    controller.dispose();
    super.dispose();
  }

  void notice(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<Point?> currentPosition() async {
    final token = generation;
    final last = reading;
    if (last != null &&
        DateTime.now().difference(last.timestamp) <
            const Duration(seconds: 30)) {
      return fix;
    }
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (valid(token)) notice('Turn on device location and try again.');
        return null;
      }
      var access = await Geolocator.checkPermission();
      if (!valid(token)) return null;
      if (access == LocationPermission.denied) {
        access = await Geolocator.requestPermission();
      }
      if (!valid(token)) return null;
      if (!granted(access)) {
        notice('Allow location while using the app to see where you are.');
        return null;
      }
      watch(token);
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!valid(token)) return null;
      applyReading(p);
      if (reading != null) return fix;
    } catch (_) {
      if (!valid(token)) return null;
    }
    notice('Could not get a current position. Try My location again.');
    return null;
  }

  Future<void> locate() async {
    final token = generation;
    setState(() => locating = true);
    final point = await currentPosition();
    if (!valid(token)) return;
    final detected = point == null ? null : nearbyCity(point);
    setState(() {
      locating = false;
      if (point == null) return;
      if (detected != null && detected != city) {
        city = detected;
        filter = 'All places';
        choose(null);
      }
      following = true;
    });
    if (point != null) controller.move(_latLng(point), 17);
  }

  void choose(CityPlace? place) {
    initiallyCentre = false;
    following = false;
    selected = place;
    route = null;
    progress = null;
    routeError = null;
    routing = false;
    requestId++;
  }

  Future<void> directions(CityPlace destination, {LatLng? rerouteFrom}) async {
    final id = ++requestId;
    final starting = route == null;
    setState(() {
      routing = true;
      routeError = null;
      initiallyCentre = false;
    });
    try {
      LatLng? origin = rerouteFrom;
      if (origin == null) {
        final position = await currentPosition();
        if (position == null || !mounted || requestId != id) return;
        origin = _latLng(position);
      }
      final result = await widget.walkingRouter(
        origin,
        _latLng(destination.point!),
      );
      if (!mounted || requestId != id) return;
      // The walker can return to the original path while the request is in flight.
      if (rerouteFrom != null && progress?.offSince == null) return;
      final updated = WalkProgress(result);
      final latest = reading;
      if (latest != null) {
        updated.update(
          LatLng(latest.latitude, latest.longitude),
          latest.accuracy,
          latest.timestamp,
        );
        if (!starting) updated.lastAttempt = latest.timestamp;
      }
      setState(() {
        route = result;
        progress = updated;
        if (starting) following = true;
      });
      if (rerouteFrom == null) HapticFeedback.lightImpact();
      if (starting) controller.move(fix == null ? origin : _latLng(fix!), 17);
    } catch (_) {
      if (mounted && requestId == id) {
        setState(
          () => routeError = route == null
              ? 'Could not get walking directions. Check your connection and try again.'
              : 'Route update unavailable. Showing your last route.',
        );
      }
    } finally {
      if (mounted && requestId == id) setState(() => routing = false);
    }
  }

  void showSteps(WalkingRoute trip) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Walking directions',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (var i = 0; i < trip.steps.length; i++)
            ListTile(leading: Text('${i + 1}'), title: Text(trip.steps[i])),
        ],
      ),
    ),
  );

  void selectPlace(CityPlace place) {
    setState(() => choose(place));
    controller.move(
      _latLng(place.point!),
      controller.camera.zoom.clamp(17.0, 19.0),
    );
  }

  Future<void> selectGroup(List<CityPlace> group) async {
    HapticFeedback.selectionClick();
    if (group.length == 1) {
      selectPlace(group.first);
      return;
    }
    final choice = await showModalBottomSheet<CityPlace>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                '${group.length} places here',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final place in group)
              ListTile(
                title: Text(place.name),
                subtitle: Text(
                  place.category.isEmpty ? 'Ziyarah' : place.category,
                ),
                onTap: () => Navigator.pop(context, place),
              ),
          ],
        ),
      ),
    );
    if (mounted && choice != null) selectPlace(choice);
  }

  List<Marker> markers(MapCamera camera, List<CityPlace> places) {
    // Keep each world grid fixed for an entire zoom level, including during a pinch.
    final level = camera.zoom.floor();
    final state = (city, filter, selected, level);
    if (state == markerState) return cachedMarkers;
    markerState = state;
    final groups = <(int, int), List<CityPlace>>{};
    for (final place in places) {
      if (place == selected) continue;
      final pos = camera.projectAtZoom(_latLng(place.point!), level.toDouble());
      final cell = ((pos.dx / 48).floor(), (pos.dy / 48).floor());
      (groups[cell] ??= []).add(place);
    }
    return cachedMarkers = [
      for (final entry in groups.entries)
        placeMarker(
          entry.value,
          key: entry.value.length == 1
              ? ObjectKey(entry.value.first)
              : ValueKey((level, entry.key)),
        ),
      if (selected != null)
        placeMarker([selected!], key: ObjectKey(selected), highlighted: true),
    ];
  }

  Marker placeMarker(
    List<CityPlace> group, {
    required Key key,
    bool highlighted = false,
  }) {
    final p = group.first;
    final isSite = group.every((p) => p.category.isEmpty);
    final clustered = group.length > 1;
    final point = clustered
        ? LatLng(
            group.fold(0.0, (v, p) => v + p.point!.lat) / group.length,
            group.fold(0.0, (v, p) => v + p.point!.lon) / group.length,
          )
        : _latLng(p.point!);
    final name = clustered ? '${group.length} places' : p.name;
    return Marker(
      key: key,
      point: point,
      width: 44,
      height: 44,
      child: Semantics(
        button: true,
        label: name,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => selectGroup(group),
          child: Center(
            child: Container(
              width: highlighted ? 35 : 30,
              height: highlighted ? 35 : 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSite ? _siteInk : _ink,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white,
                  width: highlighted ? 3 : 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: clustered
                  ? Text(
                      '${group.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : Icon(
                      isSite ? Icons.mosque_outlined : Icons.place_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final local = widget.places.where((p) => p.city == city && p.point != null);
    final categories =
        local.map((p) => p.category).where((c) => c.isNotEmpty).toSet().toList()
          ..sort();
    final entries = local
        .where(
          (p) =>
              filter == 'All places' ||
              (filter == 'Ziyarah' ? p.category.isEmpty : filter == p.category),
        )
        .toList();
    final bounds = _streetBounds[city]!;
    final focus = selected;
    return Scaffold(
      appBar: AppBar(
        title: Text('$city map'),
        actions: [
          TextButton.icon(
            label: const Text('My location'),
            onPressed: locating || routing ? null : locate,
            icon: locating
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(
                children: [
                  DropdownButton<String>(
                    value: city,
                    underline: const SizedBox(),
                    items: [
                      for (final name in mosqueCentres.keys)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: locating
                        ? null
                        : (name) {
                            if (name == null || name == city) return;
                            setState(() {
                              city = name;
                              filter = 'All places';
                              choose(null);
                            });
                            controller.move(_latLng(mosqueCentres[city]!), 17);
                          },
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: filter,
                      underline: const SizedBox(),
                      items: [
                        for (final name in [
                          'All places',
                          'Ziyarah',
                          ...categories,
                        ])
                          DropdownMenuItem(value: name, child: Text(name)),
                      ],
                      onChanged: (value) => setState(() {
                        filter = value!;
                        choose(null);
                      }),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FlutterMap(
                mapController: controller,
                options: MapOptions(
                  initialCenter: initialCentre,
                  initialZoom: 17,
                  minZoom: 6,
                  maxZoom: 19,
                  backgroundColor: const Color(0xfff6f6f6),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onPositionChanged: (_, gesture) {
                    if (gesture) {
                      following = false;
                      initiallyCentre = false;
                    }
                  },
                  onTap: (_, _) {
                    if (selected != null && route == null) {
                      setState(() => choose(null));
                    }
                  },
                ),
                children: [
                  Builder(
                    builder: (context) {
                      final camera = MapCamera.of(context);
                      final inside =
                          bounds.contains(camera.visibleBounds.northEast) &&
                          bounds.contains(camera.visibleBounds.southWest);
                      return Stack(
                        children: [
                          ColorFiltered(
                            colorFilter: const ColorFilter.matrix([
                              .2126,
                              .7152,
                              .0722,
                              0,
                              0,
                              .2126,
                              .7152,
                              .0722,
                              0,
                              0,
                              .2126,
                              .7152,
                              .0722,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                            ]),
                            child: Stack(
                              children: [
                                if (!inside) const _RegionalStreets(),
                                OverlayImageLayer(
                                  overlayImages: [
                                    OverlayImage(
                                      bounds: bounds,
                                      imageProvider: AssetImage(
                                        'assets/cities/${city.toLowerCase()}-streets.png',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (route != null)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: route!.points,
                                  color: _ink,
                                  strokeWidth: 5,
                                  borderColor: Colors.white,
                                  borderStrokeWidth: 2,
                                ),
                              ],
                            ),
                          MarkerLayer(
                            key: const ValueKey('places'),
                            markers: markers(camera, entries),
                          ),
                          if (progress case final walk? when !walk.arrived)
                            MarkerLayer(
                              key: const ValueKey('next-turn'),
                              markers: [
                                Marker(
                                  point: walk.route.points[walk.next.index],
                                  width: 34,
                                  height: 34,
                                  child: IgnorePointer(
                                    child: Semantics(
                                      label: walk.next.instruction,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: Colors.black,
                                            width: 2,
                                          ),
                                        ),
                                        child: Icon(
                                          _turnIcon(walk.next.type),
                                          size: 22,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (fix != null)
                            MarkerLayer(
                              key: const ValueKey('gps'),
                              markers: [
                                Marker(
                                  point: _latLng(fix!),
                                  width: 26,
                                  height: 26,
                                  child: IgnorePointer(
                                    child: Semantics(
                                      label: 'Your location',
                                      child: Container(
                                        margin: const EdgeInsets.all(3),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.black,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 3,
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              blurRadius: 5,
                                              color: Colors.black38,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (route == null &&
                              entries.isNotEmpty &&
                              !entries.any(
                                (p) => camera.visibleBounds.contains(
                                  _latLng(p.point!),
                                ),
                              ))
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 28),
                                child: FilledButton.tonalIcon(
                                  icon: const Icon(Icons.near_me_outlined),
                                  label: const Text('Show closest place'),
                                  onPressed: () {
                                    final centre = (
                                      lat: camera.center.latitude,
                                      lon: camera.center.longitude,
                                    );
                                    final nearest = entries.reduce(
                                      (a, b) =>
                                          distanceMetres(centre, a.point!) <=
                                              distanceMetres(centre, b.point!)
                                          ? a
                                          : b,
                                    );
                                    selectPlace(nearest);
                                  },
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  if (progress case final walk?)
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Material(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(14),
                          child: ListTile(
                            leading: Icon(
                              walk.arrived
                                  ? Icons.flag
                                  : _turnIcon(walk.next.type),
                              color: Colors.white,
                              size: 28,
                            ),
                            title: Text(
                              walk.arrived
                                  ? 'You have arrived'
                                  : routing
                                  ? 'Updating walking route…'
                                  : '${walk.toTurn.round()} m · ${walk.next.instruction}',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              walk.arrived
                                  ? selected!.name
                                  : '${_walkDistance(walk.remaining)} remaining',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Material(
                      color: const Color(0xf5ffffff),
                      child: InkWell(
                        onTap: () => openGuideLink(context, Uri.parse(_osm)),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (focus != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .27,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        title: Text(focus.name),
                        subtitle: Text(
                          route == null
                              ? (focus.category.isEmpty
                                    ? 'Ziyarah'
                                    : focus.category)
                              : progress!.arrived
                              ? 'Walk complete'
                              : '${(route!.minutes * progress!.remaining / (progress!.offsets.last == 0 ? 1 : progress!.offsets.last)).ceil()} min remaining',
                        ),
                        trailing: IconButton(
                          tooltip: 'Close details',
                          onPressed: () => setState(() => choose(null)),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            if (route == null || routeError != null)
                              FilledButton.tonalIcon(
                                onPressed: routing || locating
                                    ? null
                                    : () => directions(focus),
                                icon: const Icon(Icons.directions_walk),
                                label: Text(
                                  routing
                                      ? 'Finding route…'
                                      : route == null
                                      ? 'Directions'
                                      : 'Refresh route',
                                ),
                              ),
                            if (route == null)
                              TextButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => MeetingCard(
                                      suggestedPlace:
                                          '${focus.name}, ${focus.city}',
                                    ),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.groups_outlined,
                                  size: 18,
                                ),
                                label: const Text('Meet here'),
                              ),
                            if (route != null) ...[
                              FilledButton.tonalIcon(
                                onPressed: () => showSteps(route!),
                                icon: const Icon(
                                  Icons.format_list_bulleted,
                                  size: 18,
                                ),
                                label: const Text('Steps'),
                              ),
                              TextButton(
                                onPressed: () => setState(() => choose(focus)),
                                child: const Text('End walk'),
                              ),
                              if (routeError == null)
                                IconButton(
                                  tooltip: 'Refresh route',
                                  onPressed: routing || locating
                                      ? null
                                      : () => directions(focus),
                                  icon: const Icon(Icons.refresh, size: 20),
                                ),
                            ],
                          ],
                        ),
                      ),
                      if (route == null || routeError != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                          child: Text(
                            routeError ?? 'Directions and automatic rerouting share your current position and destination with FOSSGIS.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      if (route == null && focus.note.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: Text(focus.note),
                        ),
                    ],
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  filter == 'Ziyarah'
                      ? 'Tap a pin to read about a site.'
                      : 'Tap a pin for details or a number for nearby places.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RegionalStreets extends StatefulWidget {
  const _RegionalStreets();
  @override
  State<_RegionalStreets> createState() => _RegionalStreetsState();
}

class _RegionalStreetsState extends State<_RegionalStreets> {
  bool failed = false;
  int attempt = 0;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      TileLayer(
        key: ValueKey(attempt),
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'app.umrah.umrahCompanion',
        panBuffer: 0,
        maxNativeZoom: 19,
        errorTileCallback: (_, _, _) {
          if (mounted && !failed) setState(() => failed = true);
        },
      ),
      if (failed)
        Align(
          alignment: Alignment.topCenter,
          child: Material(
            color: Colors.white,
            child: TextButton(
              onPressed: () => setState(() {
                failed = false;
                attempt++;
              }),
              child: const Text('Street tiles unavailable · Retry'),
            ),
          ),
        ),
    ],
  );
}
