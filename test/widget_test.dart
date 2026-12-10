import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Guide opens without location; road and pocket tests are opt in',
    (tester) async {
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(bridge, (MethodCall c) async {
            calls.add(c.method);
            return c.method == 'state'
                ? <String, Object>{'stage': 0, 'laps': 0}
                : null;
          });
      await tester.pumpWidget(const Companion());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open guide'));
      await tester.pumpAndSettle();
      expect(find.text('Next step'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Meeqat'));
      await tester.pumpAndSettle();
      expect(find.text('Start road reminders'), findsOneWidget);
      await tester.tap(find.text('Tawaf'));
      await tester.pumpAndSettle();
      expect(find.text('0 / 7'), findsOneWidget);
      expect(calls.contains('start'), isFalse);
    },
  );
  testWidgets(
    'Manual laps pulse once per change, with stronger feedback at seven',
    (tester) async {
      var count = 6;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final pulses = <Object?>[];
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') pulses.add(call.arguments);
        return null;
      });
      messenger.setMockMethodCallHandler(bridge, (call) async {
        if (call.method == 'adjust') count += call.arguments as int;
        if (call.method == 'state') return {'stage': 0, 'laps': count};
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
        messenger.setMockMethodCallHandler(bridge, null);
      });
      await tester.pumpWidget(const Companion());
      await tester.pumpAndSettle();
      expect(pulses, isEmpty);
      await tester.tap(find.text('Tawaf'));
      await tester.pumpAndSettle();
      expect(pulses, ['HapticFeedbackType.selectionClick']);
      pulses.clear();
      await tester.tap(find.text('Add lap'));
      await tester.pumpAndSettle();
      expect(find.text('7 / 7'), findsOneWidget);
      await tester.tap(find.text('Add lap'));
      await tester.pump(const Duration(seconds: 3));
      expect(pulses, ['HapticFeedbackType.mediumImpact']);
      pulses.clear();
      await tester.tap(find.text('Undo lap'));
      await tester.pumpAndSettle();
      expect(find.text('6 / 7'), findsOneWidget);
      expect(pulses, ['HapticFeedbackType.lightImpact']);
    },
  );
  testWidgets(
    'Guided Tawaf rehearses both cues and offers manual corner confirmation',
    (tester) async {
      final cues = <Object?>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var mode = '';
      var started = false;
      var dua = false;
      var laps = 0;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        switch (call.method) {
          case 'state':
            return {
              'mode': mode,
              'guidedStarted': started,
              'duaShown': dua,
              'cuePaused': true,
              'laps': laps,
              'status': 'GPS weak.',
            };
          case 'start':
            mode = call.arguments as String;
          case 'confirmBlackStone':
            if (dua) laps++;
            started = true;
            dua = false;
          case 'confirmYamani':
            dua = true;
          case 'playTawafCue':
            cues.add(call.arguments);
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));

      Future<void> tapButton(String name) async {
        final button = find.text(name);
        if (button.evaluate().isEmpty) {
          final scroll = find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(button, 250, scrollable: scroll);
        }
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pump(const Duration(milliseconds: 240));
        await tester.pumpAndSettle();
      }

      await tester.runAsync(
        () => rootBundle.loadString('assets/devotions/library.json'),
      );
      await tester.pumpWidget(const Companion());
      await tester.pumpAndSettle();
      await tapButton('Tawaf');
      await tapButton('Kaaba practice');
      expect(find.text('At the Black Stone'), findsOneWidget);
      await tapButton('Next checkpoint');
      await tapButton('Next checkpoint');
      expect(cues, ['dua']);
      await tapButton('Next checkpoint');
      expect(cues, ['dua', 'lap']);
      expect(mode, isEmpty);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapButton('Start Guided Tawaf at the Kaaba');
      await tapButton('Confirm Black Stone to start');
      expect(laps, 0);
      await tapButton('Confirm Rukn al-Yamani');
      expect(dua, isTrue);
      expect(find.text('Confirm lap at the Black Stone'), findsOneWidget);
      await tapButton('Confirm lap at the Black Stone');
      expect(laps, 1);
      expect(find.text('Confirm Rukn al-Yamani'), findsOneWidget);
    },
  );
}
