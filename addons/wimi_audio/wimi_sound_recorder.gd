class_name WimiSoundRecorder
extends Node
## Records what a running game sounds like, speakers or not (it works --headless): all
## that reaches a bus, in real time, with how loud each stretch of it was, which moments
## were the loudest and what had just begun there. For a tool that plays the game by
## itself and leaves a WAV to listen to.
##
##   var recorder := WimiSoundRecorder.new()
##   root.add_child(recorder)
##   recorder.start()
##   sfx.played.connect(func(event: StringName, _player: Node) -> void: recorder.note(event))
##   await create_timer(60.0).timeout
##   recorder.stop()
##   recorder.save_wav("build/match.wav")
##   for moment in recorder.loudest(5):
##       print("%.1f dB at %.1f s: %s" % [moment["peak_db"], moment["at"], ", ".join(moment["notes"])])
##
## A minute at 44.1 kHz is 21 MB of memory and as a 16-bit WAV 10 MB.

## Seconds the engine keeps between two frames: a longer hitch than this loses sound
## (lost_frames()).
@export var buffer_seconds: float = 4.0

## What was heard, a left and a right sample each, `mix_rate` a second.
var samples: PackedVector2Array = PackedVector2Array()
var mix_rate: float = 44100.0
## [seconds, text] of every note().
var notes: Array[Array] = []

var _bus: StringName = &""
var _capture: AudioEffectCapture = null
var _lost: int = 0


## Starts anew, on `bus`: after its other effects, so a limiter there is heard too.
## Returns whether there is such a bus.
func start(bus: StringName = &"Master") -> bool:
	stop()
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		push_error("WimiSoundRecorder: no bus called %s" % bus)
		return false
	samples.clear()
	notes.clear()
	_lost = 0
	mix_rate = AudioServer.get_mix_rate()
	_bus = bus
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = buffer_seconds
	AudioServer.add_bus_effect(index, _capture)
	return true


## Ends it; what was recorded stays.
func stop() -> void:
	if _capture == null:
		return
	_take()
	_lost = _capture.get_discarded_frames()
	# The bus may be gone, or have other effects by now.
	var index := AudioServer.get_bus_index(_bus)
	if index >= 0:
		for i in range(AudioServer.get_bus_effect_count(index) - 1, -1, -1):
			if AudioServer.get_bus_effect(index, i) == _capture:
				AudioServer.remove_bus_effect(index, i)
	_capture = null


func is_recording() -> bool:
	return _capture != null


## Seconds recorded so far.
func seconds() -> float:
	_take()
	return samples.size() / mix_rate


## Something began now: loudest() says it beside the moment.
func note(what: Variant) -> void:
	notes.append([seconds(), str(what)])


## Frames of sound lost because the game hung for longer than buffer_seconds.
func lost_frames() -> int:
	return _capture.get_discarded_frames() if _capture != null else _lost


## {"rms_db", "peak_db"} from second `from` to `to` (the end when below 0), both ears.
func level(from: float = 0.0, to: float = -1.0) -> Dictionary:
	_take()
	var first := clampi(int(from * mix_rate), 0, samples.size())
	var last := samples.size() if to < 0.0 else clampi(int(to * mix_rate), first, samples.size())
	var total := 0.0
	var high := 0.0
	for i in range(first, last):
		total += samples[i].length_squared() * 0.5
		high = maxf(high, maxf(absf(samples[i].x), absf(samples[i].y)))
	return {"rms_db": linear_to_db(maxf(sqrt(total / maxi(last - first, 1)), 0.000001)), "peak_db": linear_to_db(maxf(high, 0.000001))}


## The `count` loudest moments, the loudest first, `apart` seconds apart about: {"at"
## (seconds), "peak_db", "notes" (what began in the `before` seconds up to it)}.
func loudest(count: int = 5, apart: float = 0.5, before: float = 0.8) -> Array[Dictionary]:
	_take()
	var out: Array[Dictionary] = []
	var step := maxi(1, int(mix_rate * apart))
	for from in range(0, samples.size(), step):
		var high := 0.0
		var at := from
		for i in range(from, mini(from + step, samples.size())):
			var one := maxf(absf(samples[i].x), absf(samples[i].y))
			if one > high:
				high = one
				at = i
		out.append({"at": at / mix_rate, "peak_db": linear_to_db(maxf(high, 0.000001))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["peak_db"]) > float(b["peak_db"]))
	out = out.slice(0, count)
	for moment in out:
		var near := PackedStringArray()
		for one in notes:
			# A note is as late as the frame it was made in.
			if float(one[0]) > float(moment["at"]) - before and float(one[0]) < float(moment["at"]) + 0.1:
				near.append(one[1])
		moment["notes"] = near
	return out


## What was recorded as a 16-bit stereo sound.
func to_wav() -> AudioStreamWAV:
	_take()
	var both := PackedFloat32Array()
	both.resize(samples.size() * 2)
	for i in samples.size():
		both[i * 2] = samples[i].x
		both[i * 2 + 1] = samples[i].y
	return WimiSynth.to_wav(both, int(mix_rate), false, true)


## Writes it to `path`, whose folder is made.
func save_wav(path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	return to_wav().save_to_wav(path)


func _process(_delta: float) -> void:
	_take()


func _exit_tree() -> void:
	stop()


func _take() -> void:
	if _capture != null:
		samples.append_array(_capture.get_buffer(_capture.get_frames_available()))
