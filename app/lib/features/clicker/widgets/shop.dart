import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/colors.dart';
import '../../../core/theme/panda_theme.dart';
import '../../../core/widgets/pills.dart';
import '../../../domain/clicker/big_number.dart';
import '../../../domain/clicker/clicker_defs.dart';
import '../clicker_game.dart';

enum ShopTab {
  helpers('Helpers'),
  upgrades('Upgrades'),
  handles('Love Handles');

  const ShopTab(this.label);
  final String label;
}

/// How many helpers one press buys.
enum BuyAmount {
  one('×1'),
  ten('×10'),
  most('Max');

  const BuyAmount(this.label);
  final String label;
}

/// Helpers to buy, upgrades owned, and the optional Food Coma.
class ClickerShop extends StatefulWidget {
  const ClickerShop({super.key, required this.game, required this.onFoodComa});
  final ClickerGame game;
  final VoidCallback onFoodComa;

  @override
  State<ClickerShop> createState() => _ClickerShopState();
}

class _ClickerShopState extends State<ClickerShop> {
  ShopTab _tab = ShopTab.helpers;
  BuyAmount _amount = BuyAmount.one;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.panda.surface,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SegmentedButton<ShopTab>(
            segments: [
              for (final t in ShopTab.values)
                ButtonSegment(
                  value: t,
                  label: Text(t.label, maxLines: 1, softWrap: false, overflow: TextOverflow.fade),
                ),
            ],
            selected: {_tab},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _tab = s.first),
            style: SegmentedButton.styleFrom(
              backgroundColor: context.panda.rice,
              selectedBackgroundColor: context.panda.ink,
              selectedForegroundColor: context.panda.rice,
              foregroundColor: context.panda.ink,
              side: BorderSide(color: context.panda.line),
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              textStyle: PandaText.captionStrong,
            ),
          ),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: widget.game.numbers,
            builder: (context, _) => ListView(
              key: PageStorageKey(_tab),
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
              children: switch (_tab) {
                ShopTab.helpers => _helpers(context),
                ShopTab.upgrades => _upgrades(context),
                ShopTab.handles => _handles(context),
              },
            ),
          ),
        ),
      ],
    ),
  );

  // ---- Helpers ----

  List<Widget> _helpers(BuildContext context) {
    final e = widget.game.engine;
    final s = widget.game.state;
    return [
      Row(
        children: [
          Expanded(
            child: Text('Helpers earn by themselves', style: PandaText.caption.copyWith(color: context.panda.muted)),
          ),
          for (final a in BuyAmount.values)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: OptionPill(
                label: a.label,
                selected: a == _amount,
                style: OptionPillStyle.ink,
                onTap: () => setState(() => _amount = a),
              ),
            ),
        ],
      ),
      const SizedBox(height: 4),
      for (final h in Helper.values)
        // The next one along shows up once the one before it is owned, so there's something to look forward to.
        if (h.index == 0 || s.owned(Helper.values[h.index - 1]) > 0 || s.owned(h) > 0)
          _helperRow(context, h)
        else if (h.index == 1 || s.owned(Helper.values[h.index - 2]) > 0)
          _Row(emoji: '❓', title: '???', lines: ['${formatFats(h.baseCost)} fats'], faded: true),
      if (e.perSecond > 0)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'They keep going at ${50 + 10 * s.perk(Perk.midnightSnacks)}% speed while you\'re away, for up to '
            '${8 + 2 * s.perk(Perk.midnightSnacks)} hours.',
            style: PandaText.caption.copyWith(color: context.panda.muted),
          ),
        ),
    ];
  }

  Widget _helperRow(BuildContext context, Helper h) {
    final e = widget.game.engine;
    final s = widget.game.state;
    final owned = s.owned(h);
    final count = switch (_amount) {
      BuyAmount.one => 1,
      BuyAmount.ten => 10,
      BuyAmount.most => math.max(1, h.affordable(owned, s.fats)),
    };
    final cost = h.cost(owned, count);
    final can = cost <= s.fats;
    return _Row(
      emoji: h.emoji,
      title: owned == 0 ? h.label : '${h.label} · $owned',
      lines: [
        owned == 0
            ? '${formatFats(h.baseRate)} a second each'
            : '${formatFats(e.helperRate(h))} a second · ×2 at ${Helper.nextMilestone(owned)}',
      ],
      progress: owned == 0 ? null : _milestoneProgress(owned),
      trailing: FilledButton(
        key: ValueKey('buy-${h.name}'),
        onPressed: can ? () => widget.game.act((e) => e.buy(h, count)) : null,
        style: FilledButton.styleFrom(
          minimumSize: const Size(92, 48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          textStyle: PandaText.captionStrong,
        ),
        child: Text(
          count == 1 ? formatFats(cost) : '×$count\n${formatFats(cost)}',
          textAlign: TextAlign.center,
          semanticsLabel: 'Buy $count ${h.label} for ${formatFats(cost)} fats',
        ),
      ),
    );
  }

  double _milestoneProgress(int owned) {
    final next = Helper.nextMilestone(owned);
    final last = next <= 10
        ? 0
        : next <= 100
        ? Helper.milestones[Helper.milestones.indexOf(next) - 1]
        : next - 50;
    return (owned - last) / (next - last);
  }

  // ---- Upgrades ----

  List<Widget> _upgrades(BuildContext context) {
    final s = widget.game.state;
    final muted = PandaText.caption.copyWith(color: context.panda.muted);
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          s.upgrades.isEmpty
              ? 'Tap to fill the belly bar. Every level lets you pick an upgrade card.'
              : '${s.upgrades.length} of ${widget.game.engine.slots} upgrades. '
                    'There\'s room for one more every ${PandaSize.levelsEach} levels.',
          style: muted,
        ),
      ),
      for (final evolution in s.evolutions)
        _Row(emoji: evolution.emoji, title: evolution.label, lines: [evolution.blurb], highlight: true),
      for (final group in UpgradeGroup.values)
        if (s.upgrades.keys.any((u) => u.group == group)) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(group.label, style: PandaText.heading),
          ),
          for (final u in Upgrade.values)
            if (u.group == group && s.has(u))
              _Row(
                emoji: u.emoji,
                title: u.label,
                lines: [u.stat(s.power(u)), ?_recipe(u)],
                trailing: _Pips(s.upgrades[u]!.level),
              ),
        ],
      if (s.banished.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text('Banished: ${s.banished.map((u) => u.label).join(', ')}', style: muted),
        ),
    ];
  }

  /// A hint at the evolution an upgrade is half of.
  String? _recipe(Upgrade u) {
    for (final e in Evolution.values) {
      if (e.first != u && e.second != u) continue;
      if (widget.game.state.evolutions.contains(e)) return null;
      return 'Max it with ${(e.first == u ? e.second : e.first).label} to evolve';
    }
    return null;
  }

  // ---- Love Handles ----

  List<Widget> _handles(BuildContext context) {
    final e = widget.game.engine;
    final s = widget.game.state;
    final gain = e.handlesOnComa;
    final muted = PandaText.caption.copyWith(color: context.panda.muted);
    return [
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.panda.rice,
          borderRadius: BorderRadius.circular(PandaSizes.tileRadius),
          border: Border.all(color: context.panda.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Food Coma', style: PandaText.title),
            Text(
              'Completely optional. Start again from nothing in return for Love Handles, which buy the '
              'permanent perks below. You can also just keep going forever.',
              style: muted,
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const ValueKey('food-coma'),
              onPressed: gain > 0 ? widget.onFoodComa : null,
              child: Text(gain > 0 ? 'Food Coma for $gain 💗' : 'Not full enough yet'),
            ),
            const SizedBox(height: 6),
            Text(
              '${gain > 0 ? 'One more' : 'The first one'} at ${formatFats(e.nextHandleAt)} fats. '
              'So far: ${formatFats(s.runFats)}.',
              textAlign: TextAlign.center,
              style: muted,
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 2),
        child: Text('Perks · ${s.handles} 💗 to spend', style: PandaText.heading),
      ),
      for (final p in Perk.values)
        _Row(
          emoji: p.emoji,
          title: s.perk(p) == 0 ? p.label : '${p.label} · ${s.perk(p)}',
          lines: [p.blurb],
          trailing: s.perk(p) >= p.maxLevel
              ? Text('Maxed', style: PandaText.captionStrong.copyWith(color: context.panda.bambooDark))
              : FilledButton(
                  key: ValueKey('perk-${p.name}'),
                  onPressed: s.handles >= p.cost(s.perk(p)) ? () => widget.game.act((e) => e.buyPerk(p)) : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(72, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: PandaText.captionStrong,
                  ),
                  child: Text('${p.cost(s.perk(p))} 💗'),
                ),
        ),
    ];
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.emoji,
    required this.title,
    required this.lines,
    this.trailing,
    this.progress,
    this.faded = false,
    this.highlight = false,
  });
  final String emoji;
  final String title;
  final List<String> lines;
  final Widget? trailing;
  final double? progress;
  final bool faded;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
    decoration: BoxDecoration(
      color: highlight ? context.panda.bambooTint : context.panda.rice,
      borderRadius: BorderRadius.circular(PandaSizes.tileRadius),
      border: Border.all(color: highlight ? context.panda.bambooDark : context.panda.line),
    ),
    child: Row(
      children: [
        ExcludeSemantics(
          child: Text(emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 28)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: PandaText.heading.copyWith(color: faded ? context.panda.muted : null)),
              for (final l in lines) Text(l, style: PandaText.caption.copyWith(color: context.panda.muted)),
              if (progress != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, right: 8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(4),
                    color: PandaColors.honey,
                    backgroundColor: context.panda.line,
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) Padding(padding: const EdgeInsets.only(left: 8, right: 4), child: trailing),
      ],
    ),
  );
}

/// Five dots, filled in up to the upgrade's level.
class _Pips extends StatelessWidget {
  const _Pips(this.level);
  final int level;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Level $level of ${Upgrade.maxLevel}',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < Upgrade.maxLevel; i++)
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.only(left: 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < level
                  ? (level == Upgrade.maxLevel ? PandaColors.honey : context.panda.bamboo)
                  : context.panda.line,
            ),
          ),
      ],
    ),
  );
}
