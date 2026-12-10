import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'city_guide.dart' show openGuideLink;
import 'pilgrim_tools.dart';
import 'typography.dart';

class Devotion {
  final String id, title, group, arabic, reading, meaning, urdu, source;
  final String? also, url, secondUrl;
  final int? count;
  const Devotion({
    required this.id,
    required this.title,
    required this.group,
    required this.arabic,
    this.reading = '',
    this.meaning = '',
    this.urdu = '',
    this.source = '',
    this.also,
    this.url,
    this.secondUrl,
    this.count,
  });
  factory Devotion.fromJson(Map<String, dynamic> d) => Devotion(
    id: d['id'],
    title: d['title'],
    group: d['group'],
    arabic: d['arabic'],
    reading: d['reading'] ?? '',
    meaning: d['meaning'] ?? '',
    urdu: d['urdu'] ?? '',
    source: d['source'] ?? '',
    url: d['url'],
    secondUrl: d['secondUrl'],
    also: d['also'],
    count: d['count'],
  );
  bool get personal => group == 'Personal';
  Map<String, dynamic> personalJson() => {
    'id': id,
    'title': title,
    'group': 'Personal',
    'arabic': arabic,
    'meaning': meaning,
    'source': source,
  };
  bool matches(String query) {
    final words = normalise(query)
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty);
    final text = normalise(
      [
        title,
        group,
        also ?? '',
        arabic,
        reading,
        meaning,
        urdu,
        source,
      ].join(' '),
    );
    return words.every(text.contains);
  }

  static String normalise(String s) {
    var text = s.toLowerCase().replaceAll(
      RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06EDـʿʾ’‘]'),
      '',
    );
    const folds = {
      'ā': 'a',
      'ī': 'i',
      'ū': 'u',
      'ḥ': 'h',
      'ṣ': 's',
      'ḍ': 'd',
      'ṭ': 't',
      'ẓ': 'z',
      'أ': 'ا',
      'إ': 'ا',
      'آ': 'ا',
      'ٱ': 'ا',
      'ک': 'ك',
      'ی': 'ي',
    };
    for (final e in folds.entries) {
      text = text.replaceAll(e.key, e.value);
    }
    return text;
  }
}

Future<List<Devotion>> loadDevotions() async {
  final data = jsonDecode(
    await rootBundle.loadString('assets/devotions/library.json'),
  ) as List;
  return [for (final row in data) Devotion.fromJson(row)];
}

class DuaLibrary extends StatefulWidget {
  final String initialGroup;
  const DuaLibrary({super.key, this.initialGroup = 'All occasions'});
  @override
  State<DuaLibrary> createState() => _DuaLibraryState();
}

class _DuaLibraryState extends State<DuaLibrary> {
  late Future<List<Devotion>> catalog = loadDevotions();
  final search = TextEditingController();
  late String group = widget.initialGroup;
  String view = 'All';
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> edit(
    Map<String, dynamic> marks,
    SaveToolData save, [
    Devotion? item,
  ]) async {
    final result = await Navigator.push<Devotion>(
      context,
      MaterialPageRoute(builder: (_) => _PersonalEditor(item)),
    );
    if (result == null || !mounted) return;
    final entries = Map<String, dynamic>.from(marks['personalEntries'] ?? {});
    entries[result.id] = result.personalJson();
    if (await save({...marks, 'personalEntries': entries}) && mounted) {
      search.clear();
      setState(() {
        group = 'All occasions';
        view = 'Personal';
      });
    }
  }

  Future<void> remove(
    Devotion d,
    Map<String, dynamic> marks,
    SaveToolData save,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete personal entry?'),
        content: Text(d.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final entries = Map<String, dynamic>.from(marks['personalEntries'] ?? {})
      ..remove(d.id);
    await save({...marks, 'personalEntries': entries}..remove(d.id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        IconButton(
          tooltip: 'Browse Hisn al-Muslim online',
          icon: const Icon(Icons.open_in_new),
          onPressed: () =>
              openGuideLink(context, Uri.parse('https://sunnah.com/hisn')),
        ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<List<Devotion>>(
        future: catalog,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => catalog = loadDevotions()),
                child: const Text('Reload offline library'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final included = snapshot.requireData;
          return SavedToolPanel('duas', (marks, save) {
            final personal = Map<String, dynamic>.from(
              marks['personalEntries'] ?? {},
            ).values.map((m) => Devotion.fromJson(m));
            final all = [...included, ...personal];
            final entries = all
                .where(
                  (d) =>
                      (view != 'Saved' || marks[d.id] == true) &&
                      (view != 'Personal' || d.personal) &&
                      (group == 'All occasions' ||
                          d.group == group ||
                          d.also == group) &&
                      d.matches(search.text),
                )
                .toList();
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              itemCount: entries.length + 2,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Duas & adhkar', style: displayHeading),
                      const SizedBox(height: 14),
                      TextField(
                        controller: search,
                        decoration: InputDecoration(
                          labelText: 'Search duas and adhkar',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close),
                                  onPressed: () =>
                                      setState(() => search.clear()),
                                ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final tab in ['All', 'Saved', 'Personal'])
                            ChoiceChip(
                              label: Text(tab),
                              selected: view == tab,
                              onSelected: (_) => setState(() {
                                view = tab;
                                group = 'All occasions';
                              }),
                            ),
                        ],
                      ),
                      if (view != 'Personal')
                        DropdownButtonFormField<String>(
                          key: ValueKey(view),
                          initialValue: group,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Occasion',
                          ),
                          items: [
                            for (final g in [
                              'All occasions',
                              ...included.map((d) => d.group).toSet(),
                            ])
                              DropdownMenuItem(value: g, child: Text(g)),
                          ],
                          onChanged: (v) => setState(() => group = v!),
                        ),
                      if (view == 'Personal')
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => edit(marks, save),
                            icon: const Icon(Icons.add),
                            label: const Text('Add a dua or dhikr'),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Text(
                        '${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      if (entries.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            search.text.trim().isNotEmpty ||
                                    group != 'All occasions'
                                ? 'No matches. Try another word or occasion.'
                                : view == 'Saved'
                                ? 'Open a dua and tap Save dua to keep it here.'
                                : 'Add a personal prayer or remembrance to keep on this phone.',
                          ),
                        ),
                    ],
                  );
                }
                if (i == entries.length + 1) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Explore Hisn al-Muslim'),
                    subtitle: const Text('Full collection online'),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () => openGuideLink(
                      context,
                      Uri.parse('https://sunnah.com/hisn'),
                    ),
                  );
                }
                final d = entries[i - 1];
                return ExpansionTile(
                  key: PageStorageKey(d.id),
                  tilePadding: EdgeInsets.zero,
                  onExpansionChanged: (_) => HapticFeedback.selectionClick(),
                  title: Text(d.title),
                  subtitle: Text(
                    [d.group, if (d.count != null) '${d.count}×'].join(' · '),
                  ),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SelectableText(
                      d.arabic,
                      key: PageStorageKey('text-${d.id}'),
                      textDirection: d.personal ? null : TextDirection.rtl,
                      style: TextStyle(
                        fontSize: d.personal ? 21 : 27,
                        height: 1.8,
                      ),
                    ),
                    if (d.reading.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          d.reading,
                          style: const TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ),
                    if (d.meaning.isNotEmpty) Text(d.meaning),
                    if (d.urdu.isNotEmpty)
                      Text(
                        d.urdu,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(height: 1.8, fontSize: 17),
                      ),
                    if (d.source.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: d.url == null
                            ? Text(d.source)
                            : TextButton(
                                onPressed: () =>
                                    openGuideLink(context, Uri.parse(d.url!)),
                                child: Text(
                                  d.secondUrl == null
                                      ? d.source
                                      : d.source.split(' · ').first,
                                ),
                              ),
                      ),
                    if (d.secondUrl != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () =>
                              openGuideLink(context, Uri.parse(d.secondUrl!)),
                          child: Text(d.source.split(' · ').last),
                        ),
                      ),
                    Wrap(
                      spacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: () =>
                              save({...marks, d.id: marks[d.id] != true}),
                          icon: Icon(
                            marks[d.id] == true
                                ? Icons.bookmark
                                : Icons.bookmark_outline,
                          ),
                          label: Text(
                            marks[d.id] == true
                                ? 'Remove bookmark'
                                : 'Save dua',
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => _Counter(d),
                            ),
                          ),
                          icon: const Icon(Icons.touch_app_outlined),
                          label: const Text('Count'),
                        ),
                        if (d.personal)
                          TextButton(
                            onPressed: () => edit(marks, save, d),
                            child: const Text('Edit'),
                          ),
                        if (d.personal)
                          TextButton(
                            onPressed: () => remove(d, marks, save),
                            child: const Text('Delete'),
                          ),
                      ],
                    ),
                  ],
                );
              },
            );
          });
        },
      ),
    ),
  );
}

class _Counter extends StatefulWidget {
  final Devotion entry;
  const _Counter(this.entry);
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;
  @override
  Widget build(BuildContext context) {
    final d = widget.entry;
    return Scaffold(
      appBar: AppBar(title: const Text('Dhikr counter')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(d.title, style: Theme.of(context).textTheme.headlineSmall),
            Text(d.group),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                d.arabic,
                textDirection: d.personal ? null : TextDirection.rtl,
                style: const TextStyle(fontSize: 26, height: 1.8),
              ),
            ),
            if (d.count != null) Text('Reported repetitions · ${d.count}'),
            Text(
              '$count',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.displayLarge,
            ),
            FilledButton.icon(
              onPressed: () {
                setState(() => count++);
                if (count == d.count) {
                  HapticFeedback.mediumImpact();
                } else {
                  HapticFeedback.selectionClick();
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Count one'),
            ),
            TextButton(
              onPressed: count > 0 ? () => setState(() => count--) : null,
              child: const Text('Undo one'),
            ),
            const Center(child: Text('This count is for the current session.')),
          ],
        ),
      ),
    );
  }
}

class _PersonalEditor extends StatefulWidget {
  final Devotion? entry;
  const _PersonalEditor(this.entry);
  @override
  State<_PersonalEditor> createState() => _PersonalEditorState();
}

class _PersonalEditorState extends State<_PersonalEditor> {
  late final title = TextEditingController(text: widget.entry?.title),
      prayer = TextEditingController(text: widget.entry?.arabic),
      notes = TextEditingController(text: widget.entry?.meaning),
      source = TextEditingController(text: widget.entry?.source);
  @override
  void dispose() {
    title.dispose();
    prayer.dispose();
    notes.dispose();
    source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Personal entry')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: title,
            decoration: const InputDecoration(labelText: 'Title'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: prayer,
            minLines: 2,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Dua or dhikr in any language',
            ),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: notes,
            minLines: 1,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Meaning or notes (optional)',
            ),
          ),
          TextField(
            controller: source,
            decoration: const InputDecoration(labelText: 'Source (optional)'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: title.text.trim().isEmpty || prayer.text.trim().isEmpty
                ? null
                : () => Navigator.pop(
                    context,
                    Devotion(
                      id:
                          widget.entry?.id ??
                          'personal-${DateTime.now().microsecondsSinceEpoch}',
                      title: title.text.trim(),
                      group: 'Personal',
                      arabic: prayer.text.trim(),
                      meaning: notes.text.trim(),
                      source: source.text.trim(),
                    ),
                  ),
            child: const Text('Save personal entry'),
          ),
        ],
      ),
    ),
  );
}
