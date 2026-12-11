import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/main.dart';
import 'package:umrah_companion/trip_plan.dart';

void main() {
  testWidgets(
    'An existing trip can save a shop, check purchases and add a nearby amenity',
    (t) async {
      final now = DateTime.now().toUtc().add(const Duration(hours: 3));
      var stored = jsonEncode({
        'version': 1,
        'start': TripPlan.calendarDate(now).toIso8601String(),
        'days': [
          {'city': 'Before travel', 'items': []},
          {
            'city': 'Makkah',
            'items': [
              {
                'title': 'Check in',
                'note': 'Hotel',
                'slot': 'Morning',
                'practice': '',
                'guide': '',
                'done': false,
              },
            ],
          },
        ],
      });
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(bridge, (c) async {
        if (c.method == 'state') return {'stage': 0, 'laps': 0};
        if (c.method == 'tripPlan') return stored;
        if (c.method == 'saveTripPlan') stored = c.arguments as String;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
      Future<void> tap(String name) async {
        final f = find.text(name);
        if (f.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            f,
            230,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await Scrollable.ensureVisible(t.element(f.last), alignment: 0.5);
        await t.pumpAndSettle();
        await t.tap(f.last);
        await t.pumpAndSettle();
      }

      await t.pumpWidget(const Companion());
      await t.pumpAndSettle();
      await tap('Trip planner');
      await tap('Shopping & amenities');
      final shopSearch = find.widgetWithText(TextField, 'Search shops');
      await t.enterText(shopSearch, 'Abraj Hypermarket');
      await t.pumpAndSettle();
      expect(
        find.widgetWithText(ListTile, 'Abraj Hypermarket'),
        findsOneWidget,
      );
      await t.enterText(shopSearch, 'Definitely Not A Real Makkah Shop');
      await t.pumpAndSettle();
      const noMatches = 'No matching places. Try another category or search.';
      expect(find.text(noMatches), findsOneWidget);
      await t.enterText(shopSearch, '');
      await t.pumpAndSettle();
      expect(find.text(noMatches), findsNothing);
      await tap('Abraj Hypermarket');
      final field = find.widgetWithText(TextField, 'Shopping checklist');
      await t.ensureVisible(field);
      await t.enterText(field, 'Dates for Mum\nWater');
      await tap('Save activity');
      await tap('Dates for Mum');
      final trip = TripPlan.decode(stored);
      expect(trip.days[1].items[0].title, 'Check in');
      expect(trip.days[1].items[1].purchases, {
        'Dates for Mum': true,
        'Water': false,
      });
      await tap('Amenities near here');
      expect(find.text('Search amenities'), findsOneWidget);
      expect(find.text('Abraj Hypermarket').hitTestable(), findsOneWidget);
      await t.enterText(
        find.widgetWithText(TextField, 'Search amenities'),
        'Pharmacies',
      );
      await t.pumpAndSettle();
      final pharmacy = find.byType(ListTile).first;
      await t.ensureVisible(pharmacy);
      await t.tap(pharmacy);
      await t.pumpAndSettle();
      await tap('Save activity');
      final visits = TripPlan.decode(stored).days[1].items;
      expect(visits[2].stop?.category, 'Pharmacies');
      expect(visits[2].stop?.city, 'Makkah');
      await tap('Map · Pharmacies');
      expect(find.text('Makkah map'), findsOneWidget);
      expect(find.byTooltip('Close details'), findsOneWidget);
    },
  );
}
