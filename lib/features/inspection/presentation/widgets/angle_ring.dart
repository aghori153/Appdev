import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A ring of [total] ticks, one per spin photo: taken ones filled, the next
/// one highlighted. Shows the inspector how far round the car they are.
class AngleRing extends StatelessWidget {
  const AngleRing({
    super.key,
    required this.taken,
    required this.total,
    this.size = 88,
    this.color,
  });

  final int taken;
  final int total;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.primary;
    return Semantics(
      label: '$taken of $total photos taken',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _AngleRingPainter(
            taken: taken,
            total: total,
            done: accent,
            next: Colors.white,
            todo: Colors.white.withValues(alpha: 0.28),
          ),
          // The label above already says it; don't read "7/36" as well.
          child: ExcludeSemantics(
            child: Center(
              child: Text(
                '$taken/$total',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: size * 0.17,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AngleRingPainter extends CustomPainter {
  const _AngleRingPainter({
    required this.taken,
    required this.total,
    required this.done,
    required this.next,
    required this.todo,
  });

  final int taken;
  final int total;
  final Color done;
  final Color next;
  final Color todo;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final centre = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2, outer * 0.07);

    for (var i = 0; i < total; i++) {
      // Tick 0 at the top, going clockwise like the walk round the car.
      final angle = -math.pi / 2 + i * 2 * math.pi / total;
      final isNext = i == taken;
      final inner = outer * (isNext ? 0.62 : 0.72);
      final direction = Offset(math.cos(angle), math.sin(angle));
      paint.color = i < taken ? done : (isNext ? next : todo);
      canvas.drawLine(
        centre + direction * inner,
        centre + direction * (outer - paint.strokeWidth / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_AngleRingPainter old) =>
      old.taken != taken ||
      old.total != total ||
      old.done != done ||
      old.next != next ||
      old.todo != todo;
}
