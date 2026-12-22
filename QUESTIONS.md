# Waiting on you

The questions for the owner from [ROADMAP.md](ROADMAP.md), each linked to its item, in the
roadmap's order. Answer after a question, here. Each answer becomes an item in the roadmap (or a
note that it's kept as it is), and its question comes off this list.

**This file is the owner's to edit.** Claude never writes to it while it has changes not yet
committed: the questions of items landed meanwhile wait, and are added once your answers are
taken in. So save, then say so.

**Tier A**
- [N17](docs/roadmap-built.md#n17-our-own-sounds-in-place-of-the-uncredited-ones) (our own
  sounds). Chosen while building it:
  - The new sounds (the blade, the shield, the heal, the miss, the game over phrase) and every
    sound's loudness were set without hearing them. Play a few floors: which should change?
  - Menu and forge buttons stay silent, as before. The sound library can give every button a
    soft click (and a back sound for Back). Want that?

**Tier B**
- [N5](docs/roadmap-built.md#n5-see-what-the-enemy-will-do) (what the enemy will do, under its HP
  bar). The words and look chosen while building it:
  - Misses: "Hits 1–6, can miss" shows the hits that land; the hover gives the chance ("misses
    45% of the time"). Keep, or another wording?
  - "Every hit makes you bleed" / "Every hit breaks your block" when every hit that lands is
    above the threshold (an Orc III always). Keep?
  - The block-break hover leaves out that the breaking hit then deals only 10% of what got
    through (too long for one sentence). Fine?
  - The panel: dark, right-aligned under the HP bar, gold name, the small sword as the hit
    line's icon. While it's wide, the red "−N" after your card overlaps its corner (N11 replaces
    that number). Fine?
- [N6](docs/roadmap-built.md#n6-see-what-a-card-will-do-before-you-play-it) (what a card will do,
  shown over the card you point at). Chosen while building it:
  - "Block +4 (you'd have 5/5; 2 are wasted)" says the block you really gain, while "Heal 4: you
    +2" starts with the card's power. Keep both, or make them alike?
  - A heal with the +MaxHP buff draws your HP bar on the new max while you point at it, so its
    fill shrinks a little. Fine?
- [N7](docs/roadmap-built.md#n7-hp-block-and-bleeding-you-can-read-at-a-glance) (HP, block and
  bleeding). The shield's art is black and vanished on the wall, so it is tinted steel blue on
  screen (your art file is unchanged). Keep the blue, or another colour?
  - Bleeding, a rule kept from the jam build: a new bleeding hit replaces the turns you have left,
    even with fewer (a weak or blocked one leaves a single tick), so it can help you. Keep it, or
    should a hit never shorten a bleeding?
- [N8](docs/roadmap-built.md#n8-a-forge-that-shows-its-prices-and-what-each-card-will-become) (the
  forge). Chosen while building it:
  - A held button repeats after 0.09 s, as it always did, so a slow single click on Buff+ can spend
    two of your few buff ores. Wait about 0.3 s before the first repeat? (Suggested; not done yet.)
  - The price is a number and the ore's icon ("Upgrade · 1" and the green ore), since "1 regenerate
    ore" doesn't fit under a card. Fine?
  - Regenerate ore is blue, buff ore amber, and the forge's panels are dark iron with gold. The How
    to play and game over screens will use the same look. Fine?
- [N18](docs/roadmap-built.md#n18-regenerate-and-buff-ore-earned-as-you-climb) (earned ores). Set to
  a default while building it:
  - One regenerate ore and one buff ore every 3 floors (reaching 3, 6, 9...). More, fewer, or
    another rhythm?
  - After a Restart you climb from floor 0 again and earn them again at 3, 6, 9, as the plain ore
    does, so restarting over and over collects them. Fine, or only on floors above your record?
- [N9](docs/roadmap-built.md#n9-whose-turn-it-is-and-a-how-to-play-page) (How to play and the turn
  banner):
  - Read the How to play page (main menu): is anything missing or badly put? To stay at five lines
    it leaves out bleeding, buffs unlocking through Upgrade, and the ores earned every 3 floors.
  - "Your turn" sits over the middle of the enemy for about a second. Fine there?

**Tier C**
- [N10](docs/roadmap-built.md#n10-cards-that-deal-lift-fly-and-shuffle) (moving cards):
  - The deal, play and shuffle sounds were set without hearing them, soft and under the music. Too
    quiet, too loud, or wrong for a card?
  - Cards are dealt face up from the deck. Would you rather see them turn over on the way?
- [N11](docs/roadmap-built.md#n11-hits-that-land-numbers-flashes-hit-stop-shake) (hits that land).
  Play a few floors and say what to change:
  - The view shakes with the damage you take, and a card that takes 40% or more of the enemy's max
    HP holds the game still for a blink (on floor 0, with 5 to 10 HP, that is many cards). Too much,
    too little?
  - A Heal at full HP pops "+0" and a Block at the max "Block +0" (what you really gained). Fine?
  - Your numbers pop just right of your HP bar, and the enemy's in its middle. Fine there?
- [N12](docs/roadmap-built.md#n12-the-enemys-attack-you-can-see-coming-and-feel) (the enemy's attack).
  Fight a few enemies and say what to change:
  - The edges of the view turn red when you are hurt, softly, stronger with the damage. Too much, too
    little?
  - The enemy draws back for about a third of a second, then comes at you at 1.4 times its size. Closer,
    or less?
  - A blocked hit that takes your last block shatters the shield, as the break sound already plays there,
    while the words still say "Blocked". Fine, or only for hits that break the block?
- [N13](docs/roadmap-built.md#n13-floor-cleared-the-enemy-falls-the-ore-pours-in) (floor cleared).
  Clear a few floors and say what to change:
  - The ore lands on the counter without a sound. Should it tick as it counts up?
  - Regenerate and buff ore are only named in the banner, since the battle has no counter for them (the
    forge does). Fine, or do you want to see them in battle too?
- [N14](docs/roadmap-built.md#n14-forge-effects-sparks-ticks-and-unlocks) (forge effects).
  Forge a few cards with the sound on and say what to change:
  - The sparks at each upgrade, and the gold glow when a buff comes on. Too much, too little?
  - Three new sounds: a small bell for a buff, a card turning over for Regenerate, a dull knock when you
    can't pay. Do they fit?
  - Buff+ rings the bell but has no hammer (it was silent before). Should it strike too?
- [N15](docs/roadmap-built.md#n15-a-game-over-screen-worth-reading) (the game over screen).
  Lose a run or two and say what to change:
  - The panel still comes 5 s after you die, as in the jam. Does that feel long, now that the battle stays
    in view?
  - What Restart keeps and what the main menu loses are written beside the buttons. Are the words right?
  - "New record!" fades in with the rest. Should it have a sound or an effect of its own?
- [N16](docs/roadmap-built.md#n16-keyboard-and-controller-play) (keyboard and controller).
  Play a floor and the forge with your controller, then change to the mouse, and say what to change:
  - Does it work on your real controller? The tests only send its events.
  - Each new hand lifts its middle card by itself. Fine, or the first one?
  - After the mouse, the first press only shows where the focus is, so nothing is played by surprise.
    Fine, or should it act at once?
  - Esc on an open pile now closes the pile instead of pausing over it. Fine?

**Tier D**

**Tier E**
