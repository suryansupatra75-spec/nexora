import 'package:flutter/material.dart';

import '../theme/nexora_colors.dart';

/// NEXORA's own interlocking-N mark in flat printed-ink colors.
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
    final mark = Paint()
      ..color = NexoraColors.primary
      ..strokeWidth = w * .16
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(w * .22, h * .78)
      ..lineTo(w * .22, h * .22)
      ..lineTo(w * .78, h * .78)
      ..lineTo(w * .78, h * .22);
    canvas.drawPath(path, mark);
    canvas.drawCircle(
      Offset(w * .78, h * .22),
      w * .095,
      Paint()..color = NexoraColors.secondary,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
