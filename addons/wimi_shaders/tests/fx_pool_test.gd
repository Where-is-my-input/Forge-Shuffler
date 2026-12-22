extends WimiTestCase
## WimiFxPool: many short-lived copies in one draw call, each at its place for its time.

const SHADER := "shader_type spatial;\nrender_mode unshaded;\nvarying vec4 c;\nvoid vertex() { c = INSTANCE_CUSTOM; }\nvoid fragment() { ALBEDO = vec3(c.y); }\n"


func _pool(room: int, tinted: bool = false) -> WimiFxPool:
	var shader := Shader.new()
	shader.code = SHADER
	return add_node(WimiFxPool.make(QuadMesh.new(), shader, room, tinted)) as WimiFxPool


func _at(x: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, 0, 0))


## The numbers of copy `i` as the pool sends them (a headless renderer keeps none).
func _numbers(pool: WimiFxPool, i: int) -> PackedFloat32Array:
	var size: int = pool.get("_floats")
	return (pool.get("_buffer") as PackedFloat32Array).slice(i * size, (i + 1) * size)


## The places of those alive, by x, lowest first.
func _places(pool: WimiFxPool) -> Array[float]:
	var out: Array[float] = []
	for i in pool.live():
		out.append(_numbers(pool, i)[3])
	out.sort()
	return out


func test_each_has_its_place_and_its_time() -> void:
	var pool := _pool(8)
	check_eq(pool.multimesh.visible_instance_count, 0, "none to begin with")
	pool.add(_at(1.0), 3, 1.0, 0.5, 0.25)
	pool.add(_at(2.0), 0, 0.3)
	pool.add(_at(3.0), 0, 2.0)
	pool.advance(0.25)
	check_eq(pool.live(), 3, "three")
	check_eq(pool.multimesh.visible_instance_count, 3, "drawn")
	var first := _numbers(pool, 0)
	check_near(first[12], 3.0, 0.001, "the game's number")
	check_near(first[13], 0.25, 0.001, "a quarter of its life gone")
	check_near(first[14], 0.25, 0.001, "its seed")
	check_near(first[15], 0.5, 0.001, "its strength")
	pool.advance(0.25)
	check_eq(_places(pool), [1.0, 3.0] as Array[float], "the short one is gone, the others are where they were")
	pool.advance(0.6)
	check_eq(_places(pool), [3.0] as Array[float], "each in its time")
	pool.clear()
	check_eq([pool.live(), pool.multimesh.visible_instance_count], [0, 0], "and all at once")


func test_full_the_oldest_makes_way() -> void:
	var pool := _pool(3)
	for i in 3:
		pool.add(_at(i), 0, 10.0)
		pool.advance(0.1)
	pool.add(_at(9.0), 0, 10.0)
	pool.advance(0.1)
	check_eq(_places(pool), [1.0, 2.0, 9.0] as Array[float], "never more than there is room for")


func test_a_tinted_one_has_its_colour_too() -> void:
	var pool := _pool(2, true)
	pool.add(Transform3D(Basis().scaled(Vector3(2, 3, 4)), Vector3(5, 6, 7)), 1, 1.0, 1.0, 0.5, Color(0.25, 0.5, 0.75))
	pool.advance(0.5)
	var first := _numbers(pool, 0)
	check_eq(first.slice(12, 16), PackedFloat32Array([0.25, 0.5, 0.75, 1.0]), "its colour")
	check_near(first[17], 0.5, 0.001, "and its age")
	check_eq(first.slice(0, 12), PackedFloat32Array([2, 0, 0, 5, 0, 3, 0, 6, 0, 0, 4, 7]), "its place and size, row by row")
	if not WimiShot.is_headless():
		check(pool.multimesh.get_instance_transform(0).origin.is_equal_approx(Vector3(5, 6, 7)), "as the MultiMesh has it")
