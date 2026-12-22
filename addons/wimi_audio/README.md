# wimi_audio
| `WimiLatencyCalibration` | The sums of a latency calibration (1.11): `time_of(beat)`, `press(ms)`, `verdict()` (OK, FEW, SCATTERED), `measured_ms()`, `proposal_ms()`, the compensation to save. The game plays the beats and shows them. |

Procedural sound and the plumbing to play it. A game gets working, mixed
feedback sounds without a single audio file, and swaps any of them for a
recording later by editing one bank entry.

| Class | What it is |
|---|---|
| `WimiSynth` | Static DSP engine: renders 16-bit `AudioStreamWAV`s from code or from data recipes, with caching. |
| `WimiSynthRecipe` | A recipe as a `Resource` (for the inspector and `.tres` files). |
| `WimiSfxRecipes` | Example recipes (data only): ui_click, ui_confirm, ui_back, ui_error, coin, hit, whoosh, jump, wind_loop. |
| `WimiSfx` | Node: event name -> pooled flat / 2D / 3D voices, voices that follow a moving node, voice caps, cooldowns, auto-clicking buttons. |
| `WimiMusic` | Node: looping tracks with equal-power crossfades, fallbacks, stings that duck the loop, an ambient bed. |
| `WimiMusicLayers` | Music that grows with the action: loops of one length as one track, the later ones fading in and out with an `intensity`. |
| `WimiAudioGate` | Node: mutes or fades a set of buses and puts them back exactly as the player had them. |
| `WimiAudioBus` | Static helpers: create missing buses (with limiter/reverb), slider volume get/set. |
| `WimiSoundMeter` | Static: a set of sounds measured (loudness, clicks, seams) and whether one is heard over another, for a test. |
| `WimiSoundRecorder` | Node: records what a running game sounds like into a WAV, with its loudest moments. |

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
It is the one last added; when that leaves, the one before it is back.

Buses (names are exports; defaults shown). Missing ones are created at
startup, so a project without a bus layout works; a bus the layout defines is
never changed:

- `SFX` (`WimiSfx.bus`) - created with a hard limiter (`ensure_sfx_bus(..., soft_limiter = true)` makes the soft-clip `AudioEffectLimiter` instead) (`limiter_ceiling_db`,
  -1 dB) and, if `reverb_wet` > 0, a light room reverb.
- `Music` (`WimiMusic.bus`).
- Any bus an event names (`"bus": "UI"`) is used when it exists; otherwise the
  event plays on `SFX`, never on Master behind the SFX slider's back.

The hard limiter looks 2 ms ahead, so what passes it is heard 2 ms later than
`AudioServer.get_output_latency()` says. `WimiAudioBus.delay_s(&"SFX")` is that delay for a
bus and every bus it goes through: add it wherever the exact moment counts (a rhythm game,
a latency calibration).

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
Sfx.play_following(&"clank", train, hit_point)   # rides the train as it moves
```

Entry keys (all optional): `synth` (a recipe or an Array of recipes; each a
variant), `takes` (renders each recipe N times with different noise seeds),
`files`, `loop` (they are loops from `WimiSynth.bake()`), `set` ([pattern, count]), `streams` (AudioStreams), `bus`, `db`,
`pitch`, `jitter` (+/- pitch share), `volume_jitter_db`, `fixed` (always the
first variant, no jitter: interface sounds), `voices` (cap; the oldest of the
event gives way; a voice counts for as long as it really sounds, not until its estimated end, so a late mixer on a loaded machine cannot push a cue above its cap), `cooldown` (s), `max_per_frame`, `important` (never stolen
when the pool is full), `max_distance` (placed sounds: gone by this distance;
default `max_distance_3d` / `max_distance_2d`), `unit_size` (3D: full volume within
this many metres; default `unit_size_3d`), `filter_cutoff_hz` (3D: distance muffles
it above this frequency; default `filter_cutoff_hz_3d`). Missing files are skipped
silently.

API: `add_event`, `add_bank`, `remove_event`, `has_event`, `get_event`,
`event_names`, `variants`, `pick` (random, never the same twice running),
`play`, `play_from` (starts that many seconds into the sound), `play_2d`, `play_3d`, `play_at`, `play_following` (each returns the
player or null), `followed_node`,
`clear_cooldowns` (every event may play again now), `audible = false` (a play does everything but start the sound: for a dedicated server or a headless test), `stop(event = all)`, `preload_variants`, `wire_popup`, `playing_count`, `is_busy`, `voices(space)`,
`create_player(event, space)` (a player of your own, e.g. for a loop),
`wire_button`, `event_for_button`; signal `played(event, player)`.

Buttons: every `BaseButton` entering the tree plays `click_event` when
pressed, or `back_event` when its name contains one of `back_name_hints`
(back/cancel/close). Per button: `set_meta(WimiSfx.EVENT_META, "coin")` picks
the event, `set_meta(WimiSfx.NO_CLICK_META, true)` keeps it quiet. Turn it off
with `auto_click_buttons = false`.

Focus: set `focus_event` (empty, so silent, by default) and moving the focus with the
arrows, Tab or a pad ticks. A mouse press, the first control of a screen that opens and
a control with `NO_CLICK_META` stay quiet.

Popups: set `popup_open_event` and/or `popup_close_event` (both empty, so
silent, by default) and every `PopupPanel` entering the tree plays them as it
opens (`about_to_popup`) and hides (`popup_hide`); `wire_popup(popup)` does one
by hand.

Variants: an event with several never plays the same one twice running
(`avoid_repeats`, on by default; off picks at random from all of them every
time). `preload_variants()` loads or renders every event now, so no first play
waits for its files (a game with a big bank of OGG pools calls it at startup).

Following a node: `play_at` places a sound where a node is, once. A sound
that should ride what made it (a moving train, a turning planet, a running
enemy) uses `play_following(event, node, position = null, volume_db, pitch)`:
the voice keeps its place on the node (`position`, a global Vector3 or
Vector2, pinned to that point of the node; null for its origin) every physics
frame, turning and moving with it as a child would. It stays a pooled voice,
so caps, stealing and `stop()` apply, and stops following when it ends, is
stopped or taken by another sound, or the node leaves the tree (it then plays
on where it last was). The physics tick runs only while something follows.
A node that can't be followed (null, a plain Node, one outside the tree)
plays the sound at `position`, or flat.

3D voices: `unit_size_3d` (8 m at full volume; an entry's `unit_size` overrides
it), `max_distance_3d` (220 m;
an entry's `max_distance` overrides it), `max_db_3d` (0: a sound next to the
listener is never louder than its file; Godot's own default is +3),
`filter_cutoff_hz_3d` (5000, Godot's own: distance muffles a sound above it; an
entry's `filter_cutoff_hz` overrides it), no Doppler.

2D voices: `max_distance_2d` (2000 px; an entry's `max_distance` overrides it),
`attenuation_2d` (1, Godot's own fall-off; 0 plays a sound as loud at the
edge of its range as beside the listener) and `panning_strength_2d` (1, Godot's
own; lower keeps a sound nearer the middle).

Pools: `flat_voices` (12) are made at startup; `voices_2d` (16) and
`voices_3d` (24) on first use. A full pool steals its oldest non-important
voice; if every voice is important the new sound is dropped. A free voice is
used in turn, the one that has rested longest first, so the player `play` returned can
be stopped later without cutting a newer sound that took it over. `max_per_frame`
(3) caps plays of one event per frame. The node runs while the tree is paused.

Quitting mid-sound: Godot reports every sound still playing as the game quits as a leak
("ObjectDB instances leaked at exit"). `exit_wait = 0.1` on the autoload stops them
(every player in the tree, not only its own) and gives the audio thread that long to let
go; it blocks, so leave it at 0 (the default) on a `WimiSfx` that comes and goes with a
scene.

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
the level as mixed), `length` (default layer length), `end_fade` (the fade that closes a
one-shot, 0.008 s; 0 ends it dry), `lowpass`, `highpass`,
`bandpass`, `tremolo` [rate_hz, depth], `echo` ({delay, feedback, taps,
damping} or [delay, feedback, taps]), and for loops `loop` (seconds),
`loop_mode` ("crossfade": the material past the end is faded into the start
over `loop_fade`, 0.05 s, optionally `loop_equal_power`; "wrap": tails past
the end are added back onto the start, for loops of notes or drops). And, since 1.9:
`drive` (overdrive, 1 warm to 8 torn), `room` ({"seconds": 0.8, "wet": 0.25, "dark": 2000,
"predelay": 0.012, "size": 1.0}: a reverb tail, `wet` 1 as loud as what went in, 0.3 a room
you notice; the same one on every sound of a game puts them all in one place) and `stereo`
(two sides: the room and every `wide` layer differ on each, the rest is the same on both).

Layer keys: `wave` (sine, square, triangle, saw, noise, struck, grains), `freq` (Hz, or
[from, to] for a glide; `glide`: "exp" or "linear"), `harmonics` (amplitudes of
partials 2, 3...), `duty` (square), `length`, `at` (start offset s), `volume`,
`attack` + `decay` (linear attack s, exponential decay 1/s) or `adsr`
[a, d, sustain, r], `tremolo`, `swell` (t^power rise), `lowpass` (Hz, or
[from, to] sweep), `highpass`, `bandpass` ([hz, q] or [from, to, q]),
`echo`, `seed` (noise), `notes` + `step` (the layer repeated per note,
`step` seconds apart).

What gives a sound a body instead of a beep (1.9):

| Key | What it does |
|---|---|
| `"wave": "struck"`, `modes` | Something hit: every mode, `[ratio to freq, loudness, decay 1/s]`, rings and dies on its own. A bell, an iron bar, glass, bone and wood are only different lists. |
| `"wave": "grains"`, `density`, `freq`, `grain_decay`, `bend`, `even` | Many tiny hits: `density` a second (or [from, to]), pitches between the two of `freq`: a fire's crackle, gravel, chains, and with `bend` 1.5 bubbles. `even` 1 spaces them like a wheel. |
| `color` (noise) | "pink" (fire, breath) or "brown" (a rumble). |
| `formants`, `formant_wander` | A mouth: `[[hz or [from, to], q, gain], ...]` side by side, straying by `[times a second, share]`. |
| `flutter` | `[times a second, depth]` or `[.., .., gaps]`: loudness that comes and goes at random, where `tremolo` beats. |
| `wander` (sine to saw) | `[times a second, share]`: a pitch that can't hold still. |
| `drive`, `release` | Overdrive; a fade over the layer's last seconds, for one cut while it sounds. |
| `wide`, `pan` (stereo) | Its own noise on each side; -1 left to 1 right. |

```gdscript
const BELL := {"stereo": true, "room": {"seconds": 0.8, "wet": 0.3, "dark": 1500.0}, "layers": [
	{"wave": "struck", "freq": 311.0, "length": 2.0, "modes": [[0.5, 0.4, 1.5], [1.0, 0.9, 2.2], [1.19, 0.6, 2.9],
		[2.0, 0.7, 3.4], [2.66, 0.35, 4.6], [4.16, 0.9, 5.5], [5.43, 1.0, 6.5]]}]}
```

Engine functions, usable directly on `PackedFloat32Array`s:
`oscillator` (PolyBLEP square/saw, phase-accumulated glide, harmonics),
`noise` (seeded, swept 2-pole low-pass, high-pass), `noise_bed` (loop that
wraps without a crossfade), `apply_attack_decay`, `apply_adsr`, `apply_fades`,
`apply_tremolo`, `apply_swell`, `echo`, `delay`, `mix`, `concat`, `scale`,
`lowpass`/`highpass` (one-pole), `biquad` (RBJ LP/HP/BP), `svf` (sweeping
state-variable LP/HP/BP), `soft_limit`, `peak`, `short_term_rms`,
`loudness_db`, `normalize_peak`, `normalize_loudness`, `fade_tail`,
`make_loop`, `wrap_tail`, `to_wav` (with a wrap guard so loops never click),
`struck`, `grains`, `tint_noise`, `wander_curve`, `apply_flutter`, `formants`, `drive`, `room`,
`decode_wav`, `analyze`, `export_wavs`, `bake`, `stale_bakes`, `loop_baked`, `render`, `render_layer`, `stream`,
`render_wav`, `render_wavs` (many at once on the worker threads: what `bake` and `export_wavs` use),
`fingerprint`, `clear_cache`.

`to_wav`'s `loop_mode` is how a loop plays: `LOOP_FORWARD` (the default),
`LOOP_PINGPONG` or `LOOP_BACKWARD`. Ping-pong suits a bed of noise (wind, a
rumble, a draught): played backwards it is still noise, so plain noise loops
that way with no seam and no crossfade, and its guard mirrors the last frames
where playback turns. `full_scale` is what a sample of 1 is written as
(32767): a game moving its own sound bank onto WimiSynth passes the scale it
wrote at, so every sample stays as it was.

```gdscript
var bed := WimiSynth.lowpass(WimiSynth.noise(3.0, 7), 1500.0, 11025)
var draught := WimiSynth.to_wav(bed, 11025, true, false, true, AudioStreamWAV.LOOP_PINGPONG)
```

Disk cache: set `WimiSynth.disk_cache_dir = "user://synth_cache"` to keep
renders between runs. Files are named `<key>__<content hash>_v<ENGINE_VERSION>.res`,
so an edited recipe or a newer engine re-renders, and a key's older renders
are deleted when it re-renders. Off by default.

### Shipping the sounds as files: bake

A big bank rendered as the game starts costs seconds of CPU (in GDScript, about ten for
sixty sounds). `bake()` writes the recipes as WAVs into the project instead, from a tool
script run by hand, and `stale_bakes()` keeps a test honest about them:

```gdscript
WimiSynth.bake(MyRecipes.all(), "res://assets/sfx")          # tools/bake_sounds.gd, then --import
check(WimiSynth.stale_bakes(MyRecipes.all(), "res://assets/sfx").is_empty())   # a test
Sfx.add_event(&"hum", {"files": ["res://assets/sfx/hum.wav"], "loop": true})
```

`baked.cfg` beside them holds each recipe's fingerprint. A loop's file has a few guard
frames past its end (or the wrap clicks): the entry's `loop`, or `loop_baked(stream)`,
plays all of it but those.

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

Track gains: `track_gains = {"boss": -4.5, "town": -1.0}` is a dB per key added to
`full_db` when that track fades in, so tracks mastered at different levels play at
one loudness (measure them with ffmpeg's `ebur128`). A key that resolves through a
fallback uses the gain of the key that has the file; `gain_for(key)` reads it.

Random picks: `play_random(["a", "b", "c"], rng)` plays one of the keys, never the one
it picked last time, and returns it (`pick_random` picks without playing; `last_pick()`
reads it back). Pass your own `RandomNumberGenerator` to keep the pick off the global
random numbers (a game that replays matches from a seed does); without one the node
uses its own randomised generator.

Ducking: `duck(-12.0, 0.4, 1200.0)` lowers the whole music bus 12 dB over 0.4 s and
muffles it through a 1200 Hz low-pass (0 = no muffle), for a pause menu or a replay;
`clear_duck()` gives it back. It rides on an `AudioEffectAmplify` and an
`AudioEffectLowPassFilter` the node adds to the bus, so the tracks' own fades and
the player's volume setting are untouched. `duck_db()` is what was asked,
`current_duck_db()` where the fade is now.

Silent mode: `audible = false` does everything but the sound, as `WimiSfx.audible` does:
tracks are chosen and loaded, fades, ducks, stings and signals run, but no stream is
started. For a dedicated server, or a headless test that must exit with nothing playing
(the mixer still holds a stream it was just told to stop, and the engine reports it as a
leak). A player with nothing going has no stream then; read the state through
`current_source()`, the players' `stream` and `volume_db`, not `playing`.

Loading: `file_exists(path)` and `load_file(path)` are what resolve a key to a
file and read it (`res://` through ResourceLoader, anything else raw from disk).
A game that already has its own cached asset lookups overrides the two in a
subclass so the music reads through them.

API: `register_track`, `unregister_track`, `resolve`, `gain_for`, `path_for`, `play_track`,
`play_random`, `pick_random`, `last_pick`, `duck`, `clear_duck`, `duck_db`, `current_duck_db`,
`play_sting`, `play_ambience`, `stop`, `current_track`, `current_source`,
`is_sting_playing`, `active_player`, `inactive_player`, `sting_player`,
`ambient_player`, static `equal_power`, static `set_looping`; signals
`track_changed`, `sting_started`, `sting_ended`.

## WimiMusicLayers

```gdscript
var layers := WimiMusicLayers.new([calm, drums], [-12.0, -9.0])   # streams that loop, one length; dB each
Music.register_track("battle", layers.stream)
Music.play_track("battle")
layers.intensity = 1.0 if fighting else 0.0
layers.advance(delta)                       # every frame
```

The first layer always sounds; the others share 0..1 in order, each on an equal-power
curve. `rise_seconds` (2) and `fall_seconds` (6) are nothing to everything and back;
`snap(value)` is there at once; `current()`, `share_of(index)`. They are one
`AudioStreamSynchronized`, so they stay in step to the sample, through a crossfade, a
sting or a pause too.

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

## WimiSoundMeter

A set of sounds measured for whoever can't hear them, in a test or a table (static):

- `measure(stream)`: length, peak and loudness (`WimiSynth.analyze`), `clear_db` (1 to 4 kHz,
  where the ear is sharpest), `small_db` (over 200 Hz, what a laptop gives back), `centroid`,
  `dc`, `start` and `end` (a click?), `seam` (a loop's jump). `measure_all(streams)` on every
  core, `table(measured)` to print.
- `over(call["clear"], other["clear"], other_db, at, bed)`: by how many dB a call to the player
  speaks over what plays along with it, at a known moment or at the worst one, an ambience
  under both. 4 dB is clearly over it.
- `apart([[name, seconds, levels], …])`: how far each part of a cue stands over the others.

```gdscript
var heard := WimiSoundMeter.measure_all({"bell": bell, "crash": crash})
check(heard["bell"]["clipped"] == 0 and heard["bell"]["end"] < 0.001)
check(WimiSoundMeter.over(heard["bell"]["clear"], heard["crash"]["clear"]) >= 4.0)
```

## WimiSoundRecorder

A node that records what a running game sounds like, `--headless` too, in real time:
`start(bus)`, `stop()`, `note(event)` as sounds begin, then `save_wav(path)`,
`level(from, to)` (`rms_db`, `peak_db`) and `loudest(count)`: the loudest moments and what
had just begun there. `seconds()`, `lost_frames()`, `samples`. A minute takes 21 MB of memory.

## Demo

`demo/audio_demo.tscn` (in the gallery): a button per example sound (wired
through `EVENT_META`), the wind loop, two synthesized music loops with a
crossfade and a sting, and the gate. No autoloads needed.

## Tests

`bash addons/wimi_test/run_tests.sh --test=wimi_audio` from the project root:
synthesis (waves, glide, noise, envelopes, filters, limiter,
struck bodies, grains, coloured noise, a room, drive, formants, flutter, stereo,
loudness, loops, WAV round trip, wrap guard, ping-pong loops, full scale,
recipes, caches, export, bakes and what makes them stale), the
example recipes (no clipping, on their loudness targets, seamless loop), SFX
pools (caps, stealing, voices reused in turn, a start partway in, important cues, cooldowns, frame cap, missing files, quitting mid-sound,
buttons, voices that follow a moving node in 2D and 3D, per-event distance, unit size and distance filter),
music layers (order, easing, heard together in the mixer), moving the focus, music (fallbacks, equal-power crossfade, stings, paused tree, track gains, no-repeat random picks, ducking, a silent mode) and
the gate (exact restore, fades, kept buses), the meter (each number on a sound made to have it), the recorder (levels, moments, the file), plus the delay a hard limiter adds (measured in the mixer) and the demo's controls.
