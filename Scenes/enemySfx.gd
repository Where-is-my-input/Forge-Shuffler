class_name EnemySfx
extends Node

@onready var sfx_sword: AudioStreamPlayer2D = $sfxSword


func playGetHit() -> void:
	sfx_sword.play()
