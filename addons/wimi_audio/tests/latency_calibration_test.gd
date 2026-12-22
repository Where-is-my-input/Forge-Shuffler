extends WimiTestCase
## WimiLatencyCalibration: what a player's presses say of the delay they hear or see.

const V := WimiLatencyCalibration.Verdict


## A press at each of `deltas` from its beat, from the first beat that counts on.
func _measure(deltas: Array[float]) -> WimiLatencyCalibration:
	var made := WimiLatencyCalibration.new(5000.0)
	for i in deltas.size():
		made.press(made.time_of(made.warmup + i) + deltas[i])
	return made


func test_the_middle_value_is_the_proposal() -> void:
	var made := _measure([40.0, 38.0, 45.0, 41.4, 39.0, 300.0, 40.0, 42.0, 44.0])
	check_eq(made.verdict(), V.OK, "one press lost spoils nothing")
	check_eq([made.measured_ms(), made.proposal_ms()], [41, 41], "the middle one, in whole ms")
	made = _measure([-20.0, -30.0, -22.0, -28.0, -25.0, -26.0])
	check_eq(made.proposal_ms(), -26, "who presses early; of six, between the two in the middle")
	made = _measure([310.0, 300.0, 290.0, 300.0, 305.0])
	check_eq([made.measured_ms(), made.proposal_ms()], [300, made.max_offset_ms], "no more than the game accepts")
	made = _measure([-180.0, -170.0, -190.0, -180.0, -180.0])
	check_eq(made.proposal_ms(), made.min_offset_ms, "nor less")


func test_presses_that_do_not_count() -> void:
	var made := WimiLatencyCalibration.new(1000.0)
	for beat in made.warmup:
		check_eq(made.press(made.time_of(beat) + 200.0), beat, "beat %d is heard" % beat)
	check_eq(made.verdict(), V.FEW, "but the first ones don't count")
	check_eq(made.press(made.time_of(4) + 450.0), -1, "too far from any")
	check_eq(made.press(made.time_of(-1)), -1, "before the first")
	check_eq(made.press(made.time_of(made.beats)), -1, "after the last")
	for beat in range(made.warmup, made.beats):
		made.press(made.time_of(beat) + 10.0)
	made.press(made.time_of(6) + 120.0)
	check_eq([made.verdict(), made.measured_ms()], [V.OK, 10], "none of it gets in the way")


func test_no_rhythm_no_proposal() -> void:
	check_eq(_measure([-300.0, 250.0, 20.0, -140.0, 330.0, -60.0, 180.0, -220.0, 90.0]).verdict(), V.SCATTERED, "all over the place")
	var hammered := WimiLatencyCalibration.new()
	var time := 2500.0
	while time < 11500.0:
		hammered.press(time)
		time += 110.0
	check_eq(hammered.verdict(), V.SCATTERED, "hammering is no rhythm")
	check_eq(_measure([5.0, 5.0, 5.0, 5.0]).verdict(), V.FEW, "four are few")
	check_eq(WimiLatencyCalibration.new().verdict(), V.FEW, "and none")


func test_another_tempo() -> void:
	var made := WimiLatencyCalibration.new(0.0)
	made.beat_ms = 500.0
	made.beats = 8
	made.warmup = 2
	made.max_distance_ms = 200.0
	for beat in made.beats:
		check_eq(made.press(beat * 500.0 + 60.0), beat, "beat %d" % beat)
	check_eq([made.verdict(), made.proposal_ms()], [V.OK, 60], "measured the same")
