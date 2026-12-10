import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'duas.dart';

class TawafDua extends StatefulWidget {
  final bool atBlackStone;
  const TawafDua({super.key, required this.atBlackStone});

  @override
  State<TawafDua> createState() => _TawafDuaState();
}

class _TawafDuaState extends State<TawafDua> {
  late final dua = loadDevotions().then(
    (entries) => entries.firstWhere((entry) => entry.id == 'q-2:201'),
  );

  @override
  Widget build(BuildContext context) => Card.filled(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: widget.atBlackStone
          ? const _DuaText(
              heading: 'At the Black Stone',
              arabic: 'اللَّهُ أَكْبَرُ',
              reading: 'Allāhu akbar',
              urdu: 'اللہ سب سے بڑا ہے۔',
              source: 'Sahih al-Bukhari 1613',
            )
          : FutureBuilder<Devotion>(
              future: dua,
              builder: (context, snapshot) {
                final entry = snapshot.data;
                if (entry == null) {
                  return Text(
                    snapshot.hasError
                        ? 'The dua could not be loaded. See Duas & adhkar.'
                        : 'Loading the dua…',
                  );
                }
                return _DuaText(
                  heading: 'Yemeni Corner to the Black Stone',
                  arabic: entry.arabic,
                  reading: entry.reading,
                  urdu: entry.urdu,
                  source: 'Qur’an 2:201 · Sunan Abi Dawud 1892',
                );
              },
            ),
    ),
  );
}

class _DuaText extends StatelessWidget {
  final String heading, arabic, reading, urdu, source;
  const _DuaText({
    required this.heading,
    required this.arabic,
    required this.reading,
    required this.urdu,
    required this.source,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(heading, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      SelectableText(
        arabic,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
        style: const TextStyle(
          fontFamily: 'AmiriQuran',
          fontSize: 25,
          height: 1.8,
        ),
      ),
      SelectableText(reading, style: const TextStyle(height: 1.5)),
      const SizedBox(height: 8),
      SelectableText(
        urdu,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
        style: const TextStyle(fontSize: 17, height: 1.5),
      ),
      const SizedBox(height: 8),
      Text(source, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

class TawafPractice extends StatefulWidget {
  final Future<void> Function(String cue) play;
  const TawafPractice({super.key, required this.play});

  @override
  State<TawafPractice> createState() => _TawafPracticeState();
}

class _TawafPracticeState extends State<TawafPractice> {
  static const checkpoints = [
    'Black Stone',
    'Along the circuit',
    'Rukn al-Yamani',
    'Back at the Black Stone',
  ];
  int checkpoint = 0;

  void advance() {
    setState(() => checkpoint = (checkpoint + 1) % checkpoints.length);
    if (checkpoint == 2) widget.play('dua');
    if (checkpoint == 3) widget.play('lap');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kaaba practice')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Semantics(
              image: true,
              label:
                  'Tawaf diagram. Current point: ${checkpoints[checkpoint]}.',
              child: CustomPaint(
                size: const Size.square(220),
                painter: _PracticeDiagram(checkpoint),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            checkpoints[checkpoint],
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          if (checkpoint == 1)
            const Text(
              'Continue counterclockwise. Read your own duas and dhikr along this part of the circuit.',
            )
          else
            TawafDua(atBlackStone: checkpoint != 2),
          const SizedBox(height: 14),
          if (checkpoint == 2)
            const Text('One vibration signals the dua stretch.')
          else if (checkpoint == 3)
            const Text('Two vibrations signal a completed lap.'),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: advance,
            child: Text(checkpoint == 3 ? 'Practise again' : 'Next checkpoint'),
          ),
          OverflowBar(
            alignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () => widget.play('dua'),
                child: const Text('Test dua cue'),
              ),
              TextButton(
                onPressed: () => widget.play('lap'),
                child: const Text('Test lap cue'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class EstimatedTawafPosition extends StatelessWidget {
  final double travel;
  const EstimatedTawafPosition(this.travel, {super.key});

  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: const Text('Estimated position around the Kaaba'),
    subtitle: const Text('Relative to your confirmed start line'),
    tilePadding: EdgeInsets.zero,
    children: [
      Center(
        child: CustomPaint(
          size: const Size.square(176),
          painter: _PracticeDiagram(0, travel: travel),
        ),
      ),
    ],
  );
}

class _PracticeDiagram extends CustomPainter {
  final int checkpoint;
  final double? travel;
  _PracticeDiagram(this.checkpoint, {this.travel});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .39;
    final ring = Rect.fromCircle(center: center, radius: radius);
    const start = math.pi / 4;
    final angles = [start, start - math.pi, start - 3 * math.pi / 2, start];
    final ink = Paint()..color = const Color(0xff181818);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xffd2d2d2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    if (travel == null) {
      canvas.drawArc(
        ring,
        start + math.pi / 2,
        -math.pi / 2,
        false,
        Paint()
          ..color = const Color(0xff808080)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: radius, height: radius),
        const Radius.circular(4),
      ),
      ink,
    );
    canvas.drawLine(
      center + Offset(-radius / 2, -radius / 4),
      center + Offset(radius / 2, -radius / 4),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 4,
    );
    Offset onRing(double angle) =>
        center + Offset(math.cos(angle), math.sin(angle)) * radius;
    for (final angle in [start, if (travel == null) angles[2]]) {
      canvas.drawCircle(onRing(angle), 5, ink);
    }
    final marker = onRing(
      travel == null ? angles[checkpoint] : start - travel! * math.pi / 180,
    );
    canvas.drawCircle(marker, 11, Paint()..color = Colors.white);
    canvas.drawCircle(marker, 7, ink);
    final tip = onRing(-math.pi / 2);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx + 7, tip.dy - 6)
        ..lineTo(tip.dx - 4, tip.dy)
        ..lineTo(tip.dx + 7, tip.dy + 6),
      Paint()
        ..color = const Color(0xff555555)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _PracticeDiagram oldDelegate) =>
      oldDelegate.checkpoint != checkpoint || oldDelegate.travel != travel;
}
