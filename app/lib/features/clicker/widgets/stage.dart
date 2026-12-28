import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/colors.dart';
import '../../../core/theme/panda_theme.dart';
import '../../../core/widgets/panda_mascot.dart';
import '../../../domain/clicker/big_number.dart';
import '../../../domain/clicker/clicker_defs.dart';
import '../clicker_fx.dart';
import '../clicker_game.dart';
import 'clicker_bar.dart';
import 'rainbow.dart';

/// The play area: the big button with the panda on it, and everything that flies around it.
class ClickerStage extends StatelessWidget {
  const ClickerStage({super.key, required this.game});
  final ClickerGame game;

  static const _popUp = 104.0;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.space && event.logicalKey != LogicalKeyboardKey.enter) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) game.press();
    if (event is KeyUpEvent) game.release();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      final layout = StageLayout(size);
      game.stage = Rect.fromLTRB(
        -layout.center.dx / layout.radius,
        -layout.center.dy / layout.radius,
        (size.width - layout.center.dx) / layout.radius,
        (size.height - layout.center.dy) / layout.radius,
      );
      final e = game.engine;
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: CustomPaint(painter: StagePainter(game, context.panda, layout))),
            // The button itself. It reacts on touch-down, and to every finger, so fast tapping counts.
            Positioned.fromRect(
              rect: Rect.fromCircle(center: layout.center, radius: layout.radius * 1.2),
              child: Focus(
                autofocus: true,
                onKeyEvent: _onKey,
                child: Semantics(
                  button: true,
                  label: 'Fat Clicker. Tap the panda',
                  onTap: () {
                    game
                      ..press()
                      ..release();
                  },
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Listener(
                      key: const ValueKey('fat-button'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (_) => game.press(),
                      onPointerUp: (_) => game.release(),
                      onPointerCancel: (_) => game.release(),
                    ),
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: game.frame,
              builder: (context, _) => Stack(
                children: [
                  // Over the play area rather than above it, so nothing moves under a tapping finger.
                  if (e.frenzied)
                    Positioned(
                      left: 12,
                      right: 12,
                      top: 8,
                      child: IgnorePointer(
                        child: ClickerBar(
                          label: 'FATTIE TIME ×${formatFats(e.frenzyMultiplier)}',
                          value: e.frenzyLeft / e.frenzyLength,
                          gradient: slidingRainbow(game.fx.still ? 0 : game.fx.time / 3),
                        ),
                      ),
                    ),
                  for (final s in e.snacks)
                    if (s.y > -0.05)
                      Positioned(
                        key: ValueKey('snack-${s.id}'),
                        left: s.x * (size.width - 60),
                        top: s.y * size.height,
                        child: _Snack(emoji: s.emoji, onTap: () => game.act((e) => e.catchSnack(s.id))),
                      ),
                  if (e.wheelWaiting)
                    Positioned(
                      left: 12,
                      top: size.height * 0.3,
                      child: _WheelButton(time: game.fx.time, still: game.fx.still, onTap: game.openWheel),
                    ),
                  for (final b in e.frenzyButtons)
                    Positioned(
                      key: ValueKey('frenzy-${b.id}'),
                      left: b.x * (size.width - _popUp),
                      top: b.y * math.max(0, size.height - _popUp - layout.shelf),
                      child: _FrenzyButton(
                        size: _popUp,
                        time: game.fx.time,
                        still: game.fx.still,
                        left: b.left,
                        onTap: () => game.act((e) => e.pressFrenzy(b.id)),
                      ),
                    ),
                  if (game.fx.announcement case final a?)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: e.frenzied ? 42 : 8,
                      child: _AnnouncementText(a, time: game.fx.time, still: game.fx.still),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Where things go in a play area of a given size.
class StageLayout {
  StageLayout(this.size)
    : shelf = math.min(72, size.height * 0.16),
      radius = math.min(size.width * 0.3, size.height * 0.29);
  final Size size;

  /// Height of the row of helpers along the bottom.
  final double shelf;
  final double radius;
  Offset get center => Offset(size.width / 2, (size.height - shelf) * 0.55);
}

class _FrenzyButton extends StatelessWidget {
  const _FrenzyButton({
    required this.size,
    required this.time,
    required this.still,
    required this.left,
    required this.onTap,
  });
  final double size, time, left;
  final bool still;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Pops in, pulses gently, and shrinks as its time runs out.
    final pulse = still ? 1.0 : 1 + 0.06 * math.sin(time * 6);
    final scale = pulse * (left < 2 ? 0.6 + 0.2 * left : 1);
    return Semantics(
      button: true,
      label: 'Fattie time! Start a frenzy',
      excludeSemantics: true,
      onTap: onTap,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onTap(),
        child: Transform.scale(
          scale: scale,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(colors: rainbowColors, transform: GradientRotation(still ? 0 : time * 1.5)),
              boxShadow: [
                BoxShadow(color: rainbowAt(time / 4).withValues(alpha: 0.7), blurRadius: 24, spreadRadius: 4),
              ],
            ),
            child: Container(
              width: size - 16,
              height: size - 16,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: PandaColors.ink),
              child: const Text(
                'FATTIE\nTIME!',
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 18,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Snack extends StatelessWidget {
  const _Snack({required this.emoji, required this.onTap});
  final String emoji;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Falling snack',
    excludeSemantics: true,
    onTap: onTap,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: SizedBox.square(dimension: 60, child: CustomPaint(painter: _EmojiPainter(emoji, 40))),
    ),
  );
}

class _WheelButton extends StatelessWidget {
  const _WheelButton({required this.time, required this.still, required this.onTap});
  final double time;
  final bool still;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Spin the Wheel of Fat',
    child: Material(
      color: const Color(0xFFFFE066),
      shape: const CircleBorder(),
      elevation: 6,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: 68,
          child: Transform.rotate(
            angle: still ? 0 : 0.15 * math.sin(time * 5),
            child: const CustomPaint(painter: _EmojiPainter('🎡', 40)),
          ),
        ),
      ),
    ),
  );
}

class _EmojiPainter extends CustomPainter {
  const _EmojiPainter(this.emoji, this.size);
  final String emoji;
  final double size;

  @override
  void paint(Canvas canvas, Size area) => paintEmoji(canvas, emoji, area.center(Offset.zero), size);

  @override
  bool shouldRepaint(_EmojiPainter old) => old.emoji != emoji;
}

class _AnnouncementText extends StatelessWidget {
  const _AnnouncementText(this.announcement, {required this.time, required this.still});
  final Announcement announcement;
  final double time;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final a = announcement;
    final inT = still ? 1.0 : Curves.easeOutBack.transform((a.age / 0.3).clamp(0, 1));
    final out = ((Announcement.life - a.age) / 0.3).clamp(0.0, 1.0);
    const shadows = [Shadow(color: Color(0xCC000000), blurRadius: 10), Shadow(color: Color(0xCC000000), blurRadius: 3)];
    final style = PandaText.display.copyWith(fontSize: 34, height: 1.1);
    return IgnorePointer(
      child: Opacity(
        opacity: out,
        child: Transform.scale(
          scale: 0.5 + 0.5 * inT,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                decoration: BoxDecoration(
                  color: PandaColors.ink.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    if (a.color == null)
                      RainbowText(a.title, t: time / 2, textAlign: TextAlign.center, style: style)
                    else
                      Text(
                        a.title,
                        textAlign: TextAlign.center,
                        style: style.copyWith(color: Color.lerp(a.color, Colors.white, 0.25), shadows: shadows),
                      ),
                    if (a.detail != null) Text(a.detail!, style: PandaText.heading.copyWith(color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws the whole play area, every frame.
class StagePainter extends CustomPainter {
  StagePainter(this.game, this.palette, this.layout) : super(repaint: game.frame);
  final ClickerGame game;
  final PandaPalette palette;
  final StageLayout layout;

  @override
  void paint(Canvas canvas, Size size) {
    final fx = game.fx;
    final e = game.engine;
    final s = game.state;
    final c = layout.center;
    final r = layout.radius;
    final time = fx.still ? 0.0 : fx.time;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(0, c.dy / size.height * 2 - 1),
          radius: 0.9,
          colors: e.frenzied ? [const Color(0xFF3A2A5C), const Color(0xFF15101F)] : [palette.bambooTint, palette.rice],
        ).createShader(Offset.zero & size),
    );
    if (e.frenzied) {
      // Extra Spicy adds more rays.
      final rays = 10 + 2 * (s.upgrades[Upgrade.extraSpicy]?.level ?? 0) + 4 * (e.frenzyStacks - 1);
      paintRays(canvas, c, size.longestSide, time: time, count: math.min(40, rays));
    }

    canvas.save();
    if (fx.shake > 0) {
      canvas.translate(math.sin(fx.time * 47) * 6 * fx.shake, math.cos(fx.time * 39) * 6 * fx.shake);
    }

    for (final w in fx.waves) {
      final p = w.age / Wave.life;
      canvas.drawCircle(
        c,
        r * (1 + 2.4 * Curves.easeOut.transform(p)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * w.width * (1 - p)
          ..color = (w.color ?? rainbowAt(p + fx.time / 3)).withValues(alpha: 1 - p),
      );
    }

    _paintButton(canvas, c, r, fx.squash, e.frenzied, time);
    if (s.has(Upgrade.nonstopNagging)) _paintCombo(canvas, c, r, e.comboFill, time);
    _paintPanda(canvas, c, r, time);
    _paintOrbit(canvas, c, r, time);
    canvas.restore();

    _paintShelf(canvas, size, time);

    for (final p in fx.confetti) {
      final at = c + Offset(p.x, p.y) * r;
      final side = r * 0.07 * (1 - p.age / p.life);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(p.age * 9)
        ..drawRect(Rect.fromCenter(center: Offset.zero, width: side, height: side), Paint()..color = p.color)
        ..restore();
    }
    for (final w in fx.words) {
      _paintWord(canvas, w, c, r, size);
    }
  }

  void _paintButton(Canvas canvas, Offset c, double r, double squash, bool frenzied, double time) {
    final press = r * 0.09 * squash;
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(0, r * 0.2), width: r * 2.15, height: r * 2.05),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08),
    );
    canvas.drawCircle(c + Offset(0, r * 0.13), r, Paint()..color = const Color(0xFFC04A78));
    final top = c + Offset(0, press);
    final rect = Rect.fromCircle(center: top, radius: r);
    canvas.drawCircle(
      top,
      r,
      Paint()
        ..shader = frenzied
            ? SweepGradient(colors: rainbowColors, transform: GradientRotation(time)).createShader(rect)
            : const RadialGradient(
                center: Alignment(-0.3, -0.5),
                colors: [Color(0xFFFFA9C6), Color(0xFFF27BA5)],
              ).createShader(rect),
    );
    canvas.drawCircle(
      top,
      r * 0.93,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.025
        ..color = Colors.white.withValues(alpha: 0.7),
    );
    _paintName(canvas, top, r);
  }

  static final _letters = <(String, double), TextPainter>{};

  /// FAT CLICKER, curved along the bottom of the button.
  void _paintName(Canvas canvas, Offset c, double r) {
    const name = 'FAT CLICKER';
    const each = 0.098; // radians a letter
    for (var i = 0; i < name.length; i++) {
      final letter = _letters[(name[i], r)] ??= TextPainter(
        text: TextSpan(
          text: name[i],
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: r * 0.13,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            shadows: const [Shadow(color: Color(0x99501030), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(((name.length - 1) / 2 - i) * each)
        ..translate(0, r * 0.835);
      letter.paint(canvas, Offset(-letter.width / 2, -letter.height / 2));
      canvas.restore();
    }
  }

  void _paintCombo(Canvas canvas, Offset c, double r, double fill, double time) {
    final rect = Rect.fromCircle(center: c, radius: r * 1.12);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.07;
    canvas.drawArc(rect, 0, 2 * math.pi, false, track..color = palette.line.withValues(alpha: 0.6));
    if (fill <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * fill,
      false,
      track
        ..color = Colors.white
        ..shader =
            (fill >= 1
                    ? SweepGradient(colors: rainbowColors, transform: GradientRotation(time * 2))
                    : const SweepGradient(colors: [Color(0xFFFFE066), Color(0xFFFF8A3D), Color(0xFFFFE066)]))
                .createShader(rect),
    );
  }

  /// The panda: the same head as the app's mascot, on a body that gets rounder with every level.
  void _paintPanda(Canvas canvas, Offset c, double r, double time) {
    final fx = game.fx;
    final f = PandaSize.fatness(game.state.level);
    final squash = fx.squash;
    final breathe = 0.015 * math.sin(time * 2.2);
    // The belly ripples after a tap.
    final wobble = fx.still ? 0.0 : 0.05 * squash * math.sin(fx.time * 38);
    canvas
      ..save()
      ..translate(c.dx, c.dy + r * 0.62)
      ..scale(r * (1 + 0.16 * squash + breathe), r * (1 - 0.2 * squash - breathe));

    final ink = Paint()..color = PandaColors.ink;
    final white = Paint()..color = PandaColors.surface;
    final outline = Paint()
      ..color = PandaColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.035;

    final w = 0.5 + 0.66 * f + wobble; // half the body's width
    final h = 0.42 + 0.24 * f - wobble / 2; // half its height
    final middle = Offset(0, -h);

    // Feet, arms, body, belly.
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(side * w * 0.6, 0), width: 0.34 + 0.12 * f, height: 0.24), ink);
    }
    final body = Rect.fromCenter(center: middle, width: 2 * w, height: 2 * h);
    canvas
      ..drawOval(body, white)
      ..drawOval(body, outline)
      ..drawOval(
        Rect.fromCenter(center: middle + Offset(0, h * 0.18), width: w * 1.35, height: h * 1.3),
        Paint()..color = const Color(0xFFF6EFE2),
      )
      ..drawCircle(middle + Offset(0, h * 0.4), 0.028, ink);
    for (final side in [-1.0, 1.0]) {
      canvas
        ..save()
        ..translate(side * w * 0.88, -h * 1.15)
        ..rotate(side * (-0.5 - 0.35 * f - 0.5 * squash))
        ..drawOval(Rect.fromCenter(center: const Offset(0, 0.1), width: 0.23 + 0.06 * f, height: 0.46), ink)
        ..restore();
    }

    // Head: 64 units across in the mascot's drawing. Chins stack up below it as it gets fatter.
    final head = 0.98 + 0.12 * f;
    final headY = -2 * h - head * 0.32;
    final chins = (f * 4).floor();
    for (var i = chins; i > 0; i--) {
      final chin = Rect.fromCenter(
        center: Offset(0, headY + head * (0.27 + 0.05 * i)),
        width: head * (0.62 + 0.1 * i),
        height: head * 0.34,
      );
      canvas
        ..drawOval(chin, white)
        ..drawArc(chin, 0.15 * math.pi, 0.7 * math.pi, false, outline);
    }
    canvas
      ..save()
      ..translate(-head / 2 * (1 + 0.2 * f), headY - head / 2)
      ..scale(head / 64 * (1 + 0.2 * f), head / 64);
    paintPandaHead(canvas, sleeping: fx.asleep, shouting: squash > 0.35 || game.engine.frenzied);
    canvas
      ..restore()
      ..restore();
  }

  void _paintOrbit(Canvas canvas, Offset c, double r, double time) {
    final n = game.engine.orbiters;
    const food = ['🍩', '🍪', '🍓', '🧁', '🍟', '🍗'];
    for (var i = 0; i < n; i++) {
      // Two rings once there are many, turning opposite ways.
      final outer = i >= 12;
      final inRing = outer ? n - 12 : math.min(n, 12);
      final angle = 2 * math.pi * (outer ? i - 12 : i) / inRing + (outer ? -time : time) * 0.9;
      final reach = r * (outer ? 1.52 : 1.3);
      paintEmoji(
        canvas,
        food[i % food.length],
        c + Offset(math.cos(angle), math.sin(angle) * 0.92) * reach,
        r * 0.24,
        turn: angle,
      );
    }
  }

  static const _tiers = [Color(0xFFCFC8B8), Color(0xFFCD8E5B), Color(0xFFB9C4CE), Color(0xFFF5C542)];

  /// The helpers owned, along the bottom. Their plates go bronze, silver, gold and then rainbow.
  void _paintShelf(Canvas canvas, Size size, double time) {
    final owned = [
      for (final h in Helper.values)
        if (game.state.owned(h) > 0) h,
    ];
    if (owned.isEmpty) return;
    final each = math.min(size.width / owned.length, 84.0);
    final left = (size.width - each * owned.length) / 2;
    final plate = math.min(each * 0.4, layout.shelf * 0.42);
    for (final (i, h) in owned.indexed) {
      final tier = Helper.milestonesReached(game.state.owned(h));
      final hop = math.max(0, math.sin(time * 4 + i * 1.3)) * plate * 0.22;
      final at = Offset(left + each * (i + 0.5), size.height - layout.shelf / 2);
      final rect = Rect.fromCircle(center: at, radius: plate);
      final paint = Paint()..color = _tiers[math.min(tier, 3)];
      if (tier > 3) {
        paint.shader = SweepGradient(colors: rainbowColors, transform: GradientRotation(time + i)).createShader(rect);
      }
      canvas
        ..drawCircle(at, plate, paint)
        ..drawCircle(at, plate * 0.86, Paint()..color = Colors.white.withValues(alpha: 0.85));
      paintEmoji(canvas, h.emoji, at - Offset(0, hop), plate * (1.05 + 0.06 * math.min(tier, 4)));
    }
  }

  void _paintWord(Canvas canvas, FloatingWord w, Offset c, double r, Size size) {
    final fontSize = (w.size * r).clamp(14.0, 64.0);
    final painter = w.painter ??= _layoutWord(w, fontSize);
    // Pops in, then shrinks away: cheaper than fading, and it reads better over a busy background.
    final p = w.age / w.life;
    final scale = game.fx.still
        ? 1.0
        : (p < 0.15
              ? Curves.easeOutBack.transform(p / 0.15)
              : (p > 0.75 ? 1 - Curves.easeIn.transform((p - 0.75) / 0.25) : 1.0));
    if (scale <= 0) return;
    // Long words near the edge are nudged back on screen.
    final half = painter.width / 2 + 4;
    final x = half * 2 >= size.width ? size.width / 2 : (c.dx + w.x * r).clamp(half, size.width - half);
    canvas
      ..save()
      ..translate(x, math.max(fontSize * 0.7, c.dy + w.y * r))
      ..rotate(game.fx.still ? 0 : w.tilt)
      ..scale(scale);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }

  TextPainter _layoutWord(FloatingWord w, double fontSize) {
    TextPainter build(TextStyle style) => TextPainter(
      text: TextSpan(
        text: w.text,
        style: style.copyWith(
          fontFamily: 'Nunito',
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          shadows: const [
            Shadow(color: Color(0xF0201820), blurRadius: 2, offset: Offset(0, 1)),
            Shadow(color: Color(0xF0201820), blurRadius: 5),
            Shadow(color: Color(0xF0201820), blurRadius: 5),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    if (w.color != null) return build(TextStyle(color: w.color));
    final plain = build(const TextStyle(color: Colors.white));
    final width = plain.width;
    plain.dispose();
    return build(
      TextStyle(
        foreground: Paint()
          ..shader = const LinearGradient(colors: rainbowColors)
              .createShader(Rect.fromLTWH(-width / 2, 0, width, fontSize)),
      ),
    );
  }

  @override
  bool shouldRepaint(StagePainter old) => old.palette != palette || old.layout.size != layout.size || old.game != game;
}
