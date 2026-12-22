// Per-instance distance dither fade: a whole instance (a MultiMesh tree, a
// rock, a far model) dithers in and out by its own centre's distance from the
// main camera, with interleaved gradient noise like BaseMaterial3D's distance
// fade. Two layers faded over the same stretch, one going (near set) and one
// coming (far set), cross over with no visible seam: going keeps a pixel where
// the noise is under what is left, coming where it is over what is still to
// come, so each pixel belongs to exactly one of them. Measured from the MAIN
// camera even in a shadow pass, so shadows fade with their casters.
//
// Use it from your own spatial shader (varyings can only be written in
// vertex(), so the three lines stay yours):
//   #include "res://addons/wimi_shaders/distance_fade.gdshaderinc"
//   void vertex() {
//       vec2 shown = wimi_fade_amounts(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
//       wimi_shown = shown;
//       if (wimi_fade_gone(shown)) { VERTEX = vec3(0.0); }
//   }
//   void fragment() {
//       if (wimi_fade_discard(FRAGCOORD.xy, wimi_shown)) { discard; }
//       ...
//   }
// Define WIMI_FADE_APPEAR before including to get an `appear` instance
// uniform (0..1) for groups that should dither in as they are built.

// Metres from the camera: coming in from x, whole from y; going from z, gone
// at w. Set x and y negative to skip the fade-in.
uniform vec4 fade = vec4(-2.0, -1.0, 380.0, 470.0);
#ifdef WIMI_FADE_APPEAR
instance uniform float appear = 1.0;
#else
const float appear = 1.0;
#endif

// x: how much of the instance is in (0..1 across fade.x-y); y: how much is
// not yet gone (1..0 across fade.z-w). Flat: the whole instance shares them.
varying flat vec2 wimi_shown;

vec2 wimi_fade_amounts(mat4 model_matrix, mat4 main_cam_inv_view) {
	vec3 origin = (model_matrix * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = distance(origin, main_cam_inv_view[3].xyz);
	return vec2(smoothstep(fade.x, fade.y, d) * appear, 1.0 - smoothstep(fade.z, fade.w, d));
}

// True when nothing of the instance is left: fold it into a point.
bool wimi_fade_gone(vec2 shown) {
	return shown.x <= 0.0 || shown.y <= 0.0;
}

// True where this pixel is dithered away.
bool wimi_fade_discard(vec2 fragcoord, vec2 shown) {
	if (shown.x >= 1.0 && shown.y >= 1.0) {
		return false;
	}
	float noise = fract(52.9829189 * fract(dot(fragcoord, vec2(0.06711056, 0.00583715))));
	return noise >= shown.y || noise < 1.0 - shown.x;
}
