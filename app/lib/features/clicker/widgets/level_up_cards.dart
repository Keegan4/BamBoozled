import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/colors.dart';
import '../../../core/theme/panda_theme.dart';
import '../../../domain/clicker/clicker_defs.dart';
import '../../../domain/clicker/clicker_state.dart';
import '../clicker_fx.dart';
import '../clicker_game.dart';
import 'rainbow.dart';

/// Pick 1 of 3 (sometimes 4) upgrade cards. Covers the whole page.
class LevelUpCards extends StatefulWidget {
  const LevelUpCards({super.key, required this.game});
  final ClickerGame game;

  /// Cards ignore taps for this long, so someone tapping fast doesn't pick one by accident. Each tap
  /// in that time starts it again, up to [longestLock].
  static const lock = Duration(milliseconds: 500);
  static const longestLock = Duration(seconds: 2);

  @override
  State<LevelUpCards> createState() => _LevelUpCardsState();
}

class _LevelUpCardsState extends State<LevelUpCards> with TickerProviderStateMixin {
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late final _loop = AnimationController(vsync: this, duration: const Duration(seconds: 5));
  Timer? _unlock;
  Timer? _latestUnlock;
  bool _locked = true;
  bool _dared = false;
  bool _banishing = false;
  bool _started = false;
  List<OfferCard>? _dealt;

  ClickerGame get _game => widget.game;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!_game.fx.still) _loop.repeat();
    _dealtNew();
  }

  /// New cards are on the table: play them in, and lock them for a moment.
  void _dealtNew() {
    _dealt = _game.state.offer;
    _dared = false;
    _banishing = false;
    _game.fx.still ? _enter.value = 1 : _enter.forward(from: 0);
    _locked = true;
    _latestUnlock?.cancel();
    _latestUnlock = Timer(LevelUpCards.longestLock, _open);
    _startLock();
  }

  void _startLock() {
    _unlock?.cancel();
    _unlock = Timer(LevelUpCards.lock, _open);
  }

  void _open() {
    _unlock?.cancel();
    _latestUnlock?.cancel();
    if (mounted) setState(() => _locked = false);
  }

  @override
  void dispose() {
    _unlock?.cancel();
    _latestUnlock?.cancel();
    _enter.dispose();
    _loop.dispose();
    super.dispose();
  }

  void _then(VoidCallback action) => setState(() {
    action();
    if (_game.choosing && !identical(_dealt, _game.state.offer)) _dealtNew();
  });

  void _choose(OfferCard card) {
    if (_locked) return;
    if (_banishing) {
      if (card.upgrade case final u?) _then(() => _game.act((e) => e.banish(u)));
      return;
    }
    _then(() => _game.pick(card, dared: _dared && card.evolution == null));
  }

  @override
  Widget build(BuildContext context) {
    final s = _game.state;
    final cards = s.offer;
    final phone = MediaQuery.sizeOf(context).width < 600;
    final best = cards.fold(0, (m, c) => math.max(m, c.rarity.index));
    return Listener(
      onPointerDown: (_) {
        if (_locked) _startLock();
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([_enter, _loop]),
        builder: (context, _) => CustomPaint(
          painter: _BackdropPainter(_loop.value, ClickRarity.values[best]),
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(phone ? 14 : 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RainbowText(
                      'LEVEL UP!',
                      t: _loop.value * 2,
                      textAlign: TextAlign.center,
                      style: PandaText.display.copyWith(fontSize: phone ? 36 : 46, height: 1.1),
                    ),
                    Text(
                      _banishing
                          ? 'Pick a card you never want to see again'
                          : s.pending > 1
                          ? 'Pick a card · ${s.pending - 1} more after this'
                          : 'Pick a card',
                      textAlign: TextAlign.center,
                      style: PandaText.bodyStrong.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    for (final (i, c) in cards.indexed) _entering(i, cards.length, _tile(c)),
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Tool(
                          label: 'Reroll (${s.rerolls})',
                          icon: Icons.casino_rounded,
                          onTap: s.rerolls > 0 && !_locked ? () => _then(() => _game.act((e) => e.reroll())) : null,
                        ),
                        _Tool(
                          label: _banishing ? 'Keep them' : 'Banish (${s.banishes})',
                          icon: Icons.block_rounded,
                          on: _banishing,
                          onTap: s.banishes > 0 && !_locked && cards.any((c) => c.upgrade != null)
                              ? () => setState(() => _banishing = !_banishing)
                              : null,
                        ),
                        if (s.has(Upgrade.dare))
                          _Tool(
                            label: 'Dare (${(Upgrade.dareChance(s.power(Upgrade.dare)) * 100).round()}% for double)',
                            icon: Icons.local_fire_department_rounded,
                            on: _dared,
                            onTap: _locked ? null : () => setState(() => _dared = !_dared),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Cards spring in one after another.
  Widget _entering(int i, int count, Widget child) {
    final start = 0.45 * i / count;
    final t = ((_enter.value - start) / 0.55).clamp(0.0, 1.0);
    return Opacity(
      opacity: math.min(1, t * 3),
      child: Transform.translate(
        offset: Offset(0, 60 * (1 - Curves.easeOutBack.transform(t))),
        child: Padding(padding: const EdgeInsets.only(bottom: 12), child: child),
      ),
    );
  }

  Widget _tile(OfferCard card) => UpgradeCardTile(
    key: ValueKey('card-${card.label}'),
    card: card,
    state: _game.state,
    t: _loop.value,
    onTap: _banishing && card.upgrade == null ? null : () => _choose(card),
  );
}

/// One upgrade card. The rarer it is, the more it glows, sparkles and moves.
class UpgradeCardTile extends StatelessWidget {
  const UpgradeCardTile({super.key, required this.card, required this.state, required this.t, required this.onTap});
  final OfferCard card;
  final ClickerState state;

  /// Loops from 0 to 1.
  final double t;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rarity = card.rarity;
    final rainbow = rarity == ClickRarity.rainbow;
    final color = rarity.color;
    final glow = 0.65 + 0.35 * math.sin(t * 4 * math.pi);
    final owned = card.upgrade == null ? null : state.upgrades[card.upgrade];
    final tag = card.evolution != null
        ? 'EVOLUTION'
        : card.treat != null
        ? '${rarity.label} treat'
        : owned == null
        ? '${rarity.label} · New'
        : '${rarity.label} · Level ${owned.level} → ${owned.level + 1}';
    final change = _change(owned);
    final tagStyle = PandaText.captionStrong.copyWith(fontWeight: FontWeight.w800);

    return Semantics(
      button: true,
      label: [tag, card.label, card.blurb, ?change, ?card.bonus?.label].join('. '),
      excludeSemantics: true,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: rainbow
              ? slidingRainbow(t * 2)
              : LinearGradient(colors: [color, Color.lerp(color, Colors.white, 0.45)!, color]),
          boxShadow: [
            if (rarity != ClickRarity.common)
              BoxShadow(
                color: (rainbow ? rainbowAt(t) : color).withValues(alpha: 0.75 * glow),
                blurRadius: 10.0 + 7 * rarity.index,
                spreadRadius: rarity.index.toDouble(),
              ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(rarity.index >= 2 ? 4 : 3),
          child: Material(
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(17),
            color: Color.lerp(PandaColors.ink, color, rarity == ClickRarity.common ? 0.08 : 0.2),
            child: InkWell(
              onTap: onTap,
              child: CustomPaint(
                painter: rarity.index >= ClickRarity.epic.index
                    ? SparklePainter(t: t * 2, count: 8 + 6 * rarity.index, color: rainbow ? null : color)
                    : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                  child: Row(
                    children: [
                      Text(
                        card.emoji,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(fontSize: 38, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (rainbow)
                              RainbowText(tag, t: t * 2, style: tagStyle)
                            else
                              Text(tag, style: tagStyle.copyWith(color: Color.lerp(color, Colors.white, 0.45))),
                            Text(card.label, style: PandaText.title.copyWith(color: Colors.white)),
                            Text(card.blurb, style: PandaText.caption.copyWith(color: const Color(0xFFE3E0D8))),
                            if (change != null)
                              Text(change, style: PandaText.captionStrong.copyWith(color: const Color(0xFFA9D8AC))),
                            if (card.bonus case final b?)
                              Text(
                                '✨ ${b.label}',
                                style: PandaText.captionStrong.copyWith(color: const Color(0xFFFFE066)),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// What picking it changes, e.g. "×1.35 → ×2.46 per tap".
  String? _change(OwnedUpgrade? owned) {
    final strength = card.rarity.strength;
    if (card.treat case final treat?) return treat.stat(strength);
    final u = card.upgrade;
    if (u == null) return null;
    final after = u.stat((owned?.power ?? 0) + strength);
    return owned == null ? after : '${u.stat(owned.power)}  →  $after';
  }
}

/// Darkens the game behind the cards. Legendary and Rainbow offers light it up with rays.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.t, this.best);
  final double t;
  final ClickRarity best;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xE6120E1A));
    if (!best.hasBonus) return;
    // A whole number of steps each loop, so the rays don't jump when it starts again.
    const rays = 18;
    final gold = best == ClickRarity.legendary;
    canvas.clipRect(Offset.zero & size);
    paintRays(
      canvas,
      size.center(Offset.zero),
      size.longestSide,
      time: t * 2 * math.pi / rays / 0.25 * 3,
      count: rays,
      strength: gold ? 0.7 : 1,
      colors: gold ? const [Color(0xFFF5A623), Color(0xFFFFE08A), Color(0xFFF5C542)] : rainbowColors.sublist(0, 6),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.t != t || old.best != best;
}

class _Tool extends StatelessWidget {
  const _Tool({required this.label, required this.icon, required this.onTap, this.on = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool on;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 20),
    label: Text(label),
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      backgroundColor: on ? const Color(0xFFFFE066) : const Color(0xFF3A3444),
      foregroundColor: on ? PandaColors.ink : Colors.white,
      disabledBackgroundColor: const Color(0xFF28242F),
      disabledForegroundColor: const Color(0xFF8D8896),
      textStyle: PandaText.captionStrong,
    ),
  );
}
