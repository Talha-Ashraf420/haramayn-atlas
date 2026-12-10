import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/city_guide.dart';

import 'package:umrah_companion/trip_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    for (final name in ['amenities', 'shops', 'ziyarah']) {
      rootBundle.evict('assets/cities/$name.json');
    }
  });
  test('Location sorting is local to the two supported cities', () {
    expect(nearbyCity(mosqueCentres['Makkah']!), 'Makkah');
    expect(nearbyCity(mosqueCentres['Madinah']!), 'Madinah');
    expect(nearbyCity((lat: 24.86, lon: 67.01)), isNull);
    expect(
      distanceMetres(mosqueCentres['Makkah']!, mosqueCentres['Makkah']!),
      0,
    );
  });

  testWidgets('Browse offline in either city and find Rawdah and Quba', (
    tester,
  ) async {
    const channel = MethodChannel('umrah/journey');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: CityGuide()));
    await tester.pumpAndSettle();
    expect(
      find.text('Straight-line distances from Masjid al-Haram.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Switch city'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, 'Madinah'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Straight-line distances from the Prophet’s Mosque.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Riyaz ul Jannah'));
    await tester.pumpAndSettle();
    expect(find.text('Book your visit'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ziyarah'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'quba');
    await tester.pumpAndSettle();
    expect(find.text('Quba Mosque'), findsOneWidget);
    await Scrollable.ensureVisible(
      tester.element(find.text('Quba Mosque')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quba Mosque'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View map'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View map'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Madinah map'), findsOneWidget);
    expect(find.text('Quba Mosque').last, findsOneWidget);
    expect(find.byTooltip('Close details'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('View map'), findsOneWidget);
  });
  testWidgets(
    'Narrow phone filters shops, clears empty results and saves a stop for the right day',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 720);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      var trip = TripPlan(DateTime.utc(2026, 1, 1), [
        TripDay('Before travel', []),
        TripDay('Makkah', []),
        TripDay('Madinah', []),
      ]);
      const bridge = MethodChannel('umrah/journey');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        if (call.method == 'tripPlan') return trip.encode();
        if (call.method == 'saveTripPlan') {
          trip = TripPlan.decode(call.arguments);
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
      Future<void> tap(String text) async {
        final f = find.text(text).first;
        if (f.hitTestable().evaluate().isEmpty) {
          await Scrollable.ensureVisible(t.element(f), alignment: 0.5);
        }
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.pumpWidget(const MaterialApp(home: CityGuide()));
      await t.pumpAndSettle();
      await tap('Shops');
      await t.tap(find.byTooltip('Filter places'));
      await t.pumpAndSettle();
      await tap('500 m');
      await tap('Show places');
      expect(find.textContaining('Clear').first, findsOneWidget);
      await t.enterText(find.byType(TextFormField), 'nonexistent');
      await t.pumpAndSettle();
      await tap('Show all places');
      await t.enterText(find.byType(TextFormField), 'Abraj Hypermarket');
      await t.pumpAndSettle();
      final shop = find.widgetWithText(ListTile, 'Abraj Hypermarket');
      await t.ensureVisible(shop);
      await t.tap(shop);
      await t.pumpAndSettle();
      await tap('Add to trip');
      expect(find.text('Day 2'), findsNothing);
      await tap('Day 1');
      expect(trip.days[1].items.single.stop?.shopping, true);
      expect(trip.days[1].items.single.title, 'Abraj Hypermarket');
      expect(trip.days[2].items, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Unmapped ziyarat retain visitor notes without offering directions',
    (t) async {
      await t.pumpWidget(const MaterialApp(home: CityGuide(showZiyarah: true)));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), 'Tuwa Well');
      await t.pumpAndSettle();
      final row = find.widgetWithText(ListTile, 'Tuwa Well');
      await t.ensureVisible(row);
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.text('Map pin unavailable'), findsOneWidget);
      expect(find.text('View map'), findsNothing);
      expect(find.text('Visitor source'), findsOneWidget);
    },
  );
  testWidgets(
    'Map shows clustered pins, changes city and opens marker details',
    (tester) async {
      final places = [
        for (final name in ['Public toilets', 'Pharmacy'])
          CityPlace({
            'name': name,
            'city': 'Makkah',
            'category': 'Amenities',
            'lat': 21.42249,
            'lon': 39.82621,
          }),
        CityPlace({
          'name': 'The Prophet’s Mosque',
          'city': 'Madinah',
          'lat': 24.4672,
          'lon': 39.6112,
        }),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: CityMap(city: 'Makkah', filter: 'All places', places: places),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Makkah map'), findsOneWidget);
      await tester.tap(find.text('2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pharmacy'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close details'), findsOneWidget);
      await tester.tap(find.text('Makkah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Madinah').last);
      await tester.pumpAndSettle();
      expect(find.text('Madinah map'), findsOneWidget);
      await tester.tap(find.text('All places'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ziyarah').last);
      await tester.pumpAndSettle();
      final mosque = find.bySemanticsLabel('The Prophet’s Mosque');
      expect(mosque, findsOneWidget);
      await tester.tap(mosque);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close details'), findsOneWidget);
      await tester.tap(find.byTooltip('Close details'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close details'), findsNothing);
    },
  );
}
