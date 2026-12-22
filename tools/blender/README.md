# Models made in Blender

Every model is built by a script here, without a window, and exported next to where the game
loads it. Nothing is modelled by hand and no `.blend` is kept. From the project's root, in Git Bash:

```bash
"/i/Blender/blender.exe" -b --factory-startup -P tools/blender/dungeon_room.py
```

Then import (`--headless --import`). The scripts write positions in Godot's axes (Y up, metres) and
turn them into Blender's only when the mesh is made, so their numbers are the scene's.

| Script | Makes | Triangles | Used by |
|---|---|---|---|
| `stagelib.py` | the helpers: textured faces, painted light, export (from Babelteca's `bablib.py`) | | the others |
| `dungeon_room.py` | `assets/stage/room.glb`: meshes `Wall`, `Floor` and `Trim`, one per texture, and the places `FlameA` (left) and `FlameB` (right) | 1330 (394, 228 and 708) | `Scenes/battle_stage.tscn` |
| `figurelib.py` | the enemies' helpers: a drawing and its patches, a body of faces on bones, the rig and its takes, feet that stay planted (`Stance`), the light painted on it | | the enemies |
| `samara.py` | `assets/enemies/samara.glb`: a mesh on 11 bones, with the takes `idle`, `draw_back`, `strike`, `hit` and `fall` | 639 | `Scenes/enemy_figure.gd` |
| `greatodoggo.py` | `assets/enemies/greatodoggo.glb`: a mesh on 24 bones, with the same five takes | 782 | `Scenes/enemy_figure.gd` |
| `orc.py` | `assets/enemies/orc.glb`: a mesh on 20 bones, with the same five takes | 787 | `Scenes/enemy_figure.gd` |

**Light is painted into the corners.** The vertex colour is the still light and the second UV how much
of each torch reaches the corner (x the left one, y the right one), which is what
`addons/wimi_shaders/ps1_model.gdshader` reads: the scene makes a torch flicker by changing one colour.

**The textures** aren't made here: `tools/paint_stage.gd` paints them, and `REGIONS` in
`dungeon_room.py` says where on `trim.png` each kind of stone is. `tools/paint_enemies.gd` paints the enemies',
from the drawings in `Art/`: one 128×128 picture a variant, all on the same model.

## Adding the next enemy

A kind is a drawing until it has a model, so each of these can be done and committed alone. Every
command is run from the project's root, in Git Bash, and Godot with its `--log-file` under `build/`.

1. **The patches.** In `tools/paint_enemies.gd`, copy `_samara_patches()` and its `paint(...)` call in
   `_init()`: which pieces of the drawing go where on the 128×128 texture, and one `Variant3D` for each
   of the three drawings. The three share the patches: a drawing that has its head lower says how far.
   Paint: `--headless --path . --script res://tools/paint_enemies.gd`.
2. **The model.** Copy `samara.py` to `<enemy>.py` and model over the drawing in its own units
   (`figure.Drawing`), with the same patches under the same names. The front looks towards +Z, the feet
   are at the origin and it is about 2.7 m tall; the game scales it to `TALL`. Keep it under about 800
   triangles, one mesh, one skeleton. `figure.light` paints the light. Then run it in Blender.
3. **The takes**, named exactly `idle`, `draw_back`, `strike`, `hit` and `fall`, with nothing that moves
   the whole of it across the floor, for `Scenes/enemy.gd` does that:
   - `idle` ends as it began: it goes round.
   - `draw_back` takes `Enemy.DRAW_BACK_SECONDS` and ends in the pose `strike` begins with.
   - `strike` is at its furthest `Enemy.LUNGE_SECONDS` (0.14 s) in, as the hit lands, then holds for a
     moment, goes on past you and comes home.
   - `hit` begins in the struck pose, not on the way to it, and ends at rest.
   - `fall` is `Enemy.FALL_SECONDS` (0.9 s) long and has folded by the middle of it: the dots take over.
4. **The import.** `--headless --import` once, then in `<enemy>.glb.import` turn off
   `meshes/ensure_tangents`, `meshes/generate_lods` and `meshes/create_shadow_meshes`, in each texture's
   turn on `mipmaps/generate` and set `detect_3d/compress_to=0` (Samara's show both), and import again.
   An import rewrites files in `Art/`: `git checkout -- Art`.
5. **The game.** In `Scenes/enemy_figure.gd`: the model in `MODELS`, its three textures in `PICTURES`.
   `MainMenu.prepareBattle()` draws one cut-out and one model behind the menu. Once every kind has a model it
   needs only the model (see "The last one", below).
6. **Look at it.** With a window:
   `--path . --resolution 1152x648 --script res://tools/shot.gd -- --kind=chupa --look=variants`, then
   `--look=takes`, and `--take=strike:0.14` for one moment of one take.
7. **The tests.** `tests/enemy_model_test.gd` and `tests/battle_stage_test.gd` go over every kind in
   `MODELS`: nothing to add but what only this one does.
8. **Clear up.** Its three drawings in `assets/enemies/` with their `.import`, their names in
   `tools/shrink_enemies.gd`, its rows in `CREDITS.md`, the table above, and `docs/how-it-plays.md`.

**Tools the Greato Doggo added:**

- `figure.Stance(bones, legs, steady)`, for anything with feet on the floor: a pose moves the hips and
  the chest, and it bends the knees so the feet stay where they are. `foot` moves one on purpose, `held`
  lifts it along with the body. A bone in `steady` (the head) is turned from the room, not from the neck.
  `rig.take(name, stance.play(keys), "LINEAR")` works out every frame.
- In `paint_enemies.gd`, `Patch.outside` leaves a part of the drawing out of a patch (the drawn grin, where
  the model has real teeth), and the last argument of `paint(...)`, `blocks`, fills rectangles with one
  plain colour (teeth, the inside of a mouth).

**What cost time, so do it first:**

- **The face is what you look at.** A head that isn't in the middle of the screen has to be turned to the
  camera (the Doggo's: 14 degrees), or one eye is squeezed. Do that in a `REST` pose that `idle` goes round and
  the other takes start from or end in. Put the head well out in front of the chest, which hides a cheek otherwise.
- **One big pixel is about 0.017 m** where the enemies stand. Anything thinner turns to specks: few teeth, big,
  with gaps that wide. What reads close up in the strike may not at rest: the Doggo has a plain grin for its
  rest, on a bone of its own that ducks into the skull when the mouth opens.
- **Keys that matter fall on a frame**, 30 a second (`4 / 30`, not 0.14). A take whose last key is between two
  frames never quite gets there.
- Eyes that glow need a darker face round them: light the skin less than the body. Fur and flames are drawn too
  thin for the big pixels: make them wider at the root. Begin a far leg well up inside the body, or its open
  end shows when the body turns.
- **Check the proportions beside the drawing** (`--look=variants`) before the takes. A head made bigger so that its
  face reads turns a tall thin figure into a toy: the Orc's is 1.2 times the drawn one, with the eyes and the teeth
  alone bigger than that. Its jaw hung below the drawn chin and ate the chest, until the whole head went up.
- **An idle doesn't need the whole of the motion.** The Orc's full run squatted in the air as its legs passed each
  other. Now they never do: it comes down on the front foot and springs back into the drawn stride.
- Two bright things that touch are one: the Orc's torch is held further out than drawn, and leans away as it dips.
- Look at `--take=strike:0.0667` as well as `:0.14`, at `--turn=-40` and `--turn=40`, and at the takes in motion:
  Godot with `--fixed-fps 60`, and `--frames=12 --every=0.0167`.

**Tools the Orc added:**

- `size` in a pose, how big a bone is of what it is at rest: a flame flickers with it, and goes out at
  0.01. The bones it carries shrink along. A take that says no `size` for a bone leaves it as the take
  before did, so once one take shrinks a bone every take has to say its size (`Runner.solve` in `orc.py`
  does that).
- `Stance(..., swings=True)`: knees that are hinges and keep their axis through a whole stride. Without it a
  knee that passes under its hip can snap round to the other side. Legs that stay about where they stand
  don't need it.
- See-through patches in `paint_enemies.gd`: `Patch.cut` is the shape, and what is outside it isn't drawn.
  Two or three flat faces that cross then make a flame, or hair, or a feather. `Patch.heart` and `reach` paint a
  fire's colours over the drawing's strokes. `skin(bones, shade=4, lamps=0)` makes something as bright as its paint, dark
  room or not (flames and eyes).
- `steady` is for flames too: they stay upright on a head that leans.

## The last one: the Chupa-Cu

The steps above, but it leaves no kind without a model. What was there for the flat figures goes then:

- `Scenes/enemy_figure.gd` and `.tscn`: the `Cutout` node with its mesh and material, `cutout`,
  `_cutoutMaterial()`, and every place that asks whether there is a model (`_wear`'s "or none", the
  picture and the size given to the cut-out). `PICTURES` holds only textures.
- `MainMenu.prepareBattle()`: its second figure. One model is enough to draw the shader once.
- `tools/shrink_enemies.gd`, with its `.uid`, and the Chupa-Cu's three drawings in `assets/enemies/`. The ones in `Art/` stay.
- The tests that ask about it: `enemy_model_test` (`test_a_figure_changes_between_a_model_and_a_cut_out`, and "a
  cut-out, while there is one" in the menu's), `battle_stage_test` (where the cut-out's middle is seen) and
  `hit_feedback_test` (the flash, read from the cut-out's material).
- In this file, "A kind is a drawing until it has a model", and in `docs/how-it-plays.md` the flat figure.
