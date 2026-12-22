shader_type canvas_item;
render_mode unshaded;

// Gravitational-lens screen overlay (a ColorRect over the view): the picture
// round `centre` swirls and is pulled inward, splits into colours, with a
// black core and a bright photon ring. Sizes are shares of the screen's
// height, so it looks the same at any resolution. It ramps up between
// onset.x and onset.y seconds of `age`; `envelope` scales it (fade out).
// Pair it with black_hole.gdshader drawn over the same spot for the disc.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
// Where the hole is, in SCREEN_UV.
uniform vec2 centre = vec2(0.5, 0.4);
uniform float age = 0.0;
uniform vec2 onset = vec2(1.4, 1.7);
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
// Reach of the lensing, and the black core, in screen heights.
uniform float radius = 0.285;
uniform float core_radius = 0.0333;
// How far the twist turns at full strength (radians).
uniform float twist_amount = 2.5;
uniform float pull = 0.68;
// Chromatic split at full strength, in screen heights.
uniform float split = 0.0056;
uniform vec3 core_color : source_color = vec3(0.005, 0.003, 0.016);
uniform vec3 ring_color : source_color = vec3(0.45, 0.28, 0.8);
// Photon ring width, in screen heights.
uniform float ring_width = 0.0049;
// The lens only draws between these SCREEN_UV.y bounds (keep it off HUD).
uniform vec2 band = vec2(0.0, 1.0);

void fragment() {
	vec2 screen_px = 1.0 / SCREEN_PIXEL_SIZE;
	// Offsets measured in screen heights, so circles stay round.
	vec2 to_screen_h = screen_px / screen_px.y;
	vec2 delta = (SCREEN_UV - centre) * to_screen_h;
	float dist = length(delta);
	float falloff = 1.0 - smoothstep(core_radius, radius, dist);
	float start = smoothstep(onset.x, onset.y, age) * envelope;
	float strength = falloff * falloff * start;
	float twist = strength * (twist_amount + 0.25 * sin(age * 2.0));
	mat2 swirl = mat2(vec2(cos(twist), sin(twist)), vec2(-sin(twist), cos(twist)));
	vec2 warped = swirl * delta * (1.0 - strength * pull);
	vec2 sample_uv = clamp(centre + warped / to_screen_h, vec2(0.001), vec2(0.999));
	vec2 chroma = normalize(delta + vec2(0.0001)) * strength * split / to_screen_h;
	vec3 color = vec3(texture(screen_texture, sample_uv + chroma).r,
		texture(screen_texture, sample_uv).g, texture(screen_texture, sample_uv - chroma).b);
	float core = (1.0 - smoothstep(core_radius * 0.83, core_radius * 1.25, dist)) * start;
	color = mix(color, core_color, core);
	float ring = exp(-pow((dist - core_radius * 1.33) / max(ring_width, 0.00001), 2.0)) * start;
	color += ring_color * ring;
	float inside_band = step(band.x, SCREEN_UV.y) * step(SCREEN_UV.y, band.y);
	COLOR = vec4(color, inside_band * step(dist, radius));
}
