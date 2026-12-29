import 'package:flutter/material.dart';

import '../theme/nexora_colors.dart';

/// Original geometric interlocking-N NEXORA brand mark.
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
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final radius = Radius.circular(w * 0.045);

    // Subtle vertical pillars forming the architectural N frame.
    final leftPillar = RRect.fromLTRBR(
      w * 0.17,
      h * 0.17,
      w * 0.315,
      h * 0.83,
      radius,
    );
    final rightPillar = RRect.fromLTRBR(
      w * 0.685,
      h * 0.17,
      w * 0.83,
      h * 0.83,
      radius,
    );

    final leftPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [NexoraColors.primaryHover, NexoraColors.primary],
      ).createShader(rect);

    final rightPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [NexoraColors.primary, NexoraColors.secondary],
      ).createShader(rect);

    canvas.drawRRect(leftPillar, leftPaint);
    canvas.drawRRect(rightPillar, rightPaint);

    // Interlocking diagonal network bridge connecting both pillars.
    final bridgePath = Path()
      ..moveTo(w * 0.195, h * 0.18)
      ..lineTo(w * 0.335, h * 0.18)
      ..lineTo(w * 0.805, h * 0.82)
      ..lineTo(w * 0.665, h * 0.82)
      ..close();

    final bridgePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          NexoraColors.accent,
          NexoraColors.primary,
          NexoraColors.secondary,
        ],
        stops: [0.0, 0.55, 1.0],
      ).createShader(rect);

    canvas.drawPath(bridgePath, bridgePaint);

    // Single subtle node highlight at the upper-right pillar terminal.
    final nodePaint = Paint()..color = Colors.white.withOpacity(0.88);
    canvas.drawCircle(
      Offset(w * 0.7575, h * 0.245),
      w * 0.042,
      nodePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
