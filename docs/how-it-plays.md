# How Forge Shuffler plays (as built)

The rules as the code has them on 9 December 2026, read from `Scenes/main.gd`,
`Player.gd`, `Scenes/enemy.gd` and `Scenes/card.gd`. The roadmap's clarity items
show these to the player; when a landed item changes a rule, it changes it here too.

## The loop

1. A battle per floor, starting at floor 0. One enemy each.
2. Each turn you draw 3 cards and play 1. All 3 go to the discard pile. When the
   deck pile is empty, the discard pile is shuffled back into it.
3. One second later the enemy hits back. Two seconds after that you draw again.
4. Killing the enemy ends the floor: three seconds later the floor goes up, you
   get ore and the **forge** opens with every card of your deck.
5. At 0 HP the run is over. Five seconds later the Game Over panel offers
   **Restart** (back to floor 0, keeping your forged deck, ore, max HP and max
   block) or **Main Menu** (a new deck; "all progress will be lost").
6. **Record** is the best floor reached since the game was started.

## Cards

A deck of 15 cards. Each has a type, a power (the big number) and a level (the
small number, from 1). New cards roll a power from 1 to 10.

| Type (frame) | Playing it |
|---|---|
| Attack (red, "Deals damage") | The enemy loses `power` HP. |
| Magic (blue, "Deals magic damage") | The enemy loses `power` HP; a Greato Doggo takes ×1.5, ×2 or ×2.5 (by variant). |
| Heal (blue, "Heals") | You heal `power`, up to max HP. A Chupa-Cu steals part of it: you get 70%, 50% or 20% (by variant) and it heals the rest. |
| Block (green, "Gain block") | You gain `power` block, up to max block (3 at the start). |

**Buffs.** Each card also has a hidden buff type (+Block, +MaxHP or −Bleed) and a
hidden level threshold (between its power and twice its power, plus 1, rolled at
creation). Every time the forge raises its level to a multiple of the threshold,
its buff level goes up by 1. A card with a buff also does this when played:

| Buff | When played |
|---|---|
| +Block | Max block +buff level, for the rest of the run. |
| +MaxHP | Max HP +buff level, for the rest of the run. |
| −Bleed | Bleeding turns −buff level. |

## Enemies

Four kinds, three variants each (the art changes). An enemy on floor `f` rolls
`v` from `f/2` to `f`; its attack is `v + 1`, its HP `v − 5` to `v + 5f`, plus 10
(at least 1).

| Kind | Its hit | Its trait |
|---|---|---|
| Chupa-Cu | attack −2 to +7 | Steals 30 / 50 / 80% of your healing. |
| Greato Doggo | attack −2 to +1 | Takes ×1.5 / ×2 / ×2.5 from magic. |
| Samara | attack −5 to +5 | A hit above attack +2 / attack / attack −2 makes you bleed. |
| Orc | attack −3 to +3 | A hit above attack +2 / attack / attack −5 breaks your block. |

A hit of 0 or less is a **miss**.

## Block and bleeding

- **Block** counts charges, up to max block. When a hit lands:
  - block ≥ damage: you take 10% (rounded down, so usually 0) and lose 1 block;
  - otherwise, with any block: you take half and lose 1 block;
  - a block-breaking hit with block left then drops block to 0 and you take 10%.
- **Bleeding** lasts `damage ÷ 3` turns (the damage after block). After each
  card you play, you lose 10% of max HP (rounded down) and a turn comes off.

## Ore and the forge

- Clearing floor `f` gives ore from `f/2` to `2f`.
- In the forge, under each card:
  - **Upgrade:** 1 ore: power +1, level +1 (and maybe a buff level, above).
  - **Buff+:** 1 buff ore: buff level +1 (switches the buff on). 5 buff ores per
    game, never refilled.
  - **Regenerate:** 1 regenerate ore: the card is rerolled (type, power, buff),
    back to level 1. 3 per game, never refilled.
  - Hold a button to repeat it about 11 times a second.
- **Continue** starts the next floor.

## Controls

Mouse only: click a card in the hand to play it; click the deck or discard pile
to look through it; Esc pauses.
