class_name WimiHoldButton
extends Button
## A button confirmed by holding it - the mouse, Enter / Space or a pad's A -
## for `hold_seconds` (delete a save, quit a match). A bar along its foot
## fills while held; letting go, leaving the button or hiding it starts it
## afresh. Only `confirmed` means "do it": the ordinary pressed signal does
## not.

## Held long enough.
signal confirmed

## How long it must be held.
@export var hold_seconds: float = 1.5
## The fill bar's height along the foot.
@export var bar_height: float = 4.0

## The bar showing the hold (theme type ProgressBar).
var bar: ProgressBar = null
var _holding: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	bar = ProgressBar.new()
	bar.name = "HoldProgress"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = hold_seconds
	bar.custom_minimum_size = Vector2.ZERO
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 4.0
	bar.offset_right = -4.0
	bar.offset_top = -bar_height - 1.0
	bar.offset_bottom = -1.0
	add_child(bar, false, INTERNAL_MODE_BACK)
	button_down.connect(_start_hold)
	button_up.connect(cancel_hold)
	focus_exited.connect(cancel_hold)
	mouse_exited.connect(cancel_hold)
	visibility_changed.connect(cancel_hold)
	get_window().focus_exited.connect(cancel_hold)


## How far the hold has got, 0 to 1.
func progress() -> float:
	return clampf(_elapsed / maxf(hold_seconds, 0.001), 0.0, 1.0)


## Forgets a partial hold.
func cancel_hold() -> void:
	_holding = false
	_elapsed = 0.0
	if bar != null:
		bar.value = 0.0


func _start_hold() -> void:
	if _holding:
		return
	_elapsed = 0.0
	_holding = true


func _process(delta: float) -> void:
	if not _holding:
		return
	if disabled or not is_visible_in_tree() or not is_pressed():
		cancel_hold()
		return
	_elapsed = minf(_elapsed + delta, hold_seconds)
	bar.value = _elapsed
	if _elapsed >= hold_seconds:
		_holding = false
		confirmed.emit()
