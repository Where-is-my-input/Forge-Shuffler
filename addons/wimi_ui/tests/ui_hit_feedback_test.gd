extends "res://addons/wimi_ui/tests/_ui_case.gd"
## What a hit shows: WimiPops and WimiPopText (the numbers), WimiBarChunk and
## WimiBarLag (the pieces of an HP bar).


func _pops() -> WimiPops:
	var pops := WimiPops.new()
	page().add_child(pops)
	return pops


func test_numbers_from_one_place_stay_apart_until_they_are_gone() -> void:
	var pops := _pops()
	pops.seconds = 0.4
	var said: Array[WimiPopText] = []
	for i in 4:
		said.append(pops.pop("−%d" % (10 + i), Vector2(400, 300), Color.WHITE, 40))
		await frames(1)
	var beside := pops.pop("Miss", Vector2(700, 300), Color.WHITE, 40)
	check_near(beside.box().get_center().y, said[0].box().get_center().y, 0.6, "one elsewhere stays where it was put")
	check_eq(pops.pops().size(), 5, "all up")
	check(pops.pops().all(func(pop: WimiPopText) -> bool: return pop.mouse_filter == Control.MOUSE_FILTER_IGNORE), "they take no mouse")
	var turns := 0
	var highest := said[0].position.y
	while pops.pops().size() > 1 and turns < 2000:
		await tree.process_frame
		turns += 1
		var up := pops.pops()
		if up.has(said[0]):
			highest = minf(highest, said[0].position.y)
		for i in up.size():
			for k in i:
				if up[i].get_global_rect().intersects(up[k].get_global_rect()):
					fail("%s and %s over each other" % [up[i].text, up[k].text])
					return
	check(turns > 5, "watched over %d frames" % turns)
	check(highest < 300.0 - 40.0, "they rose: %.0f" % highest)
	check(await wait_until(func() -> bool: return pops.get_child_count() == 0, 2.0), "and freed themselves")


func test_where_and_how_big_a_number_is() -> void:
	var pops := _pops()
	var middle := pops.pop("Blocked", Vector2(400, 200), Color.WHITE, 36)
	check_near((middle.start + middle.size / 2.0).x, 400.0, 0.6, "its middle is there")
	var left := pops.pop("Blocked", Vector2(400, 400), Color.RED, 36, true)
	check_near(left.start.x, 400.0, 0.01, "or its left edge")
	check_eq(left.get_theme_color(&"font_color"), Color.RED, "in its colour")
	check_eq([WimiPops.size_for(0, 100), WimiPops.size_for(100, 100), WimiPops.size_for(900, 100)], [40, 72, 72], "the size goes with the share")
	check_eq(WimiPops.size_for(50, 100, 10, 20), 15, "between the two asked for")
	check_eq(WimiPops.size_for(5, 0), 72, "and of nothing it is all")
	pops.clear()
	check_eq(pops.pops().size(), 0, "cleared at once")


func test_new_words_keep_the_place_and_start_the_time_again() -> void:
	var pops := _pops()
	pops.seconds = 0.5
	var popped := pops.pop("+1", Vector2(400, 300), Color.WHITE, 40)
	await wait_until(func() -> bool: return popped.position.y < popped.start.y - 5.0, 1.0)
	var middle := popped.position + popped.size / 2.0
	popped.say_again("+1000")
	check((popped.position + popped.size / 2.0).is_equal_approx(middle), "the middle stays: a longer text grows both ways")
	await tree.create_timer(0.35).timeout
	check(is_instance_valid(popped) and popped.text == "+1000", "it has its whole time again")
	check(await wait_until(func() -> bool: return not is_instance_valid(popped), 2.0), "and then it goes")


func _bar() -> ProgressBar:
	var bar := put(page(), ProgressBar.new(), Rect2(100, 100, 200, 24)) as ProgressBar
	var fill := StyleBoxFlat.new()
	bar.add_theme_stylebox_override(&"fill", fill)
	bar.add_theme_stylebox_override(&"background", StyleBoxFlat.new())
	bar.value = 60.0
	return bar


func test_a_piece_lies_between_two_values() -> void:
	var bar := _bar()
	var chunk := WimiBarChunk.new()
	bar.add_child(chunk)
	await frames(1)
	check(not chunk.visible, "nothing at first")
	check_eq(chunk.size, bar.size, "it fills the bar by itself")
	chunk.show_range(60.0, 25.0)
	check(chunk.visible, "a loss")
	check_eq(chunk.outline(), PackedVector2Array([Vector2(50, 0), Vector2(120, 0), Vector2(120, bar.size.y), Vector2(50, bar.size.y)]), "from 25 to 60 of 100")
	bar.max_value = 200.0
	check_near(chunk.outline()[1].x, 60.0, 0.01, "it follows the bar's scale")
	bar.max_value = 100.0
	chunk.show_range(60.0, 900.0)
	check_near(chunk.outline()[1].x, 200.0, 0.01, "never past its end")
	chunk.clear()
	check(not chunk.visible, "cleared")


func test_a_piece_of_a_leaning_bar_leans() -> void:
	for skew: float in [0.5, -0.5]:
		var bar := WimiStatusBar.new()
		bar.add_theme_stylebox_override(&"fill", WimiShapeBox.wrap(StyleBoxFlat.new(), skew))
		bar.pips = 2
		bar.value = 60.0
		put(page(), bar, Rect2(100, 200, 220, 20))
		var chunk := WimiBarChunk.new()
		bar.add_child(chunk)
		await frames(1)
		chunk.show_range(bar.value, 30.0)
		var piece := chunk.outline()
		var fill := (bar.get_theme_stylebox(&"fill") as WimiShapeBox).outline(bar.fill_rect())
		check(piece[1].is_equal_approx(fill[1]) and piece[2].is_equal_approx(fill[2]), "skew %s: it ends as the fill does: %s, %s" % [skew, piece, fill])
		bar.value = 30.0
		fill = (bar.get_theme_stylebox(&"fill") as WimiShapeBox).outline(bar.fill_rect())
		check(piece[0].is_equal_approx(fill[1]) and piece[3].is_equal_approx(fill[2]), "and starts where the fill will end")
		chunk.show_range(100.0, 0.0)
		check(chunk.outline()[1].x <= bar.track_rect().end.x + 0.01, "short of the pips")


func test_what_was_lost_stays_a_moment_and_drains() -> void:
	var bar := _bar()
	var lag := WimiBarLag.new()
	lag.hold_seconds = 0.15
	lag.drain_seconds = 0.4
	bar.add_child(lag)
	bar.value = 40.0
	lag.fall_from(60.0)
	check_eq([lag.visible, lag.from_value, lag.to_value], [true, 60.0, 40.0], "60 to 40 is lighter")
	await frames(2)
	check_eq(lag.from_value, 60.0, "whole for a moment")
	check(await wait_until(func() -> bool: return lag.from_value < 58.0, 2.0), "then it drains")
	# Hit again before it is gone: one piece, from where the drain is.
	var top := lag.from_value
	bar.value = 22.0
	lag.fall_from(40.0)
	check_eq([lag.from_value, lag.to_value], [top, 22.0], "a second hit adds to it")
	bar.value = 30.0
	check_eq([lag.from_value, lag.to_value], [top, 30.0], "a heal eats into it")
	bar.value = 90.0
	check(not lag.visible, "a big one covers it")
	bar.value = 50.0
	lag.fall_from(90.0)
	check(await wait_until(func() -> bool: return not lag.visible, 3.0), "left alone it drains to nothing")
	lag.fall_from(50.0)
	check(not lag.visible, "no fall, no piece")
	bar.value = 10.0
	lag.fall_from(50.0)
	lag.reset()
	await tree.create_timer(0.2).timeout
	check(not lag.visible, "reset: nothing comes back")
