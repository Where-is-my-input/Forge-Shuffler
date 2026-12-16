extends WimiTestCase
## The gallery demo opens, every control works, and it leaves no bus held back.

const DEMO := "res://addons/wimi_audio/demo/audio_demo.tscn"
const TOOL := "res://addons/wimi_audio/tools/wimi_export_sfx.gd"

var _had_buses: Dictionary = {}


func before_each() -> void:
	for bus: StringName in [&"SFX", &"Music"]:
		_had_buses[bus] = WimiAudioBus.exists(bus)


func after_each() -> void:
	WimiSynth.clear_cache()
	for bus: StringName in _had_buses:
		if not bool(_had_buses[bus]):
			WimiAudioBus.remove(bus)


func test_demo_controls() -> void:
	var scene := load(DEMO) as PackedScene
	check(scene != null, "the demo scene loads")
	if scene == null:
		return
	var demo := add_node(scene.instantiate())
	await frames(2)
	var sfx := demo.get_node("Sfx") as WimiSfx
	var music := demo.get_node("Music") as WimiMusic
	var gate := demo.get_node("Gate") as WimiAudioGate
	var heard: Dictionary = {}
	sfx.played.connect(func(event: StringName, _player: Node) -> void: heard[event] = true)
	var buttons := demo.find_children("*", "BaseButton", true, false)
	check(buttons.size() >= 14, "every control is there (%d)" % buttons.size())
	for node in buttons:
		if node is CheckButton:
			(node as CheckButton).button_pressed = true
		else:
			(node as BaseButton).pressed.emit()
		await frames(1)
	for event: StringName in WimiSfxRecipes.events():
		if event != &"wind_loop":
			check(heard.has(event), "the %s button plays it" % event)
	check(gate.is_silenced(), "the gate toggle holds the sound effects back")
	check(music.current_track() == "" and music.resolve("calm") != "", "the music buttons ran (silence last)")
	demo.get_parent().remove_child(demo)
	check(not gate.is_silenced(), "closing the demo lets the sound back in")
	demo.queue_free()


func test_export_tool_loads_recipes() -> void:
	var tool := load(TOOL) as GDScript
	var examples: Variant = tool.call("load_recipes", "")
	check(examples is Dictionary and (examples as Dictionary).size() == WimiSfxRecipes.all().size(),
		"by default it exports the examples")
	var path := temp_dir().path_join("bank.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"blip": {"layers": [{"wave": "sine", "freq": 900.0, "length": 0.05}]}}))
	file.close()
	var from_json: Variant = tool.call("load_recipes", path)
	check(from_json is Dictionary and (from_json as Dictionary).has("blip"), "a JSON bank loads")
	var from_script: Variant = tool.call("load_recipes", "res://addons/wimi_audio/recipes/wimi_sfx_recipes.gd")
	check(from_script is Dictionary and (from_script as Dictionary).has(&"coin"), "a script with all() loads")
