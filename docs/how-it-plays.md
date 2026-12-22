# How Forge Shuffler plays (as built)

The rules as the code has them on 9 December 2026. The roadmap's clarity items
show these to the player; when a landed item changes a rule, it changes it here too.

**Where the rules live:** in one pure, typed model, `scripts/model/`:
`BattleRules` (every rule and number, with previews that change nothing),
`BattleModel` (a run's piles, floor, enemy and player, stepped in the game's
order) and the data it works on (`CardData`, `EnemyData`, `PlayerState`,
`OreStock`). The scenes only play back what it returns. `tests/rules_test.gd`
checks every line of this page against it.

All amounts are whole numbers: anything multiplied (10%, half, ×1.5) is rounded
down, and so is every "÷" and "/" below.

## The loop

1. A battle per floor, starting at floor 0. One enemy each.
2. Each turn you draw 3 cards and play 1. All 3 go to the discard pile. Each
   card drawn is picked at random from the deck pile; when the deck pile is
   empty, the discard pile goes back into it.
3. One second after you play, you bleed (if you are bleeding) and the enemy
   hits back. Two seconds after that you draw again.
4. Killing the enemy ends the floor. A second after the card, once you have bled (if
   you are bleeding), the floor is cleared and you get its ore; two seconds after that
   the **forge** opens with every card of your deck.
5. At 0 HP the run is over, even if the enemy died in the same turn: when your card
   kills it and the bleed tick then kills you, no floor is cleared, there is no ore and
   no forge. If the bleed tick kills you, the enemy doesn't hit back. Three seconds later the
   Game Over panel offers **Restart** (back to floor 0, keeping your forged deck, ore, max HP,
   max block and the record) or **Main menu** (all of that is lost; Play then starts with a
   new deck).
6. **Record** is the best floor reached since you pressed Play: Restart keeps
   it, going back to the main menu starts it again from 0.
   A run is a **new record** when it got higher than every run before it since you pressed
   Play: reaching the record again isn't one, and the first run needs floor 1 or more
   (`BattleModel.beat_record`).

**On screen:** each time a hand is dealt, a "Your turn" banner shows over it for
about a second (`TurnBanner`). It is gone sooner if you play or pause, and takes no
click. The counters over the two piles say how many cards are in each: "Deck 9",
"Discard 6".

**The cards move** (`HandCards`, `Card`), but only on screen: the rules, the piles and
the counters are already where the cards are going, and nothing waits for them.

- The hand is dealt from the deck pile, one card after another, into a small fan, in
  half a second. A card that has landed can be pointed at; the hand can be played once
  all three have (`HandCards.Phase.READY`), and clicks before that do nothing.
- The card you play flies to the enemy, or to your HP bar (Heal) or your shield (Block),
  in a quarter of a second; the other two slide to the discard pile. From the click to
  the next whole hand nothing can be played, so a turn is always one card.
- When the deck is empty, a few card backs fly from the discard pile to it, and the hand
  follows 0.3 s later than usual (`ReshuffleFlight`).
- Pausing stops the cards in the air. Opening a pile puts them where they were going
  at once, and so do the forge, Game Over and Restart.
- Each has a soft sound (dealt, played, shuffled), well under the hits.

**A hit shows when it lands** (`BattleScene.cardLanded`): the model is ahead by the
card's flight, and the HP bars, numbers, sounds and shields change as the card arrives.

- What happened pops up, rises and is gone in a second (`HitPops`, `PopText`): on the
  enemy the damage ("−14"), with a bigger "×2!" over it when its weakness made it more,
  or the healing it stole ("+2"); beside your HP bar what you gained ("+4", "Block +2";
  "+0" when you were at the max), the bleed tick in the bleeding line's pink, the damage
  you took in red, and "Miss", "Blocked" or "Block broken". A covered hit of 10 or more
  shows "Blocked" and the tenth you took; a halved one only its number. The bigger the
  share of the max HP, the bigger the number. Several at once go one under the other.
- The enemy turns white and is knocked back along the floor. A card that takes 40% of its
  max HP or more also holds the game still for 0.07 s of real time and shakes the view a
  little (`BattleScene.BIG_HIT_SHARE`).
- A hit that takes HP from you shakes the whole view, harder the bigger its share of your
  max HP, for under half a second (`BattleCamera`). The bleed tick doesn't. Pausing, the
  forge and Game Over stop it at once.

**The enemy's attack** (`Enemy.windUp`, `HitEffects`): about half a second after you play,
it steps back into the room, then lunges at you across the floor, and the hit lands as it
reaches you. The hit is only rolled then, so the wind-up is the same whatever comes. Then,
by how it goes:

- It hurts: a red slash across the view, wider the bigger its share of your max HP, and the
  edges of the view turn red, stronger with the damage, gone in under half a second.
- A miss: it goes on past you, to your right, with a thin pale stroke, and nothing else.
- Blocked or halved: the shield beside your block jumps and lights up. If the block takes
  all of the hit, the slash is the shield's blue and the enemy bounces off.
- Block broken, or the last block used up by a hit it covered: the shield flies to pieces,
  and is whole again within a second.
- It makes you bleed: the drop on the bleeding line jumps and drips. It drips a little at
  each bleed tick too.

The enemy goes back to its place. Opening the forge, Game Over and Restart end all of it at
once; pausing holds it.

**A floor cleared** (`Enemy.die`, `FloorClear`): as the killing card lands, the enemy leans
over, sinks into the floor and breaks up into dots in just under a second; its HP bar and
panel fade with it. Then, a second after you played, a banner says "Floor 3 cleared" (the
number the battle showed) with what the floor gave under it, each ore with its icon: "+4
ore", "+1 regenerate ore", "+1 buff ore". Up to six ores fly from where the enemy fell to
your ore counter, which jumps and counts up as they land, each with a soft tick. With no
ore, the banner is alone. The banner fades just before the forge opens. Pausing holds all of
it, out of sight under the menu.

**Game over** (`GameOverMenu`): the panel fades in over the battle, which stays in view behind
it, darkened and at rest. It says the floor you reached, "New record!" if this run beat it,
your record, and beside each button what it keeps or loses. The buttons work a quarter of a
second in, with Restart focused, so a click meant for a card can't press one. Until you
choose, nothing of the battle can be clicked or pointed at, a pile that was open is put away,
and Esc, B and Start do nothing.

**The HP bars** go to their new value at once. What a hit, a card or a bleed tick took stays
beside it in a lighter colour for a moment, then drains (`BarLag`); what a card you point at
would do shows next to it as usual. Heals fill the bar without a delay.

**The room** (`BattleStage`, `EnemyFigure`): behind the cards is a dungeon in 3D, drawn at
384×216 and shown three times as big, in few colours, the way a PlayStation 1 did. The cards,
bars, numbers and text are flat and sharp, over it. Samara is a 3D model, in all three of her
variants: she sways as she stands, draws her blades up over her head before her hit and brings
them round as it lands, flinches at yours, and folds down when she dies, before the dots take
her. So is the Greato Doggo: it stands side-on with its grin to you, crouches before its hit,
springs with its mouth wide open and bites as it lands, flinches at yours, and lies down when it
dies. And the Orc: it bounds on the spot in the long stride it was drawn in, its torch up, swings
the torch back behind it before its hit and brings it down across you as it lands, and when it dies
it drops to its knees, falls on its side, and its two fires go out. A big hit and a pause hold them
as they are. The Chupa-Cu is the team's drawing, standing in the room as a flat figure. Each has a
shadow at its feet, and the torches light it.
The two torches flicker and the view drifts a little. The room is drawn at most 30 times a
second, goes on being drawn while a big hit holds the game still, and isn't drawn while the
forge covers it. `BattleStage.pixelSize` is how big its pixels are: 3, or 2
for 576×324.

## Cards

A deck of 15 cards. Each has a type, a power (the big number) and a level (the
small number, from 1). A new card rolls `r` from 1 to 10, then its power from
`r ÷ 2` to `r` (a 0 counts as 1), so low powers come up more often than high
ones.

| Type (frame) | Playing it |
|---|---|
| Attack (red, "Deals damage") | The enemy loses `power` HP. |
| Magic (blue, "Deals magic damage") | The enemy loses `power` HP; a Greato Doggo takes ×1.5, ×2 or ×2.5 (by variant). |
| Heal (blue, "Heals") | You heal `power`, up to max HP. A Chupa-Cu steals part of it: you get 70%, 50% or 20% (by variant) and it heals the rest, up to its max HP. Each part is rounded down on its own, so a point can be lost (a heal of 5 against the first Chupa-Cu: you 3, it 1). |
| Block (green, "Gain block") | You gain `power` block, up to max block (3 at the start). |

**Buffs.** Each card also has a hidden buff type (+Block, +MaxHP or −Bleed) and a
hidden level threshold (between its power and twice its power, plus 1, rolled at
creation). Every time the forge raises its level to a multiple of the threshold,
its buff level goes up by 1. A card with a buff also does this when played,
before the card's own effect (so a +Block block card fills the new max, and a
+MaxHP heal can fill the new max HP):

| Buff | When played |
|---|---|
| +Block | Max block +buff level, for the rest of the run. |
| +MaxHP | Max HP +buff level, for the rest of the run (it doesn't heal). |
| −Bleed | Bleeding turns −buff level; at 0 or below the bleeding stops before that turn's tick. |

**Pointing at a card** in the hand lifts it and says, over it, what playing it
does right now against this enemy:

- Attack and Magic: "Deal 6", "Deal 6 → 12 (weak to magic)", "Deal 6: kills it".
- Heal: "Heal 4: you +4", "Heal 4: you +2, it +2 (it steals 50%)", with what goes
  over your max HP ("3 are wasted"). "it +N" is what the Chupa-Cu really gains:
  +0 when it is at full HP.
- Block: "Block +3 (you'd have 3/3; 1 is wasted)".
- Its buff, when it is on, on a second line: "Buff Lvl 2: max block +2 for this
  run", "Buff Lvl 1: stops your bleeding".

The HP bars show it too, as a lighter chunk: the HP the enemy would lose, and
in green the HP you would gain and the part a Chupa-Cu would steal. (A heal with
+MaxHP draws your bar on the new max.) The preview is only there while the card
can be played (or, while the rest of the hand is still being dealt, is about to be):
not in the enemy's turn, while looking through a pile or paused. The hand is fanned, so
the cards overlap a little: there the lifted one stays up, and gets the click.
`CardPreview` (`scripts/model/card_preview.gd`) words it from
`BattleRules.preview_card`.

## Enemies

Four kinds, three variants each (the art changes). An enemy on floor `f` rolls
`v` from `f ÷ 2` to `f`; its attack is `v + 1`, its HP `v − 5` to `v + 5f`, plus
10 (at least 1).

| Kind | Its hit | Its trait |
|---|---|---|
| Chupa-Cu | attack −2 to +7 | Steals 30 / 50 / 80% of your healing. |
| Greato Doggo | attack −2 to +1 | Takes ×1.5 / ×2 / ×2.5 from magic. |
| Samara | attack −5 to +5 | A hit above attack +2 / attack / attack −2 makes you bleed. |
| Orc | attack −3 to +3 | A hit above attack +2 / attack / attack −5 breaks your block. |

Every hit in the range is as likely. The traits compare the hit as rolled,
before your block. A hit of 0 or less is a **miss**: no damage and no block
lost, and its trait does nothing (a miss never starts, or shortens, a bleeding).

**On screen**, under the enemy's HP bar: its name, with I, II or III for the
variant ("Samara II"); the hits it can land ("Hits 3–10", or "Hits 1–6, can
miss" when some rolls are 0 or less); and its trait, with the threshold where
it has one ("Hits above 6 make you bleed", "Weak to magic ×2"). The thresholds
sit close to the attack, so an Orc III breaks your block with every hit, and a
Samara III makes every hit bleed at attack 1 or 2: the line then says "Every
hit ...". Pointing at the hit or trait line explains it in a sentence.
`EnemyIntent` (`scripts/model/enemy_intent.gd`) words all of it from the rules.

## Block and bleeding

- **Block** counts charges, up to max block. When a hit lands:
  - block ≥ damage: you take 10% (so 0 below a hit of 10) and lose 1 block;
  - otherwise, with any block: you take half and lose 1 block;
  - then a block-breaking hit drops what block is left to 0 and you take 10%
    of the damage still due, if any was (so a covered hit under 10 breaks
    nothing).
- **Bleeding** lasts `damage ÷ 3` turns (the damage you took, after block); a
  bleeding hit that deals less than 3 doesn't start it. One second after each
  card you play, you lose 10% of max HP and a turn comes off; the last turn
  ends it. A bleeding hit while you already bleed never shortens it: you bleed for
  its own `damage ÷ 3` turns or for those you have left, whichever is more.

**On screen**, under your HP bar: "Block 1/3" (charges, out of your max), with the
rule in a sentence when you point at the shield or the words; and, only while you
bleed, "Bleeding: −1 HP for 3 turns": what each tick takes and how many are left
(`BattleRules.bleed_loss` and `bleed_turns_left`). Both HP bars are red with the
numbers on them, which stop at 0.

## Ore and the forge

- Clearing a floor takes you to floor `n` (one up) and gives ore from `n ÷ 2` to
  `2n`: clearing floor 0 gives 0 to 2, floor 1 gives 1 to 4.
- Reaching a floor that is a multiple of 3 (3, 6, 9...) also gives 1 regenerate ore
  and 1 buff ore (`BattleRules.SPECIAL_ORE_FLOORS`, `SPECIAL_ORE_REWARD`).
- A new game starts with 0 ore, 3 regenerate ores and 5 buff ores. Restart keeps
  all three and earns none itself; climbing again earns them again.
- In the forge, under each card:
  - **Upgrade:** 1 ore: power +1, level +1 (and maybe a buff level, above).
  - **Buff+:** 1 buff ore: buff level +1 (switches the buff on).
  - **Regenerate:** 1 regenerate ore: the card is rerolled like a new card
    (type, power, buff, threshold), back to level 1 with its buff off.
  - Hold Upgrade or Buff+ to repeat it: again after 0.3 s, so a slow click spends one
    ore, then about 11 times a second (Regenerate acts once per press).
- **Continue** starts the next floor.

**On screen**, the whole deck at once, each card with its buttons under it:

- Beside the title, what the floor just cleared gave: "Floor 2 cleared: +3 ore,
  +1 regenerate ore, +1 buff ore", or "no ore this time" (`FloorReward`).
- The three stocks at the top right, each ore in its own colour: ore green,
  regenerate ore blue, buff ore amber. Pointing at one says what it pays for, and
  for the last two which floor gives the next.
- Each button has its price and that ore's icon ("Upgrade · 1"). It is greyed out
  on every card as soon as you can't pay; a held button stops there.
- Under the card, when its buff comes: "Buff at Lvl 6: +Block" while it is off,
  "+Block Lvl 1, next at Lvl 12" (in gold) once it's on. The card's own level is
  spelled out here ("Lvl 5").
- Pointing at a button says what it would do to that card ("Power 4 → 5, Lvl 5 → 6.
  Its buff becomes +Block Lvl 1."), and at the buff line what the buff does.
  `ForgePreview` (`scripts/model/forge_preview.gd`) words all of it from the rules.

**What the forge does shows on the card** (`ForgeEffects`, `Card.placeForged`), over in
half a second or so (a buff's name in one); the numbers and the buttons are already right,
and nothing waits for it:

- Upgrade: a hammer blow. The card is knocked and springs back, sparks fly off it, and its
  power jumps, in gold, to the new number. A held button soon strikes 11 times a second: each
  blow starts the bounce over.
- A buff that comes on or goes up a level, by Upgrade or by Buff+: the card lights up in
  gold with the buff's name over it ("+Block Lvl 2"), and a small bell rings. Held, the
  gold stays up and the name counts up in its place.
- Regenerate: the old card turns over, shows its back, and comes round as the new one. The
  buff line under it is the new card's at once.
- Asking for ore you don't have (pressing a greyed button, or holding one until the ore
  runs out) shakes that ore's counter, its number red, with one dull knock per press.
- Continue ends all of it at once; pausing holds it.

## Controls

The mouse, the keyboard or a controller, any of them at any time (`Controls`,
`scripts/ui/controls.gd`).

**Mouse:** point at a card in the hand to see what it will do, click it to play
it; click the deck or discard pile to look through it; point at the enemy's hit
or trait line, or at your block, for what it means; in the forge, point at a
button, a buff line or an ore for what it does, and hold Upgrade or Buff+ to
repeat it.

| | Keyboard | Controller |
|---|---|---|
| Move | Arrows or W A S D | D-pad or left stick |
| Confirm | Enter or Space | A |
| Back | Esc | B |
| Pause, and go on | Esc | Start |
| In the forge, go to Continue | C | Y |

**In a battle** (`HandFocus`): left and right go over the hand, and the card they are on
lifts with its preview, as under the mouse; Confirm plays it. Past the first card is the
deck pile, past the last the discard pile: Confirm opens one, Back closes it. Up goes to
the enemy's trait line and then its hit line, left from there to your block, each with its
hover text; down goes back to the hand. Each new hand lifts its middle card once it can be
played.

**In the forge:** the first card's Upgrade has the focus. Up and down go through a card's
buff line and three buttons, left and right to the next card; over the top row are the
three ores, and Continue is under the last row and to the right of the last card. The
focused one shows its hover text beside it. Confirm held repeats Upgrade or Buff+, until
it is let go, the ore runs out or the focus moves. A greyed button can be focused too, and
says why it is grey.

**Which one leads:** the last one used. A key that moves or confirms, or a pad's button or
stick, takes over from the mouse; the mouse takes over again when it is moved or clicked,
not when it is nudged. While the keys or a pad lead, the pointer is hidden, nothing under it
is pointed at, the focus has a gold ring, and a line at the bottom (at the right in the
forge) names the buttons for that device. With the mouse there is neither. The first press
after the mouse, with nothing lifted or ringed on screen, only shows where the focus is.

**One press does one thing:** Back closes what is in front (How to play, then the pause
menu, then an open pile), and with nothing open in a battle or the forge Esc pauses. B
never pauses. When a menu closes, the focus goes back to where it was.

**The menus' buttons click softly** when pressed (the main menu, How to play, the credits, the
pause menu, Game Over), and Back, by the button, Esc or B, clicks lower. Leaving the pause menu by
Esc, B or Start, or How to play by Start, makes no sound. The forge's buttons, the cards and the
piles have their own sounds only.

**How to play**, in the main menu and the pause menu, opens one page with the loop in
five lines, the four card types and what the forge is for (`Scenes/how_to_play.tscn`:
its words change with the rules here). Back, Esc, or a pad's B or Start goes back to the menu
it came from; opened from the pause menu, the battle stays paused.

**The credits**, in the main menu, are one text that scrolls (`Scenes/credits.tscn`). The names
come first and show without scrolling: art, code, the soundtrack and the sounds, with the address
and the licence's address of each CC-BY work, as `CREDITS.md` has them. Under "Made with Godot
Engine" come the engine's licence, who made its parts, and their licences, read from the engine
itself. The wheel, Up / Down, Page Up / Page Down, Home / End, and a pad's D-pad or sticks scroll
it. Back stays on screen with the focus on it: Enter or A presses it, Esc or B goes back, from
anywhere in the text.
