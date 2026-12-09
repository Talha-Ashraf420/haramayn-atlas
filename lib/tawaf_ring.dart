import 'dart:math' as math;

import 'package:flutter/material.dart';

class TawafRing extends StatelessWidget {
  final int laps;
  const TawafRing(this.laps, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xff191919),
      borderRadius: BorderRadius.circular(22),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        const caption = Text(
          'Completed circuits',
          style: TextStyle(color: Color(0xffdadada)),
        );
        final count = Text(
          '$laps / 7',
          style: const TextStyle(
            fontSize: 42,
            fontWeight: FontWeight.w500,
            height: 1.06,
            color: Colors.white,
          ),
        );
        final graphic = ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: laps.toDouble(), end: laps.toDouble()),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 900),
            curve: Curves.easeInOutCubic,
            builder: (_, value, _) =>
                CustomPaint(size: const Size(136, 136), painter: _Orbit(value)),
          ),
        );
        if (box.maxWidth < 260 ||
            MediaQuery.textScalerOf(context).scale(16) > 24) {
          return Column(children: [graphic, count, caption]);
        }
        return Row(
          children: [
            graphic,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [count, const SizedBox(height: 4), caption],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Orbit extends CustomPainter {
  final double laps;
  _Orbit(this.laps);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide * .4;
    const highlight = Color(0xffffffff);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = const Color(0xff646464);
    canvas.drawCircle(c, r, line);
    canvas.drawCircle(c, r - 8, line..color = const Color(0xff404040));
    final start = -math.pi / 2, sweep = -2 * math.pi * laps / 7;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start,
      sweep,
      false,
      line
        ..color = highlight
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    final fill = Paint();
    for (int i = 0; i < 7; i++) {
      final a = start - i * 2 * math.pi / 7;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * r,
        2.6,
        fill..color = i <= laps ? highlight : const Color(0xff858585),
      );
    }
    final a = start + sweep;
    canvas.drawCircle(
      c + Offset(math.cos(a), math.sin(a)) * r,
      4.7,
      fill..color = const Color(0xffffffff),
    );
    canvas.translate(c.dx, c.dy);
    void face(List<Offset> points, Color color) {
      canvas.drawPath(Path()..addPolygon(points, true), fill..color = color);
    }

    face(const [
      Offset(-20, -13),
      Offset(2, -21),
      Offset(21, -13),
      Offset(0, -5),
    ], const Color(0xff929292));
    face(const [
      Offset(-20, -13),
      Offset(0, -5),
      Offset(0, 20),
      Offset(-20, 12),
    ], const Color(0xff555555));
    face(const [
      Offset(0, -5),
      Offset(21, -13),
      Offset(21, 12),
      Offset(0, 20),
    ], const Color(0xff353535));
    face(const [
      Offset(-20, -8),
      Offset(0, 0),
      Offset(21, -8),
      Offset(21, -5),
      Offset(0, 3),
      Offset(-20, -5),
    ], highlight);
  }

  @override
  bool shouldRepaint(_Orbit old) => old.laps != laps;
}
