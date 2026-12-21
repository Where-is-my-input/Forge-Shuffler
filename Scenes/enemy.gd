class_name Enemy
extends Node2D
## The enemy's node: shows its EnemyData (art, HP, and under the HP bar what
## EnemyIntent says about it) and plays back what the cards do to it.

const FADE_OUT_COLOR: Color = Color(0,0,0,1)
const FADE_IN_COLOR: Color = Color(0,0,0,0)
## Hit: this far away from you and back, and white for this long, then fading.
const RECOIL: Vector2 = Vector2(0, -12)
const RECOIL_SECONDS: float = 0.24
const FLASH_HOLD: float = 0.05
const FLASH_SECONDS: float = 0.15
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
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var damaged: AnimatedSprite2D = $AnimationPlayer/damaged
@onready var timer_fadeout: Timer = $timerFadeout
## Where its picture is when nothing moves it.
@onready var restPosition: Vector2 = sprite_2d.position

## The enemy this node shows (BattleModel.enemy, from setup()).
var data: EnemyData = EnemyData.new()

## The flash and the recoil.
var _reaction: Tween


func _ready() -> void:
	#hp.max_value = maxHP
	damaged.visible = false
	updateHud()


## A card hit it (BattleRules.preview_card's keys): it flashes white and
## recoils, the damage pops off it, with "×2!" over it when its weakness made it
## more, and it starts to fade if that killed it.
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
	updateHud()
	Sfx.play(BattleSounds.ENEMY_HIT)
	if played["enemy_dies"]:
		die()


## White at once, and knocked back a little; then both fade away.
func flash() -> void:
	if _reaction != null:
		_reaction.kill()
	setFlash(1.0)
	sprite_2d.position = restPosition + RECOIL
	_reaction = create_tween()
	_reaction.tween_property(sprite_2d, "position", restPosition, RECOIL_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_reaction.parallel().tween_method(setFlash, 1.0, 0.0, FLASH_SECONDS).set_delay(FLASH_HOLD)


## How white its picture is, 0 to 1. Not how see-through: that's the fade-out's.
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


## Killed: it fades away. (The floor has ended already: BattleScene.cardAction.)
func die() -> void:
	timer_fadeout.start(0.1)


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


func _on_timer_fadeout_timeout() -> void:
	sprite_2d.modulate.a -= 0.05
	timer_fadeout.start(0.1)
