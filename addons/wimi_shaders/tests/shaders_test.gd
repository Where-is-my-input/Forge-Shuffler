extends WimiTestCase
## Every shader parses, has a material, and declares its uniforms with the
## documented defaults; the helper scripts behave. Pixel checks only run with
## a display (see the demos and WimiShot for the visual check).

const DIR := "res://addons/wimi_shaders/"

## shader file -> [Shader.Mode, {uniform: default as written}, [other uniforms]]
const SHADERS: Dictionary = {
	"grid_surface": [Shader.MODE_SPATIAL, {"cell_size": "2.0", "line_width": "0.06", "emission_strength": "2.2", "stripe_mix": "0.0"}, ["line_color", "stripe_color"]],
	"star_field": [Shader.MODE_SKY, {"grid_cols": "48.0", "grid_rows": "24.0", "star_probability": "0.27", "supernova_period": "0.0"}, ["clock", "tint_a"]],
	"underwater": [Shader.MODE_CANVAS_ITEM, {"strength": "1.0", "wobble": "0.006", "murk": "0.55"}, ["tint", "absorption"]],
	"hurt_edge": [Shader.MODE_CANVAS_ITEM, {"strength": "0.0", "inner": "0.55", "outer": "1.15"}, ["tint"]],
	"scope_vignette": [Shader.MODE_CANVAS_ITEM, {"inner_radius": "0.38", "outer_radius": "0.78", "aspect": "1.0"}, ["vignette_color"]],
	"sun_surface": [Shader.MODE_SPATIAL, {"emission_energy": "6.0", "turbulence_scale": "3.0", "blowout_near": "4800.0", "blowout_far": "22400.0"}, ["core_color"]],
	"sun_glare": [Shader.MODE_SPATIAL, {"disc_radius": "0.2", "intensity": "8.0", "near_presence": "0.12"}, ["glare_color"]],
	"atmosphere": [Shader.MODE_SPATIAL, {"planet_radius": "600.0", "atmosphere_radius": "690.0", "max_opacity": "0.72", "scale_height": "0.25"}, ["sun_position", "rayleigh"]],
	"atmosphere_eclipse": [Shader.MODE_SPATIAL, {"planet_radius": "600.0", "eclipse_sun_radius": "1600.0"}, ["eclipse_occluders", "eclipse_sun_position"]],
	"distance_fade": [Shader.MODE_SPATIAL, {"fade": "vec4(-2.0,-1.0,380.0,470.0)", "use_vertex_color": "0.0", "roughness": "0.95"}, ["albedo_texture"]],
	"lamp_halo": [Shader.MODE_SPATIAL, {"strength": "0.7", "intensity": "1.0", "falloff": "2.5"}, ["glow_color"]],
	"rain_glass": [Shader.MODE_SPATIAL, {"rain_amount": "0.0", "rain_stopped": "-1.0", "wiper_count": "0", "distortion_max": "0.06"}, ["wipe_time", "flow_dir", "snow_amount"]],
	"rain_lens": [Shader.MODE_CANVAS_ITEM, {"rain_amount": "0.0", "flow_dir": "vec2(0.0,1.0)", "distortion_max": "0.012"}, ["now", "speed"]],
	"rain_drop": [Shader.MODE_SPATIAL, {"opacity": "0.45", "length_scale_min": "0.6", "length_scale_max": "1.5"}, ["brightness"]],
	"snow_flake": [Shader.MODE_SPATIAL, {"opacity": "0.85", "behind_glow": "1.2"}, ["air_glow", "flake_color"]],
	"sea_water": [Shader.MODE_SPATIAL, {"shallow_depth": "2.5", "deep_depth": "16.0", "foam_depth": "0.45", "swell_length_a": "23.0"}, ["deep_color", "under_color"]],
	"hit_ring": [Shader.MODE_SPATIAL, {"progress": "0.0", "intensity": "1.0", "fill": "0.25", "solid": "0.0"}, ["ring_color"]],
	"acid_vision": [Shader.MODE_CANVAS_ITEM, {"intensity": "1.0", "split": "0.012", "afterimage_band": "vec2(0.0,1.0)"}, ["age", "use_time"]],
	"black_hole_lens": [Shader.MODE_CANVAS_ITEM, {"centre": "vec2(0.5,0.4)", "radius": "0.285", "core_radius": "0.0333", "band": "vec2(0.0,1.0)"}, ["age", "envelope"]],
	"black_hole": [Shader.MODE_CANVAS_ITEM, {"active": "0.0", "core_radius": "0.285", "disc_radius": "0.42"}, ["age"]],
	"inflatable": [Shader.MODE_SPATIAL, {"arena_half_size": "vec2(8.0,12.0)", "wall_reach": "1.0", "max_dent": "0.36", "chamber_spacing": "2.0"}, ["loads", "tint", "wall"]],
	"inflatable_overlay": [Shader.MODE_SPATIAL, {"surface_offset": "0.01", "rest_height": "0.025"}, ["loads", "disk"]],
	"screen_outline": [Shader.MODE_SPATIAL, {"line_opacity": "0.55", "threshold": "0.05", "fade_start": "30.0", "fade_end": "140.0"}, ["line_color"]],
	"sprite_outline": [Shader.MODE_SPATIAL, {"outline_width": "6.0", "outline_min_pixels": "0.0", "outline_pad": "8.0", "outline_pixel_size": "0.01", "outline_threshold": "0.5", "outline_smoothing": "1.5", "mip_bias": "0.0"}, ["outline_color", "albedo_texture", "billboard"]],
	"ps1_model": [Shader.MODE_SPATIAL, {"wobble": "1.0", "wobble_pixels": "1.0", "affine": "1.0", "light_strength": "1.0", "fog_near": "5.0", "fog_far": "20.0", "alpha_cut": "0.5", "soft_alpha": "0.0", "lamp_rim": "0.0", "rim_texels": "2.0", "flash": "0.0", "vanish": "0.0", "lamp_sheen": "0.0", "mip_bias": "0.0"}, ["albedo_texture", "light_color", "lamp_a", "lamp_b", "fog_color"]],
	"ps1_picture": [Shader.MODE_CANVAS_ITEM, {"levels": "32.0", "dither": "1.0", "strength": "1.0"}, []],
}


## What WIMI_ATMOSPHERE_DECK adds to the atmosphere (and a depth texture, which
## Godot keeps out of the uniform list).
const DECK_UNIFORMS: Array[String] = ["deck_base_radius", "deck_top_radius", "deck_air_light", "deck_solid", "deck_ramp"]


func test_every_shader_is_listed() -> void:
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gdshader"):
			check(SHADERS.has(file.get_basename()), "%s has an entry in this test" % file)


func test_shaders_parse_with_their_uniforms() -> void:
	for name: String in SHADERS:
		var entry: Array = SHADERS[name]
		var path := DIR + name + ".gdshader"
		var shader := load(path) as Shader
		if not check(shader != null, "%s loads" % path):
			continue
		check_eq(shader.get_mode(), entry[0], "%s mode" % name)
		var uniforms := {}
		for info: Dictionary in shader.get_shader_uniform_list():
			uniforms[info["name"]] = true
		if not check(not uniforms.is_empty(), "%s parsed (it has uniforms)" % name):
			continue
		var defaults: Dictionary = entry[1]
		var written := _written_defaults(path)
		for uniform: String in defaults:
			check(uniforms.has(uniform), "%s declares %s" % [name, uniform])
			check_eq(written.get(uniform, "<none>"), defaults[uniform], "%s default of %s" % [name, uniform])
			if not WimiShot.is_headless():
				check(RenderingServer.shader_get_parameter_default(shader.get_rid(), uniform) != null, "%s renderer default of %s" % [name, uniform])
		for uniform: String in entry[2]:
			check(uniforms.has(uniform), "%s declares %s" % [name, uniform])
		var material := ShaderMaterial.new()
		material.shader = shader
		for uniform: String in defaults:
			if _parse_number(defaults[uniform]) != null:
				material.set_shader_parameter(uniform, 0.5)
				check_near(material.get_shader_parameter(uniform), 0.5, 0.0001, "%s material takes %s" % [name, uniform])
				break


func test_eclipse_is_optional() -> void:
	var plain := load(DIR + "atmosphere.gdshader") as Shader
	var names: Array[String] = []
	for info: Dictionary in plain.get_shader_uniform_list():
		names.append(String(info["name"]))
	check(not names.has("eclipse_occluders"), "the plain atmosphere has no eclipse uniforms")


## The cloud deck is opt-in: the ready atmosphere shaders have none of it, and
## a shader that defines WIMI_ATMOSPHERE_DECK before the include gets its
## uniforms, with defaults that put no deck anywhere (zero radii).
func test_deck_is_optional() -> void:
	for name: String in ["atmosphere", "atmosphere_eclipse"]:
		var names := _uniform_names(load(DIR + name + ".gdshader") as Shader)
		for uniform: String in DECK_UNIFORMS:
			check(not names.has(uniform), "%s has no %s" % [name, uniform])
	var decked := _uniform_names(_deck_shader())
	check(decked.has("planet_radius") and decked.has("sun_position"), "the decked air parses")
	check(decked.has("eclipse_occluders"), "with eclipses alongside, from a shader outside the addon's folder")
	for uniform: String in DECK_UNIFORMS:
		check(decked.has(uniform), "the decked air declares %s" % uniform)
	var written := _written_defaults(DIR + "atmosphere.gdshaderinc")
	check_eq(written.get("deck_base_radius", "<none>"), "0.0", "no deck by default: its bases at 0")
	check_eq(written.get("deck_top_radius", "<none>"), "0.0", "and its tops at 0")
	check_eq(written.get("deck_air_light", "<none>"), "0.18", "deck_air_light default")
	check_eq(written.get("deck_solid", "<none>"), "0.233", "deck_solid default")
	check_eq(written.get("deck_ramp", "<none>"), "0.07", "deck_ramp default")


## Drawn (with a display): from space, the plain air leaves a planet's ground
## showing through the middle of its disc, while the decked air covers the
## whole disc down to the deck's floor, so ground under the cloud never shows.
## From under the deck, with the sun straight overhead, the sky is far dimmer
## than the plain air's, lit only by what the deck lets down.
func test_deck_covers_the_disc_and_dims_the_sky_under_it() -> void:
	if WimiShot.is_headless():
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	viewport.own_world_3d = true
	add_node(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	var camera := Camera3D.new()
	camera.environment = environment
	camera.near = 0.1
	camera.far = 20000.0
	camera.fov = 60.0
	viewport.add_child(camera)
	camera.make_current()
	# A black planet of radius 600, its air up to 690, and a deck between 610
	# and 640 (its floor at 617).
	var ground := MeshInstance3D.new()
	var ground_mesh := SphereMesh.new()
	ground_mesh.radius = 600.0
	ground_mesh.height = 1200.0
	ground_mesh.radial_segments = 128
	ground_mesh.rings = 64
	ground.mesh = ground_mesh
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	ground.material_override = black
	viewport.add_child(ground)
	var air := MeshInstance3D.new()
	var air_mesh := SphereMesh.new()
	air_mesh.radius = 700.0
	air_mesh.height = 1400.0
	air.mesh = air_mesh
	var material := ShaderMaterial.new()
	material.set_shader_parameter(&"sun_position", Vector3(0.0, 0.0, 100000.0))
	material.set_shader_parameter(&"deck_base_radius", 610.0)
	material.set_shader_parameter(&"deck_top_radius", 640.0)
	air.material_override = material
	viewport.add_child(air)
	var plain := load(DIR + "atmosphere.gdshader") as Shader
	var decked := _deck_shader()

	camera.look_at_from_position(Vector3(0.0, 0.0, 3000.0), Vector3.ZERO, Vector3.UP)
	material.shader = plain
	var middle := (await _render(viewport)).get_pixel(32, 32)
	check(middle.v < 0.02, "from space the plain air leaves the ground showing in the middle (%s)" % middle)
	material.shader = decked
	middle = (await _render(viewport)).get_pixel(32, 32)
	check(middle.v > 0.1 and middle.b > middle.r, "the decked air covers it with lit blue air (%s)" % middle)

	# Standing at 603, under the deck's bases, looking straight up at the sun.
	camera.look_at_from_position(Vector3(0.0, 0.0, 603.0), Vector3(0.0, 0.0, 2000.0), Vector3.UP)
	material.shader = plain
	var open_sky := (await _render(viewport)).get_pixel(20, 20)
	material.shader = decked
	var under := (await _render(viewport)).get_pixel(20, 20)
	check(open_sky.v > 0.2, "the plain sky at noon is bright (%s)" % open_sky)
	check(under.v < open_sky.v * 0.5, "under the deck it is far dimmer (%s against %s)" % [under, open_sky])


func test_no_hard_coded_resolution() -> void:
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gdshader") or file.ends_with(".gdshaderinc"):
			var code := FileAccess.get_file_as_string(DIR + file)
			check(not code.contains("1280") and not code.contains("720.0"), "%s has no 1280x720 constants" % file)


func test_fading_overlay_eases_in_and_out() -> void:
	var overlay := WimiFadingOverlay.new()
	overlay.shader = load(DIR + "underwater.gdshader") as Shader
	add_node(overlay)
	var material := overlay.material as ShaderMaterial
	check(material != null and material.shader != null, "the shader gets a material")
	check(not overlay.visible, "hidden at strength 0")
	check_eq(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "ignores the mouse")
	overlay.active = true
	overlay._process(0.1)
	check_near(overlay.strength, 0.4, 0.0001, "eases in at fade_speed")
	check(overlay.visible, "shown while above 0")
	check_near(material.get_shader_parameter(&"strength"), 0.4, 0.0001, "the shader gets the strength")
	overlay._process(1.0)
	check_near(overlay.strength, 1.0, 0.0001, "reaches full strength")
	overlay.active = false
	overlay._process(1.0)
	check_near(overlay.strength, 0.0, 0.0001, "eases back out")
	check(not overlay.visible, "and hides itself")
	overlay.snap_to(0.7)
	check_near(material.get_shader_parameter(&"strength"), 0.7, 0.0001, "snap_to jumps")


func test_a_flash_goes_up_once_and_fades() -> void:
	var overlay := WimiFadingOverlay.new()
	overlay.shader = load(DIR + "hurt_edge.gdshader") as Shader
	add_node(overlay)
	overlay.flash(0.5)
	check(await wait_until(func() -> bool: return overlay.strength >= 0.45, 1.0), "it comes up")
	check(overlay.visible and overlay.is_flashing(), "and is on screen")
	# A weaker one on top: no dip, no second flash.
	overlay.flash(0.1)
	var values: Array[float] = []
	while overlay.is_flashing() and values.size() < 2000:
		await tree.process_frame
		values.append(overlay.strength)
	var falling := values.duplicate()
	falling.sort()
	falling.reverse()
	check_eq(values, falling, "it only fades from there")
	check_eq(overlay.strength, 0.0, "to nothing")
	check(not overlay.visible, "and hides itself")
	# A stronger one on top goes up from where the first is.
	overlay.flash(0.2)
	await wait_until(func() -> bool: return overlay.strength >= 0.18, 1.0)
	overlay.flash(0.8)
	check(await wait_until(func() -> bool: return overlay.strength >= 0.75, 1.0), "a stronger one takes it further up")
	overlay.snap_to(0.0)
	await frames(3)
	check(not overlay.visible and not overlay.is_flashing(), "snap_to(0) ends it")
	# Over an effect that is on: back to that.
	overlay.active = true
	overlay.flash(1.0, 0.02, 0.02)
	check(await wait_until(func() -> bool: return not overlay.is_flashing(), 1.0), "over")
	await frames(2)
	check_near(overlay.strength, 1.0, 0.0001, "an active effect stays")


## Drawn (with a display): the edges take the colour, the middle none of it.
func test_the_hurt_edge_leaves_the_middle_clear() -> void:
	if WimiShot.is_headless():
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 72)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	add_node(viewport)
	var overlay := WimiFadingOverlay.new()
	overlay.shader = load(DIR + "hurt_edge.gdshader") as Shader
	viewport.add_child(overlay)
	overlay.active = true
	overlay.snap_to(1.0)
	await frames(4)
	var image := viewport.get_texture().get_image()
	var clear := image.get_pixel(64, 36)
	check(image.get_pixel(1, 1).r > clear.r + 0.3, "a corner is red: %s" % image.get_pixel(1, 1))
	check(image.get_pixel(1, 36).r > clear.r + 0.15, "a side too: %s" % image.get_pixel(1, 36))
	check_near(image.get_pixel(50, 30).r, clear.r, 0.01, "nothing round the middle")


func test_hit_burst_scales_with_strength() -> void:
	var root := Node3D.new()
	add_node(root)
	var state := {"strength": -1.0, "miss": true}
	var strong := WimiHitBurst3D.new()
	strong.played.connect(func(strength: float, miss: bool) -> void:
		state["strength"] = strength
		state["miss"] = miss)
	root.add_child(strong)
	strong.play(1.0)
	check_eq(strong.sparks.amount, 18, "a full-strength hit throws the most sparks")
	check(strong.sparks.emitting, "sparks fly")
	check_eq(strong.ring_material.get_shader_parameter(&"ring_color"), strong.high_color, "strong hits use high_color")
	check_eq(state["strength"], 1.0, "played reports the strength")
	check(not bool(state["miss"]), "played reports a hit")
	var weak := WimiHitBurst3D.spawn(root, Vector3(2.0, 0.0, 0.0), 0.0)
	check_eq(weak.sparks.amount, 4, "a weak hit throws few sparks")
	check_near(weak.global_position, Vector3(2.0, 0.0, 0.0), 0.0001, "spawned where asked")
	var miss := WimiHitBurst3D.new()
	miss.lifetime = 0.1
	root.add_child(miss)
	miss.play(1.0, true)
	check(not miss.sparks.emitting, "a miss throws no sparks")
	check_eq(miss.ring_material.get_shader_parameter(&"ring_color"), miss.miss_color, "a miss uses miss_color")
	var miss_id := miss.get_instance_id()
	check(await wait_until(func() -> bool: return not is_instance_id_valid(miss_id), 2.0), "the burst frees itself")


func test_hit_burst_look_options() -> void:
	var root := Node3D.new()
	add_node(root)
	var plain := WimiHitBurst3D.new()
	root.add_child(plain)
	plain.play(0.5)
	check(plain.spark_material.albedo_texture != null, "sparks are soft dots by default")
	check_near(float(plain.ring_material.get_shader_parameter(&"solid")), 0.0, 0.0001, "the ring is a ring by default")
	var flat := WimiHitBurst3D.new()
	flat.soft_sparks = false
	flat.solid_disc = true
	root.add_child(flat)
	flat.play(0.5)
	check(flat.spark_material.albedo_texture == null, "soft_sparks off: flat squares")
	check_near(float(flat.ring_material.get_shader_parameter(&"solid")), 1.0, 0.0001, "solid_disc: the shader draws a solid disc")
	flat.play(0.5, true)
	check_near(float(flat.ring_material.get_shader_parameter(&"solid")), 1.0, 0.0001, "a miss keeps the solid disc")


func test_vignette_pixels() -> void:
	if WimiShot.is_headless():
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	add_node(viewport)
	var back := ColorRect.new()
	back.color = Color.WHITE
	back.size = Vector2(64.0, 64.0)
	viewport.add_child(back)
	var rect := ColorRect.new()
	rect.size = Vector2(64.0, 64.0)
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "scope_vignette.gdshader") as Shader
	rect.material = material
	viewport.add_child(rect)
	for i in 4:
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	check(image.get_pixel(32, 32).v > 0.9, "the middle of the eyepiece is clear")
	check(image.get_pixel(1, 1).v < 0.1, "the corners are dark")


## sprite_outline on a Sprite3D: the outline's uniforms take the sprite's
## numbers; drawn (with a display), a picture cropped tight to its texture is
## ringed in the outline's colour all round, past the texture's own edges too,
## the picture's tint leaves the outline alone, and outline_min_pixels keeps a
## thin outline wide on screen.
func test_sprite_outline_rings_a_cut_out() -> void:
	# A 32 x 64 texture, clear but for a white block in its bottom-left
	# corner, touching the texture's left and bottom edges.
	var image := Image.create_empty(32, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	image.fill_rect(Rect2i(0, 16, 16, 48), Color.WHITE)
	image.generate_mipmaps()
	var picture := ImageTexture.create_from_image(image)
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "sprite_outline.gdshader") as Shader
	material.set_shader_parameter(&"albedo_texture", picture)
	material.set_shader_parameter(&"outline_color", Color.RED)
	material.set_shader_parameter(&"outline_width", 4.0)
	material.set_shader_parameter(&"outline_pad", 6.0)
	material.set_shader_parameter(&"outline_pixel_size", 1.0 / 32.0)
	var sprite := Sprite3D.new()
	sprite.texture = picture
	sprite.pixel_size = 1.0 / 32.0
	sprite.material_override = material
	sprite.extra_cull_margin = 6.0 / 32.0
	check_eq(material.get_shader_parameter(&"outline_color"), Color.RED, "the outline takes its colour")
	check_near(material.get_shader_parameter(&"outline_width"), 4.0, 0.0001, "and its width")
	if WimiShot.is_headless():
		sprite.free()
		return
	# 128 x 128 pixels over 4 x 4 world units, the sprite 1 x 2 in the
	# middle: one texel a pixel, texel (x, y) at pixel (48 + x, 32 + y). The
	# block covers pixels x 48-63, y 48-95.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 128)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	viewport.own_world_3d = true
	add_node(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.0
	camera.position = Vector3(0.0, 0.0, 10.0)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	camera.environment = environment
	viewport.add_child(camera)
	camera.make_current()
	viewport.add_child(sprite)
	var shot := await _render(viewport)
	check(_is_white(shot.get_pixel(56, 72)), "the picture is drawn as it is (%s)" % shot.get_pixel(56, 72))
	check(_is_red(shot.get_pixel(66, 72)), "the outline rings her inside the texture (%s)" % shot.get_pixel(66, 72))
	check(_is_red(shot.get_pixel(56, 45)), "over her top too (%s)" % shot.get_pixel(56, 45))
	check(_is_red(shot.get_pixel(46, 72)), "past the texture's left edge, where she touches it (%s)" % shot.get_pixel(46, 72))
	check(_is_red(shot.get_pixel(56, 98)), "and past its bottom edge (%s)" % shot.get_pixel(56, 98))
	check(_is_black(shot.get_pixel(74, 72)), "no wider than its width (%s)" % shot.get_pixel(74, 72))
	check(_is_black(shot.get_pixel(56, 41)), "above her too (%s)" % shot.get_pixel(56, 41))
	check(_is_black(shot.get_pixel(10, 10)), "the rest is the background (%s)" % shot.get_pixel(10, 10))
	sprite.modulate = Color(0.0, 1.0, 0.0)
	shot = await _render(viewport)
	var tinted := shot.get_pixel(56, 72)
	check(tinted.g > 0.8 and tinted.r < 0.2, "the sprite's modulate tints the picture (%s)" % tinted)
	check(_is_red(shot.get_pixel(66, 72)), "and leaves the outline its colour (%s)" % shot.get_pixel(66, 72))
	sprite.modulate = Color.WHITE
	material.set_shader_parameter(&"outline_width", 0.5)
	material.set_shader_parameter(&"outline_min_pixels", 3.0)
	shot = await _render(viewport)
	check(_is_red(shot.get_pixel(65, 72)), "outline_min_pixels keeps a thin outline 3 pixels wide (%s)" % shot.get_pixel(65, 72))
	check(_is_black(shot.get_pixel(69, 72)), "and no wider (%s)" % shot.get_pixel(69, 72))
	material.set_shader_parameter(&"outline_width", 0.0)
	material.set_shader_parameter(&"outline_min_pixels", 0.0)
	shot = await _render(viewport)
	check(_is_black(shot.get_pixel(66, 72)) and _is_black(shot.get_pixel(46, 72)), "a width of 0 draws no outline")
	check(_is_white(shot.get_pixel(56, 72)), "and the picture still")


## ps1_model on a quad that fills the view: the painted light and its lamps, the
## flash, the fog, the dots of vanish and the rim of a cut-out.
func test_ps1_model_pixels() -> void:
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "ps1_model.gdshader") as Shader
	material.set_shader_parameter(&"fog_strength", 0.0)
	material.set_shader_parameter(&"lamp_a", Vector3(1.0, 0.0, 0.0))
	check_eq(material.get_shader_parameter(&"lamp_a"), Vector3(1.0, 0.0, 0.0), "a lamp takes its colour")
	if WimiShot.is_headless():
		return
	var quad := MeshInstance3D.new()
	quad.mesh = _lamp_quad()
	quad.material_override = material
	var viewport := _ps1_view(quad)
	var shot := await _render(viewport)
	check(_is_red(shot.get_pixel(2, 32)), "the lamp lights the corners it reaches (%s)" % shot.get_pixel(2, 32))
	check(shot.get_pixel(61, 32).r < 0.3, "and not the others (%s)" % shot.get_pixel(61, 32))
	material.set_shader_parameter(&"light_strength", 0.0)
	shot = await _render(viewport)
	check(_is_white(shot.get_pixel(61, 32)), "light_strength 0 shows the texture as it is (%s)" % shot.get_pixel(61, 32))
	material.set_shader_parameter(&"vanish", 0.5)
	shot = await _render(viewport)
	var left := 0
	for y in 16:
		for x in 16:
			left += 1 if _is_white(shot.get_pixel(24 + x, 24 + y)) else 0
	check_eq(left, 128, "vanish 0.5 leaves half of the dots")
	material.set_shader_parameter(&"vanish", 0.0)
	material.set_shader_parameter(&"flash_color", Color.RED)
	material.set_shader_parameter(&"flash", 1.0)
	shot = await _render(viewport)
	check(_is_red(shot.get_pixel(32, 32)), "flash paints it over (%s)" % shot.get_pixel(32, 32))
	material.set_shader_parameter(&"flash", 0.0)
	material.set_shader_parameter(&"fog_strength", 1.0)
	material.set_shader_parameter(&"fog_near", 1.0)
	material.set_shader_parameter(&"fog_far", 5.0)
	shot = await _render(viewport)
	check(_is_black(shot.get_pixel(32, 32)), "past fog_far there is only fog (%s)" % shot.get_pixel(32, 32))
	material.set_shader_parameter(&"fog_strength", 0.0)
	# A dark block in the middle half of a 64 x 64 picture, a texel a pixel, with a pale
	# lower half. No light but the rim's.
	var picture := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	picture.fill_rect(Rect2i(16, 0, 32, 32), Color(0.02, 0.02, 0.02, 1.0))
	picture.fill_rect(Rect2i(16, 32, 32, 32), Color.WHITE)
	material.set_shader_parameter(&"albedo_texture", ImageTexture.create_from_image(picture))
	material.set_shader_parameter(&"light_strength", 1.0)
	material.set_shader_parameter(&"light_color", Vector3.ZERO)
	material.set_shader_parameter(&"lamp_a", Vector3(40.0, 0.0, 0.0))
	quad.mesh = _unlit_quad()
	material.set_shader_parameter(&"lamp_rim", 1.0)
	shot = await _render(viewport)
	check(shot.get_pixel(17, 16).r > 0.5, "the first lamp lights the left edge (%s)" % shot.get_pixel(17, 16))
	check(_is_black(shot.get_pixel(46, 16)), "not the right one (%s)" % shot.get_pixel(46, 16))
	check(_is_black(shot.get_pixel(32, 16)), "nor the middle (%s)" % shot.get_pixel(32, 16))
	check(_is_black(shot.get_pixel(17, 48)), "and pale parts get no rim (%s)" % shot.get_pixel(17, 48))
	check(_is_black(shot.get_pixel(8, 16)), "what is see-through is cut (%s)" % shot.get_pixel(8, 16))


## lamp_sheen on black cloth: the lamp shows on it, where it reaches and in its colour, and
## not at all without it.
func test_ps1_model_lamp_sheen() -> void:
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "ps1_model.gdshader") as Shader
	material.set_shader_parameter(&"fog_strength", 0.0)
	material.set_shader_parameter(&"albedo_color", Color.BLACK)
	material.set_shader_parameter(&"lamp_a", Vector3(2.0, 0.0, 0.0))
	material.set_shader_parameter(&"lamp_sheen", 0.0)
	check_near(material.get_shader_parameter(&"lamp_sheen"), 0.0, 0.0001, "it takes its sheen")
	if WimiShot.is_headless():
		return
	var quad := MeshInstance3D.new()
	quad.mesh = _lamp_quad()
	quad.material_override = material
	var viewport := _ps1_view(quad)
	var shot := await _render(viewport)
	check(_is_black(shot.get_pixel(2, 32)), "without it black stays black beside the lamp (%s)" % shot.get_pixel(2, 32))
	material.set_shader_parameter(&"lamp_sheen", 0.5)
	shot = await _render(viewport)
	check(_is_red(shot.get_pixel(2, 32)), "with it the lamp shows on it (%s)" % shot.get_pixel(2, 32))
	check_lt(shot.get_pixel(32, 32).r, shot.get_pixel(2, 32).r, "less, further away")
	check_lt(shot.get_pixel(61, 32).r, 0.4, "and hardly where the lamp doesn't reach (%s)" % shot.get_pixel(61, 32))
	material.set_shader_parameter(&"light_strength", 0.0)
	shot = await _render(viewport)
	check(_is_black(shot.get_pixel(2, 32)), "light_strength 0 takes it away too (%s)" % shot.get_pixel(2, 32))


## mip_bias on a texture whose smaller copies are red: which copy is drawn.
func test_ps1_model_mip_bias() -> void:
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "ps1_model.gdshader") as Shader
	material.set_shader_parameter(&"fog_strength", 0.0)
	material.set_shader_parameter(&"mip_bias", 0.0)
	check_near(material.get_shader_parameter(&"mip_bias"), 0.0, 0.0001, "it takes its bias")
	if WimiShot.is_headless():
		return
	var quad := MeshInstance3D.new()
	quad.mesh = _unlit_quad()
	quad.material_override = material
	var viewport := _ps1_view(quad)
	# 64 x 64 on 64 x 64 pixels: the full size is the one that fits.
	material.set_shader_parameter(&"albedo_texture", _white_with_red_copies(64))
	var shot := await _render(viewport)
	check(_is_white(shot.get_pixel(32, 32)), "0 draws the size that fits (%s)" % shot.get_pixel(32, 32))
	material.set_shader_parameter(&"mip_bias", 2.0)
	shot = await _render(viewport)
	check(_is_red(shot.get_pixel(32, 32)), "over 0, a smaller copy (%s)" % shot.get_pixel(32, 32))
	# 256 x 256 on the same: a copy a quarter of its size fits.
	material.set_shader_parameter(&"albedo_texture", _white_with_red_copies(256))
	material.set_shader_parameter(&"mip_bias", 0.0)
	shot = await _render(viewport)
	check(_is_red(shot.get_pixel(32, 32)), "a big texture is drawn by a smaller copy (%s)" % shot.get_pixel(32, 32))
	material.set_shader_parameter(&"mip_bias", -3.0)
	shot = await _render(viewport)
	check(_is_white(shot.get_pixel(32, 32)), "under 0, by a sharper one (%s)" % shot.get_pixel(32, 32))


## ps1_picture over a grey ramp: few levels, and dots between them.
func test_ps1_picture_pixels() -> void:
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "ps1_picture.gdshader") as Shader
	material.set_shader_parameter(&"levels", 4.0)
	material.set_shader_parameter(&"dither", 0.0)
	check_near(material.get_shader_parameter(&"levels"), 4.0, 0.0001, "the picture takes its levels")
	if WimiShot.is_headless():
		return
	var ramp := Image.create_empty(64, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 64:
			ramp.set_pixel(x, y, Color.from_hsv(0.0, 0.0, float(x) / 63.0))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 32)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_node(viewport)
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(ramp)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.scale = Vector2(2.0, 2.0)
	sprite.material = material
	viewport.add_child(sprite)
	var bare := _greys(await _render(viewport))
	check_eq(bare.size(), 4, "4 levels, no more (%s)" % [bare.keys()])
	material.set_shader_parameter(&"dither", 1.0)
	var shot := await _render(viewport)
	check_eq(_greys(shot).size(), 4, "the dots use the same levels")
	var column := {}
	for y in 16:
		column[shot.get_pixel(20, y * 2).r8] = true
		check_eq(shot.get_pixel(20, y * 2), shot.get_pixel(21, y * 2 + 1), "a dot is as big as the picture's pixels")
	check_eq(column.size(), 2, "and mix two of them between the steps")
	material.set_shader_parameter(&"strength", 0.0)
	check_gt(_greys(await _render(viewport)).size(), 40, "strength 0 leaves the picture as it came")


## 64 x 64 pixels over 4 x 4 world units, on black, with `shown` in it.
func _ps1_view(shown: Node3D) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	add_node(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.0
	camera.position = Vector3(0.0, 0.0, 10.0)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	camera.environment = environment
	viewport.add_child(camera)
	camera.make_current()
	viewport.add_child(shown)
	return viewport


## 4 x 4 world units, with UVs and no light painted in.
func _unlit_quad() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(4.0, 4.0)
	return quad


## 4 x 4 world units with no still light, the first lamp on its left corners only.
func _lamp_quad() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
		tool.set_color(Color.BLACK)
		tool.set_uv(Vector2(corner.x, 1.0 - corner.y))
		tool.set_uv2(Vector2(1.0 - corner.x, 0.0))
		tool.add_vertex(Vector3(corner.x * 4.0 - 2.0, corner.y * 4.0 - 2.0, 0.0))
	return tool.commit()


## A white texture whose smaller copies are all red.
func _white_with_red_copies(size: int) -> ImageTexture:
	var picture := Image.create_empty(size, size, true, Image.FORMAT_RGBA8)
	var bytes := picture.get_data()
	var full := size * size * 4
	for i in range(0, bytes.size(), 4):
		var pale := 255 if i < full else 0
		bytes[i] = 255
		bytes[i + 1] = pale
		bytes[i + 2] = pale
		bytes[i + 3] = 255
	return ImageTexture.create_from_image(Image.create_from_data(size, size, true, Image.FORMAT_RGBA8, bytes))


func _greys(image: Image) -> Dictionary:
	var out := {}
	for y in image.get_height():
		for x in image.get_width():
			out[image.get_pixel(x, y).r8] = true
	return out


## The atmosphere over a cloud deck, with eclipses, built the way a game's
## own shader outside this folder builds it.
func _deck_shader() -> Shader:
	var shader := Shader.new()
	shader.code = "shader_type spatial;\n#define WIMI_ATMOSPHERE_ECLIPSE\n#define WIMI_ATMOSPHERE_DECK\n#include \"%satmosphere.gdshaderinc\"\n" % DIR
	return shader


func _uniform_names(shader: Shader) -> Array[String]:
	var names: Array[String] = []
	for info: Dictionary in shader.get_shader_uniform_list():
		names.append(String(info["name"]))
	return names


func _render(viewport: SubViewport) -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _is_red(c: Color) -> bool:
	return c.r > 0.8 and c.g < 0.2 and c.b < 0.2


func _is_white(c: Color) -> bool:
	return c.r > 0.8 and c.g > 0.8 and c.b > 0.8


func _is_black(c: Color) -> bool:
	return c.v < 0.1


## uniform name -> default as written (spaces removed), from the shader and
## the includes it pulls in (relative or res:// paths).
func _written_defaults(path: String) -> Dictionary:
	var out := {}
	var regex := RegEx.create_from_string("uniform\\s+\\w+\\s+(\\w+)(?:\\[\\d+\\])?\\s*(?::[^=;]*)?=\\s*([^;]+);")
	var include := RegEx.create_from_string("#include\\s+\"([^\"]+)\"")
	var queue: Array[String] = [path]
	var seen := {}
	while not queue.is_empty():
		var file: String = queue.pop_front()
		if seen.has(file):
			continue
		seen[file] = true
		var code := FileAccess.get_file_as_string(file)
		for found in include.search_all(code):
			var target := found.get_string(1)
			queue.append(target if target.begins_with("res://") else file.get_base_dir().path_join(target))
		for found in regex.search_all(code):
			out[found.get_string(1)] = found.get_string(2).replace(" ", "").replace("\t", "")
	return out


func _parse_number(text: String) -> Variant:
	if text.is_valid_float():
		return text.to_float()
	return null
