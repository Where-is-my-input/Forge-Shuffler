extends WimiTestCase


func after_each() -> void:
	WimiHitStop.cancel()
	Engine.time_scale = 1.0


func test_hit_stop_dips_and_restores() -> void:
	# A suite's first frames can be long (loading): one would fire both
	# pulses' timers at once, so let the frame time settle first.
	await frames(3)
	Engine.time_scale = 1.0
	WimiHitStop.pulse(0.05, 0.1)
	check_near(Engine.time_scale, 0.1, 0.0001, "time slows at once")
	check(WimiHitStop.is_active(), "is_active while it runs")
	WimiHitStop.pulse(0.15, 0.1)
	await tree.create_timer(0.08, true, false, true).timeout
	check_near(Engine.time_scale, 0.1, 0.0001, "an overlapping pulse keeps it slow")
	await tree.create_timer(0.15, true, false, true).timeout
	check_eq(Engine.time_scale, 1.0, "restored after the last pulse")


func test_a_pause_during_a_hit_stop_stays() -> void:
	await frames(3)
	Engine.time_scale = 1.0
	WimiHitStop.pulse(0.05, 0.1)
	Engine.time_scale = 0.0
	await _hit_stop_ends()
	check_eq(Engine.time_scale, 0.0, "paused meanwhile: still paused after it")


func test_resuming_during_a_hit_stop_stays() -> void:
	await frames(3)
	Engine.time_scale = 1.0
	WimiHitStop.pulse(0.05, 0.1)
	Engine.time_scale = 0.0
	Engine.time_scale = 1.0
	check(WimiHitStop.is_active(), "paused and resumed inside the pulse")
	await _hit_stop_ends()
	check_eq(Engine.time_scale, 1.0, "the clock runs on")

	Engine.time_scale = 0.0
	WimiHitStop.pulse(0.05, 0.1)
	check_eq(Engine.time_scale, 0.0, "a pulse in a paused game doesn't start it")
	Engine.time_scale = 1.0
	await _hit_stop_ends()
	check_eq(Engine.time_scale, 1.0, "resumed meanwhile: not frozen again")

	Engine.time_scale = 0.0
	await WimiHitStop.pulse(0.05, 0.1)
	check_eq(Engine.time_scale, 0.0, "left alone, it is paused as before")


func test_a_pulse_after_the_clock_changed_goes_back_to_the_new_scale() -> void:
	await frames(3)
	Engine.time_scale = 1.0
	WimiHitStop.pulse(0.05, 0.1)
	Engine.time_scale = 0.0
	WimiHitStop.pulse(0.1, 0.1)
	await _hit_stop_ends()
	check_eq(Engine.time_scale, 0.0, "paused between two overlapping pulses: still paused")

	Engine.time_scale = 1.0
	WimiHitStop.pulse(0.05, 0.1)
	Engine.time_scale = 2.0
	WimiHitStop.pulse(0.1, 0.1)
	check_near(Engine.time_scale, 0.1, 0.0001, "the second pulse slows the new speed")
	await _hit_stop_ends()
	check_eq(Engine.time_scale, 2.0, "and goes back to it")


func test_cancel_ends_a_hit_stop_at_once() -> void:
	await frames(3)
	Engine.time_scale = 2.0
	WimiHitStop.pulse(0.05, 0.1)
	WimiHitStop.pulse(0.1, 0.05)
	WimiHitStop.cancel()
	check(not WimiHitStop.is_active(), "no pulse left, however many overlapped")
	check_eq(Engine.time_scale, 2.0, "back to the scale before the first")
	# The value the pulses held: they would take it for their own.
	Engine.time_scale = 0.05
	await _real_seconds(0.2)
	check_eq(Engine.time_scale, 0.05, "a cancelled pulse never touches the clock again")
	check(not WimiHitStop.is_active(), "nor the count of pulses")


func test_cancel_leaves_a_clock_someone_else_set() -> void:
	await frames(3)
	Engine.time_scale = 1.0
	WimiHitStop.pulse(0.05, 0.1)
	Engine.time_scale = 0.0
	WimiHitStop.cancel()
	check_eq(Engine.time_scale, 0.0, "paused during the pulse: still paused")
	Engine.time_scale = 0.5
	WimiHitStop.cancel()
	check_eq(Engine.time_scale, 0.5, "with no pulse running it does nothing")


func test_a_pulse_after_a_cancel_runs_its_own_length() -> void:
	await frames(3)
	Engine.time_scale = 1.0
	WimiHitStop.pulse(0.05, 0.1)
	WimiHitStop.cancel()
	# The new pulse is long, so a slow frame can't end it before the check.
	WimiHitStop.pulse(1.0, 0.3)
	check_near(Engine.time_scale, 0.3, 0.0001, "the new pulse has its own scale")
	await _real_seconds(0.15)
	check(WimiHitStop.is_active(), "the cancelled one's end doesn't end it")
	check_near(Engine.time_scale, 0.3, 0.0001, "nor restores the clock early")
	await _hit_stop_ends()
	check_eq(Engine.time_scale, 1.0, "it restores the clock itself")


func _real_seconds(seconds: float) -> void:
	await tree.create_timer(seconds, true, false, true).timeout


func _hit_stop_ends() -> void:
	check(await wait_until(func() -> bool: return not WimiHitStop.is_active(), 2.0), "the hit stop ends")


func test_turn_scheduler_shares_turns_by_speed() -> void:
	var turns := WimiTurnScheduler.new({"fast": 50, "slow": 20})
	var counts := {"fast": 0, "slow": 0}
	for i in 70:
		counts[turns.next_actor(["fast", "slow"])] += 1
	check_near(counts["fast"], 50, 1, "speed 50 gets about 5/7 of the turns")
	check_near(counts["slow"], 20, 1, "speed 20 gets about 2/7")
	var preview := turns.peek_next(["fast", "slow"], 4)
	check_eq(preview.size(), 4, "peek returns the requested count")
	check_eq(turns.next_actor(["fast", "slow"]), preview[0], "peek does not change the schedule")
	check(turns.next_actor([]) == null, "no actors, no turn")
	check_eq(turns.next_actor(["slow"]), "slow", "dead actors are just left out")


func test_turn_scheduler_is_deterministic() -> void:
	var a := WimiTurnScheduler.new({1: 30, 2: 30, 3: 45})
	var b := WimiTurnScheduler.new({1: 30, 2: 30, 3: 45})
	check_eq(a.peek_next([1, 2, 3], 20), b.peek_next([1, 2, 3], 20), "same speeds, same order")


func test_daily_seed() -> void:
	var catalog := ["a", "b", "c", "d"]
	var day := WimiDailySeed.pick(catalog, 5, "salt", "2026-12-03")
	check_eq(day.size(), 5, "count picks")
	check_eq(day, WimiDailySeed.pick(catalog, 5, "salt", "2026-12-03"), "same day, same picks")
	check_ne(WimiDailySeed.pick(catalog, 8, "salt", "2026-12-04"), WimiDailySeed.pick(catalog, 8, "salt", "2026-12-03"), "another day differs")
	check(WimiDailySeed.today_key().length() == 10, "today_key is YYYY-MM-DD")
	check(WimiDailySeed.pick([], 3, "salt").is_empty(), "empty catalog, no picks")


func test_adaptive_picker_learns_and_avoids_repeats() -> void:
	var picker := WimiAdaptivePicker.new(["slash", "dash", "beam"], 42)
	var last: Variant = null
	for i in 30:
		var move: Variant = picker.next_move()
		check(move != last, "never the same move twice in a row")
		last = move
		picker.report(move == "beam")
	check(picker.weight("beam") > picker.weight("slash"), "the move that lands gains weight")
	check_near(picker.weight("slash"), picker.min_weight, 0.001, "misses fall to the floor weight")
	check(WimiAdaptivePicker.new([]).next_move() == null, "no moves, null")
