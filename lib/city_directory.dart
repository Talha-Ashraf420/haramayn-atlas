part of 'city_guide.dart';

enum _Section {
  all('All'),
  visits('Ziyarah'),
  essentials('Amenities'),
  shops('Shops');

  final String label;
  const _Section(this.label);
  bool includes(CityPlace p) => switch (this) {
    _Section.all => true,
    _Section.visits => p.category.isEmpty,
    _Section.essentials => p.category.isNotEmpty && !p.shopping,
    _Section.shops => p.shopping,
  };
}

String _placeType(CityPlace p) => p.category.isEmpty ? 'Ziyarah' : p.category;
String _placeTitle(CityPlace p) =>
    p.category.isNotEmpty && RegExp(r'^[0-9٠-٩]').hasMatch(p.name)
    ? '${p.category} · ${p.name}'
    : p.name;

IconData _placeIcon(CityPlace p) => switch (p.category) {
  '' => Icons.mosque_outlined,
  'Toilets' => Icons.wc_outlined,
  'Drinking water' => Icons.water_drop_outlined,
  'Medical care' || 'Pharmacies' => Icons.local_pharmacy_outlined,
  'ATMs' => Icons.atm,
  'Parking' => Icons.local_parking,
  'Transport' => Icons.directions_bus_outlined,
  'Food' => Icons.restaurant_outlined,
  _ => p.shopping ? Icons.shopping_bag_outlined : Icons.place_outlined,
};

class _CityGuideState extends State<CityGuide> {
  late String city = widget.initialCity;
  late _Section section = widget.showZiyarah
      ? _Section.visits
      : widget.showAmenities
      ? _Section.essentials
      : _Section.all;
  final search = TextEditingController();
  String? category, locationMessage;
  int? radius;
  Point? fix;
  bool locating = false;
  int limit = 15;
  late Future<List<CityPlace>> places = loadCityPlaces();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void changeCity(String value) {
    if (value == city) return;
    HapticFeedback.selectionClick();
    setState(() {
      city = value;
      fix = null;
      category = null;
      radius = null;
      search.clear();
      locationMessage = null;
      limit = 15;
    });
  }

  Future<void> locate() async {
    setState(() {
      locating = true;
      locationMessage = null;
    });
    final found = await findCityLocation();
    if (!mounted) return;
    if (found.city != null) changeCity(found.city!);
    setState(() {
      locating = false;
      fix = found.fix;
      locationMessage = found.message;
      limit = 15;
    });
  }

  Future<void> filters(List<String> categories) async {
    var nextCategory = category;
    var nextRadius = radius;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Filter places', style: displayHeading),
                const SizedBox(height: 18),
                const Text(
                  'Distance',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                NearbyRadius(
                  value: nextRadius,
                  onChanged: (v) => update(() => nextRadius = v),
                ),
                if (categories.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: nextCategory ?? '',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Every category'),
                      ),
                      for (final v in categories)
                        DropdownMenuItem(value: v, child: Text(v)),
                    ],
                    onChanged: (v) =>
                        update(() => nextCategory = v == '' ? null : v),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Show places'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (apply == true && mounted) {
      HapticFeedback.selectionClick();
      setState(() {
        category = nextCategory;
        radius = nextRadius;
        limit = 15;
      });
    }
  }

  void showMap(List<CityPlace> all, [CityPlace? p]) {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CityMap(
          city: city,
          fix: fix,
          places: all,
          selected: p,
          filter: p == null ? 'All places' : _placeType(p),
        ),
      ),
    );
  }

  Future<void> detail(
    CityPlace p,
    List<CityPlace> all,
    String? distance,
    String origin,
  ) async {
    HapticFeedback.selectionClick();
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${p.city}   /   ${_placeType(p)}',
                style: Theme.of(c).textTheme.labelMedium,
              ),
              const SizedBox(height: 8),
              Text(_placeTitle(p), style: displayHeading),
              const SizedBox(height: 8),
              Text(
                distance == null
                    ? 'Map pin unavailable'
                    : '$distance from $origin · straight line',
              ),
              const SizedBox(height: 16),
              Text(
                p.note.isNotEmpty ? p.note : 'Check local signs for entrances, floors and current access.',
                style: const TextStyle(fontSize: 16, height: 1.5),
              ),
              const SizedBox(height: 18),
              if (p.point != null)
                FilledButton.icon(
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('View map'),
                  onPressed: () => showMap(all, p),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.playlist_add),
                label: const Text('Add to trip'),
                onPressed: () => Navigator.pop(c, 'trip'),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => openGuideLink(
                    c,
                    Uri.parse(
                      p.osm == null
                          ? p.source
                          : 'https://www.openstreetmap.org/${p.osm}',
                    ),
                  ),
                  child: Text(
                    p.osm == null ? 'Visitor source' : 'OpenStreetMap source',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'trip') await addToTrip(p);
  }

  Future<void> addToTrip(CityPlace p) async {
    const channel = MethodChannel('umrah/journey');
    void message(String s) =>
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    try {
      final raw = await channel.invokeMethod<String>('tripPlan');
      if (!mounted) return;
      final trip = raw != null
          ? TripPlan.decode(raw)
          : await Navigator.push<TripPlan>(
              context,
              MaterialPageRoute(builder: (_) => const TripSetup()),
            );
      if (trip == null || !mounted) return;
      final days = [
        for (int i = 1; i < trip.days.length; i++)
          if (trip.days[i].city == p.city) i,
      ];
      if (days.isEmpty) {
        message('Your itinerary has no days in ${p.city}.');
        return;
      }
      final chosen = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  'Choose a day in ${p.city}',
                  style: Theme.of(c).textTheme.titleLarge,
                ),
              ),
              for (final i in days)
                ListTile(
                  title: Text('Day $i'),
                  subtitle: Text(
                    MaterialLocalizations.of(c)
                        .formatMediumDate(trip.dateFor(i)),
                  ),
                  onTap: () => Navigator.pop(c, i),
                ),
            ],
          ),
        ),
      );
      if (chosen == null || !mounted) return;
      final original = trip.days[chosen];
      final updated = [...trip.days];
      updated[chosen] = TripDay(original.city, [
        ...original.items,
        TripItem(
          _placeTitle(p),
          p.note,
          'Any time',
          stop: p.point == null ? null : p,
        ),
      ]);
      await channel.invokeMethod<void>(
        'saveTripPlan',
        TripPlan(trip.start, updated).encode(),
      );
      if (!mounted) return;
      widget.onTripSaved?.call();
      HapticFeedback.lightImpact();
      message('Added ${p.name} to Day $chosen.');
    } catch (_) {
      if (mounted) message('Could not save this stop. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('City guide'),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Switch city',
          enabled: !locating,
          onSelected: changeCity,
          itemBuilder: (_) => [
            for (final v in mosqueCentres.keys)
              CheckedPopupMenuItem(
                value: v,
                checked: v == city,
                child: Text(v),
              ),
          ],
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text('Switch city'),
                Icon(Icons.expand_more, size: 18),
              ],
            ),
          ),
        ),
      ],
    ),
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
          final all = snapshot.requireData;
          final pool = all.where((p) => p.city == city && section.includes(p));
          final categories =
              pool
                  .map((p) => p.category)
                  .where((v) => v.isNotEmpty)
                  .toSet()
                  .toList()
                ..sort();
          final hotel = city == widget.initialCity ? widget.hotelOrigin : null;
          final anchor = fix != null
              ? 'your location'
              : hotel != null
              ? 'your hotel entrance'
              : city == 'Makkah'
              ? 'Masjid al-Haram'
              : 'the Prophet’s Mosque';
          final origin = fix ?? hotel ?? mosqueCentres[city]!;
          final q = search.text.toLowerCase().trim();
          final entries = [
            for (final p in pool)
              if ((category == null || category == p.category) &&
                  ('${p.name} ${_placeType(p)}'.toLowerCase().contains(q)))
                (
                  p: p,
                  m: p.point == null
                      ? double.infinity
                      : distanceMetres(origin, p.point!),
                ),
          ]..removeWhere((row) => radius != null && row.m > radius!);
          entries.sort((a, b) {
            final d = a.m.compareTo(b.m);
            return d != 0 ? d : a.p.name.compareTo(b.p.name);
          });
          final active = radius != null || category != null;
          void reset() => setState(() {
            section = _Section.all;
            category = null;
            radius = null;
            search.clear();
            limit = 15;
          });
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
            children: [
              _CityCover(city: city, onTap: () => showMap(all)),
              if (city == 'Madinah')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.mosque_outlined),
                  title: const Text('Riyaz ul Jannah'),
                  subtitle: const Text('Rawdah permits and visit checklist'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const RawdahGuide(),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: search,
                      onChanged: (_) => setState(() => limit = 15),
                      decoration: InputDecoration(
                        hintText: 'Search places',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () => setState(() {
                                  search.clear();
                                  limit = 15;
                                }),
                                icon: const Icon(Icons.close),
                              ),
                        filled: true,
                        fillColor: const Color(0xfff4f4f4),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    isSelected: active,
                    tooltip: 'Filter places',
                    onPressed: () => filters(categories),
                    icon: Icon(active ? Icons.filter_alt : Icons.tune),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                children: [
                  for (final s in _Section.values)
                    ChoiceChip(
                      label: Text(s.label),
                      showCheckmark: false,
                      selected: section == s,
                      selectedColor: _ink,
                      labelStyle: TextStyle(
                        color: section == s ? Colors.white : _ink,
                      ),
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          section = s;
                          category = null;
                          limit = 15;
                        });
                      },
                    ),
                ],
              ),
              if (active)
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    label: Text(
                      [
                        ?category,
                        if (radius != null) _walkDistance(radius!.toDouble()),
                        'Clear',
                      ].join(' · '),
                    ),
                    onPressed: () => setState(() {
                      category = null;
                      radius = null;
                      limit = 15;
                    }),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${entries.length} ${entries.length == 1 ? 'place' : 'places'}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: locating ? null : locate,
                    icon: Icon(
                      fix != null
                          ? Icons.my_location
                          : Icons.location_searching,
                      size: 18,
                    ),
                    label: Text(locating ? 'Locating…' : 'Near me'),
                  ),
                ],
              ),
              Text(
                'Straight-line distances from $anchor.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (locationMessage != null) Text(locationMessage!),
              if (section == _Section.visits)
                const Padding(
                  padding: EdgeInsets.only(top: 5),
                  child: Text(
                    'Visits are optional. Check access before travelling.',
                  ),
                ),
              const SizedBox(height: 8),
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      const Icon(Icons.search_off_outlined),
                      const SizedBox(height: 8),
                      const Text('No places match your search or filters.'),
                      TextButton(
                        onPressed: reset,
                        child: const Text('Show all places'),
                      ),
                    ],
                  ),
                ),
              for (final row in entries.take(limit)) ...[
                const Divider(height: 1),
                _PlaceRow(
                  place: row.p,
                  distance: row.m.isFinite ? _walkDistance(row.m) : null,
                  onTap: () => detail(
                    row.p,
                    all,
                    row.m.isFinite ? _walkDistance(row.m) : null,
                    anchor,
                  ),
                ),
              ],
              if (entries.length > limit)
                OutlinedButton(
                  onPressed: () => setState(() => limit += 15),
                  child: Text('Show more (${entries.length - limit})'),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => openGuideLink(context, Uri.parse(_osm)),
                  child: const Text('© OpenStreetMap contributors · ODbL'),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _PlaceRow extends StatelessWidget {
  final CityPlace place;
  final String? distance;
  final VoidCallback onTap;
  const _PlaceRow({
    required this.place,
    required this.distance,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
    leading: Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xfff3f3f3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(_placeIcon(place), size: 21),
    ),
    title: Text(_placeTitle(place)),
    subtitle: Text([_placeType(place), distance ?? 'No map pin'].join(' · ')),
    trailing: const Icon(Icons.chevron_right, size: 18, color: Colors.black54),
    onTap: onTap,
  );
}

class _CityCover extends StatelessWidget {
  final String city;
  final VoidCallback onTap;
  const _CityCover({required this.city, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Open $city map',
    excludeSemantics: true,
    child: Material(
      color: _ink,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColorFiltered(
                colorFilter: const ColorFilter.matrix([
                  -1,
                  -2,
                  -1,
                  0,
                  1006,
                  -1,
                  -2,
                  -1,
                  0,
                  1006,
                  -1,
                  -2,
                  -1,
                  0,
                  1006,
                  0,
                  0,
                  0,
                  1,
                  0,
                ]),
                child: Image.asset(
                  'assets/cities/${city.toLowerCase()}-streets.png',
                  fit: BoxFit.cover,
                  cacheWidth: 900,
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xff191919),
                      Color(0xd4191919),
                      Color(0x30191919),
                    ],
                    stops: [0, .42, 1],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CITY MAP',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    city,
                    style: displayHeading.copyWith(
                      color: Colors.white,
                      fontSize: 39,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Explore the map',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.north_east,
                          size: 18,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
