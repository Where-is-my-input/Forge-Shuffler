extends WimiTestCase
## WimiPadRegistry: pads keep their place and their key across plugging order,
## hot-plugging and restarts; identical pads go by order among themselves.

const A := {"name": "Xbox Controller", "guid": "guid-a"}
const B := {"name": "DualSense", "guid": "guid-b"}
const C := {"name": "Switch Pro", "guid": "guid-c"}


func pad(kind: Dictionary, device: int) -> Dictionary:
	return {"device": device, "name": kind["name"], "guid": kind["guid"], "style": 0}


func test_pads_are_listed_in_the_order_they_were_first_seen_whatever_order_they_are_plugged_in() -> void:
	var pads := WimiPadRegistry.new()
	var first := pads.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	check_eq(first, [WimiPadRegistry.key_for("guid-a", "Xbox Controller"), WimiPadRegistry.key_for("guid-b", "DualSense"), WimiPadRegistry.key_for("guid-c", "Switch Pro")], "three new pads, in order")
	check_eq(pads.devices(), [0, 1, 2], "slot order")
	var reversed := pads.sync([pad(C, 0), pad(B, 1), pad(A, 2)])
	check_eq(reversed, [], "nothing is new when the same pads come back in another order")
	check_eq(pads.devices(), [2, 1, 0], "the same pads in the same places: A is on device 2 now")
	check_eq(pads.slot_of(2), 0, "A is still the first")
	check_eq(pads.key_of(0), WimiPadRegistry.key_for("guid-c", "Switch Pro"), "C is on device 0 now")
	check_eq(pads.device_of(WimiPadRegistry.key_for("guid-a", "Xbox Controller")), 2, "found by key")


func test_a_pad_that_reconnects_takes_its_old_place_back() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	pads.sync([pad(B, 1), pad(C, 2)])
	check_eq(pads.devices(), [1, 2], "A is out; B and C stay as they are")
	check_eq(pads.device_of(WimiPadRegistry.key_for("guid-a", "Xbox Controller")), -1, "A is not plugged in")
	check(pads.has_key(WimiPadRegistry.key_for("guid-a", "Xbox Controller")), "but A is remembered")
	var back := pads.sync([pad(A, 3), pad(B, 1), pad(C, 2)])
	check_eq(back, [], "A is not a new pad")
	check_eq(pads.devices(), [3, 1, 2], "A is first again, on a new device number")
	check_eq(pads.slot_of(3), 0, "its old place")


func test_a_new_pad_goes_last() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([pad(B, 0), pad(C, 1)])
	var added := pads.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	check_eq(added, [WimiPadRegistry.key_for("guid-a", "Xbox Controller")], "A is new")
	check_eq(pads.devices(), [1, 2, 0], "B and C keep their places and A comes after them")


func test_the_places_survive_a_restart() -> void:
	var before := WimiPadRegistry.new()
	before.sync([pad(A, 0), pad(B, 1)])
	var after := WimiPadRegistry.new()
	after.from_data(before.to_data())
	check_eq(after.devices(), [], "nothing is plugged in until the first sync")
	var added := after.sync([pad(B, 0), pad(A, 1)])
	check_eq(added, [], "both are remembered")
	check_eq(after.devices(), [1, 0], "A is first, though B is plugged in as 0")
	var again := WimiPadRegistry.new()
	again.from_data(JSON.parse_string(JSON.stringify(after.to_data())))
	again.sync([pad(B, 5), pad(A, 6)])
	check_eq(again.devices(), [6, 5], "through JSON too (its numbers come back as floats)")


func test_identical_pads_go_by_their_order_among_themselves() -> void:
	var pads := WimiPadRegistry.new()
	var added := pads.sync([pad(A, 0), pad(A, 1), pad(A, 2)])
	check_eq(added, [WimiPadRegistry.key_for("guid-a", "Xbox Controller"), "pad:guid-a#2", "pad:guid-a#3"], "the second and third get numbers")
	check_eq(pads.key_of(0), "pad:guid-a", "the first plugged in is the first")
	check_eq(pads.key_of(2), "pad:guid-a#3", "and the third the third")
	# Plug them in the other way round: the order among them is all there is, so
	# the first one in is the first one again, whichever unit it is.
	var again := WimiPadRegistry.new()
	again.from_data(pads.to_data())
	again.sync([pad(A, 7), pad(A, 3), pad(A, 5)])
	check_eq(again.key_of(3), "pad:guid-a", "the lowest device number takes the first place")
	check_eq(again.key_of(5), "pad:guid-a#2", "then the next")
	check_eq(again.key_of(7), "pad:guid-a#3", "then the last")
	check_eq(again.devices(), [3, 5, 7], "slot order is that order")


func test_an_identical_pad_that_stays_plugged_in_keeps_its_own_place() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([pad(A, 0), pad(A, 1)])
	pads.sync([pad(A, 1)])
	check_eq(pads.key_of(1), "pad:guid-a#2", "the one still plugged in is still the second")
	check_eq(pads.devices(), [1], "alone in the order")
	pads.sync([pad(A, 0), pad(A, 1)])
	check_eq(pads.key_of(0), "pad:guid-a", "the one that returns takes the free place, the first")
	check_eq(pads.key_of(1), "pad:guid-a#2", "and the other has not moved")
	# One of them alone, from a clean start, is the first.
	var fresh := WimiPadRegistry.new()
	fresh.from_data(pads.to_data())
	fresh.sync([pad(A, 4)])
	check_eq(fresh.key_of(4), "pad:guid-a", "a lone pad of a known kind is the first of its kind")


func test_the_name_settles_pads_of_one_guid_before_the_order() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([{"device": 0, "name": "Pad one", "guid": "same"}, {"device": 1, "name": "Pad two", "guid": "same"}])
	check_eq(pads.key_of(1), "pad:same#2", "the second of its GUID")
	var again := WimiPadRegistry.new()
	again.from_data(pads.to_data())
	again.sync([{"device": 0, "name": "Pad two", "guid": "same"}])
	check_eq(again.key_of(0), "pad:same#2", "plugged in alone, it is found by its name")


func test_a_changed_guid_is_found_by_name_and_keeps_its_key() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([pad(A, 0), pad(B, 1)])
	var key := WimiPadRegistry.key_for("guid-a", "Xbox Controller")
	var after_driver := WimiPadRegistry.new()
	after_driver.from_data(pads.to_data())
	var added := after_driver.sync([{"device": 0, "name": "Xbox Controller", "guid": "guid-new"}, pad(B, 1)])
	check_eq(added, [], "not a new pad")
	check_eq(after_driver.key_of(0), key, "it keeps the key it had")
	check_eq(after_driver.devices(), [0, 1], "and its place")
	var saved := WimiPadRegistry.new()
	saved.from_data(after_driver.to_data())
	saved.sync([{"device": 3, "name": "Xbox Controller", "guid": "guid-new"}])
	check_eq(saved.key_of(3), key, "the key is kept in what is saved")


func test_a_different_pad_does_not_take_a_known_one_by_name_when_it_has_its_own_guid() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([pad(A, 0)])
	pads.sync([{"device": 0, "name": "Xbox Controller", "guid": "guid-a"}, {"device": 1, "name": "Xbox Controller", "guid": "other"}])
	check_eq(pads.key_of(0), "pad:guid-a", "the first is itself")
	check_eq(pads.key_of(1), "pad:other", "the other model is a new pad")


func test_a_device_number_taken_by_another_pad_is_not_the_old_pad() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([pad(A, 0), pad(B, 1)])
	# Windows hands an unplugged pad's number to the next pad at once.
	pads.sync([pad(C, 0), pad(B, 1)])
	check_eq(pads.key_of(0), WimiPadRegistry.key_for("guid-c", "Switch Pro"), "number 0 is C now")
	check_eq(pads.device_of(WimiPadRegistry.key_for("guid-a", "Xbox Controller")), -1, "A is not on it")
	# The same swap inside one poll is told by the connection signal.
	var quick := WimiPadRegistry.new()
	quick.sync([pad(A, 0), pad(B, 1)])
	quick.release(0)
	quick.sync([pad(A, 0), pad(B, 1)])
	check_eq(quick.key_of(0), "pad:guid-a", "the same pad, plugged in again")


func test_one_device_is_one_pad() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([pad(A, 0), pad(B, 0), pad(C, -1), pad(C, 2), "junk", {"name": "no device"}])
	check_eq(pads.devices(), [0, 2], "the same number twice and a negative one are ignored")
	check_eq(pads.key_of(0), "pad:guid-a", "the first of two on a number wins")
	check_eq(pads.key_of(-1), "", "no pad on a negative number")


func test_a_pad_with_no_guid_is_known_by_name() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([{"device": 0, "name": "Mystery pad", "guid": ""}, {"device": 1, "name": "Mystery pad", "guid": ""}])
	check_eq(pads.key_of(0), "pad:name:Mystery pad", "keyed by name")
	check_eq(pads.key_of(1), "pad:name:Mystery pad#2", "twins by order")


func test_malformed_saved_data_is_skipped() -> void:
	var pads := WimiPadRegistry.new()
	pads.from_data([
		{"key": "pad:g1", "guid": "g1", "name": "One", "ordinal": 1},
		{"key": "pad:g1", "guid": "g1", "name": "One again", "ordinal": 1},
		"junk", 7, {"guid": 4, "name": "x"}, {"guid": "g2", "name": "Two", "ordinal": 0},
		{"guid": "g3", "name": "Three"},
		{"key": 5, "guid": "g4", "name": "Four", "ordinal": 2.0},
	])
	check_eq(pads.known().map(func(entry: Dictionary) -> String: return entry["key"]), ["pad:g1", "pad:g3", "pad:g4#2"], "what could be read")
	pads.from_data("not a list")
	check_eq(pads.known().size(), 0, "nothing from something that is not a list")


func test_only_the_newest_unplugged_pads_are_remembered() -> void:
	var pads := WimiPadRegistry.new()
	for i in range(WimiPadRegistry.MAX_KNOWN + 5):
		pads.sync([{"device": 0, "name": "Pad %d" % i, "guid": "g%d" % i}])
	check_eq(pads.known().size(), WimiPadRegistry.MAX_KNOWN, "capped")
	check(not pads.has_key("pad:g0"), "the oldest is forgotten")
	check(pads.has_key("pad:g%d" % (WimiPadRegistry.MAX_KNOWN + 4)), "the newest is kept")
	check_eq(pads.key_of(0), "pad:g%d" % (WimiPadRegistry.MAX_KNOWN + 4), "the one plugged in is never forgotten")


func test_changed_is_emitted_for_plugging_and_not_for_a_quiet_poll() -> void:
	var pads := WimiPadRegistry.new()
	var count := [0]
	pads.changed.connect(func() -> void: count[0] += 1)
	pads.sync([pad(A, 0)])
	check_eq(count[0], 1, "a pad came")
	pads.sync([pad(A, 0)])
	check_eq(count[0], 1, "polled again: nothing")
	pads.sync([])
	check_eq(count[0], 2, "a pad went")
	check_eq(pads.name_of("pad:guid-a"), "Xbox Controller", "its name is remembered")


func test_a_held_place_waits_for_its_pad_and_the_others_stay_where_they_are() -> void:
	var pads := WimiPadRegistry.new()
	var a := WimiPadRegistry.key_for("guid-a", "")
	var b := WimiPadRegistry.key_for("guid-b", "")
	var c := WimiPadRegistry.key_for("guid-c", "")
	pads.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	pads.hold_unplugged = true
	var told := [0]
	pads.changed.connect(func() -> void: told[0] += 1)
	pads.release(1)
	pads.sync([pad(A, 0), pad(C, 2)])
	check_eq(told[0], 1, "one change")
	check_eq(pads.places(), [a, b, c], "B's place is still the second")
	check_eq(pads.waiting(), [b], "and waits")
	check(pads.is_waiting(b) and not pads.is_waiting(a) and not pads.is_waiting("pad:nobody"), "only B's")
	check_eq(pads.devices(), [0, 2], "the pads plugged in are the other two")
	# A new pad goes last, not where B was; then B is back.
	pads.sync([pad(A, 0), pad({"name": "New", "guid": "guid-new"}, 1), pad(C, 2)])
	check_eq(pads.places(), [a, b, c, "pad:guid-new"], "a new pad takes the next place")
	pads.sync([pad(A, 0), pad({"name": "New", "guid": "guid-new"}, 1), pad(C, 2), pad(B, 5)])
	check_eq(pads.places(), [a, b, c, "pad:guid-new"], "B is back in its own")
	check_eq(pads.waiting(), [], "nothing waits")
	check_eq(pads.device_of(b), 5, "on its new number")
	pads.hold_unplugged = false
	pads.sync([pad(A, 0), pad(C, 2)])
	check_eq(pads.places(), [a, c], "with holding off the places close up, as they always did")


func test_two_held_places_are_taken_back_in_any_order() -> void:
	var pads := WimiPadRegistry.new()
	pads.hold_unplugged = true
	pads.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	var before := pads.places()
	pads.sync([pad(C, 2)])
	check_eq(pads.places(), before, "two out at once: every place stays")
	pads.sync([pad(B, 0), pad(C, 2)])
	check_eq(pads.device_of(before[1]), 0, "B is back first, on A's old number, in its own place")
	check_eq(pads.waiting(), [before[0]], "A's still waits")
	pads.sync([pad(B, 0), pad(A, 1), pad(C, 2)])
	check_eq(pads.places(), before, "then A")
	check_eq(pads.devices(), [1, 0, 2], "each in its place")


func test_a_pad_of_one_model_goes_to_the_place_that_waits() -> void:
	var pads := WimiPadRegistry.new()
	pads.sync([pad(A, 0), pad(A, 1), pad(B, 2)])
	pads.release(0) # the first leaves for good: nothing is held
	pads.hold_unplugged = true
	pads.sync([pad(B, 2)])
	check_eq(pads.waiting(), ["pad:guid-a#2"], "the second one's place waits")
	pads.sync([pad(A, 0), pad(B, 2)])
	check_eq(pads.key_of(0), "pad:guid-a#2", "a pad of that model takes the place that waits before a lower number that doesn't")
	# A driver changed its GUID: the name finds the place that waits too.
	pads.sync([pad(B, 2)])
	pads.sync([pad({"name": "Xbox Controller", "guid": "guid-driver"}, 0), pad(B, 2)])
	check_eq(pads.key_of(0), "pad:guid-a#2", "by name alone as well")


func test_a_waiting_place_is_freed_or_given_away() -> void:
	var pads := WimiPadRegistry.new()
	var a := WimiPadRegistry.key_for("guid-a", "")
	var b := WimiPadRegistry.key_for("guid-b", "")
	var c := WimiPadRegistry.key_for("guid-c", "")
	pads.hold_unplugged = true
	pads.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	check(not pads.free_place(a) and not pads.give_place(a, c), "a place in use is neither freed nor given")
	pads.sync([pad(B, 1), pad(C, 2)])
	check(not pads.give_place(a, a) and not pads.give_place(a, "pad:nobody"), "nor given to a pad that isn't there")
	check(pads.free_place(a) and pads.places() == [b, c], "freed: the places after it move up")
	check(pads.has_key(a), "the pad is still remembered")
	pads.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	pads.sync([pad(B, 1), pad(C, 2)])
	check(pads.give_place(a, c), "given to C")
	check_eq(pads.places(), [c, b], "C has the first place and its own closes; B stays the second")
	pads.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	check_eq(pads.places(), [c, b, a], "A comes back to C's old place")
	var after := WimiPadRegistry.new()
	after.from_data(pads.to_data())
	after.sync([pad(A, 0), pad(B, 1), pad(C, 2)])
	check_eq(after.places(), [c, b, a], "and it stays that way in the next session")


func test_a_waiting_place_is_never_forgotten_or_saved() -> void:
	var pads := WimiPadRegistry.new()
	pads.hold_unplugged = true
	pads.sync([pad(A, 0)])
	pads.sync([])
	pads.hold_unplugged = false
	for i in WimiPadRegistry.MAX_KNOWN + 3:
		pads.sync([pad({"name": "Pad %d" % i, "guid": "other-%d" % i}, 0)])
	check(pads.is_waiting(WimiPadRegistry.key_for("guid-a", "")), "the oldest, but its place waits")
	check_eq(pads.known().size(), WimiPadRegistry.MAX_KNOWN, "the others are forgotten first")
	var after := WimiPadRegistry.new()
	after.from_data(pads.to_data())
	check_eq(after.waiting(), [], "no place waits in a new session")
