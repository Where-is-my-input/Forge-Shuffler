extends WimiTestCase
## N20a: the battle in a 3D room. In the real battle scene, for all 12 enemies: the points
## the flat effects use are where the 3D camera sees the figure, and its attack comes
## nearer without leaving the view; one figure an enemy, and none left behind; the 3D
## picture fills the view at either size, is drawn at most 30 times a second, still while a
## hit holds the game and not at all under the forge; and only the small drawings are loaded.

const KINDS: Array[String] = ["Chupa-Cu", "Greato Doggo", "Samara", "Orc"]
const BIG_DRAWINGS: Array[String] = ["chupa_cu", "chupa_cu2", "chupa_cu3", "GreatoDoggo", "GreatoDoggo2", "GreatoDoggo3",
	"mina_maluca", "samara", "samara2", "samara3", "orc", "orc2", "orc3"]

var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	await wait_until(func() -> bool: return not WimiHitStop.is_active())
	Engine.time_scale = 1.0
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "no script or engine errors: %s" % "\n".join(errors))


# --- Helpers -----------------------------------------------------------------

## A battle with its hand dealt and its camera at rest.
func _open_battle() -> BattleScene:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	Global.rng = rng
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	battle.player.cards.finishMotion()
	battle.stage.driftStrength = 0.0
	battle.stage.redraw()
	await tree.process_frame
	return battle


func _close(battle: BattleScene) -> void:
	battle.queue_free()
	await tree.process_frame


## Makes the battle's enemy this one, at rest. Returns its name.
func _become(battle: BattleScene, kind: int, variant: int) -> String:
	battle.battle.enemy.kind = kind as EnemyData.Kind
	battle.battle.enemy.variant = variant
	battle.enemies.current().setup(battle.battle.enemy)
	return "%s %d" % [KINDS[kind], variant + 1]


## Where the 3D camera itself sees this point of the room, on the screen.
func _seen(stage: BattleStage, point: Vector3) -> Vector2:
	return stage.picture.position + (stage.camera.unproject_position(point) - Vector2(stage.view.size) * 0.5) * stage.picture.scale


func _figures(battle: BattleScene) -> int:
	return battle.stage.figures.get_children().filter(func(figure: Node) -> bool: return not figure.is_queued_for_deletion()).size()


## Waits this long by the real clock, whatever the game's does.
func _real(seconds: float) -> void:
	await tree.create_timer(seconds, true, false, true).timeout


# --- The screen and the room ---------------------------------------------------

func test_the_points_on_screen_are_where_the_camera_sees_the_enemy() -> void:
	var battle: BattleScene = await _open_battle()
	var enemy: Enemy = battle.enemies.current()
	for kind: int in 4:
		for variant: int in 3:
			var label: String = _become(battle, kind, variant)
			var figure: EnemyFigure = enemy.figure
			check(enemy.atRest(), "%s stands in its place" % label)
			check_lt(_seen(battle.stage, figure.cutout.global_position).distance_to(enemy.middle()), 2.0, "%s: its middle" % label)
			check_lt(_seen(battle.stage, figure.global_position).distance_to(Enemy.REST_FEET), 2.0, "%s: its feet" % label)
			var head: Vector2 = _seen(battle.stage, figure.global_position + Vector3(0.0, figure.size.y, 0.0))
			check_near(Enemy.REST_FEET.y - head.y, EnemyFigure.TALL[kind as EnemyData.Kind], 2.0, "%s: as tall as it should look" % label)
			enemy.fall = 1.0
			check_lt(_seen(battle.stage, figure.cutout.global_position).distance_to(enemy.fallenAt()), 2.0, "%s: where it falls to" % label)
			enemy.fall = 0.0


func test_the_lunge_comes_nearer_and_stays_in_view() -> void:
	var battle: BattleScene = await _open_battle()
	var stage: BattleStage = battle.stage
	var enemy: Enemy = battle.enemies.current()
	var view: Rect2 = Rect2(Vector2.ZERO, BattleStage.VIEW)
	for kind: int in 4:
		for variant: int in 3:
			var label: String = _become(battle, kind, variant)
			var figure: EnemyFigure = enemy.figure
			var rest: float = stage.depthOf(figure.position)
			var tall: float = EnemyFigure.TALL[kind as EnemyData.Kind]
			enemy.lunge = Enemy.DRAWN_BACK
			enemy.lungeSize = Enemy.DRAWN_BACK_SIZE
			check_gt(stage.depthOf(figure.position), rest * 1.05, "%s draws back into the room" % label)
			enemy.reach()
			var near: float = stage.depthOf(figure.position)
			check_between(near, 1.0, rest * 0.75, "%s comes nearer, not into the camera" % label)
			check_near(figure.position.y, 0.0, 0.0001, "%s: along the floor" % label)
			var feet: Vector2 = _seen(stage, figure.position)
			var head: Vector2 = _seen(stage, figure.position + Vector3(0.0, figure.size.y * figure.scaled, 0.0))
			check(view.has_point(feet) and view.has_point(head), "%s: head to foot in view (%s, %s)" % [label, head, feet])
			check_near(feet.y - head.y, tall * Enemy.REACH_SIZE, tall * 0.08, "%s: as big as the lunge says" % label)
			enemy.rest()
			check(enemy.atRest(), "%s is back" % label)


# --- One figure an enemy -----------------------------------------------------------

func test_every_enemy_takes_its_figure_with_it() -> void:
	var battle: BattleScene = await _open_battle()
	check_eq(_figures(battle), 1, "one as the battle opens")
	var first: EnemyFigure = battle.enemies.current().figure
	battle._on_btn_restart_pressed()
	await tree.process_frame
	check(not is_instance_valid(first), "Restart: the old one is gone")
	check_eq(_figures(battle), 1, "and there is one")
	battle.enemies.current().fall = 1.0
	battle.endFloor(true)
	await tree.process_frame
	check_eq(_figures(battle), 0, "a kill, then the forge: none")
	battle.continueGameScene()
	await tree.process_frame
	check_eq(_figures(battle), 1, "the next floor: one")
	var last: EnemyFigure = battle.enemies.current().figure
	await _close(battle)
	check(not is_instance_valid(last), "leaving the battle: none")


## What a battle leaves behind when it is left: nothing that adds up.
func test_battles_leave_nothing_behind() -> void:
	var counts: Array[Vector3i] = []
	for i: int in 5:
		var battle: BattleScene = await _open_battle()
		battle._on_btn_restart_pressed()
		await tree.process_frame
		await _close(battle)
		await _real(0.1)
		counts.append(Vector3i(roundi(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			roundi(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			roundi(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))))
	check_eq(counts[4], counts[2], "nodes, orphans and resources after the fifth, as after the third: %s" % [counts])


# --- The picture -------------------------------------------------------------------

func test_either_size_fills_the_view_and_a_shake() -> void:
	var battle: BattleScene = await _open_battle()
	var stage: BattleStage = battle.stage
	var shake: Vector2 = Vector2.ONE * battle.camera.shake.max_offset_2d
	var needed: Rect2 = Rect2(Vector2.ZERO, BattleStage.VIEW).grow_individual(shake.x, shake.y, shake.x, shake.y)
	var spots: Array[Vector2] = []
	for pixel: int in [3, 2]:
		stage.pixelSize = pixel
		check_eq((Vector2i(BattleStage.VIEW) + Vector2i.ONE * BattleStage.MARGIN * 2) % pixel, Vector2i.ZERO, "%d: whole pixels" % pixel)
		var shown: Vector2 = Vector2(stage.view.size) * stage.picture.scale
		check(Rect2(stage.picture.position - shown * 0.5, shown).encloses(needed), "%d: the picture covers the view, shaken too" % pixel)
		spots.append(_seen(stage, Vector3(1.0, 2.0, 0.5)))
	check_lt(spots[0].distance_to(spots[1]), 1.0, "and shows the same room at both")


func test_the_forge_stops_the_drawing() -> void:
	var battle: BattleScene = await _open_battle()
	var stage: BattleStage = battle.stage
	var before: int = stage.picturesAsked
	await _real(0.5)
	check_between(stage.picturesAsked - before, 3, 20, "a battle is drawn, about 30 times a second at most")
	battle.openForge()
	before = stage.picturesAsked
	await _real(0.3)
	check_eq(stage.picturesAsked, before, "not under the forge")
	battle.continueGameScene()
	check_gt(stage.picturesAsked, before, "and at once when it closes")


func test_a_hit_shows_while_it_holds_the_game_still() -> void:
	var battle: BattleScene = await _open_battle()
	var stage: BattleStage = battle.stage
	Engine.time_scale = 0.0001
	# The frame under way still has its full step: from the next on, the clock stands.
	for i: int in 3:
		await tree.process_frame
	stage._since = 0.0
	stage.redraw()
	var before: int = stage.picturesAsked
	battle.enemies.current().flash()
	for i: int in 2:
		await tree.process_frame
	check_gt(stage.picturesAsked, before, "the flash is drawn within two frames")
	before = stage.picturesAsked
	battle.enemies.current().lungeHome(false)
	for i: int in 2:
		await tree.process_frame
	check_gt(stage.picturesAsked, before, "and so is the moment its own hit lands")
	before = stage.picturesAsked
	await _real(0.3)
	check_gt(stage.picturesAsked - before, 2, "and the drawing goes on by the real clock")


# --- Made ready behind the main menu ------------------------------------------------

func test_the_menu_makes_the_battle_ready_once() -> void:
	Global.battleScene = null
	for time: int in 2:
		var menu: Node = add_node((load("res://Scenes/main_menu.tscn") as PackedScene).instantiate())
		var stages: Array[Node] = menu.find_children("*", "BattleStage", true, false)
		check_eq(stages.size(), 1 if time == 0 else 0, "menu %d: the room is there to be drawn, the first time only" % time)
		for stage: Node in stages:
			check_gt((stage as BattleStage).picturesAsked, 0, "and it is drawn")
			check_lt((stage as BattleStage).z_index, (menu.get_node("sprBackground") as Node2D).z_index, "behind the menu's picture")
		check(Global.battleScene != null, "the battle is loaded")
		for i: int in 5:
			await tree.process_frame
		check(menu.find_children("*", "BattleStage", true, false).is_empty(), "and the room is gone again")
		menu.queue_free()
		await tree.process_frame


# --- The drawings ------------------------------------------------------------------

func test_a_battle_loads_the_small_drawings_only() -> void:
	var battle: BattleScene = await _open_battle()
	var pictures: Dictionary[String, bool] = {}
	for kind: int in 4:
		for variant: int in 3:
			var label: String = _become(battle, kind, variant)
			var shown: Array = EnemyFigure.PICTURES[kind as EnemyData.Kind][variant]
			check(not shown.is_empty(), "%s has its small copy" % label)
			for picture: Texture2D in shown:
				check_eq(maxi(picture.get_width(), picture.get_height()), 256, "%s: 256 pixels" % label)
				pictures[picture.resource_path] = true
	check_eq(pictures.size(), BIG_DRAWINGS.size(), "a copy of every drawing, each used once")
	for drawing: String in BIG_DRAWINGS:
		check(ResourceLoader.exists("res://Art/%s.png" % drawing), "%s is still in Art/" % drawing)
		check(not ResourceLoader.has_cached("res://Art/%s.png" % drawing), "%s, full size, isn't loaded" % drawing)
