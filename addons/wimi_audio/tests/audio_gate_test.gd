extends WimiTestCase
## Ported from UnsTRUCK's gate phase (tests/parallel_load_test.gd): every bus
## the gate touches comes back exactly as it was, the ones it must not touch
## are never touched, a bus the player had muted stays muted, and a second
## silence() does not take the muted state it made itself for the one to
## restore.

const WORLD := "WimiGateWorld"
const CAB := "WimiGateCab"
const MENU := "WimiGateMenu"
const VOLUMES := {WORLD: -3.0, CAB: -6.0, MENU: -2.0}

var _baseline: Dictionary = {}


func before_each() -> void:
	for bus: String in VOLUMES:
		var index := WimiAudioBus.ensure(bus)
		AudioServer.set_bus_volume_db(index, float(VOLUMES[bus]))
		AudioServer.set_bus_mute(index, false)
	# One the player had muted.
	AudioServer.set_bus_mute(AudioServer.get_bus_index(CAB), true)
	_baseline = {}
	for bus: String in VOLUMES:
		var index := AudioServer.get_bus_index(bus)
		_baseline[bus] = [AudioServer.get_bus_volume_db(index), AudioServer.is_bus_mute(index)]


func after_each() -> void:
	for bus: String in VOLUMES:
		WimiAudioBus.remove(bus)


func _make() -> WimiAudioGate:
	var gate := WimiAudioGate.new()
	gate.gated_buses = PackedStringArray([WORLD, CAB])
	add_node(gate)
	return gate


func test_silence_and_restore_exactly() -> void:
	var gate := _make()
	gate.restore(0.5)
	check(not gate.is_silenced() and _restored(), "restoring what was never silenced changes nothing")
	gate.silence()
	check(gate.is_silenced() and _muted(WORLD) and _muted(CAB), "silenced, the gated buses are muted")
	check(_untouched(MENU), "and the others are as they were")
	gate.silence()
	gate.restore(0.0)
	check(not gate.is_silenced() and _restored(), "silenced twice, then restored at once: every bus exactly as it was")


func test_fade_back_in() -> void:
	var gate := _make()
	var restored_signal: Array = []
	gate.restored.connect(func() -> void: restored_signal.append(true))
	gate.silence()
	gate.restore(0.5)
	var started := Time.get_ticks_msec()
	var world := AudioServer.get_bus_index(WORLD)
	var last := -INF
	var rises := true
	var steps := 0
	var cab_stayed_muted := true
	# The fade runs on game time, which a project whose tests run at --fixed-fps gets through faster
	# than the clock.
	var took := 0.0
	while gate.is_silenced() and Time.get_ticks_msec() - started < 4000:
		await tree.process_frame
		took += tree.root.get_process_delta_time()
		if not AudioServer.is_bus_mute(world):
			var volume := AudioServer.get_bus_volume_db(world)
			rises = rises and volume >= last
			last = volume
			steps += 1
		cab_stayed_muted = cab_stayed_muted and AudioServer.is_bus_mute(AudioServer.get_bus_index(CAB))
	check(_restored() and not gate.is_silenced(), "faded back in, then every bus exactly as it was")
	check(rises and steps >= 5 and took >= 0.4 and took < 2.5, "over %d steps in %.2f s, rising all the way" % [steps, took])
	check(cab_stayed_muted, "the bus the player had muted stayed muted throughout")
	check_eq(restored_signal.size(), 1, "restored() fires once")


func test_silence_again_halfway() -> void:
	var gate := _make()
	gate.silence()
	gate.restore(0.5)
	await tree.create_timer(0.2).timeout
	gate.silence()
	check(gate.is_silenced() and not gate.is_fading() and _muted(WORLD), "silenced again halfway back in: silent again")
	gate.restore(0.0)
	check(_restored(), "and restored: exactly what it was before the first, not the half-faded")


func test_fade_out_and_kept_buses() -> void:
	var gate := WimiAudioGate.new()
	var kept := PackedStringArray([MENU])
	for i in AudioServer.bus_count:
		var bus := String(AudioServer.get_bus_name(i))
		if not VOLUMES.has(bus):
			kept.append(bus)
	gate.kept_buses = kept
	add_node(gate)
	check(gate.target_buses() == PackedStringArray([WORLD, CAB]), "every bus but the kept ones is gated (%s)" % [gate.target_buses()])
	gate.silence(0.3)
	check(not _muted(WORLD) and gate.is_fading(), "a fade-out starts audible")
	check(await wait_until(func() -> bool: return _muted(WORLD), 2.0), "and ends muted")
	check(_untouched(MENU), "a kept bus is never touched")
	gate.set_saved_volume_db(WORLD, -9.0)
	gate.restore(0.0)
	check_near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(WORLD)), -9.0, 0.001,
		"a volume changed while silenced is the one restored")


func test_leaving_the_tree_restores() -> void:
	var gate := _make()
	gate.silence()
	gate.get_parent().remove_child(gate)
	check(_restored(), "a gate leaving the tree never leaves sound muted")
	gate.free()


func _muted(bus: String) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func _untouched(bus: String) -> bool:
	var index := AudioServer.get_bus_index(bus)
	var before: Array = _baseline[bus]
	return is_equal_approx(AudioServer.get_bus_volume_db(index), float(before[0])) and AudioServer.is_bus_mute(index) == bool(before[1])


func _restored() -> bool:
	for bus: String in VOLUMES:
		if not _untouched(bus):
			return false
	return true
