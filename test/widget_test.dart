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
}
