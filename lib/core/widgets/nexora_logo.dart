import 'package:flutter/material.dart';

import '../theme/nexora_colors.dart';

/// Original geometric N-node NEXORA brand mark.
class NexoraLogo extends StatelessWidget {
  const NexoraLogo({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _NexoraLogoPainter()),
    );
  }
}

class _NexoraLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final gradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [NexoraColors.primary, NexoraColors.secondary],
    ).createShader(rect);

    final strokePaint = Paint()
      ..shader = gradient
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final p1 = Offset(size.width * 0.22, size.height * 0.78);
    final p2 = Offset(size.width * 0.22, size.height * 0.22);
    final p3 = Offset(size.width * 0.78, size.height * 0.78);
    final p4 = Offset(size.width * 0.78, size.height * 0.22);

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy);

    canvas.drawPath(path, strokePaint);

    final nodePaint = Paint()..shader = gradient;
    final radius = size.width * 0.095;
    for (final point in [p1, p2, p3, p4]) {
      canvas.drawCircle(point, radius, nodePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
