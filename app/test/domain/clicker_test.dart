import 'dart:convert';
import 'dart:math';

import 'package:bamboozled/data/clicker/clicker_store.dart';
import 'package:bamboozled/domain/clicker/big_number.dart';
import 'package:bamboozled/domain/clicker/clicker_defs.dart';
import 'package:bamboozled/domain/clicker/clicker_engine.dart';
import 'package:bamboozled/domain/clicker/clicker_state.dart';
import 'package:flutter_test/flutter_test.dart';

ClickerEngine engine({ClickerState? state, int seed = 1}) =>
    ClickerEngine(state ?? ClickerState(), random: Random(seed));

ClickerState owning(Map<Upgrade, double> powers, {int level = 1}) =>
    ClickerState()..upgrades = {for (final e in powers.entries) e.key: OwnedUpgrade(level, e.value)};

List<ClickerEventType> events(ClickerEngine e) => [for (final x in e.takeEvents()) x.type];

/// Runs [seconds] of game time in small steps.
void run(ClickerEngine e, double seconds, {void Function()? each}) {
  for (var i = 0; i < seconds * 20; i++) {
    e.tick(0.05);
    each?.call();
  }
}

void offer(ClickerEngine e, OfferCard card) => e.state
  ..pending = 1
  ..offer = [card];

void main() {
  group('big numbers', () {
    for (final (n, text) in [
      (0.0, '0'),
      (1.5, '1.5'),
      (7.0, '7'),
      (12.9, '12'),
      (999.0, '999'),
      (1000.0, '1.00K'),
      (45600.0, '45.6K'),
      (999999.0, '999K'),
      (1.5e9, '1.50B'),
      (2e33, '2.00Dc'),
      (2e36, '2.00e36'),
      (1.234e45, '1.23e45'),
    ]) {
      test('$n is "$text"', () => expect(formatFats(n), text));
    }

    test('fats never reach infinity, which could not be saved', () {
      final e = engine(state: ClickerState()..helpers = {Helper.fancyDinner: 5000});
      expect(e.perSecond, greaterThan(1e30));
      e.tick(1e290);
      expect(e.state.fats, maxFats);
      expect(() => jsonEncode(e.state.toJson()), returnsNormally);
    });
  });

  group('tapping', () {
    test('a tap earns 1 to start with, and fills the belly', () {
      final e = engine()..tap();
      expect(e.state.fats, 1);
      expect(e.state.taps, 1);
      expect(e.state.belly, 1);
      expect(events(e), [ClickerEventType.tap]);
    });

    test('helpers make taps worth more, so tapping always matters', () {
      final e = engine(state: ClickerState()..helpers = {Helper.pepperLunch: 10});
      expect(e.tapValue, closeTo(1 + e.perSecond * ClickerEngine.tapShare, 1e-9));
    });

    test('10 taps reach level 2 and deal 3 cards', () {
      final e = engine();
      for (var i = 0; i < 10; i++) {
        e.tap();
      }
      expect(e.state.level, 2);
      expect(e.state.pending, 1);
      expect(e.state.offer, hasLength(3));
      expect({for (final c in e.state.offer) c.label}, hasLength(3), reason: 'no two cards the same');
    });

    test('a combo builds with taps and drains after a pause', () {
      final e = engine(state: owning({Upgrade.nonstopNagging: 2}));
      for (var i = 0; i < ClickerEngine.comboTaps; i++) {
        e.tap();
      }
      expect(e.comboFill, 1);
      expect(e.comboMultiplier, closeTo(1.69, 0.001));
      expect(events(e), contains(ClickerEventType.fullCombo));
      run(e, 1.4);
      expect(e.comboFill, 1);
      run(e, 4);
      expect(e.comboFill, 0);
      expect(e.comboMultiplier, 1);
    });

    test('holding only taps with Lazy Finger', () {
      final plain = engine()..holding = true;
      run(plain, 2);
      expect(plain.state.taps, 0);
      final lazy = engine(state: owning({Upgrade.lazyFinger: 1}))..holding = true;
      run(lazy, 2);
      expect(lazy.state.taps, inInclusiveRange(8, 10));
    });

    test('orbiting snacks tap by themselves', () {
      final e = engine(state: owning({Upgrade.orbitingSnacks: 3}));
      expect(e.orbiters, 4);
      run(e, 2);
      expect(e.state.fats, inInclusiveRange(3, 4));
    });

    test('every 20th tap wobbles', () {
      final e = engine(state: owning({Upgrade.bellyWobble: 1}));
      for (var i = 0; i < 19; i++) {
        e.tap();
      }
      expect(events(e), isNot(contains(ClickerEventType.shockwave)));
      e.tap();
      expect(events(e), contains(ClickerEventType.shockwave));
    });
  });

  group('every upgrade is felt', () {
    for (final u in Upgrade.values) {
      test('${u.label} does something the moment it is picked', () {
        final e = engine(state: ClickerState()..helpers = {Helper.matcha: 5});
        offer(e, OfferCard.upgrade(u, ClickRarity.common));
        e.pick(e.state.offer.single);
        expect(e.state.upgrades[u]!.level, greaterThanOrEqualTo(1));
        expect(events(e).toSet()..remove(ClickerEventType.picked), isNotEmpty);
        expect(u.look, isNotEmpty);
      });

      test('${u.label} shows a change on every card, at every level and rarity', () {
        final strengths = [for (final r in ClickRarity.values) r.strength];
        // Everything it can have before its last level: up to four cards of any rarity.
        var before = {for (final s in strengths) s};
        for (var level = 1; level < Upgrade.maxLevel; level++) {
          for (final power in before) {
            for (final s in strengths) {
              expect(u.stat(power + s), isNot(u.stat(power)), reason: '$power + $s');
            }
          }
          before = {for (final p in before) ...strengths.map((s) => p + s)};
        }
      });
    }

    test('number upgrades add at least a quarter each time', () {
      for (final f in [Upgrade.tapMultiplier, Upgrade.comboMultiplier, Upgrade.frenzyMultiplier, Upgrade.wheelBoost]) {
        for (var p = 0.0; p < 20; p++) {
          expect(f(p + 1) / f(p), greaterThanOrEqualTo(1.25 - 1e-9));
        }
      }
    });
  });

  group('frenzies', () {
    test('the first button turns up after 20 seconds, and goes away if ignored', () {
      final e = engine();
      run(e, 19.5);
      expect(e.frenzyButtons, isEmpty);
      run(e, 1);
      expect(e.frenzyButtons, hasLength(1));
      run(e, 10);
      expect(e.frenzyButtons, isEmpty);
    });

    test('pressing it multiplies everything by 5 for 10 seconds', () {
      final e = engine(state: ClickerState()..helpers = {Helper.matcha: 4});
      run(e, 20.5);
      final before = e.perSecond;
      e.pressFrenzy(e.frenzyButtons.single.id);
      expect(e.perSecond, before * 5);
      expect(e.frenzied, isTrue);
      run(e, 10.1);
      expect(e.frenzied, isFalse);
      expect(e.perSecond, before);
      expect(events(e), containsAllInOrder([ClickerEventType.frenzyStart, ClickerEventType.frenzyEnd]));
    });

    test('pressing a button that has gone does nothing', () {
      final e = engine()..pressFrenzy(99);
      expect(e.frenzied, isFalse);
    });

    test('a second one makes it longer, and only stronger with All You Can Eat', () {
      final e = engine()
        ..startFrenzy()
        ..startFrenzy();
      expect(e.frenzyLeft, 20);
      expect(e.frenzyMultiplier, 5);
      final stacked = engine(state: ClickerState()..evolutions = {Evolution.allYouCanEat})
        ..startFrenzy()
        ..startFrenzy();
      expect(stacked.frenzyMultiplier, 10);
    });

    test('tapping stretches one with Second Helping, but not forever', () {
      final e = engine(state: owning({Upgrade.secondHelping: 5}))..startFrenzy();
      final before = e.frenzyLeft;
      for (var i = 0; i < 1000; i++) {
        e.tap();
      }
      expect(e.frenzyLeft, closeTo(before * 1.4, 0.001));
    });
  });

  group('toys and chance', () {
    test('snacks fall, and pay when caught', () {
      final e = engine(state: owning({Upgrade.snackRain: 1}));
      run(e, 22);
      expect(e.snacks, isNotEmpty);
      final before = e.state.fats;
      final id = e.snacks.first.id;
      e.catchSnack(id);
      expect(e.state.fats, greaterThan(before));
      expect(e.snacks.any((s) => s.id == id), isFalse);
      e.catchSnack(id);
      run(e, 14);
      expect(e.snacks, isEmpty, reason: 'missed ones fall off the bottom');
    });

    test('Buffet Storm puts caught snacks in orbit for 20 seconds', () {
      final e = engine(state: ClickerState()..evolutions = {Evolution.buffetStorm});
      e.showOff(Upgrade.snackRain);
      offer(e, const OfferCard.treat(Treat.pickySpoon, ClickRarity.legendary, bonus: CardBonus.snacks));
      e.pick(e.state.offer.single);
      e.catchSnack(e.snacks.first.id);
      expect(e.orbiters, 1);
      run(e, 21);
      expect(e.orbiters, 0);
    });

    test('the wheel gives every prize it shows', () {
      final got = <WheelPrize>{};
      for (var seed = 0; seed < 200; seed++) {
        final e = engine(seed: seed, state: owning({Upgrade.wheelOfFat: 1})..evolutions = {Evolution.jackpot});
        expect(e.spinWheel(), isNull, reason: 'there is no wheel yet');
        run(e, 60);
        expect(e.wheelWaiting, isTrue);
        final (fats, rerolls, pending) = (e.state.fats, e.state.rerolls, e.state.pending);
        final prize = e.spinWheel()!;
        e.claimWheel();
        got.add(prize);
        switch (prize) {
          case WheelPrize.snack || WheelPrize.feast || WheelPrize.jackpot:
            expect(e.state.fats, greaterThan(fats));
          case WheelPrize.frenzy:
            expect(e.frenzied, isTrue);
          case WheelPrize.rain:
            expect(e.snacks, isNotEmpty);
          case WheelPrize.reroll:
            expect(e.state.rerolls, rerolls + 1);
          case WheelPrize.card:
            expect(e.state.pending, pending + 1);
        }
        e.claimWheel(); // Nothing more to claim.
      }
      expect(got, WheelPrize.values.toSet());
    });

    test('without Jackpot the wheel has no free card', () {
      expect(engine().wheelPrizes, isNot(contains(WheelPrize.card)));
    });

    test('a dare doubles the card or loses it', () {
      final results = <int>{};
      for (var seed = 0; seed < 40; seed++) {
        final e = engine(seed: seed, state: owning({Upgrade.dare: 1}));
        offer(e, const OfferCard.upgrade(Upgrade.heavyHand, ClickRarity.common));
        e.pick(e.state.offer.single, dared: true);
        results.add(e.state.upgrades[Upgrade.heavyHand]?.level ?? 0);
      }
      expect(results, {0, 2});
    });

    test('leftovers with nothing left to improve give fats', () {
      final e = engine(state: owning({Upgrade.leftovers: 5}, level: 5));
      e.showOff(Upgrade.leftovers);
      expect(e.state.fats, greaterThan(0));
    });
  });

  group('cards', () {
    test('rarities come up about as often as they should', () {
      final e = engine();
      final counts = <ClickRarity, int>{};
      for (var i = 0; i < 20000; i++) {
        counts.update(e.rollRarity(), (n) => n + 1, ifAbsent: () => 1);
      }
      for (final r in ClickRarity.values) {
        expect(counts[r]! / 200, closeTo(r.weight, r.weight * 0.3), reason: r.label);
      }
    });

    test('luck makes rare cards likelier', () {
      double good(ClickerEngine e) {
        var n = 0;
        for (var i = 0; i < 5000; i++) {
          if (e.rollRarity().index >= ClickRarity.epic.index) n++;
        }
        return n / 5000;
      }

      expect(good(engine(state: owning({Upgrade.luckyFattie: 5}))), greaterThan(good(engine()) * 1.5));
    });

    test('8 offers with nothing Epic guarantee one', () {
      for (var seed = 0; seed < 30; seed++) {
        final e = engine(
          seed: seed,
          state: ClickerState()
            ..dryOffers = ClickerEngine.pityAfter
            ..pending = 1,
        );
        expect(e.state.offer.any((c) => c.rarity.index >= ClickRarity.epic.index), isTrue);
        expect(e.state.dryOffers, 0);
      }
    });

    test('rerolling and banishing use up their counts, and banished upgrades stay away', () {
      final e = engine(state: ClickerState()..pending = 1);
      final first = e.state.offer;
      e.reroll();
      expect(e.state.offer, isNot(same(first)));
      expect(e.state.rerolls, 1);
      final gone = e.state.offer.first.upgrade!;
      e.banish(gone);
      expect(e.state.banishes, 0);
      e.state.rerolls = 100;
      for (var i = 0; i < 100; i++) {
        expect(e.state.offer.map((c) => c.upgrade), isNot(contains(gone)));
        e.reroll();
      }
      final offer = e.state.offer;
      e
        ..reroll()
        ..banish(offer.first.upgrade!);
      expect(e.state.offer, same(offer), reason: 'there are none left');
    });

    test('only a card on offer can be picked', () {
      final e = engine()..pick(const OfferCard.upgrade(Upgrade.dare, ClickRarity.rainbow));
      expect(e.state.upgrades, isEmpty);
    });

    test('with all 8 places taken, only owned upgrades are offered', () {
      final mine = Upgrade.values.take(8).toSet();
      final e = engine(state: owning({for (final u in mine) u: 1})..pending = 1);
      e.state.rerolls = 50;
      for (var i = 0; i < 50; i++) {
        expect(mine.containsAll([for (final c in e.state.offer) c.upgrade]), isTrue);
        e.reroll();
      }
      expect(engine(state: ClickerState()..level = 11).slots, 9);
    });

    for (final evolution in Evolution.values) {
      test('${evolution.label} is offered once both halves are maxed', () {
        final state = owning({evolution.first: 5, evolution.second: 5}, level: 5)..pending = 1;
        final e = engine(state: state);
        expect(e.state.offer.first.evolution, evolution);
        e.pick(e.state.offer.first);
        expect(e.state.evolutions, {evolution});
        expect(e.readyEvolutions, isEmpty);
        expect(events(e), contains(ClickerEventType.evolved));
      });
    }

    test('with Unstoppable Roast a full combo makes every tap a MEGAFAT', () {
      final e = engine(state: owning({Upgrade.nonstopNagging: 1})..evolutions = {Evolution.unstoppableRoast});
      e.showOff(Upgrade.nonstopNagging);
      events(e);
      for (var i = 0; i < 10; i++) {
        e.tap();
      }
      expect(events(e).where((t) => t != ClickerEventType.levelUp), everyElement(ClickerEventType.megaTap));
    });

    test('when everything is maxed there are still cards', () {
      final e = engine(
        state: owning({for (final u in Upgrade.values) u: 5}, level: 5)
          ..evolutions = Evolution.values.toSet()
          ..pending = 30,
      );
      while (e.state.pending > 0) {
        expect(e.state.offer.length, inInclusiveRange(3, 4));
        expect(e.state.offer.every((c) => c.treat != null), isTrue);
        e.pick(e.state.offer.first);
      }
    });

    test('each treat does what it says', () {
      ClickerEngine take(Treat t) {
        final e = engine(state: ClickerState()..helpers = {Helper.yochi: 3});
        offer(e, OfferCard.treat(t, ClickRarity.epic));
        return e..pick(e.state.offer.single);
      }

      expect(take(Treat.extraHelping).state.extra, closeTo(1.5625, 1e-9));
      expect(take(Treat.quickBite).state.fats, greaterThan(240 * 12));
      expect(take(Treat.familyMeal).state.owned(Helper.yochi), 9);
      expect(take(Treat.pickySpoon).state.rerolls, 6);
    });

    test('each bonus does what it says', () {
      ClickerEngine take(CardBonus b) {
        final e = engine(state: owning({Upgrade.megafat: 1}));
        offer(e, OfferCard.treat(Treat.pickySpoon, ClickRarity.legendary, bonus: b));
        return e..pick(e.state.offer.single);
      }

      expect(take(CardBonus.frenzy).frenzied, isTrue);
      expect(take(CardBonus.extraLevel).state.upgrades[Upgrade.megafat]!.level, 2);
      expect(take(CardBonus.snacks).snacks, hasLength(15));
      expect(take(CardBonus.bigger).state.extra, 1.25);
    });

    test('a new size every 10 levels, with more rerolls and another banish', () {
      final e = engine(
        state: ClickerState()
          ..level = 10
          ..belly = 1000,
      );
      e.tap();
      expect(e.state.level, greaterThan(10));
      expect((e.state.rerolls, e.state.banishes), (4, 2));
      expect(events(e), contains(ClickerEventType.newSize));
      expect(PandaSize.nameFor(1), 'Little Fattie');
      expect(PandaSize.nameFor(11), 'Round Fattie');
      expect(PandaSize.nameFor(101), 'Fattie Galaxy 2');
      expect(PandaSize.fatness(1), 0);
      expect(PandaSize.fatness(500), inExclusiveRange(PandaSize.fatness(100), 1));
    });
  });

  group('helpers', () {
    test('cost more each time, and need enough fats', () {
      final e = engine(state: ClickerState()..fats = 30);
      expect(e.buy(Helper.matcha), isTrue);
      expect(e.state.fats, 5);
      expect(e.buy(Helper.matcha), isFalse);
      expect(Helper.matcha.cost(1), closeTo(28.75, 1e-9));
      expect(e.buy(Helper.matcha, 0), isFalse);
    });

    test('Max buys exactly what can be afforded', () {
      for (final fats in [0.0, 24.0, 25.0, 53.75, 1e4, 1e9]) {
        for (final owned in [0, 7, 40]) {
          final n = Helper.matcha.affordable(owned, fats);
          if (n > 0) expect(Helper.matcha.cost(owned, n), lessThanOrEqualTo(fats));
          expect(Helper.matcha.cost(owned, n + 1), greaterThan(fats * (1 - 1e-9)));
        }
      }
    });

    test('double at 10, 25, 50 and 100, then every 50', () {
      expect(
        [
          for (final n in [9, 10, 25, 50, 100, 149, 150, 200]) Helper.milestonesReached(n),
        ],
        [0, 1, 2, 3, 4, 4, 5, 6],
      );
      expect(
        [
          for (final n in [0, 10, 99, 100, 149, 150]) Helper.nextMilestone(n),
        ],
        [10, 25, 100, 150, 150, 200],
      );
      final e = engine(state: ClickerState()..helpers = {Helper.matcha: 9});
      e.state.fats = 1e6;
      e.buy(Helper.matcha);
      expect(events(e), contains(ClickerEventType.milestone));
      expect(e.perSecond, 10);
    });

    test('work at half speed while away, for up to 8 hours', () {
      ClickerEngine e() => engine(state: ClickerState()..helpers = {Helper.matcha: 2});
      expect(e().welcomeBack(const Duration(minutes: 1)), 30);
      expect(e().welcomeBack(const Duration(days: 3)), 8 * 3600 / 2);
      expect(e().welcomeBack(const Duration(seconds: -5)), 0, reason: 'the clock was put back');
      final night = e()..state.perks = {Perk.midnightSnacks: 5};
      expect(night.welcomeBack(const Duration(days: 3)), 18 * 3600);
    });
  });

  group('Food Coma', () {
    test('Love Handles start at 1T and each takes more than the last', () {
      expect(ClickerEngine.handlesFor(0), 0);
      expect(ClickerEngine.handlesFor(9e11), 0);
      expect(ClickerEngine.handlesFor(1e12), 1);
      expect(ClickerEngine.handlesFor(1e15), 8);
      final e = engine(state: ClickerState()..runFats = 1e15);
      expect(ClickerEngine.handlesFor(e.nextHandleAt * 1.0001), 9);
    });

    test('is refused until it is worth something', () {
      final e = engine(state: ClickerState()..fats = 50);
      expect(e.foodComa(), isFalse);
      expect(e.state.fats, 50);
    });

    test('never happens by itself: the game goes on however much is earned', () {
      final e = engine(
        state: ClickerState()
          ..level = 300
          ..runFats = 1e60
          ..fats = 1e60,
      );
      run(e, 30, each: e.tap);
      expect(e.state.comas, 0);
      expect(e.state.fats, greaterThanOrEqualTo(1e60));
    });

    test('starts again but keeps Love Handles, perks and lifetime totals', () {
      final e = engine(
        state: owning({Upgrade.dare: 3})
          ..fats = 1e15
          ..runFats = 1e15
          ..totalFats = 2e15
          ..taps = 77
          ..level = 40
          ..helpers = {Helper.matcha: 50}
          ..perks = {Perk.headStart: 1, Perk.pickyEater: 1},
      )..startFrenzy();
      expect(e.foodComa(), isTrue);
      final s = e.state;
      expect((s.handles, s.comas, s.fats, s.level, s.taps, s.totalFats), (8, 1, 0, 1, 77, 2e15));
      expect(s.helpers, isEmpty);
      expect(s.upgrades, isEmpty);
      expect(s.perks, {Perk.headStart: 1, Perk.pickyEater: 1});
      expect((s.pending, s.rerolls, s.banishes), (2, 4, 2));
      expect(s.offer, isNotEmpty);
      expect(e.frenzied, isFalse);
    });

    test('perks cost more each level and stop at their limit', () {
      final e = engine(state: ClickerState()..handles = 3);
      final tap = e.tapValue;
      expect(e.buyPerk(Perk.bigBoned), isTrue);
      expect(e.tapValue, tap * 1.5);
      expect(e.buyPerk(Perk.bigBoned), isTrue);
      expect(e.state.handles, 0);
      expect(e.buyPerk(Perk.bigBoned), isFalse);
      e.state
        ..handles = 99
        ..perks = {Perk.secondStomach: Perk.secondStomach.maxLevel};
      expect(e.buyPerk(Perk.secondStomach), isFalse);
      expect(e.slots, 12);
    });
  });

  group('saving', () {
    test('everything survives a round trip', () {
      final s = owning({Upgrade.dare: 3.5}, level: 2)
        ..fats = 1.5e40
        ..runFats = 2e40
        ..totalFats = 3e40
        ..belly = 4.25
        ..level = 12
        ..pending = 1
        ..helpers = {Helper.yochi: 3}
        ..evolutions = {Evolution.jackpot}
        ..banished = {Upgrade.megafat}
        ..rerolls = 5
        ..banishes = 0
        ..extra = 1.25
        ..dryOffers = 4
        ..offer = [
          const OfferCard.upgrade(Upgrade.dare, ClickRarity.legendary, bonus: CardBonus.snacks),
          const OfferCard.evolution(Evolution.buffetStorm),
          const OfferCard.treat(Treat.quickBite, ClickRarity.rare),
        ]
        ..taps = 9
        ..frenzies = 2
        ..handles = 6
        ..perks = {Perk.bornLucky: 2}
        ..comas = 1
        ..lastSeen = DateTime(2026, 10, 8, 9);
      final text = jsonEncode(s.toJson());
      final back = ClickerStore.decode(text);
      expect(jsonEncode(back.toJson()), text);
      expect(back.offer.map((c) => c.label), ['Dare', 'Buffet Storm', 'Quick Bite']);
    });

    test('a missing or broken save starts a new game', () {
      for (final bad in [null, '', '{', '[]', '{"helpers": 3}']) {
        expect(ClickerStore.decode(bad).fats, 0);
      }
    });

    test('names from a newer version are skipped', () {
      final s = ClickerStore.decode(
        '{"fats": 5, "helpers": {"cake": 2, "matcha": 1}, "upgrades": {"zoom": [1, 1]}, '
        '"offer": [{"u": "zoom", "r": "rare"}, {"u": "dare", "r": "shiny"}]}',
      );
      expect(s.fats, 5);
      expect(s.helpers, {Helper.matcha: 1});
      expect(s.upgrades, isEmpty);
      expect(s.offer, isEmpty);
    });
  });

  // A stand-in player: taps 5 times a second for 45 seconds of every minute, catches what turns up,
  // takes the rarest card and buys the best-value helper. Checks the pace, not exact numbers.
  test('pacing: quick at first, no walls, and about 20 minutes to the first Love Handle', () {
    final firstHandle = <double>[];
    for (final seed in [1, 2, 3]) {
      final e = engine(seed: seed);
      final s = e.state;
      final levelAt = <int, double>{};
      double? handle;
      var best = 0.0;
      for (var step = 1; step <= 40 * 60 * 10; step++) {
        final t = step / 10;
        e.tick(0.1);
        if (t % 60 < 45 && step.isEven) e.tap();
        for (final b in List.of(e.frenzyButtons)) {
          if (b.left < 8) e.pressFrenzy(b.id);
        }
        if (e.snacks.isNotEmpty && step % 5 == 0) e.catchSnack(e.snacks.first.id);
        if (e.wheelWaiting) {
          e
            ..spinWheel()
            ..claimWheel();
        }
        while (s.pending > 0) {
          e.pick(s.offer.reduce((a, b) => b.rarity.index > a.rarity.index ? b : a));
        }
        Helper? buy;
        best = 0;
        for (final h in Helper.values) {
          final cost = h.cost(s.owned(h));
          final value = (h.rate(s.owned(h) + 1) - h.rate(s.owned(h))) / cost;
          if (cost <= s.fats + e.worth(30) && value > best) (buy, best) = (h, value);
        }
        if (buy != null) e.buy(buy);
        e.takeEvents();
        levelAt.putIfAbsent(s.level, () => t);
        if (e.handlesOnComa > 0) handle ??= t / 60;
      }
      expect(levelAt[2], lessThan(5));
      expect(levelAt[6], lessThan(120));
      expect(s.level, inInclusiveRange(28, 60), reason: 'seed $seed');
      firstHandle.add(handle!);
    }
    expect(firstHandle, everyElement(inInclusiveRange(12, 35)));
  });
}
