shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// A ready-made distance-faded material (see distance_fade.gdshaderinc):
// albedo_color times albedo_texture (a palette texture works well), dithered
// in and out by each instance's distance from the main camera. Vertex /
// MultiMesh colours can be multiplied in with use_vertex_color, but they draw
// black through a MultiMesh on GL Compatibility: prefer a palette texture.

#include "distance_fade.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white;
// 1 multiplies in COLOR (vertex colours, MultiMesh instance colours).
uniform float use_vertex_color : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.95;

void vertex() {
	vec2 shown = wimi_fade_amounts(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
	wimi_shown = shown;
	if (wimi_fade_gone(shown)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (wimi_fade_discard(FRAGCOORD.xy, wimi_shown)) {
		discard;
	}
	ALBEDO = albedo_color.rgb * texture(albedo_texture, UV).rgb * mix(vec3(1.0), COLOR.rgb, use_vertex_color);
	ROUGHNESS = roughness;
}
