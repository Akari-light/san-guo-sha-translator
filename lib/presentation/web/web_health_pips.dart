import 'package:flutter/material.dart';

import 'web_language.dart';

/// A reference display for the card's printed HP.
class WebHealthPips extends StatelessWidget {
  const WebHealthPips(this.health, {super.key});

  final int health;

  @override
  Widget build(BuildContext context) {
    if (health <= 0) return const SizedBox.shrink();

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ExcludeSemantics(
          child: Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              for (var index = 0; index < health; index++)
                CustomPaint(
                  size: const Size.square(17),
                  painter: _HealthPipPainter(_stone(index)),
                ),
            ],
          ),
        ),
        Text(
          context.chinese ? '$health 点体力' : '$health HP',
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    );
  }

  Color _stone(int index) {
    if (index == health - 1) return const Color(0xffc7845e);
    if (index < (health * .4).floor()) return const Color(0xff82a94f);
    return const Color(0xffd7b951);
  }
}

class _HealthPipPainter extends CustomPainter {
  const _HealthPipPainter(this.stone);

  final Color stone;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);

    final jade = Path()
      ..moveTo(4.6, 18.6)
      ..quadraticBezierTo(10.4, 17.9, 9.2, 13.7)
      ..cubicTo(3.5, 13.1, 3.1, 7.1, 7.7, 4.4)
      ..cubicTo(12.5, 1.4, 18.8, 4.1, 20, 9.4)
      ..cubicTo(21.5, 15.8, 16.2, 21, 10.3, 21)
      ..quadraticBezierTo(6.8, 21.2, 4.6, 18.6)
      ..close();

    final edge = Color.lerp(stone, const Color(0xff141b10), .57)!;
    final glaze = Color.lerp(stone, const Color(0xffffefd0), .74)!;
    canvas.drawPath(
      jade,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [glaze, stone, edge],
          stops: const [0, .54, 1],
        ).createShader(const Rect.fromLTWH(4, 3, 16, 18)),
    );
    canvas.drawPath(
      jade,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..color = edge,
    );
    final slash = Path()
      ..moveTo(10.8, 8.5)
      ..quadraticBezierTo(15.6, 9.6, 13.1, 16.4);
    canvas.drawPath(
      slash,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.4
        ..color = glaze,
    );
    canvas.drawCircle(const Offset(8.6, 8.3), 1.35, Paint()..color = edge);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HealthPipPainter oldDelegate) => stone != oldDelegate.stone;
}
