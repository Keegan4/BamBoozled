import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../domain/clicker/big_number.dart';
import '../../domain/clicker/clicker_defs.dart';
import '../../domain/clicker/clicker_engine.dart';

/// The colours of the rainbow, looping back to the first. Pink instead of pure red, which is the
/// colour most likely to trigger photosensitivity when it moves.
const rainbowColors = [
  Color(0xFFFF5FA2),
  Color(0xFFFFA552),
  Color(0xFFFFE066),
  Color(0xFF6FE08A),
  Color(0xFF5CC8FF),
  Color(0xFFB07CFF),
  Color(0xFFFF5FA2),
];

/// A point on the rainbow; [t] goes round once for each whole number.
Color rainbowAt(double t) {
  final at = (t % 1) * (rainbowColors.length - 1);
  final i = at.floor();
  return Color.lerp(rainbowColors[i], rainbowColors[i + 1], at - i)!;
}

/// "fat +12" floating up from the panda. Positions are in button radiuses from its centre.
class FloatingWord {
  FloatingWord(this.text, this.x, this.y, {required this.size, required this.life, this.color, this.tilt = 0});
  final String text;
  double x, y;
  final double size;
  final double life;

  /// Null for rainbow letters.
  final Color? color;
  final double tilt;
  double age = 0;

  /// Laid out once, by the painter.
  TextPainter? painter;
}

/// A little square of confetti.
class Confetti {
  Confetti(this.x, this.y, this.vx, this.vy, this.color, this.life);
  double x, y, vx, vy;
  final Color color;
  final double life;
  double age = 0;
}

/// A ring spreading out from the button.
class Wave {
  Wave(this.color, {this.width = 0.08});
  final Color? color;
  final double width;
  double age = 0;
  static const life = 0.8;
}

/// A line of big text over the play area, e.g. "FATTIE TIME ×5".
class Announcement {
  Announcement(this.title, this.detail, {this.color});
  final String title;
  final String? detail;

  /// Null for rainbow letters.
  final Color? color;
  double age = 0;
  static const life = 1.8;
}

/// Turns what happens in the game into things to draw. Holds no game rules.
class ClickerFx {
  ClickerFx({math.Random? random}) : _random = random ?? math.Random();
  final math.Random _random;

  /// Set when the device asks for reduced motion: words appear and go without moving, and there is no
  /// shaking or confetti.
  bool still = false;

  static const maxWords = 26;
  static const maxConfetti = 160;

  final words = <FloatingWord>[];
  final confetti = <Confetti>[];
  final waves = <Wave>[];
  Announcement? announcement;

  /// Seconds since the page opened, for everything that loops.
  double time = 0;
  double _lastMega = -1;

  /// How squashed the panda is, 0–1, and how much the screen shakes, 0–1. Both spring back.
  double squash = 0;
  double shake = 0;

  /// Seconds since the last tap; the panda nods off after a while.
  double idle = 0;
  bool get asleep => idle > 25;

  static const _plain = [
    'fat',
    'fattie',
    'so fat',
    'fat!',
    'fattieee',
    'very fat',
    'fatty',
    'cute fattie',
    'giant tomato',
    'still fat',
    'fat fat',
    'potato',
  ];
  static const _second = ['and fat', 'also fat', 'double fat', 'twice as fat', 'fat again'];

  double _spread(double by) => (_random.nextDouble() * 2 - 1) * by;
  T _any<T>(List<T> from) => from[_random.nextInt(from.length)];

  void _word(
    String text, {
    double x = 0,
    double y = -0.45,
    double size = 0.2,
    double life = 0.9,
    Color? color,
    bool minor = false,
  }) {
    if (minor && words.length > maxWords ~/ 2) return;
    if (words.length >= maxWords) words.removeAt(0).painter?.dispose();
    words.add(
      FloatingWord(
        text,
        x + _spread(0.95),
        y + _spread(0.4),
        size: size,
        life: life,
        color: color,
        tilt: _spread(0.18),
      ),
    );
  }

  void burst(int count, {Color? color, double x = 0, double y = 0, double speed = 2.4}) {
    if (still) return;
    for (var i = 0; i < count && confetti.length < maxConfetti; i++) {
      final angle = _random.nextDouble() * 2 * math.pi;
      final v = speed * (0.4 + 0.6 * _random.nextDouble());
      confetti.add(
        Confetti(
          x,
          y,
          math.cos(angle) * v,
          math.sin(angle) * v - 1,
          color ?? rainbowAt(_random.nextDouble()),
          0.7 + 0.5 * _random.nextDouble(),
        ),
      );
    }
  }

  void announce(String title, [String? detail, Color? color]) =>
      announcement = Announcement(title, detail, color: color);

  /// The button was pressed: [depth] is how hard, 0–1.
  void press(double depth) {
    squash = math.max(squash, depth);
    idle = 0;
  }

  /// Shows one event. [toStage] turns a 0–1 position on the play area into button radiuses.
  void show(ClickerEvent e, {Offset Function(double x, double y)? toStage}) {
    final plus = '+${formatFats(e.fats)}';
    switch (e.type) {
      case ClickerEventType.tap:
        _word('${_any(_plain)} $plus', color: const Color(0xFFFFFFFF));
        burst(2, speed: 1.6, y: -0.3);
      case ClickerEventType.doubleTap:
        _word('${_any(_second)} $plus', color: const Color(0xFFFFE066), size: 0.22, x: 0.35);
      case ClickerEventType.megaTap:
        // Late on, every tap can be one. Only the first in a while gets the full treatment.
        final special = time - _lastMega > 0.8;
        _lastMega = time;
        _word('MEGAFAT $plus', size: special ? 0.36 : 0.22, life: special ? 1.3 : 0.8);
        burst(special ? 16 : 4);
        if (special) shake = math.max(shake, 0.5);
        squash = 1;
      case ClickerEventType.orbitTap:
        _word(plus, size: 0.14, y: -1.1, life: 0.6, color: const Color(0xFFBFE8C2), minor: true);
      case ClickerEventType.shockwave:
        waves
          ..add(Wave(const Color(0xFF5CC8FF), width: 0.16))
          ..add(Wave(null));
        _word('WOBBLE $plus', size: 0.28, life: 1.1, color: const Color(0xFF9CE0FF));
        shake = math.max(shake, 0.35);
      case ClickerEventType.fullCombo:
        _word('FULL COMBO!', size: 0.3, life: 1.2, color: const Color(0xFFFFA552));
        waves.add(Wave(const Color(0xFFFFA552)));
      case ClickerEventType.frenzyButton:
        waves.add(Wave(null));
      case ClickerEventType.frenzyStart:
        announce('FATTIE TIME!', '${e.label} everything');
        burst(50, speed: 3.4);
        shake = math.max(shake, 0.6);
      case ClickerEventType.frenzyEnd:
        break;
      case ClickerEventType.snackRain:
        announce('Snack rain', 'Tap them!', const Color(0xFFFFE066));
      case ClickerEventType.snackCaught:
        final at = toStage?.call(e.x!, e.y!) ?? Offset.zero;
        _word('yum $plus', x: at.dx, y: at.dy, color: const Color(0xFFFFE066));
        burst(8, x: at.dx, y: at.dy, speed: 1.5);
      case ClickerEventType.wheelReady:
        waves.add(Wave(const Color(0xFFFFE066)));
      case ClickerEventType.wheelPrize:
        announce(e.label!, e.fats > 0 ? plus : null);
        burst(40, speed: 3);
      case ClickerEventType.levelUp:
        waves.add(Wave(null, width: 0.14));
        burst(24);
      case ClickerEventType.newSize:
        announce('NEW SIZE!', e.label);
        burst(60, speed: 3.6);
        squash = 1;
      case ClickerEventType.picked:
        final rarity = e.rarity!;
        announce(e.label!, rarity.label, rarity == ClickRarity.rainbow ? null : rarity.color);
        burst(12 + 14 * rarity.index, color: rarity == ClickRarity.rainbow ? null : rarity.color, speed: 3);
      case ClickerEventType.dareWon:
        announce('DARE WON!', e.fats > 0 ? plus : '${e.label} twice');
        burst(40);
      case ClickerEventType.dareLost:
        announce('Dare lost', 'No ${e.label} this time', const Color(0xFFB9B9B9));
      case ClickerEventType.leftovers:
        _word(e.fats > 0 ? 'Leftovers $plus' : '🥡 ${e.label}', size: 0.28, life: 1.8, color: const Color(0xFFBFE8C2));
        burst(10);
      case ClickerEventType.evolved:
        announce(e.label!, 'EVOLVED');
        burst(100, speed: 4);
        shake = 1;
      case ClickerEventType.milestone:
        announce(e.label!, 'Milestone', const Color(0xFFFFE066));
        burst(24);
      case ClickerEventType.bonus:
        _word(e.label!, size: 0.26, life: 1.8);
        burst(12);
      case ClickerEventType.coma:
        announce('FOOD COMA', '${e.label} Love Handles');
        burst(80, speed: 3.6);
        idle = 26;
    }
  }

  void tick(double dt) {
    time += dt;
    idle += dt;
    squash = math.max(0, squash - dt * 6);
    shake = still ? 0 : math.max(0, shake - dt * 2.5);
    for (final w in words) {
      w.age += dt;
      if (!still) w.y -= dt * 0.9;
    }
    words.removeWhere((w) {
      if (w.age < w.life) return false;
      w.painter?.dispose();
      return true;
    });
    for (final c in confetti) {
      c.age += dt;
      c.vy += 5 * dt;
      c.x += c.vx * dt;
      c.y += c.vy * dt;
    }
    confetti.removeWhere((c) => c.age >= c.life);
    for (final w in waves) {
      w.age += dt;
    }
    waves.removeWhere((w) => w.age >= Wave.life);
    final a = announcement;
    if (a != null && (a.age += dt) >= Announcement.life) announcement = null;
  }
}
