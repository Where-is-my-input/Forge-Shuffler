class_name Enemy
extends Node2D
## The enemy's node: shows its EnemyData (art, HP, and under the HP bar what
## EnemyIntent says about it) and plays back what the cards do to it.

## Hit: this far away from you and back, and white for this long, then fading.
const RECOIL: Vector2 = Vector2(0, -12)
const RECOIL_SECONDS: float = 0.24
const FLASH_HOLD: float = 0.05
const FLASH_SECONDS: float = 0.15
## Its attack: it draws back for this long, then lunges, and is this close as the hit
## lands. How far it moves, how big it gets and how far it leans, for each.
const DRAW_BACK_SECONDS: float = 0.32
const LUNGE_SECONDS: float = 0.14
const DRAWN_BACK: Vector2 = Vector2(0, -16)
const DRAWN_BACK_SIZE: float = 0.88
const DRAWN_BACK_LEAN: float = -0.07
const REACH: Vector2 = Vector2(0, 84)
const REACH_SIZE: float = 1.42
const REACH_LEAN: float = 0.06
## A miss takes it on past you, to your right.
const PAST: Vector2 = Vector2(230, 120)
const PAST_SIZE: float = 1.55
const PAST_LEAN: float = 0.3
const PAST_SECONDS: float = 0.16
## It stays on you for an instant, then goes home.
const LUNGE_HOLD: float = 0.07
const HOME_SECONDS: float = 0.32
## Killed: it sinks this far, leaning over, and fades away meanwhile.
const SINK: Vector2 = Vector2(0, 110)
const FALL_LEAN: float = 0.22
const FALL_SECONDS: float = 0.9
## The weakness pops this far over the damage.
const WEAKNESS_POP: Vector2 = Vector2(0, -78)

@onready var hp: ProgressBar = $HP
@onready var enemies: Enemies = $".."
@onready var intent_panel: PanelContainer = $Intent
@onready var lbl_name: Label = $Intent/Lines/lblName
@onready var sword: TextureRect = $Intent/Lines/Hit/Sword
@onready var lbl_hit: Label = $Intent/Lines/Hit/lblHit
@onready var lbl_trait: Label = $Intent/Lines/lblTrait
@onready var sprite_2d: AnimatedSprite2D = $Sprite2D
@onready var hp_label: Label = $HP/hpLabel
@onready var hp_chunk: BarChunk = $HP/Chunk
@onready var hp_lag: BarLag = $HP/Lag
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var damaged: AnimatedSprite2D = $AnimationPlayer/damaged
## Where its picture is when nothing moves it.
@onready var restPosition: Vector2 = sprite_2d.position
@onready var restScale: Vector2 = sprite_2d.scale

## The enemy this node shows (BattleModel.enemy, from setup()).
var data: EnemyData = EnemyData.new()

## What moves its picture from there, together (place()): a card's hit knocks it
## back, its own attack moves it, grows it and leans it, and its fall sinks it.
var recoil: Vector2 = Vector2.ZERO:
	set(value):
		recoil = value
		place()
var lunge: Vector2 = Vector2.ZERO:
	set(value):
		lunge = value
		place()
var lungeSize: float = 1.0:
	set(value):
		lungeSize = value
		place()
var lean: float = 0.0:
	set(value):
		lean = value
		place()

## How far into its fall it is: 0 standing, 1 gone.
var fall: float = 0.0:
	set(value):
		fall = value
		place()

## The flash and the recoil.
var _reaction: Tween
## The wind-up, the lunge and the way home.
var _attack: Tween
## The fall: null while it lives.
var _fall: Tween


func _ready() -> void:
	#hp.max_value = maxHP
	damaged.visible = false
	updateHud()


## A card hit it (BattleRules.preview_card's keys): it flashes white and
## recoils, the damage pops off it, with "×2!" over it when its weakness made it
## more, and it falls if that killed it.
func showHit(played: Dictionary) -> void:
	var damage: int = played["enemy_damage"]
	var power: int = played["power"]
	flash()
	animation_player.play("getHit")
	damaged.visible = true
	if damage > power:
		var multiplier: float = played["magic_multiplier"]
		pops().pop(tr("×%s!") % EnemyIntent.numberText(multiplier), middle() + WEAKNESS_POP, HitPops.WEAKNESS_COLOR, HitPops.WEAKNESS_SIZE)
	pops().pop(tr("−%d") % damage, middle(), HitPops.ENEMY_DAMAGE_COLOR, HitPops.sizeFor(damage, data.max_hp))
	var shown: float = hp.value
	updateHud()
	hp_lag.fallFrom(shown)
	Sfx.play(BattleSounds.ENEMY_HIT)
	if played["enemy_dies"]:
		die()


## White at once, and knocked back a little; then both fade away.
func flash() -> void:
	if _reaction != null:
		_reaction.kill()
	setFlash(1.0)
	recoil = RECOIL
	_reaction = create_tween()
	_reaction.tween_property(self, "recoil", Vector2.ZERO, RECOIL_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_reaction.parallel().tween_method(setFlash, 1.0, 0.0, FLASH_SECONDS).set_delay(FLASH_HOLD)


## Puts its picture where the recoil, the attack and the fall have it now. As it
## falls its HP bar and what it could do fade with it.
func place() -> void:
	sprite_2d.position = restPosition + recoil + lunge + SINK * fall
	sprite_2d.scale = restScale * lungeSize
	sprite_2d.rotation = lean + FALL_LEAN * fall
	for shown: CanvasItem in [sprite_2d, hp, intent_panel] as Array[CanvasItem]:
		shown.modulate.a = 1.0 - fall
		shown.visible = fall < 1.0


## Its hit lands in `seconds`: it draws back just before, then lunges at you. The
## same whatever the hit will be: nothing has been rolled yet.
func windUp(seconds: float) -> void:
	stopAttack()
	_attack = create_tween()
	_attack.tween_interval(maxf(seconds - DRAW_BACK_SECONDS - LUNGE_SECONDS, 0.0))
	attackTo(DRAWN_BACK, DRAWN_BACK_SIZE, DRAWN_BACK_LEAN, DRAW_BACK_SECONDS, Tween.TRANS_QUAD, Tween.EASE_OUT)
	attackTo(REACH, REACH_SIZE, REACH_LEAN, LUNGE_SECONDS, Tween.TRANS_QUAD, Tween.EASE_IN)


## Its hit landed: back home it goes, straight off your shield when it `bounces`.
func lungeHome(bounces: bool) -> void:
	reach()
	if bounces:
		attackTo(Vector2.ZERO, 1.0, 0.0, HOME_SECONDS, Tween.TRANS_BACK, Tween.EASE_OUT)
	else:
		_attack.tween_interval(LUNGE_HOLD)
		attackTo(Vector2.ZERO, 1.0, 0.0, HOME_SECONDS, Tween.TRANS_QUAD, Tween.EASE_IN_OUT)


## Its hit missed: on past you, then home.
func lungePast() -> void:
	reach()
	attackTo(PAST, PAST_SIZE, PAST_LEAN, PAST_SECONDS, Tween.TRANS_QUAD, Tween.EASE_OUT)
	attackTo(Vector2.ZERO, 1.0, 0.0, HOME_SECONDS, Tween.TRANS_QUAD, Tween.EASE_IN_OUT)


## It has no hit to land after all: back home from where it is.
func standDown() -> void:
	stopAttack()
	_attack = create_tween()
	attackTo(Vector2.ZERO, 1.0, 0.0, HOME_SECONDS, Tween.TRANS_QUAD, Tween.EASE_IN_OUT)


## The moment the hit lands, on the way to wherever it goes next.
func reach() -> void:
	stopAttack()
	lunge = REACH
	lungeSize = REACH_SIZE
	lean = REACH_LEAN
	_attack = create_tween()


## The attack's next step.
func attackTo(at: Vector2, size: float, leaning: float, seconds: float, trans: Tween.TransitionType, easing: Tween.EaseType) -> void:
	_attack.tween_property(self, "lunge", at, seconds).set_trans(trans).set_ease(easing)
	_attack.parallel().tween_property(self, "lungeSize", size, seconds).set_trans(trans).set_ease(easing)
	_attack.parallel().tween_property(self, "lean", leaning, seconds).set_trans(trans).set_ease(easing)


func stopAttack() -> void:
	if _attack != null:
		_attack.kill()


## No attack any more, at once: it is where it belongs, and its bar shows no loss.
## If it was killed it is gone.
func rest() -> void:
	if _fall != null:
		_fall.kill()
		fall = 1.0
	stopAttack()
	lunge = Vector2.ZERO
	lungeSize = 1.0
	lean = 0.0
	hp_lag.reset()


## How white its picture is, 0 to 1. Not how see-through: that's the fall's.
func setFlash(amount: float) -> void:
	(sprite_2d.material as ShaderMaterial).set_shader_parameter(&"flash", amount)


func pops() -> HitPops:
	return enemies.main.pops


## The middle of its picture, on screen, when nothing moves it.
func middle() -> Vector2:
	return to_global(restPosition)


func updateHud() -> void:
	hp.max_value = data.max_hp
	hp.value = data.hp
	hp_label.text = str(maxi(data.hp, 0), "/", data.max_hp)
	showIntent()


## Under the HP bar: its name, the hits it can land and its trait, with a
## sentence on hover for the last two (EnemyIntent's words for `data`).
func showIntent() -> void:
	var intent: EnemyIntent = EnemyIntent.new(data)
	lbl_name.text = intent.name_text
	lbl_hit.text = intent.hit_text
	lbl_hit.tooltip_text = intent.hit_tooltip
	sword.tooltip_text = intent.hit_tooltip
	lbl_trait.text = intent.trait_text
	lbl_trait.tooltip_text = intent.trait_tooltip
	# As wide as the HP bar, and wider to the left when a line needs it
	# (grow_horizontal is "begin"), never kept wide for an earlier, longer line.
	intent_panel.offset_left = intent_panel.offset_right - hp.size.x


## A card is pointed at (BattleRules.preview_card's keys): the damage it would
## take, or the healing it would steal, as a chunk on its HP bar.
func showPreview(preview: Dictionary) -> void:
	var hp_after: int = preview["enemy_hp_after"]
	hp_chunk.showRange(data.hp, hp_after)


func hidePreview() -> void:
	hp_chunk.clear()


## Killed: it sinks and fades away, slowly at first, so the hit still shows. (The
## floor has ended already: BattleScene.cardAction.)
func die() -> void:
	_fall = create_tween()
	_fall.tween_property(self, "fall", 1.0, FALL_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Where it falls to, on screen.
func fallenAt() -> Vector2:
	return to_global(restPosition + SINK)


func playTurn() -> void:
	if data.hp > 0:
		Global.enemyAction.emit(self)


## Shows `enemy` (rolled by BattleModel.new_enemy): its art, HP, hits and trait.
func setup(enemy: EnemyData) -> void:
	data = enemy
	match data.kind:
		EnemyData.Kind.CHUPA_CU:
			selectChupaCuAnimation(data.variant)
		EnemyData.Kind.GREATO_DOGGO:
			selectGreatoDoggoAnimation(data.variant)
		EnemyData.Kind.SAMARA:
			selectSamaraAnimation(data.variant)
		EnemyData.Kind.ORC:
			selectOrcAnimation(data.variant)
	updateHud()


func selectChupaCuAnimation(v: int) -> void:
	match v:
		0: sprite_2d.animation = "ChupaCu"
		1: sprite_2d.animation = "ChupaCu2"
		2: sprite_2d.animation = "ChupaCu3"


func selectGreatoDoggoAnimation(v: int) -> void:
	match v:
		0: sprite_2d.animation = "GreatoDoggo"
		1: sprite_2d.animation = "GreatoDoggo2"
		2: sprite_2d.animation = "GreatoDoggo3"


func selectSamaraAnimation(v: int) -> void:
	match v:
		0: sprite_2d.animation = "Samara"
		1: sprite_2d.animation = "Samara2"
		2: sprite_2d.animation = "Samara3"


func selectOrcAnimation(v: int) -> void:
	match v:
		0: sprite_2d.animation = "Orc0"
		1: sprite_2d.animation = "Orc2"
		2: sprite_2d.animation = "Orc3"


## A Heal card fed it (BattleRules.preview_card's keys): the HP it gained.
func showHeal(played: Dictionary) -> void:
	var gained: int = played["enemy_heal_gained"]
	if gained > 0:
		pops().pop(tr("+%d") % gained, middle(), HitPops.HEAL_COLOR, HitPops.sizeFor(gained, data.max_hp))
	updateHud()


## The looping "getHit" animation calls this from a method track at 0.3 s,
## with a null argument: hence Variant, not StringName.
func _on_animation_player_animation_finished(_anim_name: Variant) -> void:
	animation_player.play("none")
	damaged.visible = false
