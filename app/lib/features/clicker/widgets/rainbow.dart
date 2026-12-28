import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../clicker_fx.dart';

/// A rainbow that slides along as [t] goes from 0 to 1, without a seam. It glides rather than flashes.
LinearGradient slidingRainbow(double t) =>
    LinearGradient(colors: rainbowColors, tileMode: TileMode.repeated, transform: _Slide(t % 1));

class _Slide extends GradientTransform {
  const _Slide(this.t);
  final double t;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * t, 0, 0);
}

/// Rays turning slowly round [center]. [strength] fades them in and out.
void paintRays(
  Canvas canvas,
  Offset center,
  double radius, {
  required double time,
  required int count,
  double strength = 1,
  List<Color>? colors,
}) {
  final rect = Rect.fromCircle(center: center, radius: radius);
  final step = 2 * math.pi / count;
  for (var i = 0; i < count; i++) {
    final base = colors == null ? rainbowAt(i / count + time / 8) : colors[i % colors.length];
    canvas.drawArc(
      rect,
      i * step + time * 0.25,
      step * 0.55,
      true,
      Paint()
        ..shader = RadialGradient(
          colors: [
            base.withValues(alpha: 0.8 * strength),
            base.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }
}

/// Draws an emoji centred at [at], [size] tall. Laid out once and then scaled, as this happens many
/// times a frame.
void paintEmoji(Canvas canvas, String emoji, Offset at, double size, {double turn = 0}) {
  if (!_watchingFonts) {
    // On the web the emoji font arrives after the page does. Anything laid out before then is an empty
    // box, so lay it out again.
    _watchingFonts = true;
    PaintingBinding.instance.systemFonts.addListener(_emojis.clear);
  }
  final painter = _emojis[emoji] ??= TextPainter(
    text: TextSpan(text: emoji, style: const TextStyle(fontSize: 48, height: 1)),
    textDirection: TextDirection.ltr,
  )..layout();
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..scale(size / 48);
  painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
  canvas.restore();
}

final _emojis = <String, TextPainter>{};
bool _watchingFonts = false;

/// Text in moving rainbow letters.
class RainbowText extends StatelessWidget {
  const RainbowText(this.text, {super.key, required this.t, required this.style, this.textAlign});
  final String text;
  final double t;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => ShaderMask(
    shaderCallback: (bounds) => slidingRainbow(t).createShader(bounds),
    child: Text(
      text,
      textAlign: textAlign,
      style: style.copyWith(color: Colors.white),
    ),
  );
}

/// Twinkling four-pointed stars scattered over an area.
class SparklePainter extends CustomPainter {
  SparklePainter({required this.t, required this.count, required this.color});

  /// Loops from 0 to 1.
  final double t;
  final int count;

  /// Null for rainbow stars.
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(7);
    for (var i = 0; i < count; i++) {
      final at = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
      final twinkle = math.pow(math.sin(((t + r.nextDouble()) % 1) * math.pi), 2).toDouble();
      final s = (3 + 5 * r.nextDouble()) * twinkle;
      final star = Path()
        ..moveTo(at.dx, at.dy - s)
        ..quadraticBezierTo(at.dx, at.dy, at.dx + s, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + s)
        ..quadraticBezierTo(at.dx, at.dy, at.dx - s, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - s);
      canvas.drawPath(star, Paint()..color = (color ?? rainbowAt(i / count + t)).withValues(alpha: twinkle));
    }
  }

  @override
  bool shouldRepaint(SparklePainter old) => old.t != t;
}
