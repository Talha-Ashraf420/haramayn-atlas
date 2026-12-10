import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_companion/duas.dart';
import 'package:umrah_companion/main.dart' show bridge;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, String> disk;
  setUp(() {
    disk = {};
    messenger.setMockMethodCallHandler(bridge, (call) async {
      if (call.method == 'readPilgrimTool') return disk[call.arguments];
      if (call.method == 'savePilgrimTool') {
        final a = call.arguments as Map;
        disk[a['name']] = a['data'];
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(bridge, null));
  Future<void> open(WidgetTester t) async {
    rootBundle.evict('assets/devotions/library.json');
    await t.pumpWidget(const MaterialApp(home: DuaLibrary()));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).first;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  test('Offline catalogue has unique keys, references, texts and occasion-specific counts', () async {
    final entries = await loadDevotions();
    final byId = {for (final d in entries) d.id: d};
    expect(byId.length, entries.length);
    expect(entries.length, greaterThanOrEqualTo(48));
    for (final d in entries) {
      expect(
        [
          d.arabic,
          d.reading,
          d.meaning,
          d.urdu,
          d.source,
        ].every((v) => v.trim().isNotEmpty),
        isTrue,
        reason: d.id,
      );
      expect(Uri.parse(d.url!).host, isIn(['quran.com', 'sunnah.com']));
    }
    expect(byId['takbir-prayer']!.count, 33);
    expect(byId['takbir-bed']!.count, 34);
    expect(byId['q-2:201']!.also, 'Travel & Umrah');
    expect(byId['istighfar']!.matches('استغفر الله'), isTrue);
    expect(byId['istighfar']!.matches('astaghfirullah'), isTrue);
  });
  testWidgets(
    'Search in Arabic opens a source-specific counter and permits undo and extra recitations',
    (t) async {
      await open(t);
      await t.enterText(find.byType(TextField), 'استغفر الله');
      await t.pumpAndSettle();
      await tap(t, 'Istighfar after salah');
      await tap(t, 'Count');
      expect(find.text('Reported repetitions · 3'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await tap(t, 'Count one');
      }
      expect(find.text('4'), findsOneWidget);
      await tap(t, 'Undo one');
      expect(find.text('3'), findsOneWidget);
    },
  );
  testWidgets(
    'Personal text can be added, reopened, edited and deleted offline',
    (t) async {
      await open(t);
      await tap(t, 'Personal');
      await tap(t, 'Add a dua or dhikr');
      await t.enterText(
        find.widgetWithText(TextField, 'Title'),
        'For my family',
      );
      await t.enterText(
        find.widgetWithText(TextField, 'Dua or dhikr in any language'),
        'Grant my family peace.',
      );
      await tap(t, 'Save personal entry');
      expect(find.text('For my family'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await open(t);
      await tap(t, 'Personal');
      await tap(t, 'For my family');
      await tap(t, 'Edit');
      await t.enterText(
        find.widgetWithText(TextField, 'Title'),
        'For my parents',
      );
      await tap(t, 'Save personal entry');
      if (find.text('Delete').evaluate().isEmpty) {
        await tap(t, 'For my parents');
      }
      await tap(t, 'Delete');
      await t.tap(find.widgetWithText(FilledButton, 'Delete'));
      await t.pumpAndSettle();
      expect(jsonDecode(disk['duas']!)['personalEntries'], isEmpty);
    },
  );
}
