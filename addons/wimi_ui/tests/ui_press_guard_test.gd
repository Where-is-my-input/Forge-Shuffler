extends "res://addons/wimi_ui/tests/_ui_case.gd"
## WimiPressGuard: a panel that comes up during play takes no press for its
## first moment, nor one that began before, and leaves its buttons as they were.

var _picked: Array[String] = []


func before_each() -> void:
	super()
	_picked.clear()
	Input.action_release(&"ui_accept")


## A hidden end screen with "Again", "Menu" and a "Locked" button the game disabled.
func _panel(wait: float, with_guard: bool = true) -> Dictionary:
	var root := page()
	var panel := put(root, Control.new(), Rect2(0, 0, 600, 400)) as Control
	panel.hide()
	var buttons: Array[Button] = []
	for i in 3:
		var button := Button.new()
		button.text = ["Again", "Menu", "Locked"][i]
		button.pressed.connect(func() -> void: _picked.append(button.text))
		put(panel, button, Rect2(20, 20 + i * 60, 200, 40))
		buttons.append(button)
	buttons[2].disabled = true
	var focus := WimiFocus.new()
	panel.add_child(focus)
	var guard: WimiPressGuard = null
	if with_guard:
		guard = WimiPressGuard.new()
		guard.wait = wait
		guard.focus = focus
		panel.add_child(guard)
	await frames(2)
	return {"panel": panel, "buttons": buttons, "guard": guard}


func test_a_press_in_the_first_moment_picks_nothing() -> void:
	# The bug it is for: without it, the jump under way is taken by the first button.
	var bare := await _panel(0.0, false)
	(bare["panel"] as Control).show()
	await frames(3)
	await press(&"ui_accept")
	check_eq(_picked, ["Again"] as Array[String], "an unguarded panel takes the press")
	(bare["panel"] as Control).hide()
	_picked.clear()

	var made := await _panel(0.6)
	var panel: Control = made["panel"]
	var guard: WimiPressGuard = made["guard"]
	var buttons: Array[Button] = made["buttons"]
	check(not guard.is_holding(), "nothing to hold while the panel is hidden")
	var releases: Array[int] = [0]
	guard.released.connect(func() -> void: releases[0] += 1)
	panel.show()
	check(guard.is_holding() and buttons.all(func(b: Button) -> bool: return b.disabled), "shown: every button waits, dimmed")
	var tries := 0
	while guard.is_holding() and tries < 3:
		await press(&"ui_accept")
		await pad(JOY_BUTTON_A)
		await click(buttons[0].get_global_rect().get_center())
		tries += 1
	check(tries >= 1, "pressed meanwhile")
	check_eq(_picked, [] as Array[String], "keys, pad and mouse picked nothing")
	check(await wait_until(func() -> bool: return not guard.is_holding(), 3.0), "then it lets go")
	check_eq(releases[0], 1, "and says so, once")
	check_eq(buttons.map(func(b: Button) -> bool: return b.disabled), [false, false, true], "the one the game had disabled stays so")
	await frames(3)
	check(buttons[0].has_focus(), "the first button has the focus")
	await press(&"ui_accept")
	check_eq(_picked, ["Again"] as Array[String], "and a new press counts")


func test_a_press_held_since_before_never_counts() -> void:
	var made := await _panel(0.05)
	var guard: WimiPressGuard = made["guard"]
	Input.action_press(&"ui_accept")
	(made["panel"] as Control).show()
	await wait_until(func() -> bool: return false, 0.25)
	check(guard.is_holding(), "past its time, but accept is still held")
	Input.action_release(&"ui_accept")
	check(await wait_until(func() -> bool: return not guard.is_holding(), 2.0), "let go: the buttons work")
	check_eq(_picked, [] as Array[String], "and the held press picked nothing")


func test_it_holds_again_each_time_and_with_the_game_stopped() -> void:
	var made := await _panel(0.05)
	var panel: Control = made["panel"]
	var guard: WimiPressGuard = made["guard"]
	var buttons: Array[Button] = made["buttons"]
	tree.paused = true
	Engine.time_scale = 0.0
	panel.show()
	var let_go := await wait_until(func() -> bool: return not guard.is_holding(), 2.0)
	Engine.time_scale = 1.0
	tree.paused = false
	check(let_go, "paused and with the clock stopped, it still ends")
	guard.wait = 30.0
	panel.hide()
	panel.show()
	check(guard.is_holding() and buttons[0].disabled, "shown again, it waits again")
	var late := Button.new()
	put(panel, late, Rect2(20, 220, 200, 40))
	await frames(2)
	check(late.disabled, "a button added meanwhile waits too")
	panel.hide()
	check_eq([guard.is_holding(), buttons[0].disabled, late.disabled, buttons[2].disabled], [false, false, false, true],
		"hidden before its time, the buttons are as they were")
