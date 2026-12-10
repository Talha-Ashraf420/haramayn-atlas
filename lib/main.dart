import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show mapEquals;

import 'typography.dart';

import 'package:flutter/services.dart';

import 'guide.dart';
import 'airport_journey.dart';
import 'pilgrim_tools.dart';
import 'trip_planner.dart';
import 'guide_cover.dart';
import 'city_guide.dart';
import 'prayers.dart';
import 'duas.dart';
import 'quran.dart';
import 'tawaf_ring.dart';
import 'guided_tawaf.dart';

const bridge = MethodChannel('umrah/journey');
const ink = Color(0xff171717);
const paper = Color(0xffffffff);
void main() => runApp(const Companion());

class Companion extends StatelessWidget {
  const Companion({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Haramayn Atlas',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: ink,
        dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
        error: Colors.black,
        errorContainer: const Color(0xffededed),
        onErrorContainer: Colors.black,
        primary: ink,
        surface: paper,
      ),
      scaffoldBackgroundColor: paper,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 4,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 22,
          fontWeight: FontWeight.w600,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: ink,
        titleTextStyle: TextStyle(
          fontSize: 16,
          height: 1.25,
          fontWeight: FontWeight.w500,
          color: ink,
        ),
        subtitleTextStyle: TextStyle(
          fontSize: 13,
          height: 1.45,
          color: Color(0xff626262),
        ),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        iconColor: ink,
        collapsedIconColor: Color(0xff646464),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: Color(0xffdddddd)),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? Colors.white : ink,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? ink : paper,
          ),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: Color(0xffdedede),
        thickness: 1,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
        indicatorColor: Color(0xffe7e7e7),
      ),
    ),
    home: const Home(),
  );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int tab = 0;
  Map<Object?, Object?> state = {};
  Timer? poll;
  bool busy = false;
  bool focusCount = false;
  int get laps => state['laps'] as int? ?? 0;
  String get mode => state['mode'] as String? ?? '';
  String get status => state['status'] as String? ?? '';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    startPolling();
  }

  void startPolling() {
    poll?.cancel();
    refresh();
    poll = Timer.periodic(const Duration(seconds: 2), (_) => refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      startPolling();
    } else {
      poll?.cancel();
    }
  }

  @override
  void dispose() {
    poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> refresh() async {
    final next = await bridge.invokeMapMethod<Object?, Object?>('state');
    if (mounted && next != null && !mapEquals(state, next)) {
      setState(() => state = next);
    }
  }

  Future<void> act(String method, [Object? arg]) async {
    if (busy) return;
    final previousLaps = laps;
    setState(() => busy = true);
    try {
      await bridge.invokeMethod<void>(method, arg);
      await Future<void>.delayed(const Duration(milliseconds: 180));
      await refresh();
      if (!mounted) return;
      if (method == 'adjust' && previousLaps != laps) {
        if (laps == 7) {
          HapticFeedback.mediumImpact();
        } else {
          HapticFeedback.lightImpact();
        }
      } else if (method == 'start' || method == 'stop' || method == 'reset') {
        HapticFeedback.lightImpact();
      }
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Could not start.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> start(String kind) async {
    if (kind != 'road' &&
        ((state['log'] as String? ?? '').isNotEmpty || laps > 0)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Start a new count?'),
          content: const Text(
            'This replaces your saved count and test log. Copy the log first if you need it.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep count'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Start new'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await act('start', kind);
  }

  Future<void> openStage(int i) async {
    HapticFeedback.selectionClick();
    await act('stage', i);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => GuideDetail(i)),
    );
    await refresh();
  }

  Widget action(String label, IconData icon, VoidCallback? fn) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
      onPressed: busy ? null : fn,
      icon: Icon(icon, size: 18),
      label: Text(label),
    ),
  );
  Widget quiet(String label, VoidCallback? fn) =>
      TextButton(onPressed: busy ? null : fn, child: Text(label));
  Widget bodyText(String text) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 6),
    child: Text(text, style: const TextStyle(height: 1.5, fontSize: 16)),
  );
  Widget title(String t) => Text(t, style: displayHeading);
  Widget label(String t) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 5),
    child: Text(
      t,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
    ),
  );
  List<Widget> guide() {
    final idx = state['stage'] as int? ?? 0;
    return [
      title('Umrah guide'),
      const SizedBox(height: 18),
      GuideCover(index: idx, onOpen: () => openStage(idx)),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: GuideShortcut(
              name: 'Duas & adhkar',
              icon: Icons.menu_book_outlined,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const DuaLibrary()),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GuideShortcut(
              name: 'City guide',
              icon: Icons.map_outlined,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const CityGuide()),
              ),
            ),
          ),
        ],
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.auto_stories_outlined),
        title: const Text('Quran'),
        subtitle: const Text('Read offline and mark your place in each paraah'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const QuranLibrary()),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.flight_takeoff_outlined),
        title: const Text('Airport to airport'),
        subtitle: const Text('Flights, hotels, transfers and worship'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => AirportJourney(rites: (_) => const GuideDetail(0)),
          ),
        ),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_note_outlined),
        title: const Text('Trip planner'),
        subtitle: const Text('Your itinerary, preparation and daily amaal'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  TripPlanner(umrahGuide: (_) => const GuideDetail(0)),
            ),
          );
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.groups_outlined),
        title: const Text('Meet-up card'),
        subtitle: const Text('A landmark and time for your group'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const MeetingCard()),
        ),
      ),
      const SizedBox(height: 27),
      const Text(
        'The seven steps',
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 23,
          height: 1.2,
        ),
      ),
      const SizedBox(height: 10),
      for (var i = 0; i < stages.length; i++) ...[
        ListTile(
          contentPadding: EdgeInsets.zero,
          minVerticalPadding: 8,
          leading: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == idx ? ink : paper,
              border: Border.all(
                color: i == idx ? ink : const Color(0xffdadada),
              ),
            ),
            child: Text(
              '${i + 1}',
              style: TextStyle(
                color: i == idx ? paper : ink,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          title: Text(stages[i].name),
          subtitle: Text(stages[i].summary),
          trailing: const Icon(Icons.chevron_right, size: 18),
          onTap: () => openStage(i),
        ),
        const Divider(height: 1),
      ],
    ];
  }

  List<Widget> meeqat() => [
    title('Meeqat reminders'),
    const SizedBox(height: 20),
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xfff4f4f4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.route_outlined),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'Madinah → Dhul Hulayfah',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
            ),
          ),
        ],
      ),
    ),
    bodyText(
      'For a road journey stopping at the Dhul Hulayfah mosque. Get preparation reminders when your phone locates you within 12 km and 3 km of the mosque. These distances do not identify the religious boundary.',
    ),
    if (mode == 'road') ...[
      bodyText(status),
      action('End journey', Icons.stop_circle_outlined, () => act('stop')),
    ] else ...[
      action(
        'Start road reminders',
        Icons.near_me_outlined,
        mode.isEmpty ? () => start('road') : null,
      ),
      if (mode.isNotEmpty)
        bodyText('End the Tawaf session before starting road reminders.'),
    ],
    label('Travelling by air?'),
    bodyText(
      'Prepare before boarding and follow the crew’s Meeqat announcement. The road reminders only cover the Dhul Hulayfah stop.',
    ),
    quiet('Read the ihram guide', () => openStage(1)),
    const PreparationList(
      storageKey: 'meeqatPrep',
      title: 'Before the Meeqat',
      tasks: [
        'Confirm the route with my group',
        'Keep my ihram clothing ready',
        'Review the intention and Talbiyah',
      ],
    ),
  ];
  List<Widget> guidedControls() {
    final started = state['guidedStarted'] == true;
    final showingDua = state['duaShown'] == true;
    final paused = state['cuePaused'] == true;
    final angle = state['estimatedAngle'] as num?;
    return [
      label('Guided Tawaf'),
      Semantics(liveRegion: true, child: bodyText(status)),
      if (showingDua || !started || status.startsWith('Lap '))
        TawafDua(atBlackStone: !showingDua),
      if (started && !paused && angle != null)
        EstimatedTawafPosition(angle.toDouble()),
      if (!started || showingDua || paused)
        action(
          !started
              ? 'Confirm Black Stone to start'
              : showingDua
              ? 'Confirm lap at the Black Stone'
              : 'Reconfirm Black Stone',
          Icons.place_outlined,
          () => act('confirmBlackStone'),
        ),
      if (started && !showingDua)
        action(
          'Confirm Rukn al-Yamani',
          Icons.place_outlined,
          () => act('confirmYamani'),
        ),
      if (started && !showingDua && state['yamaniCalibrated'] == true)
        bodyText(
          'A short vibration cues the dua stretch. Two vibrations mark a lap.',
        ),
      quiet('End Guided Tawaf', () => act('stop')),
    ];
  }

  List<Widget> tawaf() {
    final guided = mode == 'guided';
    final tracking = guided || mode == 'tawaf' || mode == 'practice';
    final log = state['log'] as String? ?? '';
    if (focusCount) {
      return [
        title('Tawaf counter'),
        const SizedBox(height: 18),
        TawafRing(laps),
        const SizedBox(height: 16),
        action('Add lap', Icons.add, laps < 7 ? () => act('adjust', 1) : null),
        quiet('Undo lap', laps > 0 ? () => act('adjust', -1) : null),
        if (guided) ...guidedControls() else if (tracking) bodyText(status),
        OutlinedButton.icon(
          onPressed: () => setState(() => focusCount = false),
          icon: const Icon(Icons.close_fullscreen),
          label: const Text('Exit focus mode'),
        ),
      ];
    }
    return [
      title('Tawaf counter'),
      const SizedBox(height: 22),
      TawafRing(laps),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () => setState(() => focusCount = true),
          icon: const Icon(Icons.open_in_full, size: 16),
          label: const Text('Focus mode'),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          quiet('Undo lap', laps > 0 ? () => act('adjust', -1) : null),
          quiet('Add lap', laps < 7 ? () => act('adjust', 1) : null),
        ],
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.swap_horiz),
        title: const Text('Sa‘i counter'),
        subtitle: const Text('Track the seven walks between Safa and Marwah'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const SaiCounter()),
        ),
      ),
      if (guided)
        ...guidedControls()
      else if (tracking) ...[
        label(
          mode == 'practice' ? 'Outdoor practice' : 'Pocket test at the Kaaba',
        ),
        bodyText(status),
        action(
          mode == 'practice' && state['center'] != true
              ? 'Mark loop center'
              : 'Mark start line',
          Icons.my_location,
          state['anchored'] == true ? null : () => act('anchor'),
        ),
        quiet('End pocket test', () => act('stop')),
      ] else ...[
        label('Guided Tawaf'),
        bodyText(
          'Confirm the Black Stone and Rukn al-Yamani on your first lap to calibrate the cues. Use one level throughout the test. Keep an independent count and confirm corners manually if GPS is weak.',
        ),
        action(
          'Start Guided Tawaf at the Kaaba',
          Icons.radar,
          mode.isEmpty ? () => start('guided') : null,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.explore_outlined),
          title: const Text('Kaaba practice'),
          subtitle: const Text(
            'Rehearse the route and feel both vibration cues',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  TawafPractice(play: (cue) => act('playTawafCue', cue)),
            ),
          ),
        ),
        ExpansionTile(
          key: const PageStorageKey('tawafPractice'),
          tilePadding: EdgeInsets.zero,
          title: const Text('Practise near home'),
          leading: const Icon(Icons.directions_walk),
          children: [
            bodyText(
              'Choose an open walking area. Mark a loop center, walk at least 40 m away and mark the start line. Walk counterclockwise around the center with your phone locked. Expect one cue near the last quarter and two vibrations after the start line. This exercise tests the cues without using the Kaaba location.',
            ),
            quiet(
              'Start an outdoor practice',
              mode.isEmpty ? () => start('practice') : null,
            ),
          ],
        ),
        if (mode == 'road')
          bodyText('End road reminders before starting a pocket test.'),
      ],
      if (log.isNotEmpty) ...[
        label('Session log'),
        SelectableText(log, style: const TextStyle(height: 1.5)),
        quiet('Copy test log', () async {
          await Clipboard.setData(ClipboardData(text: log));
        }),
      ],
      if (!tracking && log.isNotEmpty)
        quiet('Reset saved count', () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Clear this count and log?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Clear'),
                ),
              ],
            ),
          );
          if (ok == true) await act('reset');
        }),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        key: PageStorageKey(tab),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          if (tab == 0) ...[
            const Row(
              children: [
                Image(
                  image: AssetImage('assets/brand/atlas-mark.png'),
                  width: 28,
                  height: 28,
                  excludeFromSemantics: true,
                ),
                SizedBox(width: 8),
                Text(
                  'Haramayn Atlas',
                  style: TextStyle(
                    color: Color(0xff595959),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .35,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (tab == 3)
            PrayerJournal(today: calendarDay(DateTime.now()))
          else
            ...[guide, meeqat, tawaf][tab](),
        ],
      ),
    ),
    bottomNavigationBar: NavigationBar(
      height: 68,
      selectedIndex: tab,
      onDestinationSelected: (n) {
        if (tab == n) return;
        HapticFeedback.selectionClick();
        setState(() => tab = n);
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.menu_book_outlined),
          label: 'Guide',
        ),
        NavigationDestination(
          icon: Icon(Icons.explore_outlined),
          label: 'Meeqat',
        ),
        NavigationDestination(
          icon: Icon(Icons.radio_button_unchecked),
          label: 'Tawaf',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          label: 'Namaz',
        ),
      ],
    ),
  );
}

class GuideDetail extends StatelessWidget {
  final int index;
  const GuideDetail(this.index, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = stages[index];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Umrah guide'),
        actions: [
          PopupMenuButton<int>(
            tooltip: 'Jump to step',
            initialValue: index,
            icon: const Icon(Icons.format_list_numbered),
            itemBuilder: (_) => [
              for (final (n, stage) in stages.indexed)
                PopupMenuItem(value: n, child: Text('${n + 1}. ${stage.name}')),
            ],
            onSelected: (n) async {
              if (n == index) return;
              await bridge.invokeMethod('stage', n);
              if (context.mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute<void>(builder: (_) => GuideDetail(n)),
                );
              }
            },
          ),
        ],
      ),
      bottomNavigationBar: index == stages.length - 1
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: FilledButton.icon(
                  onPressed: () async {
                    HapticFeedback.selectionClick();
                    await bridge.invokeMethod('stage', index + 1);
                    if (context.mounted) {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => GuideDetail(index + 1),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.arrow_forward, size: 18),
                  label: const Text('Next step'),
                ),
              ),
            ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 15, 22, 30),
          children: [
            Text(
              'Step ${index + 1} of ${stages.length}',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            Text(
              s.name,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w600,
                height: 1.07,
                color: ink,
              ),
            ),
            const SizedBox(height: 18),
            if (index == 5)
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const SaiCounter()),
                ),
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Open Sa‘i counter'),
              ),
            Text(
              s.instruction,
              style: const TextStyle(fontSize: 17, height: 1.6),
            ),
            const SizedBox(height: 12),
            Text(
              s.urdu,
              textDirection: TextDirection.rtl,
              style: const TextStyle(height: 1.8, fontSize: 18),
            ),
            for (final d in s.prayers) ...[
              const Divider(height: 38),
              Text(
                d.arabic,
                textDirection: TextDirection.rtl,
                style: const TextStyle(fontSize: 28, height: 1.8, color: ink),
              ),
              const SizedBox(height: 12),
              Text(
                d.reading,
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(d.meaning),
              Text(
                d.urdu,
                textDirection: TextDirection.rtl,
                style: const TextStyle(height: 1.8),
              ),
            ],
            const Divider(height: 38),
            Text(s.source, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
