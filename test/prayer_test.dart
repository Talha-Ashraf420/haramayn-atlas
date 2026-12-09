import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/prayers.dart';

void main() {
  test('A partial today preserves yesterday; gaps break the streak across month and year boundaries', () {
    final today = DateTime(2026, 1, 1);
    final days = {
      '2025-12-29': 31,
      '2025-12-30': 31,
      '2025-12-31': 31,
      '2026-01-01': 3,
    };
    expect(prayerStreak(days, today), 3);
    days['2026-01-01'] = 31;
    expect(prayerStreak(days, today), 4);
    days.remove('2025-12-31');
    expect(prayerStreak(days, today), 1);
    expect(prayerStreak(days, DateTime(2026, 1, 3)), 0);
  });
  testWidgets(
    'Daily entries persist across journal openings and can be undone',
    (t) async {
      const channel = MethodChannel('umrah/journey');
      final data = <String, int>{};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'prayerHistory') return Map.of(data);
            final args = call.arguments as Map;
            data[args['date'] as String] = args['mask'] as int;
            return null;
          });
      final date = DateTime.utc(2026, 12, 10);
      final screen = MaterialApp(
        home: Scaffold(
          body: ListView(children: [PrayerJournal(today: date)]),
        ),
      );
      await t.pumpWidget(screen);
      await t.pumpAndSettle();
      await t.tap(find.text('Fajr'));
      await t.pumpAndSettle();
      expect(data['2026-12-10'], 1);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(screen);
      await t.pumpAndSettle();
      expect(find.text('1 of 5 prayers'), findsOneWidget);
      await t.tap(find.text('Fajr'));
      await t.pumpAndSettle();
      expect(data['2026-12-10'], 0);
      await t.ensureVisible(find.byTooltip('Previous month'));
      await t.tap(find.byTooltip('Previous month'));
      await t.pumpAndSettle();
      await t.drag(find.byType(ListView), const Offset(0, 550));
      await t.pumpAndSettle();
      await t.tap(find.text('Asr'));
      await t.pumpAndSettle();
      expect(data['2026-11-01'], 4);
    },
  );
}
