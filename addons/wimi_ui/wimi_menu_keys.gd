class_name WimiMenuKeys
extends RefCounted
## The menu buttons that are not ui_* actions, read off the raw event by a
## menu's own _input / _unhandled_input - clear a binding, turn a page, jump
## to the launch button - and which kind of device the player is on, for the
## hints a footer shows ("Enter select · Esc back" / "A select · B back").
##
##   func _unhandled_input(event: InputEvent) -> void:
##       var step := WimiMenuKeys.page_step(event)
##       if step != 0:
##           _show_category(_category + step)
##           get_viewport().set_input_as_handled()
##
## Which pad buttons and keys do which job is in `pad_buttons` and
## `page_keys`, static so a game can change them once at boot. All static.

## Kinds of device, for hints.
enum Kind { NONE, KEYBOARD, MOUSE, PAD }

## The pad buttons of each job.
static var pad_buttons: Dictionary = {
	"page_prev": [JOY_BUTTON_LEFT_SHOULDER],
	"page_next": [JOY_BUTTON_RIGHT_SHOULDER],
	"launch": [JOY_BUTTON_START],
	"secondary": [JOY_BUTTON_X],
}
## Keys that turn pages: keycode -> -1 / +1. Letters only count while no text
## is being typed.
static var page_keys: Dictionary = {KEY_PAGEUP: -1, KEY_PAGEDOWN: 1, KEY_Q: -1, KEY_E: 1}
## Keys that clear (a binding, a slot) while no text is being typed.
static var secondary_keys: Array = [KEY_DELETE, KEY_BACKSPACE]

## What each device calls the buttons of a job, for hints; "" when it has
## none. The mouse reads the keyboard's.
const BUTTON_NAMES := {
	Kind.KEYBOARD: {"select": "Enter", "back": "Esc", "page": "PgUp / PgDn", "secondary": "Del", "launch": "", "scroll": ""},
	Kind.PAD: {"select": "A", "back": "B", "page": "LB / RB", "secondary": "X", "launch": "Start", "scroll": "Right stick"},
}
## The verb each job's hint uses; "job:verb" in a jobs list overrides it.
const VERBS := {"select": "select", "back": "back", "launch": "launch", "page": "page", "secondary": "clear", "scroll": "scroll"}


## Clear: Delete or Backspace while no text is typed, or the pad's X.
static func is_secondary(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null:
		return key.pressed and not key.echo and secondary_keys.has(key.keycode) and not _typing()
	return pad_job(event) == "secondary"


## The previous (-1) or next (+1) page or category, 0 for anything else:
## PgUp / PgDn, Q / E while no text is typed, the pad's LB / RB.
static func page_step(event: InputEvent) -> int:
	var key := event as InputEventKey
	if key != null:
		if not key.pressed or key.echo or not page_keys.has(key.keycode):
			return 0
		if key.keycode >= KEY_A and key.keycode <= KEY_Z and _typing():
			return 0
		return int(page_keys[key.keycode])
	match pad_job(event):
		"page_prev":
			return -1
		"page_next":
			return 1
	return 0


## Jump to the screen's launch button: the pad's Start.
static func is_launch(event: InputEvent) -> bool:
	return pad_job(event) == "launch"


## The job ("page_prev", "launch"...) of a pressed joypad button, else "".
static func pad_job(event: InputEvent) -> String:
	var button := event as InputEventJoypadButton
	if button == null or not button.pressed:
		return ""
	for job: String in pad_buttons:
		if (pad_buttons[job] as Array).has(int(button.button_index)):
			return job
	return ""


## Which kind of device sent `event`, or Kind.NONE when it says nothing about
## that: mouse motion, a release, a stick resting near its middle.
static func device_kind(event: InputEvent) -> Kind:
	if event is InputEventKey:
		return Kind.KEYBOARD if (event as InputEventKey).pressed else Kind.NONE
	if event is InputEventMouseButton:
		return Kind.MOUSE if (event as InputEventMouseButton).pressed else Kind.NONE
	if event is InputEventJoypadButton:
		return Kind.PAD if (event as InputEventJoypadButton).pressed else Kind.NONE
	if event is InputEventJoypadMotion:
		return Kind.PAD if absf((event as InputEventJoypadMotion).axis_value) >= 0.5 else Kind.NONE
	return Kind.NONE


## The words for `job` on a device of `kind` (translated); "" when it has none.
static func button_name(kind: Kind, job: String) -> String:
	var names: Dictionary = BUTTON_NAMES.get(Kind.PAD if kind == Kind.PAD else Kind.KEYBOARD)
	var words := String(names.get(job, ""))
	return String(TranslationServer.translate(words)) if not words.is_empty() else ""


## The hint line for device `kind` and `jobs` ("select", "back", "launch",
## "page", "secondary", "scroll", each optionally "job:verb"): "Enter select ·
## Esc back", "A select · B back · Start: launch". Jobs the device has no
## button for are left out. Translated.
static func hint_text(kind: Kind, jobs: PackedStringArray) -> String:
	var parts := PackedStringArray()
	for entry in jobs:
		var job := entry.get_slice(":", 0)
		var verb: String = entry.get_slice(":", 1) if entry.contains(":") else String(VERBS.get(job, job))
		verb = String(TranslationServer.translate(verb))
		var button := button_name(kind, job)
		if button.is_empty():
			continue
		parts.append("%s %s" % [button, verb] if job in ["select", "back"] else "%s: %s" % [button, verb])
	return " · ".join(parts)


## Whether text is being typed in `viewport` (a LineEdit editing, a TextEdit
## focused), when letters must not be menu keys.
static func is_typing(viewport: Viewport) -> bool:
	if viewport == null:
		return false
	var owner := viewport.gui_get_focus_owner()
	if owner is LineEdit:
		return (owner as LineEdit).is_editing()
	return owner is TextEdit


static func _typing() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and is_typing(tree.root)
