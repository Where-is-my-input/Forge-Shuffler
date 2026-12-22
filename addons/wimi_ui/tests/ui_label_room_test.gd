extends WimiTestCase
## WimiLabelRoom: labels stay on the screen, clear of the panels and of each other.


func _room(panels: Array[Rect2] = []) -> WimiLabelRoom:
	var room := WimiLabelRoom.new()
	room.begin(Rect2(0, 0, 1280, 720), panels)
	return room


func test_a_free_label_stays_where_it_is() -> void:
	check_eq(_room().place(Rect2(100, 100, 90, 40), 50.0), Vector2.ZERO, "nothing in its way")


func test_nothing_goes_under_a_panel() -> void:
	var panel := Rect2(1000, 0, 280, 200)
	var room := _room([panel])
	var wanted := Rect2(1020, 150, 90, 40)
	var move := room.place(wanted, 130.0)
	check(move.is_finite(), "there is room beside it")
	check(not Rect2(wanted.position + move, wanted.size).intersects(panel), "and it goes there")
	check_le(move.length(), 60.0, "to the nearest side: %s" % move)
	check_eq(room.place(Rect2(1100, 60, 90, 40), 50.0), Vector2.INF, "too deep under it: not shown")
	check(room.covered(Vector2(1100, 60)) and not room.covered(Vector2(500, 60)), "a point under it, and one that isn't")


func test_labels_make_way_for_the_first() -> void:
	var room := _room()
	var placed: Array[Rect2] = []
	for i in 6:
		var wanted := Rect2(600 + i * 9, 300 + i * 4, 80, 34)
		var move := room.place(wanted, 90.0)
		if i == 0:
			check_eq(move, Vector2.ZERO, "the first has the place it wants")
		if not move.is_finite():
			continue
		var got := Rect2(wanted.position + move, wanted.size)
		check(Rect2(0, 0, 1280, 720).encloses(got), "on the screen")
		for other in placed:
			check(not got.intersects(other), "none over another")
		placed.append(got)
	check_ge(placed.size(), 4, "most of them find room")
	check_eq(_room().place(Rect2(-30, 300, 80, 30), 40.0), Vector2(30, 0), "in from the screen's edge")


func test_the_gap_is_the_games_own() -> void:
	var room := _room([Rect2(200, 0, 100, 100)])
	room.gap = 10.0
	check_eq(room.place(Rect2(150, 20, 60, 20), 60.0), Vector2(-20, 0), "ten pixels clear of it")
	room.begin(Rect2(0, 0, 1280, 720), [])
	check_eq(room.place(Rect2(150, 20, 60, 20), 60.0), Vector2.ZERO, "begun anew, nothing of before is in the way")
