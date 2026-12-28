import 'dart:math' as math;

import 'big_number.dart';
import 'clicker_defs.dart';
import 'clicker_state.dart';

/// Things that happened, for the screen to show. Every upgrade ends in at least one of these.
enum ClickerEventType {
  tap,
  doubleTap,
  megaTap,
  orbitTap,
  shockwave,
  fullCombo,
  frenzyButton,
  frenzyStart,
  frenzyEnd,
  snackRain,
  snackCaught,
  wheelReady,
  wheelPrize,
  levelUp,
  newSize,
  picked,
  dareWon,
  dareLost,
  leftovers,
  evolved,
  milestone,
  bonus,
  coma,
}

class ClickerEvent {
  const ClickerEvent(this.type, {this.fats = 0, this.label, this.rarity, this.x, this.y});
  final ClickerEventType type;

  /// Fats earned by it.
  final double fats;
  final String? label;
  final ClickRarity? rarity;

  /// Where it happened on the play area, 0–1 each way, when it's somewhere other than the panda.
  final double? x, y;
}

/// A FATTIE TIME button waiting to be pressed. [x] and [y] are 0–1 across the play area.
class FrenzyButton {
  FrenzyButton(this.id, this.x, this.y, this.left);
  final int id;
  final double x, y;

  /// Seconds before it goes away.
  double left;
}

/// A falling snack. [y] goes from 0 (top) to 1 (gone).
class Snack {
  Snack(this.id, this.x, this.y, this.speed, this.emoji);
  final int id;
  final double x;
  double y;
  final double speed;
  final String emoji;
}

/// The rules of Fat Clicker. Knows nothing about the screen: call [tick] with the time that passed
/// and the player's actions, then read the state and [takeEvents].
class ClickerEngine {
  ClickerEngine(this.state, {math.Random? random}) : _random = random ?? math.Random() {
    _frenzyIn = firstFrenzySeconds;
    _rainIn = _rainWait / 2;
    _wheelIn = Upgrade.wheelWait(state.power(Upgrade.wheelOfFat)) / 2;
    if (state.pending > 0 && state.offer.isEmpty) _deal();
  }

  final ClickerState state;
  final math.Random _random;

  static const firstFrenzySeconds = 20.0;
  static const frenzyButtonSeconds = 10.0;
  static const comboTaps = 50;
  static const comboWindow = 1.5;
  static const wobbleEvery = 20;
  static const startingSlots = 8;
  static const pityAfter = 8;

  /// A tap is worth 1 plus this share of a second of helper earnings, so tapping always matters.
  static const tapShare = 0.06;
  static const caughtOrbitSeconds = 20.0;
  static const _rainWait = 40.0;
  static const _maxBelly = 600.0;

  // ---- What's happening right now (not saved) ----
  double frenzyLeft = 0;
  double _frenzyStretch = 0;
  int frenzyStacks = 0;
  final frenzyButtons = <FrenzyButton>[];
  final snacks = <Snack>[];
  bool wheelWaiting = false;

  /// Set between [spinWheel] and [claimWheel], while the wheel turns.
  WheelPrize? wheelPrize;
  int combo = 0;

  /// The button is being held down.
  bool holding = false;

  double _comboIdle = 0;
  double _comboDrain = 0;
  double _holdDebt = 0;
  double _freeHold = 0;
  double _orbitDebt = 0;
  double _frenzyIn = 0;
  double _rainIn = 0;
  double _wheelIn = 0;
  int _wobble = 0;
  int _ids = 0;
  final _caught = <double>[];
  final _events = <ClickerEvent>[];

  /// Everything that happened since the last call.
  List<ClickerEvent> takeEvents() {
    final out = List.of(_events);
    _events.clear();
    return out;
  }

  void _emit(ClickerEventType t, {double fats = 0, String? label, ClickRarity? rarity, double? x, double? y}) {
    // Nobody is looking when there are this many: don't let them pile up.
    if (_events.length < 200) _events.add(ClickerEvent(t, fats: fats, label: label, rarity: rarity, x: x, y: y));
  }

  double _p(Upgrade u) => state.power(u);

  // ---- Numbers ----

  bool get frenzied => frenzyLeft > 0;
  double get frenzyLength => Upgrade.frenzySeconds(_p(Upgrade.secondHelping));

  /// What frenzies multiply everything by right now (1 when there isn't one).
  double get frenzyMultiplier =>
      frenzied ? Upgrade.frenzyMultiplier(_p(Upgrade.extraSpicy)) * math.max(1, frenzyStacks) : 1;

  /// How full the combo is, 0–1. Always 0 without Nonstop Nagging.
  double get comboFill => state.has(Upgrade.nonstopNagging) ? combo / comboTaps : 0;
  double get comboMultiplier => 1 + (Upgrade.comboMultiplier(_p(Upgrade.nonstopNagging)) - 1) * comboFill;

  /// Multiplies everything, always: Big Boned and Extra Helping.
  double get _always => state.extra * math.pow(1.5, state.perk(Perk.bigBoned));

  /// Fats a second from one kind of helper, before frenzies.
  double helperRate(Helper h) => h.rate(state.owned(h)) * _always;

  double get _steadyRate => Helper.values.fold(0, (sum, h) => sum + helperRate(h));

  /// Fats a second from helpers right now.
  double get perSecond => _steadyRate * frenzyMultiplier;

  double get _steadyTap => (_always + _steadyRate * tapShare) * Upgrade.tapMultiplier(_p(Upgrade.heavyHand));

  /// What a plain tap is worth right now.
  double get tapValue => _steadyTap * comboMultiplier * frenzyMultiplier;

  /// A tap's worth on average, with lucky ones counted, but no combo or frenzy.
  double get averageTap =>
      _steadyTap *
      (1 + Upgrade.doubleChance(_p(Upgrade.doubleChin))) *
      (1 + 9 * Upgrade.megaChance(_p(Upgrade.megafat)));

  /// What [seconds] of playing is worth. Prizes are measured in this, so they stay worth having.
  double worth(double seconds) => seconds * (_steadyRate + 4 * averageTap) * frenzyMultiplier;

  int get orbiters => Upgrade.orbiters(_p(Upgrade.orbitingSnacks)) + _caught.length;

  int get slots => startingSlots + state.perk(Perk.secondStomach) + PandaSize.indexFor(state.level);

  /// Taps to fill the belly for the next level.
  double get bellyNeeded => bellyFor(state.level);
  static double bellyFor(int level) => math.min(_maxBelly, 10 + 14.0 * (level - 1));

  double get luck => Upgrade.luck(_p(Upgrade.luckyFattie)) + 0.25 * state.perk(Perk.bornLucky);

  // ---- Time ----

  /// Moves the game on by [dt] seconds.
  void tick(double dt) {
    if (dt <= 0) return;
    _earn(perSecond * dt);

    if (holding || _freeHold > 0) {
      final rate = math.max(Upgrade.holdRate(_p(Upgrade.lazyFinger)), _freeHold > 0 ? 10.0 : 0.0);
      _holdDebt += rate * dt;
      while (_holdDebt >= 1) {
        _holdDebt--;
        tap(auto: true);
      }
      _freeHold = math.max(0, _freeHold - dt);
    }

    // Each orbiting snack taps once every 2 seconds.
    _orbitDebt += orbiters * dt / 2;
    while (_orbitDebt >= 1) {
      _orbitDebt--;
      final value = tapValue;
      _earn(value);
      _feed(0.25);
      _emit(ClickerEventType.orbitTap, fats: value);
    }
    for (var i = 0; i < _caught.length; i++) {
      _caught[i] -= dt;
    }
    _caught.removeWhere((left) => left <= 0);

    _comboIdle += dt;
    if (combo > 0 && _comboIdle > comboWindow) {
      _comboDrain += 25 * dt;
      final lost = _comboDrain.floor();
      _comboDrain -= lost;
      combo = math.max(0, combo - lost);
    }

    if (frenzied) {
      frenzyLeft -= dt;
      if (frenzyLeft <= 0) {
        frenzyLeft = 0;
        frenzyStacks = 0;
        _emit(ClickerEventType.frenzyEnd);
      }
    }
    for (final b in frenzyButtons) {
      b.left -= dt;
    }
    frenzyButtons.removeWhere((b) => b.left <= 0);
    _frenzyIn -= dt;
    if (_frenzyIn <= 0) _popFrenzyButtons();

    for (final s in snacks) {
      s.y += s.speed * dt;
    }
    snacks.removeWhere((s) => s.y >= 1);
    if (state.has(Upgrade.snackRain)) {
      _rainIn -= dt;
      if (_rainIn <= 0) _rain();
    }

    if (state.has(Upgrade.wheelOfFat) && !wheelWaiting && wheelPrize == null) {
      _wheelIn -= dt;
      if (_wheelIn <= 0) _showWheel();
    }
  }

  /// Fats earned by the helpers while the game was closed for [gone], added to the total.
  double welcomeBack(Duration gone) {
    final snacksLevel = state.perk(Perk.midnightSnacks);
    final seconds = math.min(gone.inSeconds, Duration(hours: 8 + 2 * snacksLevel).inSeconds);
    if (seconds <= 0) return 0;
    final fats = _steadyRate * seconds * (0.5 + 0.1 * snacksLevel);
    _earn(fats);
    return fats;
  }

  // ---- Tapping ----

  /// One tap of the button. [auto] taps come from holding it down.
  void tap({bool auto = false}) {
    state.taps++;
    if (state.has(Upgrade.nonstopNagging)) {
      final before = combo;
      combo = math.min(comboTaps, combo + 1);
      if (combo == comboTaps && before < comboTaps) _emit(ClickerEventType.fullCombo);
    }
    _comboIdle = 0;
    _comboDrain = 0;

    if (frenzied && state.has(Upgrade.secondHelping)) {
      // Taps stretch a frenzy, up to 40% longer.
      final add = math.min(
        math.min(0.08, 0.03 + 0.005 * _p(Upgrade.secondHelping)),
        frenzyLength * 0.4 - _frenzyStretch,
      );
      if (add > 0) {
        frenzyLeft += add;
        _frenzyStretch += add;
      }
    }

    final roast = state.evolutions.contains(Evolution.unstoppableRoast) && combo == comboTaps;
    final mega = roast || _random.nextDouble() < Upgrade.megaChance(_p(Upgrade.megafat));
    _hit(mega: mega);
    if (_random.nextDouble() < Upgrade.doubleChance(_p(Upgrade.doubleChin))) _hit(mega: mega, second: true);

    _feed(1);
    if (state.has(Upgrade.bellyWobble) && ++_wobble >= wobbleEvery) {
      _wobble = 0;
      _shockwave();
    }
  }

  void _hit({required bool mega, bool second = false}) {
    final value = tapValue * (mega ? 10 : 1);
    _earn(value);
    _emit(mega ? ClickerEventType.megaTap : (second ? ClickerEventType.doubleTap : ClickerEventType.tap), fats: value);
  }

  void _shockwave() {
    final value = averageTap * comboMultiplier * frenzyMultiplier * Upgrade.wobbleTaps(_p(Upgrade.bellyWobble));
    _earn(value);
    _emit(ClickerEventType.shockwave, fats: value);
  }

  void _earn(double fats) {
    state.fats = math.min(maxFats, state.fats + fats);
    state.runFats = math.min(maxFats, state.runFats + fats);
    state.totalFats = math.min(maxFats, state.totalFats + fats);
  }

  // ---- Frenzies ----

  double get _nextFrenzyIn => (60 + 60 * _random.nextDouble()) * Upgrade.frenzyWait(_p(Upgrade.hungryAgain));

  void _popFrenzyButtons({bool twins = false}) {
    final two = twins || _random.nextDouble() < Upgrade.twinChance(_p(Upgrade.twoFatties));
    for (var i = 0; i < (two ? 2 : 1); i++) {
      frenzyButtons.add(
        FrenzyButton(_ids++, _random.nextDouble(), _random.nextDouble(), frenzyButtonSeconds + i.toDouble()),
      );
    }
    _frenzyIn = math.max(8, _nextFrenzyIn);
    _emit(ClickerEventType.frenzyButton);
  }

  void pressFrenzy(int id) {
    final i = frenzyButtons.indexWhere((b) => b.id == id);
    if (i < 0) return;
    frenzyButtons.removeAt(i);
    _feed(15);
    startFrenzy();
  }

  /// Starts a frenzy, or makes the one going longer (and, with All You Can Eat, stronger).
  void startFrenzy() {
    state.frenzies++;
    if (!frenzied) {
      frenzyStacks = 1;
      _frenzyStretch = 0;
    } else if (state.evolutions.contains(Evolution.allYouCanEat)) {
      frenzyStacks++;
    }
    frenzyLeft = math.min(frenzyLeft + frenzyLength, 2 * frenzyLength);
    _emit(ClickerEventType.frenzyStart, label: '×${formatFats(frenzyMultiplier)}');
  }

  // ---- Toys ----

  static const _snackEmojis = ['🍩', '🍪', '🧁', '🍟', '🍗', '🍓'];

  void _rain({int? count}) {
    final n = count ?? Upgrade.snacksPerRain(_p(Upgrade.snackRain));
    for (var i = 0; i < n && snacks.length < 30; i++) {
      snacks.add(
        Snack(
          _ids++,
          _random.nextDouble(),
          -0.12 * i,
          0.16 + 0.1 * _random.nextDouble(),
          _snackEmojis[_random.nextInt(_snackEmojis.length)],
        ),
      );
    }
    _rainIn = _rainWait;
    _emit(ClickerEventType.snackRain);
  }

  void catchSnack(int id) {
    final i = snacks.indexWhere((s) => s.id == id);
    if (i < 0) return;
    final s = snacks.removeAt(i);
    final value = worth(Upgrade.snackSeconds(_p(Upgrade.snackRain)));
    _earn(value);
    _feed(4);
    if (state.evolutions.contains(Evolution.buffetStorm) && _caught.length < 20) _caught.add(caughtOrbitSeconds);
    _emit(ClickerEventType.snackCaught, fats: value, x: s.x, y: s.y);
  }

  void _showWheel() {
    wheelWaiting = true;
    _wheelIn = Upgrade.wheelWait(_p(Upgrade.wheelOfFat));
    _emit(ClickerEventType.wheelReady);
  }

  /// The prizes on the wheel. Free cards need the Jackpot evolution.
  List<WheelPrize> get wheelPrizes => [
    for (final p in WheelPrize.values)
      if (p != WheelPrize.card || state.evolutions.contains(Evolution.jackpot)) p,
  ];

  /// Decides what the wheel lands on. The prize is given by [claimWheel], once it stops turning.
  WheelPrize? spinWheel() {
    if (!wheelWaiting) return null;
    wheelWaiting = false;
    return wheelPrize = _pick({for (final p in wheelPrizes) p: p.weight});
  }

  void claimWheel() {
    final prize = wheelPrize;
    if (prize == null) return;
    wheelPrize = null;
    final boost = Upgrade.wheelBoost(_p(Upgrade.wheelOfFat));
    var fats = 0.0;
    switch (prize) {
      case WheelPrize.snack:
        fats = worth(20 * boost);
      case WheelPrize.feast:
        fats = worth(60 * boost);
      case WheelPrize.jackpot:
        fats = worth(300 * boost);
      case WheelPrize.frenzy:
        startFrenzy();
      case WheelPrize.rain:
        _rain(count: 12);
      case WheelPrize.reroll:
        state.rerolls++;
      case WheelPrize.card:
        _addLevelUp();
    }
    _earn(fats);
    _emit(ClickerEventType.wheelPrize, fats: fats, label: prize.label);
  }

  // ---- Levels and cards ----

  void _feed(double bites) {
    state.belly += bites;
    while (state.belly >= bellyNeeded) {
      state.belly -= bellyNeeded;
      state.level++;
      if ((state.level - 1) % PandaSize.levelsEach == 0) {
        final picky = state.perk(Perk.pickyEater);
        state.rerolls += 2 + 2 * picky;
        state.banishes += 1 + picky;
        _emit(ClickerEventType.newSize, label: PandaSize.nameFor(state.level));
      }
      _addLevelUp();
      _emit(ClickerEventType.levelUp);
    }
  }

  void _addLevelUp() {
    state.pending++;
    if (state.offer.isEmpty) _deal();
  }

  /// Evolutions whose two upgrades are both maxed.
  List<Evolution> get readyEvolutions => [
    for (final e in Evolution.values)
      if (!state.evolutions.contains(e) &&
          (state.upgrades[e.first]?.maxed ?? false) &&
          (state.upgrades[e.second]?.maxed ?? false))
        e,
  ];

  List<Upgrade> get _offerable {
    final full = state.upgrades.length >= slots;
    return [
      for (final u in Upgrade.values)
        if (!state.banished.contains(u) && !(state.upgrades[u]?.maxed ?? full)) u,
    ];
  }

  void _deal() {
    final count = _random.nextDouble() < Upgrade.fourthCardChance(_p(Upgrade.luckyFattie)) ? 4 : 3;
    final cards = <OfferCard>[for (final e in readyEvolutions.take(1)) OfferCard.evolution(e)];
    final upgrades = _offerable..shuffle(_random);
    final treats = List.of(Treat.values)..shuffle(_random);
    final needGood = state.dryOffers >= pityAfter;
    while (cards.length < count) {
      final last = cards.length == count - 1;
      final good = cards.any((c) => c.rarity.index >= ClickRarity.epic.index);
      final rarity = rollRarity(atLeastEpic: needGood && last && !good);
      final bonus = rarity.hasBonus ? CardBonus.values[_random.nextInt(CardBonus.values.length)] : null;
      cards.add(
        upgrades.isNotEmpty
            ? OfferCard.upgrade(upgrades.removeLast(), rarity, bonus: bonus)
            : OfferCard.treat(treats.removeLast(), rarity, bonus: bonus),
      );
    }
    state.dryOffers = cards.any((c) => c.rarity.index >= ClickRarity.epic.index) ? 0 : state.dryOffers + 1;
    state.offer = cards;
  }

  ClickRarity rollRarity({bool atLeastEpic = false}) => _pick({
    for (final r in ClickRarity.values)
      if (!atLeastEpic || r.index >= ClickRarity.epic.index) r: r.weight * (1 + luck * r.luckFactor),
  });

  T _pick<T>(Map<T, double> weights) {
    var at = _random.nextDouble() * weights.values.fold(0.0, (a, b) => a + b);
    for (final e in weights.entries) {
      at -= e.value;
      if (at < 0) return e.key;
    }
    return weights.keys.last;
  }

  void reroll() {
    if (state.rerolls <= 0 || state.pending <= 0) return;
    state.rerolls--;
    _deal();
  }

  /// Stops [u] turning up again (until a Food Coma) and deals new cards.
  void banish(Upgrade u) {
    if (state.banishes <= 0 || state.pending <= 0) return;
    state.banishes--;
    state.banished.add(u);
    _deal();
  }

  /// Picks one of the cards on offer. With [dared], it counts twice or not at all.
  void pick(OfferCard card, {bool dared = false}) {
    if (state.pending <= 0 || !state.offer.contains(card)) return;
    state.pending--;
    state.offer = [];
    var times = 1;
    if (dared && state.has(Upgrade.dare) && card.evolution == null) {
      final won = _random.nextDouble() < Upgrade.dareChance(_p(Upgrade.dare));
      times = won ? 2 : 0;
      _emit(won ? ClickerEventType.dareWon : ClickerEventType.dareLost, label: card.label);
    }
    if (times > 0) {
      _emit(ClickerEventType.picked, label: card.label, rarity: card.rarity);
      for (var i = 0; i < times; i++) {
        _apply(card);
      }
      if (_random.nextDouble() < Upgrade.leftoversChance(_p(Upgrade.leftovers))) _giveLeftovers();
    }
    if (state.pending > 0) _deal();
  }

  void _apply(OfferCard card) {
    if (card.upgrade case final u?) {
      _improve(u, card.rarity.strength);
      showOff(u);
    } else if (card.evolution case final e?) {
      state.evolutions.add(e);
      _emit(ClickerEventType.evolved, label: e.label);
      startFrenzy();
    } else {
      _applyTreat(card.treat!, card.rarity.strength);
    }
    switch (card.bonus) {
      case CardBonus.frenzy:
        startFrenzy();
      case CardBonus.extraLevel:
        _giveLeftovers();
      case CardBonus.snacks:
        _rain(count: 15);
      case CardBonus.bigger:
        state.extra *= CardBonus.biggerMultiplier;
      case null:
        return;
    }
    _emit(ClickerEventType.bonus, label: card.bonus!.label);
  }

  void _improve(Upgrade u, double strength) {
    final now = state.upgrades[u];
    state.upgrades[u] = OwnedUpgrade(math.min(Upgrade.maxLevel, (now?.level ?? 0) + 1), (now?.power ?? 0) + strength);
  }

  void _applyTreat(Treat t, double strength) {
    var fats = 0.0;
    switch (t) {
      case Treat.extraHelping:
        state.extra *= Treat.helpingMultiplier(strength);
      case Treat.quickBite:
        fats = worth(Treat.biteSeconds(strength));
        _earn(fats);
      case Treat.familyMeal:
        final best = Helper.values.lastWhere((h) => state.owned(h) > 0, orElse: () => Helper.matcha);
        _addHelpers(best, Treat.mealSize(strength));
      case Treat.pickySpoon:
        state.rerolls += Treat.spoons(strength);
    }
    _emit(ClickerEventType.bonus, fats: fats, label: t.stat(strength));
  }

  void _giveLeftovers() {
    final can = [
      for (final e in state.upgrades.entries)
        if (!e.value.maxed) e.key,
    ];
    if (can.isEmpty) {
      final fats = worth(60);
      _earn(fats);
      _emit(ClickerEventType.leftovers, fats: fats, label: 'Leftovers');
      return;
    }
    final u = can[_random.nextInt(can.length)];
    _improve(u, 1);
    _emit(ClickerEventType.leftovers, label: '${u.label} +1');
  }

  /// Shows what an upgrade does the moment it's picked, instead of waiting for it to come up.
  void showOff(Upgrade u) {
    switch (u) {
      case Upgrade.heavyHand || Upgrade.megafat:
        _hit(mega: true);
      case Upgrade.doubleChin:
        _hit(mega: false);
        _hit(mega: false, second: true);
      case Upgrade.nonstopNagging:
        combo = comboTaps;
        _comboIdle = 0;
        _emit(ClickerEventType.fullCombo);
      case Upgrade.lazyFinger:
        _freeHold = 3;
        tap(auto: true);
      case Upgrade.hungryAgain:
        _popFrenzyButtons();
      case Upgrade.twoFatties:
        _popFrenzyButtons(twins: true);
      case Upgrade.secondHelping || Upgrade.extraSpicy:
        startFrenzy();
      case Upgrade.snackRain:
        _rain();
      case Upgrade.orbitingSnacks:
        _orbitDebt += orbiters;
        _emit(ClickerEventType.orbitTap, fats: tapValue);
      case Upgrade.bellyWobble:
        _shockwave();
      case Upgrade.wheelOfFat:
        _showWheel();
      case Upgrade.luckyFattie:
        state.rerolls++;
        _emit(ClickerEventType.bonus, label: '+1 reroll');
      case Upgrade.dare:
        final fats = worth(30);
        _earn(fats);
        _emit(ClickerEventType.dareWon, fats: fats, label: 'Dare');
      case Upgrade.leftovers:
        _giveLeftovers();
    }
  }

  // ---- Helpers ----

  /// Buys [count] of a helper, if there are enough fats.
  bool buy(Helper h, [int count = 1]) {
    final cost = h.cost(state.owned(h), count);
    if (count <= 0 || cost > state.fats) return false;
    state.fats -= cost;
    _addHelpers(h, count);
    return true;
  }

  void _addHelpers(Helper h, int count) {
    final before = Helper.milestonesReached(state.owned(h));
    state.helpers[h] = state.owned(h) + count;
    if (Helper.milestonesReached(state.owned(h)) > before) {
      _emit(ClickerEventType.milestone, label: '${h.label} ×2');
    }
  }

  // ---- Food Coma: the optional prestige ----

  /// Every ×10 past this many fats (as a power of ten) is worth more Love Handles than the last.
  static const _handlesFrom = 11.0;

  /// Love Handles for a Food Coma after earning [runFats]: 1 at 1T, 8 at 1Qa, 18 at 1Qi…
  static int handlesFor(double runFats) {
    if (runFats <= 0) return 0;
    final past = math.log(runFats) / math.ln10 - _handlesFrom;
    // The extra bit stops a round number falling just short of its Love Handle.
    return past <= 0 ? 0 : (math.pow(past, 1.5) + 1e-9).floor();
  }

  int get handlesOnComa => handlesFor(state.runFats);

  /// Fats needed in all since the last Food Coma for one more Love Handle than now.
  double get nextHandleAt => math.pow(10, _handlesFrom + math.pow(handlesOnComa + 1, 2 / 3)).toDouble();

  /// Trades the fats, helpers, level and upgrades for Love Handles. Only ever done when the player asks.
  bool foodComa() {
    final gained = handlesOnComa;
    if (gained <= 0) return false;
    final s = state;
    s
      ..handles += gained
      ..comas += 1
      ..fats = 0
      ..runFats = 0
      ..belly = 0
      ..level = 1
      ..pending = 0
      ..helpers = {}
      ..upgrades = {}
      ..evolutions = {}
      ..banished = {}
      ..rerolls = 2 + 2 * s.perk(Perk.pickyEater)
      ..banishes = 1 + s.perk(Perk.pickyEater)
      ..extra = 1
      ..dryOffers = 0
      ..offer = [];
    frenzyLeft = 0;
    frenzyStacks = 0;
    frenzyButtons.clear();
    snacks.clear();
    _caught.clear();
    wheelWaiting = false;
    wheelPrize = null;
    combo = 0;
    _freeHold = 0;
    _orbitDebt = 0;
    _frenzyIn = firstFrenzySeconds;
    s.pending = 2 * s.perk(Perk.headStart);
    if (s.pending > 0) _deal();
    _emit(ClickerEventType.coma, label: '+$gained');
    return true;
  }

  bool buyPerk(Perk p) {
    final owned = state.perk(p);
    if (owned >= p.maxLevel || state.handles < p.cost(owned)) return false;
    state.handles -= p.cost(owned);
    state.perks[p] = owned + 1;
    return true;
  }
}
