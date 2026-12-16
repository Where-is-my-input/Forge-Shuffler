class_name GameSfx
extends WimiSfx
## The autoload "Sfx": wimi_audio's sound player with the battle's bank
## (BattleSounds). Sounds play flat, from the middle of the stereo field.
## Buttons stay quiet and the library's example sounds stay out, as in the
## jam build; the forge's hammers and the music keep their own players.


func _init() -> void:
	include_example_bank = false
	auto_click_buttons = false


func _ready() -> void:
	add_bank(BattleSounds.bank())
	super._ready()
	# Load every sound now, so the first hit of a run doesn't wait on the disk.
	for event: StringName in event_names():
		variants(event)
