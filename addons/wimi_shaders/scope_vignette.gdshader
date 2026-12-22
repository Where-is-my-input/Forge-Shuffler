shader_type canvas_item;

// Darkens a rect toward its edges in a circle, so an overlay reads as looking
// through an eyepiece (telescope, binoculars, scope) rather than a plain
// window. Put it on a ColorRect over the view; nothing behind it is sampled.

uniform vec4 vignette_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Fully clear inside inner_radius, fully vignette_color past outer_radius
// (1.0 = the rect's corners).
uniform float inner_radius : hint_range(0.0, 1.0) = 0.38;
uniform float outer_radius : hint_range(0.0, 1.5) = 0.78;
// 1 keeps the circle round on a non-square rect (needs the rect's aspect).
uniform float aspect = 1.0;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(aspect, 1.0) * 1.41421356 / max(sqrt((aspect * aspect + 1.0) * 0.5), 0.0001);
	float dist = length(centered);
	float shade = smoothstep(inner_radius, outer_radius, dist);
	COLOR = vec4(vignette_color.rgb, vignette_color.a * shade);
}
