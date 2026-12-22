class_name WimiSfx
extends Node
## Plays one-off sounds by event name. Gameplay code only ever names an event,
## so swapping a sound (a synth recipe for a recording, say) is an edit to the
## bank and nothing else.
##
##   sfx.add_event(&"hit", {"synth": WimiSfxRecipes.HIT, "takes": 3, "voices": 4})
##   sfx.add_event(&"door", {"set": ["res://sfx/door_%02d.ogg", 3], "bus": "World"})
##   sfx.play(&"hit")                         # flat, through the speakers
##   sfx.play_2d(&"hit", enemy.global_position)
##   sfx.play_3d(&"door", door.global_position)
##   sfx.play_following(&"clank", train, hit_point)   # rides the train as it moves
##
## Players come from fixed pools (flat, 2D and 3D; the positional ones are made
## on first use), so a pile-up of sounds never spawns nodes mid-frame or grows
## without bound. An event's own voice cap gives its oldest sound up to the
## new one; a full pool gives up its oldest sound that is not "important".
## Per-event cooldowns and a per-frame cap keep a burst from stacking.
##
## Every BaseButton that enters the tree clicks when pressed (click_event, or
## back_event for one named like back/cancel/close, or the event in its
## EVENT_META); set NO_CLICK_META on a button to keep it quiet.
##
## Optionally every PopupPanel that enters the tree plays popup_open_event as it
## opens and popup_close_event as it hides (both off by default).
##
## Missing buses are created (bus, with a limiter); a bank entry naming a bus
## the layout lacks plays on `bus` instead, never on Master behind the SFX
## slider's back. Missing files are skipped silently, so a checkout without
## the assets runs quiet rather than erroring.
##
## Meant as an autoload (the README suggests "Sfx"); `WimiSfx.instance` is the
## one in the tree for code that cannot name the autoload.

signal played(event: StringName, player: Node)

## Where a sound plays: flat (UI, player-centric), or placed in 2D or 3D.
enum Space { FLAT, SPACE_2D, SPACE_3D }

## Set on a BaseButton (any value) to keep it from clicking.
const NO_CLICK_META := &"wimi_no_click"
## Set on a BaseButton to the event (String or StringName) it plays when pressed.
const EVENT_META := &"wimi_sfx_event"
const _NEVER := 9223372036854775807

## The WimiSfx last added to the tree (null when none is).
static var instance: WimiSfx
## Every one in the tree, the latest last: when one leaves, the one before it is back.
static var _in_tree: Array[WimiSfx] = []

## Off: play() and its kind do nothing (a dedicated server, a muted test).
@export var enabled: bool = true
## Off: a play does everything but start the sound (voice taken, caps and
## cooldowns counted, played() emitted), so a dedicated server or a headless
## test runs the same logic with nothing sent to the mixer (a sound still
## sounding when the process ends is reported as a leaked resource there).
## The voice is not "playing", so is_busy() and playing_count() say no.
@export var audible: bool = true
## Registers WimiSfxRecipes.events() for every event the game has not defined.
@export var include_example_bank: bool = true
## Seed for variant picks and jitter; 0 picks one at random.
@export var rng_seed: int = 0
## Seconds to hold the tree's exit so the audio thread can let go of the sounds
## still playing: Godot reports each one as leaked when the game quits in the
## middle of it ("ObjectDB instances leaked at exit"). Set it (0.1) on an
## autoload, which only leaves the tree as the game quits: it stops every sound
## in the tree and the wait blocks, so leave it at 0 on a WimiSfx that comes and
## goes with a scene.
@export var exit_wait: float = 0.0

@export_group("Bus")
## The bus every event plays on unless its entry names another.
@export var bus: StringName = &"SFX"
## Creates `bus` when the bus layout lacks it.
@export var create_bus: bool = true
## Volume of a created bus, dB.
@export var bus_volume_db: float = 0.0
## Hard limiter ceiling of a created bus, dB.
@export var limiter_ceiling_db: float = -1.0
## Room reverb on a created bus (0 = none, 0.1 = a light room).
@export_range(0.0, 1.0) var reverb_wet: float = 0.0

@export_group("Voices")
## Flat players, made when this enters the tree.
@export var flat_voices: int = 12
## 2D players, made on the first play_2d().
@export var voices_2d: int = 16
## 3D players, made on the first play_3d().
@export var voices_3d: int = 24
## Plays of one event allowed in one frame (0 = no cap); an entry's
## "max_per_frame" overrides it.
@export var max_per_frame: int = 3
## Voices one event may hold at once (0 = no cap); an entry's "voices" overrides it.
@export var default_voices: int = 0
## Seconds between two plays of one event; an entry's "cooldown" overrides it.
@export var default_cooldown: float = 0.0
## Random +/- share of pitch per play; an entry's "jitter" overrides it.
@export var default_jitter: float = 0.05
## On: an event with several variants never plays the same one twice running
## (the default). Off: every play picks at random from all of them.
@export var avoid_repeats: bool = true
## 3D: full volume within this many metres; an entry's "unit_size"
## overrides it.
@export var unit_size_3d: float = 8.0
## 3D: gone by this distance; an entry's "max_distance" overrides it.
@export var max_distance_3d: float = 220.0
## 3D: the most a sound near the listener is raised, dB. 0 plays it no louder
## than its file; Godot's own AudioStreamPlayer3D default is 3.
@export var max_db_3d: float = 0.0
## 3D: distance muffles a sound above this frequency, Hz (the player's
## attenuation_filter_cutoff_hz; 5000 is Godot's own, higher keeps far sounds
## brighter); an entry's "filter_cutoff_hz" overrides it.
@export var filter_cutoff_hz_3d: float = 5000.0
## 2D: gone by this distance, pixels; an entry's "max_distance" overrides it.
@export var max_distance_2d: float = 2000.0
## 2D: how fast a sound fades with distance (AudioStreamPlayer2D.attenuation:
## 1 is Godot's own fall-off, 0 plays it as loud at max_distance as beside
## the listener).
@export var attenuation_2d: float = 1.0
## 2D: how far a sound off to one side pans (AudioStreamPlayer2D.panning_strength,
## 1 is Godot's own, 0 plays it flat in the middle).
@export_range(0.0, 3.0) var panning_strength_2d: float = 1.0

@export_group("Buttons")
## Makes every BaseButton entering the tree click when pressed.
@export var auto_click_buttons: bool = true
## What a button plays.
@export var click_event: StringName = &"ui_click"
## What a button whose name contains one of back_name_hints plays (when the
## bank has it).
@export var back_event: StringName = &"ui_back"
@export var back_name_hints: PackedStringArray = PackedStringArray(["back", "cancel", "close"])
## What moving the focus from one control to another plays (arrows, Tab, a pad;
## never a mouse press, nor the first control of a screen that opens). Empty: nothing.
@export var focus_event: StringName = &""

@export_group("Popups")
## What a PopupPanel plays as it opens (about_to_popup); empty: nothing.
@export var popup_open_event: StringName = &""
## What a PopupPanel plays as it hides (popup_hide); empty: nothing.
@export var popup_close_event: StringName = &""

var _events: Dictionary = {}
var _streams: Dictionary = {}
var _last_pick: Dictionary = {}
var _flat: Array[Node] = []
var _pool_2d: Array[Node] = []
var _pool_3d: Array[Node] = []
## player -> {"event", "serial", "important", "ends" (usec)}
var _voices: Dictionary = {}
var _serial: int = 0
## player -> the serial of the last sound it played, kept after that sound ends
var _last_serial: Dictionary = {}
var _last_played: Dictionary = {}
var _frame: int = -1
var _frame_counts: Dictionary = {}
var _warned: Dictionary = {}
## button instance id -> the Callable connected to its pressed signal
var _wired: Dictionary = {}
## voice -> {"node": instance id of the node it follows, "local": its place in
## that node's own space (Vector3 or Vector2)}
var _follows: Dictionary = {}
## Instance id of the control that had the focus last (focus_event).
var _focused: int = 0
var _rng := RandomNumberGenerator.new()


func _enter_tree() -> void:
	_in_tree.append(self)
	instance = self


func _ready() -> void:
	# Menus keep clicking while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if rng_seed != 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	if create_bus:
		WimiAudioBus.ensure_sfx_bus(bus, limiter_ceiling_db, reverb_wet, &"Master", bus_volume_db)
	if include_example_bank:
		var examples := WimiSfxRecipes.events()
		for event: StringName in examples:
			if not _events.has(event):
				_events[event] = examples[event]
	_pool(Space.FLAT)
	# Physics runs only while some voice follows a node (play_following).
	set_physics_process(not _follows.is_empty())
	if focus_event != &"":
		get_tree().root.gui_focus_changed.connect(_on_focus_changed)
	if auto_click_buttons or popup_open_event != &"" or popup_close_event != &"":
		get_tree().node_added.connect(_on_node_added)
		_wire_tree(get_tree().root)


func _exit_tree() -> void:
	_in_tree.erase(self)
	if instance == self:
		instance = null if _in_tree.is_empty() else _in_tree.back() as WimiSfx
	var tree := get_tree()
	if tree != null and tree.root.gui_focus_changed.is_connected(_on_focus_changed):
		tree.root.gui_focus_changed.disconnect(_on_focus_changed)
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)
	for id: int in _wired:
		if not is_instance_id_valid(id):
			continue
		var button := instance_from_id(id) as BaseButton
		var call: Callable = _wired[id]
		if button != null and button.pressed.is_connected(call):
			button.pressed.disconnect(call)
	_wired.clear()
	if exit_wait > 0.0 and tree != null:
		# The scenes' own players too: they leave the tree after the autoloads, too late to be waited for.
		for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
			for player: Node in tree.root.find_children("*", kind, true, false):
				player.call("stop")
		OS.delay_msec(int(exit_wait * 1000.0))


# --- the bank --------------------------------------------------------------------

## Adds or replaces `event`. Entry keys (all optional):
##   synth   - a WimiSynth recipe (Dictionary or WimiSynthRecipe), or an Array
##             of them: each one variant
##   takes   - renders each recipe this many times with different noise seeds
##   files   - paths of audio files, one variant each (missing ones skipped)
##   loop    - the files are loops WimiSynth.bake() wrote: play them round
##   set     - [path pattern with one %d / %02d, count]: a numbered run of files
##   streams - AudioStreams, one variant each
##   bus     - the bus it plays on (default: `bus`)
##   db, pitch           - volume offset (dB) and base pitch_scale
##   jitter              - random +/- share of pitch per play
##   volume_jitter_db    - random +/- dB per play
##   fixed               - always the first variant, no jitter (interface sounds)
##   voices              - how many may sound at once; the oldest gives way
##   cooldown            - seconds before it may play again
##   max_per_frame       - plays allowed in one frame
##   important           - never stolen by another event when the pool is full
##   max_distance        - placed sounds (2D, 3D): gone by this distance
##                         (default max_distance_2d / max_distance_3d)
##   unit_size           - 3D: full volume within this many metres
##                         (default unit_size_3d)
##   filter_cutoff_hz    - 3D: distance muffles it above this frequency
##                         (default filter_cutoff_hz_3d)
func add_event(event: StringName, entry: Dictionary) -> void:
	_events[event] = entry
	_streams.erase(event)
	_last_pick.erase(event)


## add_event() for every event -> entry in `bank`.
func add_bank(bank: Dictionary) -> void:
	for event: Variant in bank:
		add_event(StringName(str(event)), bank[event])


func remove_event(event: StringName) -> void:
	_events.erase(event)
	_streams.erase(event)
	_last_pick.erase(event)


func has_event(event: StringName) -> bool:
	return _events.has(event)


## The bank entry of `event` ({} when unknown).
func get_event(event: StringName) -> Dictionary:
	return _events.get(event, {})


## Every event name in the bank.
func event_names() -> Array[StringName]:
	var out: Array[StringName] = []
	for event: StringName in _events:
		out.append(event)
	return out


## Every sound `event` picks from (loaded or rendered on first use).
func variants(event: StringName) -> Array[AudioStream]:
	if not _streams.has(event):
		_streams[event] = _load(event, _events.get(event, {}))
	return _streams[event]


## Loads (or renders) every event's variants now, so no first play of an event
## waits for its files. Call it once the bank is filled, e.g. at startup.
func preload_variants() -> void:
	for event: StringName in _events:
		variants(event)


## One of `event`'s sounds - always the first for a "fixed" one, otherwise at
## random and (with avoid_repeats, the default) never the same twice running -
## or null when it has none. For a
## caller that plays it on a player of its own.
func pick(event: StringName) -> AudioStream:
	if _entry(event).is_empty():
		return null
	var choices := variants(event)
	if choices.is_empty():
		return null
	if bool(_events[event].get("fixed", false)) or choices.size() == 1:
		return choices[0]
	if not avoid_repeats:
		return choices[_rng.randi_range(0, choices.size() - 1)]
	var last: int = int(_last_pick.get(event, -1))
	var index := _rng.randi_range(0, choices.size() - 1)
	if last >= 0:
		index = _rng.randi_range(0, choices.size() - 2)
		if index >= last:
			index += 1
	_last_pick[event] = index
	return choices[index]


# --- playing ---------------------------------------------------------------------

## Plays `event` flat. `volume_db` and `pitch` offset and scale the entry's own.
## Returns the player, or null when nothing played (unknown event, no sound,
## cooldown, frame cap, or every voice protected).
func play(event: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	return _play(event, Space.FLAT, Vector3.ZERO, volume_db, pitch) as AudioStreamPlayer


## play(), starting `from` seconds into the sound (a cue whose moment lies inside it). On its own,
## not a parameter of play(), so a game's subclass that overrides play() keeps working.
func play_from(event: StringName, from: float, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	return _play(event, Space.FLAT, Vector3.ZERO, volume_db, pitch, null, from) as AudioStreamPlayer


## Plays `event` at a 2D position.
func play_2d(event: StringName, position: Vector2, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer2D:
	return _play(event, Space.SPACE_2D, Vector3(position.x, position.y, 0.0), volume_db, pitch) as AudioStreamPlayer2D


## Plays `event` at a 3D position.
func play_3d(event: StringName, position: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer3D:
	return _play(event, Space.SPACE_3D, position, volume_db, pitch) as AudioStreamPlayer3D


## Plays `event` where `at` says: a Vector2 or Node2D (2D), a Vector3 or Node3D
## (3D), anything else flat.
func play_at(event: StringName, at: Variant, volume_db: float = 0.0, pitch: float = 1.0) -> Node:
	if at is Vector2:
		return play_2d(event, at, volume_db, pitch)
	if at is Vector3:
		return play_3d(event, at, volume_db, pitch)
	if at is Node2D:
		return play_2d(event, (at as Node2D).global_position, volume_db, pitch)
	if at is Node3D:
		return play_3d(event, (at as Node3D).global_position, volume_db, pitch)
	return play(event, volume_db, pitch)


## Plays `event` on `node` and keeps it there: the voice follows the node
## every physics frame until it ends, as if it were the node's child, so a
## sound rides whatever made it - a moving train, a turning planet, a running
## enemy. `position` (a global Vector3 for a Node3D, Vector2 for a Node2D)
## pins it to that point of the node, turning and moving with it; null plays
## it at the node's origin. play_at() only places a sound where a node is.
##
## The voice stays in the pool, so caps, stealing and stop() treat it like any
## other. It stops following once it ends, is stopped or taken by another
## sound, or the node leaves the tree (it then plays on where it last was). A
## node that isn't placed (null, a plain Node, one outside the tree) can't be
## followed: the sound plays at `position` (2D or 3D by its type), else flat.
func play_following(event: StringName, node: Node, position: Variant = null, volume_db: float = 0.0,
		pitch: float = 1.0) -> Node:
	if node is Node3D and node.is_inside_tree():
		var at := (node as Node3D).global_position
		if position is Vector3:
			at = position as Vector3
		return _play(event, Space.SPACE_3D, at, volume_db, pitch, node)
	if node is Node2D and node.is_inside_tree():
		var at_2d := (node as Node2D).global_position
		if position is Vector2:
			at_2d = position as Vector2
		return _play(event, Space.SPACE_2D, Vector3(at_2d.x, at_2d.y, 0.0), volume_db, pitch, node)
	if position is Vector3 or position is Vector2:
		return play_at(event, position, volume_db, pitch)
	return play(event, volume_db, pitch)


## The node `player` follows now (see play_following), or null.
func followed_node(player: Node) -> Node:
	if not _follows.has(player):
		return null
	var id: int = int(_follows[player]["node"])
	return instance_from_id(id) as Node if is_instance_id_valid(id) else null


## Stops every sound of `event` (every sound when empty).
func stop(event: StringName = &"") -> void:
	for player: Node in _voices.keys():
		var info: Dictionary = _voices[player]
		if event == &"" or StringName(info["event"]) == event:
			player.call("stop")
			_voices.erase(player)
			_follows.erase(player)


## Forgets when every event last played, so each one may play again at once
## (a cooldown or two sounds in one frame no longer hold a sound back).
func clear_cooldowns() -> void:
	_last_played.clear()
	_frame_counts.clear()


## Sounds playing now, of `event` (of all when empty).
func playing_count(event: StringName = &"") -> int:
	var count := 0
	for player: Node in _voices.keys():
		if is_busy(player) and (event == &"" or StringName(_voices[player]["event"]) == event):
			count += 1
	return count


## Whether a pooled player is still sounding.
func is_busy(player: Node) -> bool:
	if not _voices.has(player):
		return false
	# A voice is busy for as long as it really sounds. Its estimated end (the sound's length plus
	# 20 ms) is not trusted: a late mixer on a loaded machine leaves the voice sounding past it,
	# and freeing it then let a new voice start beside it, above the event's voice cap.
	if bool(player.get("playing")):
		return true
	_voices.erase(player)
	return false


## The pooled players of `space` (flat, 2D, 3D), made if need be.
func voices(space: Space = Space.FLAT) -> Array[Node]:
	return _pool(space)


## A new player outside the pools, set up for `event` (its first variant, bus,
## pitch and volume) - for a loop or a sound the caller keeps and controls. The
## caller adds it to the tree and frees it.
func create_player(event: StringName, space: Space = Space.FLAT) -> Node:
	var entry := _entry(event)
	var player: Node = _make_player(space)
	var choices: Array[AudioStream] = []
	if not entry.is_empty():
		choices = variants(event)
	if not choices.is_empty():
		player.set("stream", choices[0])
	player.set("bus", _bus_for(entry))
	player.set("pitch_scale", maxf(0.05, float(entry.get("pitch", 1.0))))
	player.set("volume_db", float(entry.get("db", 0.0)))
	if space == Space.SPACE_3D:
		_set_reach_3d(player as AudioStreamPlayer3D, entry)
	elif space == Space.SPACE_2D:
		player.set("max_distance", _max_distance(space, entry))
	return player


# --- buttons ---------------------------------------------------------------------

## Makes `button` click when pressed (see the class doc). Wiring a button twice
## does nothing.
func wire_button(button: BaseButton) -> void:
	var id := button.get_instance_id()
	if _wired.has(id) or button.has_meta(NO_CLICK_META):
		return
	if _wired.size() > 512:
		_prune_wired()
	var call := _on_button_pressed.bind(id)
	button.pressed.connect(call)
	_wired[id] = call


## Makes `popup` play popup_open_event as it opens and popup_close_event as
## it hides (see the class doc). Wiring a popup twice does nothing.
func wire_popup(popup: Popup) -> void:
	if not popup.about_to_popup.is_connected(_on_popup_opened):
		popup.about_to_popup.connect(_on_popup_opened)
	if not popup.popup_hide.is_connected(_on_popup_closed):
		popup.popup_hide.connect(_on_popup_closed)


## The event `button` plays when pressed.
func event_for_button(button: BaseButton) -> StringName:
	if button.has_meta(EVENT_META):
		return StringName(str(button.get_meta(EVENT_META)))
	if back_event != &"" and _events.has(back_event):
		var lower := String(button.name).to_lower()
		for hint in back_name_hints:
			if hint != "" and lower.contains(hint):
				return back_event
	return click_event


# --- internals -------------------------------------------------------------------

## `follow`: a node in the tree (Node3D for SPACE_3D, Node2D for SPACE_2D) the
## voice keeps its place on (see play_following). `from`: where in the sound it starts,
## seconds.
func _play(event: StringName, space: Space, where: Vector3, volume_db: float, pitch: float,
		follow: Node = null, from: float = 0.0) -> Node:
	if not enabled:
		return null
	var entry := _entry(event)
	if entry.is_empty() or not _allowed(event, entry):
		return null
	var stream := pick(event)
	if stream == null:
		return null
	var player := _claim(event, space, entry)
	if player == null:
		return null
	# A voice taken from a sound that followed a node follows it no more.
	_follows.erase(player)
	var fixed := bool(entry.get("fixed", false))
	var jitter := 0.0 if fixed else float(entry.get("jitter", default_jitter))
	var volume_jitter := 0.0 if fixed else float(entry.get("volume_jitter_db", 0.0))
	var pitch_scale := maxf(0.05, float(entry.get("pitch", 1.0)) * pitch * (1.0 + _rng.randf_range(-jitter, jitter)))
	player.call("stop")
	player.set("stream", stream)
	player.set("bus", _bus_for(entry))
	player.set("pitch_scale", pitch_scale)
	player.set("volume_db", float(entry.get("db", 0.0)) + volume_db + _rng.randf_range(-volume_jitter, volume_jitter))
	if space == Space.SPACE_2D:
		var player_2d := player as AudioStreamPlayer2D
		player_2d.max_distance = _max_distance(space, entry)
		player_2d.global_position = Vector2(where.x, where.y)
		if follow is Node2D:
			_follows[player] = {"node": follow.get_instance_id(),
				"local": (follow as Node2D).global_transform.affine_inverse() * player_2d.global_position}
	elif space == Space.SPACE_3D:
		var player_3d := player as AudioStreamPlayer3D
		_set_reach_3d(player_3d, entry)
		player_3d.global_position = where
		if follow is Node3D:
			_follows[player] = {"node": follow.get_instance_id(),
				"local": (follow as Node3D).global_transform.affine_inverse() * where}
	if _follows.has(player):
		set_physics_process(true)
	if audible:
		player.call("play", from)
	_serial += 1
	var now := Time.get_ticks_usec()
	var length := stream.get_length() - from
	var ends := _NEVER
	if not _loops(stream) and length > 0.0:
		ends = now + int(length / pitch_scale * 1000000.0) + 20000
	_last_serial[player] = _serial
	_voices[player] = {"event": event, "serial": _serial, "important": bool(entry.get("important", false)), "ends": ends}
	_last_played[event] = now
	_frame_counts[event] = int(_frame_counts.get(event, 0)) + 1
	played.emit(event, player)
	return player


func _entry(event: StringName) -> Dictionary:
	if _events.has(event):
		return _events[event]
	if not _warned.has(event):
		_warned[event] = true
		push_warning("WimiSfx: no event called \"%s\"" % event)
	return {}


## Cooldown and per-frame cap.
func _allowed(event: StringName, entry: Dictionary) -> bool:
	var cooldown := float(entry.get("cooldown", default_cooldown))
	if cooldown > 0.0 and _last_played.has(event):
		if Time.get_ticks_usec() - int(_last_played[event]) < int(cooldown * 1000000.0):
			return false
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_frame_counts.clear()
	var cap := int(entry.get("max_per_frame", max_per_frame))
	return cap <= 0 or int(_frame_counts.get(event, 0)) < cap


## A player for `event`: the oldest of its own once it holds its "voices",
## else the free one that has rested the longest (so a caller still holding the
## player of a sound just over doesn't stop a newer one through it), else the
## oldest one not playing an important sound, else none.
func _claim(event: StringName, space: Space, entry: Dictionary) -> Node:
	var cap := int(entry.get("voices", default_voices))
	var same: Array[Node] = []
	var free_voice: Node = null
	var oldest_minor: Node = null
	for player in _pool(space):
		if not is_busy(player):
			if free_voice == null or int(_last_serial.get(player, 0)) < int(_last_serial.get(free_voice, 0)):
				free_voice = player
			continue
		var info: Dictionary = _voices[player]
		if StringName(info["event"]) == event:
			same.append(player)
		if not bool(info["important"]) and (oldest_minor == null or int(info["serial"]) < _serial_of(oldest_minor)):
			oldest_minor = player
	if cap > 0 and same.size() >= cap:
		var oldest: Node = same[0]
		for player in same:
			if _serial_of(player) < _serial_of(oldest):
				oldest = player
		return oldest
	if free_voice != null:
		return free_voice
	return oldest_minor


func _serial_of(player: Node) -> int:
	return int(_voices[player]["serial"]) if _voices.has(player) else -1


func _pool(space: Space) -> Array[Node]:
	var pool := _flat
	var size := flat_voices
	if space == Space.SPACE_2D:
		pool = _pool_2d
		size = voices_2d
	elif space == Space.SPACE_3D:
		pool = _pool_3d
		size = voices_3d
	if pool.is_empty():
		for i in maxi(size, 1):
			var player := _make_player(space)
			player.name = "%s%d" % [["Flat", "Voice2D", "Voice3D"][space], i]
			add_child(player)
			player.connect("finished", _on_voice_finished.bind(player))
			pool.append(player)
	return pool


func _make_player(space: Space) -> Node:
	if space == Space.SPACE_2D:
		var player_2d := AudioStreamPlayer2D.new()
		player_2d.max_distance = max_distance_2d
		player_2d.attenuation = attenuation_2d
		player_2d.panning_strength = panning_strength_2d
		player_2d.bus = bus
		return player_2d
	if space == Space.SPACE_3D:
		var player_3d := AudioStreamPlayer3D.new()
		player_3d.unit_size = unit_size_3d
		player_3d.max_distance = max_distance_3d
		# max_db_3d 0: Godot's default (+3) makes a sound next to the listener
		# louder than its file.
		player_3d.max_db = max_db_3d
		player_3d.attenuation_filter_cutoff_hz = filter_cutoff_hz_3d
		player_3d.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		player_3d.bus = bus
		return player_3d
	var player := AudioStreamPlayer.new()
	player.bus = bus
	return player


func _bus_for(entry: Dictionary) -> StringName:
	var wanted := StringName(str(entry.get("bus", bus)))
	if AudioServer.get_bus_index(wanted) >= 0:
		return wanted
	return bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"


## How far a placed sound of `entry` carries in `space`.
func _max_distance(space: Space, entry: Dictionary) -> float:
	var fallback := max_distance_2d if space == Space.SPACE_2D else max_distance_3d
	return float(entry.get("max_distance", fallback))


## How `player` carries a placed sound of `entry`: set on every play, since a
## pooled voice still has what the sound before it asked for.
func _set_reach_3d(player: AudioStreamPlayer3D, entry: Dictionary) -> void:
	player.max_distance = _max_distance(Space.SPACE_3D, entry)
	player.unit_size = float(entry.get("unit_size", unit_size_3d))
	player.attenuation_filter_cutoff_hz = float(entry.get("filter_cutoff_hz", filter_cutoff_hz_3d))


static func _loops(stream: AudioStream) -> bool:
	if stream is AudioStreamWAV:
		return (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	return "loop" in stream and bool(stream.get("loop"))


func _load(event: StringName, entry: Dictionary) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	if entry.has("synth"):
		var spec: Variant = entry["synth"]
		var recipes: Array = spec if spec is Array else [spec]
		var takes := maxi(1, int(entry.get("takes", 1)))
		for index in recipes.size():
			var recipe := WimiSynth.recipe_dict(recipes[index])
			if recipe.is_empty():
				continue
			for take in takes:
				var made := recipe
				if take > 0:
					made = recipe.duplicate(true)
					made["seed"] = int(recipe.get("seed", 1)) + take * 101
				out.append(WimiSynth.stream(made, "%s_%d_%d" % [event, index, take]))
	var paths: Array[String] = []
	var numbered: Variant = entry.get("set", [])
	if numbered is Array and (numbered as Array).size() >= 2:
		var pattern := str(numbered[0])
		for i in int(numbered[1]):
			paths.append(pattern % (i + 1))
	var files: Variant = entry.get("files", [])
	if files is Array or files is PackedStringArray:
		for path: Variant in files:
			paths.append(str(path))
	for path in paths:
		if ResourceLoader.exists(path):
			var loaded := load(path) as AudioStream
			if loaded != null:
				if bool(entry.get("loop", false)) and loaded is AudioStreamWAV:
					WimiSynth.loop_baked(loaded as AudioStreamWAV)
				out.append(loaded)
	var given: Variant = entry.get("streams", [])
	if given is Array:
		for stream: Variant in given:
			if stream is AudioStream:
				out.append(stream)
	return out


func _on_voice_finished(player: Node) -> void:
	_voices.erase(player)
	_follows.erase(player)


func _physics_process(_delta: float) -> void:
	_update_follows()


## Moves every voice that follows a node to its place on that node; drops
## the ones that have ended or whose node is gone or out of the tree.
func _update_follows() -> void:
	for player: Node in _follows.keys():
		var info: Dictionary = _follows[player]
		var id: int = int(info["node"])
		var node: Node = instance_from_id(id) as Node if is_instance_id_valid(id) else null
		if node == null or not node.is_inside_tree() or not is_busy(player):
			_follows.erase(player)
			continue
		var local: Variant = info["local"]
		if node is Node3D and player is AudioStreamPlayer3D:
			(player as AudioStreamPlayer3D).global_position = (node as Node3D).global_transform * (local as Vector3)
		elif node is Node2D and player is AudioStreamPlayer2D:
			(player as AudioStreamPlayer2D).global_position = (node as Node2D).global_transform * (local as Vector2)
	if _follows.is_empty():
		set_physics_process(false)


func _on_node_added(node: Node) -> void:
	_wire_node(node)


func _wire_node(node: Node) -> void:
	if node is BaseButton:
		if auto_click_buttons:
			wire_button(node as BaseButton)
	elif node is PopupPanel:
		wire_popup(node as PopupPanel)


func _wire_tree(node: Node) -> void:
	for child in node.get_children():
		_wire_node(child)
		_wire_tree(child)


## A control that takes over from one still on screen was moved to; one whose
## predecessor is gone or hidden is where a new screen starts.
func _on_focus_changed(control: Control) -> void:
	var last := instance_from_id(_focused) as Control if is_instance_id_valid(_focused) else null
	_focused = control.get_instance_id()
	if last == null or last == control or not last.is_visible_in_tree() or control.has_meta(NO_CLICK_META):
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		play(focus_event)


func _on_popup_opened() -> void:
	if popup_open_event != &"":
		play(popup_open_event)


func _on_popup_closed() -> void:
	if popup_close_event != &"":
		play(popup_close_event)


func _on_button_pressed(id: int) -> void:
	if not is_instance_id_valid(id):
		return
	var button := instance_from_id(id) as BaseButton
	if button == null or button.has_meta(NO_CLICK_META):
		return
	play(event_for_button(button))


func _prune_wired() -> void:
	for id: int in _wired.keys():
		if not is_instance_id_valid(id):
			_wired.erase(id)
