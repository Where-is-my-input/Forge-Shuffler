shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

// Outlines: a thin dark line on the rim of every silhouette, drawn over the
// whole screen by a quad that ignores its own transform (WimiScreenOutline
// makes it). A pixel is on a rim when it stands well in front of the
// pixels either side of it; measured in inverse depth, which runs evenly
// across any flat face, so a slope or a long stretch of ground never counts —
// only a step from one thing to another behind it.

uniform highp sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

uniform vec3 line_color : source_color = vec3(0.09, 0.08, 0.07);
uniform float line_opacity : hint_range(0.0, 1.0) = 0.55;
// How big a step, as a share of the pixel's own inverse depth, makes a rim.
uniform float threshold : hint_range(0.0, 2.0) = 0.05;
// Lines fade out between these distances in metres, so far woods and hills do
// not turn to a scribble.
uniform float fade_start = 30.0;
uniform float fade_end = 140.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// 1 / distance along the view axis, for the pixel at `uv`: 0 for the sky.
float inverse_depth(vec2 uv, mat4 inv_projection) {
	float depth = textureLod(depth_texture, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return max(-view.w / view.z, 0.0);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float w = inverse_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	if (w <= 0.0) {
		discard;
	}
	float wl = inverse_depth(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float wr = inverse_depth(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float wu = inverse_depth(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float wd = inverse_depth(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	// In front of its neighbours: positive. Behind them, or on a flat face: not.
	float step_x = max(2.0 * w - wl - wr, 0.0);
	float step_y = max(2.0 * w - wu - wd, 0.0);
	float edge = smoothstep(threshold, threshold * 2.0, (step_x + step_y) / w);
	float distance = 1.0 / w;
	edge *= 1.0 - smoothstep(fade_start, fade_end, distance);
	if (edge < 0.01) {
		discard;
	}
	ALBEDO = line_color;
	ALPHA = edge * line_opacity;
}
