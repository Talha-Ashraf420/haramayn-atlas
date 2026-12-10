import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/airport_journey.dart';
import 'package:umrah_companion/city_guide.dart';
import 'package:umrah_companion/city_prayer_times.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Saudi dates roll over at 21 UTC and city times match the Makkah reference',
    () {
      expect(saudiDate(DateTime.utc(2026, 12, 31, 21)), DateTime.utc(2027));
      final day = DateTime.utc(2016, 1, 5);
      final times = cityPrayerTimes('Makkah', day);
      final expected = [
        338,
        746,
        931,
        1072,
        1162,
      ]; // Umm al-Qura, 5 Jan 2016, Saudi local minutes.
      for (final (i, time) in times.values.indexed) {
        final sa = time.toUtc().add(saudiOffset);
        expect(sa.hour * 60 + sa.minute, closeTo(expected[i], 1));
      }
      final ramadan = cityPrayerTimes('Makkah', day, ramadan: true);
      expect(ramadan['Isha']!.difference(times['Isha']!).inMinutes, 30);
      expect(
        cityPrayerTimes(
          'Makkah',
          day,
          hanafi: true,
        )['Asr']!.isAfter(times['Asr']!),
        isTrue,
      );
      expect(
        cityPrayerTimes('Madinah', day)['Fajr'],
        isNot(equals(times['Fajr'])),
      );
    },
  );
  final store = <String, String>{};
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const bridge = MethodChannel('umrah/journey');
  setUp(() {
    store.clear();
    messenger.setMockMethodCallHandler(bridge, (c) async {
      if (c.method == 'readPilgrimTool') return store[c.arguments];
      if (c.method == 'savePilgrimTool') {
        final args = c.arguments as Map;
        store[args['name']] = args['data'];
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(bridge, null));
  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(home: AirportJourney(rites: (_) => const SizedBox())),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).last;
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        f,
        190,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Outbound ticket is saved offline and stays separate from return flight',
    (t) async {
      await pump(t);
      await tap(t, 'Edit outbound flight');
      await t.enterText(
        find.widgetWithText(TextFormField, 'Flight number'),
        'XY123',
      );
      await tap(t, 'Save details');
      expect(find.textContaining('XY123'), findsOneWidget);
      await tap(t, 'Journey route');
      await tap(t, '6. Return flight');
      expect(find.textContaining('XY123'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await pump(t);
      expect(find.text('Stage 6 of 7'), findsOneWidget);
      expect(
        jsonDecode(store['airportJourney']!)['outbound']['Flight number'],
        'XY123',
      );
    },
  );
  testWidgets(
    'Madinah first shows the correct hotel and driver view omits private notes',
    (t) async {
      store['airportJourney'] = jsonEncode({
        'stage': 2,
        'firstCity': 'Madinah',
        'hotel-Madinah': {
          'Hotel name': 'Test Hotel',
          'Arabic name or address': 'فندق',
          'Shuttle or entrance notes': 'Private pickup',
          'lat': 24.468,
          'lon': 39.61,
        },
        'hotel-Makkah': {'Hotel name': 'Other hotel'},
      });
      await pump(t);
      expect(find.text('Madinah hotel'), findsOneWidget);
      await tap(t, 'Show address to driver');
      expect(find.text('فندق'), findsOneWidget);
      expect(find.textContaining('Private pickup'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, 'Amenities around my hotel');
      final guide = t.widget<CityGuide>(find.byType(CityGuide));
      expect(guide.initialCity, 'Madinah');
      expect(guide.hotelOrigin!.lat, 24.468);
      expect(
        find.text('Straight-line distances from your hotel entrance.'),
        findsOneWidget,
      );
      expect(find.text('Near me'), findsOneWidget);
    },
  );
}
