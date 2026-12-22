shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;

// Low-poly sea: one flat sheet of water at sea level, coloured by how deep
// the water is over the ground already drawn under it (read back from the
// depth buffer), so it follows any coast: pale and see-through in the
// shallows, a breathing foam line where it laps the shore, deepening to a dark
// blue-green out to sea. Lit like anything else (sun glint, dark at night),
// with two crossing trains of long, low swell. Seen from below it is a murky
// ceiling. Give its material a low render_priority so it sorts under other
// transparent things.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec3 edge_color : source_color = vec3(0.13, 0.42, 0.42);
uniform vec3 shallow_color : source_color = vec3(0.035, 0.2, 0.25);
uniform vec3 deep_color : source_color = vec3(0.008, 0.05, 0.085);
uniform vec3 foam_color : source_color = vec3(0.8, 0.86, 0.86);
// Metres of water: shallow_color by shallow_depth, deep_color by deep_depth;
// see-through at the edge (edge_alpha), all but solid (deep_alpha) by
// clear_depth.
uniform float shallow_depth = 2.5;
uniform float deep_depth = 16.0;
uniform float clear_depth = 2.0;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.35;
uniform float deep_alpha : hint_range(0.0, 1.0) = 0.94;
// The foam band: this deep at most, breathing in and out.
uniform float foam_depth = 0.45;
uniform float foam_alpha : hint_range(0.0, 1.0) = 0.8;
// Swell: the steepest slope, and the two trains' wavelengths (metres).
uniform float swell_slope = 0.035;
uniform float swell_length_a = 23.0;
uniform float swell_length_b = 37.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.06;
// Seen from under the water.
uniform vec3 under_color : source_color = vec3(0.02, 0.12, 0.14);
uniform float under_alpha : hint_range(0.0, 1.0) = 0.9;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 swell(vec2 xz, float t) {
	vec2 dir_a = normalize(vec2(0.8, 0.6));
	vec2 dir_b = normalize(vec2(-0.45, 0.9));
	float k_a = TAU / max(swell_length_a, 0.01);
	float k_b = TAU / max(swell_length_b, 0.01);
	vec2 slope = dir_a * cos(dot(xz, dir_a) * k_a - t * 0.9);
	slope += dir_b * cos(dot(xz, dir_b) * k_b - t * 0.7) * 0.8;
	return slope * swell_slope;
}

void fragment() {
	if (!FRONT_FACING) {
		ALBEDO = under_color;
		ALPHA = under_alpha;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else {
		// The ground behind this pixel, back in world space; how far it lies
		// under the surface is the water's depth. Sky behind = deepest.
		float raw = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(SCREEN_UV, raw) * 2.0 - 1.0;
#else
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
#endif
		vec4 behind = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		behind.xyz /= behind.w;
		vec3 ground = (INV_VIEW_MATRIX * vec4(behind.xyz, 1.0)).xyz;
		float depth = max(world_pos.y - ground.y, 0.0);

		vec3 color = mix(edge_color, shallow_color, smoothstep(0.0, shallow_depth, depth));
		color = mix(color, deep_color, smoothstep(shallow_depth, deep_depth, depth));
		float alpha = mix(edge_alpha, deep_alpha, smoothstep(0.0, clear_depth, depth));
		float breath = 0.65 + 0.35 * sin(TIME * 0.8 + world_pos.x * 0.11 + world_pos.z * 0.07);
		float foam = 1.0 - smoothstep(foam_depth * breath * 0.5, foam_depth * breath, depth);
		// Far off, a band that thin is under a pixel: let it go, not shimmer.
		foam *= 1.0 - smoothstep(0.3, 1.2, fwidth(depth));
		color = mix(color, foam_color, foam);
		alpha = mix(alpha, foam_alpha, foam);

		float near = 1.0 - smoothstep(0.05, 0.4, length(fwidth(world_pos.xz)) / max(swell_length_a, 0.01));
		vec2 slope = swell(world_pos.xz, TIME) * near;
		vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));

		ALBEDO = color;
		ALPHA = alpha;
		ROUGHNESS = roughness;
		SPECULAR = 0.5;
		NORMAL = (VIEW_MATRIX * vec4(normal, 0.0)).xyz;
	}
}
