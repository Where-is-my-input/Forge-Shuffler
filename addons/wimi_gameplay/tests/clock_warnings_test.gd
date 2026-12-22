extends WimiTestCase
## WimiClockWarnings: each warning once, whatever the clock does on the way.

const C := WimiClockWarnings.Call


## What a clock running from `from` to `to` calls for, as [seconds shown, call].
func _run(clock: WimiClockWarnings, from: float, to: float, step: float = 0.1) -> Array:
	var out: Array = []
	var left := from
	while left > to - 0.0001:
		var said := clock.read(left)
		if said != C.NOTHING:
			out.append([WimiClockWarnings.shown(left), said])
		left -= step
	return out


func test_marks_then_ticks() -> void:
	check_eq(_run(WimiClockWarnings.new([30, 60], 3), 65.0, 0.0),
		[[60, C.WARNING], [30, C.WARNING], [3, C.TICK], [2, C.TICK], [1, C.TICK]], "each once, and none at zero")


func test_who_joins_late_and_who_lags() -> void:
	var clock := WimiClockWarnings.new([60, 30], 10)
	check_eq(clock.read(45.0), C.NOTHING, "the first reading says nothing")
	check_eq(clock.read(28.0), C.WARNING, "a jump over a mark still warns")
	check_eq([clock.read(31.0), clock.read(29.5), clock.read(28.0)], [C.NOTHING, C.NOTHING, C.NOTHING], "set back, nothing twice")
	check_eq(clock.read(0.0), C.NOTHING, "the end is the game's to say")
	clock.reset()
	check_eq([clock.read(61.0), clock.read(60.0)], [C.NOTHING, C.WARNING], "and again in the next round")


func test_one_jump_over_two_marks_warns_once() -> void:
	var clock := WimiClockWarnings.new([60, 30], 10)
	clock.read(70.0)
	check_eq([clock.read(20.0), clock.read(19.0)], [C.WARNING, C.NOTHING], "with the time there is")
