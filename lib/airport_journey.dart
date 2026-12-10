import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'city_guide.dart';
import 'city_prayer_times.dart';
import 'duas.dart';
import 'pilgrim_tools.dart';
import 'prayers.dart';
import 'trip_planner.dart';
import 'typography.dart';

const _flightFields = [
  'Flight number',
  'Departure airport and terminal',
  'Departs (date and local time)',
  'Arrival airport and terminal',
  'Arrives (date and local time)',
  'Pickup or transport details',
];
const _hotelFields = [
  'Hotel name',
  'Arabic name or address',
  'Street address',
  'Reception phone',
  'Check-in and checkout',
  'Shuttle or entrance notes',
];
const _transferFields = [
  'Transport or operator',
  'Departure point',
  'Departure date and time',
  'Arrival point',
  'Pickup instructions',
];

class AirportJourney extends StatelessWidget {
  final WidgetBuilder rites;
  const AirportJourney({super.key, required this.rites});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Airport to airport')),
    body: SafeArea(
      child: SavedToolPanel('airportJourney', (data, save) {
        final first = data['firstCity'] == 'Madinah' ? 'Madinah' : 'Makkah';
        final second = first == 'Makkah' ? 'Madinah' : 'Makkah';
        final stages = [
          'Departure airport',
          'Arrival in Saudi Arabia',
          first,
          'City transfer',
          second,
          'Return flight',
          'Arrival home',
        ];
        final n = (data['stage'] as int? ?? 0).clamp(0, stages.length - 1);
        final city = n < 4 ? first : second;
        final hotel = n == 2 || n == 4;
        final id = hotel
            ? 'hotel-$city'
            : n <= 1
            ? 'outbound'
            : n == 3
            ? 'transfer'
            : 'return';
        final title = hotel
            ? '$city hotel'
            : n <= 1
            ? 'Outbound flight'
            : n == 3
            ? 'Intercity transfer'
            : 'Flight home';
        final fields = hotel
            ? _hotelFields
            : n == 3
            ? _transferFields
            : _flightFields;
        final card = Map<String, dynamic>.from(data[id] ?? {});
        final pin = card['lat'] is num && card['lon'] is num
            ? (
                lat: (card['lat'] as num).toDouble(),
                lon: (card['lon'] as num).toDouble(),
              )
            : null;
        void open(Widget page) => Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => page),
        );
        Widget link(String label, IconData icon, VoidCallback action) =>
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon),
              title: Text(label),
              trailing: const Icon(Icons.chevron_right),
              onTap: action,
            );
        final tasks = <List<String>>[
          [
            'Check flight and terminal with the airline',
            'Confirm the Meeqat plan for my route',
            'Save arrival pickup details',
          ],
          [
            'Collect luggage',
            'Find the agreed pickup point',
            'Check the destination with the driver',
          ],
          ['Save the hotel address', 'Agree on a family meeting point'],
          [
            'Confirm the station or pickup point',
            'Check departure time and luggage',
            'Confirm arrival pickup',
          ],
          ['Save the hotel address', 'Agree on a family meeting point'],
          [
            'Confirm the return terminal and check-in time',
            'Check out and collect bags',
            'Confirm the airport transfer',
          ],
          ['Collect bags', 'Confirm the ride home'],
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(
              'Stage ${n + 1} of ${stages.length}',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            Text(stages[n], style: displayHeading),
            Row(
              children: [
                TextButton(
                  onPressed: n > 0
                      ? () => save({...data, 'stage': n - 1})
                      : null,
                  child: const Text('Previous'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: n < 6
                      ? () => save({...data, 'stage': n + 1})
                      : null,
                  child: const Text('Next stage'),
                ),
              ],
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Journey route'),
              subtitle: Text('$first → $second'),
              children: [
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'Makkah', label: Text('Makkah first')),
                    ButtonSegment(
                      value: 'Madinah',
                      label: Text('Madinah first'),
                    ),
                  ],
                  selected: {first},
                  onSelectionChanged: (v) =>
                      save({...data, 'firstCity': v.first}),
                ),
                for (final (i, name) in stages.indexed)
                  ListTile(
                    title: Text('${i + 1}. $name'),
                    selected: n == i,
                    onTap: () => save({...data, 'stage': i}),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    if (fields.every((f) => (card[f] ?? '') == ''))
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text('Save the details here to use offline.'),
                      ),
                    for (final f in fields)
                      if ((card[f] ?? '') != '')
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('$f\n${card[f]}'),
                        ),
                    TextButton.icon(
                      icon: const Icon(Icons.edit_outlined),
                      label: Text('Edit ${title.toLowerCase()}'),
                      onPressed: () async {
                        final result =
                            await Navigator.push<Map<String, dynamic>>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => _DetailsEditor(
                                  title: title,
                                  fields: fields,
                                  initial: card,
                                  city: hotel ? city : null,
                                ),
                              ),
                            );
                        if (result != null && context.mounted) {
                          await save({...data, id: result});
                        }
                      },
                    ),
                    if (hotel &&
                        _hotelFields.take(3).any((f) => (card[f] ?? '') != ''))
                      OutlinedButton(
                        onPressed: () =>
                            open(_HotelAddress(city: city, card: card)),
                        child: const Text('Show address to driver'),
                      ),
                  ],
                ),
              ),
            ),
            PreparationList(
              key: ValueKey('check-$n-$city'),
              storageKey: 'journeyChecklist-$id-$n',
              title: 'Stage checklist',
              tasks: tasks[n],
            ),
            if (n == 0 || n == 1 || n == 5)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Saudi airport facilities'),
                subtitle: const Text('Official passenger guides · online'),
                children: [
                  link(
                    'Jeddah airport services',
                    Icons.flight_outlined,
                    () => openGuideLink(
                      context,
                      Uri.parse('https://www.kaia.sa/en/Airport-Services'),
                    ),
                  ),
                  link(
                    'Madinah airport maps and transport',
                    Icons.directions_bus_outlined,
                    () => openGuideLink(
                      context,
                      Uri.parse(
                        'https://www.madinahairport.com/en-EN/passenger-guide',
                      ),
                    ),
                  ),
                ],
              ),
            if (hotel)
              link(
                pin != null
                    ? 'Amenities around my hotel'
                    : 'Browse $city amenities',
                Icons.place_outlined,
                () => open(
                  CityGuide(
                    initialCity: city,
                    hotelOrigin: pin,
                    showAmenities: true,
                  ),
                ),
              ),
            if (hotel && pin != null)
              link('Map to my hotel entrance', Icons.hotel_outlined, () async {
                try {
                  final places = await loadCityPlaces();
                  if (!context.mounted) return;
                  final hotelPin = CityPlace({
                    'city': city,
                    'name': (card['Hotel name'] as String? ?? '').isEmpty
                        ? 'My hotel'
                        : card['Hotel name'],
                    'category': 'Hotel',
                    'lat': pin.lat,
                    'lon': pin.lon,
                  });
                  open(
                    CityMap(
                      city: city,
                      filter: 'Hotel',
                      places: [...places, hotelPin],
                      selected: hotelPin,
                    ),
                  );
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Could not open the hotel map. Try again.',
                        ),
                      ),
                    );
                  }
                }
              }),
            if (hotel && city == 'Madinah')
              link(
                'Rawdah visit guide',
                Icons.mosque_outlined,
                () => open(const RawdahGuide()),
              ),
            if (n <= 3 || (n == 4 && city == 'Makkah'))
              link(
                'Umrah rites and Meeqat guide',
                Icons.menu_book_outlined,
                () =>
                    Navigator.push(context, MaterialPageRoute(builder: rites)),
              ),
            link(
              'Travel duas and Talbiyah',
              Icons.auto_stories_outlined,
              () => open(const DuaLibrary(initialGroup: 'Travel & Umrah')),
            ),
            const Divider(),
            Text(
              'Worship during the trip',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            link(
              'Makkah and Madinah prayer times',
              Icons.schedule,
              () => open(CityPrayerTimes(initialCity: city)),
            ),
            link(
              'Log the five prayers',
              Icons.calendar_today_outlined,
              () => open(
                Scaffold(
                  appBar: AppBar(title: const Text('Namaz')),
                  body: SafeArea(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        PrayerJournal(
                          today: (n == 0 || n == 6)
                              ? calendarDay(DateTime.now())
                              : saudiDate(DateTime.now()),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            link(
              'All duas and adhkar',
              Icons.bookmarks_outlined,
              () => open(const DuaLibrary()),
            ),
            link(
              'Prayers and good deeds',
              Icons.volunteer_activism_outlined,
              () => open(const AmaalLibrary(canAdd: false)),
            ),
            link(
              'Daily itinerary and family sharing',
              Icons.event_outlined,
              () => open(TripPlanner(umrahGuide: rites)),
            ),
            link(
              'Official Nusuk services (online)',
              Icons.open_in_new,
              () => openGuideLink(context, Uri.parse('https://www.nusuk.sa/')),
            ),
          ],
        );
      }),
    ),
  );
}

class _HotelAddress extends StatelessWidget {
  final String city;
  final Map<String, dynamic> card;
  const _HotelAddress({required this.city, required this.card});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hotel address')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'إلى هذا الفندق من فضلك',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontSize: 30),
          ),
          const SizedBox(height: 20),
          Text(city),
          for (final f in _hotelFields.take(3))
            if ((card[f] ?? '') != '')
              SelectableText(
                card[f],
                style: const TextStyle(fontSize: 28, height: 1.5),
              ),
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: [
                    city,
                    ..._hotelFields
                        .take(3)
                        .map((f) => card[f])
                        .whereType<String>()
                        .where((v) => v.isNotEmpty),
                  ].join('\n'),
                ),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Address copied')));
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy address'),
          ),
        ],
      ),
    ),
  );
}

class _DetailsEditor extends StatefulWidget {
  final String title;
  final List<String> fields;
  final String? city;
  final Map<String, dynamic> initial;
  const _DetailsEditor({
    required this.title,
    required this.fields,
    required this.initial,
    this.city,
  });
  @override
  State<_DetailsEditor> createState() => _DetailsEditorState();
}

class _DetailsEditorState extends State<_DetailsEditor> {
  late final values = Map<String, dynamic>.of(widget.initial);
  bool busy = false;
  String? status;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Stored on this phone. Use the details from your booking.',
          ),
          for (final field in widget.fields)
            TextFormField(
              key: ValueKey(field),
              initialValue: values[field] ?? '',
              decoration: InputDecoration(labelText: field),
              onChanged: (v) => values[field] = v.trim(),
            ),
          if (widget.city != null) ...[
            TextButton.icon(
              icon: const Icon(Icons.my_location),
              label: Text(
                busy
                    ? 'Finding entrance…'
                    : 'Pin my current location as the hotel entrance',
              ),
              onPressed: busy
                  ? null
                  : () async {
                      setState(() => busy = true);
                      final found = await findCityLocation();
                      if (!mounted) return;
                      setState(() {
                        busy = false;
                        if (found.city == widget.city && found.fix != null) {
                          values['lat'] = found.fix!.lat;
                          values['lon'] = found.fix!.lon;
                          status = 'Entrance pinned. Save details to keep it.';
                        } else {
                          status =
                              found.message ??
                              'Pin the entrance when you are in ${widget.city}.';
                        }
                      });
                    },
            ),
            if (values['lat'] != null)
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        values.remove('lat');
                        values.remove('lon');
                        status = null;
                      }),
                child: const Text('Remove entrance pin'),
              ),
            if (status != null) Text(status!),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: busy ? null : () => Navigator.pop(context, values),
            child: const Text('Save details'),
          ),
        ],
      ),
    ),
  );
}
