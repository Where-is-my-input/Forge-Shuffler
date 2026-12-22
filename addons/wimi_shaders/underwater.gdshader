shader_type canvas_item;

// The view from under water, as a full-screen overlay (a ColorRect over the
// game, e.g. WimiFadingOverlay): the finished frame tinted toward `tint`,
// wobbled by slow waves, darkened toward the edges and crossed by a little
// drifting light. Water eats red first, then green, so the picture goes
// blue-green before it goes dark. `strength` fades the whole effect in and
// out, so breaking the surface is a short swim out of it rather than a cut.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 tint : source_color = vec3(0.08, 0.34, 0.42);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Screen-UV amplitude of the wave wobble.
uniform float wobble = 0.006;
// How far the picture is pulled toward `tint` at full strength.
uniform float murk : hint_range(0.0, 1.0) = 0.55;
// What is left of red, green and blue at full strength.
uniform vec3 absorption : source_color = vec3(0.45, 0.8, 0.95);
uniform vec3 caustic_color : source_color = vec3(0.05, 0.1, 0.1);
uniform float vignette : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = TIME;
	vec2 warp = vec2(
		sin(uv.y * 14.0 + t * 1.7) + 0.5 * sin(uv.y * 31.0 - t * 2.3),
		sin(uv.x * 11.0 - t * 1.4) + 0.5 * sin(uv.x * 27.0 + t * 2.1));
	uv += warp * wobble * strength;

	vec3 scene = textureLod(screen_texture, uv, 0.0).rgb;
	vec3 absorbed = scene * mix(vec3(1.0), absorption, strength);
	vec3 col = mix(absorbed, tint, murk * strength);

	float shimmer = sin(uv.x * 9.0 + t * 0.8) * sin(uv.y * 7.0 - t * 0.6);
	col += caustic_color * smoothstep(0.55, 1.0, shimmer) * strength;

	float edge = length((SCREEN_UV - 0.5) * vec2(1.0, 0.8));
	col *= 1.0 - smoothstep(0.25, 0.85, edge) * vignette * strength;

	COLOR = vec4(col, 1.0);
}
