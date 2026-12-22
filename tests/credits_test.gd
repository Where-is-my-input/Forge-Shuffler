extends WimiTestCase
## What a release has to carry, and what it leaves out. The credits page names everyone
## CREDITS.md does, with the addresses, and has the engine's notices whole; it scrolls to
## its end by keys and by a pad, and Back works from there. The web preset leaves out the
## tests and tools, and nothing the game uses.

const VIEW: Vector2i = Vector2i(1152, 648)
const CREDITS_SCENE: String = "res://Scenes/credits.tscn"
const CC_BY: String = "CC-BY 3.0"
const CC_BY_ADDRESS: String = "creativecommons.org/licenses/by/3.0"
const OWN: String = "the team's own"
## The waits run this much faster.
const FAST: float = 40.0

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_size: Vector2i
var _original_scene: Node


func before_each() -> void:
	_original_size = tree.root.size
	_original_scene = tree.current_scene
	tree.root.size = VIEW
	Engine.time_scale = 1.0
	Controls.use(WimiMenuKeys.Kind.MOUSE)
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Engine.time_scale = 1.0
	Controls.use(WimiMenuKeys.Kind.MOUSE)
	if tree.current_scene != _original_scene:
		var left: Node = tree.current_scene
		tree.current_scene = _original_scene
		if left != null:
			left.queue_free()
			await tree.process_frame
	tree.root.size = _original_size
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "no script or engine errors: %s" % "\n".join(errors))


# --- Helpers -----------------------------------------------------------------

## Opens the credits as the main menu does.
func _open() -> Node:
	tree.change_scene_to_file(CREDITS_SCENE)
	await wait_until(func() -> bool: return tree.current_scene != null and tree.current_scene.scene_file_path == CREDITS_SCENE)
	await settle()
	return tree.current_scene


func _text(credits: Node) -> WimiTextScroll:
	return credits.get_node("Page/Text") as WimiTextScroll


## Waits until the page has all its text: it comes a piece a frame.
func _wait_for_all(credits: Node) -> void:
	check(await wait_until(func() -> bool: return not credits.is_processing(), 20.0), "the whole text comes")
	await settle()


## Every word of the page, in order.
func _words(credits: Node) -> String:
	var words: PackedStringArray = []
	for label: Node in _text(credits).find_children("*", "Label", true, false):
		words.append((label as Label).text)
	return "\n\n".join(words)


func _send_key(code: Key, down: bool) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = down
	Input.parse_input_event(key)


func _send_button(code: JoyButton, down: bool) -> void:
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = code
	button.pressed = down
	Input.parse_input_event(button)


func _send_stick(axis: JoyAxis, value: float) -> void:
	var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = value
	Input.parse_input_event(motion)


## Presses and lets go, with `send` taking whether it is down.
func _tap(send: Callable) -> void:
	for down: bool in [true, false]:
		send.call(down)
		await frames(2)


## Holds `send` until the text is at its end (or its top).
func _hold(text: WimiTextScroll, send: Callable, direction: int, what: String) -> void:
	Engine.time_scale = FAST
	send.call(true)
	check(await wait_until(func() -> bool: return not text.can_scroll(direction), 20.0), "%s scrolls all the way" % what)
	send.call(false)
	Engine.time_scale = 1.0
	await frames(2)


func _check_goes_back(send: Callable, what: String) -> void:
	await _tap(send)
	check(await wait_until(func() -> bool: return tree.current_scene is MainMenu, 3.0), "%s goes back from the end of the text" % what)


## CREDITS.md's tables: each row's cells.
func _rows() -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	for line: String in FileAccess.get_file_as_string("res://CREDITS.md").split("\n"):
		if line.begins_with("| `"):
			var cells: PackedStringArray = line.replace("\\|", "/").split("|", false)
			for index: int in cells.size():
				cells[index] = cells[index].strip_edges()
			rows.append(cells)
	return rows


func _find(pattern: String, words: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for hit: RegExMatch in RegEx.create_from_string(pattern).search_all(words):
		found.append(hit.get_string(1))
	return found


# --- The page ----------------------------------------------------------------

func test_everyone_in_credits_md_is_on_the_page() -> void:
	var credits: Node = await _open()
	var names: String = _text(credits).label.text
	var team: PackedStringArray = _find("(@\\w+)", FileAccess.get_file_as_string("res://CREDITS.md"))
	check(team.size() >= 3, "CREDITS.md names the team")
	for person: String in team:
		check_has(names, person, "the page names %s" % person)
	var rows: Array[PackedStringArray] = _rows()
	check(rows.size() > 10, "CREDITS.md lists the sounds")
	var addresses: int = 0
	for row: PackedStringArray in rows:
		var file: String = row[0]
		if not check_eq(row.size(), 4, "%s has its four cells" % file) or row[3] == OWN:
			continue
		# "Title" by Author, [site](address) / Author, [site](address) / credited to Author
		var authors: PackedStringArray = _find("^(?:\"[^\"]*\" by |credited to )?([^,\\[(]+)", row[2])
		if check_eq(authors.size(), 1, "%s says who made it" % file):
			check_has(names, authors[0].strip_edges(), "the page names who made %s" % file)
		for address: String in _find("\\((https?://[^)]+)\\)", row[2]):
			addresses += 1
			check_has(names, address, "the page has the address of %s" % file)
			if row[3] == CC_BY:
				var line: int = names.split("\n").find(address)
				check_has(names.split("\n")[line - 1], CC_BY, "%s's licence is by its address" % file)
				check_has(names.split("\n")[line - 1], CC_BY_ADDRESS, "with the licence's own")
	check_eq(addresses, 2, "both CC-BY works have their addresses")
	check_has(names, "Where Is My Input", "the page names the team's own library")


func test_the_engines_notices_are_whole() -> void:
	var start: int = Time.get_ticks_usec()
	var credits: Node = (load(CREDITS_SCENE) as PackedScene).instantiate()
	add_node(credits)
	var ready_ms: float = (Time.get_ticks_usec() - start) / 1000.0
	var slowest_ms: float = 0.0
	var pieces: int = 0
	while credits.is_processing() and pieces < 500:
		var before: int = Time.get_ticks_usec()
		await tree.process_frame
		slowest_ms = maxf(slowest_ms, (Time.get_ticks_usec() - before) / 1000.0)
		pieces += 1
	check(pieces > 10 and not credits.is_processing(), "the notices come a piece a frame")
	await settle()
	var words: String = _words(credits)
	print("credits: %d letters in %d labels, %d px tall; %.0f ms to open, %.0f ms the slowest frame, %.0f ms until all is there" % [
			words.length(), _text(credits).find_children("*", "Label", true, false).size(),
			int(_text(credits).get_v_scroll_bar().max_value), ready_ms, slowest_ms, (Time.get_ticks_usec() - start) / 1000.0])
	var made: int = words.find("Made with Godot Engine")
	var licence: int = words.find(Engine.get_license_text())
	check(made >= 0 and licence > made, "Godot's licence is there whole, under \"Made with Godot Engine\"")
	check(words.find("creativecommons.org") < made, "after the names")
	for component: Dictionary in Engine.get_copyright_info():
		check_has(words, str(component["name"]), "a part of the engine is named")
		for part: Dictionary in component["parts"]:
			for holder: String in part["copyright"]:
				check_has(words, holder, "%s's copyright is there" % component["name"])
	var licences: Dictionary = Engine.get_license_info()
	check(licences.size() > 5, "the engine has its parts' licences")
	for title: String in licences:
		check(words.contains(str(licences[title])), "%s is there whole" % title)


func test_the_names_and_back_show_without_scrolling() -> void:
	var credits: Node = await _open()
	var text: WimiTextScroll = _text(credits)
	var back: Button = credits.get_node("Page/btnBack") as Button
	var view: Rect2 = Rect2(Vector2.ZERO, VIEW)
	check_eq(text.scroll_vertical, 0, "the page opens at the top")
	check(view.encloses(text.get_global_rect()) and view.encloses(back.get_global_rect()), "the text's box and Back are in the view")
	check(not text.get_global_rect().intersects(back.get_global_rect()), "and apart")
	check(text.get_global_rect().encloses(text.label.get_global_rect()), "every name shows: %s in %s" % [
			text.label.get_global_rect(), text.get_global_rect()])
	check_eq(text.label.get_line_count(), text.label.text.split("\n").size(), "and no line of them wraps")


# --- Scrolling ---------------------------------------------------------------

func test_keys_scroll_to_the_end_and_back_works_there() -> void:
	for way: Key in [KEY_ESCAPE, KEY_ENTER] as Array[Key]:
		var credits: Node = await _open()
		await _wait_for_all(credits)
		var text: WimiTextScroll = _text(credits)
		var back: Button = credits.get_node("Page/btnBack") as Button
		Controls.use(WimiMenuKeys.Kind.KEYBOARD)
		Controls.focus(back)
		check((credits.get_node("Page/Prompt") as Label).text.ends_with("· Up / Down: scroll"), "the hint says so")
		await _tap(func(down: bool) -> void: _send_key(KEY_DOWN, down))
		var stepped: int = text.scroll_vertical
		check_gt(stepped, 0, "Down scrolls")
		await _tap(func(down: bool) -> void: _send_key(KEY_PAGEDOWN, down))
		check_gt(text.scroll_vertical, stepped + 300, "Page Down scrolls a page")
		await _tap(func(down: bool) -> void: _send_key(KEY_PAGEUP, down))
		check_eq(text.scroll_vertical, stepped, "Page Up goes back up one")
		await _tap(func(down: bool) -> void: _send_key(KEY_UP, down))
		check_eq(text.scroll_vertical, 0, "and Up a step")
		await _hold(text, func(down: bool) -> void: _send_key(KEY_DOWN, down), 1, "Down, held,")
		check_eq(tree.root.gui_get_focus_owner(), back, "the focus is still on Back")
		check(back.has_focus(true), "and shows")
		await _check_goes_back(func(down: bool) -> void: _send_key(way, down), OS.get_keycode_string(way))


func test_a_pad_scrolls_to_the_end_and_back_works_there() -> void:
	for way: JoyButton in [JOY_BUTTON_B, JOY_BUTTON_A] as Array[JoyButton]:
		var credits: Node = await _open()
		await _wait_for_all(credits)
		var text: WimiTextScroll = _text(credits)
		var back: Button = credits.get_node("Page/btnBack") as Button
		Controls.use(WimiMenuKeys.Kind.PAD)
		Controls.focus(back)
		check((credits.get_node("Page/Prompt") as Label).text.ends_with("· D-pad: scroll"), "the hint says so")
		await _tap(func(down: bool) -> void: _send_button(JOY_BUTTON_DPAD_DOWN, down))
		check_gt(text.scroll_vertical, 0, "the D-pad scrolls")
		await _tap(func(down: bool) -> void: _send_button(JOY_BUTTON_DPAD_UP, down))
		check_eq(text.scroll_vertical, 0, "both ways")
		await _hold(text, func(down: bool) -> void: _send_stick(JOY_AXIS_RIGHT_Y, 1.0 if down else 0.0), 1, "the right stick")
		await _hold(text, func(down: bool) -> void: _send_stick(JOY_AXIS_RIGHT_Y, -1.0 if down else 0.0), -1, "the right stick, up,")
		await _hold(text, func(down: bool) -> void: _send_button(JOY_BUTTON_DPAD_DOWN, down), 1, "the D-pad, held,")
		check_eq(tree.root.gui_get_focus_owner(), back, "the focus is still on Back")
		await _check_goes_back(func(down: bool) -> void: _send_button(way, down), "button %d" % way)


# --- The web build -----------------------------------------------------------

func _exclude_filters() -> PackedStringArray:
	var presets: ConfigFile = ConfigFile.new()
	check_eq(presets.load("res://export_presets.cfg"), OK, "the presets read")
	check_eq(presets.get_value("preset.0", "platform", ""), "Web", "the first is the web's")
	return str(presets.get_value("preset.0", "exclude_filter", "")).split(",", false)


## The project's files a row of CREDITS.md names: one, or all that fit a name with a *.
func _named(named: String) -> PackedStringArray:
	var folder: String = "res://" + named.get_base_dir()
	var found: PackedStringArray = []
	if not named.contains("*"):
		if FileAccess.file_exists("res://" + named):
			found.append("res://" + named)
		return found
	for file: String in DirAccess.get_files_at(folder):
		if file.match(named.get_file()):
			found.append(folder.path_join(file))
	return found


## Whether the export leaves `path` out: the engine's own match, with and without res://.
func _left_out(path: String, filters: PackedStringArray) -> bool:
	for filter: String in filters:
		var pattern: String = filter.strip_edges()
		if path.matchn(pattern) or path.trim_prefix("res://").matchn(pattern):
			return true
	return false


func _files(dir: String, found: PackedStringArray) -> PackedStringArray:
	for file: String in DirAccess.get_files_at(dir):
		found.append(dir.path_join(file))
	for inner: String in DirAccess.get_directories_at(dir):
		if not inner.begins_with(".") and inner != "build":
			_files(dir.path_join(inner), found)
	return found


func test_the_web_build_leaves_out_only_what_nothing_uses() -> void:
	var filters: PackedStringArray = _exclude_filters()
	for path: String in ["res://tests/credits_test.gd", "res://tools/shot.gd", "res://addons/wimi_test/run_tests.gd",
			"res://addons/wimi_ui/tests/x.gd", "res://addons/wimi_ui/demo/x.tscn", "res://Art/background.png"]:
		check(_left_out(path, filters), "%s stays out" % path)
	for row: PackedStringArray in _rows():
		for named: String in _find("`([^`]+)`", row[0]):
			var files: PackedStringArray = _named(named)
			check(not files.is_empty(), "%s is in the project" % named)
			for file: String in files:
				check(not _left_out(file, filters), "%s, in CREDITS.md, is in the build" % file)
	var shipped: PackedStringArray = []
	var left_out_classes: Dictionary[String, String] = {}
	for path: String in _files("res://", PackedStringArray()):
		if _left_out(path, filters):
			if path.ends_with(".gd"):
				for named: String in _find("(?m)^class_name (\\w+)", FileAccess.get_file_as_string(path)):
					left_out_classes[named] = path
		elif path.get_extension() in ["gd", "tscn", "tres", "gdshader"] or path == "res://project.godot":
			shipped.append(path)
	check(shipped.has("res://Scenes/main.tscn") and shipped.has("res://project.godot"), "the game's own files are read")
	check(left_out_classes.has("WimiTestCase"), "and what stays out")
	var uses: int = 0
	for path: String in shipped:
		var words: String = FileAccess.get_file_as_string(path)
		if path.ends_with(".gd"):
			words = RegEx.create_from_string("(?m)^\\s*#.*$").sub(words, "", true)
			for word: String in _find("\\b([A-Z]\\w+)\\b", words):
				if left_out_classes.has(word):
					fail("%s uses %s, which stays out" % [path, word])
		var used: PackedStringArray = _find("(res://[^\"'\\s]+)", words)
		for uid: String in _find("(uid://\\w+)", words):
			var id: int = ResourceUID.text_to_id(uid)
			if ResourceUID.has_id(id):
				used.append(ResourceUID.get_id_path(id))
		for file: String in used:
			uses += 1
			if _left_out(file, filters):
				fail("%s uses %s, which stays out" % [path, file])
	check(uses > 50, "the files name what they use (%d)" % uses)
