class_name WimiMusicLayers
extends RefCounted
## Music that grows with the action: several loops of exactly the same length
## (a calm bed, drums, a lead) played as one track, each one coming in over the
## last as `intensity` rises and leaving as it falls. They are sub-streams of one
## AudioStreamSynchronized, so they never drift apart and any player plays them,
## WimiMusic included (crossfades, ducking and stings work as with any track):
##
##   var layers := WimiMusicLayers.new([calm, drums], [-12.0, -9.0])
##   music.register_track("battle", layers.stream)
##   music.play_track("battle")
##   ...
##   layers.intensity = 1.0 if fighting else 0.0
##   layers.advance(delta)       # every frame: levels ease towards it
##
## The first layer always sounds. The others share 0..1 between them in order:
## with two more, the second is all in at 0.5 and the third at 1.

## A layer that is out, dB (Godot's own silence).
const SILENT_DB := -80.0

## What to play.
var stream := AudioStreamSynchronized.new()
## What the music should be at, 0 (the first layer alone) to 1 (all of them).
var intensity: float = 0.0
## Seconds from nothing to everything, and back: in with the action, out well after it.
var rise_seconds: float = 2.0
var fall_seconds: float = 6.0

var _levels: PackedFloat32Array = PackedFloat32Array()
var _now: float = 0.0


## `layers`: looping AudioStreams of one length, the bed first. `levels_db`: each one's
## level when it is all in (0 for those not given).
func _init(layers: Array[AudioStream], levels_db: Array[float] = []) -> void:
	stream.stream_count = layers.size()
	for i in layers.size():
		_levels.append(levels_db[i] if i < levels_db.size() else 0.0)
		stream.set_sync_stream(i, layers[i])
	_apply()


## Eases the layers towards `intensity`; call it every frame.
func advance(delta: float) -> void:
	var to := clampf(intensity, 0.0, 1.0)
	if is_equal_approx(_now, to):
		return
	var seconds := rise_seconds if to > _now else fall_seconds
	_now = move_toward(_now, to, delta / seconds) if seconds > 0.0 else to
	_apply()


## There at once, with no easing: a match that starts, a test.
func snap(value: float) -> void:
	intensity = clampf(value, 0.0, 1.0)
	_now = intensity
	_apply()


## Where the easing is now, 0..1.
func current() -> float:
	return _now


## How much of layer `index` is in, as a linear gain 0..1 (its level not counted).
func share_of(index: int) -> float:
	if index <= 0:
		return 1.0
	var steps := maxi(_levels.size() - 1, 1)
	return sin(clampf(_now * steps - (index - 1), 0.0, 1.0) * PI * 0.5)


func _apply() -> void:
	for i in _levels.size():
		var share := share_of(i)
		stream.set_sync_stream_volume(i, SILENT_DB if share <= 0.0001 else maxf(_levels[i] + linear_to_db(share), SILENT_DB))
