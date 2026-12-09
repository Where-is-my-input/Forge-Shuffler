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

## B. Small improvements

## C. Bigger improvements

## D. New features (last)

## E. Lower priority for now

## Loose ends
