import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

typedef SaveToolData = Future<bool> Function(
  Map<String, dynamic>, {
  bool haptic,
});

class SavedToolPanel extends StatefulWidget {
  final String name;
  final Widget Function(Map<String, dynamic>, SaveToolData) builder;
  const SavedToolPanel(this.name, this.builder, {super.key});
  @override
  State<SavedToolPanel> createState() => _SavedToolPanelState();
}

class _SavedToolPanelState extends State<SavedToolPanel> {
  static const channel = MethodChannel('umrah/journey');
  Map<String, dynamic>? data;
  bool busy = false, failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    try {
      final raw = await channel.invokeMethod<String>(
        'readPilgrimTool',
        widget.name,
      );
      final value = raw == null
          ? <String, dynamic>{}
          : jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) setState(() => data = value);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<bool> save(Map<String, dynamic> next, {bool haptic = true}) async {
    if (busy || !mounted) return false;
    setState(() => busy = true);
    try {
      await channel.invokeMethod<void>('savePilgrimTool', {
        'name': widget.name,
        'data': jsonEncode(next),
      });
      if (mounted) {
        setState(() => data = next);
        if (haptic) HapticFeedback.lightImpact();
      }
      return true;
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save. Please try again.')),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return TextButton.icon(
        onPressed: load,
        icon: const Icon(Icons.refresh),
        label: const Text('Retry loading saved progress'),
      );
    }
    if (data == null) return const LinearProgressIndicator();
    return AbsorbPointer(absorbing: busy, child: widget.builder(data!, save));
  }
}

class PreparationList extends StatelessWidget {
  final String storageKey, title;
  final List<String> tasks;
  const PreparationList({
    super.key,
    required this.storageKey,
    required this.title,
    required this.tasks,
  });
  @override
  Widget build(BuildContext context) =>
      SavedToolPanel(storageKey, (data, save) {
        final count = tasks.where((t) => data[t] == true).length;
        return ExpansionTile(
          key: PageStorageKey(storageKey),
          leading: const Icon(Icons.checklist),
          title: Text(title),
          subtitle: Text('$count of ${tasks.length} ready'),
          tilePadding: EdgeInsets.zero,
          children: [
            for (final task in tasks)
              CheckboxListTile(
                title: Text(task),
                value: data[task] == true,
                onChanged: (v) => save({...data, task: v}),
                controlAffinity: ListTileControlAffinity.leading,
              ),
          ],
        );
      });
}

class SaiCounter extends StatelessWidget {
  const SaiCounter({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sa‘i counter')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SavedToolPanel('sai', (data, save) {
            final count = ((data['legs'] as int?) ?? 0).clamp(0, 7);
            final towardMarwah = count.isEven;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xff191919),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Completed legs',
                          style: TextStyle(color: Colors.white70),
                        ),
                        Text(
                          '$count / 7',
                          style: const TextStyle(
                            fontSize: 48,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (int i = 0; i < 7; i++)
                              Expanded(
                                child: AnimatedContainer(
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 180),
                                  height: 5,
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: BoxDecoration(
                                    color: i < count
                                        ? Colors.white
                                        : Colors.white24,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            count == 7
                                ? 'Finished at Marwah'
                                : towardMarwah
                                ? 'Next · Safa → Marwah'
                                : 'Next · Marwah → Safa',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Tap when you reach the other hill. Each one-way walk counts as one leg.',
                ),
                const SizedBox(height: 12),
                if (count < 7)
                  FilledButton(
                    onPressed: () => save({'legs': count + 1}),
                    child: Text(
                      towardMarwah ? 'Reached Marwah' : 'Reached Safa',
                    ),
                  ),
                TextButton(
                  onPressed: count == 0
                      ? null
                      : () => save({'legs': count - 1}),
                  child: const Text('Undo last leg'),
                ),
                if (count > 0)
                  TextButton(
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Start a new Sa‘i count?'),
                          content: Text('Your saved count is $count of 7.'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('Keep count'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Start again'),
                            ),
                          ],
                        ),
                      );
                      if (yes == true) await save({'legs': 0});
                    },
                    child: const Text('Start again'),
                  ),
              ],
            );
          }),
        ],
      ),
    ),
  );
}

class MeetingCard extends StatelessWidget {
  final String? suggestedPlace;
  const MeetingCard({super.key, this.suggestedPlace});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Meet-up card')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SavedToolPanel('meeting', (value, save) {
            final place = value['place'] as String? ?? '';
            final when = value['when'] as String? ?? '';
            final note = value['note'] as String? ?? '';
            Future<void> edit({String? pin}) async {
              final result = await Navigator.push<Map<String, dynamic>>(
                context,
                MaterialPageRoute(
                  builder: (_) => _MeetingEditor(
                    place: pin ?? place,
                    when: when,
                    note: note,
                  ),
                ),
              );
              if (result != null) await save(result);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: const Color(0xfff1f1f1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.groups_outlined),
                      const SizedBox(height: 14),
                      Text(
                        place.isEmpty ? 'Where shall we meet?' : place,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        place.isEmpty
                            ? 'Save a landmark, a time and a detail your group can recognise.'
                            : when.isEmpty
                            ? 'Time to be agreed'
                            : when,
                      ),
                      if (note.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(note),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (suggestedPlace != null && suggestedPlace != place)
                  FilledButton.icon(
                    onPressed: () => edit(pin: suggestedPlace),
                    icon: const Icon(Icons.place_outlined),
                    label: Text('Use $suggestedPlace'),
                  ),
                if (place.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text: [
                            place,
                            when,
                            note,
                          ].where((s) => s.isNotEmpty).join('\n'),
                        ),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Meeting details copied'),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy for my group'),
                  ),
                TextButton.icon(
                  onPressed: () => edit(),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(place.isEmpty ? 'Create card' : 'Edit card'),
                ),
              ],
            );
          }),
        ],
      ),
    ),
  );
}

class _MeetingEditor extends StatefulWidget {
  final String place, when, note;
  const _MeetingEditor({
    required this.place,
    required this.when,
    required this.note,
  });
  @override
  State<_MeetingEditor> createState() => _MeetingEditorState();
}

class _MeetingEditorState extends State<_MeetingEditor> {
  late final place = TextEditingController(text: widget.place),
      when = TextEditingController(text: widget.when),
      note = TextEditingController(text: widget.note);
  @override
  void dispose() {
    place.dispose();
    when.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Meeting details')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: place,
            maxLength: 180,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Meeting place',
              hintText: 'Gate or landmark',
            ),
          ),
          TextField(
            controller: when,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'When',
              hintText: 'Friday after Asr',
            ),
          ),
          TextField(
            controller: note,
            minLines: 2,
            maxLines: 4,
            maxLength: 400,
            decoration: const InputDecoration(labelText: 'How to find us'),
          ),
          FilledButton(
            onPressed: place.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, {
                    'place': place.text.trim(),
                    'when': when.text.trim(),
                    'note': note.text.trim(),
                  }),
            child: const Text('Save meeting details'),
          ),
        ],
      ),
    ),
  );
}

class NearbyRadius extends StatelessWidget {
  final int? value;
  final ValueChanged<int?> onChanged;
  const NearbyRadius({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    children: [
      for (final (radius, title) in const <(int?, String)>[
        (null, 'Any distance'),
        (500, '500 m'),
        (1000, '1 km'),
      ])
        ChoiceChip(
          label: Text(title),
          selected: value == radius,
          onSelected: (_) => onChanged(radius),
        ),
    ],
  );
}
