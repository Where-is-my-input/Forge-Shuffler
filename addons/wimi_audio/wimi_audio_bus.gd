class_name WimiAudioBus
extends RefCounted
## AudioServer buses by name: create the ones a game's bus layout lacks, and
## read or set their volume as a 0..1 slider value.
##
##   WimiAudioBus.ensure_sfx_bus(&"SFX")          # limiter (and optional reverb)
##   WimiAudioBus.ensure(&"Music")
##   WimiAudioBus.set_volume_linear(&"Music", 0.6)
##
## A bus the layout (default_bus_layout.tres) already defines is never
## changed: its effects and volume are the layout's.


## Whether the bus exists.
static func exists(bus_name: StringName) -> bool:
	return AudioServer.get_bus_index(bus_name) >= 0


## The index of `bus_name`, creating it when missing: sending to `send` (or
## Master when that is missing too) at `volume_db`.
static func ensure(bus_name: StringName, send: StringName = &"Master", volume_db: float = 0.0) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index >= 0:
		return index
	AudioServer.add_bus()
	index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, send if exists(send) else &"Master")
	AudioServer.set_bus_volume_db(index, volume_db)
	return index


## Like ensure(); a bus it has to create also gets a light room reverb (when
## `reverb_wet` > 0) and a hard limiter at `ceiling_db`, so a burst of sounds at
## once never stacks into a blast.
static func ensure_sfx_bus(bus_name: StringName, ceiling_db: float = -1.0, reverb_wet: float = 0.0,
		send: StringName = &"Master", volume_db: float = 0.0, soft_limiter: bool = false) -> int:
	if exists(bus_name):
		return AudioServer.get_bus_index(bus_name)
	var index := ensure(bus_name, send, volume_db)
	if reverb_wet > 0.0:
		var reverb := AudioEffectReverb.new()
		reverb.predelay_msec = 20.0
		reverb.predelay_feedback = 0.1
		reverb.room_size = 0.35
		reverb.damping = 0.7
		reverb.spread = 0.8
		reverb.hipass = 0.25
		reverb.dry = 1.0
		reverb.wet = reverb_wet
		AudioServer.add_bus_effect(index, reverb)
	# soft_limiter: the soft-clip AudioEffectLimiter instead of the hard one.
	var limiter: AudioEffect = AudioEffectLimiter.new() if soft_limiter else AudioEffectHardLimiter.new()
	limiter.set("ceiling_db", ceiling_db)
	AudioServer.add_bus_effect(index, limiter)
	return index


## How far ahead of its output an AudioEffectHardLimiter looks, seconds: what
## goes through one comes out this much later (Godot's own fixed value).
const HARD_LIMITER_DELAY := 0.002


## How much later a sound on `bus_name` comes out for the limiters on its way to
## Master (Master's own included), seconds. AudioServer.get_output_latency()
## doesn't count it: add the two for the moment a sound is really heard (a
## rhythm game, a latency calibration). Only hard limiters that are on count; a
## delay or a reverb leaves the direct sound where it was.
static func delay_s(bus_name: StringName) -> float:
	var total := 0.0
	var index := AudioServer.get_bus_index(bus_name)
	while index >= 0:
		if not AudioServer.is_bus_bypassing_effects(index):
			for i in AudioServer.get_bus_effect_count(index):
				if AudioServer.is_bus_effect_enabled(index, i) and AudioServer.get_bus_effect(index, i) is AudioEffectHardLimiter:
					total += HARD_LIMITER_DELAY
		if index == 0:
			break
		# A bus only ever sends to one before it, so this ends.
		var next := AudioServer.get_bus_index(AudioServer.get_bus_send(index))
		index = next if next >= 0 and next < index else 0
	return total


## Whether `bus_name` has an effect of class `effect_class` (e.g.
## "AudioEffectHardLimiter").
static func has_effect(bus_name: StringName, effect_class: String) -> bool:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return false
	for i in AudioServer.get_bus_effect_count(index):
		if AudioServer.get_bus_effect(index, i).is_class(effect_class):
			return true
	return false


## Removes the bus if it exists.
static func remove(bus_name: StringName) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index > 0:
		AudioServer.remove_bus(index)


## The bus volume as a linear 0..1 value (0 when muted or missing).
static func get_volume_linear(bus_name: StringName) -> float:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0 or AudioServer.is_bus_mute(index):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(index))


## Sets the bus volume from a linear 0..1 value; 0 mutes it.
static func set_volume_linear(bus_name: StringName, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var value := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(index, value <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
