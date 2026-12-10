import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/city_guide.dart';

void main() {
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
    await tester.tap(find.text('Madinah'));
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
    await tester.drag(find.byType(ListView).first, const Offset(0, -350));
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
