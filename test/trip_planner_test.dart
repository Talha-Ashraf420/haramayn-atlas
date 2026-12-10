import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/main.dart';
import 'package:umrah_companion/trip_plan.dart';

void main() {
  test('Madinah first schedules ihram on transfer day and carries dates across years', () {
    final trip = TripPlan.build(
      DateTime(2026, 12, 31),
      2,
      2,
      madinahFirst: true,
    );
    expect(trip.days.map((d) => d.city), [
      'Before travel',
      'Madinah',
      'Madinah',
      'Makkah',
      'Makkah',
    ]);
    expect(trip.days[2].items.first.practice, 'quba');
    expect(trip.days[3].items.any((i) => i.guide == 'rites'), isTrue);
    expect(trip.days[4].items.first.practice, 'tawaf');
    expect(trip.dateFor(3), DateTime.utc(2027, 1, 2));
    expect(trip.initialDay(DateTime.utc(2026, 12, 30, 20, 59)), 0);
    expect(trip.initialDay(DateTime.utc(2026, 12, 30, 21)), 1);
    expect(TripPlan.decode(trip.encode()).encode(), trip.encode());
  });
  test(
    'One day and Makkah-first itineraries have one rites day and one departure',
    () {
      for (final d in [0, 2]) {
        final trip = TripPlan.build(
          DateTime(2026, 12, 11),
          1,
          d,
          madinahFirst: false,
        );
        expect(trip.days.length, 2 + d);
        expect(
          trip.days[1].items.where((i) => i.guide == 'rites'),
          hasLength(1),
        );
        expect(trip.days.last.items.last.title, 'Prepare for departure');
        expect(
          trip.days
              .skip(2)
              .expand((d) => d.items)
              .where((i) => i.guide == 'rites'),
          isEmpty,
        );
      }
    },
  );
  testWidgets('Create from Guide, customize a day and reopen the saved plan', (
    t,
  ) async {
    String? stored;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(bridge, (c) async {
      switch (c.method) {
        case 'state':
          return {'stage': 0, 'laps': 0};
        case 'tripPlan':
          return stored;
        case 'saveTripPlan':
          stored = c.arguments as String;
          return null;
        default:
          return null;
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
    Future<void> tap(String label) async {
      final match = find.text(label);
      if (match.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          match,
          280,
          scrollable: find.byType(Scrollable).first,
        );
      }
      final target = match.last;
      await Scrollable.ensureVisible(t.element(target), alignment: 0.5);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await t.pumpWidget(const Companion());
    await t.pumpAndSettle();
    await tap('Trip planner');
    await tap('Create my trip');
    await tap('Madinah');
    await tap('Build itinerary');
    expect(TripPlan.decode(stored!).days[1].city, 'Madinah');
    await tap('Add activity');
    await t.enterText(
      find.widgetWithText(TextField, 'Activity'),
      'Meet family',
    );
    await t.enterText(find.widgetWithText(TextField, 'When'), '16:30');
    await tap('Save activity');
    final before = TripPlan.decode(stored!);
    final index = before.days.indexWhere(
      (d) => d.items.any((i) => i.title == 'Meet family'),
    );
    expect(before.days[index].items.last.slot, '16:30');
    final checkbox = find.byWidgetPredicate(
      (w) => w is Checkbox && w.semanticLabel == 'Meet family',
    );
    if (checkbox.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        checkbox,
        240,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(checkbox);
    await t.tap(checkbox);
    await t.pumpAndSettle();
    expect(TripPlan.decode(stored!).days[index].items.last.done, isTrue);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Trip planner');
    await tap('Choose amaal');
    await tap('Make personal dua');
    await tap('Add to this day');
    await tap('Save activity');
    expect(TripPlan.decode(stored!).days[index].items.last.practice, 'dua');
  });
}
