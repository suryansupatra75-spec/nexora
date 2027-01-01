import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';

/// The onboarding illustration is decorative artwork, not a representation
/// of live nearby members. The fallback keeps the page usable without assets.
class EditorialHero extends StatelessWidget {
  const EditorialHero({
    super.key,
    this.height = 230,
    this.asset = 'assets/images/nexora_editorial_hero.jpg',
    this.alignment = Alignment.center,
  });

  final String asset;
  final double height;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: NexoraColors.textPrimary, width: 1.4),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        alignment: alignment,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => const CustomPaint(
          painter: _HeroFallbackPainter(),
          child: Center(
            child: Icon(
              Icons.people_alt_rounded,
              size: 72,
              color: NexoraColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroFallbackPainter extends CustomPainter {
  const _HeroFallbackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = NexoraColors.accent,
    );
    final fill = Paint()..color = NexoraColors.primary;
    canvas.drawCircle(
      Offset(size.width * .1, size.height * .1),
      size.shortestSide * .42,
      fill,
    );
    canvas.drawCircle(
      Offset(size.width * .91, size.height * .85),
      size.shortestSide * .43,
      fill..color = NexoraColors.secondary,
    );
    final line = Paint()
      ..color = NexoraColors.textPrimary
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final center = size.center(Offset.zero);
    canvas.drawCircle(center, size.shortestSide * .35, line);
    canvas.drawCircle(center, size.shortestSide * .46, line);
    canvas.drawLine(
      Offset(size.width * .1, size.height * .87),
      Offset(size.width * .9, size.height * .13),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant _HeroFallbackPainter oldDelegate) => false;
}
