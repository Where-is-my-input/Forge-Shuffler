class_name WimiInputBuffer
extends Node
## Buffered action input for action games: a press counts for `press_buffer`
## seconds after it happened (so a jump pressed a little before landing still
## jumps), a release for `release_buffer` seconds. Each frame it reads the
## InputMap actions in `actions` plus a movement direction.
##
##   if buffer.pressed(&"jump") and is_on_floor():
##       velocity.y = JUMP
##       buffer.consume(&"jump")        # the press is used up
##   if buffer.released(&"jump") and velocity.y < 0.0:
##       velocity.y *= 0.5              # variable jump height
##
## Feed it by hand for replays, bots or tests: set `read_input` false and
## call poll(delta, {action: held}) yourself each frame.

## Actions to track.
@export var actions: Array[StringName] = [&"ui_accept", &"ui_cancel"]
## Seconds a press stays valid.
@export var press_buffer := 0.15
## Seconds a release stays valid.
@export var release_buffer := 0.1
## Treat a held action as a fresh press every frame (debug / accessibility).
@export var held_counts_as_press := false
## Axis actions for `direction`.
@export var left_action := &"ui_left"
@export var right_action := &"ui_right"
@export var up_action := &"ui_up"
@export var down_action := &"ui_down"
## Read the InputMap in _physics_process (false: poll() is called by hand).
@export var read_input := true

## Movement direction from the axis actions (not normalised).
var direction := Vector2.ZERO

var _clock := 0.0
var _held: Dictionary = {}
var _pressed_at: Dictionary = {}
var _released_at: Dictionary = {}


func _physics_process(delta: float) -> void:
	if not read_input:
		return
	direction = Vector2(Input.get_axis(left_action, right_action), Input.get_axis(up_action, down_action))
	var states := {}
	for action in actions:
		if InputMap.has_action(action):
			states[action] = Input.is_action_pressed(action)
	poll(delta, states, true)


## Advances the clock by `delta` and takes each action's held state from
## `states` ({action: bool}). With `use_engine_edges`, presses and releases
## that started and ended between two polls are caught via Input as well.
func poll(delta: float, states: Dictionary, use_engine_edges: bool = false) -> void:
	_clock += delta
	for action: StringName in states:
		var held := bool(states[action])
		var was_held := bool(_held.get(action, false))
		var just_pressed := held and not was_held
		var just_released := was_held and not held
		if use_engine_edges:
			just_pressed = just_pressed or Input.is_action_just_pressed(action)
			just_released = just_released or Input.is_action_just_released(action)
		if just_pressed or (held and held_counts_as_press):
			_pressed_at[action] = _clock
		if just_released:
			_released_at[action] = _clock
		_held[action] = held


## Whether `action` was pressed within the last `press_buffer` seconds and
## not consumed since.
func pressed(action: StringName) -> bool:
	return _pressed_at.has(action) and _clock - float(_pressed_at[action]) <= press_buffer


## Whether `action` was released within the last `release_buffer` seconds and
## not consumed since.
func released(action: StringName) -> bool:
	return _released_at.has(action) and _clock - float(_released_at[action]) <= release_buffer


## Whether `action` is held right now.
func held(action: StringName) -> bool:
	return bool(_held.get(action, false))


## Uses up a buffered press and release of `action` (after acting on it).
func consume(action: StringName) -> void:
	_pressed_at.erase(action)
	_released_at.erase(action)


## Forgets every buffered press and release.
func clear() -> void:
	_pressed_at.clear()
	_released_at.clear()
