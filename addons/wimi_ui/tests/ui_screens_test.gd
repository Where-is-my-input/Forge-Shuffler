extends "res://addons/wimi_ui/tests/_ui_case.gd"
## Screen-level helpers: safe area, Back, toasts, HUD scale, dialog fitting,
## the waiting cue.

const Dismissable := preload("res://addons/wimi_ui/tests/_fixture_dismissable.gd")
const ScaleSource := preload("res://addons/wimi_ui/tests/_fixture_scale_source.gd")
const BackCatcher := preload("res://addons/wimi_ui/tests/_fixture_back_catcher.gd")


func test_safe_area_insets_full_rect_roots() -> void:
	var area := WimiSafeArea.new()
	area.fake = true
	area.fake_top = 100.0
	area.fake_bottom = 40.0
	area.fake_left = 12.0
	add_node(area)
	await frames(1)
	check(area.is_active(), "faking turns it on on desktop")
	var screen := page()
	check_eq(screen.offset_top, 100.0, "a full-rect root is inset at the top")
	check_eq(screen.offset_bottom, -40.0, "and at the bottom")
	check_eq(screen.offset_left, 12.0, "and at the side")
	var corner := Control.new()
	corner.size = Vector2(50, 50)
	add_node(corner)
	check_eq(corner.offset_top, 0.0, "a Control not anchored full rect is left alone")
	var backdrop := Control.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.add_to_group(area.skip_group)
	add_node(backdrop)
	check_eq(backdrop.offset_top, 0.0, "a root in skip_group stays edge to edge")


## A stand-in for a display with a taskbar: it reports a big band at the top.
class TaskbarDisplay extends WimiSafeArea:
	func _display_insets() -> Dictionary:
		return {"top": 300.0, "bottom": 50.0, "left": 0.0, "right": 0.0}


func test_safe_area_reports_no_insets_while_inactive() -> void:
	var area := TaskbarDisplay.new()
	add_node(area)
	check(not area.is_active(), "mobile only: off on desktop")
	check_eq(float(area.get_insets()["top"]), 0.0, "an inactive safe area reports no insets, whatever the display says")
	check_eq(float(area.get_insets()["bottom"]), 0.0, "...at the bottom too")
	var room := page()
	check_eq(area.apply_to(room), true, "it still insets by hand")
	check_eq(room.offset_top, 0.0, "...by nothing")
	var everywhere := TaskbarDisplay.new()
	everywhere.mobile_only = false
	add_node(everywhere)
	check(everywhere.is_active(), "mobile_only off: active on desktop")
	check_eq(float(everywhere.get_insets()["top"]), 300.0, "...and then it reports the display's insets")


func test_safe_area_fake_switched_on_later() -> void:
	var area := WimiSafeArea.new()
	add_node(area)
	check_eq(float(area.get_insets()["top"]), 0.0, "no insets on desktop")
	area.fake = true
	area.fake_top = 90.0
	check_eq(float(area.get_insets()["top"]), 90.0, "fake switched on after it was ready is honoured")
	var screen := page()
	check(area.apply_to(screen), "and insets a screen")
	check_eq(screen.offset_top, 90.0, "by the faked top")


func test_safe_area_maths() -> void:
	var insets := WimiSafeArea.compute_insets(Rect2(0, 0, 1080, 2400), Rect2(0, 90, 1080, 2280), Vector2(540, 1200))
	check_near(float(insets["top"]), 45.0, 0.01, "a 90 px notch is 45 canvas units on a half-size canvas")
	check_near(float(insets["bottom"]), 15.0, 0.01, "a 30 px gesture bar is 15")
	check_eq(float(insets["left"]), 0.0, "no side insets")
	var none := WimiSafeArea.compute_insets(Rect2(0, 0, 100, 100), Rect2(), Vector2(100, 100))
	check_eq(float(none["bottom"]), 0.0, "an empty safe rect means no insets")
	var area := WimiSafeArea.new()
	add_node(area)
	check(not area.is_active(), "off on desktop unless faked")


func _back_scene() -> Dictionary:
	var scene := page()
	var back := put(scene, Button.new(), Rect2(10, 10, 100, 40)) as Button
	back.name = "BackButton"
	var presses := {"count": 0}
	back.pressed.connect(func() -> void: presses["count"] = int(presses["count"]) + 1)
	var nav := WimiBackNavigation.new()
	nav.screen = scene
	nav.auto_quit = false
	add_node(nav)
	await frames(1)
	return {"scene": scene, "back": back, "presses": presses, "nav": nav}


func test_back_resolution_order() -> void:
	var setup := await _back_scene()
	var scene: Control = setup["scene"]
	var nav: WimiBackNavigation = setup["nav"]
	var card: Control = Dismissable.new()
	card.add_to_group(WimiBackNavigation.DISMISSABLE_GROUP)
	scene.add_child(card)
	var dialog := AcceptDialog.new()
	dialog.dialog_text = "Hello"
	scene.add_child(dialog)
	dialog.popup_centered()
	var canceled := {"count": 0}
	dialog.canceled.connect(func() -> void: canceled["count"] = 1)
	await frames(1)
	check_eq(nav.handle_back(), &"dismissed", "a dismissable node goes first")
	check_eq(card.get("dismissed"), 1, "its dismiss() ran")
	check_eq(nav.handle_back(), &"popup", "then an open dialog")
	check(not dialog.visible and canceled["count"] == 1, "it is hidden and its canceled emitted")
	check_eq(nav.handle_back(), &"button", "then the BackButton")
	check_eq((setup["presses"] as Dictionary)["count"], 1, "its pressed signal fired")
	(setup["back"] as Button).disabled = true
	check_eq(nav.handle_back(), &"", "a screen without a way back does nothing")
	var quits := {"count": 0}
	nav.quit_requested.connect(func() -> void: quits["count"] = 1)
	scene.add_to_group(nav.main_menu_group)
	check_eq(nav.handle_back(), &"quit", "on the main menu Back quits")
	check_eq(quits["count"], 1, "quit_requested fired (auto_quit is off here)")


func test_back_from_escape_and_pad() -> void:
	var setup := await _back_scene()
	var presses: Dictionary = setup["presses"]
	await key(KEY_ESCAPE)
	check_eq(presses["count"], 1, "Esc (ui_cancel) presses the Back button")
	await pad(JOY_BUTTON_B)
	check_eq(presses["count"], 2, "a pad's B on any device does too")
	(setup["nav"] as WimiBackNavigation).joypad_button = JOY_BUTTON_INVALID
	await press(&"ui_cancel")
	check_eq(presses["count"], 3, "the action alone still works")


func test_only_android_back_quits_when_cancel_quits_is_off() -> void:
	var setup := await _back_scene()
	var scene: Control = setup["scene"]
	var nav: WimiBackNavigation = setup["nav"]
	(setup["back"] as Button).visible = false
	scene.add_to_group(nav.main_menu_group)
	nav.cancel_quits = false
	watch_signals(nav)
	await key(KEY_ESCAPE)
	await pad(JOY_BUTTON_B)
	check_signal_count(nav, &"quit_requested", 0, "Esc and B leave the main menu alone")
	nav.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(1)
	check_signal_count(nav, &"quit_requested", 1, "Android's Back quits")
	nav.cancel_quits = true
	await pad(JOY_BUTTON_B)
	check_signal_count(nav, &"quit_requested", 2, "with it on, so does B")


## The system tells every node of Back in one go, and a Back button often takes its
## screen out of the tree.
func test_android_back_can_take_the_screen_out() -> void:
	var setup := await _back_scene()
	var scene: Control = setup["scene"]
	var root := tree.root
	(setup["back"] as Button).pressed.connect(func() -> void: root.remove_child(scene))
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(1)
	check(not scene.is_inside_tree(), "the screen is gone")
	root.add_child(scene)


func test_back_over_a_field_being_typed_in() -> void:
	var setup := await _back_scene()
	var presses: Dictionary = setup["presses"]
	var nav: WimiBackNavigation = setup["nav"]
	var field := put(setup["scene"], LineEdit.new(), Rect2(10, 80, 200, 40)) as LineEdit
	field.grab_focus()
	await key(KEY_ESCAPE)
	check_eq(presses["count"], 0, "Esc only ends the typing")
	await key(KEY_ESCAPE)
	check_eq(presses["count"], 1, "the next one goes back")
	nav.over_fields = true
	field.edit()
	await key(KEY_ESCAPE)
	check_eq(presses["count"], 2, "with over_fields the first one does, once")
	field.edit()
	await pad(JOY_BUTTON_B)
	check_eq(presses["count"], 3, "and so does B, once")


func test_back_with_nothing_to_do_goes_on_to_the_game() -> void:
	# In the tree before the navigation, so it hears unhandled input after it
	# (Godot hands _unhandled_input to the last node in the tree first), the
	# way a player's pause key hears it after a menu's Back inside the scene.
	var catcher: Node = BackCatcher.new()
	add_node(catcher)
	var setup := await _back_scene()
	var presses: Dictionary = setup["presses"]
	var back: Button = setup["back"]
	await key(KEY_ESCAPE)
	check_eq(presses["count"], 1, "Esc presses the Back button")
	check_eq(catcher.get("caught"), 0, "and is taken: nothing after it hears it")
	back.visible = false
	await key(KEY_ESCAPE)
	await pad(JOY_BUTTON_B)
	check_eq(presses["count"], 1, "with the Back button hidden there is no way back")
	check_eq(catcher.get("caught"), 2, "so Esc and B go on to the game's own handler")
	back.visible = true
	await pad(JOY_BUTTON_B)
	check_eq(presses["count"], 2, "shown again, Back is the screen's")
	check_eq(catcher.get("caught"), 2, "and taken again")


func test_toast_log_is_bounded_and_fades() -> void:
	var root := page()
	var log := put(root, WimiToastLog.new(), Rect2(800, 300, 400, 380)) as WimiToastLog
	log.max_visible = 3
	log.fade_in = 0.02
	log.hold = 0.05
	log.fade_out = 0.02
	var shown := {"count": 0}
	log.toast_shown.connect(func(_entry: PanelContainer) -> void: shown["count"] = int(shown["count"]) + 1)
	for i in 5:
		log.push("Hit %d" % i)
	check_eq(log.count(), 3, "five pushes in one frame show only max_visible")
	check_eq(log.texts(), PackedStringArray(["Hit 2", "Hit 3", "Hit 4"]), "the newest stay")
	check_eq(shown["count"], 5, "toast_shown fired for each")
	var tinted := log.push("Warning", Color.ORANGE)
	check((tinted.get_node("Text") as Label).get_theme_color(&"font_color") == Color.ORANGE, "a toast can be tinted")
	check_eq(tinted.mouse_filter, Control.MOUSE_FILTER_IGNORE, "toasts never take the mouse")
	check(await wait_until(func() -> bool: return log.get_child_count() == 0, 3.0), "every toast frees itself")
	check_eq(log.count(), 0, "and the log is empty")


func test_toast_log_outlines_its_text_when_asked() -> void:
	var root := page()
	var log := put(root, WimiToastLog.new(), Rect2(800, 300, 400, 380)) as WimiToastLog
	var plain := log.push("Saved").get_node("Text") as Label
	check(not plain.has_theme_constant_override(&"outline_size") and not plain.has_theme_color_override(&"font_outline_color"), "none by default: the theme's")
	log.outline_size = 4
	log.outline_color = Color.NAVY_BLUE
	var outlined := log.push("ORDER LOST", Color.ORANGE).get_node("Text") as Label
	check_eq(outlined.get_theme_constant(&"outline_size"), 4, "as thick as asked")
	check_eq(outlined.get_theme_color(&"font_outline_color"), Color.NAVY_BLUE, "in the colour asked")
	check_eq(outlined.get_theme_color(&"font_color"), Color.ORANGE, "round the toast's own colour")


func test_toast_log_holds_each_toast_its_own_time() -> void:
	var root := page()
	var log := put(root, WimiToastLog.new(), Rect2(800, 300, 400, 380)) as WimiToastLog
	log.fade_in = 0.0
	log.hold = 0.05
	log.fade_out = 0.02
	var quick := log.push("Saved")
	var notice := log.push("Your save was deleted", Color(0, 0, 0, 0), 1.5)
	check_eq(quick.modulate.a, 1.0, "a fade_in of 0 shows a toast at once")
	check(await wait_until(func() -> bool: return log.count() == 1, 1.0), "the log's hold for a toast given none")
	check(not is_instance_valid(quick) or quick.is_queued_for_deletion(), "(that one is gone)")
	check_eq(log.texts(), PackedStringArray(["Your save was deleted"]), "a toast given a longer hold is still up")
	check_eq(notice.modulate.a, 1.0, "and not fading yet")
	check(await wait_until(func() -> bool: return log.count() == 0, 3.0), "then it goes too")


## A short toast's panel: its text's width and the panel's padding.
func _snug_width(entry: PanelContainer) -> float:
	var label := entry.get_node("Text") as Label
	var text_width := label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
		label.get_theme_font_size(&"font_size")).x
	return ceilf(text_width) + entry.get_theme_stylebox(&"panel").get_minimum_size().x


func test_toast_log_max_width_keeps_short_toasts_snug_and_wraps_long_ones() -> void:
	var root := page()
	var log := put(root, WimiToastLog.new(), Rect2(140, 40, 1000, 600)) as WimiToastLog
	log.max_width = 400.0
	var short := log.push("Saved")
	var long := log.push("A much longer message that cannot fit on one line of four hundred pixels at all, so it wraps")
	await frames(2)
	var centre := log.get_global_rect().get_center().x
	check_near(short.size.x, _snug_width(short), 1.0, "a short toast is as wide as its text")
	check_eq((short.get_node("Text") as Label).get_line_count(), 1, "on one line")
	check_near(short.get_global_rect().get_center().x, centre, 0.5, "centred (toast_align)")
	check_near(long.size.x, 400.0, 0.5, "a long one is capped at max_width, padding included")
	check_gt((long.get_node("Text") as Label).get_line_count(), 1, "and wraps inside it")
	check_eq((long.get_node("Text") as Label).horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "its lines centred too")
	check_near(long.get_global_rect().get_center().x, centre, 0.5, "centred")
	# Restyled after push (a game's own kinds): it fits again on its own.
	var padded := StyleBoxFlat.new()
	padded.set_content_margin_all(30)
	short.add_theme_stylebox_override(&"panel", padded)
	(short.get_node("Text") as Label).add_theme_font_size_override(&"font_size", 40)
	long.add_theme_stylebox_override(&"panel", padded)
	await frames(2)
	check_near(short.size.x, _snug_width(short), 1.0, "a restyled toast fits its new size and padding")
	check_gt(short.size.x, 60.0 + 40.0, "(the larger text and padding)")
	check_near(long.size.x, 400.0, 0.5, "a restyled long one still within max_width")
	# Pushed before the log is in the tree: fitted once it is.
	# (A node made outside the tree keeps the theme it was made under until it is shown,
	# so this one runs under the project's own theme, not the default the suites use.)
	tree.root.theme = _old_theme
	var right := WimiToastLog.new()
	right.max_width = 300.0
	right.toast_align = HORIZONTAL_ALIGNMENT_RIGHT
	var early := right.push("Hi")
	put(root, right, Rect2(600, 400, 500, 200))
	await frames(2)
	check_near(early.size.x, _snug_width(early), 1.0, "a toast pushed early is snug once shown")
	check_near(early.get_global_rect().end.x, right.get_global_rect().end.x, 0.5, "on the right (toast_align)")
	# max_width 0 (the default): every toast fills the log, as before.
	var wide := put(root, WimiToastLog.new(), Rect2(100, 400, 450, 200)) as WimiToastLog
	var filled := wide.push("Saved")
	await frames(2)
	check_near(filled.size.x, 450.0, 0.5, "without max_width a toast fills the log")


func test_hud_scale() -> void:
	var hud := WimiHudScale.new()
	add_node(hud)
	var corner := Control.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.custom_minimum_size = Vector2(100, 50)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.add_child(corner)
	var rescaled := {"count": 0}
	hud.rescaled.connect(func() -> void: rescaled["count"] = int(rescaled["count"]) + 1)
	hud.hud_scale = 2.0
	await frames(2)
	check_eq(hud.room(), Vector2(640, 360), "the room is the screen over the scale")
	check_eq(hud.scale, Vector2(2, 2), "drawn twice as big")
	check(rescaled["count"] >= 1, "rescaled fired")
	check_near(corner.get_global_rect().end, Vector2(1280, 720), 1.0, "a corner-anchored child still lands in the screen's corner")
	check_near(hud.to_local_point(Vector2(300, 150)), Vector2(150, 75), 0.01, "screen points convert to its units")
	var source: Node = ScaleSource.new()
	add_node(source)
	hud.follow(source)
	check_near(hud.hud_scale, 1.0, 0.001, "following a settings node reads its scale at once")
	source.call(&"set_scale_value", 1.5)
	check_near(hud.hud_scale, 1.5, 0.001, "and again when it signals a change")
	check_near(hud.room(), Vector2(1280, 720) / 1.5, 0.01, "re-laid out for it")


## Following a settings node: laid out once as it is ready, and at the scale
## the node holds now on every apply() (the window resized), a change it made
## without its signal included. read_scale() reads the same from anywhere.
func test_hud_scale_follows_its_source_and_reads_statically() -> void:
	var source: Node = ScaleSource.new()
	source.name = "HudScaleSource"
	add_node(source)
	var path := source.get_path()
	check_near(WimiHudScale.read_scale(path), 1.0, 0.0001, "read_scale reads the node's scale")
	source.call(&"set_scale_value", 1.25)
	check_near(WimiHudScale.read_scale(path), 1.25, 0.0001, "and its change")
	check_near(WimiHudScale.read_scale(^"/root/NoSuchSettings"), 1.0, 0.0001, "1 where there is no such node")
	check_near(WimiHudScale.read_scale(NodePath()), 1.0, 0.0001, "1 for no path")
	check_near(WimiHudScale.read_scale(path, &"name"), 1.0, 0.0001, "1 where the property holds no number")
	source.call(&"set_scale_value", 1.25)
	var hud := WimiHudScale.new()
	hud.settings_path = path
	var rescaled := {"count": 0}
	hud.rescaled.connect(func() -> void: rescaled["count"] = int(rescaled["count"]) + 1)
	add_node(hud)
	check_eq(rescaled["count"], 1, "laid out once as it is ready")
	check_near(hud.hud_scale, 1.25, 0.0001, "at the source's scale")
	check_near(hud.room(), Vector2(1280, 720) / 1.25, 0.01, "its room the screen over it")
	# Changed without the signal: taken up at the next apply (a resize).
	source.set(&"hud_scale", 0.8)
	check_near(hud.hud_scale, 1.25, 0.0001, "a change without the signal waits")
	hud.apply()
	check_near(hud.hud_scale, 0.8, 0.0001, "apply() reads the source again")
	check_near(hud.room(), Vector2(1280, 720) / 0.8, 0.01, "and lays out for it")
	source.set(&"hud_scale", 1.5)
	tree.root.size = Vector2i(1000, 600)
	tree.root.content_scale_size = Vector2i(1000, 600)
	await frames(1)
	check_near(hud.room(), Vector2(1000, 600) / 1.5, 0.01, "a resized window lays out at the source's scale now")
	# Followed before it is ready, with no path: kept, not dropped.
	var early := WimiHudScale.new()
	early.follow(source)
	add_node(early)
	check_near(early.hud_scale, 1.5, 0.0001, "a source followed before it was ready is kept")
	early.follow(null)
	source.call(&"set_scale_value", 0.9)
	check_near(early.hud_scale, 1.5, 0.0001, "follow(null) stops following")


func test_dialog_fit_keeps_a_long_dialog_on_screen() -> void:
	var root := page()
	var dialog := AcceptDialog.new()
	dialog.title = "Credits"
	var column := WimiDialogFit.body(dialog, 400.0)
	for i in 80:
		var line := Label.new()
		line.text = "Line %d of a very long list" % i
		column.add_child(line)
	root.add_child(dialog)
	WimiDialogFit.popup(dialog)
	await frames(4)
	var title := float(dialog.get_theme_constant(&"title_height"))
	check(dialog.visible, "the dialog is up")
	check(dialog.position.y >= title - 0.5, "its title bar is on screen (%d)" % dialog.position.y)
	check(dialog.position.y + dialog.size.y <= 720, "its buttons are on screen (%d)" % (dialog.position.y + dialog.size.y))
	var scroll := dialog.get_node(WimiDialogFit.BODY_NAME) as ScrollContainer
	check(scroll.size.y < column.get_combined_minimum_size().y, "the body scrolls instead")
	check(WimiDialogFit.column_of(dialog) == column, "column_of finds the column")
	dialog.hide()
	var short := AcceptDialog.new()
	var small := WimiDialogFit.body(short, 300.0)
	var only := Label.new()
	only.text = "Saved."
	small.add_child(only)
	root.add_child(short)
	WimiDialogFit.popup(short)
	await frames(4)
	var body := short.get_node(WimiDialogFit.BODY_NAME) as ScrollContainer
	check_near(body.custom_minimum_size.y, small.get_combined_minimum_size().y, 1.0, "a short body is as tall as its rows")
	short.hide()


func test_waiting_cue_clock_and_spin() -> void:
	check_eq(WimiWaitingCue.clock_text(5), "0:05", "seconds")
	check_eq(WimiWaitingCue.clock_text(72), "1:12", "minutes")
	check_eq(WimiWaitingCue.clock_text(3729), "1:02:09", "hours")
	var root := page()
	var cue := put(root, WimiWaitingCue.new(), Rect2(100, 100, 112, 112)) as WimiWaitingCue
	var ticks: Array = []
	cue.second_changed.connect(func(seconds: int) -> void: ticks.append(seconds))
	cue.restart()
	check_eq(ticks, [0], "restart() reports zero seconds")
	var before := cue.spin
	await frames(3)
	check(cue.spin != before, "it turns while shown")
	cue.visible = false
	await frames(1)
	var hidden_spin := cue.spin
	await frames(3)
	check_eq(cue.spin, hidden_spin, "and stops while hidden")


## A wheel's look: the disc's size, how far out its dots turn and a cap over
## the middle are the cue's to set, and by default it looks as it did (a disc
## out to the ring, dots at 0.6, no cap). Drawn where they are set to: pixels,
## in a windowed run only.
func test_waiting_cue_wheel_look() -> void:
	var plain := WimiWaitingCue.new()
	check_eq(plain.hub_size, 0.0, "the disc reaches the ring by default")
	check_near(plain.spoke_orbit, 0.6, 0.0001, "the dots turn at 0.6 of the ring by default")
	check_eq(plain.centre_dot, 0.0, "no cap by default")
	plain.free()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(112, 112)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_node(viewport)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = Vector2(112, 112)
	viewport.add_child(back)
	var cue := WimiWaitingCue.new()
	cue.size = Vector2(112, 112)
	cue.show_elapsed = false
	cue.hub_color = Color.RED
	cue.hub_size = 0.5
	cue.spokes = 1
	cue.spoke_color = Color.BLUE
	cue.spoke_orbit = 0.34
	cue.centre_dot = 0.1
	viewport.add_child(cue)
	cue.set_process(false)
	cue.spin = 0.0
	cue.queue_redraw()
	await frames(2)
	if WimiShot.is_headless():
		return
	for _i in 3:
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	# The ring's radius is 56 - 8 = 48: the disc reaches 24, the one dot turns
	# at 16.3 to the right of the middle (spin 0), the cap reaches 4.8.
	var middle := image.get_pixel(56, 56)
	var dot := image.get_pixel(72, 56)
	var disc := image.get_pixel(56, 40)
	var past := image.get_pixel(56, 25)
	check(middle.b > 0.9 and middle.r < 0.1, "the cap over the middle (%s)" % middle)
	check(dot.b > 0.9 and dot.r < 0.1, "the dot at its orbit (%s)" % dot)
	check(disc.r > 0.9 and disc.b < 0.1, "the disc half as wide as the ring (%s)" % disc)
	check(past.r < 0.1 and past.b < 0.1, "and nothing past it inside the ring (%s)" % past)
