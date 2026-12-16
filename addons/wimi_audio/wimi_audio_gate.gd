class_name WimiAudioGate
extends Node
## Holds a game's sound back - and brings it in again - without touching the
## volumes the player chose: behind a loading screen, while a world is built
## or a cutscene holds, under a pause menu.
##
##   gate.silence()          # the game's buses muted at once
##   gate.silence(0.3)       # ...or faded out first
##   gate.restore()          # faded back in over fade_seconds
##
## Only the AudioServer's own mute and volume are used, and what each bus had
## is kept and put back exactly: a bus the player had muted stays muted, and
## the player's settings are never written. Which buses: gated_buses when set,
## else every bus not in kept_buses (by default the menu's own: Master, Music
## and UI keep sounding).
##
## Silencing again while it is on its way back goes quiet again from there;
## the volumes it comes back to are still the ones from before the first call.
## However this node goes, the buses go back to what they were.
##
## Change a bus volume while silenced through set_saved_volume_db(), or the
## restore puts the old one back.

signal restored

## Buses gated; empty: every bus not in kept_buses.
@export var gated_buses: PackedStringArray = PackedStringArray()
## Buses left alone when gated_buses is empty.
@export var kept_buses: PackedStringArray = PackedStringArray(["Master", "Music", "UI"])
## How long restore() takes by default, seconds.
@export var fade_seconds: float = 0.5
## A frame this long or longer moves a fade on by this much only, so a stall
## (a world's first busy frames) does not skip the fade.
@export var max_step_seconds: float = 0.05

## Quietest a fade reaches before muting, as a linear gain (-80 dB).
const FLOOR_LINEAR := 0.0001

## Bus name -> [volume_db, mute] as they were before the first silence().
var _saved: Dictionary = {}
## 0 (silent) .. 1 (as saved); heard as its square.
var _level: float = 1.0
## -1 fading out, 1 fading in, 0 still.
var _direction: int = 0
var _fade_length: float = 0.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(_direction != 0)


## Whether the gated buses are held back (fading in or out included).
func is_silenced() -> bool:
	return not _saved.is_empty()


## Whether a fade is under way.
func is_fading() -> bool:
	return _direction != 0


## How much of their own volume the gated buses have, 0..1 (1 when never held).
func gain() -> float:
	if _saved.is_empty():
		return 1.0
	return _level * _level


## The buses this gate holds back right now.
func target_buses() -> PackedStringArray:
	var out := PackedStringArray()
	if not gated_buses.is_empty():
		for bus in gated_buses:
			if AudioServer.get_bus_index(bus) >= 0:
				out.append(bus)
		return out
	for i in AudioServer.bus_count:
		var bus := String(AudioServer.get_bus_name(i))
		if not kept_buses.has(bus):
			out.append(bus)
	return out


## Holds the gated buses back: muted at once, or faded out over `fade` seconds
## first.
func silence(fade: float = 0.0) -> void:
	for bus in target_buses():
		if not _saved.has(bus):
			var index := AudioServer.get_bus_index(bus)
			_saved[bus] = [AudioServer.get_bus_volume_db(index), AudioServer.is_bus_mute(index)]
	if fade <= 0.0 or _level <= 0.0:
		_level = 0.0
		_stop_fading()
		_mute_all()
		return
	_fade_length = fade
	_direction = -1
	set_process(true)


## Brings the buses back over `fade` seconds (-1: fade_seconds; 0 or less: at
## once), each to the volume and mute it had. Does nothing if not silenced.
func restore(fade: float = -1.0) -> void:
	if _saved.is_empty():
		return
	var seconds := fade_seconds if fade < 0.0 else fade
	if seconds <= 0.0:
		_finish()
		return
	_fade_length = seconds
	_direction = 1
	_apply_gain()
	set_process(true)


## The volume `bus` returns to on restore (the player moved its slider while
## the game was held back).
func set_saved_volume_db(bus: String, volume_db: float) -> void:
	if _saved.has(bus):
		(_saved[bus] as Array)[0] = volume_db
	else:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_volume_db(index, volume_db)


func _process(delta: float) -> void:
	if _direction == 0:
		set_process(false)
		return
	_level = clampf(_level + _direction * minf(delta, max_step_seconds) / maxf(_fade_length, 0.001), 0.0, 1.0)
	if _direction > 0 and _level >= 1.0:
		_finish()
	elif _direction < 0 and _level <= 0.0:
		_stop_fading()
		_mute_all()
	else:
		_apply_gain()


func _stop_fading() -> void:
	_direction = 0
	set_process(false)


## The saved buses at gain() of their own volume, unmuted (a bus muted before
## stays so).
func _apply_gain() -> void:
	var linear := maxf(_level * _level, FLOOR_LINEAR)
	for bus: String in _saved:
		var index := AudioServer.get_bus_index(bus)
		var before: Array = _saved[bus]
		if index < 0 or bool(before[1]):
			continue
		AudioServer.set_bus_volume_db(index, float(before[0]) + linear_to_db(linear))
		AudioServer.set_bus_mute(index, false)


func _mute_all() -> void:
	for bus: String in _saved:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_mute(index, true)


## Every saved bus back exactly as it was.
func _finish() -> void:
	for bus: String in _saved:
		var index := AudioServer.get_bus_index(bus)
		if index < 0:
			continue
		var before: Array = _saved[bus]
		AudioServer.set_bus_volume_db(index, float(before[0]))
		AudioServer.set_bus_mute(index, bool(before[1]))
	_saved.clear()
	_level = 1.0
	_stop_fading()
	restored.emit()


func _exit_tree() -> void:
	if not _saved.is_empty():
		_finish()
