# Roadmap: built items

The finished items of [ROADMAP.md](../ROADMAP.md), each word for word as it stood (only its
relative links fixed for this folder), in the roadmap's order. In the roadmap each leaves a
one-line stub that links here. Items only partly built stay in the roadmap in full, and the
questions still open in these notes are gathered in [QUESTIONS.md](../QUESTIONS.md).

## A. Top priority: performance, bugs and broken controls

### N1. Tests run, the game starts without errors, the menu gets its logo back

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
  - ✅ **Built (9 December 2026, by Codex, checked by Claude).** The main menu shows the Forge
    Shuffler logo over the forge again, and a battle starts without the two missing-node errors
    (both lookups were unused, so they were removed). The shared `wimi_test` module (1.0.0) is
    installed, `build/` is ignored, and `tests/smoke_test.gd` opens the menu, a battle, the
    forge and the credits.
    - **The numbers:** 10 tests, 76 checks, 3.3 s for the whole run (import and compile check
      included: about 15 s).
    - **Tests:** the smoke suite also fails on engine errors such as `Node not found`, not only
      script errors; its battle test failed on both errors before the fix and passes after.
      Rerun by Claude outside Codex's sandbox: all pass.
    - **Try by hand:** start the game (the logo and anvil are back), play a floor, open the
      forge, open the credits.
    - **For you to decide:** nothing.

### N2. The hand lands off screen in a bigger window or the web build

- <a id="n2"></a>N2. **The hand lands off screen in a bigger window or the web build (S).**
  Added 9 December 2026, found while reading the game.
  - `Player.gd` places the hand from `get_viewport().size`, the window's size in pixels, but the
    game draws in a 1152×648 view scaled to the window. Maximise the window on the menu (or
    play the web build in a big browser tab) and the hand is laid out past the bottom right.
  - Place it from the game's own view size instead, as the deck viewer already does.
  - **Done when:** a test that starts a battle in a 1920×1080 window finds all three cards
    inside the 1152×648 view, and a windowed screenshot at that size shows them.
  - ✅ **Built (9 December 2026, by Codex, checked by Claude).** The hand is laid out from the
    game's own 1152×648 view, so it stays at the bottom centre in a maximised window, at
    fullscreen or in a big browser tab. At the default window size the cards sit exactly where
    they did.
    - **The numbers:** 12 tests, 113 checks, 3.6 s.
    - **Tests:** `tests/hand_layout_test.gd` opens a battle in a 1920×1080 window and finds all
      three cards wholly inside the view (it failed before the fix), and pins today's positions
      at 1152×648.
    - **Try by hand:** maximise the window on the menu, then press Play: the hand is at the
      bottom centre.
    - **For you to decide:** nothing.

### N3. A new game from the menu keeps the last run's ore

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
  - ✅ **Built (9 December 2026, by Codex, checked by Claude).** Play on the main menu starts a
    fresh game: 0 ore, 3 regenerate ores, 5 buff ores (named constants in `global.gd`, set by
    `Global.newGame()`). The main menu always runs at normal speed, also after leaving a paused
    battle. Restart after a game over keeps the ore stocks and the forged deck, as before.
    - **The numbers:** 15 tests, 135 checks, 4.3 s.
    - **Tests:** `tests/new_game_test.gd` goes Game Over → Main Menu → Play and Pause → Main
      Menu → Play and finds 0 / 3 / 5 and normal speed (both failed before the fix), and checks
      Restart keeps ore, regenerate and buff ore, every card and its upgrades.
    - **Try by hand:** clear a floor or two, forge, lose (or pause and go to the menu), press
      Play: the ore counter reads x0.
    - **For you to decide:** whether the regenerate and buff ores should also be earned during
      a run is asked in [QUESTIONS.md](../QUESTIONS.md).
      - **Your answer (10 December 2026):** "They should be earned". Now
        [N18](../ROADMAP.md#n18).

### N17. Our own sounds in place of the uncredited ones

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
  - **Modules ([N19](#n19-the-game-on-wimi-components)):** install
    `wimi_audio`; the new sounds are WimiSynth recipes (baked to WAVs by a committed script, or
    rendered at start), and the battle and game over sounds play through its `WimiSfx` bank
    instead of the game's own `PlayerSFX.gd` / `enemySfx.gd` players, as long as the game sounds
    the same where a sound is kept.
  - **Done when:** no file in `sfx/` lacks a licence or a source in `CREDITS.md`, a test plays
    every battle and game over sound and finds each one loaded, and a playthrough sounds right.
  - ✅ **Built (16 December 2026).** Every battle and game over sound is now the team's own or
    made from a recipe in the repo:

    | When | Was (uncredited) | Now |
    |---|---|---|
    | You get hit | four punches | the team's `hit.wav` (Original-Assets) |
    | Your block breaks or empties | three metal clangs | the team's `cracking.wav` and `snap.wav` |
    | Your card hits the enemy | four sword hits | a synth blade: a bright swish, a steel "shing", a thump (3 takes) |
    | Block goes up, or a hit glances off it | an armour rattle | a synth shield: a hard tick, a short clank of struck steel, a dull knock (2 takes) |
    | A Heal card | two spells | a synth rising arpeggio over a shimmering pad, in C and in G |
    | The enemy misses | three swings | a synth whoosh (3 takes) |
    | Game over (one time in two) | `GameOver.wav` | a synth phrase: three falling notes in D minor, then a low D that sinks out over a deep boom |
    | Game over (the other time) | the Houshou Marine clip | the same clip, at the same volume (your answer) |

    - The recipes are in `scripts/audio/battle_sounds.gd`, baked into `sfx/synth/` by
      `tools/bake_sounds.gd` (its header has the command), which also writes their
      fingerprints to `sfx/synth/baked.cfg`. Baked rather than rendered at start: rendering
      them took about 0.25 s on this PC, more on the web build.
    - They play through `wimi_audio`'s `WimiSfx`: the autoload `Sfx` is `GameSfx`
      (`scripts/audio/game_sfx.gd`), a `WimiSfx` with this bank, the buttons left silent and
      the library's example sounds left out. `Scenes/PlayerSFX.gd`, `Scenes/enemySfx.gd` and
      their nine players are gone. The music and the forge's hammers keep their own players
      (both are kept sounds, and the forge is N14's).
    - The sounds play from the middle now. The old players sat at the top-left corner of the
      screen (a plain `Node` parent gave them no position), so every sound came about 3.5 dB
      down and from the left.
    - The team's `slice.wav` wasn't used: about 16% of its samples sit at full scale, so it
      would play as a harsh burst. The blade is a recipe instead.
    - The 18 uncredited files and `sfx/interface1.wav` (unused) left the repo. `CREDITS.md`
      lists every sound file by name; the credits screen names the CC-BY 3.0 licence of the
      music and the forge hammers, and the studio.
    - **The numbers:** each sound sits where the old one played (short-term loudness, dBFS):
      you get hit −17.5, the blade −19, the shield −17, the block breaking −20.3 and −18.9,
      a heal −14 (the old spells were −12.5: a little tamer), a miss −18.5, game over −31 and
      the voice clip −32 (the old two were −33.5, under the music that plays on). No sound
      peaks above −4.5 dBFS as played. The battle sounds' files went from 3.2 MB of
      uncompressed WAVs to 0.7 MB, imported compressed (QOA, about 150 KB in a build).
    - **Modules ([N19](#n19-the-game-on-wimi-components)):** installed `wimi_audio` 1.0.1
      (WimiSynth bakes the recipes, WimiSfx plays the bank); the game's `GameSfx`
      is configuration on top of it. The bake and its checks are listed in the library's
      `docs/HARVEST.md`, to become `WimiSynth.bake()` later.
    - **Tests:** `tests/battle_sounds_test.gd` (5 tests, 187 checks): every sound file in
      `sfx/` is named in `CREDITS.md` and none is waiting to be replaced; each event loads its
      sounds; each baked file is its recipe's (it fails when a recipe changes without a bake);
      each sound sits within 1 dB of its level and peaks under −1 dBFS; and in the battle scene
      a miss, a hit, a glancing hit, a hit taking the last block, a block-breaking hit, block
      up, a heal, a card hit and game over each play their sound through `Sfx` (both game over
      sounds come up), with no battle sound left on a player of its own. The whole suite (87
      tests) passes; a windowed battle run logs no errors.
    - **Try by hand:** play a few floors with sound on: take a hit, a miss, a hit on your block
      and one that breaks it, heal, attack and use magic; die twice or more to hear both game
      over sounds. Are they loud enough over the music, and do they fit? You can also play the
      files in `sfx/synth/` on their own.
    - **For you to decide:**
      - How the new sounds sound (I can't hear them). Each is a recipe in
        `scripts/audio/battle_sounds.gd`: tell me which to change ("the heal is too sweet",
        "louder hits") and it gets re-baked.
      - Menu and forge buttons stay silent, as before. `WimiSfx` can give every button a soft
        click (and a back sound for Back). Want that?

### N19. The game on wimi-components

- <a id="n19"></a>N19. **The game on wimi-components (S).** Added 11 December 2026, from the
  dashboard: "Use wimi-components wherever it already does the job, so nothing gets built
  twice. Compare this project's own code with the library: in `J:\GitHub
  Repositories\wimi-components` run `bash tools/wimi.sh list` and `bash tools/wimi.sh status
  "../Forge-Shuffler"`.
  - Each system the game wrote itself that a module already does (the test runner, input and
    rebinding, controller menus, settings, saves, scene loading, synth audio, Steam and ENet
    sessions, the debug overlay, and the rest) moves onto the module, as long as the game
    plays the same.
  - Installed modules that differ from the library are brought up to date; harvest any change
    made here first.
  - A module that almost fits is improved in the library, not copied here. What only this game
    needs stays here.
  Split it into items by system if it's big, and say what moved, what stayed and why."
  - **Done when:** every installed module is the library's version and the tests pass; each
    system the game wrote that a module does has an item that moves it, and the rest say why
    they stay.
  - ✅ **Built (11 December 2026).** Compared with `wimi.sh list` and `wimi.sh status`: the only
    module installed was `wimi_test` (1.0.0, the library at 1.0.2). The game's copy had no
    changes of its own (only the library's later fixes differed), so there was nothing to
    harvest: it is now 1.0.2. The rest is small, because the game is small:

    | The game's own | Module | Where |
    |---|---|---|
    | Test runner (`addons/wimi_test`) | `wimi_test` 1.0.2 | moved now |
    | Battle and game over sounds: `Scenes/PlayerSFX.gd`, `Scenes/enemySfx.gd`, nine players with random streams | `wimi_audio` (WimiSynth recipes for the new sounds, `WimiSfx` to play them) | [N17](#n17-our-own-sounds-in-place-of-the-uncredited-ones) |
    | Hit stop and screen shake (not written yet) | `wimi_gameplay` (hit stop), `wimi_camera` (shake) | [N11](../ROADMAP.md#n11) |
    | Mouse-only controls, the menus and pause | `wimi_input`, `wimi_ui` | [N16](../ROADMAP.md#n16) |
    | Hover tips that wrap (`Scenes/hover_hint.gd`, from N5) | `wimi_ui`, which gets a wrapping tooltip in the library | [N16](../ROADMAP.md#n16) |
    | Windowed screenshots (`tools/shot.gd`, from N5) | already on `wimi_test`'s `WimiShot`; its steps-loaded-at-run-time trick is listed in the library's `docs/HARVEST.md` | — |

    What stays, and why:
    - **Scene changes:** four `change_scene_to_file()` calls, Godot's own. `wimi_scene` would
      add fades and threaded loading the game doesn't have, and its scenes load at once.
    - **The battle music:** one looping player in the battle scene. `WimiMusic` adds crossfades
      and stings the game doesn't use; N17 can move it if the sound bank wants it.
    - **The rules model** (`scripts/model/`): this game's own rules.
    - **Settings, saves, rebinding, Steam and ENet, a debug overlay:** the game has none, so
      nothing moves. The "Later" ideas would use `wimi_settings` (a settings page) and
      `wimi_storage` (a best floor kept between sessions) when you start them.
    - **From now on** (in the work-queue rules): every item looks in the library
      first, and its notes say which modules it used.
    - **The numbers:** 44 tests, 14,296 checks, all pass on `wimi_test` 1.0.2 (34 s of tests on
      a busy PC).
    - **Tests:** the whole suite, run by the new runner.
    - **Try by hand:** nothing to see: the game plays the same.
    - **For you to decide:** nothing.

### N22. What a release has to carry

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
  - ✅ **Built (22 December 2026).** The credits are one text that scrolls: your names, the two CC-BY works with
    their addresses and the licence's, then Godot's licence and those of its parts, read from the engine. The wheel,
    Up / Down, Page Up / Page Down, the D-pad and the sticks scroll it; Back stays in reach.
    - The web build leaves out the tests, the tools and the 15 pictures of `Art/` that nothing uses any more.
    - **Tests:** `tests/credits_test.gd` is new: every name and address of `CREDITS.md` is on the page, and nothing
      the game uses is left out of the build.
    - **Checked in a browser,** on a build made from a clean copy after a fresh import: a floor, the forge and the
      next enemy play without errors; the credits scroll with the wheel and Page Down, and Escape goes back.
    - **Not checked:** a real controller on the credits page (the test sends its buttons and sticks).
    - **Built by** Claude Opus 5.6, medium effort.

## B. Small improvements

### N4. The battle rules in one place, typed and tested

- <a id="n4"></a>N4. **The battle rules in one place, typed and tested (M).** Added 9 December
  2026, for "clearer to play": the screen can only say what will happen if one place knows.
  - The rules in [docs/how-it-plays.md](how-it-plays.md) move out of the scenes into a pure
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
  - ✅ **Built (9 December 2026).** Every rule now lives in `scripts/model/`: `BattleRules`
    (each rule as a function, every number a named constant) and `BattleModel` (a run's piles,
    hand, floor, record, player, enemy and ore), with small data classes for cards, enemies,
    the player and the ore stock. The scenes keep their nodes, sounds and timings and only play
    back what the model returns. Previews that change nothing are ready for N5–N8:
    `preview_card`, `enemy_hit_range`, `enemy_trait`, `preview_hit`, `preview_bleed`,
    `preview_upgrade` and the roll ranges. All gameplay randomness draws from one seedable
    generator (`Global.rng`, `Global.seed_rng(n)`), in the jam build's order; sound choices stay
    on Godot's own. Every script is typed, 42 GDScript warnings are errors in `project.godot`,
    and the unused `CardDatabase.gd` and three editor `.tmp` files are gone.
    - **The game plays the same.** Recorded frame by frame against the jam build with the same 9
      seeds (about 7,800 screen changes over 466 turns, 81 forge visits, 18 restarts): same
      numbers, same timings. The one visible change: labels no longer show ".0" ("9.0/10",
      "-7.0", "x2.0" after a block, a halved hit or a bleed now read "9/10", "-7", "x2").
    - **The numbers:** 40 tests, 9,819 checks, 9.5 s (was 15 tests, 135 checks). The model is
      842 lines; the scenes 1,121.
    - **Tests:** `tests/rules_test.gd` checks every rule in the doc, that every preview changes
      nothing and equals what playing it does (each card kind against each enemy kind, variant
      and buff, every hit roll), and that a seeded fight replays to the same log.
      `tests/battle_scene_test.gd` plays each card kind with a fixed seed through the real scene
      and checks the labels and piles against the model, plus floor end, Restart and the forge's
      three buttons.
    - **The doc** ([how-it-plays.md](how-it-plays.md)) was corrected where the code differs: card
      power is rolled in two steps, the record resets on the main menu, heal and theft round
      down separately, buffs act before the card, the bleed tick comes before the enemy's hit,
      traits compare the hit as rolled, Regenerate also rerolls the threshold.
    - **Try by hand:** play a few floors and a forge visit: it should feel exactly as before.
    - **For you to decide:** nothing. The jam quirks found on the way are under Loose ends.

### N5. See what the enemy will do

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

### N6. See what a card will do before you play it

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
  - ✅ **Built (21 December 2026).** Pointing at a card in the hand lifts it in front of the
    others, and a dark panel over it says what playing it does right now, against this enemy:
    "Deal 6 → 12 (weak to magic)", "Deal 9: kills it", "Heal 4: you +2, it +2 (it steals 50%)",
    "Block +4 (you'd have 5/5; 2 are wasted)", "Heal 4: you +0 (you're at full HP)". A buff that
    is on has its own line: "Buff Lvl 2: max block +2 for this run", "Buff Lvl 1: stops your
    bleeding". The HP bars show the change as a lighter chunk: cream for damage, green for your
    heal and for what a Chupa-Cu steals. The preview goes away once a card is played, through the
    enemy's turn, while you look through a pile, on pause, in the forge and at game over; a new
    hand dealt under a still mouse previews at once.
    - All the words come from `CardPreview` (`scripts/model/card_preview.gd`), worked out from
      `BattleRules.preview_card`; no rule changed. For later items: `BarChunk`
      (now the library's `WimiBarChunk`) draws a from–to piece of any HP bar (N7, N12), `Card.setLifted()`
      is the one place to animate the lift (N10), and `HandCards.previewCard(card)` needs no
      mouse (N16). `tools/shot.gd` can now lift a card and set its kind, power and buff, and your
      HP, block and bleeding.
    - **The numbers:** 59 tests in 8 suites, about 30 s with the import; the new suite has 16
      tests and 4,430 checks.
    - **Tests:** `tests/card_preview_test.gd` hovers every card kind, with no buff and with each
      buff, against all 12 enemies in the real battle, then plays the card and checks that HP,
      block, max block and bleeding end up as the panel and the bars said. It also covers the
      card's bottom edge (the lift doesn't make it flicker), the cases with no preview, the
      panel staying inside the view, and the wording's edge cases.
    - **Screenshots** (windowed, 1152×648): magic against a Greato Doggo, a heal against a
      Chupa-Cu, a block with waste and a buff, a killing attack, a +MaxHP heal; the left, middle
      and right cards. Readable, nothing clipped.
    - **Not checked:** a real mouse in a window (the tests move Godot's own pointer), and the web
      build.
    - **Try by hand:** sweep the mouse over the hand, rest it on a card's bottom edge, click the
      raised top of a card, and leave the mouse still through a turn.
    - **Modules:** `wimi_test` only; the library has no card preview or bar chunk.
    - **Built by** an Opus 5.6 agent at high effort, reviewed by Claude.
    - **For you to decide:** "Block +N" is the block you really gain, while "Heal N" is the card's
      power (both as in the item's examples); a +MaxHP heal draws your bar on the new max while
      you point, so its fill shrinks a little. The words are in `CardPreview`.

### N7. HP, block and bleeding you can read at a glance

- <a id="n7"></a>N7. **HP, block and bleeding you can read at a glance (S).** Added 9 December
  2026, from "making it clearer to play".
  - HP bars in colour (yours and the enemy's), with the numbers kept on them.
  - Block reads as charges ("Block 1/3") with a one-line hint on hover: "Each hit uses one. A
    hit no bigger than your block does almost nothing; a bigger one is halved."
  - Bleeding shows how much it takes and for how long ("Bleeding: −1 HP for 3 turns") instead
    of a bare "x3".
  - **Done when:** a test sets block and bleeding and reads the labels; a windowed screenshot
    shows the HUD.
  - ✅ **Built (21 December 2026).** Both HP bars are red on a dark track, with white outlined
    numbers in the middle that stop at 0. Next to the shield it says "Block 1/3"; pointing at the
    shield or the words shows the sentence above. While you bleed, "Bleeding: −1 HP for 3 turns"
    ("for 1 turn") sits next to the drop and counts down with each tick; it goes with the last
    tick, or as soon as a −Bleed card stops it.
    - Two Loose ends went with the old labels: HP reading below 0 after a killing hit or bleed,
      and the bleed mark staying up after the last tick.
    - The shield's art is solid black and vanished on the wall once the numbers left it: a small
      shader in `Scenes/player.tscn` tints it steel blue (the art file is unchanged). The bars'
      looks are `Scenes/hp_fill.tres` and `Scenes/hp_track.tres`.
    - **The numbers:** 64 tests in 9 suites, 19 s.
    - **Tests:** `tests/player_hud_test.gd` (5 tests, 38 checks) sets block and bleeding in the
      real battle and reads the words, counts a bleed down to its end, checks that HP never reads
      below 0 for you or the enemy, and that the hint is on the shield and the words.
    - **Screenshots** (windowed): 7/10 HP, block 1/3, bleeding 3 turns, a half-dead enemy and a
      card lifted (the chunk to come reads on the red); 0/10 HP with the block hint open.
    - **Try by hand:** let a Samara make you bleed and watch the line count down; point at the
      shield; die and check the bar reads 0.
    - **Modules:** `wimi_test` brought to 1.8.0; the hint uses N5's `Scenes/hover_hint.gd`.
    - **Built by** an Opus 5.6 agent at medium effort, checked by Claude.
    - **For you to decide:** the shield in steel blue; the open hint covers the bleeding and floor
      lines under it.

### N8. A forge that shows its prices and what each card will become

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
  - ✅ **Built (21 December 2026).** The forge has a title, a line on what it is for, and the three
    stocks side by side: ore (green), regenerate ore (blue) and buff ore (amber), each with its
    name and count. All 15 cards fit on one screen, 8 and 7, each on its own panel with readable
    buttons that show the price and that ore's icon ("Upgrade · 1"). A button greys out on every
    card the moment you can't pay, and a held button stops there. Under each card: "Buff at Lvl 6:
    +Block" while the buff is off; in gold, "+Block Lvl 1, next at Lvl 12" once it is on. Pointing at
    a button says what it does to that card ("Power 16 → 17, Lvl 9 → 10"), and Regenerate warns that
    the card is rerolled, goes back to level 1 and loses its buff. "Hold Upgrade or Buff+ to repeat
    it." sits over Continue.
    - Loose ends fixed on the way: pressing a forge button twice quickly no longer doubles its speed
      (one timer repeats a held button), leaving the forge lets go of it, the two ore signals nobody
      listened to refresh the screen, and the buff names go through `tr()`.
    - For later items: the look is `GameTheme` (`scripts/ui/game_theme.gd`: dark iron and gold,
      built once with `wimi_ui`), the ores' icons `GameTheme.ore_icon()` (the ore art in three
      colours), the words `ForgePreview` (`scripts/model/forge_preview.gd`), and each card's place
      `ForgeSlot` (`Scenes/forge_slot.gd`), with one function per action (N14) and focusable buttons
      in reading order (N16). `BattleRules` gained `can_upgrade`, `can_buff_up`, `can_regenerate` and
      `preview_buff_up`; no rule changed.
    - **The numbers:** 72 tests in 10 suites, about 23,500 checks. Text is 12 px or more on screen
      (the old buttons were 8 px).
    - **Tests:** `tests/forge_test.gd` (8 tests, 4,591 checks) clicks and holds the real buttons:
      each ore spent to zero with the counters, the greyed buttons and the buff lines right at every
      step, holding stops at zero, a quick second press keeps the speed, and everything sits inside
      the view without overlapping.
    - **Screenshots** (windowed): some ore, nothing left, nine buffs on, and the hover texts.
    - **Try by hand:** hold Upgrade until the ore runs out; try Buff+ and Regenerate; point at the
      buttons and the buff lines.
    - **Modules:** `wimi_ui` 1.7.0 installed (theme, fitted buttons), `wimi_test` brought to 1.9.0.
      The game's own font stays.
    - **Built by** an Opus 5.6 agent at high effort, reviewed by Claude.
    - **For you to decide:** the first repeat of a held button, the ore's icon as the price, and
      the colours ([QUESTIONS.md](../QUESTIONS.md)).

### N18. Regenerate and buff ore earned as you climb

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
  - ✅ **Built (21 December 2026).** Reaching floors 3, 6, 9... gives 1 regenerate ore and 1 buff
    ore on top of the usual ore. In the forge, a line next to the title says what the floor gave
    ("Floor 2 cleared: +1 ore, +1 regenerate ore, +1 buff ore", or "no ore this time"), and pointing
    at the two counters says when the next ones come ("Every 3 floors you earn 1 more: next on
    reaching floor 6."). A new game still starts from 3 and 5; Restart keeps them and earns none by
    itself.
    - The rule is `BattleRules.SPECIAL_ORE_FLOORS` (3) and `SPECIAL_ORE_REWARD` (1); it draws no
      random number, so seeded runs replay as before. The words are `FloorReward`
      (`scripts/model/floor_reward.gd`), which N13 can reuse.
    - **The numbers:** 74 tests in 10 suites, 29 s.
    - **Tests:** `tests/rules_test.gd` climbs 12 floors twice, with a Restart after each, and finds
      the ores at 3, 6, 9 and 12 only; `tests/forge_test.gd` reads the line, the counters and the
      hover texts on reaching floors 1 to 4.
    - **Screenshot** (windowed): the forge on reaching floor 3.
    - **Try by hand:** clear three floors and look at the forge's top row, then point at the blue
      and amber counters.
    - **Modules:** `wimi_ui` brought to 1.7.1.
    - **Built by** an Opus 5.6 agent at medium effort, checked by Claude.
    - **For you to decide:** the rate, and earning them again after a Restart
      ([QUESTIONS.md](../QUESTIONS.md)).

### N9. Whose turn it is, and a How to play page

- <a id="n9"></a>N9. **Whose turn it is, and a How to play page (S).** Added 9 December 2026,
  from "making it clearer to play".
  - A short "Your turn" banner when the hand is dealt; the deck and discard counters say what
    they are ("Deck 9", "Discard 6").
  - A How to play page from the main menu and the pause menu: one screen, the loop in five
    lines and the four card types, taken from the doc.
  - **Done when:** a test opens the page from both menus and finds the banner each turn; a
    windowed screenshot shows the page.
  - ✅ **Built (21 December 2026).** "Your turn" shows over each new hand for about a second (a
    floor's first hand and the one after Restart too). It takes no mouse, cards can be played at
    once, and it goes as soon as one is played or the game is paused. The piles say "Deck 12" and
    "Discard 0". A How to play button in the main menu and the pause menu opens one page: the loop
    in five lines, the four card types as real cards, and what the forge is for. Back, Esc or a pad's
    B returns to the menu it came from; over the pause menu the battle stays paused as it was.
    - The page is `Scenes/how_to_play.tscn`, used by both menus; the banner is `TurnBanner`
      (`Scenes/turn_banner.gd`). The counters change only when their pile does (they were rewritten
      every frame: a Loose end).
    - **The numbers:** 78 tests in 11 suites, 38 s.
    - **Tests:** `tests/how_to_play_test.gd` (3 tests, 147 checks) opens and closes the page from
      both menus, with the battle unchanged and still paused behind it, and checks that everything
      sits inside the view; `tests/battle_scene_test.gd` follows the banner and the counters through
      six turns with a reshuffle, a floor's end, game over and Restart.
    - **Screenshots** (windowed): the page, the banner over a hand with a card lifted, the main
      menu and the pause menu with the new button.
    - **Not checked:** a real controller (its B was a simulated press) and the web build.
    - **Try by hand:** play a card while the banner is up; pause, open How to play, press Esc, then
      Resume.
    - **Modules:** `wimi_ui` (Back, focus and the theme).
    - **Built by** an Opus 5.6 agent at medium effort, checked by Claude.
    - **For you to decide:** the page's words and the banner's place ([QUESTIONS.md](../QUESTIONS.md)).

### N21. Five small changes from the questions

- <a id="n21"></a>N21. **Five small changes from the questions (S).** Added 22 December 2026, from Claude's
  choices in [QUESTIONS.md](../QUESTIONS.md), which you asked for ("If some projects are waiting for some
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
  - ✅ **Built (22 December 2026).** All five, as listed above.
    - Upgrade and Buff+ wait 0.3 s before they repeat. Regenerate always was one per press.
    - A bleeding hit that is weaker than the bleeding you have leaves it as it was. You can no longer bleed
      with 0 turns left, so what handled that is gone from the rules.
    - Game Over comes 3 s after you die (`GAME_OVER_SECONDS` in `Scenes/main.gd`).
    - The ore's tick, the menus' click and Back's lower click are our own recipes, baked like the others
      (tick -32 dB, clicks -30 dB; the cards are at -26 and -27). The clicks come from `wimi_audio`; the
      forge's buttons, the piles and the pile's close button are left out.
    - **Tests:** the 11 suites that cover it pass, and `smoke_test`. The whole set wasn't run: the PC was busy.
    - **Not checked:** the three sounds by ear, a real controller.
    - **Try by hand:** click Buff+ slowly in the forge; clear a floor that gives 6 ore; press every menu
      button and Back; meet a Samara on floor 5 or higher.
    - **For you to decide:** nothing new. The five choices are in [QUESTIONS.md](../QUESTIONS.md), under N7,
      N8, N13, N15 and N17.
    - **Built by** Claude Opus 5.6, medium effort.

## C. Bigger improvements

### N10. Cards that deal, lift, fly and shuffle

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
  - ✅ **Built (21 December 2026).** Cards leave the deck pile one after another into a small fan
    (the outer two lean 5°), half a second for the three; one that has landed can already be pointed
    at. A pointed-at card rises along its own upright. The played card flies to the enemy, to your HP
    bar (Heal) or to your shield (Block) in 0.24 s, while the other two slide to the discard pile,
    which bumps as each lands. A reshuffle sends five card backs from the discard pile to the deck.
    Soft sounds go with the deal, the play and the shuffle. Clicks do nothing until the whole hand
    has landed, and one turn can never play two cards.
    - The cards and the pile counts move at once, as the model says; only the pictures take time, so
      nothing waits for them. `HandCards.canPlay()` is the one gate for playing a card,
      `Card.still()` the one place that ends any motion cleanly, and `HandCards.finishMotion()` puts
      every card where it was going (N11, N16).
    - The jam's rhythm stays (bleed and enemy at 1 s, the hand 2 s later). After a reshuffle, one
      turn in five, the hand comes 0.28 s later so the backs reach the deck first; a battle's first
      deal waits 0.15 s.
    - Fixed on the way: a discard pile open when a reshuffle came left its cards on the table.
    - **The numbers:** 12 suites, 57 s with the import (the new suite plays 32 s of turns). The
      sounds play at −26 to −27 dB, at least 6 dB under every hit.
    - **Tests:** `tests/card_motion_test.gd` (14 tests, about 8,400 checks) plays seven turns through
      a reshuffle and compares the piles and counters with the model on every frame; a click during
      the deal and a second click mid-flight play nothing; pause, the forge, game over, Restart, the
      main menu and opening a pile, each in the middle of a deal, a play, a reshuffle and a lift,
      leave every card clean; the hover works on the leaning cards. `tests/battle_sounds_test.gd`
      covers the new sounds.
    - **Screenshots** (windowed, as contact sheets): a deal, an attack, a heal, a reshuffle and a
      lifted outer card. `tools/shot.gd` can now save such a sheet (`--frames`, `--every`).
    - **Not checked:** how the sounds sound (only their levels), a run played by hand, and the web
      build.
    - **Try by hand:** click fast during a deal and just after playing; press Esc mid-deal; open the
      discard pile right after a play; play five turns to see the shuffle.
    - **Modules:** `wimi_audio` (the three sounds are WimiSynth recipes in
      `scripts/audio/battle_sounds.gd`) and `wimi_test`.
    - **Built by** an Opus 5.6 agent at high effort, reviewed by Claude.
    - **For you to decide:** the sounds, and dealing face up ([QUESTIONS.md](../QUESTIONS.md)).

### N11. Hits that land: numbers, flashes, hit stop, shake

- <a id="n11"></a>N11. **Hits that land: numbers, flashes, hit stop, shake (M).** Added 9
  December 2026, from "with more satisfying effects".
  - Damage and heal numbers pop at the target, rise and fade, sized by the amount; a magic
    weakness hit shows "×2!" bigger; "Blocked" and "Miss" pop the same way. They replace
    today's fixed labels that stay up for 3 or 10 seconds.
  - The enemy flashes white and recoils when hit (today it blinks out), with a short hit stop
    on big hits.
  - The whole view shakes, fading out, scaled by the damage (today only the background
    jumps ±10 px).
  - **Modules ([N19](#n19-the-game-on-wimi-components)):** the hit stop
    from `wimi_gameplay`, the shake from `wimi_camera` (or improved there, if neither fits a
    Node2D battle without a Camera2D).
  - **Done when:** a test deals small and big hits and checks the number, the shake strength
    and that the game clock resumes after the hit stop; a windowed capture of hits looks right.
  - ✅ **Built (21 December 2026).** Everything a card does now shows when the card arrives, 0.24 s
    after the click. On the enemy, "−14" pops, rises and fades, with a bigger "×2!" over it when its
    weakness made the damage more; it flashes white and recoils. Beside your HP bar: "+4" for a heal,
    "Block +2", the bleed tick in pink, the damage in red, "Miss", "Blocked", "Block broken". Numbers
    grow with their share of max HP, and several at once stack without touching. A card that takes 40%
    or more of the enemy's max HP holds the game still for 0.07 s. The whole view shakes with the
    damage you take, for at most 0.4 s, and lightly on a big hit of yours; pausing, the forge and
    Game Over stop it at once.
    - The model, the jam's 1 s and 2 s and the 3 s to the forge still count from the click.
    - Heals and block pop what you really gained ("+0" at the max); the old label showed the card's
      number before the cap.
    - Loose ends gone with the old labels: a damage number from an earlier hit showing again, the
      enemy's "+N" staying until its next hit, and "Miss" not going through `tr()`.
    - For later items: `HitPops` (`Scenes/hit_pops.gd`) pops any text anywhere in the battle,
      `BattleCamera` (`Scenes/battle_camera.gd`) shakes the view and shows exactly the old picture at
      rest, `BattleScene.cardLanded()` is where a card's effect shows.
    - **The numbers:** 13 suites; the new one takes 9 s.
    - **Tests:** `tests/hit_feedback_test.gd` (13 tests, 264 checks): small and big hits both ways, a
      miss, blocked, halved, block broken, weakness, heals, stolen heals and a bleed tick, each with
      its words and sizes; the shake grows with the damage and ends at rest; the clock is right after a
      hit stop, also when you pause in the middle of one.
    - **Screenshots** (windowed, as contact sheets): a ×2 magic hit on a Greato Doggo, a block, a
      bleed tick and a hit at once, a broken block, and a −30 hit in mid-shake (no gap at the edges).
    - **Not checked:** a run played by hand, how the sounds feel at the new timing, and the web build.
    - **Try by hand:** play magic on a Greato Doggo; take a big hit and press Esc during it; play a
      Heal at full HP.
    - **Modules:** `wimi_gameplay` 1.0.1 (hit stop) and `wimi_camera` 1.1.1 (shake) installed,
      `wimi_ui` brought to 1.8.0. Both new ones need the game to look after the pause menu's stopped
      clock: an improvement for the library.
    - **Built by** an Opus 5.6 agent at high effort, reviewed by Claude.
    - **For you to decide:** the shake's and hit stop's strength, and where your numbers pop
      ([QUESTIONS.md](../QUESTIONS.md)).

### N12. The enemy's attack you can see coming and feel

- <a id="n12"></a>N12. **The enemy's attack you can see coming and feel (M).** Added 9 December
  2026, from "with more satisfying effects".
  - The enemy winds up and lunges toward you with a slash across the screen; the screen edge
    flashes red when you're hurt; a block hit shows the shield taking it, a block break
    shatters it, a bleed starts dripping.
  - HP bars drain with a lighter lagging chunk, so the size of a hit stays readable.
  - **Done when:** a test runs an enemy turn for each outcome (miss, blocked, halved, block
    break, bleed) and checks the effect played for each; a windowed capture looks right.
  - ✅ **Built (21 December 2026).** About half a second after you play, once your card has landed, the
    enemy draws back, then lunges at you and grows; the hit lands as it reaches you. A hit that hurts
    draws a red slash across the view, wider with the damage, and the edges of the view turn red for
    0.44 s. A miss goes on past you with a thin pale stroke. A hit your block takes makes the shield
    jump and light up; if the block takes all of it, the slash is blue and the enemy bounces off. A
    broken block shatters the shield into six pieces, and it is whole again within a second. A wound
    makes the blood drop jump and drip, and it drips a little at each tick. The HP bars keep what was
    just lost in a lighter colour for 0.3 s, then drain it.
    - The timing is the jam's: the hit at 1 s, the next hand 2 s after it. The hit is only rolled as it
      lands, so the wind-up gives nothing away. An enemy your card killed winds nothing up.
    - The red edge is soft and never two at a time. A pause holds all of it; the forge, Game Over and
      Restart end it at once.
    - The slash is drawn by the game, not `Art/slash.png`, so it can sweep and change width and colour.
    - For later items: `HitEffects` (`Scenes/hit_effects.gd`) has one function per outcome and the
      signal `effectPlayed`; `Enemy.place()` is the only thing that moves the enemy's picture;
      `BattleRules.preview_hit` also says `halved` and `wounds`; `tools/shot.gd --hit=<roll>` picks
      the enemy's roll.
    - **The numbers:** 14 suites, 119 tests, 60 s; the new one takes 8 s.
    - **Tests:** `tests/enemy_attack_test.gd` (12 tests, 190 checks): every way a hit can go with the
      effects it plays and the enemy back in its exact place, the timings, the lighter piece with and
      without a card pointed at, and the forge, Game Over, Restart, a pause and the main menu in the
      middle of a hit. `rules_test` covers the two new keys.
    - **Screenshots** (windowed, as contact sheets): a hurting hit, a broken block, a bleed starting, a
      miss and a blocked hit (the last two from before a fix to the slash's tips).
    - **Not checked:** a run played by hand, how the sounds feel with the lunge, and the web build.
    - **Try by hand:** take a big hit and press Esc during the slash; fight an Orc III with block up; let
      a Samara make you bleed.
    - **Modules:** `wimi_audio` brought to 1.6.0. `BarChunk` with `BarLag`, and `HurtEdge`, could suit
      other games.
    - **Built by** an Opus 5.6 agent at high effort, reviewed by Claude.
    - **For you to decide:** how strong the red edge is, how far the enemy lunges, and the shield
      shattering when a blocked hit takes your last block ([QUESTIONS.md](../QUESTIONS.md)).

### N13. Floor cleared: the enemy falls, the ore pours in

- <a id="n13"></a>N13. **Floor cleared: the enemy falls, the ore pours in (S).** Added 9
  December 2026, from "with more satisfying effects".
  - The enemy fades and sinks (today it fades in 0.1 s steps and is cut off), a "Floor 3
    cleared" banner, and the ore reward counts up into the counter with ore flying to it.
  - **Done when:** a test kills an enemy and checks the banner, the reward and the counter
    before the forge opens; a windowed capture looks right.
  - ✅ **Built (21 December 2026).** As the killing card lands, the enemy flashes, leans over, sinks and
    fades in 0.9 s, its HP bar and panel with it. One second after you played, a banner in the "Your
    turn" look says "Floor 5 cleared" with what it gave under it, each ore with its icon: "+9 ore",
    "+1 regenerate ore", "+1 buff ore". Up to six ores fly from where the enemy fell to the counter,
    which jumps and counts up as they land. With no ore the banner is alone. The forge opens 3 s after
    the click, as before.
    - **Dying wins:** if your card kills the enemy and the bleed tick kills you in the same turn, there
      is no floor cleared, no ore and no forge, only Game Over 5 s later (before, the forge opened at
      3 s and Game Over came up on top of it). The banner waits for the bleed tick for this reason.
    - The model ends the floor at 1 s, after the bleed tick, instead of at 3 s. Nothing is drawn at
      random in between, so a seeded run plays the same.
    - Loose ends gone: that case, and the enemy's fade-out lowering its alpha below 0.
    - The forge, Game Over and Restart end all of it at once; a pause holds it, out of sight under the
      menu.
    - For later items: `FloorClear` (`Scenes/floor_clear.gd`) plays the banner and the ore, `OreFlight`
      the icons; `BattleScene.clearEffects()` ends every effect; `tools/shot.gd --floor=<n>` works in
      battle too.
    - **The numbers:** 15 suites, 128 tests, 66 s; the new one takes 11 s.
    - **Tests:** `tests/floor_clear_test.gd` (9 tests, 174 checks): the fall, the banner's floor and
      words, the counter ending on the model's number before the forge, no ore, special ores, the same
      random draws as a twin model on the same seed, dying in the same turn, and the forge, Game Over,
      Restart, a pause and the main menu in the middle of it.
    - **Screenshots** (windowed, as contact sheets): a whole floor 5 clear with all three ores, and floor
      0 with none.
    - **Not checked:** a run played by hand, and the web build.
    - **Try by hand:** clear floor 2 for the special ores; press Esc while the ore flies; kill an enemy
      while bleeding at 1 HP.
    - **Modules:** `wimi_ui` brought to 1.9.0.
    - **Built by** an Opus 5.6 agent at medium effort, reviewed by Claude.
    - **For you to decide:** a sound for the ore as it lands, and where the special ores show
      ([QUESTIONS.md](../QUESTIONS.md)).

### N14. Forge effects: sparks, ticks and unlocks

- <a id="n14"></a>N14. **Forge effects: sparks, ticks and unlocks (M).** Added 9 December 2026,
  from "with more satisfying effects".
  - Each upgrade strikes: sparks fly from the card, it bounces and its number ticks up, with
    the hammer sounds it has today.
  - A buff unlocking flashes the card with its buff's name; a regenerate flips the card over
    into the new one.
  - Trying to spend ore you don't have shakes the counter with a dull sound.
  - **Done when:** a test upgrades, unlocks a buff, regenerates and runs out of ore, and checks
    the effect started each time; a windowed capture looks right.
  - ✅ **Built (21 December 2026).** What the forge does now shows on the card.
    - **Upgrade:** the card is knocked and springs back, sparks fly off it, and its power jumps in gold
      to the new number, with the same hammer sounds.
    - **A buff that comes on or goes up a level** (by Upgrade or Buff+): the card lights up in gold with
      the buff's name over it ("+Block Lvl 2") and a small bell. Held, the gold stays up without
      flickering and the name counts up in its place.
    - **Regenerate:** the old card turns over, shows its back and comes round as the new one, in 0.5 s,
      with a card sound.
    - **Not enough ore** (a greyed button pressed, or a hold that runs out): that ore's counter shakes,
      its number red, with one dull knock per press.
    - Continue ends all of it at once; a pause holds it. The numbers and buttons are right from the
      click: nothing waits for an effect.
    - For later items: `ForgeEffects` (`Scenes/forge_effects.gd`) has one function per outcome and the
      signal `effectPlayed`; `Card.placeForged()` is the only thing that moves a forged card;
      `ForgeButton` says `refused` (pressed while grey) and `letGo` (Godot also sends `button_up` when a
      held button goes grey); `tools/shot.gd` has `--forge-do`, `--slot` and `--crop`.
    - **The numbers:** a held Upgrade costs 0.1 to 0.2 ms more a frame (about 1.2 ms instead of 1.1,
      windowed, no vsync, three runs of 8 s each way) and still strikes 11 times a second; at most 6
      bursts of 14 sparks. 16 suites, 137 tests, 70 s; the new one takes 14 s.
    - **Tests:** `tests/forge_effects_test.gd` (8 tests, about 2,390 checks): the effect that plays for
      an upgrade, a buff by each way, a regenerate and a press you can't pay with each ore; a hold to
      zero; Continue at six moments, through to the next hand and the next forge; a pause.
      `battle_sounds_test` checks the three new sounds sit with the hammers.
    - **Screenshots** (windowed, as contact sheets): an upgrade, an unlock, a held Upgrade and Buff+, a
      card turning over, a refused press, and the whole forge at rest.
    - **Not checked:** how the three new sounds sound (only their levels), a run played by hand, and the
      web build.
    - **Try by hand:** hold Upgrade until the ore runs out; hold Buff+; click Regenerate twice quickly;
      press Continue while a card turns; click a greyed button for each ore.
    - **Modules:** `wimi_ui` brought to 1.10.0; the sounds are `wimi_audio` recipes. The counter's shake
      and the button that hears a press while grey could suit other games.
    - **Built by** an Opus 5.6 agent at high effort, reviewed by Claude.
    - **For you to decide:** the glow and the sparks, the three new sounds, and a hammer for Buff+
      ([QUESTIONS.md](../QUESTIONS.md)).

### N15. A game over screen worth reading

- <a id="n15"></a>N15. **A game over screen worth reading (S).** Added 9 December 2026, from
  "with more satisfying effects".
  - The panel fades in over the battle with the floor you reached, your record, "New record!"
    when you beat it, and what Restart keeps (your deck and ore).
  - **Done when:** a test ends a run that beats the record and one that doesn't and reads the
    panel; a windowed screenshot shows it.
  - ✅ **Built (21 December 2026).** Five seconds after you die, as before, the panel fades in over the
    battle, which stays in view behind it, darkened and at rest, instead of the still picture. It says
    "You reached floor 3", "New record!" in gold when this run beat it, and "Your record: floor 3".
    **Restart** is the big button, with what it keeps beside it (your forged deck, ore, max HP, max
    block and record), and **Main menu** has beside it that all of that is lost.
    - The buttons work from 0.25 s into the fade, when Restart gets the focus, so a click meant for a
      card can't press one. Behind the panel nothing can be clicked or pointed at, an open pile is put
      away, a hover tip goes away, and Esc does nothing.
    - **A new record** is a run that got higher than every run before it since Play. Reaching the record
      again isn't one, and the first run needs floor 1 or more. The model decides it
      (`BattleModel.beat_record()`).
    - Loose end gone: every time bleeding killed you with the enemy alive, the enemy still took its turn
      and Game Over was signalled twice. Now the enemy, already on its way, goes back to its place, and
      nothing is rolled.
    - For later items: `GameOverMenu` (`Scenes/game_over_menu.gd`) has real buttons wired for the arrows;
      `Player.closePile()` puts an open pile away; `tools/shot.gd --game-over=<record before>`.
    - **The numbers:** 17 suites, 145 tests, 87 s; the new one takes 21 s.
    - **Tests:** `tests/game_over_test.gd` (8 tests, 319 checks): five runs in a row with Restart between
      them (no record, new, lower, a tie, new), the texts, the battle behind, clicks and keys during the
      fade, both buttons, and dying of the bleed with the enemy alive.
    - **Screenshots** (windowed): with and without a new record, and the fade as a contact sheet.
    - **Not checked:** a run played by hand, how the jingle feels with the fade, and the web build.
    - **Try by hand:** die on floor 0 right after Play, then beat your record, then tie it; die of
      bleeding with the enemy alive; click wildly as the panel comes up.
    - **Modules:** `wimi_ui` brought to 1.11.0 (its theme and focus wiring are used here).
    - **Built by** an Opus 5.6 agent at medium effort, reviewed by Claude.
    - **For you to decide:** the 5 s before the panel, the words, and a sound for "New record!"
      ([QUESTIONS.md](../QUESTIONS.md)).

### N16. Keyboard and controller play

- <a id="n16"></a>N16. **Keyboard and controller play (M).** Added 9 December 2026: every game
  is playable on a controller, menus included (a house rule), and this one is mouse-only.
  - Left/right picks a card in the hand (it lifts and shows its preview); confirm plays it.
    The deck and discard piles and the forge's card grid and buttons are reachable the same
    way; holding confirm on Upgrade repeats like the mouse.
  - Every menu (main, pause, game over, credits, How to play) works with the keyboard and a
    pad; Esc or Start opens and closes pause.
  - **Modules ([N19](#n19-the-game-on-wimi-components)):** `wimi_input`
    for the actions and `wimi_ui` for the menus' focus and pad Accept / Back; N5's hover tips
    (`Scenes/hover_hint.gd`, a tooltip that wraps on a solid panel) move onto `wimi_ui`, which
    gets that tooltip in the library, and on a pad the tips show for the focused card or line.
  - **Done when:** a test drives a whole floor and a forge visit with input events only (no
    mouse), and the menus by focus.
  - ✅ **Built (21 December 2026).** The whole game plays with the keyboard or a controller, menus included,
    and with the mouse as before.

    | | Keyboard | Controller |
    |---|---|---|
    | Move | Arrows or WASD | D-pad or left stick |
    | Confirm | Enter or Space | A |
    | Back | Esc | B |
    | Pause and go on | Esc | Start |
    | Forge: jump to Continue | C | Y |

    - **Battle:** Left and Right lift a card with its preview, Confirm plays it. Past the left end of the
      hand is the deck, past the right end the discard pile: Confirm opens one, Back closes it. Up goes to
      the enemy's lines, and Left from there to your Block, each showing its hover text; Down comes back.
      Each new hand lifts its middle card by itself.
    - **Forge:** it starts on the first card's Upgrade. Up and Down go over a card's buff line and three
      buttons, Left and Right to the next card; the ores are above, Continue below and at the right end.
      Holding Confirm repeats like the mouse. A greyed button keeps the focus, its text says why, and
      Confirm shakes the ore's counter.
    - **Menus:** every one works by Up, Down and Confirm; Back closes only the page in front, and the focus
      goes back where it was.
    - **Mouse and keys:** the last one used leads. With the keys or a controller the pointer hides, the
      focus has a gold ring and one line names that device's buttons; with the mouse there is neither. If
      nothing is chosen yet, the first press after the mouse only shows where the focus is.
    - Loose end gone: a pile left open when the forge opens is closed.
    - The actions are set in `scripts/ui/controls.gd` (the autoload `Controls`), no longer in
      `project.godot`; `Scenes/hover_hint.gd` is now the library's `WimiHoverTip`.
    - **The numbers:** 18 suites, 155 tests, 101 s; the new one takes 42 s.
    - **Tests:** `tests/controller_test.gd` (10 tests, 917 checks) plays a floor with a card of each kind,
      the kill, the forge and the next battle, and walks every menu, by key events and then by controller
      events, with no mouse event at all. It also checks that every stop in the forge can be reached,
      that two cards are never lifted, and that a mouse-only player never sees a ring.
    - **Screenshots** (windowed): the hand, a pile, the enemy's lines, the forge (a button, a greyed one,
      an ore, Continue), the main menu, pause, How to play, credits and Game Over; and eight mouse-only
      screens compared with the ones before.
    - **Not checked:** a real controller (the tests send its events), a run played by hand, and the web
      build.
    - **Try by hand:** a whole floor and the forge with a controller, holding A on Upgrade and holding a
      direction; change between mouse and controller with a hand dealt; Esc with a pile open.
    - **Modules:** `wimi_input` 1.2.0 installed; `wimi_ui` 1.12.0 has the hover text that wraps
      (`WimiHoverTip`) and shows it for the focused control (`WimiFocusTip`), both made here.
    - **Built by** an Opus 5.6 agent at high effort, reviewed by Claude.
    - **For you to decide:** which card is lifted first, the first press after the mouse, Esc on an open
      pile, and the keys ([QUESTIONS.md](../QUESTIONS.md)).

### N20a. The 3D room, in the PS1 look

- <a id="n20a"></a>N20a. **The room (M).** The first phase of [N20](../ROADMAP.md#n20), from its
  [study](analysis/n20-ps1-look.md). You started it on 22 December 2026: "Start the 3D room".
  - ✅ **Built (22 December 2026).** Battles are fought in a 3D dungeon that looks like a PS1 game: big pixels
    (384×216), corners that wobble, bending textures, 32 levels of each colour with dither, and fog down the
    passage. Two torches flicker and light the walls, the floor and the enemy's edges, and the view drifts slowly.
    - The enemies are your drawings, standing in the room with a shadow. They step back and lunge at you across
      the floor, and sink into it in dots as they die.
    - Cards, bars, words, the forge and the menus are as sharp as before, in front of it.
    - Try other values on `Stage` in `Scenes/main.tscn`: `pixelSize` (3: 384×216, 2: 576×324), `driftStrength`,
      `wobbleStrength`, `torchLight`, `flicker`.
    - **The numbers, in the web build, in the same browser (RTX 4070), against 0.8.2:** the game's data is 10 MB
      instead of 23. A frame of battle costs 3.1 ms instead of 2.6 (at 60 a second there are 16.7).
      Pressing Play on a first visit holds the picture for 0.57 s, as before (0.58): the battle and its shaders are
      made ready while the game loads. How much longer that makes the loading was not measured.
      The room is 1,332 triangles and three 128×128 textures; the enemies' pictures take about 3 MB of
      graphics memory instead of 197.
    - **Tests:** `tests/battle_stage_test.gd` is new (the 12 enemies stand where the numbers pop off them, the lunge
      stays in view, no big drawing is loaded, nothing is drawn behind the forge, a hit's flash shows during its
      freeze). All 20 suites pass. A floor was played in the web build.
    - **Not checked:** the movement by eye (only stills of a recording), a real controller, a weaker PC or a phone.
    - **Try by hand:** a hit that takes 40% or more of an enemy's HP, an Orc's lunge, a kill, Restart, an open pile.
    - **For you to decide:** whether this is the look, before N20b ([QUESTIONS.md](../QUESTIONS.md), under N20).
    - **Shared:** the two shaders are in `wimi_shaders` 1.4.0 (`ps1_model`, `ps1_picture`, with a demo).
    - **Built by** Claude Opus 5.6, high effort.

### N20b. Samara as a 3D model

- <a id="n20b"></a>N20b. **Samara as a 3D model (M).** The second phase of [N20](../ROADMAP.md#n20). You asked for it on
  22 December 2026, after seeing the room: "It looks perfect, the mobs should also be in 3D with the PS1 look".
  - ✅ **Built (22 December 2026).** Samara I, II and III are a real 3D figure with the artists' drawing laid over her
    front, so she is still the drawing when she stands still.
    - She sways as she waits, raises her blades over her head, brings them round in front of her as the hit lands,
      flinches at yours, and folds down as she dies, before the dots take her. A big hit holds her as she is.
    - Every timing is the one from before: the number pops as the blow lands.
    - An enemy killed in the middle of its own attack went on lunging as it died. It falls where it belongs now,
      all four kinds.
    - **The numbers:** 639 triangles on 11 bones, and three 128×128 textures. In the web build, in a browser
      (RTX 4070), pressing Play on a first visit holds the picture for 0.62 s (0.57 before), a frame of battle costs
      3.4 ms (3.1 to 3.4 before), and the game's data is 10 MB, as it was.
    - **Tests:** `tests/enemy_model_test.gd` is new: 14 tests that go over every enemy with a model, so the next three
      get them too. Each was seen to fail without what it checks. All 21 suites pass. One floor against
      her was played in the web build.
    - **Not checked:** a real controller, a weaker PC, a phone, and the fold, Restart and "Go to Main Menu" in the
      middle of a move by eye (the tests do them).
    - **Try by hand:** her hit and her miss, killing her with a big hit, and Samara III against the dark arch.
    - **For you to decide:** her head is a sixth bigger than drawn and her face two fifths, so that the eye and the
      smile read in the big pixels. Samara III's black is a little lighter than drawn, to stand out from the arch.
    - **Shared:** `wimi_shaders` 1.5.0 (`lamp_sheen`, light on black cloth; `mip_bias`, sharper small textures).
    - **Built by** Claude Opus 5.6, high effort.

### N20c. The other three enemies as 3D models

- <a id="n20c"></a>N20c. **The other three enemies (L).** The third phase of [N20](../ROADMAP.md#n20), one landing each,
  from "the mobs should also be in 3D with the PS1 look" (22 December 2026).
  - ✅ **The Greato Doggo, built (22 December 2026).** All three colours are a real 3D beast with the drawing laid over
    it. It breathes, its tail burns, and its face stays on you.
    - It crouches with its head low, springs with the jaw wide open, and bites shut as the number pops. A miss
      carries it past you. A hit throws its head aside, and it lies down as it dies.
    - **The numbers:** 782 triangles on 24 bones, and three 128×128 textures.
    - **Tests:** `tests/enemy_model_test.gd` goes over it as it does over Samara, and checks that the jaw is open on
      the way and shut as the hit lands. All 21 suites pass.
    - **Not checked:** the web build (it is made once all four enemies are in), a real controller, a weaker PC, a phone.
    - **Try by hand:** its bite and its miss, and a kill with magic (it is weak to it).
    - **For you to decide:** the head is 14% bigger than drawn and the mouth a little wider, so that the grin reads. As
      the bite lands, its ears go over the top of the screen.
    - **Built by** Claude Opus 5.6, high effort.
  - ✅ **The Orc, built (22 December 2026).** All three colours are a real 3D runner with the drawing laid over it.
    - It bounds on the spot in the drawing's stride, with both fires burning. The torch goes back over its shoulder,
      then comes down at you with a burst of fire as the number pops. A hit blows its fires sideways. As it dies it
      drops to its knees and over, and the fires go out.
    - **The numbers:** 787 triangles on 20 bones, and three 128×128 textures.
    - **Tests:** `tests/enemy_model_test.gd` goes over it like the others, and checks that the torch is behind it in the
      wind-up and down in front as the hit lands, and that both fires move until it is down. All 21 suites pass.
    - **Not checked:** the web build (it is made once all four enemies are in), a real controller, a weaker PC, a phone.
    - **Try by hand:** its blow and its miss, and a kill.
    - **For you to decide:** its head is 1.2 times the drawn size and its bone 1.3 times, its fires burn hotter than drawn, and its
      torch is held a little further out, so that all of it reads in the big pixels. Is it still the Orc?
    - **Built by** Claude Opus 5.6, high effort.

## D. New features (last)

## E. Lower priority for now

## Loose ends

- ✅ **The roadmap's list, fixed (21 December 2026).** You said "Fix them".
  - **A missed Samara attack no longer touches your bleeding.** A Samara III at attack 1 counted a roll of
    0, a miss, as a bleeding hit, so if you were bleeding it cut that to one more tick. A miss now sets off
    no trait at all, for Samara or the Orc.
  - **Bleeding turns stop at 0.** A −Bleed buff played while not bleeding, and the tick after a very weak
    bleeding hit, counted them below 0. Nothing on screen showed it.
  - **The battle music is imported compressed (QOA):** 6.3 MB in a build instead of 31. The file in the
    repo is the same, whole and in stereo. The difference is 30 to 38 dB below the music while it plays,
    which should be too quiet to hear.
  - **`Player.createCard`**, which nothing called, is gone. The three editor `.tmp` files were gone already,
    since N4.
  - **"ObjectDB instances were leaked at exit" is not a leak in the game.** Every one was a sound: Godot
    reports those its audio thread still holds if the program quits within about 0.1 s of their end. None
    build up while you play. The test runner quit that fast; `wimi_test` 1.10.1 ends the sounds first, so
    the message now means something.
  - **Tests:** `tests/rules_test.gd` (four of its tests fail on the old rules) and
    `tests/battle_sounds_test.gd` (the music's format, size and length).
  - **Not checked:** the web build itself, and the music by ear.
  - **For you to decide:** whether a new bleeding hit may still shorten a bleeding, as in the jam build
    ([QUESTIONS.md](../QUESTIONS.md), under N7).
  - **Built by** Claude Opus 5.6.
- **From a review of the whole game (22 December 2026).** One agent read all of the code. It found no crash, no
  lost or doubled card or ore, and no screen you can't leave. Fixed:
  - **Any mouse button played a card, the wheel too:** scrolling over your hand spent the turn. Only the left
    button does now.
  - **A heal was a point short at some powers** (90, 170, 180, 330...) against a Chupa-Cu I: 62 kept, not 63.
    The shares are whole percents now.
  - **Every battle loaded a 4961×3508 picture nobody saw** (about 70 MB of graphics memory): a background of
    the open pile, hidden since the jam. It is out of the scene; `Art/background.png` is still in the project.
  - **Godot's own `icon.svg`** was in the build, unused and not credited. It's gone.
  - **Tests:** `card_motion_test` (the wheel, right and middle buttons play nothing), `rules_test` (a heal of 90).
  - What a release still lacks is N22 in the [roadmap](../ROADMAP.md#n22).
  - **Read by** Claude Opus 5.6, high effort; fixed by Claude Opus 5.6, medium effort.
