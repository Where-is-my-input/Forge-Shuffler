class_name WimiFxPool
extends MultiMeshInstance3D
## Short-lived copies of one mesh, all in one draw call: tracers, sparks, rings, wrecks.
## A copy is placed once; after that only its age moves, and its shader does the rest from
## INSTANCE_CUSTOM: x a number of the game's (a team, a kind), y its age 0..1, z a seed 0..1,
## w a strength (and a tinted pool's from COLOR). When it is full the oldest make way.
##
##   sparks = WimiFxPool.make(quad, preload("res://fx/spark.gdshader"), 480)
##   add_child(sparks)
##   sparks.add(Transform3D(Basis(), hit_at), team, 0.4)
##   func _process(delta): sparks.advance(delta)
##
## (Vertex colours of the mesh itself come out black through a MultiMesh in GL Compatibility:
## leave them out.)

## Numbers a copy: 12 for its place, 4 for the custom data, and 4 more for the colour of a tinted one.
const FLOATS := 16
const TINTED := 20

var _buffer: PackedFloat32Array = PackedFloat32Array()
var _lives: PackedFloat32Array = PackedFloat32Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
var _room: int = 0
var _floats: int = FLOATS


## `tinted`: each copy has a colour too, for whatever else its shader needs.
## `area`: where copies may be, for the whole pool is drawn or left out as one.
static func make(mesh: Mesh, shader: Shader, room: int, tinted: bool = false,
		area: AABB = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))) -> WimiFxPool:
	var pool := WimiFxPool.new()
	pool._room = room
	pool._floats = TINTED if tinted else FLOATS
	pool._buffer.resize(room * pool._floats)
	pool._lives.resize(room)
	pool._ages.resize(room)
	pool.multimesh = MultiMesh.new()
	pool.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	pool.multimesh.use_colors = tinted
	pool.multimesh.use_custom_data = true
	pool.multimesh.mesh = mesh
	pool.multimesh.instance_count = room
	pool.multimesh.visible_instance_count = 0
	pool.multimesh.custom_aabb = area
	var material := ShaderMaterial.new()
	material.shader = shader
	pool.material_override = material
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return pool


## One more, for `life` seconds. `seed_of`: 0..1, below 0 for one that comes from the place.
func add(place: Transform3D, kind: float, life: float, strength: float = 1.0, seed_of: float = -1.0, color: Color = Color.WHITE) -> void:
	var index := _count
	if _count < _room:
		_count += 1
	else:
		index = _oldest()
	_lives[index] = maxf(life, 0.01)
	_ages[index] = 0.0
	var at := index * _floats
	for row in 3:
		_buffer[at + row * 4] = place.basis.x[row]
		_buffer[at + row * 4 + 1] = place.basis.y[row]
		_buffer[at + row * 4 + 2] = place.basis.z[row]
		_buffer[at + row * 4 + 3] = place.origin[row]
	if _floats == TINTED:
		for i in 4:
			_buffer[at + 12 + i] = color[i]
		at += 4
	_buffer[at + 12] = kind
	_buffer[at + 13] = 0.0
	_buffer[at + 14] = seed_of if seed_of >= 0.0 else fposmod(place.origin.x * 12.9898 + place.origin.z * 78.233, 1.0)
	_buffer[at + 15] = strength


func _oldest() -> int:
	var oldest := 0
	for i in _count:
		if _ages[i] > _ages[oldest]:
			oldest = i
	return oldest


## How many there are now.
func live() -> int:
	return _count


## None at all, at once.
func clear() -> void:
	_count = 0
	multimesh.visible_instance_count = 0


## Older by `delta`; those at the end of their life go. Once a frame.
func advance(delta: float) -> void:
	if _count == 0:
		return
	var age := _floats - 3
	var i := 0
	while i < _count:
		_ages[i] += delta
		if _ages[i] < _lives[i]:
			_buffer[i * _floats + age] = _ages[i] / _lives[i]
			i += 1
			continue
		# Done: the last one takes its place.
		_count -= 1
		if i < _count:
			_ages[i] = _ages[_count]
			_lives[i] = _lives[_count]
			for k in _floats:
				_buffer[i * _floats + k] = _buffer[_count * _floats + k]
	if _count > 0:
		multimesh.buffer = _buffer
	multimesh.visible_instance_count = _count
