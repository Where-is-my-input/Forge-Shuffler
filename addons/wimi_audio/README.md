# wimi_audio

Procedural sound and the plumbing to play it. A game gets working, mixed
feedback sounds without a single audio file, and swaps any of them for a
recording later by editing one bank entry.

| Class | What it is |
|---|---|
| `WimiSynth` | Static DSP engine: renders 16-bit `AudioStreamWAV`s from code or from data recipes, with caching. |
| `WimiSynthRecipe` | A recipe as a `Resource` (for the inspector and `.tres` files). |
| `WimiSfxRecipes` | Example recipes (data only): ui_click, ui_confirm, ui_back, ui_error, coin, hit, whoosh, jump, wind_loop. |
| `WimiSfx` | Node: event name -> pooled flat / 2D / 3D voices, voice caps, cooldowns, auto-clicking buttons. |
| `WimiMusic` | Node: looping tracks with equal-power crossfades, fallbacks, stings that duck the loop, an ambient bed. |
| `WimiAudioGate` | Node: mutes or fades a set of buses and puts them back exactly as the player had them. |
| `WimiAudioBus` | Static helpers: create missing buses (with limiter/reverb), slider volume get/set. |

No dependencies. Everything works headless (the tests check sample data, voice
logic and bus setup, not audible output).

## Setup

Register the nodes as autoloads (Project Settings > Autoload):

| Script | Suggested name |
|---|---|
| `res://addons/wimi_audio/wimi_sfx.gd` | `Sfx` |
| `res://addons/wimi_audio/wimi_music.gd` | `Music` |

If the game already has a `class_name Sfx` or `Music`, pick another name; code
that must not name an autoload can use `WimiSfx.instance` / `WimiMusic.instance`.

Buses (names are exports; defaults shown). Missing ones are created at
startup, so a project without a bus layout works; a bus the layout defines is
never changed:

- `SFX` (`WimiSfx.bus`) - created with a hard limiter (`limiter_ceiling_db`,
  -1 dB) and, if `reverb_wet` > 0, a light room reverb.
- `Music` (`WimiMusic.bus`).
- Any bus an event names (`"bus": "UI"`) is used when it exists; otherwise the
  event plays on `SFX`, never on Master behind the SFX slider's back.

`WimiSfx.include_example_bank` (on by default) registers the example events
for every name the game has not defined, so buttons click out of the box.

## WimiSfx

```gdscript
Sfx.add_bank({
	&"hit": {"synth": WimiSfxRecipes.HIT, "takes": 3, "voices": 4, "jitter": 0.06},
	&"door": {"set": ["res://sfx/door_%02d.ogg", 3], "bus": "World", "cooldown": 0.1},
	&"goal": {"files": ["res://sfx/goal.ogg"], "important": true},
	&"ui_click": {"synth": my_click_recipe, "fixed": true},
})
Sfx.play(&"ui_click")
Sfx.play_2d(&"hit", enemy.global_position, -3.0, 1.2)  # volume offset, pitch
Sfx.play_3d(&"door", door.global_position)
Sfx.play_at(&"hit", some_node_2d_or_3d)
```

Entry keys (all optional): `synth` (a recipe or an Array of recipes; each a
variant), `takes` (renders each recipe N times with different noise seeds),
`files`, `set` ([pattern, count]), `streams` (AudioStreams), `bus`, `db`,
`pitch`, `jitter` (+/- pitch share), `volume_jitter_db`, `fixed` (always the
first variant, no jitter: interface sounds), `voices` (cap; the oldest of the
event gives way), `cooldown` (s), `max_per_frame`, `important` (never stolen
when the pool is full). Missing files are skipped silently.

API: `add_event`, `add_bank`, `remove_event`, `has_event`, `get_event`,
`event_names`, `variants`, `pick` (random, never the same twice running),
`play`, `play_2d`, `play_3d`, `play_at` (each returns the player or null),
`stop(event = all)`, `playing_count`, `is_busy`, `voices(space)`,
`create_player(event, space)` (a player of your own, e.g. for a loop),
`wire_button`, `event_for_button`; signal `played(event, player)`.

Buttons: every `BaseButton` entering the tree plays `click_event` when
pressed, or `back_event` when its name contains one of `back_name_hints`
(back/cancel/close). Per button: `set_meta(WimiSfx.EVENT_META, "coin")` picks
the event, `set_meta(WimiSfx.NO_CLICK_META, true)` keeps it quiet. Turn it off
with `auto_click_buttons = false`.

Pools: `flat_voices` (12) are made at startup; `voices_2d` (16) and
`voices_3d` (24) on first use. A full pool steals its oldest non-important
voice; if every voice is important the new sound is dropped. `max_per_frame`
(3) caps plays of one event per frame. The node runs while the tree is paused.

## WimiSynth and recipes

A recipe is a Dictionary (or a `WimiSynthRecipe`):

```gdscript
const PICKUP := {
	"loudness_db": -22.0,      # short-term RMS target, dBFS (default -24)
	"layers": [
		{"wave": "square", "freq": 987.77, "length": 0.075, "adsr": [0.002, 0.0, 1.0, 0.012], "volume": 0.3},
		{"wave": "square", "freq": 1318.51, "at": 0.07, "length": 0.42, "decay": 8.0, "volume": 0.3, "lowpass": 5000.0},
	],
}
var stream := WimiSynth.stream(PICKUP, "pickup")   # rendered once, then cached
```

Whole-sound keys: `layers`, `rate` (32000), `seed` (1), `loudness_db`, `peak`
(limit, 0.89 = -1 dBFS; alone it peak-normalises), `normalize` (false: leave
the level as mixed), `length` (default layer length), `lowpass`, `highpass`,
`bandpass`, `tremolo` [rate_hz, depth], `echo` ({delay, feedback, taps,
damping} or [delay, feedback, taps]), and for loops `loop` (seconds),
`loop_mode` ("crossfade": the material past the end is faded into the start
over `loop_fade`, 0.05 s, optionally `loop_equal_power`; "wrap": tails past
the end are added back onto the start, for loops of notes or drops).

Layer keys: `wave` (sine, square, triangle, saw, noise), `freq` (Hz, or
[from, to] for a glide; `glide`: "exp" or "linear"), `harmonics` (amplitudes of
partials 2, 3...), `duty` (square), `length`, `at` (start offset s), `volume`,
`attack` + `decay` (linear attack s, exponential decay 1/s) or `adsr`
[a, d, sustain, r], `tremolo`, `swell` (t^power rise), `lowpass` (Hz, or
[from, to] sweep), `highpass`, `bandpass` ([hz, q] or [from, to, q]),
`echo`, `seed` (noise), `notes` + `step` (the layer repeated per note,
`step` seconds apart).

Engine functions, usable directly on `PackedFloat32Array`s:
`oscillator` (PolyBLEP square/saw, phase-accumulated glide, harmonics),
`noise` (seeded, swept 2-pole low-pass, high-pass), `noise_bed` (loop that
wraps without a crossfade), `apply_attack_decay`, `apply_adsr`, `apply_fades`,
`apply_tremolo`, `apply_swell`, `echo`, `delay`, `mix`, `concat`, `scale`,
`lowpass`/`highpass` (one-pole), `biquad` (RBJ LP/HP/BP), `svf` (sweeping
state-variable LP/HP/BP), `soft_limit`, `peak`, `short_term_rms`,
`loudness_db`, `normalize_peak`, `normalize_loudness`, `fade_tail`,
`make_loop`, `wrap_tail`, `to_wav` (with a wrap guard so loops never click),
`decode_wav`, `analyze`, `export_wavs`, `render`, `render_layer`, `stream`,
`fingerprint`, `clear_cache`.

Disk cache: set `WimiSynth.disk_cache_dir = "user://synth_cache"` to keep
renders between runs. Files are named `<key>__<content hash>_v<ENGINE_VERSION>.res`,
so an edited recipe or a newer engine re-renders, and a key's older renders
are deleted when it re-renders. Off by default.

### Auditioning: export to WAV

```
godot --headless --path . --log-file build/export.log \
  --script res://addons/wimi_audio/tools/wimi_export_sfx.gd -- \
  [--recipes=res://audio/my_recipes.gd|.tres|.json] [--out=user://wimi_sfx_export]
```

Writes one WAV per recipe and prints peak, short-term loudness, clipped
samples, length and whether it loops. A `.gd` source needs a static `all()`
returning `{name: recipe}` (like `WimiSfxRecipes`).

## WimiMusic

```gdscript
Music.music_dir = "res://music"         # <key>.ogg (extension is an export)
Music.register_track("boss", preload("res://music/boss_theme.ogg"))
Music.fallbacks = {"shop": "town", "boss": "battle"}
Music.play_track("shop")                 # town.ogg when shop.ogg is missing
Music.play_sting("victory")              # loop ducks (and pauses) under it
Music.play_ambience("rain")              # optional bed under the track
```

A key resolves to a registered track, else its file in `music_dir`, else its
fallback (chained), else silence; nothing logs a warning. The same source keeps
playing undisturbed. Crossfades are equal-power. A sting ducks the loop to
silence and pauses it (`pause_under_sting`; or holds it at `sting_duck_db`),
hands it back `sting_tail_seconds` before its end, and a track change asked for
during a sting waits for it. Runs while paused; fades ignore `Engine.time_scale`.

API: `register_track`, `unregister_track`, `resolve`, `path_for`, `play_track`,
`play_sting`, `play_ambience`, `stop`, `current_track`, `current_source`,
`is_sting_playing`, `active_player`, `inactive_player`, `sting_player`,
`ambient_player`, static `equal_power`, static `set_looping`; signals
`track_changed`, `sting_started`, `sting_ended`.

## WimiAudioGate

```gdscript
var gate := WimiAudioGate.new()
gate.gated_buses = ["SFX", "World"]   # or leave empty: all but kept_buses
add_child(gate)
gate.silence()        # or silence(0.3) to fade out first
gate.restore()        # fades back in over fade_seconds
```

Uses only the AudioServer's mute and volume; puts every bus back exactly (a bus
the player had muted stays muted). Silencing again mid-fade goes quiet from
there; leaving the tree always restores. If the player moves a volume slider
while the gate holds, pass the new value through `set_saved_volume_db()`.

## Demo

`demo/audio_demo.tscn` (in the gallery): a button per example sound (wired
through `EVENT_META`), the wind loop, two synthesized music loops with a
crossfade and a sting, and the gate. No autoloads needed.

## Tests

`bash addons/wimi_test/run_tests.sh --test=wimi_audio` from the project root:
synthesis (waves, glide, noise, envelopes, filters, limiter,
loudness, loops, WAV round trip, wrap guard, recipes, caches, export), the
example recipes (no clipping, on their loudness targets, seamless loop), SFX
pools (caps, stealing, important cues, cooldowns, frame cap, missing files,
buttons), music (fallbacks, equal-power crossfade, stings, paused tree) and
the gate (exact restore, fades, kept buses), plus the demo's controls.
