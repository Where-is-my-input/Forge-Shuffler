shader_type canvas_item;
// The view's edges turning red as you are hurt (HurtEdge): nothing in the middle,
// and soft all the way.
uniform vec4 tint : source_color = vec4(0.75, 0.02, 0.03, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 out_from_middle = abs(UV - 0.5) * 2.0;
	float edge = pow(pow(out_from_middle.x, 3.0) + pow(out_from_middle.y, 3.0), 1.0 / 3.0);
	COLOR = vec4(tint.rgb, smoothstep(0.55, 1.15, edge) * strength);
}
