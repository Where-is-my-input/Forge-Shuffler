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


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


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
	var seen: Dictionary = {}
	var candidate := key
	while candidate != "" and not seen.has(candidate):
		seen[candidate] = true
		if _tracks.has(candidate) and _source_exists(_tracks[candidate]):
			return TRACK_PREFIX + candidate
		if music_dir != "" and _file_exists(path_for(candidate)):
			return path_for(candidate)
		candidate = str(fallbacks.get(candidate, ""))
	return ""


## Crossfades to `key`'s track ("" fades to silence); the same source keeps
## playing undisturbed.
func play_track(key: String) -> void:
	_ensure_players()
	_track = key
	var source := resolve(key)
	if source == _wanted:
		return
	_wanted = source
	track_changed.emit(key)
	if not _sting_active:
		_switch_to(source)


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
	_sting.play()
	_sting_key = key
	_schedule_sting_tail()
	sting_started.emit(key)
	if _sting_active:
		return true
	_sting_active = true
	var loop := _loops[_active]
	if loop.playing:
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
		if _ambient.playing:
			_fade(_ambient, silent_db, crossfade_seconds, _ambient.stop)
		return
	_ambient.stream = _load(source, true)
	_ambient.bus = _bus()
	_ambient.volume_db = silent_db
	_ambient.play()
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
		_fade(outgoing, silent_db, crossfade_seconds, outgoing.stop)
	_playing = source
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
	incoming.play()
	_fade(incoming, full_db, crossfade_seconds)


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
	if not loop.playing:
		loop.play()
	_fade(loop, full_db, crossfade_seconds)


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
			stream = _load_path(str(given))
	elif source != "":
		stream = _load_path(source)
	if stream != null:
		set_looping(stream, loop)
	return stream


## res:// paths through ResourceLoader (its cache keeps one live instance);
## others (a user:// file) read raw, kept weakly so a second request while it
## plays returns the same stream.
func _load_path(path: String) -> AudioStream:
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
		return _file_exists(str(source))
	return false


static func _file_exists(path: String) -> bool:
	if path.begins_with("res://") or path.begins_with("uid://"):
		return ResourceLoader.exists(path)
	return FileAccess.file_exists(path)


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
