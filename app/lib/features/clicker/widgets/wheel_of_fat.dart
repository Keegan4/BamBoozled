import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/colors.dart';
import '../../../core/theme/panda_theme.dart';
import '../../../domain/clicker/clicker_defs.dart';
import '../clicker_fx.dart';
import '../clicker_game.dart';
import 'rainbow.dart';

/// The prize wheel. It starts turning by itself and closes once it has stopped.
class WheelOfFat extends StatefulWidget {
  const WheelOfFat({super.key, required this.game});
  final ClickerGame game;

  static const spin = Duration(milliseconds: 3000);
  static const pause = Duration(milliseconds: 700);

  @override
  State<WheelOfFat> createState() => _WheelOfFatState();
}

class _WheelOfFatState extends State<WheelOfFat> with SingleTickerProviderStateMixin {
  late final List<WheelPrize> _prizes = widget.game.engine.wheelPrizes;
  late final WheelPrize _prize = widget.game.engine.wheelPrize!;
  late final _turn = AnimationController(vsync: this, duration: WheelOfFat.spin + WheelOfFat.pause)
    ..forward()
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.game.closeWheel();
    });

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'The Wheel of Fat is spinning',
    child: ColoredBox(
      color: const Color(0xE6120E1A),
      child: LayoutBuilder(
        builder: (context, box) {
          final side = math.min(380.0, math.min(box.maxWidth - 32, box.maxHeight - 140));
          return AnimatedBuilder(
            animation: _turn,
            builder: (context, _) {
              final total = WheelOfFat.spin + WheelOfFat.pause;
              final t = (_turn.value * total.inMicroseconds / WheelOfFat.spin.inMicroseconds).clamp(0.0, 1.0);
              final landed = t >= 1;
              final spun = widget.game.fx.still ? 1.0 : Curves.easeOutQuart.transform(t);
              final slice = 2 * math.pi / _prizes.length;
              // Slices start at the top, where the pointer is; stop with the prize's middle under it.
              final stop = -(_prizes.indexOf(_prize) + 0.5) * slice;
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RainbowText(
                    landed ? '${_prize.label}!' : 'WHEEL OF FAT',
                    t: _turn.value * 2,
                    textAlign: TextAlign.center,
                    style: PandaText.display.copyWith(fontSize: 38, height: 1.2),
                  ),
                  const SizedBox(height: 12),
                  SizedBox.square(
                    dimension: math.max(0, side),
                    child: CustomPaint(painter: _WheelPainter(_prizes, stop - 6 * 2 * math.pi * (1 - spun))),
                  ),
                ],
              );
            },
          );
        },
      ),
    ),
  );
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.prizes, this.angle);
  final List<WheelPrize> prizes;
  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 10;
    final rect = Rect.fromCircle(center: c, radius: r);
    final slice = 2 * math.pi / prizes.length;
    canvas.drawCircle(c, r + 8, Paint()..color = Colors.white);
    for (final (i, p) in prizes.indexed) {
      final from = angle - math.pi / 2 + i * slice;
      canvas.drawArc(rect, from, slice, true, Paint()..color = rainbowAt(i / prizes.length));
      canvas.drawArc(
        rect,
        from,
        slice,
        true,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white,
      );
      final mid = from + slice / 2;
      paintEmoji(
        canvas,
        p.emoji,
        c + Offset(math.cos(mid), math.sin(mid)) * r * 0.66,
        r * 0.3,
        turn: mid + math.pi / 2,
      );
    }
    canvas
      ..drawCircle(c, r * 0.16, Paint()..color = Colors.white)
      ..drawCircle(c, r * 0.11, Paint()..color = PandaColors.ink)
      ..drawPath(
        Path()
          ..moveTo(c.dx, 34)
          ..lineTo(c.dx - 16, 0)
          ..lineTo(c.dx + 16, 0)
          ..close(),
        Paint()..color = PandaColors.ink,
      );
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.angle != angle;
}
