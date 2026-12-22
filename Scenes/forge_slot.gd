class_name ForgeSlot
extends Panel
## One card's place in the forge: the card, its buff and when the next buff
## level comes, and the three buttons with their prices. The buttons ask
## BattleRules, paying from Global.stock and rolling with Global.rng; what is
## shown comes from ForgePreview.

## The card is drawn this much smaller than in the hand.
const CARD_SCALE: float = 0.93
## A held button acts again after this many seconds, so a slow click acts once...
const FIRST_REPEAT_SECONDS: float = 0.3
## ...and from then on every this many.
const REPEAT_SECONDS: float = 0.09

@onready var card_place: Control = $cardPlace
@onready var lbl_buff: Label = $lblBuff
@onready var btn_upgrade: ForgeButton = $btnUpgrade
@onready var btn_buff_up: ForgeButton = $btnBuffLvlUp
@onready var btn_regenerate: ForgeButton = $btnRegenerate
@onready var hold_timer: Timer = $holdTimer

var card: Card
## Plays what the buttons do. The forge gives it.
var effects: ForgeEffects
## What the held button does: returns whether it was done. One timer repeats
## it, so pressing again starts the wait over and never adds a second loop.
var heldAction: Callable


func _ready() -> void:
	btn_upgrade.icon = GameTheme.ore_icon(GameTheme.Ore.ORE, Forge.PRICE_ICON)
	btn_buff_up.icon = GameTheme.ore_icon(GameTheme.Ore.BUFF, Forge.PRICE_ICON)
	btn_regenerate.icon = GameTheme.ore_icon(GameTheme.Ore.REGENERATE, Forge.PRICE_ICON)


## What the focus stops at here, from the top down.
func stops() -> Array[Control]:
	return [lbl_buff, btn_upgrade, btn_buff_up, btn_regenerate]


## Puts `shown` in this place.
func setCard(shown: Card) -> void:
	card = shown
	card.view(card_place.get_global_rect().get_center(), true)
	refresh()


## Shows the card's buff line and the buttons as the card and the stock are now.
func refresh() -> void:
	var preview: ForgePreview = ForgePreview.new(card.data, Global.stock)
	lbl_buff.text = preview.buff_text
	lbl_buff.tooltip_text = preview.buff_tip
	lbl_buff.theme_type_variation = &"SmallGoldLabel" if card.data.buff_active else &"SmallMutedLabel"
	showButton(btn_upgrade, preview.upgrade_text, preview.upgrade_tip, preview.can_upgrade)
	showButton(btn_buff_up, preview.buff_up_text, preview.buff_up_tip, preview.can_buff_up)
	showButton(btn_regenerate, preview.regenerate_text, preview.regenerate_tip, preview.can_regenerate)


func showButton(button: ForgeButton, caption: String, tip: String, payable: bool) -> void:
	button.text = caption
	button.tooltip_text = tip
	button.disabled = !payable


## One Upgrade, if the stock pays for it. If not (a greyed button pressed, or a held
## one that ran out), the ore's counter says so; the same for the other two.
func upgrade() -> bool:
	var forged: Dictionary = BattleRules.forge_upgrade(card.data, Global.stock)
	if !forged["done"]:
		effects.cantPay(GameTheme.Ore.ORE)
		return false
	card.showData()
	Global.oreSpent.emit()
	effects.upgraded(card)
	if forged["buff_level_up"]:
		effects.unlocked(card)
	return true


## One Buff+, if the stock pays for it.
func buffLevelUp() -> bool:
	if !BattleRules.forge_buff_up(card.data, Global.stock)["done"]:
		effects.cantPay(GameTheme.Ore.BUFF)
		return false
	card.showData()
	Global.buffLvlOreSpent.emit()
	effects.unlocked(card)
	return true


## Rerolls the card, if the stock pays for it.
func regenerate() -> bool:
	if !BattleRules.forge_regenerate(card.data, Global.stock, Global.rng)["done"]:
		effects.cantPay(GameTheme.Ore.REGENERATE)
		return false
	Global.regenerateOreSpent.emit()
	effects.regenerated(card)
	return true


## Does `action` now, and again while the button is held and the ore lasts.
func hold(action: Callable) -> void:
	heldAction = action
	hold_timer.start(FIRST_REPEAT_SECONDS)
	# Leaves the wait just started alone: only those after it take this.
	hold_timer.wait_time = REPEAT_SECONDS
	_on_hold_timer_timeout()


func stopHolding() -> void:
	hold_timer.stop()


func _on_hold_timer_timeout() -> void:
	if !heldAction.call():
		stopHolding()


func _on_btn_upgrade_button_down() -> void:
	hold(upgrade)


func _on_btn_buff_lvl_up_button_down() -> void:
	hold(buffLevelUp)


func _on_btn_regenerate_button_down() -> void:
	regenerate()
