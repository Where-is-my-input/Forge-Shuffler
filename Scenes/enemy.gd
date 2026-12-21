class_name Enemy
extends Node2D
## The enemy's node: shows its EnemyData (art, HP, and under the HP bar what
## EnemyIntent says about it) and plays back what the cards do to it.

const FADE_OUT_COLOR: Color = Color(0,0,0,1)
const FADE_IN_COLOR: Color = Color(0,0,0,0)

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
@onready var lbl_damage_taken: Label = $lblDamageTaken
@onready var timer_damage_taken: Timer = $lblDamageTaken/timerDamageTaken
@onready var timer_fadeout: Timer = $timerFadeout
@onready var lbl_heal: Label = $lblHeal
@onready var timer_flash: Timer = $timerFlash

## The enemy this node shows (BattleModel.enemy, from setup()).
var data: EnemyData = EnemyData.new()

var flashing: int = 0


func _ready() -> void:
	#hp.max_value = maxHP
	lbl_heal.visible = false
	damaged.visible = false
	lbl_damage_taken.visible = false
	updateHud()


## A card hit it (BattleRules.preview_card's keys): flash, "-N", the sword
## sound, and its death if that killed it.
func showHit(played: Dictionary) -> void:
	timer_flash.start(0.1)
	flashing = 6
	animation_player.play("getHit")
	damaged.visible = true
	lbl_damage_taken.text = str("-", played["enemy_damage"])
	lbl_damage_taken.visible = true
	timer_damage_taken.start(10)
	updateHud()
	Sfx.play(BattleSounds.ENEMY_HIT)
	if played["enemy_dies"]:
		die()


## The middle of its picture, on screen.
func middle() -> Vector2:
	return sprite_2d.global_position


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


func die() -> void:
	#enemies.newEnemy()
	Global.enemyDead.emit()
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


## A Heal card fed it (BattleRules.preview_card's keys): the "+N" it took.
func showHeal(played: Dictionary) -> void:
	var stolen: int = played["heal_stolen"]
	if stolen > 0:
		lbl_heal.text = str("+", stolen)
		lbl_heal.visible = true
	updateHud()


## The looping "getHit" animation calls this from a method track at 0.3 s,
## with a null argument: hence Variant, not StringName.
func _on_animation_player_animation_finished(_anim_name: Variant) -> void:
	animation_player.play("none")
	damaged.visible = false
	lbl_heal.visible = false


func _on_timer_damage_taken_timeout() -> void:
	lbl_damage_taken.visible = false


func _on_timer_fadeout_timeout() -> void:
	sprite_2d.modulate.a -= 0.05
	timer_fadeout.start(0.1)


func _on_timer_flash_timeout() -> void:
	if flashing <= 0:
		sprite_2d.modulate.a = 1
		timer_flash.stop()
		return
	if flashing % 2 == 0:
		sprite_2d.modulate.a = 0
	else:
		sprite_2d.modulate.a = 1
	flashing -= 1
