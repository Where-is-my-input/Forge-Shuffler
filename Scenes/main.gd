class_name BattleScene
extends Node2D
## The battle screen: floors, the enemy's turn, the forge and Game Over. The
## rules and the run's state live in `battle`; this scene and its children
## play back what each step returns, with the jam build's timings.

const MAIN_MENU_SCENE: String = "res://Scenes/main_menu.tscn"
## A card that takes this share of the enemy's max HP is a big hit: the game holds
## still for this long (real seconds) and the view shakes this much, of 1.
const BIG_HIT_SHARE: float = 0.4
const HIT_STOP_SECONDS: float = 0.07
const BIG_HIT_SHAKE: float = 0.25
## The enemy's hit lands this long after you play your card.
const HIT_SECONDS: float = 1.0
## The forge opens this long after the card that killed the enemy.
const FORGE_SECONDS: float = 3.0
## The Game Over panel comes this long after you die.
const GAME_OVER_SECONDS: float = 3.0

@onready var enemies: Enemies = $GameScene/Enemies
@onready var player: Player = $GameScene/Player
@onready var floor_number: Label = $GameScene/lblFloor/floorNumber
@onready var game_over_menu: GameOverMenu = $GameOverMenu
@onready var lbl_floor_record: Label = $GameScene/lblRecord/lblFloorRecord
@onready var game_scene: Node2D = $GameScene
@onready var stage: BattleStage = $GameScene/Stage
@onready var forge: Forge = $Forge
@onready var background_song: AudioStreamPlayer2D = $BackgroundSong
@onready var timer_floor_end: Timer = $timerFloorEnd
@onready var timer_game_over: Timer = $timerGameOver
@onready var pops: HitPops = $GameScene/Pops
@onready var effects: HitEffects = $GameScene/Effects
@onready var floor_clear: FloorClear = $GameScene/FloorClear
@onready var camera: BattleCamera = $Camera

## This battle's rules and state, drawing from Global's random number
## generator and ore stock. Made when the scene is instanced, before any
## child's _ready (Player and Enemies read it there).
var battle: BattleModel = BattleModel.new(Global.rng, Global.stock)
var flGameOver: bool = false
## What the floor just cleared gave (BattleModel.end_floor), until the forge opens.
var floorEnded: Dictionary = {}


func _ready() -> void:
	background_song.play()
	Global.cardAction.connect(cardAction)
	Global.enemyAction.connect(enemyAction)
	Global.enemyDead.connect(startFloorEndTimer)
	Global.gameOver.connect(startGameOverTimer)
	enemies.newEnemy()
	updateHUD()
	meetEnemy()
	Engine.time_scale = 1


## A card from the hand was played: the model does it all at once, and the card
## flies to its target, where cardLanded() shows it. A second after the click,
## the enemy's turn, which it winds up for just before; or, if the card killed it,
## the floor is cleared. If the bleed tick killed you there is neither.
func cardAction(card: Card) -> void:
	var played: Dictionary = battle.play_card(card.data)
	player.endTurn(card, cardLanded.bind(played))
	if played["enemy_dies"]:
		Global.enemyDead.emit()
	else:
		enemies.windUp(HIT_SECONDS)
	await get_tree().create_timer(HIT_SECONDS).timeout
	# Still counting down to the forge: you live, and it has not opened early.
	if !timer_floor_end.is_stopped():
		clearFloor()
	if battle.enemy_can_hit():
		enemies.playTurn()
	elif flGameOver:
		enemies.standDown()


## The card reached its target: its buff, then its effect (`played`, from
## BattleModel.play_card).
func cardLanded(played: Dictionary) -> void:
	player.showCardBuff(played)
	match played["kind"]:
		CardData.Kind.ATTACK, CardData.Kind.MAGIC:
			enemies.showHit(played)
			var damage: int = played["enemy_damage"]
			if damage >= battle.enemy.max_hp * BIG_HIT_SHARE:
				camera.shakeBy(BIG_HIT_SHAKE)
				hitStop()
		CardData.Kind.BLOCK:
			player.showBlock()
			player.popBlock(played)
		CardData.Kind.HEAL:
			enemies.showHeal(played)
			player.showHeal(played)


## The game holds still for an instant as a big hit lands. A pause or Resume
## meanwhile has the last word on the clock (WimiHitStop leaves it alone).
func hitStop() -> void:
	WimiHitStop.pulse(HIT_STOP_SECONDS)


func enemyAction(_enemy: Enemy) -> void:
	var hit: Dictionary = battle.enemy_turn()
	if player.showHit(hit):
		var damage: int = hit["damage"]
		camera.shakeFor(damage, battle.player.max_hp)
	effects.showHit(hit)
	if !flGameOver && battle.enemy.hp > 0:
		player.startTurn()


## The floor is over for the model, and what it gave shows. The cards go back into
## the deck, and the floor number goes up, as the forge opens (endFloor).
func clearFloor() -> void:
	floorEnded = battle.end_floor()
	floor_clear.play(floorEnded, enemies.fallenAt())


## On to the forge, or (Restart) to floor 0.
func endFloor(flForge: bool = true) -> void:
	stopFloorEndTimer()
	enemies.die()
	var ended: Dictionary = floorEnded if !floorEnded.is_empty() else battle.end_floor()
	floorEnded = {}
	player.endFloor()
	player.updateHUD()
	updateHUD()
	if flForge:
		forge.showReward(ended)
		openForge()


func startFloorEndTimer() -> void:
	timer_floor_end.start(FORGE_SECONDS)


func stopFloorEndTimer() -> void:
	timer_floor_end.stop()


func startFloor() -> void:
	game_scene.visible = true
	enemies.newEnemy()
	meetEnemy()
	player.draw(BattleRules.HAND_SIZE)


## A new enemy, with its own lines to go to, and the keys and the pad back on the hand.
func meetEnemy() -> void:
	player.hand_focus.wire()
	player.takeFocus()


func updateHUD() -> void:
	floor_number.text = str(battle.current_floor)
	lbl_floor_record.text = str(battle.record)


## Something opens over the battle, or it starts again: nothing is left half way.
func clearEffects() -> void:
	effects.clear()
	floor_clear.clear()


## The Game Over panel, over the battle: that stays in view, at rest.
func gameOver() -> void:
	camera.still()
	clearEffects()
	pops.clear()
	player.closePile()
	game_over_menu.open(battle)
	# Which jingle is a sound choice, not a rule: Godot's global generator.
	match randi_range(0, 1):
		0:
			Sfx.play(BattleSounds.GAME_OVER)
		1:
			Sfx.play(BattleSounds.GAME_OVER_VOICE)


func _on_btn_restart_pressed() -> void:
	battle.prepare_restart()
	floorEnded = {}
	endFloor(false)
	flGameOver = false
	game_over_menu.close()
	clearEffects()
	enemies.restart()
	player.restart()
	game_scene.visible = true
	meetEnemy()

#func _on_btn_forge_pressed():
	#openForge()


func openForge() -> void:
	camera.still()
	clearEffects()
	pops.clear()
	player.closePile()
	game_scene.visible = false
	game_over_menu.close()
	forge.visible = true
	forge.viewCards(player.getDeckCards())


func closeForge() -> void:
	forge.close()
	player.hideCards()


func continueGameScene() -> void:
	closeForge()
	startFloor()


func _on_timer_floor_end_timeout() -> void:
	endFloor(true)


## You died. If your last card killed the enemy too, the floor is not cleared.
func startGameOverTimer() -> void:
	flGameOver = true
	stopFloorEndTimer()
	timer_game_over.start(GAME_OVER_SECONDS)


func _on_timer_game_over_timeout() -> void:
	timer_game_over.stop()
	if flGameOver:
		gameOver()


func _on_btn_main_menu_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_background_song_finished() -> void:
	background_song.play()
