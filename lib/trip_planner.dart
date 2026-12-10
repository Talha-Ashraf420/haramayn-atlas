import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'city_guide.dart';
import 'trip_plan.dart';
import 'share_day.dart';
import 'pilgrim_tools.dart';
import 'nearby_stops.dart';
import 'typography.dart';

const _store = MethodChannel('umrah/journey');
String _date(BuildContext context, DateTime d) =>
    MaterialLocalizations.of(context).formatMediumDate(d);

class TripPlanner extends StatefulWidget {
  final WidgetBuilder umrahGuide;
  const TripPlanner({super.key, required this.umrahGuide});
  @override
  State<TripPlanner> createState() => _TripPlannerState();
}

class _TripPlannerState extends State<TripPlanner> {
  TripPlan? plan;
  int day = 0;
  bool remainingOnly = false;
  bool loading = true, saving = false, failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool keepDay = false}) async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final raw = await _store.invokeMethod<String>('tripPlan');
      final read = raw == null ? null : TripPlan.decode(raw);
      if (mounted) {
        setState(() {
          plan = read;
          day = keepDay && read != null
              ? day.clamp(0, read.days.length - 1)
              : read?.initialDay(DateTime.now()) ?? 0;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> save(TripPlan next, int index) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await _store.invokeMethod<void>('saveTripPlan', next.encode());
      if (mounted) {
        setState(() {
          plan = next;
          day = index;
        });
        HapticFeedback.lightImpact();
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save your plan. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> changeItems(void Function(List<TripItem>) edit) async {
    final current = plan!;
    final days = [...current.days];
    final items = [...days[day].items];
    edit(items);
    days[day] = TripDay(days[day].city, items);
    await save(TripPlan(current.start, days), day);
  }

  Future<void> setup() async {
    final next = await Navigator.push<TripPlan>(
      context,
      MaterialPageRoute(builder: (_) => const TripSetup()),
    );
    if (next == null || !mounted) return;
    if (plan != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Replace this trip?'),
          content: const Text(
            'Creating this plan will replace the current itinerary, including your activities and checkmarks.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep trip'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Replace trip'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await save(next, next.initialDay(DateTime.now()));
  }

  Future<void> editItem([
    int? index,
    TripItem? proposed,
    int? insertAfter,
  ]) async {
    final existing = index == null ? proposed : plan!.days[day].items[index];
    final result = await Navigator.push<TripItem>(
      context,
      MaterialPageRoute(builder: (_) => ItemEditor(item: existing)),
    );
    if (result == null || !mounted) return;
    await changeItems((items) {
      if (index == null) {
        items.insert(
          insertAfter == null ? items.length : insertAfter + 1,
          result,
        );
      } else {
        items[index] = result;
      }
    });
  }

  Future<void> shareDay(TripPlan trip) async {
    final selected = day == 0 ? await dayPicker(trip, travelOnly: true) : day;
    if (selected == null || !mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ShareDay(trip: trip, day: selected),
      ),
    );
  }

  Future<void> addStop({int? after}) async {
    if (day == 0) {
      final chosen = await dayPicker(plan!, travelOnly: true);
      if (!mounted || chosen == null) return;
      selectDay(chosen);
    }
    final today = plan!.days[day];
    final previous = after != null
        ? today.items[after].stop
        : today.items.map((i) => i.stop).nonNulls.lastOrNull;
    final place = await Navigator.push<CityPlace>(
      context,
      MaterialPageRoute(
        builder: (_) => NearbyStops(
          city: today.city,
          previous: previous,
          showAmenities: after != null,
        ),
      ),
    );
    if (!mounted || place == null) return;
    await editItem(
      null,
      TripItem(place.name, '', 'Any time', stop: place),
      after,
    );
  }

  Future<void> showStop(CityPlace saved) async {
    try {
      final places = await loadCityPlaces();
      if (!mounted) return;
      final current = places
          .where(
            (p) =>
                p.city == saved.city &&
                (saved.osm == null
                    ? p.category == saved.category && p.name == saved.name
                    : p.osm == saved.osm),
          )
          .firstOrNull;
      final pin = current ?? saved;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => CityMap(
            city: pin.city,
            filter: pin.category.isEmpty ? 'Ziyarah' : pin.category,
            places: current == null ? [...places, saved] : places,
            selected: pin,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open this map. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> library() async {
    final choice = await Navigator.push<Practice>(
      context,
      MaterialPageRoute(builder: (_) => AmaalLibrary(canAdd: plan != null)),
    );
    if (choice != null && mounted) {
      await editItem(null, TripItem.amaal(choice, 'Any time'));
    }
  }

  Widget guideLink(String guide, String city) {
    final (String label, WidgetBuilder builder) = switch (guide) {
      'rites' => ('Open Umrah guide', widget.umrahGuide),
      'rawdah' => ('Rawdah visits and permits', (_) => const RawdahGuide()),
      _ => (
        'Open ziyarat guide',
        (_) => CityGuide(
          initialCity: city,
          showZiyarah: true,
          onTripSaved: () => load(keepDay: true),
        ),
      ),
    };
    return TextButton(
      onPressed: () =>
          Navigator.push(context, MaterialPageRoute<void>(builder: builder)),
      child: Text(label),
    );
  }

  void selectDay(int index) {
    HapticFeedback.selectionClick();
    setState(() => day = index);
  }

  String dayName(TripPlan trip, int i) =>
      i == 0 ? 'Before travel' : 'Day $i · ${trip.days[i].city}';
  Future<int?> dayPicker(TripPlan trip, {bool travelOnly = false}) =>
      showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ListView.builder(
            itemCount: trip.days.length - (travelOnly ? 1 : 0),
            itemBuilder: (_, row) {
              final i = row + (travelOnly ? 1 : 0);
              return ListTile(
                title: Text(dayName(trip, i)),
                subtitle: i == 0 ? null : Text(_date(c, trip.dateFor(i))),
                selected: i == day,
                trailing: i == day ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(c, i),
              );
            },
          ),
        ),
      );
  Future<void> chooseDay(TripPlan trip) async {
    final chosen = await dayPicker(trip);
    if (chosen != null && mounted) selectDay(chosen);
  }

  Future<void> itemAction(String action, int index) async {
    if (action == 'Edit') {
      await editItem(index);
      return;
    }
    if (action == 'Remove') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Remove activity?'),
          content: Text(plan!.days[day].items[index].title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (ok == true && mounted) {
        await changeItems((items) => items.removeAt(index));
      }
      return;
    }
    await changeItems((items) {
      final item = items.removeAt(index);
      items.insert(action == 'Move up' ? index - 1 : index + 1, item);
    });
  }

  @override
  Widget build(BuildContext context) {
    final trip = plan;
    final items = trip?.days[day].items ?? [];
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Trip planner'),
          actions: [
            IconButton(
              tooltip: 'Meet-up card',
              icon: const Icon(Icons.groups_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const MeetingCard()),
              ),
            ),
            if (trip != null)
              PopupMenuButton<String>(
                enabled: !saving,
                tooltip: 'Trip options',
                onSelected: (_) => setup(),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'new',
                    child: Text('Create a new trip'),
                  ),
                ],
              ),
          ],
        ),
        body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : failed
              ? Center(
                  child: TextButton(
                    onPressed: load,
                    child: const Text('Could not load your trip. Retry'),
                  ),
                )
              : AbsorbPointer(
                  absorbing: saving,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                    children: [
                      if (trip == null) ...[
                        const Text('Plan your Umrah', style: displayHeading),
                        const SizedBox(height: 12),
                        const Text(
                          'Choose your travel dates and the days you’ll spend in each city. Your itinerary starts with preparation at home.',
                          style: TextStyle(height: 1.5),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: setup,
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: const Text('Create my trip'),
                        ),
                        const SizedBox(height: 12),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.menu_book_outlined),
                          title: const Text('Browse amaal'),
                          subtitle: const Text(
                            'Optional worship for your stay',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: library,
                        ),
                      ] else ...[
                        Text(
                          '${_date(context, trip.start)} – ${_date(context, trip.dateFor(trip.days.length - 1))}',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                dayName(trip, day),
                                style: displayHeading,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Previous day',
                              onPressed: day > 0
                                  ? () => selectDay(day - 1)
                                  : null,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            IconButton(
                              tooltip: 'Next day',
                              onPressed: day < trip.days.length - 1
                                  ? () => selectDay(day + 1)
                                  : null,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => chooseDay(trip),
                            icon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                            ),
                            label: Text(
                              day == 0
                                  ? 'Choose a day'
                                  : '${_date(context, trip.dateFor(day))} · Choose a day',
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.ios_share_outlined),
                            label: const Text('Share day plan'),
                            onPressed: () => shareDay(trip),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          day == 0
                              ? 'Prepare at your own pace before departure.'
                              : 'Fit these suggestions around local prayer times, booked visits and rest. You can change any activity.',
                          style: const TextStyle(height: 1.45),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          '${items.where((i) => i.done).length} of ${items.length} checked',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const Divider(),
                        if (items.isNotEmpty)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FilterChip(
                              label: const Text('Still to do'),
                              selected: remainingOnly,
                              onSelected: (v) =>
                                  setState(() => remainingOnly = v),
                            ),
                          ),
                        if (items.isNotEmpty &&
                            remainingOnly &&
                            items.every((item) => item.done))
                          const Text('Everything on this day is checked.'),
                        for (final (i, item) in items.indexed)
                          if (!remainingOnly || !item.done) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Checkbox(
                                  value: item.done,
                                  semanticLabel: item.title,
                                  onChanged: (v) => changeItems(
                                    (items) => items[i] = item.changed(done: v),
                                  ),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          [
                                            item.slot,
                                            if (item.practice.isNotEmpty)
                                              'Optional amaal',
                                          ].join(' · '),
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          item.title,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                        if (item.note.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              item.note,
                                              style: const TextStyle(
                                                height: 1.4,
                                              ),
                                            ),
                                          ),
                                        if (item.stop case final stop?) ...[
                                          TextButton.icon(
                                            onPressed: () => showStop(stop),
                                            icon: const Icon(
                                              Icons.map_outlined,
                                              size: 18,
                                            ),
                                            label: Text(
                                              'Map · ${stop.category.isEmpty ? 'Ziyarah' : stop.category}',
                                            ),
                                          ),
                                          TextButton.icon(
                                            onPressed: () => addStop(after: i),
                                            icon: const Icon(
                                              Icons.near_me_outlined,
                                              size: 18,
                                            ),
                                            label: const Text(
                                              'Amenities near here',
                                            ),
                                          ),
                                          for (final entry
                                              in item.purchases.entries)
                                            CheckboxListTile(
                                              contentPadding: EdgeInsets.zero,
                                              dense: true,
                                              controlAffinity:
                                                  ListTileControlAffinity
                                                      .leading,
                                              title: Text(entry.key),
                                              value: entry.value,
                                              onChanged: (checked) =>
                                                  changeItems(
                                                    (items) =>
                                                        items[i] = item.changed(
                                                          purchases: {
                                                            ...item.purchases,
                                                            entry.key: checked!,
                                                          },
                                                        ),
                                                  ),
                                            ),
                                        ],
                                        if (item.guide.isNotEmpty)
                                          guideLink(
                                            item.guide,
                                            trip.days[day].city,
                                          ),
                                        if (item.practice.isNotEmpty)
                                          Builder(
                                            builder: (context) {
                                              final p = practices
                                                  .where(
                                                    (p) =>
                                                        p.id == item.practice,
                                                  )
                                                  .firstOrNull;
                                              return p == null
                                                  ? const SizedBox.shrink()
                                                  : TextButton(
                                                      onPressed: () =>
                                                          openGuideLink(
                                                            context,
                                                            Uri.parse(p.url),
                                                          ),
                                                      child: Text(p.source),
                                                    );
                                            },
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Activity options',
                                  onSelected: (v) => itemAction(v, i),
                                  itemBuilder: (_) => [
                                    for (final a in [
                                      'Edit',
                                      if (!remainingOnly && i > 0) 'Move up',
                                      if (!remainingOnly &&
                                          i + 1 < items.length)
                                        'Move down',
                                      'Remove',
                                    ])
                                      PopupMenuItem(value: a, child: Text(a)),
                                  ],
                                ),
                              ],
                            ),
                            const Divider(height: 1),
                          ],
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () => addStop(),
                              icon: const Icon(Icons.add_location_alt_outlined),
                              label: const Text('Shopping & amenities'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: library,
                              icon: const Icon(Icons.menu_book_outlined),
                              label: const Text('Choose amaal'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => editItem(),
                              icon: const Icon(Icons.add),
                              label: const Text('Add activity'),
                            ),
                          ],
                        ),
                      ],
                      if (saving) const LinearProgressIndicator(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class TripSetup extends StatefulWidget {
  const TripSetup({super.key});
  @override
  State<TripSetup> createState() => _TripSetupState();
}

class _TripSetupState extends State<TripSetup> {
  final makkah = TextEditingController(text: '4'),
      madinah = TextEditingController(text: '3');
  DateTime start = TripPlan.calendarDate(DateTime.now());
  bool madinahFirst = false;
  @override
  void dispose() {
    makkah.dispose();
    madinah.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = int.tryParse(makkah.text) ?? -1,
        d = int.tryParse(madinah.text) ?? -1;
    final valid = m > 0 && d >= 0 && m + d <= 366;
    return Scaffold(
      appBar: AppBar(title: const Text('Create a trip')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month_outlined),
              title: const Text('First day of travel'),
              subtitle: Text(_date(context, start)),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: start,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100, 12, 31),
                );
                if (date != null && mounted) {
                  setState(() => start = TripPlan.calendarDate(date));
                }
              },
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 6,
              children: [
                for (final (label, m, d) in [
                  ('Three days', 2, 1),
                  ('One week', 4, 3),
                  ('Two weeks', 8, 6),
                ])
                  ActionChip(
                    label: Text(label),
                    onPressed: () {
                      setState(() {
                        makkah.text = '$m';
                        madinah.text = '$d';
                      });
                      HapticFeedback.selectionClick();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            for (final (label, ctrl) in [
              ('Days in Makkah', makkah),
              ('Days in Madinah', madinah),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextField(
                  controller: ctrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: label,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            if (d > 0) ...[
              const Text('First city'),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Makkah')),
                  ButtonSegment(value: true, label: Text('Madinah')),
                ],
                selected: {madinahFirst},
                onSelectionChanged: (s) =>
                    setState(() => madinahFirst = s.first),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              valid
                  ? '${m + d} days · Ends ${_date(context, start.add(Duration(days: m + d - 1)))}'
                  : 'Include at least one day in Makkah. Set Madinah to 0 for a Makkah-only trip. Choose up to 366 days.',
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: valid
                  ? () => Navigator.pop(
                      context,
                      TripPlan.build(start, m, d, madinahFirst: madinahFirst),
                    )
                  : null,
              child: const Text('Build itinerary'),
            ),
          ],
        ),
      ),
    );
  }
}

class AmaalLibrary extends StatefulWidget {
  final bool canAdd;
  const AmaalLibrary({super.key, required this.canAdd});
  @override
  State<AmaalLibrary> createState() => _AmaalLibraryState();
}

class _AmaalLibraryState extends State<AmaalLibrary> {
  String? group;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Amaal library')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
        children: [
          const Text('Between prayers', style: displayHeading),
          const SizedBox(height: 10),
          const Text(
            'Choose optional acts of worship that suit your time and energy. The suggested time in your plan is flexible.',
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: 'All',
            decoration: const InputDecoration(labelText: 'Type of activity'),
            items: [
              for (final g in ['All', ...practices.map((p) => p.group).toSet()])
                DropdownMenuItem(value: g, child: Text(g)),
            ],
            onChanged: (v) => setState(() => group = v == 'All' ? null : v),
          ),
          for (final p in practices.where(
            (p) => group == null || group == p.group,
          ))
            ExpansionTile(
              key: ValueKey(p.id),
              tilePadding: EdgeInsets.zero,
              title: Text(p.title),
              subtitle: Text(p.group),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.detail, style: const TextStyle(height: 1.5)),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => openGuideLink(context, Uri.parse(p.url)),
                      child: Text(p.source),
                    ),
                    if (widget.canAdd)
                      TextButton.icon(
                        onPressed: () => Navigator.pop(context, p),
                        icon: const Icon(Icons.add),
                        label: const Text('Add to this day'),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class ItemEditor extends StatefulWidget {
  final TripItem? item;
  const ItemEditor({super.key, this.item});
  @override
  State<ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<ItemEditor> {
  late final name = TextEditingController(text: widget.item?.title),
      note = TextEditingController(text: widget.item?.note),
      time = TextEditingController(text: widget.item?.slot ?? 'Any time');
  late final purchases = TextEditingController(
    text: widget.item?.purchases.keys.join('\n') ?? '',
  );
  @override
  void dispose() {
    purchases.dispose();
    name.dispose();
    note.dispose();
    time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Plan an activity')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: name,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Activity',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: time,
            maxLength: 60,
            decoration: InputDecoration(
              suffixIcon: IconButton(
                tooltip: 'Pick a time',
                icon: const Icon(Icons.schedule),
                onPressed: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.now(),
                  );
                  if (t != null && mounted) {
                    time.text =
                        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                  }
                },
              ),
              labelText: 'When',
              hintText: 'After Asr or 16:30',
              border: const OutlineInputBorder(),
            ),
          ),
          TextField(
            controller: note,
            minLines: 2,
            maxLines: 5,
            maxLength: 1500,
            decoration: const InputDecoration(
              labelText: 'Notes',
              border: OutlineInputBorder(),
            ),
          ),
          if (widget.item?.stop != null)
            TextField(
              controller: purchases,
              minLines: 2,
              maxLines: 6,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Shopping checklist',
                hintText: 'One item per line, e.g. dates for Mum',
                border: OutlineInputBorder(),
              ),
            ),
          FilledButton(
            onPressed: name.text.trim().isEmpty
                ? null
                : () {
                    final original = widget.item ?? const TripItem('', '', '');
                    final edited = original.changed(
                      purchases: {
                        for (final item
                            in purchases.text
                                .split('\n')
                                .map((s) => s.trim())
                                .where((s) => s.isNotEmpty))
                          item: original.purchases[item] ?? false,
                      },
                      title: name.text.trim(),
                      note: note.text.trim(),
                      slot: time.text.trim().isEmpty
                          ? 'Any time'
                          : time.text.trim(),
                    );
                    // Keep scripture attribution only when its devotional text is intact.
                    Navigator.pop(
                      context,
                      edited.title == original.title &&
                              edited.note == original.note
                          ? edited
                          : TripItem(
                              edited.title,
                              edited.note,
                              edited.slot,
                              done: edited.done,
                              stop: edited.stop,
                              purchases: edited.purchases,
                            ),
                    );
                  },
            child: const Text('Save activity'),
          ),
        ],
      ),
    ),
  );
}
