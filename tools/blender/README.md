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

**Light is painted into the corners.** The vertex colour is the still light and the second UV how much
of each torch reaches the corner (x the left one, y the right one), which is what
`addons/wimi_shaders/ps1_model.gdshader` reads: the scene makes a torch flicker by changing one colour.

**The textures** aren't made here: `tools/paint_stage.gd` paints them, and `REGIONS` in
`dungeon_room.py` says where on `trim.png` each kind of stone is.
