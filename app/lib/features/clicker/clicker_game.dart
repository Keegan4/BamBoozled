import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/clicker/clicker_defs.dart';
import '../../domain/clicker/clicker_engine.dart';
import '../../domain/clicker/clicker_state.dart';
import 'clicker_fx.dart';

/// Tells whoever is listening that something changed.
class Pulse extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// Joins the rules ([ClickerEngine]) to what's drawn ([ClickerFx]) while the page is open.
class ClickerGame {
  ClickerGame(ClickerState state, {math.Random? random, ClickerFx? fx})
    : engine = ClickerEngine(state, random: random),
      fx = fx ?? ClickerFx();

  final ClickerEngine engine;
  final ClickerFx fx;
  ClickerState get state => engine.state;

  /// Every frame, for the play area.
  final frame = Pulse();

  /// A few times a second and after every choice, for the numbers and buttons.
  final numbers = Pulse();

  /// The level-up cards are showing. The game waits while they are.
  bool choosing = false;

  /// The wheel is showing. The game waits while it is.
  bool wheelOpen = false;
  double _sinceNumbers = 0;

  /// The play area in button radiuses, set when it's laid out.
  Rect stage = const Rect.fromLTRB(-2, -2, 2, 2);

  Offset _toStage(double x, double y) => Offset(stage.left + x * stage.width, stage.top + y * stage.height);

  void tick(double dt) {
    fx.tick(dt);
    if (!choosing && !wheelOpen) engine.tick(dt);
    _showEvents();
    // Cards wait for a frenzy to finish, so they never eat into one.
    if (!choosing && !wheelOpen && state.pending > 0 && !engine.frenzied) openCards();
    _sinceNumbers += dt;
    if (_sinceNumbers >= 0.12) refresh();
    frame.ping();
  }

  void refresh() {
    _sinceNumbers = 0;
    numbers.ping();
  }

  void _showEvents() {
    for (final e in engine.takeEvents()) {
      fx.show(e, toStage: _toStage);
      switch (e.type) {
        case ClickerEventType.megaTap || ClickerEventType.shockwave || ClickerEventType.snackCaught:
          HapticFeedback.mediumImpact();
        case ClickerEventType.frenzyStart || ClickerEventType.evolved || ClickerEventType.newSize:
          HapticFeedback.heavyImpact();
        case ClickerEventType.tap:
          HapticFeedback.selectionClick();
        default:
          break;
      }
    }
  }

  /// Runs a player action, then shows what came of it.
  void act(void Function(ClickerEngine e) action) {
    action(engine);
    _showEvents();
    refresh();
  }

  void press() {
    if (choosing || wheelOpen) return;
    // Heavy Hand squashes it deeper.
    fx.press(0.45 + 0.11 * (state.upgrades[Upgrade.heavyHand]?.level ?? 0));
    engine.tap();
    engine.holding = true;
    _showEvents();
  }

  void release() => engine.holding = false;

  void openCards() {
    if (state.pending <= 0) return;
    release();
    choosing = true;
    refresh();
  }

  void pick(OfferCard card, {bool dared = false}) {
    act((e) => e.pick(card, dared: dared));
    choosing = state.pending > 0;
    refresh();
  }

  void openWheel() {
    release();
    act((e) => e.spinWheel());
    wheelOpen = engine.wheelPrize != null;
    refresh();
  }

  void closeWheel() {
    wheelOpen = false;
    act((e) => e.claimWheel());
  }

  void dispose() {
    frame.dispose();
    numbers.dispose();
  }
}
