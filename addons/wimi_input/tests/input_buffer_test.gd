extends WimiTestCase


func _buffer() -> WimiInputBuffer:
	var buffer := WimiInputBuffer.new()
	buffer.read_input = false
	buffer.press_buffer = 0.1
	buffer.release_buffer = 0.05
	return buffer


func test_press_is_buffered_then_expires() -> void:
	var buffer := _buffer()
	buffer.poll(0.016, {&"jump": true})
	check(buffer.pressed(&"jump"), "a fresh press counts")
	check(buffer.held(&"jump"), "and is held")
	buffer.poll(0.05, {&"jump": false})
	check(buffer.pressed(&"jump"), "still counts within the buffer after release")
	check(buffer.released(&"jump"), "the release counts too")
	buffer.poll(0.06, {&"jump": false})
	check(not buffer.pressed(&"jump"), "the press expires after press_buffer")
	check(not buffer.released(&"jump"), "the release expires after release_buffer")
	buffer.free()


func test_holding_does_not_repeat_presses() -> void:
	var buffer := _buffer()
	buffer.poll(0.016, {&"a": true})
	for i in 10:
		buffer.poll(0.016, {&"a": true})
	check(not buffer.pressed(&"a"), "a held button is one press, not one per frame")
	buffer.held_counts_as_press = true
	buffer.poll(0.016, {&"a": true})
	check(buffer.pressed(&"a"), "held_counts_as_press re-arms it every frame")
	buffer.free()


func test_consume_uses_up_the_press() -> void:
	var buffer := _buffer()
	buffer.poll(0.016, {&"jump": true})
	buffer.consume(&"jump")
	check(not buffer.pressed(&"jump"), "consume clears the press")
	buffer.poll(0.016, {&"jump": false})
	buffer.poll(0.016, {&"jump": true})
	check(buffer.pressed(&"jump"), "the next press counts again")
	buffer.clear()
	check(not buffer.pressed(&"jump"), "clear forgets everything")
	buffer.free()


func test_reads_the_input_map() -> void:
	var buffer := WimiInputBuffer.new()
	buffer.actions = [&"ui_accept"]
	add_node(buffer)
	Input.action_press(&"ui_accept")
	await physics_frames(2)
	check(buffer.pressed(&"ui_accept"), "a real action press is seen")
	Input.action_release(&"ui_accept")
	await physics_frames(2)
	check(buffer.released(&"ui_accept"), "and its release")
	Input.action_press(&"ui_right")
	await physics_frames(2)
	check_eq(buffer.direction, Vector2.RIGHT, "direction follows the axis actions")
	Input.action_release(&"ui_right")
