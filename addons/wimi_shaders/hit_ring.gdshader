shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// A procedural expanding ring for hit effects, no texture needed: put it on
// a QuadMesh or PlaneMesh, tween `progress` 0 -> 1 to push the ring outward
// and `intensity` down to fade it (WimiHitBurst3D does both). `fill` leaves a
// faint disc inside the ring (1 = a solid disc).

uniform vec4 ring_color : source_color = vec4(1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
// Width of the ring's soft inner and outer edges (UV radius units).
uniform float inner_softness : hint_range(0.01, 0.5) = 0.15;
uniform float outer_softness : hint_range(0.01, 0.5) = 0.15;
uniform float fill : hint_range(0.0, 1.0) = 0.25;
// 1 = a plain solid disc whose edge sits at the progress radius, no ring band
// (the original MyKanjiCollection look); 0 = the ring with `fill`.
uniform float solid : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float d = length(uv);
	float band = smoothstep(progress - inner_softness, progress, d)
		* (1.0 - smoothstep(progress + 0.02, progress + 0.02 + outer_softness, d));
	float disc = 1.0 - smoothstep(progress - inner_softness, progress + 0.02, d);
	float ring = mix(max(band, disc * fill), 1.0 - smoothstep(progress - inner_softness, progress, d), solid);
	ALBEDO = ring_color.rgb;
	ALPHA = clamp(ring * intensity * ring_color.a, 0.0, 1.0);
}
