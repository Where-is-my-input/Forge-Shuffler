extends WimiTestCase
## N20b: the enemies that are 3D models, every kind in EnemyFigure.MODELS. Each has its five
## takes, bones that move in all of them, and a picture for each of its three. In the real
## battle scene: it plays what Enemy is doing and goes back to its idle by itself; its blow is
## at its furthest as the hit lands; a big hit holds it still; it stands clear of its panel, in
## the slash's way, with the damage popping on it; and a hit, its own death, Restart, the
## next floor and the main menu, all in the middle of its attack, leave it as they should.

const KINDS: Array[String] = ["Chupa-Cu", "Greato Doggo", "Samara", "Orc"]
const TAKES: Array[StringName] = [EnemyFigure.IDLE, EnemyFigure.DRAW_BACK, EnemyFigure.STRIKE, EnemyFigure.HIT, EnemyFigure.FALL]
const MAIN_MENU: String = "res://Scenes/main_menu.tscn"
## A take is looked at this many times from its start to its end.
const LOOKS: int = 12
## How far a flame of the Orc moves at the least from one look to the next, in its metres.
const STIRS: float = 0.001
## How long an attack takes here to land, in game seconds.
const WIND_UP: float = 0.6

var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_scene: Node
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant


func before_each() -> void:
	_original_scene = tree.current_scene
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	await wait_until(func() -> bool: return not WimiHitStop.is_active())
	Engine.time_scale = 1.0
	if tree.current_scene != _original_scene:
		var left: Node = tree.current_scene
		tree.current_scene = _original_scene
		if left != null:
			left.queue_free()
			await tree.process_frame
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "no script or engine errors: %s" % "\n".join(errors))


# --- Helpers -----------------------------------------------------------------

## A battle with its hand dealt, both sides at 60 of 100 HP, against this kind.
func _open_battle(kind: EnemyData.Kind) -> BattleScene:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	Global.rng = rng
	var battle: BattleScene = _battle_scene.instantiate() as BattleScene
	add_node(battle)
	var model: BattleModel = battle.battle
	model.player.max_hp = 100
	model.player.hp = 60
	model.enemy.kind = kind
	model.enemy.variant = 1
	model.enemy.attack = 10
	model.enemy.max_hp = 100
	model.enemy.hp = 60
	battle.enemies.current().setup(model.enemy)
	battle.player.updateHUD()
	battle.player.cards.finishMotion()
	battle.stage.driftStrength = 0.0
	battle.stage.redraw()
	await tree.process_frame
	return battle


func _close(battle: BattleScene) -> void:
	battle.queue_free()
	await tree.process_frame


## A figure on its own, as tall as it is in the battle, whose takes only a test moves.
func _figure(kind: EnemyData.Kind) -> EnemyFigure:
	var figure: EnemyFigure = add_node((load("res://Scenes/enemy_figure.tscn") as PackedScene).instantiate()) as EnemyFigure
	var data: EnemyData = EnemyData.new()
	data.kind = kind
	figure.setup(data, 2.5)
	figure.set_process(false)
	return figure


## Every corner of its model where its bones have it now, in the room.
func _corners(figure: EnemyFigure) -> PackedVector3Array:
	var corners: PackedVector3Array = []
	var drawn: MeshInstance3D = figure._mesh()
	var skeleton: Skeleton3D = drawn.get_node(drawn.skeleton) as Skeleton3D
	var moved: Array[Transform3D] = []
	for bind: int in drawn.skin.get_bind_count():
		var bone: int = drawn.skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(drawn.skin.get_bind_name(bind))
		moved.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * drawn.skin.get_bind_pose(bind))
	for surface: int in drawn.mesh.get_surface_count():
		var arrays: Array = drawn.mesh.surface_get_arrays(surface)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each: int = roundi(float(bones.size()) / at.size())
		for i: int in at.size():
			var corner: Vector3 = Vector3.ZERO
			for j: int in range(i * each, (i + 1) * each):
				if weights[j] > 0.0:
					corner += moved[bones[j]] * at[i] * weights[j]
			corners.append(corner)
	return corners


## The same without what moves the whole of it (Enemy's recoil, lunge and fall): its pose alone.
func _pose(figure: EnemyFigure) -> PackedVector3Array:
	return figure.body.global_transform.affine_inverse() * _corners(figure)


## The furthest any corner is from where it was, in metres.
func _furthest(from: PackedVector3Array, to: PackedVector3Array) -> float:
	var furthest: float = 0.0
	for i: int in from.size():
		furthest = maxf(furthest, from[i].distance_to(to[i]))
	return furthest


## How far towards you anything of it comes, from its feet, in metres.
func _reaches(figure: EnemyFigure) -> float:
	var nearest: float = -INF
	for corner: Vector3 in _corners(figure):
		nearest = maxf(nearest, corner.z)
	return nearest - figure.global_position.z


## Waits until it is in this take.
func _until_doing(enemy: Enemy, take: StringName) -> bool:
	return await wait_until(func() -> bool: return enemy.figure.doing() == take, 2.0)


## The takes it goes through for this long, in game seconds.
func _takes_seen(enemy: Enemy, seconds: float) -> Array[StringName]:
	var seen: Array[StringName] = [enemy.figure.doing()]
	var gone: float = 0.0
	while gone < seconds:
		await tree.process_frame
		gone += enemy.get_process_delta_time()
		if enemy.figure.doing() != seen[-1]:
			seen.append(enemy.figure.doing())
	return seen


## Waits this long by the real clock, whatever the game's does.
func _real(seconds: float) -> void:
	await tree.create_timer(seconds, true, false, true).timeout


# --- What each model brings ----------------------------------------------------------

func test_every_model_has_its_takes_and_its_pictures() -> void:
	check(not EnemyFigure.MODELS.is_empty(), "there is a model")
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var label: String = KINDS[kind]
		var figure: EnemyFigure = _figure(kind)
		check(figure.model != null and not figure.cutout.visible, "%s: the model shows, no cut-out" % label)
		for take: StringName in TAKES:
			check(figure.takes.has_animation(take), "%s has the take %s" % [label, take])
		check_gt(figure.takes.get_animation(EnemyFigure.STRIKE).length, Enemy.LUNGE_SECONDS, "%s: the strike goes on past the hit" % label)
		check_near(figure.takes.get_animation(EnemyFigure.FALL).length, Enemy.FALL_SECONDS, 0.05, "%s: it falls as long as it takes to go" % label)
		check_eq(figure._mesh().material_override, figure.modelMaterial, "%s is drawn the PS1 way" % label)
		var pictures: Dictionary[Texture2D, bool] = {}
		for variant: int in BattleRules.ENEMY_VARIANTS:
			var data: EnemyData = EnemyData.new()
			data.kind = kind
			data.variant = variant
			figure.setup(data, 2.5)
			var worn: Texture2D = figure.modelMaterial.get_shader_parameter(&"albedo_texture")
			pictures[worn] = true
		check(pictures.size() == BattleRules.ENEMY_VARIANTS and not pictures.has(null), "%s: each of the three wears its own picture" % label)


## In the take itself: one with no bones in it would hold the pose of the one before it.
func test_the_bones_move_in_every_take() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var figure: EnemyFigure = _figure(kind)
		for take: StringName in TAKES:
			var length: float = figure.takes.get_animation(take).length
			figure.play(take)
			var first: PackedVector3Array = _corners(figure)
			var furthest: float = 0.0
			for look: int in LOOKS + 1:
				figure.play(take, length * look / LOOKS)
				furthest = maxf(furthest, _furthest(first, _corners(figure)))
			check_gt(furthest, 0.02 if take == EnemyFigure.IDLE else 0.2, "%s, %s: some of it moves (%.2f m)" % [KINDS[kind], take, furthest])


## The Greato Doggo's own: its blow is a bite. The jaw is wide open on the way to you, and shut as
## the hit lands.
func test_the_greato_doggo_bites() -> void:
	var figure: EnemyFigure = _figure(EnemyData.Kind.GREATO_DOGGO)
	var skeleton: Skeleton3D = figure.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var jaw: int = skeleton.find_bone("jaw")
	var widest: float = 0.0
	for look: int in LOOKS:
		figure.play(EnemyFigure.STRIKE, Enemy.LUNGE_SECONDS * look / LOOKS)
		widest = maxf(widest, rad_to_deg(skeleton.get_bone_pose_rotation(jaw).get_angle()))
	check_gt(widest, 50.0, "its jaw opens wide as it springs (%.0f degrees)" % widest)
	figure.play(EnemyFigure.STRIKE, Enemy.LUNGE_SECONDS)
	check_lt(rad_to_deg(skeleton.get_bone_pose_rotation(jaw).get_angle()), 6.0, "and is shut as the hit lands")


## At rest its mouth is shut behind the grin, which is in front of the real teeth; the grin is out of
## the way whenever the mouth is open.
func test_the_greato_doggo_grins_at_rest() -> void:
	var figure: EnemyFigure = _figure(EnemyData.Kind.GREATO_DOGGO)
	var skeleton: Skeleton3D = figure.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var grin: int = skeleton.find_bone("grin")
	var home: Vector3 = skeleton.get_bone_rest(grin).origin
	var idle: Animation = figure.takes.get_animation(EnemyFigure.IDLE)
	var strayed: float = 0.0
	for look: int in LOOKS:
		figure.play(EnemyFigure.IDLE, idle.length * look / LOOKS)
		strayed = maxf(strayed, skeleton.get_bone_pose_position(grin).distance_to(home))
	check_lt(strayed, 0.01, "at rest the grin stays in its place")
	figure.play(EnemyFigure.STRIKE, Enemy.LUNGE_SECONDS * 0.5)
	check_gt(skeleton.get_bone_pose_position(grin).distance_to(home), 0.3, "in the bite it is out of the way")
	figure.play(EnemyFigure.STRIKE, figure.takes.get_animation(EnemyFigure.STRIKE).length)
	check_lt(skeleton.get_bone_pose_position(grin).distance_to(home), 0.01, "and back when it is home")


## Its torch goes back behind it, then over and down in front of it, where you are.
func test_the_orc_swings_its_torch_down_on_you() -> void:
	var figure: EnemyFigure = _figure(EnemyData.Kind.ORC)
	var skeleton: Skeleton3D = figure.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	figure.play(EnemyFigure.IDLE, 0.0)
	var held: Vector3 = _bone_at(skeleton, "glow_a")
	check_gt(held.y, _bone_at(skeleton, "head").y + 0.3, "at rest it holds its torch over its head")
	figure.play(EnemyFigure.DRAW_BACK, figure.takes.get_animation(EnemyFigure.DRAW_BACK).length)
	var behind: float = _bone_at(skeleton, "chest").z - _bone_at(skeleton, "glow_a").z
	check_gt(behind, 0.3, "drawn back, the torch is behind it (%.2f m)" % behind)
	figure.play(EnemyFigure.STRIKE, Enemy.LUNGE_SECONDS)
	var torch: Vector3 = _bone_at(skeleton, "glow_a")
	var ahead: float = torch.z - _bone_at(skeleton, "chest").z
	check_gt(ahead, 0.8, "as the hit lands it is out in front (%.2f m)" % ahead)
	check_gt(held.y - torch.y, 1.0, "and has come down from over its head (%.2f m)" % (held.y - torch.y))


## The fire on its head and the torch's never stand still, and they are out once it is down.
func test_the_orcs_two_fires_burn_until_it_is_down() -> void:
	var figure: EnemyFigure = _figure(EnemyData.Kind.ORC)
	var skeleton: Skeleton3D = figure.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var idle: float = figure.takes.get_animation(EnemyFigure.IDLE).length
	var looks: int = LOOKS * 2
	for fire: String in ["fire_a", "fire_b", "fire_c", "glow_a", "glow_b"]:
		var bone: int = skeleton.find_bone(fire)
		var least: float = INF
		var smallest: float = INF
		var before: Transform3D
		for look: int in looks + 1:
			figure.play(EnemyFigure.IDLE, idle * look / looks)
			# Its own size, and its turn in the room: the bones hold the flames upright against the head and
			# the hand, so next to those even a flame that stands still would turn.
			var now: Transform3D = Transform3D(skeleton.get_bone_global_pose(bone).basis.orthonormalized()
				* Basis.from_scale(skeleton.get_bone_pose_scale(bone)))
			if look > 0:
				least = minf(least, _stirred(before, now))
			smallest = minf(smallest, now.basis.get_scale().y)
			before = now
		check_gt(least, STIRS, "%s: it moves all through the idle (%.4f m at the least)" % [fire, least])
		check_gt(smallest, 0.8, "%s: and never burns low" % fire)
	for fire: String in ["fire_a", "glow_a"]:
		figure.play(EnemyFigure.FALL, 0.0)
		var burning: float = skeleton.get_bone_global_pose(skeleton.find_bone(fire)).basis.get_scale().y
		check_gt(burning, 0.5, "%s: it still burns as it is hit" % fire)
		figure.play(EnemyFigure.FALL, figure.takes.get_animation(EnemyFigure.FALL).length)
		var left: float = skeleton.get_bone_global_pose(skeleton.find_bone(fire)).basis.get_scale().y
		check_lt(left, 0.1, "%s: and is out by the end of the fall (%.2f of its size)" % [fire, left])


func _bone_at(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


## How far a flame a third of a metre long moves from one pose of its bone to the other: its tip, or its side.
func _stirred(from: Transform3D, to: Transform3D) -> float:
	var furthest: float = 0.0
	for spot: Vector3 in [Vector3(0, 0.33, 0), Vector3(0.12, 0.15, 0), Vector3(0, 0.15, 0.12)] as Array[Vector3]:
		furthest = maxf(furthest, (from * spot).distance_to(to * spot))
	return furthest


func test_the_idle_goes_round() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var figure: EnemyFigure = _figure(kind)
		var idle: Animation = figure.takes.get_animation(EnemyFigure.IDLE)
		check_eq(idle.loop_mode, Animation.LOOP_LINEAR, "%s: it goes round" % KINDS[kind])
		figure.play(EnemyFigure.IDLE)
		var first: PackedVector3Array = _corners(figure)
		figure.takes.advance(idle.length - 0.001)
		check_lt(_furthest(first, _corners(figure)), 0.01, "%s: and ends where it began" % KINDS[kind])
		figure.takes.advance(idle.length * 0.5)
		check(figure.takes.is_playing(), "%s: and is still going after that" % KINDS[kind])
		check_gt(_furthest(first, _corners(figure)), 0.01, "%s: and moving" % KINDS[kind])


## A kind with a model, then one without (while there is one), then the model again.
func test_a_figure_changes_between_a_model_and_a_cut_out() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var figure: EnemyFigure = _figure(kind)
		for other: int in KINDS.size():
			var data: EnemyData = EnemyData.new()
			data.kind = other as EnemyData.Kind
			var is_model: bool = EnemyFigure.MODELS.has(data.kind)
			figure.play(EnemyFigure.STRIKE)
			figure.setup(data, 2.5)
			await tree.process_frame
			var label: String = "%s, then %s" % [KINDS[kind], KINDS[other]]
			check_eq([figure.model != null, figure.cutout.visible], [is_model, not is_model], "%s: one or the other shows" % label)
			check_eq(figure.body.get_child_count(), 2 if is_model else 1, "%s: nothing else is left in it" % label)
			check_eq(figure.doing(), EnemyFigure.IDLE if is_model else &"", "%s: at rest" % label)
			data.kind = kind
			figure.setup(data, 2.5)
			await tree.process_frame


# --- Where it stands -----------------------------------------------------------------

## The outline of all of its idle, not of one pose.
func test_it_stands_clear_of_its_panel_and_in_the_way_of_the_slash() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var label: String = KINDS[kind]
		var battle: BattleScene = await _open_battle(kind)
		var enemy: Enemy = battle.enemies.current()
		var figure: EnemyFigure = enemy.figure
		var length: float = figure.takes.get_animation(EnemyFigure.IDLE).length
		for look: int in LOOKS:
			figure.play(EnemyFigure.IDLE, length * look / LOOKS)
			var outline: Rect2 = Rect2(battle.stage.screenOf(_corners(figure)[0]), Vector2.ZERO)
			for corner: Vector3 in _corners(figure):
				outline = outline.expand(battle.stage.screenOf(corner))
			for shown: Control in [enemy.hp, enemy.intent_panel, battle.player.hp] as Array[Control]:
				check(not outline.intersects(shown.get_global_rect()), "%s: clear of %s (%s, %s)" % [label, shown.name, outline, shown.get_global_rect()])
			check_gt(outline.position.y, 0.0, "%s: its head is in view" % label)
			check_near(outline.size.y, EnemyFigure.TALL[kind], EnemyFigure.TALL[kind] * 0.1, "%s: as tall as it should look" % label)
			check_near(outline.end.y, Enemy.REST_FEET.y, 30.0, "%s: its feet on the floor" % label)
			check(outline.has_point(enemy.middle()) and outline.has_point(enemy.middle() + Enemy.WEAKNESS_POP), "%s: what a hit takes pops on it" % label)
			var path: Array[Vector2] = HitEffects.SLASH_PATH
			var crossed: bool = false
			for step: int in 21:
				crossed = crossed or outline.has_point(path[0].bezier_interpolate(path[0].lerp(path[1], 2.0 / 3.0), path[2].lerp(path[1], 2.0 / 3.0), path[2], step / 20.0))
			check(crossed, "%s: the slash goes across it" % label)
		await _close(battle)


# --- What it does in a battle -----------------------------------------------------------

func test_it_plays_its_attack_and_goes_back_to_its_idle() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		for misses: bool in [false, true] as Array[bool]:
			var label: String = "%s, %s" % [KINDS[kind], "a miss" if misses else "a hit"]
			var battle: BattleScene = await _open_battle(kind)
			var enemy: Enemy = battle.enemies.current()
			check_eq(enemy.figure.doing(), EnemyFigure.IDLE, "%s: at rest it idles" % label)
			var length: float = enemy.figure.takes.get_animation(EnemyFigure.STRIKE).length
			enemy.windUp(WIND_UP)
			check_eq(await _takes_seen(enemy, WIND_UP - 0.05), [EnemyFigure.IDLE, EnemyFigure.DRAW_BACK, EnemyFigure.STRIKE] as Array[StringName], "%s: it draws back, then strikes" % label)
			if misses:
				enemy.lungePast()
			else:
				enemy.lungeHome(false)
			check_eq(await _takes_seen(enemy, length + 0.3), [EnemyFigure.STRIKE, EnemyFigure.IDLE] as Array[StringName], "%s: and is back to its idle by itself" % label)
			check(enemy.figure.takes.is_playing(), "%s: which goes on" % label)
			await _close(battle)


## The moment the number pops is the moment its blow is at its furthest towards you.
func test_the_hit_lands_as_its_blow_is_out() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var label: String = KINDS[kind]
		var battle: BattleScene = await _open_battle(kind)
		var enemy: Enemy = battle.enemies.current()
		var figure: EnemyFigure = enemy.figure
		enemy.rest()
		var resting: float = _reaches(figure)
		var furthest: float = 0.0
		var length: float = figure.takes.get_animation(EnemyFigure.STRIKE).length
		for look: int in LOOKS * 2 + 1:
			figure.play(EnemyFigure.STRIKE, length * look / (LOOKS * 2))
			furthest = maxf(furthest, _reaches(figure))
		enemy.rest()
		var landed: Array[float] = []
		battle.effects.effectPlayed.connect(func(effect: HitEffects.Effect) -> void:
			if effect == HitEffects.Effect.SLASH:
				landed.append(_reaches(figure) / figure.scaled))
		battle.effects.hurt(10, 100)
		if check_eq(landed.size(), 1, "%s: a hit" % label):
			check_gt(landed[0], resting + 0.3, "%s: it is out at you, %.2f m, from %.2f" % [label, landed[0], resting])
			check_gt(landed[0], furthest * 0.93, "%s: as far as it goes, %.2f m" % [label, furthest])
		await _close(battle)


func test_a_card_makes_it_flinch() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var label: String = KINDS[kind]
		var battle: BattleScene = await _open_battle(kind)
		var enemy: Enemy = battle.enemies.current()
		var card: CardData = CardData.new()
		card.kind = CardData.Kind.ATTACK
		card.power = 5
		enemy.showHit(battle.battle.play_card(card))
		var length: float = enemy.figure.takes.get_animation(EnemyFigure.HIT).length
		check_eq(await _takes_seen(enemy, length + 0.3), [EnemyFigure.HIT, EnemyFigure.IDLE] as Array[StringName], "%s: it flinches, and idles again" % label)
		await _close(battle)


func test_a_big_hit_holds_its_pose() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var label: String = KINDS[kind]
		var battle: BattleScene = await _open_battle(kind)
		var enemy: Enemy = battle.enemies.current()
		enemy.flash()
		WimiHitStop.pulse(0.4)
		# The frame under way still has its full step: from the next on, the clock is held.
		await frames(3)
		enemy.figure._sincePose = 0.0
		var held: PackedVector3Array = _pose(enemy.figure)
		await _real(0.2)
		check(WimiHitStop.is_active(), "%s: still held" % label)
		check_lt(_furthest(held, _pose(enemy.figure)), 0.0001, "%s: so is its pose" % label)
		await wait_until(func() -> bool: return not WimiHitStop.is_active())
		await _real(0.15)
		check_gt(_furthest(held, _pose(enemy.figure)), 0.02, "%s: then it goes on" % label)
		await _close(battle)


# --- In the middle of its attack ----------------------------------------------------------

func test_a_hit_does_not_stop_its_attack() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		var label: String = KINDS[kind]
		var battle: BattleScene = await _open_battle(kind)
		var enemy: Enemy = battle.enemies.current()
		for take: StringName in [EnemyFigure.DRAW_BACK, EnemyFigure.STRIKE] as Array[StringName]:
			enemy.windUp(WIND_UP)
			check(await _until_doing(enemy, take), "%s, %s: on its way" % [label, take])
			enemy.flash()
			check_eq(enemy.figure.doing(), take, "%s, %s: a hit leaves it at that" % [label, take])
			check(await _until_doing(enemy, EnemyFigure.STRIKE), "%s, %s: and it strikes" % [label, take])
			enemy.rest()
		await _close(battle)


## Killed before it draws back, in the middle of that and in the middle of its strike.
func test_it_falls_whatever_it_was_doing() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		for take: StringName in [EnemyFigure.IDLE, EnemyFigure.DRAW_BACK, EnemyFigure.STRIKE] as Array[StringName]:
			var label: String = "%s, %s" % [KINDS[kind], take]
			var battle: BattleScene = await _open_battle(kind)
			var enemy: Enemy = battle.enemies.current()
			enemy.windUp(WIND_UP)
			await _until_doing(enemy, take)
			await frames(3)
			enemy.die()
			check_eq(await _takes_seen(enemy, 0.4), [EnemyFigure.FALL] as Array[StringName], "%s: it falls, and nothing else" % label)
			check_eq([enemy.lunge, enemy.lungeSize, enemy.lean], [Vector2.ZERO, 1.0, 0.0], "%s: where it belongs" % label)
			# What may still come after the last hit.
			enemy.flash()
			enemy.standDown()
			enemy.windUp(0.0)
			check_eq(await _takes_seen(enemy, 0.3), [EnemyFigure.FALL] as Array[StringName], "%s: whatever comes after" % label)
			await _close(battle)


## Restart and the next floor, each in the middle of its attack: the next enemy, of any kind,
## has its own figure, at rest, and nothing of the old one's attack reaches it.
func test_the_next_enemy_starts_at_rest() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		for next: String in ["Restart", "the next floor"] as Array[String]:
			var battle: BattleScene = await _open_battle(kind)
			var came: Dictionary[bool, bool] = {}
			for time: int in 8:
				battle.enemies.current().windUp(WIND_UP)
				await tree.create_timer(0.3 if time % 2 == 0 else 0.5).timeout
				if next == "Restart":
					battle._on_btn_restart_pressed()
				else:
					battle.endFloor(true)
					battle.continueGameScene()
				await tree.process_frame
				var enemy: Enemy = battle.enemies.current()
				var is_model: bool = EnemyFigure.MODELS.has(enemy.data.kind)
				var label: String = "%s, %s %d, %s" % [KINDS[kind], next, time, KINDS[enemy.data.kind]]
				came[is_model] = true
				check_eq([enemy.figure.model != null, enemy.figure.cutout.visible], [is_model, not is_model], "%s: its own figure" % label)
				check_eq(await _takes_seen(enemy, 0.35), [EnemyFigure.IDLE if is_model else &""] as Array[StringName], "%s: at rest" % label)
				check(enemy.atRest(), "%s: in its place" % label)
				check_eq(battle.stage.figures.get_child_count(), 1, "%s: alone" % label)
			check(came.has(true) and (came.has(false) or EnemyFigure.MODELS.size() == KINDS.size()), "%s, %s: both sorts came" % [KINDS[kind], next])
			await _close(battle)


func test_the_main_menu_in_the_middle_of_its_attack() -> void:
	for kind: EnemyData.Kind in EnemyFigure.MODELS:
		for take: StringName in [EnemyFigure.DRAW_BACK, EnemyFigure.STRIKE] as Array[StringName]:
			var label: String = "%s, %s" % [KINDS[kind], take]
			var battle: BattleScene = await _open_battle(kind)
			tree.current_scene = battle
			var figure: EnemyFigure = battle.enemies.current().figure
			battle.enemies.windUp(WIND_UP)
			await _until_doing(battle.enemies.current(), take)
			battle._on_btn_main_menu_pressed()
			check(await wait_until(func() -> bool: return tree.current_scene is MainMenu), "%s: the menu opens" % label)
			await tree.create_timer(WIND_UP).timeout
			check(not is_instance_valid(battle) and not is_instance_valid(figure), "%s: nothing of it is left" % label)
			# What went wrong meanwhile, if anything, is in after_each's errors.
			var menu: Node = tree.current_scene
			tree.current_scene = _original_scene
			menu.queue_free()
			await tree.process_frame


# --- Made ready behind the main menu --------------------------------------------------------

## A model with bones is drawn by another shader than a cut-out: both are drawn there once.
func test_the_menu_draws_a_model_with_bones() -> void:
	var ready_scene: PackedScene = Global.battleScene
	Global.battleScene = null
	var menu: Node = add_node((load(MAIN_MENU) as PackedScene).instantiate())
	var sorts: Dictionary[bool, bool] = {}
	for found: Node in menu.find_children("*", "EnemyFigure", true, false):
		var figure: EnemyFigure = found as EnemyFigure
		check(figure.is_visible_in_tree(), "it shows")
		if figure.model == null:
			sorts[false] = true
			continue
		var drawn: MeshInstance3D = figure._mesh()
		check(drawn.skin != null and drawn.skin.get_bind_count() > 1, "with its bones")
		sorts[true] = true
		var camera: Camera3D = (menu.find_children("*", "BattleStage", true, false)[0] as BattleStage).camera
		check(camera.is_position_in_frustum(figure.body.global_position), "in the camera's view")
	check(sorts.has(true), "a model with bones")
	check(sorts.has(false) or EnemyFigure.MODELS.size() == KINDS.size(), "and a cut-out, while there is one")
	await frames(5)
	menu.queue_free()
	await tree.process_frame
	Global.battleScene = ready_scene
