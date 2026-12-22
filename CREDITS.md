# Credits

Everything in the game that the team didn't make, and everything generated, with its licence
or the script that makes it. The in-game credits screen is `Scenes/credits.tscn`.

## Team

- **Art:** @Makaai_, @Ikkisoad (everything in `Art/`).
- **Code:** @Ikkisoad.

## The battle's 3D room

| File | What | Source | Licence |
|---|---|---|---|
| `assets/stage/room.glb` | The dungeon: walls, arch, pillars, torches, floor | generated: `tools/blender/dungeon_room.py`, run by Blender | the team's own |
| `assets/stage/wall.png`, `assets/stage/floor.png`, `assets/stage/trim.png`, `assets/stage/flame.png` | Its textures and the torches' flame | generated: `tools/paint_stage.gd` | the team's own |
| `assets/enemies/samara.glb` | Samara, the 3D model | generated: `tools/blender/samara.py`, run by Blender, after `Art/samara.png` by @Makaai_ and @Ikkisoad | the team's own |
| `assets/enemies/samara_1.png`, `assets/enemies/samara_2.png`, `assets/enemies/samara_3.png` | Her textures, one a variant | made by `tools/paint_enemies.gd` from the drawings in `Art/` by @Makaai_ and @Ikkisoad | the team's own |
| `assets/enemies/greatodoggo.glb` | The Greato Doggo, the 3D model | generated: `tools/blender/greatodoggo.py`, run by Blender, after `Art/GreatoDoggo.png` by @Makaai_ and @Ikkisoad | the team's own |
| `assets/enemies/greatodoggo_1.png`, `assets/enemies/greatodoggo_2.png`, `assets/enemies/greatodoggo_3.png` | Its textures, one a variant | made by `tools/paint_enemies.gd` from the drawings in `Art/` by @Makaai_ and @Ikkisoad | the team's own |
| `assets/enemies/orc.glb` | The Orc, the 3D model | generated: `tools/blender/orc.py`, run by Blender, after `Art/orc.png` by @Makaai_ and @Ikkisoad | the team's own |
| `assets/enemies/orc_1.png`, `assets/enemies/orc_2.png`, `assets/enemies/orc_3.png` | Its textures, one a variant | made by `tools/paint_enemies.gd` from the drawings in `Art/` by @Makaai_ and @Ikkisoad | the team's own |
| `assets/enemies/chupa_cu*.png` | The Chupa-Cu's 3 drawings, 256 pixels on their longer side | made by `tools/shrink_enemies.gd` from the drawings in `Art/` by @Makaai_ and @Ikkisoad | the team's own |

## Music

| File | What | Source | Licence |
|---|---|---|---|
| `sfx/forging_flames.wav` | Battle music, "Forging Flames \| Cinematic, Dark" | Patrick Maney, [OpenGameArt](https://opengameart.org/content/forging-flames-cinematic-dark) | CC-BY 3.0 |

## Sounds

| File | What | Source | Licence |
|---|---|---|---|
| `sfx/blacksmith_1.wav`, `sfx/blacksmith_2.wav`, `sfx/blacksmith_3.wav`, `sfx/blacksmith_4.wav` | Forge hammer hits | "Black Smith Sounds" by ItsEddie, [OpenGameArt](https://opengameart.org/content/black-smith-sounds) | CC-BY 3.0 |
| `sfx/GameOverMarine.wav` | Game over voice clip | credited to Houshou Marine | unknown; kept by the owner's answer (10 December 2026) |
| `sfx/hit.wav` | You get hit | the team's own (Where Is My Input's Original-Assets library, `audio/SFX/hit.wav`) | the team's own |
| `sfx/cracking.wav`, `sfx/snap.wav` | Your block breaks | the team's own (Original-Assets, `audio/SFX/`) | the team's own |
| `sfx/synth/enemy_hit_1.wav`, `sfx/synth/enemy_hit_2.wav`, `sfx/synth/enemy_hit_3.wav` | A card hits the enemy | generated: `scripts/audio/battle_sounds.gd` recipes, baked by `tools/bake_sounds.gd` with wimi_audio's WimiSynth | the team's own |
| `sfx/synth/block_1.wav`, `sfx/synth/block_2.wav` | Block up, a hit glancing off it | generated, as above | the team's own |
| `sfx/synth/heal_c.wav`, `sfx/synth/heal_g.wav` | A Heal card | generated, as above | the team's own |
| `sfx/synth/miss_1.wav`, `sfx/synth/miss_2.wav`, `sfx/synth/miss_3.wav` | The enemy misses | generated, as above | the team's own |
| `sfx/synth/card_deal_1.wav`, `sfx/synth/card_deal_2.wav`, `sfx/synth/card_deal_3.wav` | A card dealt into the hand | generated, as above | the team's own |
| `sfx/synth/card_play_1.wav`, `sfx/synth/card_play_2.wav` | A card played | generated, as above | the team's own |
| `sfx/synth/shuffle.wav` | The discard pile goes back into the deck | generated, as above | the team's own |
| `sfx/synth/unlock.wav` | The forge: a buff comes on or goes up | generated, as above | the team's own |
| `sfx/synth/flip_1.wav`, `sfx/synth/flip_2.wav` | The forge: a card is regenerated | generated, as above | the team's own |
| `sfx/synth/refuse.wav` | The forge: not enough ore | generated, as above | the team's own |
| `sfx/synth/ore_tick.wav` | An ore lands on the counter | generated, as above | the team's own |
| `sfx/synth/menu_click.wav`, `sfx/synth/menu_back.wav` | A menu's button, and its Back | generated, as above | the team's own |
| `sfx/synth/game_over.wav` | Game over | generated, as above | the team's own |

`sfx/synth/baked.cfg` holds the baked recipes' fingerprints (see `tools/bake_sounds.gd`).

## Code

No third-party code yet. Shared `addons/wimi_*` modules are the studio's own (Where Is My
Input's wimi-components library).
