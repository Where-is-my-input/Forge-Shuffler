shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

// Markings that ride on an inflatable floor (lines, circles, a team zone): a
// finely subdivided plane whose vertices follow inflatable.gdshader's surface
// (same loads[] and floor uniforms, see inflatable.gdshaderinc) a little
// above it. With `disk` on, only the circle inscribed in the UV square draws.

#include "inflatable.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform float roughness : hint_range(0.0, 1.0) = 0.4;
uniform float surface_offset = 0.01;
uniform bool disk = false;

void vertex() {
	VERTEX.y = inflatable_height(VERTEX.xz) + surface_offset;
}

void fragment() {
	if (disk && distance(UV, vec2(0.5)) > 0.5) {
		discard;
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
	ROUGHNESS = roughness;
}
