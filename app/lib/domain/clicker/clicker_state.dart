import 'clicker_defs.dart';

/// An upgrade the player owns.
class OwnedUpgrade {
  const OwnedUpgrade(this.level, this.power);
  final int level;

  /// The strengths of every card picked for it, added up.
  final double power;

  bool get maxed => level >= Upgrade.maxLevel;
}

/// One card on the level-up screen: an upgrade, an evolution or a treat.
class OfferCard {
  const OfferCard.upgrade(Upgrade this.upgrade, this.rarity, {this.bonus}) : evolution = null, treat = null;
  const OfferCard.evolution(Evolution this.evolution)
    : upgrade = null,
      treat = null,
      rarity = ClickRarity.rainbow,
      bonus = null;
  const OfferCard.treat(Treat this.treat, this.rarity, {this.bonus}) : upgrade = null, evolution = null;

  final Upgrade? upgrade;
  final Evolution? evolution;
  final Treat? treat;
  final ClickRarity rarity;
  final CardBonus? bonus;

  String get label => upgrade?.label ?? evolution?.label ?? treat!.label;
  String get emoji => upgrade?.emoji ?? evolution?.emoji ?? treat!.emoji;
  String get blurb => upgrade?.blurb ?? evolution?.blurb ?? treat!.blurb;

  Map<String, dynamic> toJson() => {
    if (upgrade != null) 'u': upgrade!.name,
    if (evolution != null) 'e': evolution!.name,
    if (treat != null) 't': treat!.name,
    'r': rarity.name,
    if (bonus != null) 'b': bonus!.name,
  };

  /// Null when the card names something this version doesn't know.
  static OfferCard? fromJson(Map<String, dynamic> j) {
    final rarity = ClickRarity.values.asNameMap()[j['r']];
    final bonus = CardBonus.values.asNameMap()[j['b']];
    final upgrade = Upgrade.values.asNameMap()[j['u']];
    final evolution = Evolution.values.asNameMap()[j['e']];
    final treat = Treat.values.asNameMap()[j['t']];
    if (rarity == null) return null;
    if (upgrade != null) return OfferCard.upgrade(upgrade, rarity, bonus: bonus);
    if (evolution != null) return OfferCard.evolution(evolution);
    if (treat != null) return OfferCard.treat(treat, rarity, bonus: bonus);
    return null;
  }
}

/// Everything about a Fat Clicker game that is saved. The engine changes it in place.
class ClickerState {
  // ---- Kept until a Food Coma ----
  double fats = 0;

  /// Earned since the last Food Coma, which decides how many Love Handles the next one gives.
  double runFats = 0;
  double belly = 0;
  int level = 1;

  /// Level-ups waiting for a card to be picked.
  int pending = 0;
  Map<Helper, int> helpers = {};
  Map<Upgrade, OwnedUpgrade> upgrades = {};
  Set<Evolution> evolutions = {};
  Set<Upgrade> banished = {};
  int rerolls = 2;
  int banishes = 1;

  /// Multiplies everything: Extra Helping cards and "bigger" bonuses.
  double extra = 1;

  /// Offers in a row without an Epic card or better.
  int dryOffers = 0;

  /// The cards on offer. Saved, so closing the app doesn't deal new ones.
  List<OfferCard> offer = [];

  // ---- Kept for good ----
  double totalFats = 0;
  int taps = 0;
  int frenzies = 0;
  int handles = 0;
  Map<Perk, int> perks = {};
  int comas = 0;

  /// When the game was last running.
  DateTime? lastSeen;

  double power(Upgrade u) => upgrades[u]?.power ?? 0;
  bool has(Upgrade u) => upgrades.containsKey(u);
  int owned(Helper h) => helpers[h] ?? 0;
  int perk(Perk p) => perks[p] ?? 0;

  Map<String, dynamic> toJson() => {
    'fats': fats,
    'runFats': runFats,
    'belly': belly,
    'level': level,
    'pending': pending,
    'helpers': {for (final e in helpers.entries) e.key.name: e.value},
    'upgrades': {
      for (final e in upgrades.entries) e.key.name: [e.value.level, e.value.power],
    },
    'evolutions': [for (final e in evolutions) e.name],
    'banished': [for (final u in banished) u.name],
    'rerolls': rerolls,
    'banishes': banishes,
    'extra': extra,
    'dryOffers': dryOffers,
    'offer': [for (final c in offer) c.toJson()],
    'totalFats': totalFats,
    'taps': taps,
    'frenzies': frenzies,
    'handles': handles,
    'perks': {for (final e in perks.entries) e.key.name: e.value},
    'comas': comas,
    if (lastSeen != null) 'lastSeen': lastSeen!.millisecondsSinceEpoch,
  };

  /// Reads a save. Anything it doesn't recognise (e.g. from a newer version) is skipped.
  static ClickerState fromJson(Map<String, dynamic> j) {
    double real(String key, [double fallback = 0]) => (j[key] as num?)?.toDouble() ?? fallback;
    int whole(String key, [int fallback = 0]) => (j[key] as num?)?.toInt() ?? fallback;
    Map<String, dynamic> map(String key) => j[key] as Map<String, dynamic>? ?? const {};
    List<dynamic> list(String key) => j[key] as List<dynamic>? ?? const [];

    final seen = j['lastSeen'] as num?;
    return ClickerState()
      ..fats = real('fats')
      ..runFats = real('runFats')
      ..belly = real('belly')
      ..level = whole('level', 1)
      ..pending = whole('pending')
      ..helpers = {for (final e in map('helpers').entries) ?Helper.values.asNameMap()[e.key]: (e.value as num).toInt()}
      ..upgrades = {
        for (final e in map('upgrades').entries)
          ?Upgrade.byName(e.key): OwnedUpgrade(
            ((e.value as List)[0] as num).toInt(),
            ((e.value as List)[1] as num).toDouble(),
          ),
      }
      ..evolutions = {for (final n in list('evolutions')) ?Evolution.values.asNameMap()[n]}
      ..banished = {for (final n in list('banished')) ?Upgrade.byName(n as String)}
      ..rerolls = whole('rerolls', 2)
      ..banishes = whole('banishes', 1)
      ..extra = real('extra', 1)
      ..dryOffers = whole('dryOffers')
      ..offer = [for (final c in list('offer')) ?OfferCard.fromJson(c as Map<String, dynamic>)]
      ..totalFats = real('totalFats')
      ..taps = whole('taps')
      ..frenzies = whole('frenzies')
      ..handles = whole('handles')
      ..perks = {for (final e in map('perks').entries) ?Perk.values.asNameMap()[e.key]: (e.value as num).toInt()}
      ..comas = whole('comas')
      ..lastSeen = seen == null ? null : DateTime.fromMillisecondsSinceEpoch(seen.toInt());
  }
}
