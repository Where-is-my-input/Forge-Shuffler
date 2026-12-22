class_name WimiMusic
extends Node
## Background music: one looping track at a time, crossfaded, with short
## stings (a victory jingle) played over it and an optional ambient bed.
##
##   music.music_dir = "res://music"          # <key>.ogg in there, or:
##   music.register_track("menu", preload("res://music/menu.ogg"))
##   music.fallbacks = {"shop": "town", "boss": "battle"}
##   music.play_track("shop")                  # town.ogg when shop.ogg is missing
##   music.play_sting("victory")               # the loop ducks under it
##
## Every track is optional: a key resolves to its own file or registered
## stream, else to its fallback's (and so on), else to silence - whatever was
## playing fades out and nothing logs a warning. Asking for the track that is
## already playing does not restart it.
##
## Two loop players alternate, so the outgoing track fades out while the
## incoming one fades in. Fades are equal-power (a sine curve on the
## amplitude): the two tracks keep a steady combined loudness instead of
## dipping mid-crossfade as a straight ramp in dB would.
##
## A sting ducks the loop (to silence and paused, by default) and brings it
## back where it left off, starting sting_tail_seconds before the sting's end,
## so the loop rises under the sting's decay rather than after a gap. A track
## change asked for during a sting waits for it.
##
## Each track may carry its own gain (track_gains, dB per key), so a folder of
## tracks mastered at different levels plays evenly, and play_random() picks
## from a list without ever repeating the pick before it. duck() lowers (and
## optionally muffles) the whole bus for a pause menu or a replay and gives it
## back with clear_duck(), without touching the tracks' own fades.
##
## The node runs while the tree is paused and its fades ignore
## Engine.time_scale, so neither a pause menu nor a hit-stop stalls them.
## Meant as an autoload (the README suggests "Music").

signal track_changed(key: String)
signal sting_started(key: String)
signal sting_ended(key: String)

## Prefix of a resolved registered track (see resolve()).
const TRACK_PREFIX := "track:"

## The WimiMusic last added to the tree (null when none is).
static var instance: WimiMusic
## Every one in the tree, the latest last: when one leaves, the one before it is back.
static var _in_tree: Array[WimiMusic] = []

## The bus every player plays on.
@export var bus: StringName = &"Music"
## Creates `bus` when the bus layout lacks it.
@export var create_bus: bool = true
## Where track files are looked up: <music_dir>/<key><extension>. Empty: only
## registered tracks.
@export var music_dir: String = ""
@export var extension: String = ".ogg"
## Key -> the key played when it has no file (followed in a chain).
@export var fallbacks: Dictionary = {}
## How long one track takes to fade into the next, seconds.
@export var crossfade_seconds: float = 0.8
## How quickly the loop ducks out of a sting's way, seconds.
@export var duck_seconds: float = 0.25
## How long before a sting's end the loop starts coming back. A sting shorter
## than twice this hands back halfway through.
@export var sting_tail_seconds: float = 1.0
## Under a sting the loop is ducked to silence and paused (true), or keeps
## playing at sting_duck_db (false).
@export var pause_under_sting: bool = true
@export var sting_duck_db: float = -18.0
## A fade's quiet end, dB: inaudible, and near enough that a fade's first
## moments are not a jump.
@export var silent_db: float = -60.0
## Full volume of a track, dB.
@export var full_db: float = 0.0
## false: everything but the sound. Tracks are chosen and loaded, fades and ducks run,
## signals fire, but no stream is started (a dedicated server, a headless test that
## must exit without a playing stream). A stopped player is then one with no stream:
## read it through current_source() and the players' `stream` and `volume_db`, not `playing`.
@export var audible: bool = true
## Key -> dB added to full_db when that track is fading in: tracks mastered at
## different levels sit at one loudness. A key that resolves through a fallback
## uses the gain of the key that has the file. Missing keys are 0.
@export var track_gains: Dictionary = {}
## How long duck() and clear_duck() take, seconds, when not told.
@export var duck_fade_seconds: float = 0.4

var _tracks: Dictionary = {}
var _raw: Dictionary = {}
var _loops: Array[AudioStreamPlayer] = []
var _active: int = 0
var _sting: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _track: String = ""
var _wanted: String = ""
var _playing: String = ""
var _ambient_source: String = ""
var _sting_active: bool = false
var _sting_key: String = ""
var _sting_serial: int = 0
var _tweens: Dictionary = {}
var _wanted_gain: float = 0.0
var _playing_gain: float = 0.0
var _last_pick: String = ""
var _pick_rng: RandomNumberGenerator
var _duck_target_db: float = 0.0
var _duck_amp: AudioEffectAmplify
var _duck_lowpass: AudioEffectLowPassFilter
var _duck_tween: Tween


func _enter_tree() -> void:
	_in_tree.append(self)
	instance = self


func _exit_tree() -> void:
	_in_tree.erase(self)
	if instance == self:
		instance = null if _in_tree.is_empty() else _in_tree.back() as WimiMusic


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if create_bus:
		WimiAudioBus.ensure(bus)
	_ensure_players()


## Registers `source` (an AudioStream or a path) as the track `key`; it wins
## over a file in music_dir.
func register_track(key: String, source: Variant) -> void:
	_tracks[key] = source


func unregister_track(key: String) -> void:
	_tracks.erase(key)


## Where `key`'s own file would be in music_dir (it may not exist).
func path_for(key: String) -> String:
	return music_dir.path_join(key + extension)


## What `key` plays, following `fallbacks`: "track:<key>" for a registered
## track, a file path, or "" for silence.
func resolve(key: String) -> String:
	return str(_resolve_entry(key).get("source", ""))


## The dB gain `key` plays at (track_gains of the key that resolved, 0 when it
## has none); 0 for a key with no source.
func gain_for(key: String) -> float:
	return float(track_gains.get(str(_resolve_entry(key).get("key", "")), 0.0))


## {"source", "key"}: what `key` plays and which key in its fallback chain
## owns it; empty when it is silence.
func _resolve_entry(key: String) -> Dictionary:
	var seen: Dictionary = {}
	var candidate := key
	while candidate != "" and not seen.has(candidate):
		seen[candidate] = true
		if _tracks.has(candidate) and _source_exists(_tracks[candidate]):
			return {"source": TRACK_PREFIX + candidate, "key": candidate}
		if music_dir != "" and file_exists(path_for(candidate)):
			return {"source": path_for(candidate), "key": candidate}
		candidate = str(fallbacks.get(candidate, ""))
	return {}


## Crossfades to `key`'s track ("" fades to silence); the same source keeps
## playing undisturbed.
func play_track(key: String) -> void:
	_ensure_players()
	_track = key
	var source := resolve(key)
	if source == _wanted:
		return
	_wanted = source
	_wanted_gain = gain_for(key)
	track_changed.emit(key)
	if not _sting_active:
		_switch_to(source)


## Plays one of `keys`, never the one picked last time (when there is more than
## one to choose from), and returns it ("" for an empty list). `rng` draws the
## pick: pass your own to keep it off the global random numbers (a game whose
## matches replay from a seed does); omitted, the node's own randomised
## generator is used. Only picks made here are remembered: play_track() does
## not change what "last time" means.
func play_random(keys: Array, rng: RandomNumberGenerator = null) -> String:
	var key := pick_random(keys, rng)
	if key == "":
		return ""
	_last_pick = key
	play_track(key)
	return key


## What play_random() would pick now, without playing or remembering it.
func pick_random(keys: Array, rng: RandomNumberGenerator = null) -> String:
	var options: Array[String] = []
	for key in keys:
		options.append(str(key))
	if options.size() > 1:
		options.erase(_last_pick)
	if options.is_empty():
		return ""
	if rng == null:
		if _pick_rng == null:
			_pick_rng = RandomNumberGenerator.new()
			_pick_rng.randomize()
		rng = _pick_rng
	return options[rng.randi_range(0, options.size() - 1)]


## The key play_random() picked last ("" before the first).
func last_pick() -> String:
	return _last_pick


## Lowers the whole music bus by `db` (negative) over `seconds`
## (duck_fade_seconds when negative), and, when `lowpass_hz` > 0, muffles it
## through a low-pass at that cutoff: a pause menu, a replay. It rides on two
## effects the node adds to the bus, so the tracks' own fades and the player's
## volume setting are untouched. Ducking again moves to the new level.
func duck(db: float, seconds: float = -1.0, lowpass_hz: float = 0.0) -> void:
	_ensure_duck_effects()
	_duck_target_db = minf(db, 0.0)
	var index := AudioServer.get_bus_index(bus)
	if _duck_lowpass != null and index >= 0:
		var slot := _effect_slot(index, _duck_lowpass)
		if slot >= 0:
			if lowpass_hz > 0.0:
				_duck_lowpass.cutoff_hz = lowpass_hz
			AudioServer.set_bus_effect_enabled(index, slot, lowpass_hz > 0.0)
	_tween_duck(_duck_target_db, seconds)


## Gives the bus back its level (and un-muffles it) over `seconds`.
func clear_duck(seconds: float = -1.0) -> void:
	if _duck_amp == null:
		_duck_target_db = 0.0
		return
	_duck_target_db = 0.0
	_tween_duck(0.0, seconds, true)


## The level duck() asked for, dB (0 when not ducked).
func duck_db() -> float:
	return _duck_target_db


## The level the bus is ducked to right now, dB (a fade in progress included).
func current_duck_db() -> float:
	return _duck_amp.volume_db if _duck_amp != null else 0.0


## Plays `key` once over the ducked loop. Returns false (and the loop carries
## on) when it has no source.
func play_sting(key: String) -> bool:
	_ensure_players()
	var source := resolve(key)
	var stream := _load(source, false)
	if stream == null:
		return false
	_sting.stream = stream
	_sting.bus = _bus()
	_sting.volume_db = full_db
	_begin(_sting)
	_sting_key = key
	_schedule_sting_tail()
	sting_started.emit(key)
	if _sting_active:
		return true
	_sting_active = true
	var loop := _loops[_active]
	if _running(loop):
		if pause_under_sting:
			_fade(loop, silent_db, duck_seconds, _pause.bind(loop))
		else:
			_fade(loop, sting_duck_db, duck_seconds)
	return true


## Fades an ambient loop (`key`, resolved like a track) in under the music;
## "" fades it out.
func play_ambience(key: String) -> void:
	_ensure_players()
	var source := resolve(key) if key != "" else ""
	if source == _ambient_source:
		return
	_ambient_source = source
	if source == "":
		if _running(_ambient):
			_fade(_ambient, silent_db, crossfade_seconds, _end.bind(_ambient))
		return
	_ambient.stream = _load(source, true)
	_ambient.bus = _bus()
	_ambient.volume_db = silent_db
	_begin(_ambient)
	_fade(_ambient, full_db, crossfade_seconds)


## Silences everything at once and forgets the current track.
func stop() -> void:
	_ensure_players()
	for player: AudioStreamPlayer in _tweens:
		var tween: Tween = _tweens[player]
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()
	for player in [_loops[0], _loops[1], _sting, _ambient]:
		player.stop()
		player.stream_paused = false
		player.stream = null
	_track = ""
	_wanted = ""
	_playing = ""
	_wanted_gain = 0.0
	_playing_gain = 0.0
	_ambient_source = ""
	_sting_active = false
	_sting_serial += 1


## The key last asked for.
func current_track() -> String:
	return _track


## What it resolved to ("" = silence).
func current_source() -> String:
	return _wanted


func is_sting_playing() -> bool:
	return _sting_active


## The loop player carrying the current track.
func active_player() -> AudioStreamPlayer:
	_ensure_players()
	return _loops[_active]


## The other loop player: the outgoing track during a crossfade.
func inactive_player() -> AudioStreamPlayer:
	_ensure_players()
	return _loops[1 - _active]


func sting_player() -> AudioStreamPlayer:
	_ensure_players()
	return _sting


func ambient_player() -> AudioStreamPlayer:
	_ensure_players()
	return _ambient


## One step of an equal-power fade: `progress` 0..1 from `from_gain` to
## `to_gain` (linear amplitudes), rising like sin and falling like cos, so a
## fade-in and a fade-out together keep constant power.
static func equal_power(progress: float, from_gain: float, to_gain: float) -> float:
	if progress >= 1.0:
		return to_gain
	if to_gain > from_gain:
		return from_gain + (to_gain - from_gain) * sin(progress * PI / 2.0)
	return to_gain + (from_gain - to_gain) * cos(progress * PI / 2.0)


## Makes `stream` loop (a track) or not (a sting): Ogg/MP3 through their
## `loop` flag, WAV through its loop mode over all its frames.
static func set_looping(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if not loop:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		elif wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			var frames := _wav_frames(wav)
			if frames > 0:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = frames
	elif stream != null and "loop" in stream:
		stream.set("loop", loop)


# --- internals -------------------------------------------------------------------

func _ensure_players() -> void:
	if not _loops.is_empty():
		return
	for i in 2:
		_loops.append(_make_player("Loop%d" % i))
	_sting = _make_player("Sting")
	_sting.finished.connect(_on_sting_finished)
	_ambient = _make_player("Ambience")


func _ensure_duck_effects() -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	if _duck_amp == null or _effect_slot(index, _duck_amp) < 0:
		_duck_amp = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(index, _duck_amp)
	if _duck_lowpass == null or _effect_slot(index, _duck_lowpass) < 0:
		_duck_lowpass = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(index, _duck_lowpass)
		AudioServer.set_bus_effect_enabled(index, AudioServer.get_bus_effect_count(index) - 1, false)


func _effect_slot(index: int, effect: AudioEffect) -> int:
	for slot in AudioServer.get_bus_effect_count(index):
		if AudioServer.get_bus_effect(index, slot) == effect:
			return slot
	return -1


func _tween_duck(to_db: float, seconds: float, release: bool = false) -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null
	if _duck_amp == null:
		return
	var span := duck_fade_seconds if seconds < 0.0 else seconds
	if span <= 0.0 or not is_inside_tree():
		_duck_amp.volume_db = to_db
		if release:
			_release_lowpass()
		return
	_duck_tween = create_tween()
	_duck_tween.set_ignore_time_scale(true)
	var from_db := _duck_amp.volume_db
	_duck_tween.tween_method(func(progress: float) -> void: _duck_amp.volume_db = lerpf(from_db, to_db, progress), 0.0, 1.0, span)
	if release:
		_duck_tween.tween_callback(_release_lowpass)


func _release_lowpass() -> void:
	var index := AudioServer.get_bus_index(bus)
	if _duck_lowpass != null and index >= 0:
		var slot := _effect_slot(index, _duck_lowpass)
		if slot >= 0:
			AudioServer.set_bus_effect_enabled(index, slot, false)


func _make_player(player_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = _bus()
	add_child(player)
	return player


func _bus() -> StringName:
	return bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"


## The crossfade: the current loop fades out and stops, and `source` (if any)
## starts silent on the other player and fades in.
func _switch_to(source: String) -> void:
	var outgoing := _loops[_active]
	if outgoing.stream != null:
		_fade(outgoing, silent_db, crossfade_seconds, _end.bind(outgoing))
	_playing = source
	_playing_gain = _wanted_gain
	var stream := _load(source, true)
	if stream == null:
		_playing = ""
		return
	_active = 1 - _active
	var incoming := _loops[_active]
	incoming.stream = stream
	incoming.bus = _bus()
	incoming.volume_db = silent_db
	incoming.stream_paused = false
	_begin(incoming)
	_fade(incoming, full_db + _playing_gain, crossfade_seconds)


## The sting is (nearly) over: the loop comes back where it paused, or the
## track asked for meanwhile comes in. Runs at the sting's tail and again,
## harmlessly, when it ends.
func _on_sting_finished() -> void:
	if not _sting_active:
		return
	_sting_active = false
	sting_ended.emit(_sting_key)
	if _wanted != _playing:
		_switch_to(_wanted)
		return
	var loop := _loops[_active]
	if _playing == "" or loop.stream == null:
		return
	loop.stream_paused = false
	if not _running(loop):
		_begin(loop)
	_fade(loop, full_db + _playing_gain, crossfade_seconds)


func _schedule_sting_tail() -> void:
	_sting_serial += 1
	var length := _sting.stream.get_length() if _sting.stream != null else 0.0
	if length <= 0.0 or not is_inside_tree():
		return
	var tail_at := maxf(length - sting_tail_seconds, length * 0.5)
	get_tree().create_timer(tail_at, true, false, true).timeout.connect(_on_sting_tail.bind(_sting_serial))


func _on_sting_tail(serial: int) -> void:
	if serial == _sting_serial:
		_on_sting_finished()


## Starts `player` (unless the node is not audible).
func _begin(player: AudioStreamPlayer) -> void:
	if audible:
		player.play()


## Whether `player` has something going: playing, or (not audible) holding a stream.
func _running(player: AudioStreamPlayer) -> bool:
	return player.playing if audible else player.stream != null


## Stops `player`; one that was never started drops its stream too.
func _end(player: AudioStreamPlayer) -> void:
	player.stop()
	if not audible:
		player.stream = null


func _pause(player: AudioStreamPlayer) -> void:
	player.stream_paused = true


## Fades `player` to `to_db` over `seconds` on an equal-power curve, replacing
## any fade it was in, then calls `then` (stop or pause it) if given.
func _fade(player: AudioStreamPlayer, to_db: float, seconds: float, then: Callable = Callable()) -> void:
	var previous: Tween = _tweens.get(player)
	if previous != null and previous.is_valid():
		previous.kill()
	_tweens.erase(player)
	if seconds <= 0.0 or not is_inside_tree():
		player.volume_db = to_db
		if then.is_valid():
			then.call()
		return
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_method(_set_fade_gain.bind(player, db_to_linear(player.volume_db), to_db), 0.0, 1.0, seconds)
	if then.is_valid():
		tween.tween_callback(then)
	_tweens[player] = tween


func _set_fade_gain(progress: float, player: AudioStreamPlayer, from_gain: float, to_db: float) -> void:
	if progress >= 1.0:
		player.volume_db = to_db
		return
	var gain := equal_power(progress, from_gain, db_to_linear(to_db))
	player.volume_db = linear_to_db(maxf(gain, db_to_linear(silent_db)))


## `source`'s stream (see resolve()), set to loop or not; null for "" or a
## source that cannot be loaded.
func _load(source: String, loop: bool) -> AudioStream:
	var stream: AudioStream = null
	if source.begins_with(TRACK_PREFIX):
		var given: Variant = _tracks.get(source.trim_prefix(TRACK_PREFIX))
		if given is AudioStream:
			stream = given
		elif given is String or given is StringName:
			stream = load_file(str(given))
	elif source != "":
		stream = load_file(source)
	if stream != null:
		set_looping(stream, loop)
	return stream


## Whether a track file is at `path` (a registered or fallback source is
## only used when this says yes). Override to ask somewhere else, e.g. a game
## that caches its asset lookups.
func file_exists(path: String) -> bool:
	if path.begins_with("res://") or path.begins_with("uid://"):
		return ResourceLoader.exists(path)
	return FileAccess.file_exists(path)


## The stream in the file at `path`, or null. res:// paths go through
## ResourceLoader (its cache keeps one live instance); others (a user:// file)
## read raw, kept weakly so a second request while it plays returns the same
## stream. Override to load tracks another way (with file_exists()).
func load_file(path: String) -> AudioStream:
	if path.begins_with("res://") or path.begins_with("uid://"):
		return load(path) as AudioStream if ResourceLoader.exists(path) else null
	var previous: WeakRef = _raw.get(path)
	var live: AudioStream = previous.get_ref() as AudioStream if previous != null else null
	if live != null:
		return live
	var made: AudioStream = null
	match path.get_extension().to_lower():
		"ogg":
			made = AudioStreamOggVorbis.load_from_file(path)
		"wav":
			made = AudioStreamWAV.load_from_file(path)
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = FileAccess.get_file_as_bytes(path)
			made = mp3
	if made != null:
		_raw[path] = weakref(made)
	return made


func _source_exists(source: Variant) -> bool:
	if source is AudioStream:
		return true
	if source is String or source is StringName:
		return file_exists(str(source))
	return false


static func _wav_frames(wav: AudioStreamWAV) -> int:
	var bytes := 0
	match wav.format:
		AudioStreamWAV.FORMAT_8_BITS:
			bytes = 1
		AudioStreamWAV.FORMAT_16_BITS:
			bytes = 2
		_:
			return 0
	if wav.stereo:
		bytes *= 2
	return int(float(wav.data.size()) / float(bytes))
