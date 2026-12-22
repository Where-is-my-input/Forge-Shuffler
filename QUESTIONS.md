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
    - **Claude's choice (22 December 2026):** Yes, in the menus only: a soft click, and a lower one
      for Back. The forge's buttons already have the hammer, the bell and the knock. Going in as
      N21. Listen whether it's too much with a controller.

**Tier B**
- [N5](docs/roadmap-built.md#n5-see-what-the-enemy-will-do) (what the enemy will do, under its HP
  bar). The words and look chosen while building it:
  - Misses: "Hits 1–6, can miss" shows the hits that land; the hover gives the chance ("misses
    45% of the time"). Keep, or another wording?
    - **Claude's choice (22 December 2026):** Keep it: the line says what can hurt you, and the
      exact odds are one hover away.
  - "Every hit makes you bleed" / "Every hit breaks your block" when every hit that lands is
    above the threshold (an Orc III always). Keep?
    - **Claude's choice (22 December 2026):** Keep it: a threshold below every hit would only be a
      number to work out.
  - The block-break hover leaves out that the breaking hit then deals only 10% of what got
    through (too long for one sentence). Fine?
    - **Claude's choice (22 December 2026):** Fine. It only ever hurts less than the text suggests.
  - The panel: dark, right-aligned under the HP bar, gold name, the small sword as the hit
    line's icon. While it's wide, the red "−N" after your card overlaps its corner (N11 replaces
    that number). Fine?
    - **Claude's choice (22 December 2026):** Fine as it is.
- [N6](docs/roadmap-built.md#n6-see-what-a-card-will-do-before-you-play-it) (what a card will do,
  shown over the card you point at). Chosen while building it:
  - "Block +4 (you'd have 5/5; 2 are wasted)" says the block you really gain, while "Heal 4: you
    +2" starts with the card's power. Keep both, or make them alike?
    - **Claude's choice (22 December 2026):** Keep both. A Chupa-Cu splits your heal, and the split
      reads better starting from the card's power.
  - A heal with the +MaxHP buff draws your HP bar on the new max while you point at it, so its
    fill shrinks a little. Fine?
    - **Claude's choice (22 December 2026):** Fine: it shows the new max, which is what the buff
      gives.
- [N7](docs/roadmap-built.md#n7-hp-block-and-bleeding-you-can-read-at-a-glance) (HP, block and
  bleeding). The shield's art is black and vanished on the wall, so it is tinted steel blue on
  screen (your art file is unchanged). Keep the blue, or another colour?
  - **Claude's choice (22 December 2026):** Keep the blue. It is far from the red of the HP bar and
    shows on the dark wall.
  - Bleeding, a rule kept from the jam build: a new bleeding hit replaces the turns you have left,
    even with fewer (a weak or blocked one leaves a single tick), so it can help you. Keep it, or
    should a hit never shorten a bleeding?
    - **Claude's choice (22 December 2026):** A hit never shortens it: you keep the longer of the
      two. Being hit shouldn't heal you, and blocking still keeps a new bleeding short. Going in as
      N21, one line to undo. See whether Samara gets too hard on floors 5 and up.
- [N8](docs/roadmap-built.md#n8-a-forge-that-shows-its-prices-and-what-each-card-will-become) (the
  forge). Chosen while building it:
  - A held button repeats after 0.09 s, as it always did, so a slow single click on Buff+ can spend
    two of your few buff ores. Wait about 0.3 s before the first repeat? (Suggested; not done yet.)
    - **Claude's choice (22 December 2026):** Yes, 0.3 s, for Upgrade and Buff+; then every 0.09 s
      as before. Going in as N21.
  - The price is a number and the ore's icon ("Upgrade · 1" and the green ore), since "1 regenerate
    ore" doesn't fit under a card. Fine?
    - **Claude's choice (22 December 2026):** Fine: the ore's name is in the hover text.
  - Regenerate ore is blue, buff ore amber, and the forge's panels are dark iron with gold. The How
    to play and game over screens will use the same look. Fine?
    - **Claude's choice (22 December 2026):** Fine.
- [N18](docs/roadmap-built.md#n18-regenerate-and-buff-ore-earned-as-you-climb) (earned ores). Set to
  a default while building it:
  - One regenerate ore and one buff ore every 3 floors (reaching 3, 6, 9...). More, fewer, or
    another rhythm?
    - **Claude's choice (22 December 2026):** Keep every 3 floors. See whether you ever have a buff
      ore to spare by floor 6.
  - After a Restart you climb from floor 0 again and earn them again at 3, 6, 9, as the plain ore
    does, so restarting over and over collects them. Fine, or only on floors above your record?
    - **Claude's choice (22 December 2026):** Fine: each pair costs three floors played, and Restart
      keeping what you earned is the game's idea.
- [N9](docs/roadmap-built.md#n9-whose-turn-it-is-and-a-how-to-play-page) (How to play and the turn
  banner):
  - Read the How to play page (main menu): is anything missing or badly put? To stay at five lines
    it leaves out bleeding, buffs unlocking through Upgrade, and the ores earned every 3 floors.
    - **Claude's choice (22 December 2026):** Keep the five lines. The game explains those three
      where they happen: the bleeding line under your HP, the buff line under each forged card, and
      the floor banner.
  - "Your turn" sits over the middle of the enemy for about a second. Fine there?
    - **Claude's choice (22 December 2026):** Fine: it is where you are looking, and it never holds
      a card back.

**Tier C**
- [N10](docs/roadmap-built.md#n10-cards-that-deal-lift-fly-and-shuffle) (moving cards):
  - The deal, play and shuffle sounds were set without hearing them, soft and under the music. Too
    quiet, too loud, or wrong for a card?
  - Cards are dealt face up from the deck. Would you rather see them turn over on the way?
    - **Claude's choice (22 December 2026):** Keep them face up: you can read the hand sooner, and
      the turn-over stays special to Regenerate.
- [N11](docs/roadmap-built.md#n11-hits-that-land-numbers-flashes-hit-stop-shake) (hits that land).
  Play a few floors and say what to change:
  - The view shakes with the damage you take, and a card that takes 40% or more of the enemy's max
    HP holds the game still for a blink (on floor 0, with 5 to 10 HP, that is many cards). Too much,
    too little?
    - **Claude's choice (22 December 2026):** Keep both as they are.
  - A Heal at full HP pops "+0" and a Block at the max "Block +0" (what you really gained). Fine?
    - **Claude's choice (22 December 2026):** Fine: it says the card was wasted.
  - Your numbers pop just right of your HP bar, and the enemy's in its middle. Fine there?
    - **Claude's choice (22 December 2026):** Fine there.
- [N12](docs/roadmap-built.md#n12-the-enemys-attack-you-can-see-coming-and-feel) (the enemy's attack).
  Fight a few enemies and say what to change:
  - The edges of the view turn red when you are hurt, softly, stronger with the damage. Too much, too
    little?
    - **Claude's choice (22 December 2026):** Keep it as it is.
  - The enemy draws back for about a third of a second, then comes at you at 1.4 times its size. Closer,
    or less?
    - **Claude's choice (22 December 2026):** Keep it: long enough to see coming, short enough not
      to wait for.
  - A blocked hit that takes your last block shatters the shield, as the break sound already plays there,
    while the words still say "Blocked". Fine, or only for hits that break the block?
    - **Claude's choice (22 December 2026):** Fine: your block is gone either way, and the picture
      and the sound agree.
- [N13](docs/roadmap-built.md#n13-floor-cleared-the-enemy-falls-the-ore-pours-in) (floor cleared).
  Clear a few floors and say what to change:
  - The ore lands on the counter without a sound. Should it tick as it counts up?
    - **Claude's choice (22 December 2026):** Yes, a small tick as each ore lands. Going in as N21.
      Listen whether six in a row is too busy.
  - Regenerate and buff ore are only named in the banner, since the battle has no counter for them (the
    forge does). Fine, or do you want to see them in battle too?
    - **Claude's choice (22 December 2026):** Fine in the banner only: you can't spend them in
      battle.
- [N14](docs/roadmap-built.md#n14-forge-effects-sparks-ticks-and-unlocks) (forge effects).
  Forge a few cards with the sound on and say what to change:
  - The sparks at each upgrade, and the gold glow when a buff comes on. Too much, too little?
    - **Claude's choice (22 December 2026):** Keep both as they are.
  - Three new sounds: a small bell for a buff, a card turning over for Regenerate, a dull knock when you
    can't pay. Do they fit?
  - Buff+ rings the bell but has no hammer (it was silent before). Should it strike too?
    - **Claude's choice (22 December 2026):** No: the bell alone tells Buff+ from Upgrade with your
      eyes on the ore.
- [N15](docs/roadmap-built.md#n15-a-game-over-screen-worth-reading) (the game over screen).
  Lose a run or two and say what to change:
  - The panel still comes 5 s after you die, as in the jam. Does that feel long, now that the battle stays
    in view?
    - **Claude's choice (22 December 2026):** 3 s instead of 5. The battle is over and nothing can
      be done meanwhile. Going in as N21, one number to undo.
  - What Restart keeps and what the main menu loses are written beside the buttons. Are the words right?
    - **Claude's choice (22 December 2026):** Keep the words.
  - "New record!" fades in with the rest. Should it have a sound or an effect of its own?
    - **Claude's choice (22 December 2026):** No sound: the game over phrase plays at that moment.
      An effect can come with N20.
- [N16](docs/roadmap-built.md#n16-keyboard-and-controller-play) (keyboard and controller).
  Play a floor and the forge with your controller, then change to the mouse, and say what to change:
  - Does it work on your real controller? The tests only send its events.
  - Each new hand lifts its middle card by itself. Fine, or the first one?
    - **Claude's choice (22 December 2026):** Keep the middle one: any other card is at most one
      press away.
  - After the mouse, the first press only shows where the focus is, so nothing is played by surprise.
    Fine, or should it act at once?
    - **Claude's choice (22 December 2026):** Fine: a card can't be taken back.
  - Esc on an open pile now closes the pile instead of pausing over it. Fine?
    - **Claude's choice (22 December 2026):** Fine: Esc leaves what is in front, as in the menus.

- [N20](ROADMAP.md#n20) (the game in PS1-style 3D). [Samara](docs/roadmap-built.md#n20b-samara-as-a-3d-model) is a
  3D model since 0.10.0: [in motion](build/questions/n20b/samara.mp4),
  [each drawing beside its model](build/questions/n20b/drawing-and-model.png), [her moves](build/questions/n20b/moves.png).
  The [Greato Doggo](docs/roadmap-built.md#n20c-the-other-three-enemies-as-3d-models) is one since 0.11.0:
  [in motion](build/questions/n20c/greato-doggo.mp4),
  [beside its drawings](build/questions/n20c/greato-doggo-drawing-and-model.png), [its moves](build/questions/n20c/greato-doggo-moves.png).
  And [the Orc](docs/roadmap-built.md#n20c-the-other-three-enemies-as-3d-models) since 0.12.0:
  [in motion](build/questions/n20c/orc.mp4), [beside its drawings](build/questions/n20c/orc-drawing-and-model.png),
  [its moves](build/questions/n20c/orc-moves.png). The Chupa-Cu is being made the same way.
  - Is she still the Samara you know? Her head is a sixth bigger than drawn and her face two fifths, so that the
    eye and the smile read in the big pixels, and Samara III's black is a little lighter, to stand out from the arch.
  - And the Greato Doggo? Its head is 14% bigger than drawn and its mouth a little wider, so that the grin reads.
  - And the Orc? Its head and the bone of its arm are a little bigger than drawn, and its fires are hotter, a yellow heart
    and orange edges, because the drawing's peach looked like straw.
  - Laying @Makaai_'s and @Ikkisoad's drawings over models changes how their art is seen. Do you want to
    show them Samara's pictures before a build with the models goes out?
  - The forge's 15 card panels hide most of a 3D forge. Leave the screen as it is, or rearrange it?
    - **Claude's choice (22 December 2026):** Leave it. Seeing all 15 cards is worth more, and the menu
      shows the forge whole.

**Tier D**

- [Proposals](ROADMAP.md#proposals-claude-22-december-2026) (what would most improve the game). Nothing is
  started. A yes puts it in the queue; Claude would go in this order:
  - The record survives closing the game (S)?
  - A settings page: music, sounds, fullscreen, faster turns (S)?
  - A tool that measures how far runs go and what ends them (S)?
  - You see the enemy's next hit, not only its range (M)?
  - Every third floor you choose one of three new cards for your deck (M)?
  - A boss every ten floors (M)?

**Tier E**
