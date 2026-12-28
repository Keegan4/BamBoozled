import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/panda_theme.dart';
import '../../data/clicker/clicker_store.dart';
import '../../data/providers.dart';
import '../../domain/clicker/big_number.dart';
import '../../domain/clicker/clicker_defs.dart';
import 'clicker_game.dart';
import 'widgets/level_up_cards.dart';
import 'widgets/clicker_bar.dart';
import 'widgets/shop.dart';
import 'widgets/stage.dart';
import 'widgets/wheel_of_fat.dart';

/// Fat Clicker: tap the panda, get called fat.
///
/// The game only runs while this page is open; the helpers' earnings for the time in between are
/// added when it opens again.
class ClickerPage extends ConsumerStatefulWidget {
  const ClickerPage({super.key});

  @override
  ConsumerState<ClickerPage> createState() => _ClickerPageState();
}

class _ClickerPageState extends ConsumerState<ClickerPage> with SingleTickerProviderStateMixin {
  static const _saveEvery = 10.0;

  // Kept here because ref can't be used in dispose, which is when the last save happens.
  late final ClickerStore _store;
  late final DateTime Function() _now;
  late final Ticker _ticker = createTicker(_tick);
  late final AppLifecycleListener _lifecycle;
  ClickerGame? _game;
  Duration _last = Duration.zero;
  double _sinceSave = 0;

  @override
  void initState() {
    super.initState();
    _store = ref.read(clickerStoreProvider);
    _now = ref.read(clickerNowProvider);
    _lifecycle = AppLifecycleListener(onHide: _save, onShow: _comeBack);
    _load();
  }

  Future<void> _load() async {
    final state = await _store.load();
    if (!mounted) return;
    setState(() => _game = ClickerGame(state, random: ref.read(clickerRandomProvider)));
    _game!.fx.still = MediaQuery.disableAnimationsOf(context);
    _comeBack();
    _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _game?.fx.still = MediaQuery.disableAnimationsOf(context);
  }

  /// Adds what the helpers made since the game was last running.
  void _comeBack() {
    final game = _game;
    final seen = game?.state.lastSeen;
    if (game == null || seen == null) return;
    final gone = _now().difference(seen);
    final fats = game.engine.welcomeBack(gone);
    game.state.lastSeen = _now();
    if (fats > 0 && gone.inMinutes >= 1) game.fx.announce('Welcome back!', 'Helpers made ${formatFats(fats)} fats');
  }

  void _tick(Duration elapsed) {
    // A long gap means the app was asleep; [_comeBack] pays for that time instead.
    final dt = math.min(0.25, (elapsed - _last).inMicroseconds / 1e6);
    _last = elapsed;
    _game!.tick(dt);
    _sinceSave += dt;
    if (_sinceSave >= _saveEvery) _save();
  }

  void _save() {
    final game = _game;
    if (game == null) return;
    _sinceSave = 0;
    game.state.lastSeen = _now();
    unawaited(_store.save(game.state));
  }

  Future<void> _foodComa() async {
    final game = _game!;
    final gain = game.engine.handlesOnComa;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Have a Food Coma?'),
        content: Text(
          'You get $gain Love ${gain == 1 ? 'Handle' : 'Handles'} 💗 to spend on permanent perks.\n\n'
          'Your fats, helpers, level and upgrades start again from nothing. Perks and Love Handles stay.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep going')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Food Coma')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    game.act((e) => e.foodComa());
    _save();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _lifecycle.dispose();
    // Leaving while the wheel turns still gives the prize.
    _game?.engine.claimWheel();
    _save();
    _game?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    if (game == null) return const Center(child: CircularProgressIndicator());
    final play = Column(
      children: [
        _Scoreboard(game: game),
        Expanded(child: ClickerStage(game: game)),
      ],
    );
    final shop = ClickerShop(game: game, onFoodComa: _foodComa);
    return LayoutBuilder(
      builder: (context, box) => Stack(
        fit: StackFit.expand,
        children: [
          if (box.maxWidth >= Breakpoints.tablet)
            Row(
              children: [
                Expanded(child: play),
                VerticalDivider(width: 1, color: context.panda.line),
                SizedBox(width: math.min(400, box.maxWidth * 0.42), child: shop),
              ],
            )
          else
            Column(
              children: [
                Expanded(flex: 62, child: play),
                Divider(height: 1, color: context.panda.line),
                Expanded(flex: 38, child: shop),
              ],
            ),
          ListenableBuilder(
            listenable: game.numbers,
            builder: (context, _) => game.wheelOpen
                ? WheelOfFat(game: game)
                : game.choosing
                ? LevelUpCards(game: game)
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// The fats, how fast they come, and the belly bar.
class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.game});
  final ClickerGame game;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game.numbers,
    builder: (context, _) {
      final e = game.engine;
      final s = game.state;
      final phone = Breakpoints.isPhone(context);
      return Container(
        color: context.panda.surface,
        padding: EdgeInsets.fromLTRB(16, phone ? 8 : 16, 16, 10),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Fat Clicker', style: PandaText.captionStrong.copyWith(color: context.panda.muted)),
                      Text(
                        '${formatFats(s.fats)} fats',
                        key: const ValueKey('fats'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PandaText.display.copyWith(fontSize: phone ? 28 : 36, height: 1.15),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${formatFats(e.perSecond)} a second', style: PandaText.captionStrong),
                    Text(
                      '${formatFats(e.tapValue)} a tap',
                      style: PandaText.caption.copyWith(color: context.panda.muted),
                    ),
                  ],
                ),
              ],
            ),
            // Tall enough for the button, so the page doesn't move when it appears.
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: ClickerBar(
                      label: 'Level ${s.level} · ${PandaSize.nameFor(s.level)}',
                      value: s.belly / e.bellyNeeded,
                      gradient: const LinearGradient(colors: [Color(0xFFF7A8C4), Color(0xFFF2C879)]),
                    ),
                  ),
                  if (s.pending > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: FilledButton(
                        onPressed: () => game.openCards(),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          textStyle: PandaText.captionStrong,
                        ),
                        child: Text('Level up (${s.pending})'),
                      ),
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
