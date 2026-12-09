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
- N1 (S) - tests run, the game starts without errors, the menu gets its logo back (being built: Codex)
- N2 (S) - the hand lands off screen in a bigger window or the web build
- N3 (S) - a new game from the menu keeps the last run's ore

**Tier B**
- N4 (M) - the battle rules in one place, typed and tested (after N1)
- N5 (M) - see what the enemy will do (after N4)
- N6 (M) - see what a card will do before you play it (after N5)
- N7 (S) - HP, block and bleeding you can read at a glance (after N4)
- N8 (M) - a forge that shows its prices and what each card will become (after N4)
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

#### A. Top priority: performance, bugs and broken controls
- <a id="n1"></a>N1. **Tests run, the game starts without errors, the menu gets its logo back
  (S).** Added 9 December 2026, found while reading the game for your request ("let's finish up
  this project").
  - Install the shared `wimi_test` module and a `tests/` folder, so every later item can ship a
    headless test. `build/` goes into `.gitignore` (test logs land there).
  - A smoke suite opens the main menu, the battle, the forge and the credits, and fails on any
    script error.
  - It finds two today, logged at the start of every battle: `PlayerSFX.gd` looks for an
    `sfxSword` node and `Enemies.gd` for an `Enemy` node, neither of which exists. Fix both.
  - The main menu shows its logo and the forge background again (both textures were dropped
    from `main_menu.tscn` by the 16 July 2024 commit "enemy attack anim").
  - **Done when:** `bash addons/wimi_test/run_tests.sh` passes, the battle starts with a clean
    log, and a windowed screenshot of the menu shows the logo over the forge.
- <a id="n2"></a>N2. **The hand lands off screen in a bigger window or the web build (S).**
  Added 9 December 2026, found while reading the game.
  - `Player.gd` places the hand from `get_viewport().size`, the window's size in pixels, but the
    game draws in a 1152×648 view scaled to the window. Maximise the window on the menu (or
    play the web build in a big browser tab) and the hand is laid out past the bottom right.
  - Place it from the game's own view size instead, as the deck viewer already does.
  - **Done when:** a test that starts a battle in a 1920×1080 window finds all three cards
    inside the 1152×648 view, and a windowed screenshot at that size shows them.
- <a id="n3"></a>N3. **A new game from the menu keeps the last run's ore (S).** Added 9 December
  2026, found while reading the game.
  - The Game Over and pause menus warn that going to the main menu loses all progress, but the
    ore (kept in the `Global` autoload) carries into the next game. The regenerate and buff
    ore stocks (3 and 5) are never reset either. The game speed set to 0 by the pause menu is
    also left at 0 on the main menu.
  - A new game from the main menu starts with 0 ore, 3 regenerate ores and 5 buff ores.
    **Restart** after a game over keeps them, as it keeps the deck (its rule today).
  - **Done when:** a test plays a run to some ore, goes to the main menu, starts again and
    finds 0 / 3 / 5.

#### B. Small improvements
- <a id="n4"></a>N4. **The battle rules in one place, typed and tested (M).** Added 9 December
  2026, for "clearer to play": the screen can only say what will happen if one place knows.
  - The rules in [docs/how-it-plays.md](docs/how-it-plays.md) move out of the scenes into a pure
    model: card effects, the enemy's hit range and trait, block, bleeding, block break, stolen
    healing, magic weakness, enemy and card rolls, ore rewards and forge prices. It can answer
    "what happens if I play this card?" and "what can this enemy's next hit do?" without
    changing anything, which N5–N8 show on screen.
  - Randomness goes through one seeded random number generator, so tests replay a fight.
  - Every script is typed and GDScript warnings are errors in `project.godot`.
  - The game plays exactly as before: same numbers, same odds, same timings.
  - **Done when:** suites check every rule in the doc (each card type, each enemy trait and
    variant, block, bleed, block break, a seeded fight replayed twice gives the same log), the
    smoke suite still passes, and a played floor looks and sounds as it did.
- <a id="n5"></a>N5. **See what the enemy will do (M).** Added 9 December 2026, from "making it
  clearer to play".
  - Under the enemy's HP bar: its name and variant, its next hit as a range ("hits 3–10"
    instead of today's lone attack number) and its trait in a short line: "Strong hits make
    you bleed", "Strong hits break your block", "Weak to magic ×2", "Steals 50% of your
    healing". Where a trait has a threshold, the line says it ("hits above 6 make you bleed").
  - Hovering the line explains it in a sentence.
  - **Done when:** for every kind and variant, the shown range and trait match the model (a
    test reads them from the screen nodes), and a windowed screenshot shows them readable over
    the art.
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

## Later
Ideas outside the queue, not to be started until you say so.

- A best floor saved between sessions (today the record lasts until the game is closed).
- Translations: the card art carries its English text ("Deals damage", "Heals").
- A settings page (music and sound volume, fullscreen).
