import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:flutter/material.dart';

import 'city_guide.dart';
import 'pilgrim_tools.dart';

const saudiOffset = Duration(hours: 3);
DateTime saudiDate(DateTime instant) {
  final local = instant.toUtc().add(saudiOffset);
  return DateTime.utc(local.year, local.month, local.day);
}

Map<String, DateTime> cityPrayerTimes(
  String city,
  DateTime date, {
  bool hanafi = false,
  bool ramadan = false,
}) {
  final p = mosqueCentres[city]!;
  final params = adhan.CalculationMethodParameters.ummAlQura()
    ..madhab = hanafi ? adhan.Madhab.hanafi : adhan.Madhab.shafi;
  if (ramadan) params.ishaInterval = 120;
  final t = adhan.PrayerTimes(
    coordinates: adhan.Coordinates(p.lat, p.lon),
    date: DateTime.utc(date.year, date.month, date.day),
    calculationParameters: params,
  );
  return {
    'Fajr': t.fajr,
    'Dhuhr': t.dhuhr,
    'Asr': t.asr,
    'Maghrib': t.maghrib,
    'Isha': t.isha,
  };
}

class CityPrayerTimes extends StatefulWidget {
  final String initialCity;
  const CityPrayerTimes({super.key, this.initialCity = 'Makkah'});
  @override
  State<CityPrayerTimes> createState() => _CityPrayerTimesState();
}

class _CityPrayerTimesState extends State<CityPrayerTimes> {
  late String city = widget.initialCity;
  DateTime date = saudiDate(DateTime.now());
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Prayer times')),
    body: SafeArea(
      child: SavedToolPanel('salahSettings', (data, save) {
        final k = 'ramadan-${date.toIso8601String().substring(0, 10)}';
        final hanafi = data['hanafi'] == true, ramadan = data[k] == true;
        final times = cityPrayerTimes(
          city,
          date,
          hanafi: hanafi,
          ramadan: ramadan,
        );
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SegmentedButton<String>(
              segments: [
                for (final c in mosqueCentres.keys)
                  ButtonSegment(value: c, label: Text(c)),
              ],
              selected: {city},
              onSelectionChanged: (v) => setState(() => city = v.first),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous date',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(
                    () => date = date.subtract(const Duration(days: 1)),
                  ),
                ),
                Expanded(
                  child: Text(
                    MaterialLocalizations.of(context).formatFullDate(date),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: 'Next date',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () =>
                      setState(() => date = date.add(const Duration(days: 1))),
                ),
              ],
            ),
            const Text(
              'Calculated prayer start times · Saudi time (UTC+3)',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            for (final e in times.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(e.key),
                trailing: Text(
                  TimeOfDay(
                    hour: e.value.toUtc().add(saudiOffset).hour,
                    minute: e.value.toUtc().add(saudiOffset).minute,
                  ).format(context),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            const Divider(),
            const Text(
              'Umm al-Qura calculation. Check the local mosque for adhan and congregation times.',
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hanafi Asr calculation'),
              value: hanafi,
              onChanged: (v) => save({...data, 'hanafi': v}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ramadan Isha for this date'),
              subtitle: const Text(
                'Use 120 minutes after Maghrib instead of 90.',
              ),
              value: ramadan,
              onChanged: (v) => save({...data, k: v}),
            ),
          ],
        );
      }),
    ),
  );
}
