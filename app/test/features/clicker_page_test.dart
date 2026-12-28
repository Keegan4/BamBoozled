import 'dart:convert';
import 'dart:math';

import 'package:bamboozled/data/clicker/clicker_store.dart';
import 'package:bamboozled/data/providers.dart';
import 'package:bamboozled/domain/clicker/clicker_defs.dart';
import 'package:bamboozled/domain/clicker/clicker_engine.dart';
import 'package:bamboozled/domain/clicker/clicker_state.dart';
import 'package:bamboozled/features/clicker/clicker_fx.dart';
import 'package:bamboozled/features/clicker/clicker_game.dart';
import 'package:bamboozled/features/clicker/widgets/level_up_cards.dart';
import 'package:bamboozled/features/clicker/widgets/rainbow.dart';
import 'package:bamboozled/features/clicker/widgets/stage.dart';
import 'package:bamboozled/features/clicker/widgets/wheel_of_fat.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

const phone = Size(412, 915);
final button = find.byKey(const ValueKey('fat-button'));

/// Opens the Clicker tab on a saved game.
Future<TestApp> open(WidgetTester tester, {ClickerState? state, Size size = phone, DateTime? now}) async {
  final app = await TestApp.create(withSampleTasks: false);
  if (state != null) await app.db.setSetting(ClickerStore.key, jsonEncode(state.toJson()));
  await app.pump(
    tester,
    size: size,
    location: '/clicker',
    overrides: [
      clickerRandomProvider.overrideWithValue(Random(1)),
      clickerNowProvider.overrideWithValue(() => now ?? testNow),
    ],
  );
  return app;
}

Future<ClickerState> saved(WidgetTester tester, TestApp app) async =>
    (await tester.runAsync(() => ClickerStore(app.db).load()))!;

ClickerGame gameOf(WidgetTester tester) => tester.widget<ClickerStage>(find.byType(ClickerStage)).game;

/// Pumps frames for [time]. (pumpAndSettle never settles: the panda is always breathing.)
Future<void> play(WidgetTester tester, Duration time) async {
  for (var t = Duration.zero; t < time; t += const Duration(milliseconds: 50)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('tapping the panda earns fats and calls it fat', (tester) async {
    final app = await open(tester);
    expect(find.text('0 fats'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(button);
    }
    expect(gameOf(tester).fx.words.map((w) => w.text), everyElement(contains('+1')));
    await play(tester, const Duration(milliseconds: 200));
    expect(find.text('3 fats'), findsOneWidget);
    expect(find.text('Level 1 · Little Fattie'), findsOneWidget);
    await app.dispose(tester);
  });

  testWidgets('it can be played from the keyboard and with a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    tester.semantics.tap(find.semantics.byLabel('Fat Clicker. Tap the panda'));
    await play(tester, const Duration(milliseconds: 200));
    expect(find.text('3 fats'), findsOneWidget);
    handle.dispose();
    await app.dispose(tester);
  });

  testWidgets('levelling up offers cards, which ignore taps at first', (tester) async {
    final app = await open(tester);
    for (var i = 0; i < 10; i++) {
      await tester.tap(button);
    }
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('LEVEL UP!'), findsOneWidget);
    final cards = find.byType(UpgradeCardTile);
    expect(cards, findsNWidgets(3));

    await tester.tap(cards.at(1), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(cards, findsNWidgets(3), reason: 'still locked');

    await play(tester, const Duration(milliseconds: 700));
    final picked = tester.widget<UpgradeCardTile>(cards.at(1)).card;
    await tester.tap(cards.at(1));
    await play(tester, const Duration(milliseconds: 200));
    expect(find.text('LEVEL UP!'), findsNothing);
    expect(gameOf(tester).state.has(picked.upgrade!), isTrue);

    await tester.tap(find.text('Upgrades'));
    await play(tester, const Duration(milliseconds: 100));
    expect(find.text(picked.label), findsWidgets);
    await app.dispose(tester);
  });

  testWidgets('cards can be rerolled, banished and dared', (tester) async {
    final app = await open(
      tester,
      state: ClickerState()
        ..pending = 2
        ..level = 3
        ..rerolls = 1
        ..upgrades = {Upgrade.dare: const OwnedUpgrade(1, 1)},
    );
    await play(tester, const Duration(milliseconds: 700));
    expect(find.text('Pick a card · 1 more after this'), findsOneWidget);
    final game = gameOf(tester);

    await tester.tap(find.text('Reroll (1)'));
    await play(tester, const Duration(milliseconds: 700));
    expect(game.state.rerolls, 0);

    await tester.tap(find.text('Banish (1)'));
    await play(tester, const Duration(milliseconds: 100));
    expect(find.text('Pick a card you never want to see again'), findsOneWidget);
    final unwanted = game.state.offer.first.upgrade!;
    await tester.tap(find.byType(UpgradeCardTile).first);
    await play(tester, const Duration(milliseconds: 700));
    expect(game.state.banished, {unwanted});
    expect(game.state.pending, 2);

    await tester.tap(find.textContaining('Dare ('));
    await play(tester, const Duration(milliseconds: 100));
    await tester.tap(find.byType(UpgradeCardTile).first);
    expect(game.fx.announcement, isNotNull);
    await play(tester, const Duration(milliseconds: 700));
    expect(game.state.pending, 1);
    await app.dispose(tester);
  });

  testWidgets('every rarity, treat and evolution card fits and says what it does', (tester) async {
    for (final size in [phone, const Size(360, 640), const Size(1280, 860)]) {
      final app = await open(
        tester,
        size: size,
        state: ClickerState()
          ..pending = 1
          ..upgrades = {Upgrade.megafat: const OwnedUpgrade(4, 6)}
          ..offer = [
            const OfferCard.upgrade(Upgrade.megafat, ClickRarity.epic),
            const OfferCard.evolution(Evolution.buffetStorm),
            const OfferCard.treat(Treat.quickBite, ClickRarity.rainbow, bonus: CardBonus.frenzy),
            const OfferCard.upgrade(Upgrade.snackRain, ClickRarity.legendary, bonus: CardBonus.bigger),
          ],
      );
      await play(tester, const Duration(seconds: 1));
      expect(find.text('Epic · Level 4 → 5'), findsOneWidget);
      expect(find.text('22% chance  →  28% chance'), findsOneWidget);
      expect(find.text('EVOLUTION'), findsOneWidget);
      expect(find.text('10 minutes of fats'), findsOneWidget);
      expect(find.text('✨ ×1.25 all fats, for good'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await app.dispose(tester);
    }
  });

  testWidgets('a frenzy button can be pressed, and cards wait until it ends', (tester) async {
    final app = await open(tester);
    await play(tester, const Duration(seconds: 21));
    final frenzy = find.text('FATTIE\nTIME!');
    expect(frenzy, findsOneWidget);
    await tester.tap(frenzy);
    await play(tester, const Duration(milliseconds: 300));
    expect(find.text('FATTIE TIME ×5'), findsOneWidget);
    expect(find.text('FATTIE TIME!'), findsOneWidget);
    // Catching it gave enough to level up, but the cards hold off.
    expect(find.text('Level up (1)'), findsOneWidget);
    expect(find.text('LEVEL UP!'), findsNothing);
    // They can still be opened by hand.
    await tester.tap(find.text('Level up (1)'));
    await play(tester, const Duration(milliseconds: 700));
    expect(find.text('LEVEL UP!'), findsOneWidget);
    final left = gameOf(tester).engine.frenzyLeft;
    await play(tester, const Duration(seconds: 1));
    expect(gameOf(tester).engine.frenzyLeft, left, reason: 'the frenzy waits while you choose');
    await app.dispose(tester);
  });

  testWidgets('the Wheel of Fat spins and gives its prize', (tester) async {
    final app = await open(tester);
    final game = gameOf(tester);
    game.act((e) => e.showOff(Upgrade.wheelOfFat));
    await play(tester, const Duration(milliseconds: 100));
    await tester.tap(find.byTooltip('Spin the Wheel of Fat'));
    await play(tester, const Duration(milliseconds: 200));
    expect(find.text('WHEEL OF FAT'), findsOneWidget);
    final prize = game.engine.wheelPrize!;
    await play(tester, const Duration(milliseconds: 3000));
    expect(find.text('${prize.label}!'), findsOneWidget);
    await play(tester, const Duration(seconds: 1));
    expect(find.byType(WheelOfFat), findsNothing);
    expect(game.engine.wheelPrize, isNull);
    await app.dispose(tester);
  });

  testWidgets('falling snacks can be tapped', (tester) async {
    final app = await open(tester);
    final game = gameOf(tester);
    game.act((e) => e.showOff(Upgrade.snackRain));
    game.act((e) => e.state.upgrades[Upgrade.snackRain] = const OwnedUpgrade(1, 1));
    game.act((e) => e.showOff(Upgrade.snackRain));
    await play(tester, const Duration(seconds: 2));
    final before = game.engine.snacks.length;
    final snack = game.engine.snacks.first;
    await tester.tap(find.byKey(ValueKey('snack-${snack.id}')));
    expect(game.engine.snacks, hasLength(before - 1));
    expect(game.fx.words.last.text, startsWith('yum'));
    await app.dispose(tester);
  });

  testWidgets('helpers can be bought one at a time, in tens or as many as possible', (tester) async {
    final app = await open(tester, state: ClickerState()..fats = 5000, size: const Size(1280, 860));
    final game = gameOf(tester);
    final buy = find.byKey(const ValueKey('buy-matcha'));
    expect(find.text('???'), findsOneWidget);
    await tester.tap(buy);
    await play(tester, const Duration(milliseconds: 200));
    expect(find.text('Matcha · 1'), findsOneWidget);
    expect(find.text('Yochi'), findsOneWidget);
    await tester.tap(find.text('×10'));
    await play(tester, const Duration(milliseconds: 200));
    await tester.tap(buy);
    await play(tester, const Duration(milliseconds: 200));
    expect(find.text('Matcha · 11'), findsOneWidget);
    expect(find.textContaining('×2 at 25'), findsOneWidget);
    await tester.tap(find.text('Max'));
    await play(tester, const Duration(milliseconds: 200));
    await tester.tap(buy);
    await play(tester, const Duration(milliseconds: 200));
    expect(game.state.owned(Helper.matcha), greaterThan(11));
    expect(game.state.fats, lessThan(Helper.matcha.cost(game.state.owned(Helper.matcha))));
    await app.dispose(tester);
  });

  testWidgets('the upgrades list shows evolutions, hints and banished cards', (tester) async {
    final app = await open(
      tester,
      size: const Size(1280, 1400),
      state: ClickerState()
        ..helpers = {for (final h in Helper.values) h: 60 * h.index + 5}
        ..upgrades = {for (final u in Upgrade.values) u: const OwnedUpgrade(5, 9)}
        ..evolutions = {Evolution.jackpot}
        ..banished = {Upgrade.dare},
    );
    await tester.tap(find.text('Upgrades'));
    await play(tester, const Duration(milliseconds: 300));
    expect(find.text('Jackpot'), findsOneWidget);
    expect(find.text('Max it with Nonstop Nagging to evolve'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
    await play(tester, const Duration(milliseconds: 300));
    expect(find.text('Banished: Dare'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await app.dispose(tester);
  });

  testWidgets('a Food Coma is optional, asks first, and gives Love Handles for perks', (tester) async {
    final app = await open(
      tester,
      size: const Size(1280, 1100),
      state: ClickerState()
        ..fats = 1e15
        ..runFats = 1e15
        ..level = 40
        ..helpers = {Helper.matcha: 5},
    );
    await tester.tap(find.text('Love Handles'));
    await play(tester, const Duration(milliseconds: 200));
    expect(find.textContaining('Completely optional'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('food-coma')));
    await play(tester, const Duration(milliseconds: 400));
    await tester.tap(find.text('Keep going'));
    await play(tester, const Duration(milliseconds: 400));
    final game = gameOf(tester);
    expect(game.state.level, 40);

    await tester.tap(find.byKey(const ValueKey('food-coma')));
    await play(tester, const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Food Coma').last);
    await play(tester, const Duration(milliseconds: 400));
    expect((game.state.level, game.state.handles), (1, 8));
    expect(game.fx.asleep, isTrue);
    expect(find.text('Not full enough yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('perk-bigBoned')));
    await play(tester, const Duration(milliseconds: 200));
    expect(find.text('Big Boned · 1'), findsOneWidget);
    expect(game.state.handles, 7);
    await app.dispose(tester);
  });

  group('saving', () {
    testWidgets('leaving the tab saves the game, and coming back carries on', (tester) async {
      final app = await open(tester);
      await tester.tap(button);
      await tester.tap(button);
      await tester.tap(find.text('Home'));
      await TestApp.settle(tester);
      final s = await saved(tester, app);
      expect((s.fats, s.lastSeen), (2, testNow));
      await tester.tap(find.text('Clicker'));
      await TestApp.settle(tester);
      expect(find.text('2 fats'), findsOneWidget);
      await app.dispose(tester);
    });

    testWidgets('it saves by itself every 10 seconds, and when the app is hidden', (tester) async {
      final app = await open(tester);
      await tester.tap(button);
      await play(tester, const Duration(seconds: 11));
      expect((await saved(tester, app)).fats, 1);
      await tester.tap(button);
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      expect((await saved(tester, app)).fats, 2);
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await play(tester, const Duration(milliseconds: 100));
      await app.dispose(tester);
    });

    testWidgets('helpers earn while the game is closed', (tester) async {
      final app = await open(
        tester,
        now: testNow.add(const Duration(hours: 1)),
        state: ClickerState()
          ..helpers = {Helper.matcha: 4}
          ..lastSeen = testNow,
      );
      expect(find.text('Welcome back!'), findsOneWidget);
      expect(find.text('Helpers made 3.60K fats'), findsOneWidget);
      await app.dispose(tester);
    });

    testWidgets('leaving while the wheel turns still gives the prize', (tester) async {
      final app = await open(tester);
      final game = gameOf(tester)..act((e) => e.showOff(Upgrade.wheelOfFat));
      game.openWheel();
      await play(tester, const Duration(milliseconds: 200));
      await tester.tap(find.text('Home'));
      await TestApp.settle(tester);
      expect(game.engine.wheelPrize, isNull);
      await app.dispose(tester);
    });
  });

  testWidgets('a late game draws at every size, light and dark, in and out of a frenzy', (tester) async {
    for (final size in [phone, const Size(320, 568), const Size(700, 900), const Size(1440, 1000)]) {
      final app = await open(
        tester,
        size: size,
        state: ClickerState()
          ..level = 130
          ..fats = 1.23e47
          ..helpers = {for (final h in Helper.values) h: 1 + 40 * h.index}
          ..upgrades = {for (final u in Upgrade.values) u: const OwnedUpgrade(5, 14)}
          ..evolutions = Evolution.values.toSet(),
      );
      final game = gameOf(tester);
      for (final u in Upgrade.values) {
        game.act((e) => e.showOff(u));
        await tester.pump(const Duration(milliseconds: 60));
      }
      final hold = await tester.startGesture(tester.getCenter(button) + const Offset(0, 20));
      await play(tester, const Duration(seconds: 2));
      await hold.up();
      expect(game.state.taps, greaterThan(10));
      expect(tester.takeException(), isNull, reason: '$size');
      await app.dispose(tester);
    }
  });

  testWidgets('with reduced motion nothing shakes, flies or spins', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final app = await open(tester, state: ClickerState()..pending = 1);
    final game = gameOf(tester);
    expect(game.fx.still, isTrue);
    await play(tester, const Duration(milliseconds: 700));
    await tester.tap(find.byType(UpgradeCardTile).first);
    game.act((e) => e.showOff(Upgrade.megafat));
    await play(tester, const Duration(milliseconds: 100));
    expect(game.fx.confetti, isEmpty);
    expect(game.fx.shake, 0);
    final word = game.fx.words.last;
    final y = word.y;
    await play(tester, const Duration(milliseconds: 200));
    expect(word.y, y);
    await app.dispose(tester);
  });

  test('every kind of event puts something on screen', () {
    for (final type in ClickerEventType.values) {
      if (type == ClickerEventType.frenzyEnd) continue; // Its effects simply stop.
      final fx = ClickerFx(random: Random(2))
        ..show(ClickerEvent(type, fats: 5, label: 'Label', rarity: ClickRarity.rainbow, x: 0.5, y: 0.5));
      expect(fx.words.length + fx.waves.length + (fx.announcement == null ? 0 : 1), greaterThan(0), reason: type.name);
      fx.tick(5);
      expect((fx.words.length, fx.confetti.length, fx.waves.length, fx.announcement), (0, 0, 0, null));
    }
  });

  test('effects are capped however fast the taps come', () {
    final fx = ClickerFx();
    for (var i = 0; i < 500; i++) {
      fx.show(const ClickerEvent(ClickerEventType.megaTap, fats: 1));
    }
    expect(fx.words, hasLength(ClickerFx.maxWords));
    expect(fx.confetti.length, lessThanOrEqualTo(ClickerFx.maxConfetti));
  });

  test('the rainbow has no seam', () {
    expect(rainbowAt(0), rainbowAt(1));
    expect(rainbowAt(0.99999).r, closeTo(rainbowAt(0).r, 0.01));
    expect(slidingRainbow(0.5).colors.first, slidingRainbow(0.5).colors.last);
  });
}
