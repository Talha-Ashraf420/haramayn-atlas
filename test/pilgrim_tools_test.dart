import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/duas.dart';
import 'package:umrah_companion/main.dart';
import 'package:umrah_companion/pilgrim_tools.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, String> disk;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    disk = {};
    messenger.setMockMethodCallHandler(bridge, (call) async {
      if (call.method == 'readPilgrimTool') return disk[call.arguments];
      if (call.method == 'savePilgrimTool') {
        final args = call.arguments as Map;
        disk[args['name']] = args['data'];
      }
      if (call.method == 'state') return {'stage': 0, 'laps': 0};
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(bridge, null));
  Future<void> open(WidgetTester t, Widget screen) async {
    if (screen is DuaLibrary) {
      rootBundle.evict('assets/devotions/library.json');
    }
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(MaterialApp(home: screen));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text);
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        f,
        180,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await Scrollable.ensureVisible(t.element(f.first), alignment: 0.5);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Sa‘i resumes at the next hill, stops at seven and supports undo',
    (t) async {
      await open(t, const SaiCounter());
      await tap(t, 'Reached Marwah');
      expect(find.text('Next · Marwah → Safa'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await open(t, const SaiCounter());
      for (var leg = 1; leg < 7; leg++) {
        await tap(t, leg.isOdd ? 'Reached Safa' : 'Reached Marwah');
      }
      expect(find.text('Finished at Marwah'), findsOneWidget);
      expect(find.text('Reached Safa'), findsNothing);
      await tap(t, 'Undo last leg');
      expect(jsonDecode(disk['sai']!)['legs'], 6);
    },
  );
  testWidgets(
    'Meet-up card persists a map landmark and copies saved directions',
    (t) async {
      String? copied;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') copied = c.arguments['text'];
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await open(t, const MeetingCard(suggestedPlace: 'Quba Mosque, Madinah'));
      await tap(t, 'Use Quba Mosque, Madinah');
      await t.enterText(find.widgetWithText(TextField, 'When'), 'After Asr');
      await t.enterText(
        find.widgetWithText(TextField, 'How to find us'),
        'By the entrance',
      );
      await tap(t, 'Save meeting details');
      await t.pumpWidget(const SizedBox());
      await open(t, const MeetingCard());
      await tap(t, 'Copy for my group');
      expect(copied, 'Quba Mosque, Madinah\nAfter Asr\nBy the entrance');
    },
  );
  testWidgets('Saved duas can be read and unbookmarked on a phone', (t) async {
    await open(t, const DuaLibrary());
    await tap(t, 'On waking');
    await tap(t, 'Save dua');
    await t.pumpWidget(const SizedBox());
    await open(t, const DuaLibrary());
    await tap(t, 'Saved');
    expect(find.text('Before sleep'), findsNothing);
    await tap(t, 'On waking');
    await tap(t, 'Remove bookmark');
    expect(find.textContaining('keep it here'), findsOneWidget);
  });
  testWidgets('Meeqat preparation persists independently of reminders', (
    t,
  ) async {
    await open(t, const Companion());
    await tap(t, 'Meeqat');
    await tap(t, 'Before the Meeqat');
    await tap(t, 'Confirm the route with my group');
    expect(find.text('1 of 3 ready'), findsOneWidget);
    expect(
      jsonDecode(disk['meeqatPrep']!)['Confirm the route with my group'],
      true,
    );
    await t.pumpWidget(const SizedBox());
    await open(t, const Companion());
    await tap(t, 'Meeqat');
    await t.scrollUntilVisible(
      find.text('Before the Meeqat'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(find.text('1 of 3 ready'), findsOneWidget);
    expect(find.text('End journey'), findsNothing);
  });
}
