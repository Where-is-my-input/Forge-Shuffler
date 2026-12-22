shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap,
	specular_disabled, skip_vertex_transform;

// Falling snow for a particle system whose draw mesh is a small QuadMesh:
// each flake turned to face the eye about its own middle (keeping the
// particle's scale), a soft round fleck that is lit (lamps and headlights
// catch it, the sun whitens it, it is dark at night) and glows a little with
// `air_glow` and what is behind it, so a flake away from any lamp never reads
// as a black speck. Fade flakes in and out with the particle colour's alpha.

uniform float opacity : hint_range(0.0, 1.0) = 0.85;
uniform vec3 flake_color : source_color = vec3(0.95, 0.96, 1.0);
// The air's own light (e.g. the fog or haze colour for the hour).
uniform vec3 air_glow : source_color = vec3(0.0);
// How much of what is behind a flake it glows with.
uniform float behind_glow : hint_range(0.0, 3.0) = 1.2;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

void vertex() {
	vec3 flake = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 world = flake + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float fleck = 1.0 - smoothstep(0.35, 1.0, r);
	ALBEDO = flake_color;
	// Lit through from behind as much as from in front: a flake is thin.
	BACKLIGHT = flake_color * 0.6;
	EMISSION = air_glow + textureLod(screen_texture, SCREEN_UV, 1.0).rgb * behind_glow;
	ROUGHNESS = 1.0;
	ALPHA = opacity * fleck * COLOR.a;
}
