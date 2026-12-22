class_name GameOverMenu
extends CanvasLayer
## The end of a run: the floor you reached, your record, and what Restart keeps and
## the main menu loses. It fades in over the battle, darkened behind it, and covers
## the whole view, so nothing of the battle can be clicked or pointed at.

signal restartPressed
signal mainMenuPressed

const FADE_SECONDS: float = 0.4
## The buttons work from here on, once there is something to read: a click or a key
## meant for the battle presses nothing.
const READABLE_SECONDS: float = 0.25

@onready var page: Control = $Page
## The panel's side of the page. The shade behind it takes the mouse from the start.
@onready var middle: Control = $Page/Middle
@onready var lbl_floor: Label = $Page/Middle/Panel/Margin/Rows/lblFloor
@onready var lbl_new_record: Label = $Page/Middle/Panel/Margin/Rows/lblNewRecord
@onready var lbl_record: Label = $Page/Middle/Panel/Margin/Rows/lblRecord
@onready var btn_restart: Button = $Page/Middle/Panel/Margin/Rows/Choices/btnRestart
@onready var btn_main_menu: Button = $Page/Middle/Panel/Margin/Rows/Choices/btnMainMenu

var _fade: Tween
@onready var _focus: WimiFocus = Controls.addFocus(page, false)


func _ready() -> void:
	visible = false
	page.theme = GameTheme.get_theme()


## Shows how the run in `battle` went.
func open(battle: BattleModel) -> void:
	lbl_floor.text = tr("You reached floor %d") % battle.current_floor
	lbl_new_record.visible = battle.beat_record()
	lbl_record.text = tr("Your record: floor %d") % battle.record
	setPressable(false)
	_focus.controls = []
	get_viewport().gui_release_focus()
	visible = true
	# A hover tip of the battle's would stay up over everything until the mouse moves.
	Controls.leavePointer()
	page.modulate.a = 0.0
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel()
	_fade.tween_property(page, "modulate:a", 1.0, FADE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fade.tween_callback(letPress).set_delay(READABLE_SECONDS)


## The buttons work, Restart first.
func letPress() -> void:
	setPressable(true)
	# The arrows and Tab stay on the two buttons instead of reaching the battle. Only
	# now: it goes by where they are, and hidden they are nowhere yet.
	_focus.controls = [btn_restart, btn_main_menu]
	WimiFocus.wire_controls(_focus.controls)
	Controls.focus(btn_restart)


func setPressable(on: bool) -> void:
	middle.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if on else Control.MOUSE_BEHAVIOR_DISABLED


func close() -> void:
	if _fade != null:
		_fade.kill()
	visible = false


func _on_btn_restart_pressed() -> void:
	restartPressed.emit()


func _on_btn_main_menu_pressed() -> void:
	mainMenuPressed.emit()
