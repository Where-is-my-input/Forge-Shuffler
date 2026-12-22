shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// The soft glow round a lamp at night: put it on a QuadMesh at the bulb; it
// turns to face the camera and adds a round falloff over whatever is behind.
// It is what makes a street read as a line of lights from far away, long
// after the lamps' own light has faded out. Drive `intensity` from your
// day/night cycle (0 by day: the quad collapses and draws nothing).
//
// The glow goes in ALPHA rather than ALBEDO: blend_add adds colour times
// alpha, and fog is then only added where the glow is, so a lamp in fog
// does not show a lit square.

uniform vec3 glow_color : source_color = vec3(1.0, 0.8, 0.52);
uniform float strength = 0.7;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
// Higher packs the glow tighter round the middle.
uniform float falloff : hint_range(0.5, 8.0) = 2.5;

void vertex() {
	if (intensity < 0.001) {
		VERTEX = vec3(0.0);
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float from_middle = length(UV - vec2(0.5)) * 2.0;
	float glow = pow(clamp(1.0 - from_middle, 0.0, 1.0), falloff);
	ALBEDO = glow_color * strength * intensity;
	ALPHA = glow;
}
