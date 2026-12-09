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

## B. Small improvements

## C. Bigger improvements

## D. New features (last)

## E. Lower priority for now

## Loose ends
