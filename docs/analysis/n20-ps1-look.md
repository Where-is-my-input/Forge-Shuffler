# N20: the game in PS1-style 3D, a design study

For your request of 22 December 2026. Written from the game's files and pictures at 0.8.1. Nothing was
built, run or measured for it: "to be measured" means exactly that.

**In short.** The dungeon and the enemy become a real 3D scene, drawn very small and blown up into big
pixels. Today's cards, bars and words stay in front of it, as sharp as now. It lands in six steps, each
one a playable game. The first is enough for a yes or a no.

## 1. The look

| Setting | Value | On the web? |
|---|---|---|
| 3D picture | 384×216, each pixel drawn 3×3 in the game's 1152×648 | Yes: a `SubViewport` |
| Redrawn | 30 times a second; cards and words at the full rate | Yes, to save time |
| Colours | 32 levels each of red, green and blue, as the PS1 | Yes: a shader |
| Dither | a 4×4 dot pattern, one dot per big pixel | Yes: the same shader |
| Textures | 128×128 for a model or a wall, 256×256 at most, unsmoothed | Yes |
| Wobbling corners | they jump to the nearest big pixel | Yes: the models' shader |
| Bending textures | on; floor and walls in small squares, to bend a little | Yes, by a trick |
| Fog | near black, from behind the enemy to the back of the arch | Yes: the models' shader |
| Light | painted into the models, plus a flicker by the torches | Yes, the cheapest way |
| Triangles | room 900, enemy 500 to 700, table 300, props 300 | Yes |
| Poses | a body changes pose 15 times a second; a lunge moves at 30 | Yes |

- **What is known.** The game runs on Godot's GL Compatibility renderer everywhere (`project.godot`), and
  the web build uses WebGL 2. Everything above is ordinary shader work there. WebGL 2 has no switch for
  bending textures, but a shader can undo the correction itself, and that works on it.
- **What must be tried.** None of it has been tried in this game. Speed, how strong the wobble should be,
  and how the dither looks once the browser scales the window (the big pixels may come out uneven) are to
  be measured or judged by eye in phase 1.
- **What we don't copy.** PS1 models flickered through each other because the console had no depth
  memory. We keep it: that is a fault, not a look.
- **From the shared library.** `wimi_shaders` (1.3.0) has over 20 shaders and none for this look, nor
  does `docs/HARVEST.md` list one. Phase 1 adds two there, for models and for the picture, with a demo
  and a test. `wimi_camera`'s shake is already in the game, and `wimi_debug` has the speed counter.

## 2. How it fits what exists

Today everything is flat pictures at 1152×648. The room is one picture (`background` in
`Scenes/main.tscn`), and the enemy is another that `Enemy.place()` moves. Three ways in:

| | A. 3D behind today's cards | B. Cards in 3D too | C. All in 3D |
|---|---|---|---|
| Becomes 3D | Room, enemy, table, forge | The same, and the cards | Bars and menus too |
| Enemy effects | Same numbers, now in depth | As A | Rewritten |
| Card effects (`placeForged()`...) | Untouched | Rewritten | Rewritten |
| Clicks and hover | Untouched | Cards need a mouse ray | All need one |
| Keys, controller | Untouched | The hand is redone | All redone |
| Shake | Untouched | Two cameras to match | A new camera |
| Tests | 5 suites (21 lines) | And most of 10 on cards | 17 of the 18 |
| Words | Sharp | Need a second, sharp picture | Small ones lost |

**Recommended: A.** Three facts decide it:

- **The cards can't be drawn small.** A card is about 109×170 on screen (`Scenes/card.tscn`), and "Deals
  damage" is part of its art, about 7 pixels tall. At a third of the size it is 2 or 3: unreadable. So B
  has to draw the cards sharp anyway, and looks much like A for far more work.
- **The enemy is already easy to move.** Its recoil, lunge, size, lean and fall are plain numbers that
  meet in one function, `Enemy.place()`. That function can place a 3D figure instead: "1.42 times bigger"
  becomes "that much closer". The timings and most of what the tests check stay.
- **Nothing on the enemy's picture is clicked.** Hover texts are on its panel, which stays as it is.

How A is put together:

- A new scene, the stage, holds the 3D camera, the room and the enemy's figure. Its picture takes the
  place of `background`, a little larger than the view (400×232, so 1200×696): a full
  shake moves the view up to 17 pixels.
- `Enemy` keeps its bar, panel, numbers and signals. `middle()` and `fallenAt()` go on giving a point on
  the screen, so damage numbers, card flights and flying ore need no change. A test checks it.
- The five suites ask `Enemy` where its figure is, instead of reading the node `sprite_2d`.
- The slash, the red edge, the shield, the pops and the banners stay flat, in front, as now.
- The 3D picture stops being drawn while the forge covers it.

What A gives up: the cards never become solid objects. Phase 4 puts them over a real table, with shadows,
no further. If you later want B, all of A is still used.

## 3. Phases

Each lands on `main` with its tests, windowed screenshots (`tools/shot.gd`), `CREDITS.md`,
`docs/how-it-plays.md` and a version bump. N21 lands before phase 1, N22 before its web build.

### Phase 1. The room (M): say yes or no here
- **You see:** the dungeon in 3D (arch, two pillars, torches, tiled floor, brick walls) in the full PS1
  look, with a slow drift of the camera. The enemies are today's drawings, shrunk and standing in the
  room like cardboard figures. They lunge at you out of the fog and sink into the floor.
- **Files:** new `Scenes/battle_stage.tscn` and `.gd`; `main.tscn`, `enemy.gd`, `enemy.tscn`; the two
  shaders in `wimi_shaders`; `tools/blender/` (README, room script); a stage test; the five suites.
- **New assets:** the room, the torch, 13 small copies of the enemy drawings.
- **Done when:** a run plays from Play to Game Over over the 3D room with the mouse, the keys and a
  controller; all suites pass; you have pictures of all 12 enemies, and of one battle at 384×216 and at
  576×324; and one web build has been timed against today's.
- **Leaves:** flat enemies, today's piles and forge.
- **If you say no:** it is one landing to take back, and the cards and rules were never touched.

### Phase 2. One real enemy: Samara (M)
- **You see:** Samara I, II and III as a moving 3D figure; the other three kinds still cardboard, so you
  can compare them in the same run.
- **Why her:** she is the hardest on character (section 5) and simple to build: a robe, hair, two arms.
- **Files:** `tools/blender/samara.py`, her model and three textures, `enemy.gd`, the stage, tests.
- **Done when:** all her takes (section 4) play in a battle at today's timings, and her pictures are
  beside her drawings for you and the artists.
- **Leaves:** the choice for the other three: models like her, or cardboard for good.

### Phase 3. The other three enemies (L)
- **You see:** the Greato Doggo, the Orc and the Chupa-Cu in 3D, one landing each.
- **Files:** one Blender script, one model and three textures each; the big drawings leave the build.
- **Done when:** no enemy is a flat picture, and a test loads all 12 and finds every take.
- **Leaves:** the table and the forge. If you choose cardboard after phase 2, this becomes an S: tidying
  the cut-outs and giving them a two-pose idle.

### Phase 4. The card table (M)
- **You see:** a wooden table along the bottom of the view, today's bare floor. The deck and the discard
  pile are real stacks on it, as tall as the cards in them. Cards throw a shadow on it.
- **Files:** the table's script and model; the stage; `player.tscn`, `DeckDraw.gd`, `CemeteryDraw.gd`,
  `Deck.gd`, `Cemetery.gd`, `card.gd` (the shadow only). The pile buttons stay, unseen, over the stacks,
  so clicks and focus don't change.
- **Done when:** the stacks match the counters after every deal, reshuffle and Restart;
  playing a card is as before.
- **Leaves:** the menu and the forge.

### Phase 5. The forge and the main menu (M)
- **You see:** a 3D forge (anvil, hammer, chains, fire) behind the main menu and behind the forge screen;
  the hammer falls when you upgrade; "New record!" gets an effect.
- **Watch out:** in the forge, the 15 card panels cover nearly the whole view (`forge.tscn`, `slots`).
  The 3D shows at the edges and in the gaps. The menu is where it is really seen.
- **Files:** the forge's script and model; `main_menu.tscn`, `forge.tscn`, `forge_effects.gd`,
  `game_over_menu.gd`; `smoke_test.gd`, which looks for the menu's flat background.
- **Done when:** no screen of a run shows the old flat backgrounds; a held Upgrade is as quick.
- **Leaves:** only the final check.

### Phase 6. The web pass (S)
- **Done when:** a whole run is played in the web build, timed again as in phase 1; pictures no longer
  used are out of the build; and the download is no bigger than before N20.

### Questions in QUESTIONS.md that a phase makes moot
- **Phase 1:** N12, how far the enemy draws back and how close it comes. Judge it again there.
- **Phase 4:** N10, cards turning over as they are dealt: judge it with a real deck on the table.
- **Phase 5:** N14, the sparks (the fire and the hammer change how they read), and N15, the effect for
  "New record!", which was left for N20.
- **Not moot:** N5's enemy panel. Its note says N20 will place it again; with this design it stays put.

## 4. Assets

Everything new is made by scripts under `tools/blender/`, run in Blender 4.4 without a window. Nothing is
downloaded. Three of our projects already have a helper file for this (Babelteca, sTRAINded, ParrySlop):
phase 1 starts from one of them rather than writing a fourth.

| Asset | Phase | Triangles | Texture | Takes |
|---|---|---|---|---|
| Dungeon room | 1 | 900 | two, 128×128 | none |
| Torch, twice | 1 | 60 each | one, 64×64 | a flame of 4 pictures |
| Enemy cut-outs | 1 | 2 each | 13, 256×256 | moved whole, as today |
| Samara, 3 variants | 2 | 600 | 3, 128×128; faces 64×64 | the five below |
| Greato Doggo, 3 variants | 3 | 700 | 3, 128×128 | the five below |
| Orc, 3 variants | 3 | 700 with its fires | 3, 128×128 | the five below |
| Chupa-Cu, 3 variants | 3 | 700 | 3, 128×128 | the five below |
| Table, deck, discard pile | 4 | 300 | one, 128×128 | none; the stacks grow |
| Anvil, hammer, chains, fire | 5 | 800 | two, 128×128 | hammer blow, flame |

The five takes: idle, draw back, strike, hit, fall. These are targets; the real counts go in
`tools/blender/README.md`. A miss needs no take of its own: it is the strike, carried on past you.

**From drawing to model.** The 12 enemies are 4 drawings, each in 3 colourings, so 4 models are enough.
The camera never goes round an enemy, so each model is built in its drawing's own pose, and the drawing
itself, shrunk, is laid over its front. The artists' colours and lines stay on it; only the sides and
back are made up. The game shows the drawings about 1.3 times taller than they were drawn (`enemy.tscn`,
`Sprite2D`), and the models keep the shape players know.

| Enemy | As a model | Lost as a model | Lost as cardboard |
|---|---|---|---|
| Samara | Cone robe, hood of hair, two arms | Fine hair, thin smile | Swinging blades |
| Greato Doggo | Side-on, head to you, flat spikes | Soft fur, eye glow | The bite |
| Orc | Mid-run, torch arm free, flat flames | The painted fire | The torch blow |
| Chupa-Cu | Crouched, big claws, open jaw | Soft muscle shading | Claws and jaw |

Cardboard keeps every line of the art the size allows and costs almost nothing, but it is stiff and shows
it is flat when the camera drifts. A model moves and has weight, but it is a new reading of the artists'
drawing. The files in `Art/` never change.

## 5. Risks, and how phase 1 finds out

- **Web speed.** Unknown: item after item in `docs/roadmap-built.md` ends with "not checked: the web
  build". Phase 1 times today's build and the new one in the same browser on the same PC: average, worst
  moment, and the first second of a battle, when shaders are prepared. The new one has to be no slower.
  One thing helps: the 13 enemy drawings are loaded together at full size, about 197 MB of graphics
  memory by their dimensions. The small copies need about 3.
- **Words at low size.** None go through the small picture, so they stay as they are. What could suffer
  is contrast over the dither: phase 1 takes pictures of the enemy's panel, the bars and a card's preview
  over the brightest and the darkest part of the room.
- **Download size.** The enemy drawings are 19 of the 21 MB in `Art/`. But the web preset packs every
  file, used or not (`export_presets.cfg`), so the build shrinks only once they are left out by name. How
  much is to be measured from phase 1's build, by listing what is in it.
- **Art that loses its character.** At 384×216 Samara is about 100×134 big pixels, and her face about 7
  across. The Orc's head and the Chupa-Cu's skull are about 17, the Doggo's face 33. So she is the one
  who may lose her look. The remedies, in order: a face drawn larger on her model, 576×324 (her face
  about 10), or the camera closer.
- **Dark on dark.** Samara III is nearly black and stands in front of a black arch. Fog and 32 colour
  levels make that worse. Phase 1 tries a lighter fog behind her, then `wimi_shaders`'s outline.
- **Too much movement.** Wobble, drift, dither and shake together may tire the eyes. Phase 1 gives the
  drift and the wobble one number each, so you can say "half" while looking at it.

## 6. Questions for you

- **N20** (the game in PS1-style 3D). Before phase 1:
  - The cards, bars and words stay sharp in front of the chunky 3D picture. Is that the look you want, or
    should they be chunky too, and harder to read?
    - **Recommended:** Sharp. The words on the cards can't be read at the 3D picture's size.
  - How chunky: 384×216 (big pixels, closest to a PS1) or 576×324 (finer, faces survive better)?
    - **Recommended:** 384×216. Phase 1 brings a picture of each, and it is one number to change.
  - Should the enemies become 3D models made from the drawings, or stay as cardboard drawings?
    - **Recommended:** Models, but only Samara first (phase 2). Choose the rest after seeing her.
  - Laying @Makaai_'s and @Ikkisoad's drawings over models changes how their art is seen. Do you want to
    show them before the other three are made?
    - **Recommended:** Yes: send them phase 2's pictures, and wait for their word before phase 3.
  - The forge's 15 card panels hide most of a 3D forge. Leave the screen as it is, or rearrange it?
    - **Recommended:** Leave it. Seeing all 15 cards is worth more, and the menu shows the forge whole.
