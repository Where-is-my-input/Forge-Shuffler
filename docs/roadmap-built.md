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

## C. Bigger improvements

## D. New features (last)

## E. Lower priority for now

## Loose ends
