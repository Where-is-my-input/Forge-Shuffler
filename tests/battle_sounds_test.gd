extends WimiTestCase
## The battle's sounds (N17): every one comes from the team, from a recipe or
## from a credited source; each battle and game over moment plays its sound
## through the "Sfx" autoload (wimi_audio's WimiSfx) with a loaded stream; the
## baked synth files are those of today's recipes; and each sound sits where
## BattleSounds.LEVEL_DB puts it in the mix. The menus' buttons click, Back lower, and
## no other button does (N21).

## Every hit is louder than any card by at least this much.
const CARDS_UNDER_HITS_DB := 6.0
## The forge's sounds are this close to its hammers.
const FORGE_NEAR_HAMMERS_DB := 3.0

## How many sounds each event picks from.
const VARIANTS := {
	BattleSounds.HURT: 1,
	BattleSounds.ENEMY_HIT: 3,
	BattleSounds.BLOCK: 2,
	BattleSounds.BLOCK_BREAK: 2,
	BattleSounds.HEAL: 2,
	BattleSounds.MISS: 3,
	BattleSounds.CARD_DEAL: 3,
	BattleSounds.CARD_PLAY: 2,
	BattleSounds.SHUFFLE: 1,
	BattleSounds.UNLOCK: 1,
	BattleSounds.FLIP: 2,
	BattleSounds.REFUSE: 1,
	BattleSounds.ORE_TICK: 1,
	BattleSounds.MENU_CLICK: 1,
	BattleSounds.MENU_BACK: 1,
	BattleSounds.GAME_OVER: 1,
	BattleSounds.GAME_OVER_VOICE: 1,
}
## Each file's level plus its event's "db" lands this close to LEVEL_DB.
const LEVEL_TOLERANCE_DB := 1.0

var _errors: WimiErrorLog = WimiErrorLog.new()
var _played: Array[StringName] = []
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	_played.clear()
	Sfx.played.connect(_on_played)
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Sfx.played.disconnect(_on_played)
	Sfx.stop()
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	Engine.time_scale = 1.0
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "no script or engine errors: %s" % "\n".join(errors))


func _on_played(event: StringName, player: Node) -> void:
	_played.append(event)
	var stream: Variant = player.get("stream")
	var length: float = 0.0
	if stream is AudioStream:
		var sound: AudioStream = stream
		length = sound.get_length()
	check(length > 0.05, "%s plays a loaded sound (%.2f s)" % [event, length])


## Every file `entry` (a WimiSfx bank entry) names, "files" and "set" alike.
func _files(entry: Dictionary) -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	var files: Array = entry.get("files", [])
	for path: Variant in files:
		paths.append(str(path))
	var numbered: Array = entry.get("set", [])
	if numbered.size() >= 2:
		var pattern: String = numbered[0]
		var count: int = numbered[1]
		for i: int in count:
			paths.append(pattern % (i + 1))
	return paths


## Every file under `dir`, recursively, as res:// paths.
func _files_under(dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(dir):
		out.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_files_under(dir.path_join(sub)))
	return out


func test_every_sound_file_is_credited() -> void:
	var credits: String = FileAccess.get_file_as_string("res://CREDITS.md")
	check(not credits.is_empty(), "CREDITS.md reads")
	var sounds: int = 0
	for path: String in _files_under("res://sfx"):
		if not path.get_extension() in ["wav", "ogg", "mp3"]:
			continue
		sounds += 1
		var named: String = "`%s`" % path.trim_prefix("res://")
		check(credits.contains(named), "CREDITS.md names %s" % named)
	check(sounds >= 20, "the sounds in sfx/ were found (%d)" % sounds)
	check(not credits.contains("to be replaced"), "no sound in CREDITS.md is waiting to be replaced")
	check(not credits.contains("not credited"), "no sound in CREDITS.md is uncredited")


func test_every_event_loads_its_sounds() -> void:
	for event: StringName in VARIANTS:
		check(Sfx.has_event(event), "the Sfx bank has %s" % event)
		var sounds: Array[AudioStream] = Sfx.variants(event)
		var wanted: int = VARIANTS[event]
		check_eq(sounds.size(), wanted, "%s picks from %d sounds" % [event, wanted])
		for sound: AudioStream in sounds:
			check(sound.get_length() > 0.1, "%s: a sound of %.2f s" % [event, sound.get_length()])
	check(not Sfx.has_event(&"ui_click"), "the library's example sounds stay out")


## The 3-minute music is by far the biggest file of the web download.
func test_the_battle_music_is_compressed() -> void:
	var music: AudioStreamWAV = load("res://sfx/forging_flames.wav") as AudioStreamWAV
	check_eq(music.format, AudioStreamWAV.FORMAT_QOA, "imported as QOA")
	check(music.data.size() < 8 * 1024 * 1024, "in under 8 MB (%.1f MB)" % (music.data.size() / 1048576.0))
	check_near(music.get_length(), 184.08, 0.1, "all of it")
	check(music.stereo and music.mix_rate == 44100, "in stereo, at 44.1 kHz")


func test_baked_sounds_match_their_recipes() -> void:
	var manifest: ConfigFile = ConfigFile.new()
	check_eq(manifest.load(BattleSounds.MANIFEST), OK, "the bake's manifest reads")
	var engine_version: int = manifest.get_value("baked", "engine_version", -1)
	check_eq(engine_version, WimiSynth.ENGINE_VERSION, "baked with today's WimiSynth")
	var recipes: Dictionary = BattleSounds.all()
	for key: Variant in recipes:
		var sound: String = str(key)
		var baked: String = manifest.get_value("fingerprints", sound, "")
		check_eq(baked, WimiSynth.fingerprint(recipes[key]),
			"%s.wav is baked from today's recipe (run tools/bake_sounds.gd after changing one)" % sound)
		check(ResourceLoader.exists(BattleSounds.SYNTH_DIR.path_join(sound + ".wav")), "%s.wav is there" % sound)
	for path: String in _files_under(BattleSounds.SYNTH_DIR):
		if path.get_extension() == "wav":
			check(recipes.has(StringName(path.get_file().get_basename())), "%s comes from a recipe" % path)


func test_each_sound_sits_at_its_level() -> void:
	var bank: Dictionary = BattleSounds.bank()
	for event: StringName in BattleSounds.LEVEL_DB:
		var entry: Dictionary = bank[event]
		var gain: float = entry.get("db", 0.0)
		var target: float = BattleSounds.LEVEL_DB[event]
		var paths: PackedStringArray = _files(entry)
		check(not paths.is_empty(), "%s has files" % event)
		for path: String in paths:
			var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
			if not check(wav != null and wav.format == AudioStreamWAV.FORMAT_16_BITS, "%s reads as 16-bit PCM" % path):
				continue
			var level: Dictionary = WimiSynth.analyze(wav)
			var loudness: float = level["loudness_db"]
			var peak: float = level["peak_db"]
			check_near(loudness + gain, target, LEVEL_TOLERANCE_DB, "%s plays at %.1f dB (wanted %.1f)" % [path, loudness + gain, target])
			check(peak + gain < -1.0, "%s peaks under -1 dBFS as played (%.1f)" % [path, peak + gain])


func test_the_cards_are_quieter_than_the_hits() -> void:
	for card_event: StringName in [BattleSounds.CARD_DEAL, BattleSounds.CARD_PLAY, BattleSounds.SHUFFLE]:
		for hit: StringName in [BattleSounds.HURT, BattleSounds.ENEMY_HIT, BattleSounds.BLOCK, BattleSounds.BLOCK_BREAK, BattleSounds.MISS]:
			var card_level: float = BattleSounds.LEVEL_DB[card_event]
			var hit_level: float = BattleSounds.LEVEL_DB[hit]
			check(card_level <= hit_level - CARDS_UNDER_HITS_DB + 0.01, "%s (%.1f dB) is well under %s (%.1f dB)" % [card_event, card_level, hit, hit_level])


func test_the_ticks_and_clicks_are_quieter_than_the_cards() -> void:
	for soft: StringName in [BattleSounds.ORE_TICK, BattleSounds.MENU_CLICK, BattleSounds.MENU_BACK]:
		for card_event: StringName in [BattleSounds.CARD_DEAL, BattleSounds.CARD_PLAY, BattleSounds.SHUFFLE]:
			var soft_level: float = BattleSounds.LEVEL_DB[soft]
			var card_level: float = BattleSounds.LEVEL_DB[card_event]
			check_lt(soft_level, card_level, "%s is under %s" % [soft, card_event])


## Presses every button under `scene`, whatever it does left out, and checks that it
## plays what `sounds` has for its name; a button that isn't there must be silent.
func _check_buttons(scene: Node, sounds: Dictionary[String, StringName]) -> void:
	var found: Dictionary[String, bool] = {}
	for node: Node in scene.find_children("*", "BaseButton", true, false):
		var button: BaseButton = node as BaseButton
		for connection: Dictionary in button.pressed.get_connections():
			var does: Callable = connection["callable"]
			if does.get_object() != Sfx:
				button.pressed.disconnect(does)
		var wanted: Array[StringName] = []
		var key: String = String(button.name)
		if sounds.has(key):
			wanted.append(sounds[key])
		found[key] = true
		_played.clear()
		button.pressed.emit()
		check_eq(_played, wanted, "%s: %s plays %s" % [scene.name, scene.get_path_to(button), wanted])
		# The player caps how often a sound starts in one frame.
		await frames(1)
	for key: String in sounds:
		check(found.has(key), "%s: %s was pressed" % [scene.name, key])


func test_the_menus_click_and_nothing_else_does() -> void:
	var click: StringName = BattleSounds.MENU_CLICK
	var back: StringName = BattleSounds.MENU_BACK
	var menu: MainMenu = add_node((load("res://Scenes/main_menu.tscn") as PackedScene).instantiate()) as MainMenu
	await frames(1)
	# Esc and a pad's B press the page's Back, and sound like it.
	menu.how_to_play.open(menu.btn_how_to_play)
	_played.clear()
	menu.how_to_play.back_navigation.handle_back()
	check(not menu.how_to_play.visible, "back closes How to play")
	check_eq(_played, [back] as Array[StringName], "with the lower click")
	await frames(1)
	await _check_buttons(menu, {"btnPlay": click, "btnHowToPlay": click, "btnCredits": click, "BackButton": back})
	menu.queue_free()
	var credits: Node = add_node((load("res://Scenes/credits.tscn") as PackedScene).instantiate())
	await frames(1)
	await _check_buttons(credits, {"btnBack": back})
	credits.queue_free()

	Global.rng = RandomNumberGenerator.new()
	Global.rng.seed = 1
	var battle: BattleScene = add_node((load("res://Scenes/main.tscn") as PackedScene).instantiate()) as BattleScene
	await settle()
	# With the forge open its cards have their buttons too.
	battle.endFloor(true)
	await settle()
	check_eq(battle.forge.getSlots().size(), BattleRules.DECK_SIZE, "every card is in the forge")
	await _check_buttons(battle, {"ResumeButton": click, "HowToPlayButton": click, "MainMenuButton": click,
			"BackButton": back, "btnRestart": click, "btnMainMenu": click})



## The hammers are the forge cards' own players, at the view's corner: as loud as
## their files, less the player's volume and the way to the middle of the view.
func test_the_forges_sounds_sit_with_its_hammers() -> void:
	var card: Card = add_node((load("res://Scenes/card.tscn") as PackedScene).instantiate()) as Card
	var total: float = 0.0
	var hammers: Array[AudioStreamPlayer2D] = [card.aud_forging, card.aud_forging_2, card.aud_forging_3, card.aud_forging_4]
	for hammer: AudioStreamPlayer2D in hammers:
		var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(hammer.stream.resource_path))
		var level: Dictionary = WimiSynth.analyze(wav)
		var loudness: float = level["loudness_db"]
		var far: float = pow(1.0 - Vector2(576, 324).length() / hammer.max_distance, hammer.attenuation)
		total += loudness + hammer.volume_db + linear_to_db(far)
	var hammers_db: float = total / hammers.size()
	for event: StringName in [BattleSounds.UNLOCK, BattleSounds.FLIP, BattleSounds.REFUSE]:
		var level_db: float = BattleSounds.LEVEL_DB[event]
		check_near(level_db, hammers_db, FORGE_NEAR_HAMMERS_DB, "%s sits with the hammers" % event)


func test_each_battle_moment_plays_its_sound() -> void:
	Global.rng = RandomNumberGenerator.new()
	Global.rng.seed = 1
	var scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
	var battle: BattleScene = add_node(scene.instantiate()) as BattleScene
	check(await wait_until(func() -> bool: return battle.player.cards.phase == HandCards.Phase.READY), "the hand is dealt")
	check_eq(_played, [BattleSounds.CARD_DEAL, BattleSounds.CARD_DEAL, BattleSounds.CARD_DEAL] as Array[StringName], "a card sound for each card dealt")
	var player: Player = battle.player
	var state: PlayerState = battle.battle.player
	var enemy: Enemy = battle.get_node("GameScene/Enemies").get_child(0) as Enemy

	var others: Array[String] = []
	for node: Node in battle.find_children("*", "AudioStreamPlayer2D", true, false):
		if node.name != &"BackgroundSong" and not String(node.name).begins_with("audForging"):
			others.append(String(node.name))
	check_eq(others, [] as Array[String], "the battle's sounds play through Sfx, not players of their own")

	var cases: Array[Array] = [
		["the enemy misses", 0, 0, false, [BattleSounds.MISS]],
		["a hit takes HP", 0, 3, false, [BattleSounds.HURT]],
		["a hit glances off the block", 3, 2, false, [BattleSounds.BLOCK]],
		["a hit takes the last block", 1, 1, false, [BattleSounds.BLOCK, BattleSounds.BLOCK_BREAK]],
		["a hit breaks the block", 2, 6, true, [BattleSounds.BLOCK_BREAK]],
	]
	for case: Array in cases:
		var label: String = case[0]
		state.block = case[1]
		var damage: int = case[2]
		var breaks: bool = case[3]
		var hit: Dictionary = BattleRules.preview_hit(state, damage, breaks)
		_played.clear()
		var hurt: bool = player.showHit(hit)
		check_eq(hurt, hit["damage"] > 0, "%s: shakes only when it takes HP" % label)
		var wanted: Array[StringName] = []
		var sounds: Array = case[4]
		wanted.assign(sounds)
		check_eq(_played, wanted, "%s: plays %s" % [label, wanted])
		await frames(1)

	_played.clear()
	player.showBlock()
	check_eq(_played, [BattleSounds.BLOCK] as Array[StringName], "block goes up: the shield sound")
	await frames(1)
	_played.clear()
	player.showHeal({"heal_gained": 2})
	check_eq(_played, [BattleSounds.HEAL] as Array[StringName], "a heal: the heal sound")
	await frames(1)
	_played.clear()
	enemy.showHit({"power": 1, "magic_multiplier": 1.0, "enemy_damage": 1, "enemy_dies": false})
	check_eq(_played, [BattleSounds.ENEMY_HIT] as Array[StringName], "a card hits the enemy: the blade")
	await frames(1)

	_played.clear()
	player.endTurn(player.cards.get_child(0) as Card, Callable())
	check_eq(_played, [BattleSounds.CARD_PLAY] as Array[StringName], "a card played: one flick for the whole hand")
	player.cards.finishMotion()
	while not battle.battle.draw_pile.is_empty():
		player.draw(BattleRules.HAND_SIZE)
		battle.battle.discard_hand()
		player.cards.killCards()
	_played.clear()
	player.draw(BattleRules.HAND_SIZE)
	check_eq(_played, [BattleSounds.SHUFFLE] as Array[StringName], "the discard pile goes back into the deck: a riffle")
	player.cards.finishMotion()
	await frames(1)

	var heard: Dictionary = {}
	for i: int in 64:
		_played.clear()
		battle.gameOver()
		check_eq(_played.size(), 1, "game over plays one sound")
		if _played.size() == 1:
			heard[_played[0]] = true
		await frames(1)
		if heard.size() == 2:
			break
	check(heard.has(BattleSounds.GAME_OVER), "game over can play the forge going cold")
	check(heard.has(BattleSounds.GAME_OVER_VOICE), "game over can play the voice clip")
	for event: StringName in heard:
		check(event in [BattleSounds.GAME_OVER, BattleSounds.GAME_OVER_VOICE], "game over plays only its own sounds")
