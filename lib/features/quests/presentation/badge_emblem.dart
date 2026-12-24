import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../domain/gamification.dart';

/// A badge emblem, one shape per family (D-103), drawn in a 64-unit box.
class BadgeEmblem extends StatelessWidget {
  const BadgeEmblem({super.key, required this.badge, required this.earned, this.size = 68});
  final BadgeDef badge;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _EmblemPainter(badge.family, badge.mark, earned, MediaQuery.textScalerOf(context)),
    ),
  );
}

class _Shape {
  const _Shape(this.path, this.textY, [this.ribbons = const []]);
  final Path path;
  final double textY;
  final List<Path> ribbons;
}

Path _poly(List<double> xy) {
  final p = Path()..moveTo(xy[0], xy[1]);
  for (var i = 2; i < xy.length; i += 2) {
    p.lineTo(xy[i], xy[i + 1]);
  }
  return p..close();
}

_Shape _shape(BadgeFamily f) => switch (f) {
  BadgeFamily.consistency => _Shape(
    Path()
      ..moveTo(32, 2)
      ..cubicTo(38, 13, 53, 21, 53, 39)
      ..cubicTo(53, 52, 44, 62, 32, 62)
      ..cubicTo(20, 62, 11, 52, 11, 39)
      ..cubicTo(11, 28, 18, 21, 21, 13)
      ..cubicTo(24, 19, 27, 22, 30, 22)
      ..cubicTo(30, 15, 30, 8, 32, 2)
      ..close(),
    44,
  ),
  BadgeFamily.workouts => _Shape(_poly([32, 3, 57, 17.5, 57, 46.5, 32, 61, 7, 46.5, 7, 17.5]), 32),
  BadgeFamily.strength => _Shape(
    Path()
      ..moveTo(32, 3)
      ..lineTo(56, 11)
      ..lineTo(56, 30)
      ..cubicTo(56, 46, 45, 56, 32, 62)
      ..cubicTo(19, 56, 8, 46, 8, 30)
      ..lineTo(8, 11)
      ..close(),
    32,
  ),
  BadgeFamily.running => _Shape(Path()..addOval(Rect.fromCircle(center: const Offset(32, 37), radius: 24)), 37, [
    _poly([18, 2, 28, 2, 33, 13, 23, 13]),
    _poly([46, 2, 36, 2, 31, 13, 41, 13]),
  ]),
  BadgeFamily.weeks => _Shape(
    _poly([
      for (var i = 0; i < 28; i++) ...[
        32 + (i.isOdd ? 25 : 29.5) * math.cos(2 * math.pi * i / 28 - math.pi / 2),
        34 + (i.isOdd ? 25 : 29.5) * math.sin(2 * math.pi * i / 28 - math.pi / 2),
      ],
    ]),
    34,
  ),
  BadgeFamily.quests => _Shape(_poly([10, 3, 54, 3, 54, 58, 32, 47, 10, 58]), 26),
};

class _EmblemPainter extends CustomPainter {
  _EmblemPainter(this.family, this.mark, this.earned, this.scaler);
  final BadgeFamily family;
  final String mark;
  final bool earned;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64);
    final s = _shape(family);
    final ribbon = Paint()..color = earned ? Q.lavender : Q.track;
    for (final r in s.ribbons) {
      canvas.drawPath(r, ribbon);
    }
    final fill = Paint();
    if (earned) {
      fill.shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Q.purple, Q.raised],
      ).createShader(const Rect.fromLTWH(0, 0, 64, 64));
    } else {
      fill.color = Q.card;
    }
    canvas.drawPath(s.path, fill);
    canvas.drawPath(
      s.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = earned ? Q.lavender : Q.track,
    );
    // Inner outline at 80% for depth.
    final c = Offset(32, s.textY);
    final inner = s.path.transform(
      (Matrix4.identity()
            ..translateByDouble(c.dx, c.dy, 0, 1)
            ..scaleByDouble(0.8, 0.8, 1, 1)
            ..translateByDouble(-c.dx, -c.dy, 0, 1))
          .storage,
    );
    canvas.drawPath(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = earned ? Q.white25 : Q.white8,
    );

    // The mark: shrinks to fit about 40 units even at large font sizes.
    final base = mark.length > 3 ? 13.5 : 17.0;
    final tp = TextPainter(
      text: TextSpan(
        text: mark,
        style: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontWeight: FontWeight.w700,
          fontSize: base,
          letterSpacing: -0.3,
          color: earned ? Colors.white : Q.placeholder,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler.clamp(maxScaleFactor: 1.3),
    )..layout();
    final k = tp.width > 40 ? 40 / tp.width : 1.0;
    canvas.translate(32, s.textY);
    canvas.scale(k);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EmblemPainter o) =>
      o.family != family || o.mark != mark || o.earned != earned || o.scaler != scaler;
}
