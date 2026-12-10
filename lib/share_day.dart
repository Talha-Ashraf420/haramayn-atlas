import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pilgrim_tools.dart';
import 'trip_plan.dart';

class ShareDay extends StatefulWidget {
  final TripPlan trip;
  final int day;
  const ShareDay({super.key, required this.trip, required this.day});
  @override
  State<ShareDay> createState() => _ShareDayState();
}

class _ShareDayState extends State<ShareDay> {
  static const channel = MethodChannel('umrah/journey');
  late final TextEditingController draft;
  bool initialized = false, sharing = false, meetingBusy = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    final d = widget.trip.days[widget.day];
    final date = MaterialLocalizations.of(context)
        .formatFullDate(widget.trip.dateFor(widget.day));
    draft = TextEditingController(
      text: [
        'Umrah · Day ${widget.day} · ${d.city}',
        date,
        '',
        for (final item in d.items)
          if (item.slot.isEmpty || item.slot == 'Any time')
            '• ${item.title}'
          else
            '• ${item.slot} — ${item.title}',
      ].join('\n').trimRight(),
    );
  }

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  void notify(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<Map<String, dynamic>> readMeeting() async {
    final raw = await channel.invokeMethod<String>(
      'readPilgrimTool',
      'meeting',
    );
    return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> insertMeeting() async {
    if (meetingBusy) return;
    setState(() => meetingBusy = true);
    try {
      var data = await readMeeting();
      if (!mounted) return;
      if ((data['place'] as String? ?? '').trim().isEmpty) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => const MeetingCard()),
        );
        if (!mounted) return;
        data = await readMeeting();
      }
      if (!mounted || (data['place'] as String? ?? '').trim().isEmpty) return;
      final block = [
        'Meet at ${data['place']}',
        for (final key in ['when', 'note'])
          if ((data[key] as String? ?? '').trim().isNotEmpty) data[key],
      ].join('\n');
      if (draft.text.contains(block)) {
        notify('Meeting details are already in the message.');
        return;
      }
      final updated = [
        if (draft.text.trim().isNotEmpty) draft.text.trimRight(),
        block,
      ].join('\n\n');
      draft.value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(offset: updated.length),
      );
    } catch (_) {
      notify(
        'Could not load the meet-up card. You can type the details in the message.',
      );
    } finally {
      if (mounted) setState(() => meetingBusy = false);
    }
  }

  Future<void> send(bool copy) async {
    final message = draft.text.trim();
    if (sharing || message.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => sharing = true);
    try {
      if (copy) {
        await Clipboard.setData(ClipboardData(text: message));
        notify('Day plan copied.');
      } else {
        await channel.invokeMethod<void>('shareDayPlan', message);
      }
    } catch (_) {
      notify(
        copy
            ? 'Could not copy the message.'
            : 'Sharing is unavailable. Use Copy message instead.',
      );
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Share day plan')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          const Text(
            'Review the message your family will receive. Changes here only affect this copy.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: draft,
            minLines: 5,
            maxLines: 12,
            decoration: const InputDecoration(
              labelText: 'Family message',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: meetingBusy ? null : insertMeeting,
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Add meeting details'),
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: draft,
            builder: (context, v, _) {
              final enabled =
                  !sharing && !meetingBusy && v.text.trim().isNotEmpty;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: enabled ? () => send(false) : null,
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Choose sharing app'),
                  ),
                  TextButton.icon(
                    onPressed: enabled ? () => send(true) : null,
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy message'),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
