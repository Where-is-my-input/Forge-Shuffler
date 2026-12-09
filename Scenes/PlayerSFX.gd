class_name PlayerSfx
extends Node

@onready var sfx_get_block: AudioStreamPlayer2D = $sfxGetBlock
@onready var sfx_heal: AudioStreamPlayer2D = $sfxHeal
@onready var sfx_break_block: AudioStreamPlayer2D = $sfxBreakBlock
@onready var sfx_get_hit: AudioStreamPlayer2D = $sfxGetHit
@onready var sfx_miss: AudioStreamPlayer2D = $sfxMiss


func playGetBlock() -> void:
	sfx_get_block.play()


func playHeal() -> void:
	sfx_heal.play()


func playBreakBlock() -> void:
	sfx_break_block.play()


func playGetHit() -> void:
	sfx_get_hit.play()


func playMiss() -> void:
	sfx_miss.play()
