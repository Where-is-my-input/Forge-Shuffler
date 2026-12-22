class_name GameSfx
extends WimiSfx
## The autoload "Sfx": wimi_audio's sound player with the game's bank
## (BattleSounds). Sounds play flat, from the middle of the stereo field. The
## menus' buttons click, Back lower; the forge's, the piles' and the pile view's
## don't: their scenes set the module's NO_CLICK_META on them. The library's
## example sounds stay out; the forge's hammers and the music keep their own
## players.


func _init() -> void:
	include_example_bank = false
	click_event = BattleSounds.MENU_CLICK
	back_event = BattleSounds.MENU_BACK


func _ready() -> void:
	add_bank(BattleSounds.bank())
	super._ready()
	# Load every sound now, so the first hit of a run doesn't wait on the disk.
	for event: StringName in event_names():
		variants(event)
