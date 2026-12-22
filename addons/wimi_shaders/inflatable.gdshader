shader_type spatial;
render_mode world_vertex_coords;

// A bouncy-castle arena (see inflatable.gdshaderinc for loads[] and the floor
// shape). As a floor (wall = false) put it on a finely subdivided PlaneMesh:
// every vertex is lifted onto the chambers and pushed down under the loads,
// with normals from the slope. As a wall (wall = true), on the arena's
// side walls: a load close to a wall bulges it outward. The arena is the
// rectangle +-arena_half_size (x, z) round arena_center; a wall vertex counts
// as on a side when it lies past that side, and a load pushes it when it is
// within wall_reach of the side.

#include "inflatable.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.1, 0.5, 0.55, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.38;
uniform bool wall = false;
uniform vec2 arena_center = vec2(0.0);
uniform vec2 arena_half_size = vec2(8.0, 12.0);
uniform float wall_reach = 1.0;
// How tight a wall bulge is (larger = smaller).
uniform float wall_sharpness = 1.4;
// Step for the slope used to light the floor.
uniform float normal_step = 0.04;

void vertex() {
	if (!wall) {
		VERTEX.y = inflatable_height(VERTEX.xz);
		float s = max(normal_step, 0.001);
		float dx = (inflatable_height(VERTEX.xz + vec2(s, 0.0)) - inflatable_height(VERTEX.xz - vec2(s, 0.0))) / (2.0 * s);
		float dz = (inflatable_height(VERTEX.xz + vec2(0.0, s)) - inflatable_height(VERTEX.xz - vec2(0.0, s))) / (2.0 * s);
		NORMAL = normalize(vec3(-dx, 1.0, -dz));
	} else {
		vec2 local = VERTEX.xz - arena_center;
		for (int i = 0; i < WIMI_MAX_LOADS; i++) {
			vec2 load_local = loads[i].xz - arena_center;
			if (abs(local.x) > arena_half_size.x && abs(load_local.x) > arena_half_size.x - wall_reach && sign(local.x) == sign(load_local.x)) {
				vec2 delta = VERTEX.yz - loads[i].yz;
				VERTEX.x += sign(local.x) * loads[i].w * exp(-dot(delta, delta) * wall_sharpness);
			} else if (abs(local.y) > arena_half_size.y && abs(load_local.y) > arena_half_size.y - wall_reach && sign(local.y) == sign(load_local.y)) {
				vec2 delta = VERTEX.xy - loads[i].xy;
				VERTEX.z += sign(local.y) * loads[i].w * exp(-dot(delta, delta) * wall_sharpness);
			}
		}
	}
}

void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = roughness;
}
