extends WimiTestCase
## WimiPop3D: words that pop up over something in a 3D world, and go by themselves.


func _world() -> Node3D:
	var world := Node3D.new()
	add_node(world)
	return world


## `popped` this many seconds on, a sixtieth at a time, or until it is gone.
func _on(popped: WimiPop3D, seconds: float) -> void:
	popped.set_process(false)
	for i in roundi(seconds * 60.0):
		if popped.is_queued_for_deletion():
			return
		popped._process(1.0 / 60.0)


func test_one_floats_up_fades_and_goes() -> void:
	var world := _world()
	var popped := WimiPop3D.pop(world, "+100", Vector3(1, 2, 3), Color(1, 0.9, 0.4, 0.8), 72)
	check_eq([popped.text, popped.font_size, popped.global_position], ["+100", 72, Vector3(1, 2, 3)], "what it says, how large and where")
	check_eq(popped.billboard, BaseMaterial3D.BILLBOARD_ENABLED, "it faces the camera")
	check_eq(popped.auto_translate_mode, Node.AUTO_TRANSLATE_MODE_DISABLED, "its words are translated already")
	_on(popped, 0.4)
	check(popped.position.y > 2.3 and popped.position.y < 2.6, "on its way up: %.2f" % popped.position.y)
	check_near([popped.position.x, popped.position.z], [1.0, 3.0], 0.0001, "straight")
	check_near(popped.modulate.a, 0.8, 0.001, "still clear")
	_on(popped, 0.3)
	check(popped.modulate.a < 0.45 and popped.outline_modulate.a < 0.55, "fading, outline and all: %.2f" % popped.modulate.a)
	check(not popped.is_queued_for_deletion(), "still there")
	_on(popped, 0.3)
	check(popped.is_queued_for_deletion(), "and gone")
	check_near(popped.position.y, 2.6, 0.001, "as high as it rises")


func test_several_at_once_are_spread() -> void:
	var world := _world()
	var places: Dictionary = {}
	for i in 8:
		var at := WimiPop3D.pop(world, "x", Vector3.ZERO, Color.WHITE, 40, 0.35).position
		check(absf(at.x) <= 0.35 and absf(at.z) <= 0.35 and at.y == 0.0, "to the side only, and not far")
		places[at] = true
	check_gt(places.size(), 6, "each somewhere else")


func test_one_tossed_falls_out_of_sight() -> void:
	var world := _world()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	var tossed := WimiPop3D.toss(world, "42", Vector3(0, 0, -6), Color.WHITE)
	check_between(tossed.velocity.y, 1.6, 2.4, "thrown up")
	_on(tossed, 0.2)
	check_gt(tossed.position.y, 0.2, "it goes up")
	_on(tossed, 0.8)
	check_lt(tossed.position.y, 0.0, "and down again")
	check(not tossed.is_queued_for_deletion() and tossed.modulate.a == 1.0, "whole as long as it is seen")
	_on(tossed, 1.5)
	check(tossed.is_queued_for_deletion(), "gone below the edge")
	check_lt(tossed.position.y, -3.0, "and no sooner")


func test_one_tossed_where_nobody_looks_goes_too() -> void:
	var world := _world()
	var tossed := WimiPop3D.toss(world, "42", Vector3.ZERO, Color.WHITE)
	tossed.longest = 2.0
	_on(tossed, 1.8)
	check(not tossed.is_queued_for_deletion(), "it may come into view yet")
	_on(tossed, 0.4)
	check(tossed.is_queued_for_deletion(), "but not for ever")


func test_nowhere_to_put_it() -> void:
	check(WimiPop3D.pop(null, "x", Vector3.ZERO, Color.WHITE) == null, "no parent")
	var loose := Node3D.new()
	check(WimiPop3D.toss(loose, "x", Vector3.ZERO, Color.WHITE) == null, "one that isn't in the tree")
	loose.free()
