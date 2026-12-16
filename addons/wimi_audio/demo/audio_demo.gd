extends Control
## wimi_audio demo: every example sound on a button (played through WimiSfx's
## automatic button wiring), a seamless wind loop, two synthesized music loops
## crossfading with a sting over them, and the audio gate fading the sound
## effects out and back. Everything is synthesized; no files, no autoloads.

## A music-box loop: tails past the end wrap round to the start.
const CALM := {
	"rate": 22050, "loop": 3.2, "loop_mode": "wrap", "loudness_db": -24.0,
	"layers": [
		{"wave": "triangle", "notes": [523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.0, 698.46], "step": 0.4,
			"length": 1.2, "decay": 4.0, "volume": 0.5},
		{"wave": "sine", "notes": [130.81, 174.61], "step": 1.6, "length": 2.4, "decay": 1.5, "volume": 0.6},
	],
}
const TENSE := {
	"rate": 22050, "loop": 1.6, "loop_mode": "wrap", "loudness_db": -22.0,
	"layers": [
		{"wave": "square", "notes": [220.0, 261.63, 329.63, 261.63, 233.08, 277.18, 349.23, 277.18], "step": 0.2,
			"length": 0.25, "decay": 12.0, "duty": 0.3, "volume": 0.35, "lowpass": 2400.0},
		{"wave": "sine", "notes": [110.0, 110.0, 116.54, 116.54], "step": 0.4, "length": 0.35, "decay": 7.0, "volume": 0.6},
	],
}
const FANFARE := {
	"loudness_db": -20.0, "echo": {"delay": 0.12, "feedback": 0.3, "taps": 3},
	"layers": [
		{"wave": "sine", "notes": [523.25, 659.25, 783.99, 1046.5], "step": 0.11, "length": 0.7, "decay": 3.5,
			"volume": 0.32, "harmonics": [0.2, 0.06]},
	],
}

var _sfx: WimiSfx
var _music: WimiMusic
var _gate: WimiAudioGate
var _wind: AudioStreamPlayer
var _status: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_sfx = WimiSfx.new()
	_sfx.name = "Sfx"
	_sfx.reverb_wet = 0.1
	add_child(_sfx)
	_music = WimiMusic.new()
	_music.name = "Music"
	add_child(_music)
	_gate = WimiAudioGate.new()
	_gate.name = "Gate"
	_gate.gated_buses = PackedStringArray([String(_sfx.bus)])
	add_child(_gate)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", 56)
	add_child(margin)
	var scroll := ScrollContainer.new()
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	scroll.add_child(column)

	column.add_child(_label(tr("Synthesized sound effects (each button plays its event when pressed)"), 20))
	var grid := HFlowContainer.new()
	column.add_child(grid)
	for event: StringName in WimiSfxRecipes.events():
		if event == &"wind_loop":
			continue
		var button := Button.new()
		button.text = String(event)
		button.custom_minimum_size = Vector2(120, 40)
		button.set_meta(WimiSfx.EVENT_META, event)
		grid.add_child(button)

	var wind := CheckButton.new()
	wind.text = tr("Wind loop")
	wind.toggled.connect(_on_wind_toggled)
	column.add_child(wind)

	column.add_child(_label(tr("Music: equal-power crossfades and a sting"), 20))
	var music_row := HFlowContainer.new()
	column.add_child(music_row)
	music_row.add_child(_button(tr("Calm"), _play_track.bind("calm")))
	music_row.add_child(_button(tr("Tense"), _play_track.bind("tense")))
	music_row.add_child(_button(tr("Sting"), _play_sting))
	music_row.add_child(_button(tr("Silence"), _play_track.bind("")))

	var gate := CheckButton.new()
	gate.text = tr("Hold the sound effects back (audio gate)")
	gate.set_meta(WimiSfx.NO_CLICK_META, true)
	gate.toggled.connect(_on_gate_toggled)
	column.add_child(gate)

	_status = _label("", 14)
	column.add_child(_status)


func _exit_tree() -> void:
	if _gate != null and _gate.is_silenced():
		_gate.restore(0.0)


func _play_track(key: String) -> void:
	_ensure_music()
	_music.play_track(key)
	_status.text = tr("Track: %s") % (key if key != "" else "-")


func _play_sting() -> void:
	_ensure_music()
	_music.play_sting("fanfare")


## Renders the music on first use (a fraction of a second), not on opening.
func _ensure_music() -> void:
	if _music.resolve("calm") != "":
		return
	_music.register_track("calm", WimiSynth.stream(CALM, "demo_calm"))
	_music.register_track("tense", WimiSynth.stream(TENSE, "demo_tense"))
	_music.register_track("fanfare", WimiSynth.stream(FANFARE, "demo_fanfare"))


func _on_wind_toggled(on: bool) -> void:
	if _wind == null:
		_wind = _sfx.create_player(&"wind_loop") as AudioStreamPlayer
		add_child(_wind)
	if on:
		_wind.play()
	else:
		_wind.stop()


func _on_gate_toggled(on: bool) -> void:
	if on:
		_gate.silence(0.4)
	else:
		_gate.restore(0.4)


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(110, 40)
	button.pressed.connect(action)
	return button
