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

**wimi-components first** (your request of 11 December 2026, N19). Before building an item, look
in the library (`bash tools/wimi.sh list` in `J:\GitHub Repositories\wimi-components`, then the
module's README) and build on the module that does the job; a module that almost fits is
improved in the library, not copied here. Each item's notes say which modules it used.

#### Open items
The queue at a glance, in its order. "being built" items are in a worktree now; "after N..."
items wait for that one to land first (they change the same code).

**Tier A**

- N22 (S) - what a release has to carry, and what it should not

**Tier B**

- N21 (S) - five small changes from the questions (being built: Claude)

**Tier C**

- N20 (L) - the game in 3D, in the style of the PS1: N20a, the room, first (after N21)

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

**Added 11 December 2026, from the dashboard:** your request to use wimi-components wherever it
already does the job, as N19. The comparison is in its notes: only the test runner was a module
already (brought up to date at once); the battle sounds move onto `wimi_audio` with N17, hit stop
and shake use `wimi_gameplay` and `wimi_camera` in N11, controls, menus and the hover tips use
`wimi_input` and `wimi_ui` in N16. Scene changes, the music player and the rules model stay
(why is in the notes). A standing rule from it, now in the work-queue rules: every item looks in
the library first.

**Added 22 December 2026, from the dashboard:** the game in PS1-style 3D, as N20, in Tier C: it is the
biggest change to how the game looks since the jam, and touches every scene. With it, N21 in Tier B: the
five small changes that came out of the questions Claude answered for you that day. N21 goes first; it is
quick, and N20 will build on those scenes.

#### A. Top priority: performance, bugs and broken controls
- N1. Tests run, the game starts without errors, the menu gets its logo back. ✅ Built 9
  December 2026, by Codex ([notes](docs/roadmap-built.md#n1-tests-run-the-game-starts-without-errors-the-menu-gets-its-logo-back)).
- N2. The hand lands off screen in a bigger window or the web build. ✅ Built 9 December 2026, by Codex
  ([notes](docs/roadmap-built.md#n2-the-hand-lands-off-screen-in-a-bigger-window-or-the-web-build)).
- N3. A new game from the menu keeps the last run's ore. ✅ Built 9 December 2026, by Codex
  ([notes](docs/roadmap-built.md#n3-a-new-game-from-the-menu-keeps-the-last-runs-ore)).
- N17. Our own sounds in place of the uncredited ones. ✅ Built 16 December 2026
  ([notes](docs/roadmap-built.md#n17-our-own-sounds-in-place-of-the-uncredited-ones)).
- N19. The game on wimi-components. ✅ Built 11 December 2026
  ([notes](docs/roadmap-built.md#n19-the-game-on-wimi-components)).

- <a id="n22"></a>N22. **What a release has to carry, and what it shouldn't (S).** Added 22 December 2026, from a
  review of the whole game. Before the next web build:
  - The credits screen says "Made with Godot Engine", with the engine's licence text
    (`Engine.get_license_text()`), which that licence asks every copy to carry. Today it isn't there.
  - The music and the forge hammers (CC-BY 3.0) show their links and the licence's address on that screen, not
    only in `CREDITS.md`, which isn't in the build. `wimi_ui`'s scrolling text page fits all of it.
  - The web build leaves out the tests and tools it ships today (about 0.8 MB of scripts):
    `exclude_filter="tests/*,tools/*,addons/wimi_test/*,addons/*/tests/*,addons/*/demo/*"` in
    `export_presets.cfg`.
  - Pictures nothing uses stay out of the build too: `Art/background.png` is one (since 22 December 2026).
  - **Done when:** the credits page reads and scrolls with the mouse, the keys and a controller, and one web
    build made after a fresh import plays a floor without them.

#### B. Small improvements
- N4. The battle rules in one place, typed and tested. ✅ Built 9 December 2026
  ([notes](docs/roadmap-built.md#n4-the-battle-rules-in-one-place-typed-and-tested)).
- N5. See what the enemy will do. ✅ Built 11 December 2026
  ([notes](docs/roadmap-built.md#n5-see-what-the-enemy-will-do)).
- N6. See what a card will do before you play it. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n6-see-what-a-card-will-do-before-you-play-it)).
- N7. HP, block and bleeding you can read at a glance. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n7-hp-block-and-bleeding-you-can-read-at-a-glance)).
- N8. A forge that shows its prices and what each card will become. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n8-a-forge-that-shows-its-prices-and-what-each-card-will-become)).
- N18. Regenerate and buff ore earned as you climb. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n18-regenerate-and-buff-ore-earned-as-you-climb)).
- N9. Whose turn it is, and a How to play page. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n9-whose-turn-it-is-and-a-how-to-play-page)).

- <a id="n21"></a>N21. **Five small changes from the questions (S).** Added 22 December 2026, from Claude's
  choices in [QUESTIONS.md](QUESTIONS.md), which you asked for ("If some projects are waiting for some
  questions, respond them to keep going and I'll review them later during play testing"). Each is easy
  to undo if you answer otherwise.
  - A held forge button waits 0.3 s before it repeats, then repeats every 0.09 s as today, so a slow
    click on Upgrade or Buff+ spends one ore. (Regenerate never repeats.) (N8)
  - A new bleeding hit never shortens the bleeding you have: you keep the longer of the two (N7).
  - The Game Over panel comes 3 s after you die, not 5 (N15).
  - Each ore that lands on the counter ticks softly (N13).
  - Menu buttons click softly, and Back a little lower. The forge's buttons and the cards keep their own
    sounds only (N17).
  - **Done when:** each is so with the mouse, the keys and a controller, and the rules and the pages that
    describe them say it.

#### C. Bigger improvements
- N10. Cards that deal, lift, fly and shuffle. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n10-cards-that-deal-lift-fly-and-shuffle)).
- N11. Hits that land: numbers, flashes, hit stop, shake. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n11-hits-that-land-numbers-flashes-hit-stop-shake)).
- N12. The enemy's attack you can see coming and feel. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n12-the-enemys-attack-you-can-see-coming-and-feel)).
- N13. Floor cleared: the enemy falls, the ore pours in. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n13-floor-cleared-the-enemy-falls-the-ore-pours-in)).
- N14. Forge effects: sparks, ticks and unlocks. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n14-forge-effects-sparks-ticks-and-unlocks)).
- N15. A game over screen worth reading. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n15-a-game-over-screen-worth-reading)).
- N16. Keyboard and controller play. ✅ Built 21 December 2026
  ([notes](docs/roadmap-built.md#n16-keyboard-and-controller-play)).

- <a id="n20"></a>N20. **The game in 3D, in the style of the PS1 (L).** Added 22 December 2026, from the
  dashboard: "Rework this game's visuals, turn it into a 3D looking game with PS1 style 3D."
  - The dungeon, the enemies, the cards on their table and the forge become a 3D scene that looks like a
    PS1 game: low resolution, few polygons, small textures without smoothing, wobbling corners, dithered
    colours and a dark fog.
  - The rules, the words on screen and the controls stay as they are.
  - **The study** ([docs/analysis/n20-ps1-look.md](docs/analysis/n20-ps1-look.md), 22 December 2026): the room
    and the enemies are drawn in 3D at 384×216 and blown up into big pixels, behind today's cards, bars and
    words, which stay sharp. Six phases, each landing as a playable game:
    1. **N20a, the room (M).** The 3D dungeon in the full look, with today's drawings standing in it. This is
       where you say yes or no.
    2. **N20b, Samara as a 3D model (M).**
    3. **N20c, the other three enemies (L),** or S if they stay drawings.
    4. **N20d, the card table with real stacks (M).**
    5. **N20e, the forge and the main menu (M).**
    6. **N20f, the web pass (S).**
  - **Done when:** a whole run, from the menu to Game Over, is played in 3D with that look, as fast and as
    readable as today, in the web build too.

#### D. New features (last)

#### E. Lower priority for now

### Loose ends
Bugs and gaps found while building something else, not fixed on the way.

- **The enemies' drawings take far more graphics memory than they need.** All 13 are loaded together,
  uncompressed, at up to 2598×1861: about 197 MB, for pictures shown a few hundred pixels tall. It matters
  most in the browser. N20a replaces them with small copies; if N20 is a no, import them smaller
  (`enemy.tscn`'s scale has to follow, and it needs a look on screen).

The ones fixed on 21 and 22 December 2026 are in
[docs/roadmap-built.md](docs/roadmap-built.md#loose-ends).

## Later
Ideas outside the queue, not to be started until you say so.

- Translations: the card art carries its English text ("Deals damage", "Heals"). Easier after N20, which
  makes the cards anew.

### Proposals (Claude, 22 December 2026)
What would most improve the game now, in the order Claude would build them. None is started, and none has
a number: a yes in [QUESTIONS.md](QUESTIONS.md) puts it in the queue.

- **The record survives closing the game (S).** Today the best floor is forgotten as soon as you go back
  to the main menu and press Play.
  - It is saved on the PC, or in the browser for the web build (`wimi_storage`), and shown on the main menu.
  - **Done when:** you close the game, open it, and your record is still there.
- **A settings page: music, sounds, fullscreen, faster turns (S).** There is no way to turn the music down,
  and each turn has pauses that a player who knows the game may not want.
  - From the main menu and the pause menu, with `wimi_settings` and `wimi_ui`; kept between sessions.
  - **Done when:** each setting works at once, with the mouse, the keys and a controller.
- **How far a run really goes, measured (S).** The numbers are the jam's, and nobody knows on which floor
  runs end or which enemy ends them.
  - A tool plays thousands of runs without a screen, with a few simple ways of playing, and writes a table:
    floors reached, what killed you, how much ore and how many buffs were used.
  - **Done when:** the table is in `docs/analysis/`, with what Claude would change in the numbers, for you
    to choose. The next three lean on it.
- **You see the enemy's next hit, not only its range (M).** Today "Hits 1–6" makes Block a guess. If the
  hit is rolled before you play, "Hits for 5 next" makes each turn a decision: block it, heal, or race it.
  - It makes the game easier, so the enemies' numbers may have to go up a little.
  - **Done when:** the number shown is always the hit that comes, and the preview of a card counts it in.
- **You choose cards on the way up (M).** The deck is always the same 15 cards; only Regenerate changes
  one, at random.
  - Every third floor, with the special ores, you are shown three new cards and may put one in the place of
    one of yours.
  - **Done when:** two runs can end with decks that play differently because of what you picked.
- **A boss every ten floors (M).** The climb is the same four enemies forever, with bigger numbers.
  - A boss has two traits at once (steals healing and breaks block, say) and gives a reward of its own. It
    can start as a bigger, recoloured enemy, with no new art.
  - **Done when:** floor 10 feels like an arrival, and its traits are written under its HP bar like the others'.
