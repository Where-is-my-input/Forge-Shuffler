class_name FloorBanner
extends TurnBanner
## "Floor 3 cleared", in the turn banner's look and place, with what the floor gave
## under it: each ore's icon and words, or nothing when it gave none.

## Up until just before the forge opens.
const HOLD_CLEARED: float = 1.45
const ICON: int = 24
## The middle of its top edge.
const TOP: Vector2 = Vector2(576, 272)

@onready var lbl_title: Label = $Lines/lblTitle
## An icon and a label for each of the three ores, in FloorReward.words' order.
@onready var gains: HBoxContainer = $Lines/Gains


func _ready() -> void:
	super._ready()
	for ore: int in GameTheme.Ore.size():
		(gains.get_child(ore * 2) as TextureRect).texture = GameTheme.ore_icon(ore as GameTheme.Ore, ICON)


func announceFloor(reward: FloorReward) -> void:
	lbl_title.text = reward.title
	gains.visible = false
	for ore: int in reward.words.size():
		var given: bool = reward.words[ore] != ""
		(gains.get_child(ore * 2) as TextureRect).visible = given
		var label: Label = gains.get_child(ore * 2 + 1) as Label
		label.visible = given
		label.text = reward.words[ore]
		gains.visible = gains.visible or given
	reset_size()
	position = (TOP - Vector2(size.x / 2.0, 0.0)).round()
	announce(HOLD_CLEARED)
