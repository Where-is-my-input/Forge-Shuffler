extends WimiTestCase
## WimiWheelInput on pretend devices: finding the wheel and the pedals, what a
## pedal reads wherever it rests, learning an axis, unplugging, and saved data.

const FakeDevices := preload("res://addons/wimi_input/tests/_fake_devices.gd")
const STEER := WimiWheelInput.STEER
const THROTTLE := WimiWheelInput.THROTTLE
const BRAKE := WimiWheelInput.BRAKE

var fake := FakeDevices.new()


## A G29 as device 3 beside a pad as device 0.
func g29() -> WimiWheelInput:
	fake.plug(0, FakeDevices.PAD)
	fake.plug(3, FakeDevices.G29)
	var input := fake.wheel_input()
	input.refresh()
	return input


## A wheel of a make whose layout isn't known, as device 3.
func unknown_wheel() -> WimiWheelInput:
	fake.plug(3, {"name": "Some Racing Wheel", "guid": "guid-w"})
	var input := fake.wheel_input()
	input.refresh()
	return input


# --- which devices -----------------------------------------------------------

func test_a_wheel_is_known_by_its_ids_and_by_its_name() -> void:
	check(WimiWheelInput.is_wheel({"name": "?", "vendor": 0x046d, "product": 0xc24f}), "a G29 by its ids")
	check(WimiWheelInput.is_wheel({"name": "?", "guid": FakeDevices.G29["guid"]}), "by the ids in its GUID")
	check(WimiWheelInput.is_wheel({"name": "MOZA R5 Base"}), "a maker of wheels")
	check(WimiWheelInput.is_wheel({"name": "Fanatec Wheel and Pedals"}), "one that says it is a wheel")
	check(not WimiWheelInput.is_wheel({"name": "Logitech F310", "vendor": 0x046d, "product": 0xc21d}), "not every Logitech")
	check(not WimiWheelInput.is_wheel({"name": "Fanatec ClubSport Pedals V3"}), "nor a wheel maker's pedals")
	check(not WimiWheelInput.is_wheel({"name": "Xbox Controller", "guid": "__XINPUT_DEVICE__"}), "nor a pad")
	check(not WimiWheelInput.is_wheel({}), "nor nothing")


func test_auto_picks_the_wheel_and_leaves_the_pads() -> void:
	var input := g29()
	check_eq(input.wheel_device(), 3, "the G29")
	check_eq(input.pedal_device(), 3, "its pedals with it")
	check(input.owns(3) and not input.owns(0) and not input.owns(-1), "it owns the wheel alone")
	check_eq(input.gamepads(), [0], "the pad is still a pad")
	check_eq(input.wheel_name(), "Logitech G29 Driving Force Racing Wheel", "by name")
	fake.unplug(3)
	input.refresh()
	check_eq(input.wheel_device(), -1, "none without it")
	check_eq(input.steer(), 0.0, "and nothing steers")


func test_off_is_no_wheel_and_no_pedals() -> void:
	var input := g29()
	fake.plug(6, FakeDevices.PEDALS)
	input.pick_pedals("0300000011110000222200000000aaaa", "Test Pedals")
	input.pick_wheel(WimiWheelInput.OFF)
	check_eq(input.wheel_device(), -1, "no wheel")
	check_eq(input.pedal_device(), -1, "no pedals")
	check_eq(input.gamepads(), [0, 3, 6], "every device is a pad again")


func test_a_picked_wheel_is_found_again_under_another_number() -> void:
	fake.plug(3, FakeDevices.BOARD)
	var input := fake.wheel_input()
	input.refresh()
	check_eq(input.wheel_device(), -1, "nothing about it looks like a wheel")
	var guid: String = FakeDevices.BOARD["guid"]
	input.pick_wheel(guid, "Arduino Leonardo")
	check_eq(input.wheel_device(), 3, "picked by hand")
	fake.unplug(3)
	input.refresh()
	check_eq(input.wheel_device(), -1, "unplugged")
	check_eq(input.mode, guid, "it stays picked")
	fake.plug(5, FakeDevices.BOARD)
	input.refresh()
	check_eq(input.wheel_device(), 5, "back as another device")
	fake.plug(5, {"name": "Arduino Leonardo", "guid": "changed"})
	input.refresh()
	check_eq(input.wheel_device(), 5, "by its name when a driver changed the GUID")


func test_plugging_a_second_wheel_in_does_not_take_over() -> void:
	var input := g29()
	fake.list.push_front({"device": 1, "name": "MOZA R5 Base", "guid": "guid-m"})
	input.refresh()
	check_eq(input.wheel_device(), 3, "the one in use stays")
	fake.unplug(3)
	input.refresh()
	check_eq(input.wheel_device(), 1, "until it goes")


func test_two_boards_alike_are_the_wheel_and_the_pedals() -> void:
	var guid: String = FakeDevices.BOARD["guid"]
	fake.plug(1, FakeDevices.BOARD)
	fake.plug(2, FakeDevices.BOARD)
	var input := fake.wheel_input()
	input.pick_wheel(guid, "Arduino Leonardo")
	input.pick_pedals(guid, "Arduino Leonardo")
	check_eq(input.wheel_device(), 1, "one is the wheel")
	check_eq(input.pedal_device(), 2, "the other the pedals")
	fake.unplug(2)
	input.refresh()
	check_eq(input.pedal_device(), 1, "with one left, the pedals are the wheel's")


func test_lost_and_found_are_for_plugging_only() -> void:
	var input := g29()
	watch_signals(input)
	input.refresh()
	check_no_signal(input, &"changed", "nothing new, nothing said")
	fake.unplug(0)
	input.refresh()
	check_no_signal(input, &"lost", "a pad leaving is no matter of the wheel's")
	fake.unplug(3)
	input.refresh()
	check_signal_args(input, &"lost", [3], -1, "the wheel went")
	fake.plug(7, FakeDevices.G29)
	input.refresh()
	check_signal_args(input, &"found", [7], -1, "and came back")
	input.pick_wheel(WimiWheelInput.OFF)
	input.pick_wheel(WimiWheelInput.AUTO)
	check_signal_count(input, &"lost", 1, "switching it off isn't losing it")
	check_signal_count(input, &"found", 1, "nor on, finding it")


# --- reading -----------------------------------------------------------------

func test_the_wheel_steers_to_both_ends() -> void:
	var input := g29()
	check_eq(input.steer(), 0.0, "in the middle")
	for at: float in [-1.0, -0.4, 0.4, 1.0]:
		fake.move(3, 0, at)
		check_near(input.steer(), at, 0.0001, "straight off the wheel")
	input.set_inverted(true)
	check_near(input.steer(), -1.0, 0.0001, "inverted")
	input.set_inverted(false)
	input.sensitivity = 2.0
	fake.move(3, 0, 0.25)
	check_near(input.steer(), 0.5, 0.0001, "twice as far")
	fake.move(3, 0, -0.8)
	check_near(input.steer(), -1.0, 0.0001, "never past full lock")
	input.sensitivity = 50.0
	check_eq(input.sensitivity, WimiWheelInput.MAX_SENSITIVITY, "held to its range")
	input.sensitivity = 1.0
	input.steer_deadzone = 0.1
	fake.move(3, 0, 0.09)
	check_eq(input.steer(), 0.0, "nothing in the dead zone")
	fake.move(3, 0, 0.55)
	check_near(input.steer(), 0.5, 0.0001, "and no jump out of it")
	fake.move(3, 0, 1.0)
	check_near(input.steer(), 1.0, 0.0001, "still all of it at the end")


func test_a_g29s_pedals_need_no_setting_up() -> void:
	var input := g29()
	check_eq(input.pedal(THROTTLE), 0.0, "0 is an axis nobody has heard from, not half a pedal")
	fake.move(3, 1, 1.0)
	fake.move(3, 2, 1.0)
	check_eq(input.pedal(THROTTLE), 0.0, "at rest")
	fake.move(3, 1, -1.0)
	check_near(input.pedal(THROTTLE), 1.0, 0.0001, "floored")
	check_eq(input.pedal(BRAKE), 0.0, "the brake is another axis")
	fake.move(3, 1, 0.0)
	# Half the travel, less a dead zone of 0.05: 0.45 / 0.95.
	check_near(input.pedal(THROTTLE), 0.4737, 0.0001, "half way")
	fake.move(3, 1, 0.92)
	check_eq(input.pedal(THROTTLE), 0.0, "not quite home is let go")


func test_a_g29_pedal_stamped_on_before_its_first_reading_still_rests_at_its_end() -> void:
	for first: float in [0.3, -0.4, -0.7]:
		var input := g29()
		fake.move(3, 1, first)
		input.pedal(THROTTLE)
		fake.move(3, 1, -1.0)
		check_near(input.pedal(THROTTLE), 1.0, 0.0001, "floored, first seen at %s" % first)
		fake.move(3, 1, 1.0)
		check_eq(input.pedal(THROTTLE), 0.0, "let go, first seen at %s" % first)


func test_an_unknown_wheels_pedals_are_worked_out_wherever_they_rest() -> void:
	for rest: float in [1.0, -1.0]:
		var input := unknown_wheel()
		fake.move(3, 1, rest * 0.97)
		check_eq(input.pedal(THROTTLE), 0.0, "resting at %s" % rest)
		fake.move(3, 1, -rest)
		check_near(input.pedal(THROTTLE), 1.0, 0.0001, "floored from %s" % rest)
		fake.unplug(3)
	for full: float in [1.0, -1.0]:
		var input := unknown_wheel()
		fake.move(3, 1, full * 0.02)
		check_eq(input.pedal(THROTTLE), 0.0, "resting at 0")
		fake.move(3, 1, full)
		check_near(input.pedal(THROTTLE), 1.0, 0.0001, "floored from 0 to %s" % full)
		fake.move(3, 1, full * -0.04)
		check_eq(input.pedal(THROTTLE), 0.0, "a little past its rest is nothing")
		fake.unplug(3)


func test_an_unknown_pedal_first_seen_half_way_is_put_right_when_it_comes_home() -> void:
	var input := unknown_wheel()
	fake.move(3, 1, 0.3)
	input.pedal(THROTTLE)
	fake.move(3, 1, -1.0)
	check_near(input.pedal(THROTTLE), 1.0, 0.0001, "floored")
	fake.move(3, 1, 0.45)
	check_eq(input.pedal(THROTTLE), 0.0, "on its way back")
	fake.move(3, 1, 1.0)
	check_eq(input.pedal(THROTTLE), 0.0, "home at the far end, not floored")
	fake.move(3, 1, 0.0)
	check_near(input.pedal(THROTTLE), 0.4737, 0.0001, "half way over the whole of its travel now")


func test_a_calibrated_pedal_and_its_dead_zone() -> void:
	var input := g29()
	input.set_pedal(THROTTLE, 4, 0.8, -0.6)
	check(input.is_calibrated(THROTTLE) and not input.is_calibrated(BRAKE), "the throttle alone")
	input.pedal_deadzone = 0.2
	for row: Vector2 in [Vector2(1.0, 0.0), Vector2(0.8, 0.0), Vector2(0.52, 0.0), Vector2(0.1, 0.375),
			Vector2(-0.6, 1.0), Vector2(-1.0, 1.0)]:
		# 1.4 of travel: 0.1 is half of it, and (0.5 - 0.2) / 0.8.
		fake.move(3, 4, row.x)
		check_near(input.pedal(THROTTLE), row.y, 0.0001, "at %s" % row.x)
	input.set_pedal(THROTTLE, 4, 0.5, 0.5)
	check(not input.is_calibrated(THROTTLE), "two ends alike are none")


func test_broken_readings_and_unknown_pedals_are_nothing() -> void:
	var input := g29()
	for value: float in [NAN, INF, -INF]:
		fake.move(3, 0, value)
		fake.move(3, 1, value)
		check_eq(input.steer(), 0.0, "steering at %s" % value)
		check_eq(input.pedal(THROTTLE), 0.0, "throttle at %s" % value)
		check(not input.feed_axis(3, 0, value), "nor is it learned from")
	check_eq(input.pedal(&"clutch"), 0.0, "no such pedal")
	check_eq(input.pedal(STEER), 0.0, "the steering is no pedal")


# --- pedals of their own -----------------------------------------------------

func test_a_pedal_set_apart_is_read_instead_of_the_wheels() -> void:
	var input := g29()
	fake.plug(6, FakeDevices.PEDALS)
	input.refresh()
	check_eq(input.pedal_device(), 3, "the wheel's until picked")
	var guid: String = FakeDevices.PEDALS["guid"]
	input.pick_pedals(guid, "Test Pedals")
	check_eq(input.pedal_device(), 6, "picked")
	check(input.owns(3) and input.owns(6), "both are the wheel's")
	fake.move(6, 1, 1.0)
	fake.move(3, 1, -1.0)
	fake.move(3, 0, 0.4)
	check_eq(input.pedal(THROTTLE), 0.0, "the wheel's own pedal doesn't count")
	fake.move(6, 1, -1.0)
	check_near(input.pedal(THROTTLE), 1.0, 0.0001, "the set's does")
	check_near(input.steer(), 0.4, 0.0001, "and the wheel steers")

	check_eq(input.set_pedal(THROTTLE, 0, 1.0, -1.0), [], "its axis 0 isn't the wheel's axis 0")
	check_eq(input.axis_of(STEER), 0, "which still steers")
	watch_signals(input)
	fake.unplug(6)
	input.refresh()
	check_signal_args(input, &"lost", [6], -1, "the set went")
	check_eq(input.pedal_device(), -1, "no pedals, and not the wheel's axes in their place")
	check_eq(input.pedal(THROTTLE), 0.0, "so nothing is pressed")
	input.pick_pedals(WimiWheelInput.WITH_WHEEL)
	check_eq(input.pedal_device(), 3, "back on the wheel")
	check_eq(input.axis_of(THROTTLE), -1, "a pedal on the steering's axis is let go of")
	check_eq(input.axis_of(STEER), 0, "and the steering kept")


func test_pedals_still_work_with_the_wheel_unplugged() -> void:
	var input := g29()
	fake.plug(6, FakeDevices.PEDALS)
	input.pick_pedals("0300000011110000222200000000aaaa", "Test Pedals")
	fake.unplug(3)
	input.refresh()
	fake.move(6, 1, 1.0)
	input.pedal(THROTTLE)
	fake.move(6, 1, -1.0)
	check_near(input.pedal(THROTTLE), 1.0, 0.0001, "floored")


func test_a_replugged_wheel_forgets_what_its_pedals_showed() -> void:
	var input := unknown_wheel()
	fake.move(3, 1, 1.0)
	input.pedal(THROTTLE)
	fake.unplug(3)
	input.refresh()
	fake.plug(3, {"name": "Some Racing Wheel", "guid": "guid-w"})
	input.refresh()
	check_eq(input.pedal(THROTTLE), 0.0, "nothing heard yet")
	fake.move(3, 1, -1.0)
	check_eq(input.pedal(THROTTLE), 0.0, "it may rest at the other end now")


# --- learning ----------------------------------------------------------------

func test_the_steering_is_learned_by_turning_the_wheel() -> void:
	var input := g29()
	watch_signals(input)
	input.begin_learn(STEER)
	check_eq(input.learning(), STEER, "waiting")
	fake.play(input, 3, 5, [0.0, 0.05, -0.04, 0.05])
	check_eq(input.learning(), STEER, "noise is nothing")
	fake.play(input, 3, 4, [0.1, 0.2, 0.36])
	check_eq(input.learning(), &"", "a quarter turn settles it")
	check_eq(input.axis_of(STEER), 4, "on the axis that turned")
	check(not input.is_inverted(), "the right way round")
	check_signal_args(input, &"learned", [STEER, []], -1, "nothing had to go")
	input.begin_learn(STEER)
	fake.play(input, 3, 4, [0.2, -0.1])
	check(input.is_inverted(), "right, and the axis went down")
	input.begin_learn(STEER, false)
	fake.play(input, 3, 4, [-0.3, -0.6])
	check(not input.is_inverted(), "asked for the left instead")


func test_a_pedal_is_learned_by_pressing_it_and_letting_go() -> void:
	var input := g29()
	watch_signals(input)
	input.begin_learn(THROTTLE)
	fake.play(input, 3, 2, [0.98, 0.5, -0.2, -0.95])
	check_eq(input.learning(), THROTTLE, "still down")
	fake.play(input, 3, 2, [0.0, 0.7, 0.96])
	check_eq(input.learning(), &"", "let go")
	check_eq(input.axis_of(THROTTLE), 2, "its axis")
	check(input.is_calibrated(THROTTLE), "both ends known")
	check_eq(input.axis_of(BRAKE), -1, "the brake was there, and has none now")
	check_signal_args(input, &"learned", [THROTTLE, [BRAKE]], -1, "which is told")
	check_eq(input.pedal(THROTTLE), 0.0, "at rest")
	fake.move(3, 2, -1.0)
	check_near(input.pedal(THROTTLE), 1.0, 0.0001, "floored")


func test_the_wheel_rocking_does_not_become_the_pedal() -> void:
	var input := g29()
	fake.move(3, 0, 0.02)
	input.begin_learn(BRAKE)
	fake.play(input, 3, 3, [0.99, 0.6])
	# Further than a pedal needs, and back.
	fake.play(input, 3, 0, [0.3, 0.7, 0.3, 0.02])
	check_eq(input.learning(), BRAKE, "the steering came and went")
	fake.play(input, 3, 3, [-1.0, 0.99])
	check_eq(input.axis_of(BRAKE), 3, "the pedal is the brake")
	check_eq(input.axis_of(STEER), 0, "the wheel still steers")


func test_learning_listens_to_the_right_device_only() -> void:
	var input := g29()
	input.begin_learn(STEER)
	check(not input.feed_axis(0, 1, 1.0), "the pad's stick")
	fake.play(input, 0, 1, [0.0, 1.0])
	check_eq(input.learning(), STEER, "is no wheel")
	check(input.feed_axis(3, 0, 0.0) == false, "a first reading is no movement")
	check(input.feed_axis(3, 0, 0.2), "this is, for a time-out to wait on")
	fake.unplug(3)
	input.refresh()
	check_eq(input.learning(), &"", "unplugged, there is nothing to learn from")
	input.begin_learn(&"clutch")
	check_eq(input.learning(), &"", "nor for a job there isn't")


func test_events_are_fed_as_they_come() -> void:
	var input := g29()
	input.begin_learn(STEER)
	var motion := InputEventJoypadMotion.new()
	motion.device = 3
	motion.axis = JOY_AXIS_RIGHT_X
	motion.axis_value = 0.1
	input.feed(motion)
	motion.axis_value = 0.9
	check(input.feed(motion), "it moved")
	check_eq(input.axis_of(STEER), int(JOY_AXIS_RIGHT_X), "learned from the events")
	check(not input.feed(InputEventKey.new()), "a key is let by")
	check(not input.feed(null), "and nothing")


# --- names, defaults and saved data ------------------------------------------

func test_buttons_are_named_as_on_the_wheel() -> void:
	var input := g29()
	check_eq(input.button_name(4), "Right paddle", "a G29's paddle")
	check_eq(input.button_name(24), "PS", "and its PS button")
	check_eq(input.button_name(40), "Button 40", "one it hasn't got")
	check_eq(input.button_name(-1), "-", "none")
	fake.unplug(3)
	fake.plug(3, {"name": "MOZA R5 Base", "guid": "guid-m"})
	input.refresh()
	check_eq(input.button_name(4), "Button 4", "another make's by its number")


func test_the_default_table_agrees_with_the_names() -> void:
	var buttons: Dictionary = WimiWheelInput.DEFAULTS["buttons"]
	for id: String in buttons:
		check(WimiWheelInput.G29_BUTTON_NAMES.has(buttons[id]), "%s has a name" % id)
	var used: Array[int] = []
	var menu: Dictionary = WimiWheelInput.DEFAULTS["menu"]
	for action: String in menu:
		var numbers: Array = menu[action]
		for number: int in numbers:
			check(not used.has(number), "button %d does one thing in a menu" % number)
			used.append(number)


func test_reset_puts_the_axes_back() -> void:
	var input := g29()
	input.set_steer(2, true)
	check_eq(input.axis_of(BRAKE), -1, "the steering took the brake's axis")
	input.sensitivity = 3.0
	input.reset()
	check_eq([input.axis_of(STEER), input.axis_of(THROTTLE), input.axis_of(BRAKE)], [0, 1, 2], "a G29's")
	check(not input.is_inverted(), "not inverted")
	check_eq(input.sensitivity, 1.0, "nor tuned")
	input.clear_axis(STEER)
	fake.move(3, 0, 1.0)
	check_eq(input.steer(), 0.0, "without an axis nothing steers")


func test_a_setup_comes_back_through_json() -> void:
	var input := g29()
	input.pick_wheel(str(FakeDevices.G29["guid"]), str(FakeDevices.G29["name"]))
	input.pick_pedals("guid-p", "Pedals")
	input.set_steer(3, true)
	input.set_pedal(THROTTLE, 3, 0.9, -0.7)
	input.sensitivity = 2.5
	input.steer_deadzone = 0.02
	input.pedal_deadzone = 0.1
	var back := fake.wheel_input()
	back.from_data(JSON.parse_string(JSON.stringify(input.to_data())))
	check_eq(back.to_data(), input.to_data(), "the same setup")
	check_eq(back.wheel_device(), 3, "and the wheel found at once")


func test_junk_in_the_saved_data_is_as_shipped() -> void:
	var shipped := WimiWheelInput.new().to_data()
	var input := fake.wheel_input()
	for junk: Variant in [null, 7, "x", [], {}, {"axes": 3, "mode": [1], "pedals": {"a": 1}},
			{"mode": "bad\nguid", "pedals_name": 7, "sensitivity": "fast", "pedal_deadzone": NAN},
			{"mode": "x".repeat(500), "axes": {"steer": [], "throttle": {"axis": 99}, "brake": {"axis": "2"}}},
			{"axes": {"throttle": {"axis": 1.5, "calibrated": "yes"}, "brake": {"calibrated": true, "rest": "a"}}}]:
		input.from_data(junk)
		check_eq(input.to_data(), shipped, "from %s" % str(junk).left(60))
	input.from_data({"sensitivity": 99, "axes": {"steer": {"axis": 1}, "brake": {"axis": -1}}})
	check_eq(input.sensitivity, WimiWheelInput.MAX_SENSITIVITY, "held to its range")
	check_eq(input.axis_of(THROTTLE), -1, "two jobs on one axis: the steering keeps it")
	check_eq(input.axis_of(BRAKE), -1, "and none is a choice")


func test_a_source_that_answers_nonsense_is_no_device() -> void:
	var input := WimiWheelInput.new()
	input.devices = func() -> Variant: return [null, 4, {}, {"device": "a", "name": "wheel"}, {"device": -2, "name": "wheel"}]
	input.read_axis = func(_device: int, _axis: int) -> Variant: return "left"
	input.refresh()
	check_eq(input.wheel_device(), -1, "no wheel in it")
	input.devices = func() -> Variant: return [{"device": 0, "name": "wheel"}]
	input.refresh()
	check_eq(input.wheel_device(), 0, "a wheel with no GUID")
	check_eq(input.steer(), 0.0, "that reads as nothing")
	input.devices = func() -> Variant: return null
	input.refresh()
	check_eq(input.wheel_device(), -1, "no list")
