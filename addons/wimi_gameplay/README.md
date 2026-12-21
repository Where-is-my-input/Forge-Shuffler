# wimi_gameplay

Small, game-agnostic gameplay helpers. Everything here is static or a plain
`RefCounted`, so none of it needs a scene.

| Class | Use |
|---|---|
| `WimiHitStop` | `WimiHitStop.pulse(0.09)` dips `Engine.time_scale` for an instant of real time as a blow lands. Overlapping pulses extend the stop. |
| `WimiTurnScheduler` | Speed-weighted (ATB) turn order: `next_actor(alive)`, `peek_next(alive, n)` for a "who's next" bar, `meter(id)` for gauges. Deterministic. |
| `WimiDailySeed` | The same daily picks for every player: `pick(catalog, n, salt)`, `rng(salt)`, `today_key()`. Days are in UTC. |
| `WimiAdaptivePicker` | A boss/AI move pool that learns. Moves that land gain weight, misses lose it, and it never picks the same move twice in a row. Seedable for replays. |

Origin: MyKanjiCollection (hit stop, turn scheduler), FunHero (daily
marathon), Makai-no-soko-ni (boss move rolls).
