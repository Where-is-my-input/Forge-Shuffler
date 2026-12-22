# wimi_gameplay

Small, game-agnostic gameplay helpers. Everything here is static or a plain
`RefCounted`, so none of it needs a scene.

| Class | Use |
|---|---|
| `WimiHitStop` | `WimiHitStop.pulse(0.09)` dips `Engine.time_scale` for an instant of real time as a blow lands. Overlapping pulses extend the stop. A game that pauses or resumes (sets `time_scale`) during a pulse keeps its own value. `WimiHitStop.cancel()` ends every running pulse at once. |
| `WimiTurnScheduler` | Speed-weighted (ATB) turn order: `next_actor(alive)`, `peek_next(alive, n)` for a "who's next" bar, `meter(id)` for gauges. Deterministic. |
| `WimiEventClock` | Speed-weighted turn order on integer event times, over ticks the game keeps in its own state: `delay(speed)`, `next(ticks, ranks)`, `order(ticks, ranks)`, `preview(ticks, ranks, delays, n)`, `before(...)`. Static, integers only, ties by rank. |
| `WimiDailySeed` | The same daily picks for every player: `pick(catalog, n, salt)`, `rng(salt)`, `today_key()`. Days are in UTC. |
| `WimiAdaptivePicker` | A boss/AI move pool that learns. Moves that land gain weight, misses lose it, and it never picks the same move twice in a row. Seedable for replays. |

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
