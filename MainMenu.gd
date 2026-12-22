class_name MainMenu
extends Control

const GAME_SCENE: String = "res://Scenes/main.tscn"
const STAGE: PackedScene = preload("res://Scenes/battle_stage.tscn")
const FIGURE: PackedScene = preload("res://Scenes/enemy_figure.tscn")
const CREDITS_SCENE: String = "res://Scenes/credits.tscn"

## The credits were opened from here: coming back, the focus is on their button again.
static var fromCredits: bool = false

@onready var how_to_play: HowToPlay = $HowToPlay
@onready var btn_how_to_play: Button = $VBoxContainer/btnHowToPlay
@onready var btn_credits: Button = $VBoxContainer/btnCredits


func _ready() -> void:
	Engine.time_scale = 1.0
	theme = GameTheme.get_ring_theme()
	var focus: WimiFocus = Controls.addFocus($VBoxContainer as Control)
	if fromCredits:
		focus.preferred = btn_credits
	fromCredits = false
	prepareBattle()


## Loads the battle and draws its room once, unseen behind this menu, the first time it
## opens. In a browser that takes up to a second, for the 3D shaders most of all: here it
## is the end of the loading, on pressing Play it would be a freeze.
func prepareBattle() -> void:
	if Global.battleScene != null:
		return
	Global.battleScene = load(GAME_SCENE) as PackedScene
	var stage: BattleStage = STAGE.instantiate() as BattleStage
	stage.z_index = RenderingServer.CANVAS_ITEM_Z_MIN
	add_child(stage)
	# A cut-out and a model with bones: the shader is another one for each.
	for kind: EnemyData.Kind in [EnemyData.Kind.CHUPA_CU, EnemyData.Kind.SAMARA] as Array[EnemyData.Kind]:
		var enemy: EnemyData = EnemyData.new()
		enemy.kind = kind
		var figure: EnemyFigure = FIGURE.instantiate() as EnemyFigure
		stage.stand(figure)
		figure.setup(enemy, stage.heightSeen(Vector3.ZERO, EnemyFigure.TALL[kind]))
		figure.place(Vector3.ZERO, 1.0, 0.0, 0.0)
	var tree: SceneTree = get_tree()
	for frame: int in 3:
		await tree.process_frame
	stage.queue_free()


func _on_credits_pressed() -> void:
	LoadCreditsScene()


func LoadGameScene() -> void:
	Global.newGame()
	get_tree().change_scene_to_packed(Global.battleScene)


func LoadCreditsScene() -> void:
	fromCredits = true
	get_tree().change_scene_to_file(CREDITS_SCENE)


func _on_btn_play_pressed() -> void:
	LoadGameScene()


func _on_btn_credits_pressed() -> void:
	LoadCreditsScene()


func _on_btn_how_to_play_pressed() -> void:
	how_to_play.open(btn_how_to_play)
