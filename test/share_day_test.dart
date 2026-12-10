import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/trip_plan.dart';
import 'package:umrah_companion/trip_planner.dart';
import 'package:umrah_companion/share_day.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('umrah/journey');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final plan = TripPlan(DateTime.utc(2099, 12, 31), [
    TripDay('Before travel', []),
    TripDay('Makkah', [
      const TripItem('Check in', 'Private booking', 'Evening'),
    ]),
    TripDay('Madinah', [
      const TripItem('Visit Quba', 'Personal note', 'Morning'),
    ]),
  ]);
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });
  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).last;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Share from preparation chooses an actual day and sends only the reviewed text',
    (t) async {
      String? sent;
      messenger.setMockMethodCallHandler(channel, (c) async {
        if (c.method == 'tripPlan') return plan.encode();
        if (c.method == 'readPilgrimTool') {
          return '{"place":"Hotel lobby","when":"After Asr","note":"At reception"}';
        }
        if (c.method == 'shareDayPlan') sent = c.arguments as String;
        return null;
      });
      await t.pumpWidget(
        MaterialApp(home: TripPlanner(umrahGuide: (_) => const SizedBox())),
      );
      await t.pumpAndSettle();
      await tap(t, 'Share day plan');
      await tap(t, 'Day 2 · Madinah');
      String draft() =>
          t.widget<TextField>(find.byType(TextField)).controller!.text;
      expect(draft(), contains('2100'));
      expect(draft(), contains('Morning — Visit Quba'));
      expect(draft(), isNot(contains('Hotel lobby')));
      expect(draft(), isNot(contains('Personal note')));
      expect(draft(), isNot(contains('Check in')));
      await tap(t, 'Add meeting details');
      await tap(t, 'Add meeting details');
      expect('Hotel lobby'.allMatches(draft()), hasLength(1));
      final edited = draft().replaceFirst('After Asr', '4 pm');
      await t.enterText(find.byType(TextField), edited);
      await tap(t, 'Choose sharing app');
      expect(sent, edited);
    },
  );
  testWidgets(
    'When no share app is available the message can be copied unchanged',
    (t) async {
      String? copied;
      messenger.setMockMethodCallHandler(channel, (c) async {
        throw PlatformException(code: 'unavailable');
      });
      messenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') copied = c.arguments['text'];
        return null;
      });
      await t.pumpWidget(MaterialApp(home: ShareDay(trip: plan, day: 1)));
      await t.enterText(find.byType(TextField), 'Meet downstairs at 7');
      await tap(t, 'Choose sharing app');
      expect(find.textContaining('Use Copy message'), findsOneWidget);
      await tap(t, 'Copy message');
      expect(copied, 'Meet downstairs at 7');
      await t.enterText(find.byType(TextField), ' ');
      await t.pump();
      expect(
        t
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Choose sharing app'),
            )
            .onPressed,
        isNull,
      );
    },
  );
}
