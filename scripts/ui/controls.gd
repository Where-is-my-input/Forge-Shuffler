extends Node
## The autoload "Controls": what the keys and the pad's buttons do, and which device
## leads. The last one used does: the mouse, by moving or clicking; the keyboard, by a key
## that moves or confirms; a pad, by a button or a stick.
##
## While the mouse leads, no focus ring and no prompt shows. While the keys or a pad
## lead, the pointer is hidden and what lies under it is neither pointed at nor clicked,
## so a mouse at rest changes nothing: moving it, or a click, takes over again.
##
## A press only does something to what can be seen to be chosen. The first one after the
## mouse, with nothing chosen on screen, just shows where the focus is.

## The device that leads is another one.
signal deviceChanged

## Pauses the battle or the forge, and goes on.
const PAUSE: StringName = &"Pause_Exit"
## In the forge: straight to its Continue button.
const TO_CONTINUE: StringName = &"To_Continue"
## The keys that move or confirm. Any other key (Esc, or one Windows takes) leaves the
## mouse in the lead: Esc has always gone with the mouse.
const MOVES: Array[StringName] = [&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_accept",
		&"ui_focus_next", &"ui_focus_prev", TO_CONTINUE]
## The letters that move like the arrows (Godot's own ui_ actions have the arrows, the
## d-pad and the left stick).
const LETTERS: Dictionary[StringName, Key] = {
	&"ui_left": KEY_A, &"ui_right": KEY_D, &"ui_up": KEY_W, &"ui_down": KEY_S,
}
const STEPS: Dictionary[Vector2i, StringName] = {
	Vector2i.LEFT: &"ui_left", Vector2i.RIGHT: &"ui_right", Vector2i.UP: &"ui_up", Vector2i.DOWN: &"ui_down",
}
## Over everything: what is under it can't be pointed at.
const SHIELD_LAYER: int = 120

## The device that leads: MOUSE, KEYBOARD or PAD.
var kind: WimiMenuKeys.Kind = WimiMenuKeys.Kind.MOUSE
## Shows the focused control's hover text beside it.
var tip: WimiFocusTip = WimiFocusTip.new()

## Tells a pad or the mouse in use from a stick's drift and a nudged desk. Its `pad` is
## true here for the keyboard too: everything that isn't the mouse.
var _device: WimiInputDevice = WimiInputDevice.new()
## Repeats a direction held on a pad, as a held key repeats.
var _held: WimiPadStepper = WimiPadStepper.new(_device)
var _shield: Control = Control.new()
var _clock: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	WimiInputActions.register({
		PAUSE: [KEY_ESCAPE, WimiInputEvents.pad_button(JOY_BUTTON_START)],
		TO_CONTINUE: [KEY_C, WimiInputEvents.pad_button(JOY_BUTTON_Y)],
	})
	WimiFocus.ensure_pad_actions()
	for action: StringName in LETTERS:
		InputMap.action_add_event(action, WimiInputEvents.key(LETTERS[action]))
	var over: CanvasLayer = CanvasLayer.new()
	over.layer = SHIELD_LAYER
	_shield.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shield.visible = false
	over.add_child(_shield)
	add_child(over)
	add_child(tip)
	# As far as Godot's ui_ actions ask: a stick leads when it moves the focus.
	_device.stick_noise = 0.5
	# Before any node's own input: whoever answers a press knows the device already.
	get_window().window_input.connect(noteInput)


func _process(_delta: float) -> void:
	# In real time: menus are walked with the battle's clock stopped.
	var now: int = Time.get_ticks_msec()
	var again: Vector2i = _held.tick((now - _clock) / 1000.0)
	_clock = now
	if again != Vector2i.ZERO && keysLead():
		var step: InputEventAction = InputEventAction.new()
		step.action = STEPS[again]
		step.pressed = true
		get_viewport().push_input(step)


## The keyboard or a pad leads, not the mouse.
func keysLead() -> bool:
	return kind != WimiMenuKeys.Kind.MOUSE


## Gives `control` the focus, its ring drawn only if the keys or a pad lead.
func focus(control: Control) -> void:
	control.grab_focus(!keysLead())


## Focus for a page of buttons: the arrows go where the eye does, and the first press
## after the mouse only shows the ring. With `wired` off, the page says which `controls`
## it has and links them itself.
func addFocus(page: Control, wired: bool = true) -> WimiFocus:
	var page_focus: WimiFocus = WimiFocus.new()
	page_focus.root = page
	page_focus.auto_wire = wired
	page_focus.grab_focus = wired
	page_focus.shoulder_buttons = false
	page_focus.shows_focus = keysLead
	page.add_child(page_focus)
	return page_focus


## Every event of the window, before any node gets it.
func noteInput(event: InputEvent) -> void:
	# Held from now on: a slow frame before the press is no part of it.
	if _held.feed(event) != Vector2i.ZERO:
		_clock = Time.get_ticks_msec()
	var key: InputEventKey = event as InputEventKey
	if key != null:
		if isMove(key):
			use(WimiMenuKeys.Kind.KEYBOARD)
		return
	match _device.kind_of(event):
		WimiInputDevice.Kind.PAD:
			if !_device.window_focused():
				return
			var from_mouse: bool = !keysLead()
			use(WimiMenuKeys.Kind.PAD)
			# Start or B moves nothing, so nothing else would show where the focus is.
			if from_mouse && event is InputEventJoypadButton && !isMove(event):
				showFocus()
		WimiInputDevice.Kind.KEYS:
			_device.note(event)
			if !_device.pad:
				use(WimiMenuKeys.Kind.MOUSE)


## Whether `event` is a press that moves or confirms, and nothing else (Alt+Enter isn't).
func isMove(event: InputEvent) -> bool:
	for action: StringName in MOVES:
		if event.is_action_pressed(action, false, true):
			return true
	return false


## `device` leads from now on.
func use(device: WimiMenuKeys.Kind) -> void:
	if device == kind:
		return
	var mouse_led: bool = !keysLead()
	kind = device
	_device.use_pad(keysLead())
	_device.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if keysLead() else Input.MOUSE_MODE_VISIBLE)
	_shield.visible = keysLead()
	if mouse_led:
		leavePointer.call_deferred()
	elif !keysLead():
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.grab_focus(true)
	deviceChanged.emit()


## Something is over what the pointer pointed at (the shield, a panel): Godot sees that, and
## takes a hover tip away, when the mouse moves. This moves it, by nothing.
func leavePointer() -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = get_viewport().get_mouse_position()
	motion.global_position = motion.position
	get_viewport().push_input(motion, true)


func showFocus() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.grab_focus()


## The line that says what the buttons do on the device that leads: "A play · Start:
## pause"; "" for the mouse. Besides WimiMenuKeys' jobs ("select:play", "back:close")
## there are "pause", "continue" and "scroll". `between` goes between two of them.
func prompt(jobs: PackedStringArray, between: String = " · ") -> String:
	if !keysLead():
		return ""
	var pad: bool = kind == WimiMenuKeys.Kind.PAD
	var parts: PackedStringArray = PackedStringArray()
	for job: String in jobs:
		match job:
			"pause":
				parts.append(tr("Start: pause") if pad else tr("Esc: pause"))
			"scroll":
				parts.append(tr("D-pad: scroll") if pad else tr("Up / Down: scroll"))
			"continue":
				parts.append(tr("Y: go to Continue") if pad else tr("C: go to Continue"))
			_:
				parts.append(WimiMenuKeys.hint_text(kind, PackedStringArray([job])))
	return between.join(parts)
