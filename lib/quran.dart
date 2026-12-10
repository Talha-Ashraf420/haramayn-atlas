import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'city_guide.dart' show openGuideLink;
import 'pilgrim_tools.dart';

class Ayah {
  final int surah, number;
  final String name, arabicName, text, transliteration, urdu;
  final String? opening;
  const Ayah(
    this.surah,
    this.number,
    this.name,
    this.arabicName,
    this.text,
    this.opening,
    this.transliteration,
    this.urdu,
  );
  String get ref => '$surah:$number';
}

class QuranBook {
  final List<Ayah> verses;
  final List<int> starts;
  QuranBook(this.verses, this.starts);
  static Future<QuranBook> load() async {
    final files = await Future.wait([
      for (final name in ['uthmani', 'roman-en', 'urdu-jalandhry'])
        rootBundle.loadString('assets/quran/$name.json'),
    ]);
    final raw = jsonDecode(files[0]);
    final roman = jsonDecode(files[1]) as Map<String, dynamic>;
    final urdu = jsonDecode(files[2]) as Map<String, dynamic>;
    final verses = <Ayah>[];
    var n = 0;
    for (final s in raw['surahs']) {
      n++;
      final texts = List<String>.from(s['verses']);
      for (var i = 0; i < texts.length; i++) {
        verses.add(
          Ayah(
            n,
            i + 1,
            s['name'],
            s['arabic'],
            texts[i],
            i == 0 ? s['opening'] : null,
            roman['$n:${i + 1}'] as String,
            urdu['$n:${i + 1}'] as String,
          ),
        );
      }
    }
    return QuranBook(verses, List<int>.from(raw['paraStarts']));
  }

  int length(int p) =>
      (p + 1 == starts.length ? verses.length : starts[p + 1]) - starts[p];
  Ayah at(int p, int i) => verses[starts[p] + i];
  int count(Map<String, dynamic> data, int p) {
    final value = data['p${p + 1}'];
    return value is int ? value.clamp(0, length(p)) : 0;
  }

  int nextPart(Map<String, dynamic> data) {
    final last = data['last'];
    final start = last is int && last >= 0 && last < starts.length ? last : 0;
    for (var i = 0; i < starts.length; i++) {
      final p = (start + i) % starts.length;
      if (count(data, p) < length(p)) return p;
    }
    return start;
  }
}

const _key = 'quranRecitationV1';

class QuranLibrary extends StatefulWidget {
  final Future<QuranBook> Function() loadBook;
  const QuranLibrary({super.key, this.loadBook = QuranBook.load});
  @override
  State<QuranLibrary> createState() => _QuranLibraryState();
}

class _QuranLibraryState extends State<QuranLibrary> {
  late var catalog = widget.loadBook();
  int revision = 0;
  Future<void> read(QuranBook book, int p, int count) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _ParaReader(
          book: book,
          part: p,
          initial: count == book.length(p) ? 0 : count,
        ),
      ),
    );
    if (mounted) setState(() => revision++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Quran')),
    body: SafeArea(
      child: FutureBuilder<QuranBook>(
        future: catalog,
        builder: (context, s) {
          if (s.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => catalog = widget.loadBook()),
                child: const Text('Retry loading Quran'),
              ),
            );
          }
          final book = s.data;
          if (book == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return SavedToolPanel(_key, (data, _) {
            final counts = List.generate(
              book.starts.length,
              (p) => book.count(data, p),
            );
            final total = counts.fold(0, (a, b) => a + b);
            final complete = [
              for (var part = 0; part < counts.length; part++)
                if (counts[part] == book.length(part)) part,
            ].length;
            final next = book.nextPart(data);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Card.filled(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My recitation',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text('$total of ${book.verses.length} ayahs recited'),
                        Text('$complete of ${counts.length} paraahs complete'),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: total / book.verses.length,
                        ),
                        const SizedBox(height: 14),
                        if (total == book.verses.length)
                          const Text('All 30 paraahs complete.')
                        else
                          FilledButton(
                            onPressed: () => read(book, next, counts[next]),
                            child: Text(
                              total == 0
                                  ? 'Start reading'
                                  : 'Continue · Paraah ${next + 1}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'All 30 paraahs',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text('Each paraah (juz) keeps its own place.'),
                TextButton.icon(
                  onPressed: () =>
                      openGuideLink(context, Uri.parse('https://tanzil.net/')),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Quran text and index · Tanzil Project'),
                ),
                ExpansionTile(
                  title: const Text('Translation and transliteration sources'),
                  tilePadding: EdgeInsets.zero,
                  children: [
                    ListTile(
                      title: const Text('Urdu · Fateh Muhammad Jalandhry'),
                      subtitle: const Text('Tanzil translation collection'),
                      onTap: () => openGuideLink(
                        context,
                        Uri.parse('https://tanzil.net/trans/'),
                      ),
                    ),
                    ListTile(
                      title: const Text('Transliteration · Quran JSON'),
                      subtitle: const Text(
                        'Computer-generated pronunciation aid with long vowels and Arabic sound marks. It has not been reviewed by a qualified reader.',
                      ),
                      onTap: () => openGuideLink(
                        context,
                        Uri.parse(
                          'https://github.com/risan/quran-json#transliteration',
                        ),
                      ),
                    ),
                  ],
                ),
                for (var p = 0; p < counts.length; p++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Paraah ${p + 1}'),
                    subtitle: Text(
                      '${book.at(p, 0).name} · ${book.at(p, 0).ref} – ${book.at(p, book.length(p) - 1).ref}',
                    ),
                    trailing: Text(
                      '${counts[p]} / ${book.length(p)}',
                      semanticsLabel:
                          '${counts[p]} of ${book.length(p)} ayahs recited',
                    ),
                    onTap: () => read(book, p, counts[p]),
                  ),
              ],
            );
          }, key: ValueKey(revision));
        },
      ),
    ),
  );
}

class _ParaReader extends StatefulWidget {
  final QuranBook book;
  final int part, initial;
  const _ParaReader({
    required this.book,
    required this.part,
    required this.initial,
  });
  @override
  State<_ParaReader> createState() => _ParaReaderState();
}

class _ParaReaderState extends State<_ParaReader> {
  late int anchor = widget.initial;
  int generation = 0;
  int get size => widget.book.length(widget.part);
  Ayah at(int i) => widget.book.at(widget.part, i);
  final verseEnds = <int, GlobalKey>{};
  int? passedThrough;

  double draggedDistance = 0;
  bool scrollCheckScheduled = false;
  bool userScrolling = false;

  void trackScroll(ScrollUpdateNotification event, int count) {
    final delta = event.scrollDelta ?? 0;
    if (event.dragDetails != null) userScrolling = true;
    if (!userScrolling) return;
    if (delta <= 0) {
      draggedDistance = 0;
      return;
    }
    draggedDistance += delta;
    if (scrollCheckScheduled) return;
    scrollCheckScheduled = true;
    final scrollGeneration = generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != scrollGeneration) return;
      scrollCheckScheduled = false;
      final movement = draggedDistance;
      draggedDistance = 0;
      if (movement <= 0) return;
      recordPassedAyahs(count, movement);
    });
  }

  final scrollController = ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  void recordPassedAyahs(int count, double delta) {
    if (!scrollController.hasClients) return;
    final metrics = scrollController.position;
    final distance = metrics.viewportDimension;
    final atEnd = metrics.extentAfter < 0.5;
    var next = passedThrough ?? count;
    // Only advance through adjacent ayahs that the reader dragged past.
    while (next < size) {
      final end = verseEnds[next]?.currentContext?.findRenderObject();
      if (end is! RenderBox || !end.attached || !end.hasSize) break;
      final viewport = RenderAbstractViewport.maybeOf(end);
      if (viewport is! RenderBox) break;
      final position = end
          .localToGlobal(Offset.zero, ancestor: viewport as RenderBox)
          .dy;
      final crossedTop =
          position <= 0 && position + delta > 0 && position + delta <= distance;
      final visibleAtEnd = atEnd && position >= 0 && position <= distance;
      if (!crossedTop && !visibleAtEnd) break;
      next++;
    }
    if (next > count) passedThrough = next;
  }

  void saveScrolledProgress(Map<String, dynamic> data, SaveToolData save) {
    if (passedThrough == null && draggedDistance == 0) return;
    final scrollGeneration = generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != scrollGeneration) return;
      final next = passedThrough;
      passedThrough = null;
      if (next == null || next <= widget.book.count(data, widget.part)) return;
      save({
        ...data,
        'p${widget.part + 1}': next,
        'last': widget.part,
      }, haptic: false);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> jump(int count) async {
    final index = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          children: [
            Text('Jump to ayah', style: Theme.of(c).textTheme.titleLarge),
            if (count > 0 && count < size)
              TextButton.icon(
                onPressed: () => Navigator.pop(c, count),
                icon: const Icon(Icons.bookmark_outline),
                label: const Text('Go to next unread ayah'),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: size,
                itemBuilder: (_, i) => ListTile(
                  title: Text('${at(i).name} · ${at(i).ref}'),
                  onTap: () => Navigator.pop(c, i),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (index != null && mounted) {
      setState(() {
        anchor = index;
        verseEnds.clear();
        draggedDistance = 0;
        scrollCheckScheduled = false;
        userScrolling = false;
        passedThrough = null;
        generation++;
      });
    }
  }

  Future<void> mark(
    int count,
    int next,
    Map<String, dynamic> data,
    SaveToolData save,
  ) async {
    if (next != count + 1) {
      final prompt = next == 0
          ? 'Clear the recitation mark for this paraah?'
          : next < count
          ? 'Move the mark back to ${at(next - 1).ref}?'
          : 'Mark through ${at(next - 1).ref}?';
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(prompt),
          content: Text(
            next == 0
                ? 'Your other paraahs will stay unchanged.'
                : 'The first $next of $size ayahs in Paraah ${widget.part + 1} will be marked as recited. Your other paraahs will stay unchanged.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Save mark'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    await save({...data, 'p${widget.part + 1}': next, 'last': widget.part});
  }

  Widget verse(int i, int count, Map<String, dynamic> data, SaveToolData save) {
    final a = at(i);
    final done = i < count;
    final style = const TextStyle(
      fontFamily: 'AmiriQuran',
      fontSize: 30,
      height: 2.1,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (a.number == 1) ...[
            const SizedBox(height: 18),
            Text(
              '${a.name}  ·  ${a.arabicName}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (a.opening != null)
              Text(
                a.opening!,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: style.copyWith(fontSize: 22),
              ),
          ],
          const SizedBox(height: 14),
          Text(
            '${a.name} · ${a.ref}',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: SelectableText(
              a.text,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: style,
            ),
          ),
          if (data['roman'] != false) ...[
            Text(
              'Transliteration',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            SelectableText(
              a.transliteration,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 17, height: 1.5),
            ),
            const SizedBox(height: 12),
          ],
          if (data['urdu'] != false) ...[
            Text(
              'اردو ترجمہ',
              textDirection: TextDirection.rtl,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            SelectableText(
              a.urdu,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 20,
                height: 1.85,
                locale: Locale('ur'),
              ),
            ),
            const SizedBox(height: 8),
          ],
          SizedBox(height: 0, key: verseEnds.putIfAbsent(i, GlobalKey.new)),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: ValueKey('mark-${a.ref}'),
              icon: Icon(
                done ? Icons.check_circle : Icons.bookmark_add_outlined,
                size: 18,
              ),
              label: Text(
                i == count - 1
                    ? 'Undo last ayah'
                    : done
                    ? 'Move mark here'
                    : i == count
                    ? 'Mark recited'
                    : 'Mark through here',
              ),
              onPressed: () =>
                  mark(count, i == count - 1 ? i : i + 1, data, save),
            ),
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Paraah ${widget.part + 1}')),
    body: SafeArea(
      child: SavedToolPanel(_key, (data, save) {
        final count = widget.book.count(data, widget.part);
        final center = ValueKey('center-$generation');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$count of $size ayahs recited',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => jump(count),
                    tooltip: 'Jump to ayah',
                    icon: const Icon(Icons.format_list_numbered),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Reading options',
                    icon: const Icon(Icons.tune),
                    onSelected: (name) =>
                        save({...data, name: data[name] == false}),
                    itemBuilder: (_) => [
                      CheckedPopupMenuItem(
                        value: 'autoMark',
                        checked: data['autoMark'] != false,
                        child: const Text('Mark as I scroll'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'roman',
                        checked: data['roman'] != false,
                        child: const Text('English transliteration'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'urdu',
                        checked: data['urdu'] != false,
                        child: const Text('Urdu translation'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            LinearProgressIndicator(value: count / size),
            Expanded(
              child: Listener(
                onPointerUp: (_) => saveScrolledProgress(data, save),
                onPointerCancel: (_) => saveScrolledProgress(data, save),
                child: NotificationListener<ScrollNotification>(
                  onNotification: (event) {
                    if (event.depth != 0 || data['autoMark'] == false) {
                      return false;
                    }
                    if (event is ScrollUpdateNotification) {
                      trackScroll(event, count);
                    } else if (event is OverscrollNotification &&
                        event.dragDetails != null &&
                        event.overscroll > 0 &&
                        event.metrics.extentAfter < 0.5) {
                      recordPassedAyahs(count, 0);
                    } else if (event is ScrollEndNotification) {
                      userScrolling = false;
                      saveScrolledProgress(data, save);
                    }
                    return false;
                  },
                  child: CustomScrollView(
                    key: ValueKey(generation),
                    controller: scrollController,
                    center: center,
                    slivers: [
                      SliverList.builder(
                        itemCount: anchor,
                        itemBuilder: (_, i) =>
                            verse(anchor - 1 - i, count, data, save),
                      ),
                      SliverList.builder(
                        key: center,
                        itemCount: size - anchor,
                        itemBuilder: (_, i) =>
                            verse(anchor + i, count, data, save),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Back to paraah index'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      }),
    ),
  );
}
