shader_type canvas_item;

// The view's edges turning a colour, red as the player is hurt: nothing in the
// middle, and soft all the way. On a ColorRect over the view (WimiFadingOverlay's
// flash()); nothing behind it is sampled.

uniform vec4 tint : source_color = vec4(0.75, 0.02, 0.03, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// Clear inside `inner`, all of the colour from `outer` on (1.0 = the middle of a
// side; the corners are at about 1.26).
uniform float inner : hint_range(0.0, 1.0) = 0.55;
uniform float outer : hint_range(0.0, 2.0) = 1.15;

void fragment() {
	vec2 out_from_middle = abs(UV - 0.5) * 2.0;
	float edge = pow(pow(out_from_middle.x, 3.0) + pow(out_from_middle.y, 3.0), 1.0 / 3.0);
	COLOR = vec4(tint.rgb, tint.a * smoothstep(inner, outer, edge) * strength);
}
