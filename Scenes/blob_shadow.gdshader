shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled;
// The round dark patch under an enemy's feet, on a flat quad over the floor.
uniform float strength : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	float off = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = strength * (1.0 - smoothstep(0.35, 1.0, off));
}
