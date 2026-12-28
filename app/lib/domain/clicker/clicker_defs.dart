import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;

import 'big_number.dart';

/// How rare an upgrade card is. [weight] is its chance in percent before luck, and [strength] is how
/// many ordinary cards it is worth.
enum ClickRarity {
  common('Common', 60, 1, 0, Color(0xFF8A9A8B)),
  rare('Rare', 25, 1.5, 0.3, Color(0xFF3F8EF0)),
  epic('Epic', 11, 2, 0.6, Color(0xFFA45BE0)),
  legendary('Legendary', 3.5, 3, 1, Color(0xFFF5A623)),
  rainbow('Rainbow', 0.5, 5, 1.5, Color(0xFFFF5FA2));

  const ClickRarity(this.label, this.weight, this.strength, this.luckFactor, this.color);
  final String label;
  final double weight;
  final double strength;

  /// How strongly luck raises this rarity's weight.
  final double luckFactor;
  final Color color;

  /// Legendary and Rainbow cards do a second thing as well.
  bool get hasBonus => index >= legendary.index;
}

/// What an upgrade does, for grouping them on screen.
enum UpgradeGroup {
  tapping('Tapping'),
  frenzy('Frenzy'),
  toys('Toys'),
  chance('Chance');

  const UpgradeGroup(this.label);
  final String label;
}

/// Near the top, chances move by less than 1% a card, so show a decimal there.
String _percent(double chance) => '${(chance * 100).toStringAsFixed(chance >= 0.7 ? 1 : 0)}%';
String _times(double x) => '×${x >= 100 ? formatFats(x) : x.toStringAsFixed(x >= 10 ? 1 : 2)}';
String _seconds(double s) => '${s.toStringAsFixed(1)}s';

/// The upgrades offered on level-up cards.
///
/// Each pick adds a level (up to [maxLevel]) and "power": 1 for a Common card, up to 5 for a Rainbow
/// one. Everything an upgrade does is worked out from its power, by the static functions below.
///
/// Every upgrade has to be felt: [look] says what changes on screen once it's owned.
enum Upgrade {
  heavyHand('Heavy Hand', '🥊', UpgradeGroup.tapping, 'Every tap is worth more.', 'Taps squash the panda deeper'),
  doubleChin('Double Chin', '🐷', UpgradeGroup.tapping, 'Taps can count twice.', 'A second word pops out'),
  megafat(
    'MEGAFAT',
    '💥',
    UpgradeGroup.tapping,
    'Some taps are worth 10 times more.',
    'A giant MEGAFAT hits the screen',
  ),
  nonstopNagging(
    'Nonstop Nagging',
    '🔥',
    UpgradeGroup.tapping,
    'Keep tapping to build a combo.',
    'A combo ring fills up round the button',
  ),
  lazyFinger('Lazy Finger', '🦥', UpgradeGroup.tapping, 'Hold the button to keep tapping.', 'The button taps itself'),
  hungryAgain(
    'Hungry Again',
    '⏰',
    UpgradeGroup.frenzy,
    'FATTIE TIME turns up more often.',
    'More frenzy buttons pop up',
  ),
  secondHelping(
    'Second Helping',
    '🥄',
    UpgradeGroup.frenzy,
    'Frenzies last longer, and tapping stretches them.',
    'The frenzy bar grows as you tap',
  ),
  extraSpicy(
    'Extra Spicy',
    '🌶️',
    UpgradeGroup.frenzy,
    'Frenzies multiply everything by more.',
    'Frenzy rays multiply too',
  ),
  twoFatties('Two Fatties', '👯', UpgradeGroup.frenzy, 'Frenzy buttons can come in pairs.', 'Two buttons at once'),
  snackRain('Snack Rain', '🍩', UpgradeGroup.toys, 'Snacks fall. Tap them to eat them.', 'Food falls down the screen'),
  orbitingSnacks(
    'Orbiting Snacks',
    '🛸',
    UpgradeGroup.toys,
    'Snacks circle the button and tap it for you.',
    'Food circles the panda',
  ),
  bellyWobble(
    'Belly Wobble',
    '🌊',
    UpgradeGroup.toys,
    'Every 20th tap sends out a shockwave.',
    'A wave ripples across the screen',
  ),
  wheelOfFat('Wheel of Fat', '🎡', UpgradeGroup.chance, 'A prize wheel turns up to spin.', 'A wheel pops up'),
  luckyFattie(
    'Lucky Fattie',
    '🍀',
    UpgradeGroup.chance,
    'Rarer cards, and sometimes a 4th to choose from.',
    'Flashier cards on level-up',
  ),
  dare('Dare', '🎲', UpgradeGroup.chance, 'Dare a card: get it twice, or not at all.', 'A Dare switch on level-up'),
  leftovers(
    'Leftovers',
    '🥡',
    UpgradeGroup.chance,
    'Level-ups can improve another upgrade for free.',
    'A bonus level pops out after you pick',
  );

  const Upgrade(this.label, this.emoji, this.group, this.blurb, this.look);
  final String label;
  final String emoji;
  final UpgradeGroup group;
  final String blurb;

  /// What the player sees change once they own it.
  final String look;

  static const maxLevel = 5;

  static Upgrade? byName(String name) => values.asNameMap()[name];

  // ---- What each upgrade does at a given power (0 = not owned) ----
  // Limits are approached, never reached, so a pick always does something.

  /// Chance that approaches 1 as power grows, e.g. 15%, 28%, 39%…
  static double _chance(double each, double power) => 1 - math.pow(1 - each, power).toDouble();

  static double tapMultiplier(double p) => math.pow(1.35, p).toDouble();
  static double doubleChance(double p) => _chance(0.15, p);
  static double megaChance(double p) => _chance(0.04, p);
  static double comboMultiplier(double p) => math.pow(1.3, p).toDouble();
  static double holdRate(double p) => p <= 0 ? 0 : 3 + 17 * _chance(0.1, p);
  static double frenzyWait(double p) => 1 - 0.45 * _chance(0.16, p);
  static double frenzySeconds(double p) => 10 + 14 * _chance(0.07, p);
  static double frenzyMultiplier(double p) => 5 * math.pow(1.25, p).toDouble();
  static double twinChance(double p) => _chance(0.12, p);
  static int snacksPerRain(double p) => p <= 0 ? 0 : math.min(20, 5 + p.round());
  static double snackSeconds(double p) => 3 * math.pow(1.2, p).toDouble();
  static int orbiters(double p) => p <= 0 ? 0 : 1 + p.ceil();
  static double wobbleTaps(double p) => p <= 0 ? 0 : 10 * math.pow(1.35, p).toDouble();
  static double wheelWait(double p) => 90 - 60 * _chance(0.15, p);
  static double wheelBoost(double p) => math.pow(1.25, p).toDouble();
  static double luck(double p) => 0.35 * p;
  static double fourthCardChance(double p) => _chance(0.12, p);
  static double dareChance(double p) => p <= 0 ? 0 : 0.5 + 0.4 * _chance(0.08, p);
  static double leftoversChance(double p) => _chance(0.18, p);

  /// The effect at power [p] in a few words, for "before → after" on the cards.
  String stat(double p) => switch (this) {
    heavyHand => '${_times(tapMultiplier(p))} per tap',
    doubleChin => '${_percent(doubleChance(p))} chance',
    megafat => '${_percent(megaChance(p))} chance',
    nonstopNagging => 'combo up to ${_times(comboMultiplier(p))}',
    lazyFinger => '${holdRate(p).toStringAsFixed(1)} taps a second',
    hungryAgain => 'every ${_seconds(90 * frenzyWait(p))}',
    secondHelping => '${_seconds(frenzySeconds(p))} long',
    extraSpicy => '${_times(frenzyMultiplier(p))} fats',
    twoFatties => '${_percent(twinChance(p))} chance',
    snackRain => '${snacksPerRain(p)} snacks, ${_times(snackSeconds(p) / 3)} filling',
    orbitingSnacks => '${orbiters(p)} snacks',
    bellyWobble => 'worth ${wobbleTaps(p).toStringAsFixed(1)} taps',
    wheelOfFat => '${_times(wheelBoost(p))} prizes, every ${wheelWait(p).round()}s',
    luckyFattie => '+${(luck(p) * 100).round()}% luck',
    dare => '${_percent(dareChance(p))} to win',
    leftovers => '${_percent(leftoversChance(p))} chance',
  };
}

/// Two maxed upgrades that belong together turn into something special.
enum Evolution {
  unstoppableRoast(
    'Unstoppable Roast',
    '🌋',
    Upgrade.megafat,
    Upgrade.nonstopNagging,
    'At full combo, every tap is a MEGAFAT.',
  ),
  allYouCanEat(
    'All You Can Eat',
    '🍱',
    Upgrade.secondHelping,
    Upgrade.twoFatties,
    'Frenzies pile up: each one adds its whole multiplier.',
  ),
  buffetStorm(
    'Buffet Storm',
    '🌀',
    Upgrade.snackRain,
    Upgrade.orbitingSnacks,
    'Snacks you catch join the orbit for 20 seconds.',
  ),
  jackpot('Jackpot', '🎰', Upgrade.luckyFattie, Upgrade.wheelOfFat, 'The wheel can give free upgrade cards.');

  const Evolution(this.label, this.emoji, this.first, this.second, this.blurb);
  final String label;
  final String emoji;
  final Upgrade first;
  final Upgrade second;
  final String blurb;
}

/// Cards that never run out, so there is always something to pick however long the game goes on.
enum Treat {
  extraHelping('Extra Helping', '🍚', 'Everything earns more, for good.'),
  quickBite('Quick Bite', '🥟', 'A pile of fats, right now.'),
  familyMeal('Family Meal', '🍲', 'Free copies of your best helper.'),
  pickySpoon('Picky Spoon', '🍴', 'More rerolls.');

  const Treat(this.label, this.emoji, this.blurb);
  final String label;
  final String emoji;
  final String blurb;

  static double helpingMultiplier(double strength) => math.pow(1.25, strength).toDouble();
  static double biteSeconds(double strength) => 120 * strength;
  static int mealSize(double strength) => (3 * strength).ceil();
  static int spoons(double strength) => (2 * strength).ceil();

  String stat(double strength) => switch (this) {
    extraHelping => '${_times(helpingMultiplier(strength))} all fats',
    quickBite => '${(biteSeconds(strength) / 60).round()} minutes of fats',
    familyMeal => '+${mealSize(strength)} helpers',
    pickySpoon => '+${spoons(strength)} rerolls',
  };
}

/// The second effect on Legendary and Rainbow cards.
enum CardBonus {
  frenzy('Starts a frenzy'),
  extraLevel('Improves another upgrade'),
  snacks('Makes it rain snacks'),
  bigger('×1.25 all fats, for good');

  const CardBonus(this.label);
  final String label;

  static const biggerMultiplier = 1.25;
}

/// Things that earn fats by themselves.
enum Helper {
  matcha('Matcha', '🍵', 25, 0.5),
  yochi('Yochi', '🍦', 250, 4),
  pepperLunch('Pepper Lunch', '🍛', 3000, 30),
  watermelon('Watermelon', '🍉', 40000, 260),
  prawnSoup('Prawn Soup', '🍤', 600000, 2400),
  fancyDinner('Fancy Dinner', '🥩', 1e7, 25000);

  const Helper(this.label, this.emoji, this.baseCost, this.baseRate);
  final String label;
  final String emoji;
  final double baseCost;

  /// Fats a second for one, before milestones.
  final double baseRate;

  static const growth = 1.15;

  /// Owning this many doubles the helper; after the last one, so does every further 50.
  static const milestones = [10, 25, 50, 100];

  static int milestonesReached(int owned) {
    final early = milestones.where((m) => owned >= m).length;
    return owned <= milestones.last ? early : early + (owned - milestones.last) ~/ 50;
  }

  static int nextMilestone(int owned) =>
      milestones.where((m) => m > owned).firstOrNull ?? milestones.last + ((owned - milestones.last) ~/ 50 + 1) * 50;

  // 2.0, not 2: whole-number powers overflow to 0.
  double rate(int owned) => baseRate * owned * math.pow(2.0, milestonesReached(owned));

  /// The cost of [count] more when [owned] are owned already.
  double cost(int owned, [int count = 1]) =>
      baseCost * math.pow(growth, owned) * (math.pow(growth, count) - 1) / (growth - 1);

  /// How many can be bought with [fats].
  int affordable(int owned, double fats) {
    final n = (math.log(fats * (growth - 1) / (baseCost * math.pow(growth, owned)) + 1) / math.log(growth)).floor();
    // Rounding can put the answer one out either way.
    if (n > 0 && cost(owned, n) > fats) return n - 1;
    return math.max(0, n);
  }
}

/// Permanent perks bought with Love Handles, which survive every Food Coma.
enum Perk {
  bigBoned('Big Boned', '🦴', 'All fats ×1.5 for each level.', 50),
  headStart('Head Start', '🏃', 'Start with 2 more upgrade cards after a Food Coma.', 5),
  secondStomach('Second Stomach', '🎒', 'Room for one more upgrade.', 4),
  bornLucky('Born Lucky', '🌈', 'Rarer upgrade cards.', 10),
  midnightSnacks('Midnight Snacks', '🌙', 'Helpers earn 10% more, for 2 more hours, while you are away.', 5),
  pickyEater('Picky Eater', '😤', '2 more rerolls and 1 more banish every new size.', 5);

  const Perk(this.label, this.emoji, this.blurb, this.maxLevel);
  final String label;
  final String emoji;
  final String blurb;
  final int maxLevel;

  /// Love Handles for the next level when [owned] levels are owned.
  int cost(int owned) => owned + 1;
}

/// What the Wheel of Fat can land on, in the order they sit on the wheel.
enum WheelPrize {
  snack('Snack', '🍪', 30),
  frenzy('FATTIE TIME', '🎉', 16),
  feast('Feast', '🍗', 20),
  rain('Snack Rain', '🍩', 16),
  reroll('Reroll', '🔄', 12),
  jackpot('JACKPOT', '💰', 6),
  card('Free card', '🃏', 20);

  const WheelPrize(this.label, this.emoji, this.weight);
  final String label;
  final String emoji;
  final double weight;
}

/// Panda sizes: a new one every [levelsEach] levels.
abstract final class PandaSize {
  static const levelsEach = 10;
  static const names = [
    'Little Fattie',
    'Round Fattie',
    'Rounder Fattie',
    'Giant Tomato',
    'Square Watermelon',
    'Mega Fattie',
    'Fattie Pte Ltd',
    'Absolute Unit',
    'Small Moon',
    'Fattie Galaxy',
  ];

  static int indexFor(int level) => (level - 1) ~/ levelsEach;

  static String nameFor(int level) {
    final i = indexFor(level);
    return i < names.length ? names[i] : '${names.last} ${i - names.length + 2}';
  }

  /// How fat the panda looks: 0 at the start, always growing and never quite reaching 1.
  static double fatness(int level) => 1 - 1 / (1 + (level - 1) / 28);
}
