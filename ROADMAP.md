# Roadmap

What is planned for Forge Shuffler, roughly in order. This file is updated as items land.

The game as it plays today is written down in [docs/how-it-plays.md](docs/how-it-plays.md).

## Done

- **April 2024:** the game jam build (battle, forge, four enemy kinds, pause menu), then the
  regenerate and buff ores. Version 0.1.0 from here on.
- **9 December 2026:** the project opens in Godot 4.7; this roadmap.

## Now

What's waiting on you, then the work queue, ranked in tiers A to E.

Built items' notes are kept in [docs/roadmap-built.md](docs/roadmap-built.md), in this file's
order: each leaves a one-line stub here that links to them.

Size: **S** is up to a day, **M** a few days, **L** a week or more.

### Waiting on you
The questions for you are in [QUESTIONS.md](QUESTIONS.md). Answer there.

### Work queue (ranked 9 December 2026)
Work goes **top to bottom, one task at a time**, and keeps going until the queue is empty (your
project rule). Claude's agents and Codex's tasks count together, and each runs in its own
worktree. An item that touches the same systems as one in flight, or builds on one, waits for
it. Fixes and improvements come first; new features come last.

**Codex** takes the small tasks (S items, and M items kept to one or two systems), checked by
Claude with the `codex-handoff` skill. The rest go to a fresh Claude agent per item.

**Claiming.** Before starting an item, add `(being built: <name>)` to its line under **Open
items**, commit and push. Skip items already marked.

**The version** (project.godot's `application/config/version`) goes up with every landing on
main: a new feature raises the middle number and sets the last to 0 (0.1.4 → 0.2.0); a fix or
a small change raises the last (0.1.0 → 0.1.1). Docs-only and test-only changes don't bump.

**Effort follows size.**
- **Small changes get a low-effort build** (S items, or a change kept to one or two systems):
  make the change, run the tests that cover it, update the item here, commit, and report. No
  separate review. Anything you can see on screen is still checked by a windowed screenshot.
- **Bigger items** (L, or ones that reach across many systems) are reviewed before they're
  reported.
- **A fresh agent for each item,** briefed with the item's text, the files and systems it
  touches, the items it must not do or make harder, these rules, and what to report.

**How it's built here.** Typed GDScript with warnings as errors (from N4 on); player-facing
text through `tr()`; rules in a pure model that the scenes play back (from N4 on); every item
ships a headless test (`bash addons/wimi_test/run_tests.sh`, from N1 on); Godot runs from bash
with `--log-file` and a timeout. Generated sounds and art are listed in `CREDITS.md`.

#### Open items
The queue at a glance, in its order. "being built" items are in a worktree now; "after N..."
items wait for that one to land first (they change the same code).

**Tier A**
- N17 (S) - our own sounds in place of the uncredited ones

**Tier B**
- N5 (M) - see what the enemy will do (being built: Claude)
- N6 (M) - see what a card will do before you play it (after N5)
- N7 (S) - HP, block and bleeding you can read at a glance
- N8 (M) - a forge that shows its prices and what each card will become
- N18 (S) - regenerate and buff ore earned as you climb
- N9 (S) - whose turn it is, and a How to play page

**Tier C**
- N10 (M) - cards that deal, lift, fly and shuffle
- N11 (M) - hits that land: numbers, flashes, hit stop, shake (after N10)
- N12 (M) - the enemy's attack you can see coming and feel (after N11)
- N13 (S) - floor cleared: the enemy falls, the ore pours in (after N11)
- N14 (M) - forge effects: sparks, ticks and unlocks (after N8)
- N15 (S) - a game over screen worth reading (after N13)
- N16 (M) - keyboard and controller play (after N10, N14)

**Tier D**

**Tier E**

#### Added, by date

**Added 9 December 2026:** the first roadmap, from your request: "Build this projects roadmap,
let's finish up this project by making it clearer to play with more satisfying effects." Read
from the code and a playthrough on Godot 4.7, as N1–N16.
- **Tier A** has three bugs found on the way: the main menu lost its logo and background in
  the July 2024 "enemy attack anim" commit and every battle logs two errors (N1, which also
  brings in the test runner every later item needs); the hand is placed by the window's pixel
  size, so it misses the screen in a bigger window or the web build (N2); a new game keeps the
  old run's ore (N3).
- **Tier B is "clearer to play".** First the battle rules in one typed, tested place (N4), so
  the screen can say exactly what will happen: the enemy's hit and trait (N5), what a card will
  do against it (N6), the status bars (N7), the forge's prices and buffs (N8), and whose turn
  it is, with a How to play page (N9). Most of today's rules are invisible to a player
  (magic weakness, stolen healing, bleed and block-break chances, buff thresholds, the
  regenerate and buff ore stocks).
- **Tier C is "more satisfying effects"**: moving cards (N10), hit feedback (N11), the enemy's
  attack (N12), the floor clear (N13), the forge (N14) and the game over screen (N15). Keyboard
  and controller play (N16) closes it: a house rule for every game, and the game is mouse-only
  today.

**Added 11 December 2026:** your answers of 10 December in QUESTIONS.md, as N17–N18.
- **Credits:** "Forging Flames" and "Black Smith Sounds" are both CC-BY 3.0 on OpenGameArt
  (read from the pages you linked); `CREDITS.md` now says so, with the links. The Houshou Marine
  clip stays, as you said. The uncredited sounds are swapped for ones we own: N17, in Tier A
  because a public repo can't carry sounds of unknown licence.
- **N3:** the regenerate and buff ores are earned as you climb: N18, in Tier B after the forge
  that shows them (N8).
- **N5:** the enemy names stay as the art files have them; noted in N5.

#### A. Top priority: performance, bugs and broken controls
- N1. Tests run, the game starts without errors, the menu gets its logo back. ✅ Built 9
  December 2026, by Codex ([notes](docs/roadmap-built.md#n1-tests-run-the-game-starts-without-errors-the-menu-gets-its-logo-back)).
- N2. The hand lands off screen in a bigger window or the web build. ✅ Built 9 December 2026, by Codex
  ([notes](docs/roadmap-built.md#n2-the-hand-lands-off-screen-in-a-bigger-window-or-the-web-build)).
- N3. A new game from the menu keeps the last run's ore. ✅ Built 9 December 2026, by Codex
  ([notes](docs/roadmap-built.md#n3-a-new-game-from-the-menu-keeps-the-last-runs-ore)).
- <a id="n17"></a>N17. **Our own sounds in place of the uncredited ones (S).** Added 11 December
  2026, from your answer in QUESTIONS.md (10 December 2026) on the sounds nobody credited
  (punches, swords, swings, metal, spells, armour, `GameOver.wav`): "No, swap them for the ones
  we own."
  - Every sound in `sfx/` without a known licence is replaced: the hits, block, heal, magic,
    miss and swing sounds and the first game over sound. The team's own sounds in
    `Original-Assets/audio/SFX` (hit, slice, cracking, snap, click, box) are used where they
    fit; the rest are made by the studio's synth (`wimi_audio`'s WimiSynth) from recipes kept
    in the repo.
  - The old files leave the repo (and `sfx/interface1.wav`, unused). `CREDITS.md` lists each
    new sound and where it comes from; the in-game credits screen names the CC-BY 3.0 licence
    of the music and the forge hammers, as that licence asks.
  - Kept as they are: "Forging Flames" and "Black Smith Sounds" (CC-BY 3.0), and the Houshou
    Marine clip (**your answer, 10 December 2026:** "It can stay").
  - **Done when:** no file in `sfx/` lacks a licence or a source in `CREDITS.md`, a test plays
    every battle and game over sound and finds each one loaded, and a playthrough sounds right.

#### B. Small improvements
- N4. The battle rules in one place, typed and tested. ✅ Built 9 December 2026
  ([notes](docs/roadmap-built.md#n4-the-battle-rules-in-one-place-typed-and-tested)).
- <a id="n5"></a>N5. **See what the enemy will do (M).** Added 9 December 2026, from "making it
  clearer to play".
  - Under the enemy's HP bar: its name and variant, its next hit as a range ("hits 3–10"
    instead of today's lone attack number) and its trait in a short line: "Strong hits make
    you bleed", "Strong hits break your block", "Weak to magic ×2", "Steals 50% of your
    healing". Where a trait has a threshold, the line says it ("hits above 6 make you bleed").
  - Hovering the line explains it in a sentence.
  - **Your answer (10 December 2026)** on the names (Chupa-Cu, Greato Doggo, Samara and Orc,
    with I, II, III for the variants, from the art files): "Fine."
  - **Done when:** for every kind and variant, the shown range and trait match the model (a
    test reads them from the screen nodes), and a windowed screenshot shows them readable over
    the art.
  - ✅ **Built (11 December 2026).** Under the enemy's HP bar, on a dark panel, the enemy now
    shows its name with I, II or III for the variant ("Samara II"), the hits it can land next
    to the sword ("Hits 3–10", or "Hits 1–6, can miss" when some rolls are 0 or less) and its
    trait: "Steals 50% of your healing", "Weak to magic ×2", "Hits above 6 make you bleed",
    "Hits above 9 break your block", or "Every hit ..." where every hit that lands is above the
    threshold. Pointing at the hit or trait line (or the sword) shows a sentence explaining it,
    wrapped on a solid panel. The lone attack number is gone. All the words come from one
    place, `EnemyIntent` (`scripts/model/enemy_intent.gd`), worked out from `BattleRules`; the
    scene only shows them. `docs/how-it-plays.md` says what the panel shows. New for later
    items: `tools/shot.gd` takes windowed screenshots of a seeded battle, by enemy kind, variant
    and attack, with a card played or a line hovered.
    - **The numbers:** 44 tests, 14,296 checks, all pass; 28 s for the tests (about 45 s with
      the import and compile check). The PC was busy: the same run without N5 took 32 s just
      before, and N5's own tests take about 1 s of it.
    - **Tests:** `tests/enemy_intent_test.gd` (4 tests, 4,477 checks) opens a seeded battle and,
      for the 4 kinds × 3 variants at attacks 1 to 25, sets the enemy up and reads the name, hit
      and trait lines and both hover texts from the screen nodes. The expected words are worked
      out from the rules roll by roll: which rolls land and which bleed or break block (every
      "Hits above N" is checked true for every hit that lands), and what a Heal or Magic card
      of 100 does against it. It also checks the panel stays in the view, under the HP bar, as
      wide as its longest line; that the lines take the mouse and the hover panel wraps; the
      words at every attack from 1 to 40; and the edge cases. `tests/battle_scene_test.gd` reads
      the three lines where it read the attack number.
    - **Screenshots** (windowed, 1152×648): a Samara II and a Greato Doggo III on floor 0, an
      Orc III, a Samara III with its bleed hover, a Chupa-Cu II with its hit hover, and the
      panel next to the red "−N" after a card: readable over the wall and the torches.
    - **Try by hand:** play a few floors and read the panel under the enemy's HP bar; point at
      the "Hits" line and the trait line. On floor 0 every kind can miss, and a Samara or Orc
      shows a low threshold; an Orc III always says "Every hit breaks your block".
    - **For you to decide:**
      - Misses: "Hits 1–6, can miss" (the hits that land, then "can miss"); the hover gives the
        chance ("misses 45% of the time").
      - "Every hit makes you bleed" / "Every hit breaks your block" when every hit that lands
        is above the threshold (an Orc III always, a Samara III at attack 1 or 2). "Hits too
        weak to ..." is written too, but today's numbers never reach it.
      - The block-break hover says the hit knocks all your block away, and leaves out that the
        breaking hit then deals only 10% of what got through (true only when block was left
        after the usual one charge: too long for one sentence).
      - The look: a 72% dark panel, right-aligned under the HP bar, growing left for long
        lines; gold name; the small sword kept as the hit line's icon. When the panel is wide,
        the red "−N" damage number overlaps its top-left corner (N11 replaces that number).
      - The hover texts need a mouse (the game is mouse-only today); the lines themselves are
        always shown.
- <a id="n6"></a>N6. **See what a card will do before you play it (M).** Added 9 December 2026,
  from "making it clearer to play".
  - Pointing at a card in the hand lifts it and shows what playing it does right now, against
    this enemy: "Deal 6", "Deal 6 → 12 (weak to magic)", "Heal 4: you +2, it +2 (it steals
    50%)", "Block +3 (you'd have 3/3; 1 is wasted)", plus its buff when it has one ("Buff Lvl 2:
    max block +2 for this run").
  - The enemy's HP bar shows the damage to come as a lighter chunk; your own HP bar shows a
    heal to come.
  - **Done when:** a test hovers each card type against each enemy kind and the preview's
    numbers match what playing it then does; a windowed screenshot shows a lifted card and
    its preview.
- <a id="n7"></a>N7. **HP, block and bleeding you can read at a glance (S).** Added 9 December
  2026, from "making it clearer to play".
  - HP bars in colour (yours and the enemy's), with the numbers kept on them.
  - Block reads as charges ("Block 1/3") with a one-line hint on hover: "Each hit uses one. A
    hit no bigger than your block does almost nothing; a bigger one is halved."
  - Bleeding shows how much it takes and for how long ("Bleeding: −1 HP for 3 turns") instead
    of a bare "x3".
  - **Done when:** a test sets block and bleeding and reads the labels; a windowed screenshot
    shows the HUD.
- <a id="n8"></a>N8. **A forge that shows its prices and what each card will become (M).**
  Added 9 December 2026, from "making it clearer to play".
  - A title and one line on what the forge is for.
  - The three ore stocks side by side: ore, regenerate ore and buff ore (the last two are
    invisible today).
  - Buttons readable at the game's size, each with its price ("Upgrade · 1 ore"), greyed out
    when you can't pay, and a hint that holding repeats.
  - Each card shows its buff when it has one and when the next buff level comes ("Buff at
    Lvl 6: +Block").
  - **Done when:** a test spends each kind of ore and finds the counters, the greyed buttons
    and the next-buff line right; a windowed screenshot shows the forge.
- <a id="n18"></a>N18. **Regenerate and buff ore earned as you climb (S).** Added 11 December
  2026, from your answer in QUESTIONS.md (10 December 2026) to "Should they also be earned, say
  one of each every few floors?": "They should be earned".
  - Today a game has 3 regenerate ores and 5 buff ores, never refilled. Clearing floors now
    earns more: one of each every few floors (the rate is for you to decide; the build starts
    from a default and says which).
  - The reward shows where the ore reward shows, and the forge's counters (N8) count it.
  - A new game still starts from 3 and 5; Restart keeps them, as it keeps the ore.
  - **Done when:** a test clears floors in the model and finds the earned ores at the right
    floors, and how-it-plays says the rule.
- <a id="n9"></a>N9. **Whose turn it is, and a How to play page (S).** Added 9 December 2026,
  from "making it clearer to play".
  - A short "Your turn" banner when the hand is dealt; the deck and discard counters say what
    they are ("Deck 9", "Discard 6").
  - A How to play page from the main menu and the pause menu: one screen, the loop in five
    lines and the four card types, taken from the doc.
  - **Done when:** a test opens the page from both menus and finds the banner each turn; a
    windowed screenshot shows the page.

#### C. Bigger improvements
- <a id="n10"></a>N10. **Cards that deal, lift, fly and shuffle (M).** Added 9 December 2026,
  from "with more satisfying effects".
  - Cards are dealt from the deck pile into a fanned hand one after another, with a soft card
    sound, instead of appearing at once.
  - Pointing at a card lifts it and brings it forward (the hover from N6, animated).
  - The played card flies to its target (the enemy, or you for heal and block); the others
    slide to the discard pile. A reshuffle sends the discard pile back to the deck.
  - Clicking is ignored while cards are moving, so one turn can never play two cards.
  - **Done when:** a test plays turns through a reshuffle and checks the pile counts and that
    a second click mid-flight plays nothing; a windowed capture of a deal and a play looks
    right.
- <a id="n11"></a>N11. **Hits that land: numbers, flashes, hit stop, shake (M).** Added 9
  December 2026, from "with more satisfying effects".
  - Damage and heal numbers pop at the target, rise and fade, sized by the amount; a magic
    weakness hit shows "×2!" bigger; "Blocked" and "Miss" pop the same way. They replace
    today's fixed labels that stay up for 3 or 10 seconds.
  - The enemy flashes white and recoils when hit (today it blinks out), with a short hit stop
    on big hits.
  - The whole view shakes, fading out, scaled by the damage (today only the background
    jumps ±10 px).
  - **Done when:** a test deals small and big hits and checks the number, the shake strength
    and that the game clock resumes after the hit stop; a windowed capture of hits looks right.
- <a id="n12"></a>N12. **The enemy's attack you can see coming and feel (M).** Added 9 December
  2026, from "with more satisfying effects".
  - The enemy winds up and lunges toward you with a slash across the screen; the screen edge
    flashes red when you're hurt; a block hit shows the shield taking it, a block break
    shatters it, a bleed starts dripping.
  - HP bars drain with a lighter lagging chunk, so the size of a hit stays readable.
  - **Done when:** a test runs an enemy turn for each outcome (miss, blocked, halved, block
    break, bleed) and checks the effect played for each; a windowed capture looks right.
- <a id="n13"></a>N13. **Floor cleared: the enemy falls, the ore pours in (S).** Added 9
  December 2026, from "with more satisfying effects".
  - The enemy fades and sinks (today it fades in 0.1 s steps and is cut off), a "Floor 3
    cleared" banner, and the ore reward counts up into the counter with ore flying to it.
  - **Done when:** a test kills an enemy and checks the banner, the reward and the counter
    before the forge opens; a windowed capture looks right.
- <a id="n14"></a>N14. **Forge effects: sparks, ticks and unlocks (M).** Added 9 December 2026,
  from "with more satisfying effects".
  - Each upgrade strikes: sparks fly from the card, it bounces and its number ticks up, with
    the hammer sounds it has today.
  - A buff unlocking flashes the card with its buff's name; a regenerate flips the card over
    into the new one.
  - Trying to spend ore you don't have shakes the counter with a dull sound.
  - **Done when:** a test upgrades, unlocks a buff, regenerates and runs out of ore, and checks
    the effect started each time; a windowed capture looks right.
- <a id="n15"></a>N15. **A game over screen worth reading (S).** Added 9 December 2026, from
  "with more satisfying effects".
  - The panel fades in over the battle with the floor you reached, your record, "New record!"
    when you beat it, and what Restart keeps (your deck and ore).
  - **Done when:** a test ends a run that beats the record and one that doesn't and reads the
    panel; a windowed screenshot shows it.
- <a id="n16"></a>N16. **Keyboard and controller play (M).** Added 9 December 2026: every game
  is playable on a controller, menus included (a house rule), and this one is mouse-only.
  - Left/right picks a card in the hand (it lifts and shows its preview); confirm plays it.
    The deck and discard piles and the forge's card grid and buttons are reachable the same
    way; holding confirm on Upgrade repeats like the mouse.
  - Every menu (main, pause, game over, credits, How to play) works with the keyboard and a
    pad; Esc or Start opens and closes pause.
  - **Done when:** a test drives a whole floor and a forge visit with input events only (no
    mouse), and the menus by focus.

#### D. New features (last)

#### E. Lower priority for now

### Loose ends
Bugs and gaps found while building something else, not fixed on the way.

- The battle music is a 32 MB WAV imported uncompressed, so it alone makes the web download
  about 32 MB. Importing it compressed (QOA) or as an OGG would cut that down a lot.
- Three Godot editor temp files are committed (`Scenes/car7273.tmp`, `Scenes/mai9A62.tmp`,
  `Scenes/plaA400.tmp`); `sfx/interface1.wav` is in the repo but unused.
- The deck and discard counters are rewritten every frame (`# TODO optimize` in `Deck.gd` and
  `Cemetery.gd`).
- Jam quirks found while building N4 (the game still does these; N7, N8 and N11 replace some
  of the labels involved):
  - The HP label shows a negative number after a killing hit or bleed.
  - After the last bleed tick, the bleed mark and its "−N" stay up until the next HUD refresh;
    the enemy's "+N" heal label stays until its next hit.
  - A −Bleed buff played while not bleeding counts the turns below 0.
  - A damage label from an earlier hit can show again when a block-breaking hit deals 0.
  - Pressing a forge button again within 0.09 s starts a second loop at double speed.
  - If your card kills the enemy and the bleed tick kills you in the same turn, the forge
    opens at 3 s and Game Over appears on top of it at 5 s.
  - The enemy's fade-out keeps lowering its alpha below 0 until it is freed.
  - `Global.regenerateOreSpent` and `buffLvlOreSpent` have no listeners; `Player.createCard` is
    unused; "+Block", "+MaxHP", "−Bleed" and "miss" don't go through `tr()`.

## Later
Ideas outside the queue, not to be started until you say so.

- A best floor saved between sessions (today the record lasts until the game is closed).
- Translations: the card art carries its English text ("Deals damage", "Heals").
- A settings page (music and sound volume, fullscreen).
