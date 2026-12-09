import 'package:flutter/material.dart';

import 'guide.dart';

import 'package:flutter/services.dart';

class GuideCover extends StatelessWidget {
  final int index;
  final VoidCallback onOpen;
  const GuideCover({super.key, required this.index, required this.onOpen});

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff151515),
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(16),
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: onOpen,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/art/guide-cover.jpg',
                fit: BoxFit.cover,
                alignment: const Alignment(.5, -.2),
                excludeFromSemantics: true,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, .35, .75, 1],
                    colors: [
                      Color(0x12000000),
                      Color(0x08000000),
                      Color(0xbc000000),
                      Color(0xec000000),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 82),
                  Text(
                    'Step ${index + 1} of ${stages.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      letterSpacing: .5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    stages[index].name,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      height: 1.08,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Open guide',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_forward,
                          size: 19,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class GuideShortcut extends StatelessWidget {
  final String name;
  final IconData icon;
  final VoidCallback onTap;
  const GuideShortcut({
    super.key,
    required this.name,
    required this.icon,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xfff4f4f4),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, size: 22),
                const Icon(Icons.north_east, size: 14, color: Colors.black54),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              name,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );
}
