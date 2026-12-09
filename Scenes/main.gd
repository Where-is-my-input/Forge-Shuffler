class_name BattleScene
extends Node2D
## The battle screen: floors, the enemy's turn, the forge and Game Over. The
## rules and the run's state live in `battle`; this scene and its children
## play back what each step returns, with the jam build's timings.

const MAIN_MENU_SCENE: String = "res://Scenes/main_menu.tscn"

@onready var enemies: Enemies = $GameScene/Enemies
@onready var player: Player = $GameScene/Player
@onready var floor_number: Label = $GameScene/lblFloor/floorNumber
@onready var game_over_menu: Panel = $GameOverMenu
@onready var lbl_floor_record: Label = $GameScene/lblRecord/lblFloorRecord
@onready var game_scene: Node2D = $GameScene
@onready var forge: Forge = $Forge
@onready var game_over_audio_0: AudioStreamPlayer2D = $GameOverMenu/gameOverAudio0
@onready var game_over_audio_1: AudioStreamPlayer2D = $GameOverMenu/GameOverAudio1
@onready var background_song: AudioStreamPlayer2D = $BackgroundSong
@onready var timer_floor_end: Timer = $timerFloorEnd
@onready var timer_game_over: Timer = $timerGameOver
@onready var background: AnimatedSprite2D = $GameScene/background
@onready var timer_screen_shake: Timer = $timerScreenShake

## This battle's rules and state, drawing from Global's random number
## generator and ore stock. Made when the scene is instanced, before any
## child's _ready (Player and Enemies read it there).
var battle: BattleModel = BattleModel.new(Global.rng, Global.stock)
var flGameOver: bool = false
var backgroundPosition: Vector2

var backGroundShakes: int = 0


func _ready() -> void:
	backgroundPosition = background.position
	background_song.play()
	Global.cardAction.connect(cardAction)
	Global.enemyAction.connect(enemyAction)
	Global.enemyDead.connect(startFloorEndTimer)
	Global.gameOver.connect(startGameOverTimer)
	enemies.newEnemy()
	game_over_menu.visible = false
	updateHUD()
	Engine.time_scale = 1


## A card from the hand was played: its buff, the hand to the discard pile,
## its effect; a second later the enemy's turn.
func cardAction(card: Card) -> void:
	var played: Dictionary = battle.play_card(card.data)
	player.showCardBuff(played)
	player.endTurn()
	match card.data.kind:
		CardData.Kind.ATTACK, CardData.Kind.MAGIC:
			enemies.showHit(played)
		CardData.Kind.BLOCK:
			player.showBlock()
		CardData.Kind.HEAL:
			enemies.showHeal(played)
			player.showHeal(played)
	await get_tree().create_timer(1).timeout
	enemies.playTurn()


func enemyAction(_enemy: Enemy) -> void:
	var hit: Dictionary = battle.enemy_turn()
	if player.showHit(hit):
		startTimerScreenShake()
	if !flGameOver && battle.enemy.hp > 0:
		player.startTurn()


func startTimerScreenShake() -> void:
	backGroundShakes = 10
	timer_screen_shake.start(0.1)


func endFloor(flForge: bool = true) -> void:
	stopFloorEndTimer()
	enemies.die()
	battle.end_floor()
	player.endFloor()
	player.updateHUD()
	updateHUD()
	if flForge:
		openForge()


func startFloorEndTimer() -> void:
	timer_floor_end.start(3)


func stopFloorEndTimer() -> void:
	timer_floor_end.stop()


func startFloor() -> void:
	game_scene.visible = true
	enemies.newEnemy()
	player.draw(BattleRules.HAND_SIZE)


func updateHUD() -> void:
	floor_number.text = str(battle.current_floor)
	lbl_floor_record.text = str(battle.record)


func gameOver() -> void:
	game_over_menu.visible = true
	game_scene.visible = false
	# Which jingle is a sound choice, not a rule: Godot's global generator.
	match randi_range(0, 1):
		0:
			game_over_audio_0.play()
		1:
			game_over_audio_1.play()


func _on_btn_restart_pressed() -> void:
	battle.prepare_restart()
	endFloor(false)
	flGameOver = false
	game_over_menu.visible = false
	enemies.restart()
	player.restart()
	game_scene.visible = true

#func _on_btn_forge_pressed():
	#openForge()


func openForge() -> void:
	game_scene.visible = false
	game_over_menu.visible = false
	forge.visible = true
	forge.viewCards(player.getDeckCards())


func closeForge() -> void:
	forge.visible = false
	player.hideCards()


func continueGameScene() -> void:
	closeForge()
	startFloor()


func _on_timer_floor_end_timeout() -> void:
	endFloor(true)


func startGameOverTimer() -> void:
	flGameOver = true
	timer_game_over.start(5)


func _on_timer_game_over_timeout() -> void:
	timer_game_over.stop()
	if flGameOver:
		gameOver()


func _on_btn_main_menu_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_background_song_finished() -> void:
	background_song.play()


func _on_timer_screen_shake_timeout() -> void:
	if backGroundShakes <= 0:
		background.position = backgroundPosition
		timer_screen_shake.stop()
		return
	var pos: Vector2 = Vector2(10, 10)
	if backGroundShakes % 2 == 0:
		pos = Vector2(-10, -10)
	background.position += pos
	backGroundShakes -= 1
