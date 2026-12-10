import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/quran.dart';
import 'package:umrah_companion/main.dart' show bridge;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all paraahs partition every numbered verse exactly once', () async {
    final book = await QuranBook.load();
    expect(book.starts.length, 30);
    expect(book.verses.length, 6236);
    expect(
      book.verses.every(
        (v) => v.urdu.trim().isNotEmpty && v.transliteration.trim().isNotEmpty,
      ),
      isTrue,
    );
    expect(book.verses.first.transliteration, 'Bismillāhir-raḥmānir-raḥīm');
    expect(book.verses.first.urdu, startsWith('شروع'));
    expect(book.verses.last.transliteration, 'Minal-jinnati wan-nās');
    expect(book.verses.map((a) => a.ref).toSet().length, 6236);
    expect(book.verses.map((a) => a.surah).toSet().length, 114);
    expect(book.verses.where((a) => a.opening != null).length, 112);
    expect(book.verses.first.opening, isNull);
    expect(book.verses.firstWhere((a) => a.ref == '9:1').opening, isNull);
    var total = 0;
    for (var p = 0; p < 30; p++) {
      expect(book.starts[p], total);
      expect(book.length(p), greaterThan(0));
      total += book.length(p);
    }
    expect(total, 6236);
    expect(book.at(1, 0).ref, '2:142');
    expect(book.at(29, 0).ref, '78:1');
    expect(book.at(29, book.length(29) - 1).ref, '114:6');
    expect(book.nextPart({'last': 29, 'p30': book.length(29)}), 0);
  });

  testWidgets(
    'recitation marks persist per paraah, resume and can be corrected',
    (t) async {
      String? disk;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        if (call.method == 'readPilgrimTool') return disk;
        if (call.method == 'savePilgrimTool') {
          disk = (call.arguments as Map)['data'];
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      final book = await t.runAsync(QuranBook.load);
      Future<void> open() async {
        await t.pumpWidget(
          MaterialApp(home: QuranLibrary(loadBook: () async => book!)),
        );
        await t.pumpAndSettle();
      }

      await open();
      await t.scrollUntilVisible(find.text('Paraah 30'), 600);
      await t.tap(find.text('Paraah 30'));
      await t.pumpAndSettle();
      expect(disk, isNull);
      final first = book!.at(29, 0);
      expect(find.text(first.transliteration), findsOneWidget);
      expect(find.text(first.urdu), findsOneWidget);
      await t.tap(find.byTooltip('Reading options'));
      await t.pumpAndSettle();
      await t.tap(
        find.widgetWithText(
          CheckedPopupMenuItem<String>,
          'English transliteration',
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(first.transliteration), findsNothing);
      expect(find.text(first.urdu), findsOneWidget);
      await t.tap(find.byTooltip('Reading options'));
      await t.pumpAndSettle();
      await t.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Mark as I scroll'),
      );
      await t.pumpAndSettle();
      final third = find.byKey(const ValueKey('mark-78:3'));
      await t.scrollUntilVisible(
        third,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(t.element(third), alignment: 0.5);
      await t.pumpAndSettle();
      expect(third.hitTestable(), findsOneWidget);
      await t.tap(third);
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(jsonDecode(disk!), {'roman': false, 'autoMark': false});
      await t.tap(third);
      await t.pumpAndSettle();
      await t.tap(find.text('Save mark'));
      await t.pumpAndSettle();
      expect(jsonDecode(disk!), {
        'last': 29,
        'p30': 3,
        'roman': false,
        'autoMark': false,
      });
      await t.pumpWidget(const SizedBox());
      await open();
      expect(find.text('3 of 6236 ayahs recited'), findsOneWidget);
      await t.tap(find.text('Continue · Paraah 30'));
      await t.pumpAndSettle();
      final next = find.byKey(const ValueKey('mark-78:4'));
      expect(find.text(book.at(29, 3).transliteration), findsNothing);
      await t.ensureVisible(next);
      await t.pumpAndSettle();
      expect(next.hitTestable(), findsOneWidget);
      await t.tap(next);
      await t.pumpAndSettle();
      expect(jsonDecode(disk!)['p30'], 4);
      await t.tap(next);
      await t.pumpAndSettle();
      await t.tap(find.text('Save mark'));
      await t.pumpAndSettle();
      expect(jsonDecode(disk!)['p30'], 3);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('3 of 6236 ayahs recited'), findsOneWidget);
    },
  );
  testWidgets(
    'dragging past an ayah saves progress but jumping and scrolling back do not',
    (t) async {
      Map<String, dynamic> disk = {};
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        if (call.method == 'readPilgrimTool') return jsonEncode(disk);
        if (call.method == 'savePilgrimTool') {
          disk = jsonDecode((call.arguments as Map)['data'] as String);
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);

      final book = (await t.runAsync(QuranBook.load))!;
      await t.pumpWidget(
        MaterialApp(home: QuranLibrary(loadBook: () async => book)),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Start reading'));
      await t.pumpAndSettle();
      expect(disk, isEmpty);

      final reader = find.byType(CustomScrollView);
      final viewportTop = t.getTopLeft(reader).dy;
      final firstMark = find.byKey(const ValueKey('mark-1:1'));
      final distance = t.getTopLeft(firstMark).dy - viewportTop + 65;
      final drag = await t.startGesture(t.getCenter(reader));
      for (var step = 0; step < 12; step++) {
        await drag.moveBy(Offset(0, -distance / 12));
        await t.pump(const Duration(milliseconds: 60));
      }
      await drag.up();
      await t.pumpAndSettle();

      expect(disk['p1'], 1);
      await t.drag(reader, const Offset(0, 160));
      await t.pumpAndSettle();
      expect(disk['p1'], 1);

      await t.tap(find.byTooltip('Jump to ayah'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ListTile, 'Al-Faatiha · 1:4'));
      await t.pumpAndSettle();
      expect(disk['p1'], 1);
      await t.drag(reader, const Offset(0, -180));
      await t.pumpAndSettle();
      expect(disk['p1'], 1);
      await t.tap(find.byTooltip('Jump to ayah'));
      await t.pumpAndSettle();
      await t.tap(find.text('Go to next unread ayah'));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('mark-1:2')).hitTestable(),
        findsOneWidget,
      );
      expect(disk['p1'], 1);
    },
  );
}
