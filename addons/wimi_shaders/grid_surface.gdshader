shader_type spatial;
render_mode diffuse_toon, specular_toon;

// World-space grid for level geometry: emissive grid lines on a dark base,
// projected on whichever world plane the surface faces most (so walls, floors
// and ceilings all get square cells), with optional diagonal hazard stripes.
// Grid lines give a strong sense of speed and scale (in VR too), and their
// colour can encode what a surface means (cyan = grabbable, orange stripes =
// hazard, ...). Lines are anti-aliased with fwidth.

uniform vec4 base_color : source_color = vec4(0.07, 0.08, 0.13, 1.0);
uniform vec4 line_color : source_color = vec4(0.15, 0.85, 1.0, 1.0);
// Metres between grid lines, and half the width of a line in metres.
uniform float cell_size = 2.0;
uniform float line_width = 0.06;
uniform float emission_strength = 2.2;
// 1.0 = diagonal hazard stripes under the grid.
uniform float stripe_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 stripe_color : source_color = vec4(1.0, 0.42, 0.05, 1.0);
uniform float stripe_width = 1.2;
uniform float stripe_emission = 0.6;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.7;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid_line(vec2 p) {
	// Distance (metres) to the nearest grid line.
	vec2 dist = abs(fract(p / cell_size - 0.5) - 0.5) * cell_size;
	float d = min(dist.x, dist.y);
	float aa = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(line_width - aa, line_width + aa, d);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 plane;
	if (n.x >= n.y && n.x >= n.z) {
		plane = world_pos.zy;
	} else if (n.y >= n.z) {
		plane = world_pos.xz;
	} else {
		plane = world_pos.xy;
	}
	float line = grid_line(plane);
	float stripe = step(0.5, fract((plane.x + plane.y) / stripe_width)) * stripe_mix;
	vec3 under = mix(base_color.rgb, stripe_color.rgb, stripe);
	ALBEDO = mix(under, line_color.rgb, line);
	EMISSION = stripe_color.rgb * stripe * stripe_emission + line_color.rgb * line * emission_strength;
	ROUGHNESS = roughness_value;
}
