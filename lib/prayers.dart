import 'package:flutter/material.dart';

import 'typography.dart';

import 'package:flutter/services.dart';

import 'duas.dart';
import 'city_prayer_times.dart';

const _ink = Color(0xff171717);
const _shades = [
  Color(0xfff1f1f1),
  Color(0xffdedede),
  Color(0xffbebebe),
  Color(0xff999999),
  Color(0xff606060),
  _ink,
];
const prayerNames = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
const _icons = [
  Icons.wb_twilight,
  Icons.wb_sunny_outlined,
  Icons.sunny_snowing,
  Icons.nights_stay_outlined,
  Icons.bedtime_outlined,
];
DateTime calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);
String dateKey(DateTime date) => date.toIso8601String().substring(0, 10);
int prayersLogged(int mask) =>
    prayerNames.asMap().keys.where((i) => mask & (1 << i) != 0).length;

// A day in progress leaves yesterday's completed streak intact until midnight.
int prayerStreak(Map<String, int> days, DateTime now) {
  var day = calendarDay(now);
  if (days[dateKey(day)] != 31) day = day.subtract(const Duration(days: 1));
  var count = 0;
  while (days[dateKey(day)] == 31) {
    count++;
    day = day.subtract(const Duration(days: 1));
  }
  return count;
}

class PrayerJournal extends StatefulWidget {
  final DateTime today;
  const PrayerJournal({super.key, required this.today});
  @override
  State<PrayerJournal> createState() => _PrayerJournalState();
}

class _PrayerJournalState extends State<PrayerJournal> {
  static const channel = MethodChannel('umrah/journey');
  late DateTime selected;
  late DateTime nowDay;
  Map<String, int> days = {};
  bool loading = true, saving = false;
  String? failure;
  @override
  void initState() {
    super.initState();
    nowDay = widget.today;
    selected = nowDay;
    load();
  }

  @override
  void didUpdateWidget(PrayerJournal old) {
    super.didUpdateWidget(old);
    final today = widget.today;
    if (selected == nowDay && nowDay != today) selected = today;
    nowDay = today;
  }

  Future<void> load() async {
    try {
      final history = await channel.invokeMapMethod<String, int>(
        'prayerHistory',
      );
      if (mounted) {
        setState(() {
          days = history ?? {};
          loading = false;
          failure = null;
        });
      }
    } on PlatformException {
      if (mounted) {
        setState(() {
          loading = false;
          failure = 'Could not load your prayer history.';
        });
      }
    }
  }

  Future<void> toggle(int index) async {
    if (saving || loading || failure != null) return;
    final key = dateKey(selected);
    final mask = (days[key] ?? 0) ^ (1 << index);
    setState(() => saving = true);
    try {
      await channel.invokeMethod<void>('savePrayerDay', {
        'date': key,
        'mask': mask,
      });
      if (mounted) {
        setState(() => days = {...days, key: mask});
        HapticFeedback.lightImpact();
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final key = dateKey(selected), mask = days[key] ?? 0;
    final count = prayersLogged(mask), streak = prayerStreak(days, nowDay);
    final month = DateTime.utc(selected.year, selected.month);
    final first = month.weekday - 1;
    final length = DateTime.utc(month.year, month.month + 1, 0).day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Prayer journal', style: displayHeading),
        const SizedBox(height: 16),
        if (failure != null)
          ListTile(
            title: Text(failure!),
            trailing: TextButton(onPressed: load, child: const Text('Retry')),
          ),
        if (loading) const LinearProgressIndicator(),
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xfff3f3f3),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selected == nowDay
                      ? 'Today · ${loc.formatShortDate(selected)}'
                      : loc.formatMediumDate(selected),
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$count of 5 prayers',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: List.generate(
                    5,
                    (i) => Expanded(
                      child: Container(
                        margin: const EdgeInsets.only(right: 4),
                        height: 4,
                        decoration: BoxDecoration(
                          color: mask & (1 << i) != 0
                              ? _ink
                              : const Color(0xffd8d8d8),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < 5; i++)
          CheckboxListTile(
            checkboxShape: const CircleBorder(),
            secondary: Icon(_icons[i], color: _ink, size: 21),
            contentPadding: EdgeInsets.zero,
            title: Text(prayerNames[i]),
            value: mask & (1 << i) != 0,
            onChanged: saving || loading || failure != null
                ? null
                : (_) => toggle(i),
          ),
        if (!loading && failure == null)
          ExpansionTile(
            key: const PageStorageKey('prayerWeek'),
            tilePadding: EdgeInsets.zero,
            leading: const Icon(Icons.view_week_outlined),
            title: const Text('Last seven days'),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (var i = 6; i >= 0; i--)
                    Builder(
                      builder: (_) {
                        final d = nowDay.subtract(Duration(days: i)),
                            total = prayersLogged(days[dateKey(d)] ?? 0);
                        return ChoiceChip(
                          label: Text('${loc.formatShortDate(d)} · $total/5'),
                          selected: selected == d,
                          onSelected: (_) {
                            setState(() => selected = d);
                            HapticFeedback.selectionClick();
                          },
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        const Divider(),
        Row(
          children: [
            const Icon(Icons.calendar_month_outlined, color: _ink),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                loc.formatMonthYear(month),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 17,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => setState(
                () => selected = DateTime.utc(month.year, month.month - 1, 1),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed:
                  month.year == nowDay.year && month.month == nowDay.month
                  ? null
                  : () => setState(
                      () => selected = DateTime.utc(
                        month.year,
                        month.month + 1,
                        1,
                      ),
                    ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final d in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Center(
                  child: Text(d, style: Theme.of(context).textTheme.labelSmall),
                ),
              ),
          ],
        ),
        for (var week = 0; week < (first + length + 6) ~/ 7; week++)
          Row(
            children: [
              for (var weekday = 0; weekday < 7; weekday++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final n = week * 7 + weekday - first + 1;
                      if (n < 1 || n > length) {
                        return const SizedBox(height: 44);
                      }
                      final date = DateTime.utc(month.year, month.month, n),
                          total = prayersLogged(
                            days[dateKey(
                                  DateTime.utc(month.year, month.month, n),
                                )] ??
                                0,
                          );
                      final future = date.isAfter(nowDay);
                      return Semantics(
                        button: true,
                        selected: date == selected,
                        enabled: !future,
                        label:
                            '${loc.formatFullDate(date)}, $total of 5 logged',
                        excludeSemantics: true,
                        child: InkWell(
                          onTap: future
                              ? null
                              : () => setState(() => selected = date),
                          child: Container(
                            height: 38,
                            alignment: Alignment.center,
                            margin: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: future
                                  ? Colors.transparent
                                  : _shades[total],
                              borderRadius: BorderRadius.circular(8),
                              border: date == selected
                                  ? Border.all(
                                      color: total >= 4
                                          ? Colors.white
                                          : Colors.black,
                                      width: 2,
                                    )
                                  : null,
                            ),
                            child: Text(
                              '$n',
                              style: TextStyle(
                                color: future
                                    ? Colors.grey
                                    : total >= 4
                                    ? Colors.white
                                    : Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('0  '),
                for (final color in _shades)
                  Container(
                    width: 11,
                    height: 11,
                    margin: const EdgeInsets.only(right: 2),
                    color: color,
                  ),
                const Text('  5 logged'),
              ],
            ),
            TextButton(
              onPressed: selected == nowDay
                  ? null
                  : () => setState(() => selected = nowDay),
              child: const Text('Today'),
            ),
          ],
        ),
        Text(
          '$streak-day streak',
          style: const TextStyle(fontSize: 20, color: _ink),
        ),
        const Text('Consecutive days with all five prayers logged.'),
        const SizedBox(height: 18),
        const Divider(),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const CityPrayerTimes()),
            ),
            icon: const Icon(Icons.schedule),
            label: const Text('Makkah and Madinah prayer times'),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.auto_stories_outlined, color: _ink),
          title: const Text('Duas & adhkar'),
          subtitle: const Text(
            'Daily remembrance, Qur’anic duas and travel prayers',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const DuaLibrary()),
          ),
        ),
      ],
    );
  }
}
