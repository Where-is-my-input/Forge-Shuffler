| `WimiClockWarnings` | When a countdown speaks up (1.6): `read(seconds_left)` each frame gives `WARNING` once at each mark ([60, 30]), `TICK` on each of the last seconds, else `NOTHING`; safe on a guest whose clock is set back a little. `shown()`, `reset()`. |
# wimi_gameplay

Small, game-agnostic gameplay helpers. All but `WimiPop3D` (a node) is static or a plain
`RefCounted`, so none of it needs a scene.

| Class | Use |
|---|---|
| `WimiHitStop` | `WimiHitStop.pulse(0.09)` dips `Engine.time_scale` for an instant of real time as a blow lands. Overlapping pulses extend the stop. A game that pauses or resumes (sets `time_scale`) during a pulse keeps its own value. `WimiHitStop.cancel()` ends every running pulse at once. |
| `WimiPop3D` | A word or number that pops up over something in a 3D world and frees itself: `pop(parent, words, at, color, letters, spread)` floats up and fades, `toss(parent, words, at, color, letters, up, side)` is thrown up and falls out of the view. Both give the label back (`seconds`, `rise`, `velocity`, `gravity`; a font, an outline colour). On a flat screen: `WimiPops` in wimi_ui. |
| `WimiTurnScheduler` | Speed-weighted (ATB) turn order: `next_actor(alive)`, `peek_next(alive, n)` for a "who's next" bar, `meter(id)` for gauges. Deterministic. |
| `WimiEventClock` | Speed-weighted turn order on integer event times, over ticks the game keeps in its own state: `delay(speed)`, `next(ticks, ranks)`, `order(ticks, ranks)`, `preview(ticks, ranks, delays, n)`, `before(...)`. Static, integers only, ties by rank. |
| `WimiDailySeed` | The same daily picks for every player: `pick(catalog, n, salt)`, `rng(salt)`, `today_key()`. Days are in UTC. |
| `WimiAdaptivePicker` | A boss/AI move pool that learns. Moves that land gain weight, misses lose it, and it never picks the same move twice in a row. Seedable for replays. |
| `WimiCarryClearance` | Keeps a carried object out of walls, glass and furniture: `place(space, box, rot, anchor, wanted, on_floor, mask, exclude)` gives the nearest place its box can be on the way from the holder to where it is wanted; it slides along walls. From the holder's pose alone, so every machine gets the same place. Made for Jolt (see below). |
| `WimiDropSpot` | Where an object let go of comes to rest: `hand(aimed_at, eye)`, `furniture(at, dropper, feet)`; never in anything, never through a wall, then down to the surface below; null when there is no place. `aim()` and `settle()` for a level editor. |
| `WimiStandSpot` | Where a player who comes back, respawns or is teleported can stand: `find(poses, others)` gives the first pose still free, else the nearest free place on this side of the walls. |

## Hit stop and a pause menu

A pulse puts `time_scale` back only if it is still the value the pulse set. So
pausing by `time_scale = 0` during a pulse stays paused, and resuming stays
resumed, with nothing for the game to do. Resume should set the game's own
speed (1), not a `time_scale` read as the menu opened: that may be a pulse's.
A pulse with `scale` 0 can't be told from a pause: give it a little more than 0
in a game that pauses this way.

`WimiHitStop.cancel()` ends the pulses at once, for a pause by `get_tree().paused`, a
restart or the end of a level: `time_scale` goes back to what it was before them
(unless something else changed it meanwhile), and none of them touches it later.
Code awaiting a cancelled pulse still waits out its duration. For a game where
the newest pulse should replace the one running instead of extending it, call
`cancel()` and then `pulse()`.

## Which turn order

Both give a faster actor more turns, always in the same order for the same speeds.

| | `WimiTurnScheduler` (a meter) | `WimiEventClock` (event times) |
|---|---|---|
| An actor acts | when its meter, filled by its speed each tick, reaches 1000 | at its tick: the clock when it was queued + `ceil(1000 / speed)` |
| Overshoot | carried over: over a fight, turns are exactly in proportion to speed | none: every wait is the same whole number of ticks (speed 3 waits 334, not 333.3) |
| Ties | the fuller meter, then speed, then id | the lower rank, which the game deals (from a seed, say) |
| A speed change | counts at once, on the meter as it stands | counts from the next queueing |
| The state | the scheduler's own | the game's: a tick and a rank per actor |
| Take it for | a fight on one machine, gauges that fill, "who's next" | a clock with real times ("acts at tick 250", income every 100 ticks), and state that is copied, hashed, saved, replayed or sent |

The two agree only when every speed divides 1000 and nothing ties.

```gdscript
# Actor i: ticks[i] is its next turn (NOT_QUEUED when out), ranks[i] its place in a tie.
var who := WimiEventClock.next(ticks, ranks)     # -1 when nobody is queued
clock = ticks[who]
ticks[who] = WimiEventClock.NOT_QUEUED           # it is acting
# ... its turn ...
ticks[who] = clock + WimiEventClock.delay(speeds[who])

# A "who's next" bar: [actor, tick, actor, tick...], nothing changed.
var turns := WimiEventClock.preview(ticks, ranks, delays, 6)
```

Actors kept as objects needn't be put in arrays to find the next one: loop over
them with `WimiEventClock.before(tick, rank, best_tick, best_rank)`, which is
quicker for a few actors in an inner loop.

Origin: MyKanjiCollection (hit stop, turn scheduler), Forge-Shuffler (hit stop
under a pause), ParrySlop (cancelling a hit stop), FunHero (daily
marathon), Eris Ember (event clock), Makai-no-soko-ni (boss move rolls).

## Carrying things without going into walls

```gdscript
func _physics_process(_delta: float) -> void:
	var t := head.global_transform * Transform3D(Basis(), Vector3(0.28, -0.34, -0.75))
	held.global_transform = Transform3D(t.basis, WimiCarryClearance.place(
			get_world_3d().direct_space_state, held_box, t.basis, head.global_position, t.origin))
```

- `held_box` is the object's box in its own space. The object's own body and the
  holder's must not be on the layers of `mask` (1 by default), or go in `exclude`.
- `on_floor` is for something pushed along the floor (a table): give the holder's
  feet as the anchor and the object an origin at its base. It is only moved sideways.
- **Use Jolt** (`physics/3d/physics_engine`). Under Godot Physics, 3 of 20 000 random
  places by a wall leave a table in it for that frame: the engine says it touches
  nothing. Under Jolt, none. A call by a wall takes about 25 µs on our PC
  (20 000 in the test): fine for what people hold, not for hundreds of things.

## Letting go of things, and coming back

`WimiDropSpot` says where an object comes to rest when it is let go of, in a level
with walls and furniture anywhere. Ask it once, on whoever decides (the host):

```gdscript
var drop := WimiDropSpot.new(space, room_inside, held_box, held_basis, [held.get_rid()])
drop.solid_mask = LAYER_WORLD
drop.rest_mask = LAYER_THINGS          # a small thing can stand on these too
var at: Variant = drop.hand(aimed_at, head.global_position)
# furniture: drop.furniture(aimed_at, dropper_feet, everyones_feet)
if at == null:
	say(tr("No room here"))            # it stays in hand
```

- `hand()` keeps the place aimed at when the box fits; else the nearest free place
  the dropper sees, so nothing goes through a wall. `furniture()` looks on a grid
  (`furniture_step`) and also stays clear of everyone's feet.
- `room_inside` is an `AABB` in world space, not turned: walls, ceiling, and the
  floor where something with nothing below stops.
- Under Jolt the edges of a solid are rounded by its shape's `margin` (0.04 by default):
  something only 1 or 2 cm over an edge rests up to 2.5 cm lower. `margin` 0 on the solid
  makes them sharp.
- For a level editor: `aim()`, `settle()` (what was below it went away), `first_hit()`
  (what is in the way) and `inside()`.
- `free_spot()`, `outside()` and `hits_person()` are static geometry, with no physics.

`WimiStandSpot` says where a player can stand who comes back after a drop, respawns
or is teleported: the first of the asked poses that is still free, else the nearest
free place, those reached without crossing a wall first.

```gdscript
var spot := WimiStandSpot.new(space)
spot.inside = func(p: Vector3) -> bool: return room_inside.has_point(p)
spot.avoid(table_box, table.global_transform)   # in somebody's hands: not in the physics
var pose: Variant = spot.find([last_pose, spawn], everyone_elses_feet)   # Transform3D or null
```

Its capsule (`radius`, `height`), `mask`, search (`step`, `reach`) and the distance
to other players (`apart`) are properties.
