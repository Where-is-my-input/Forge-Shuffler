// The shared surface of an inflatable floor (inflatable.gdshader and
// inflatable_overlay.gdshader), with world_vertex_coords on: air chambers
// running across z as gentle ridges, and soft dents where loads press in.
//
// loads[i]: world x, y, z of something pressing on it, and in w how deep it
// presses (0 = empty slot). Feed them from a script every frame; it is
// presentation only, so the physics never has to agree with it.

const int WIMI_MAX_LOADS = 8;
uniform vec4 loads[8];
// Height of the floor at rest, and how much higher the chambers' ridges are.
uniform float rest_height = 0.025;
uniform float chamber_height = 0.025;
// Distance between chamber ridges along z.
uniform float chamber_spacing = 2.0;
// How tight a dent is (larger = smaller footprint), and the deepest a dent
// may go below 0.
uniform float dent_sharpness = 1.7;
uniform float max_dent = 0.36;

float inflatable_height(vec2 point) {
	float chamber = sin(point.y * PI / max(chamber_spacing, 0.001));
	float height = rest_height + chamber_height * chamber * chamber;
	for (int i = 0; i < WIMI_MAX_LOADS; i++) {
		vec2 delta = point - loads[i].xz;
		height -= loads[i].w * exp(-dot(delta, delta) * dent_sharpness);
	}
	return max(height, -max_dent);
}
