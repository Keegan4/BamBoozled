# Fat Clicker (the Clicker tab)

An idle game with one big button. Tap the panda, get called fat, earn **fats**, and watch it grow. There
are no rounds and no ending: the game goes on for as long as you like.

It took the place of the Calendar tab. The calendar itself is on **Home**, with its week and month views.

## How it goes

1. **Tap** the panda (or press Space or Enter). Every tap earns fats and fills the **belly bar**.
2. A full belly bar is a **level**, and every level lets you **pick 1 of 3 upgrade cards**.
3. Spend fats on **helpers**, which earn by themselves. They double at 10, 25, 50 and 100 owned, then at
   every 50 more, and their plate changes from plain to bronze, silver, gold and rainbow.
4. Press **FATTIE TIME!** when it pops up (every minute or two, for 10 seconds) to multiply everything.
5. Every 10 levels is a **new size**: room for one more upgrade, 2 more rerolls and another banish.

Helpers carry on at half speed while the game is closed, for up to 8 hours. Levels and frenzies only
happen while you play. The game is saved on each device and isn't synced.

## Upgrade cards

| Rarity | Chance | Worth |
|---|---|---|
| Common | 60% | 1 |
| Rare | 25% | 1.5 |
| Epic | 11% | 2 |
| Legendary | 3.5% | 3, and a second effect |
| Rainbow | 0.5% | 5, and a second effect |

After 8 offers with nothing Epic or better, the next one has one. There is room for 8 upgrades to start
with, and each goes up to level 5.

- **Reroll** deals new cards. **Banish** stops an upgrade turning up again.
- **Evolutions:** max out two that belong together and a special card is offered.

| Evolution | Needs | Does |
|---|---|---|
| Unstoppable Roast | MEGAFAT + Nonstop Nagging | At full combo, every tap is a MEGAFAT |
| All You Can Eat | Second Helping + Two Fatties | Frenzies stack |
| Buffet Storm | Snack Rain + Orbiting Snacks | Caught snacks join the orbit |
| Jackpot | Lucky Fattie + Wheel of Fat | The wheel can give free cards |

Once everything is maxed, the cards are **treats** (more fats for good, free helpers, rerolls), which
never run out.

## Food Coma: optional

From 1T fats, the **Love Handles** page offers a Food Coma. It swaps the fats, helpers, level and upgrades
for **Love Handles**, which buy permanent perks. It always asks first and never happens by itself.

## Changing it

| What | Where |
|---|---|
| Upgrades, rarities, helpers, perks, prizes and their numbers | `app/lib/domain/clicker/clicker_defs.dart` |
| The rules | `app/lib/domain/clicker/clicker_engine.dart` |
| The words that fly up, confetti and announcements | `app/lib/features/clicker/clicker_fx.dart` |
| The button, panda and play area | `app/lib/features/clicker/widgets/stage.dart` |

Things the tests check, so a change can't quietly spoil the game:

- **Every upgrade is felt:** each one does something the moment it's picked, and its card shows a
  different number before and after, at every level and rarity.
- **Pacing:** a simulated player reaches level 2 within 5 seconds, and the first Love Handle after
  12–35 minutes.
- **It never gets stuck:** there are always cards to pick, and fats never overflow.

Rainbows glide rather than flash, and with the device's **reduced motion** setting on, nothing shakes,
flies or spins.
