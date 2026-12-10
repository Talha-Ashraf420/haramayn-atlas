import 'package:flutter/material.dart';

import 'city_guide.dart';
import 'pilgrim_tools.dart';

enum _Origin { mosque, stop, gps }

class NearbyStops extends StatefulWidget {
  final String city;
  final CityPlace? previous;
  final bool showAmenities;
  const NearbyStops({
    super.key,
    required this.city,
    this.previous,
    this.showAmenities = false,
  });
  @override
  State<NearbyStops> createState() => _NearbyStopsState();
}

class _NearbyStopsState extends State<NearbyStops> {
  late Future<List<CityPlace>> places = loadCityPlaces();
  late _Origin origin = widget.previous == null ? _Origin.mosque : _Origin.stop;
  Point? gps;
  int? radius;
  bool locating = false;
  late bool shopping = !widget.showAmenities;
  String category = '', query = '';
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> selectOrigin(_Origin next) async {
    if (next != _Origin.gps || gps != null) {
      setState(() => origin = next);
      return;
    }
    setState(() => locating = true);
    final location = await findCityLocation();
    if (!mounted) return;
    setState(() {
      locating = false;
      if (location.city == widget.city && location.fix != null) {
        gps = location.fix;
        origin = next;
      }
    });
    if (gps == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            location.message ??
                'Your location is outside ${widget.city}. Showing the selected reference point.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mosque = widget.city == 'Makkah'
        ? 'Masjid al-Haram'
        : 'the Prophet’s Mosque';
    final reference = switch (origin) {
      _Origin.mosque => mosqueCentres[widget.city]!,
      _Origin.stop => widget.previous!.point!,
      _Origin.gps => gps!,
    };
    return Scaffold(
      appBar: AppBar(title: Text('Stops in ${widget.city}')),
      body: SafeArea(
        child: FutureBuilder<List<CityPlace>>(
          future: places,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() => places = loadCityPlaces()),
                  child: const Text('Reload places'),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final local = snapshot.requireData.where(
              (p) =>
                  p.city == widget.city &&
                  p.category.isNotEmpty &&
                  p.point != null &&
                  p.shopping == shopping,
            );
            final categories = local.map((p) => p.category).toSet().toList()
              ..sort();
            final term = query.trim().toLowerCase();
            final results = [
              for (final p in local)
                if ((category.isEmpty || p.category == category) &&
                    ('${p.name} ${p.category}').toLowerCase().contains(term))
                  (place: p, metres: distanceMetres(reference, p.point!)),
            ]..sort((a, b) => a.metres.compareTo(b.metres));
            if (radius != null) results.removeWhere((p) => p.metres > radius!);
            return ListView.builder(
              key: PageStorageKey('stops-${widget.city}'),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              itemCount: results.length + 2,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('Shopping')),
                          ButtonSegment(value: false, label: Text('Amenities')),
                        ],
                        selected: {shopping},
                        onSelectionChanged: (v) {
                          search.clear();
                          setState(() {
                            shopping = v.first;
                            category = '';
                            query = '';
                          });
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: search,
                        decoration: InputDecoration(
                          labelText: shopping
                              ? 'Search shops'
                              : 'Search amenities',
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged: (v) => setState(() => query = v),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        key: ValueKey(shopping),
                        initialValue: category,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('All categories'),
                          ),
                          for (final c in categories)
                            DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: (c) => setState(() => category = c ?? ''),
                      ),
                      const SizedBox(height: 8),
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Show nearest to',
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<_Origin>(
                            value: origin,
                            isDense: true,
                            isExpanded: true,
                            items: [
                              DropdownMenuItem(
                                value: _Origin.mosque,
                                child: Text(mosque),
                              ),
                              if (widget.previous != null)
                                DropdownMenuItem(
                                  value: _Origin.stop,
                                  child: Text(
                                    widget.previous!.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              const DropdownMenuItem(
                                value: _Origin.gps,
                                child: Text('My location'),
                              ),
                            ],
                            onChanged: locating
                                ? null
                                : (v) => selectOrigin(v!),
                          ),
                        ),
                      ),
                      if (locating) const LinearProgressIndicator(),
                      NearbyRadius(
                        value: radius,
                        onChanged: (v) => setState(() => radius = v),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Straight-line distances · ${results.length} places',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      if (results.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No matching places. Try another category or search.',
                          ),
                        ),
                    ],
                  );
                }
                if (i == results.length + 1) {
                  return TextButton(
                    onPressed: () => openGuideLink(
                      context,
                      Uri.parse('https://www.openstreetmap.org/copyright'),
                    ),
                    child: const Text('© OpenStreetMap contributors'),
                  );
                }
                final hit = results[i - 1], place = hit.place;
                final distance = hit.metres < 1000
                    ? '${(hit.metres / 10).round() * 10} m'
                    : '${(hit.metres / 1000).toStringAsFixed(1)} km';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(place.name),
                  subtitle: Text('${place.category} · $distance'),
                  trailing: const Icon(Icons.add),
                  onTap: () => Navigator.pop(context, place),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
