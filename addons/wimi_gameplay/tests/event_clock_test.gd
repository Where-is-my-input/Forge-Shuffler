extends WimiTestCase
## WimiEventClock: rounding up, ties by rank, leaving the queue, a speed change
## counting from the next queueing, and a preview that changes nothing and
## comes true.


## Plays `turns` turns for real on `ticks`, as a game would (the actor is out
## of the queue while it acts): [actor, tick, actor, tick...], as preview() has it.
func _play(ticks: PackedInt64Array, ranks: PackedInt64Array, speeds: PackedInt64Array, turns: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	for i in turns:
		var who := WimiEventClock.next(ticks, ranks)
		var clock := ticks[who]
		ticks[who] = WimiEventClock.NOT_QUEUED
		out.append(who)
		out.append(clock)
		ticks[who] = clock + WimiEventClock.delay(speeds[who])
	return out


func _delays(speeds: PackedInt64Array) -> PackedInt64Array:
	var out := PackedInt64Array()
	for speed in speeds:
		out.append(WimiEventClock.delay(speed))
	return out


func test_event_clock_delay_rounds_up() -> void:
	check_eq(WimiEventClock.delay(10), 100, "speed 10: exact")
	check_eq(WimiEventClock.delay(8), 125, "speed 8: exact")
	check_eq(WimiEventClock.delay(3), 334, "speed 3: 333.3 rounds up")
	check_eq(WimiEventClock.delay(7), 143, "speed 7: 142.9 rounds up")
	check_eq(WimiEventClock.delay(1000), 1, "speed 1000: 1 tick")
	check_eq(WimiEventClock.delay(3000), 1, "never under 1 tick")
	check_eq(WimiEventClock.delay(0), 1000, "a speed under 1 counts as 1")
	check_eq(WimiEventClock.delay(-4), 1000, "a negative one too")
	check_eq(WimiEventClock.delay(7, 60), 9, "another numerator: 60 / 7 rounds up")
	for speed in range(1, 1200):
		var ticks := WimiEventClock.delay(speed)
		check(ticks * speed >= 1000 and (ticks - 1) * speed < 1000, "speed %d: the least number that covers 1000" % speed)


func test_event_clock_ties_go_by_rank() -> void:
	var ticks := PackedInt64Array([100, 90, 100, 90])
	var ranks := PackedInt64Array([0, 3, 1, 2])
	check_eq(WimiEventClock.next(ticks, ranks), 3, "the smaller tick, then the lower rank")
	check_eq(WimiEventClock.order(ticks, ranks), PackedInt32Array([3, 1, 0, 2]), "the whole queue the same way")
	check(WimiEventClock.before(90, 9, 100, 0), "a smaller tick beats any rank")
	check(WimiEventClock.before(90, 0, 90, 1) and not WimiEventClock.before(90, 1, 90, 0), "a tie goes to the lower rank")
	check(not WimiEventClock.before(90, 1, 90, 1), "nothing is before itself")


func test_event_clock_leaves_out_who_is_not_queued() -> void:
	var out := WimiEventClock.NOT_QUEUED
	var ranks := PackedInt64Array([0, 1, 2])
	check_eq(WimiEventClock.next(PackedInt64Array([out, 300, 200]), ranks), 2, "the first is out of the queue")
	check_eq(WimiEventClock.order(PackedInt64Array([out, 300, 200]), ranks), PackedInt32Array([2, 1]))
	var seen := WimiEventClock.preview(PackedInt64Array([out, 300, 200]), ranks, PackedInt64Array([1, 100, 100]), 4)
	check_eq(seen, PackedInt64Array([2, 200, 1, 300, 2, 300, 1, 400]), "nor in the preview (300 and 400 are ties)")
	check_eq(WimiEventClock.next(PackedInt64Array([0, 5, 5]), ranks), 0, "tick 0 is a tick like any other")
	var nobody := PackedInt64Array([out, out, out])
	check_eq(WimiEventClock.next(nobody, ranks), -1, "nobody queued")
	check_eq(WimiEventClock.order(nobody, ranks).size(), 0)
	check_eq(WimiEventClock.preview(nobody, ranks, ranks, 5).size(), 0)
	check_eq(WimiEventClock.next(PackedInt64Array(), PackedInt64Array()), -1, "no actors at all")


func test_event_clock_preview_comes_true_and_changes_nothing() -> void:
	var speeds := PackedInt64Array([10, 8, 7, 3, 10])
	var ranks := PackedInt64Array([4, 2, 0, 1, 3])
	var delays := _delays(speeds)
	var ticks := delays.duplicate()
	var preview := WimiEventClock.preview(ticks, ranks, delays, 200)
	check_eq(preview.size(), 400, "an actor and a tick for each turn")
	check_eq(ticks, delays, "the ticks are as they were")
	check_eq(ranks, PackedInt64Array([4, 2, 0, 1, 3]), "the ranks too")
	check_eq(WimiEventClock.preview(ticks, ranks, delays, 200), preview, "asked again, the same answer")
	check_eq(WimiEventClock.preview(ticks, ranks, delays, 6), preview.slice(0, 12), "a shorter one is its start")
	check_eq(WimiEventClock.preview(ticks, ranks, delays, 0).size(), 0, "none asked, none given")
	check_eq(_play(ticks, ranks, speeds, 200), preview, "and the turns played are those")


func test_event_clock_preview_counts_the_one_acting() -> void:
	# Actor 0 is acting at tick 100: out of the queue until its turn ends.
	var ticks := PackedInt64Array([WimiEventClock.NOT_QUEUED, 125])
	var ranks := PackedInt64Array([0, 1])
	var delays := PackedInt64Array([100, 125])
	check_eq(WimiEventClock.next(ticks, ranks), 1)
	ticks[0] = 100 + delays[0]
	check_eq(WimiEventClock.preview(ticks, ranks, delays, 4), PackedInt64Array([1, 125, 0, 200, 1, 250, 0, 300]),
		"its own next turn is in it")


func test_event_clock_speed_change_counts_from_the_next_queueing() -> void:
	var ranks := PackedInt64Array([0, 1])
	var speeds := PackedInt64Array([10, 8])
	var ticks := _delays(speeds)
	speeds[1] = 20
	check_eq(ticks[1], 125, "the queued tick doesn't move")
	check_eq(_play(ticks, ranks, speeds, 5), PackedInt64Array([0, 100, 1, 125, 1, 175, 0, 200, 1, 225]),
		"125 as queued, then every 50")
	check_eq(WimiEventClock.preview(PackedInt64Array([100, 125]), ranks, _delays(speeds), 5),
		PackedInt64Array([0, 100, 1, 125, 1, 175, 0, 200, 1, 225]), "the preview says the same")


func test_event_clock_carries_nothing_over() -> void:
	# Speed 3: 334 ticks a turn, every turn. A meter (WimiTurnScheduler) keeps
	# the overshoot, so its third turn comes at tick 1000 and not at 1002.
	var ticks := PackedInt64Array([WimiEventClock.delay(3)])
	check_eq(_play(ticks, PackedInt64Array([0]), PackedInt64Array([3]), 3), PackedInt64Array([0, 334, 0, 668, 0, 1002]))


func test_event_clock_large_counts() -> void:
	var speeds := PackedInt64Array()
	var ranks := PackedInt64Array()
	for i in 50:
		speeds.append(1 + (i * 37) % 61)
		ranks.append((i * 7) % 50)
	var delays := _delays(speeds)
	var preview := WimiEventClock.preview(delays, ranks, delays, 5000)
	check_eq(preview.size(), 10000, "5,000 turns of 50 actors")
	check_eq(WimiEventClock.preview(delays, ranks, delays, 5000), preview, "the same twice")
	var turns := PackedInt64Array()
	turns.resize(50)
	var in_order := true
	for i in range(0, preview.size(), 2):
		turns[preview[i]] += 1
		check_eq(preview[i + 1], turns[preview[i]] * delays[preview[i]], "turn %d falls on a multiple of its delay" % i)
		if i > 0:
			in_order = in_order and WimiEventClock.before(preview[i - 1], ranks[preview[i - 2]], preview[i + 1], ranks[preview[i]])
	check(in_order, "each turn after the one before it")
	var late := PackedInt64Array([1 << 40, (1 << 40) + 1])
	check_eq(WimiEventClock.preview(late, PackedInt64Array([0, 1]), PackedInt64Array([100, 100]), 3),
		PackedInt64Array([0, 1 << 40, 1, (1 << 40) + 1, 0, (1 << 40) + 100]), "ticks past 32 bits")
