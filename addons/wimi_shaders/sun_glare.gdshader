shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// The glare of a light too bright to look at: a hot halo hugging the disc and
// sharp needles thrown out of it, tapering to points. Put it on a QuadMesh
// centred on the body (it turns itself to face the camera, keeping the node's
// scale) and drawn additively. The quad passes through the body's centre, so
// depth testing hides the part inside the disc's silhouette: the needles come
// out from behind the edge, and the glare is hidden when something passes in
// front. Size the quad and disc_radius together (disc_radius is the body's
// radius as a share of half the quad).

uniform vec3 glare_color : source_color = vec3(1.0, 0.87, 0.6);
uniform vec3 hot_color : source_color = vec3(1.0, 0.99, 0.95);
uniform float disc_radius : hint_range(0.0, 1.0) = 0.2;
uniform float halo_falloff : hint_range(1.0, 40.0) = 7.0;
uniform float halo_strength : hint_range(0.0, 10.0) = 2.3;
uniform float ray_strength : hint_range(0.0, 10.0) = 2.2;
uniform float intensity : hint_range(0.0, 30.0) = 8.0;
uniform float spin_speed : hint_range(-1.0, 1.0) = 0.015;
uniform float shimmer_speed : hint_range(0.0, 10.0) = 1.7;
// Share of the glare shown up close; it comes up to full over the same view
// distances as sun_surface.gdshader's blowout, so the two hand over cleanly.
uniform float blowout_near = 4800.0;
uniform float blowout_far = 22400.0;
uniform float near_presence : hint_range(0.0, 1.0) = 0.12;

void vertex() {
	// Face the camera: the camera's basis, this node's translation, then the
	// model's own scale back on.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			INV_VIEW_MATRIX[0],
			INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2],
			MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
}

// `count` evenly spaced needles; `thin` sharpens each lobe, `reach` is how far
// past the disc it survives and `taper` narrows it further out, so it ends
// in a point instead of a searchlight shaft.
float needles(float angle, float out_radius, float count, float phase, float thin, float reach, float taper) {
	float lobe = pow(max(cos(angle * count + phase), 0.0), thin * (1.0 + out_radius * taper));
	return lobe * exp(-out_radius / reach);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float radius = length(uv);
	float out_radius = max(radius - disc_radius, 0.0);
	float angle = atan(uv.y, uv.x) + TIME * spin_speed;

	// Uneven, drifting amplitudes: some needles long, some stubby.
	float variation = 0.55 + 0.45 * (
			sin(angle * 3.0 + TIME * shimmer_speed * 0.3) * 0.5 +
			sin(angle * 7.0 + 2.3) * 0.3 +
			sin(angle * 11.0 - TIME * shimmer_speed * 0.2) * 0.2);
	float rays =
			needles(angle, out_radius, 6.0, 0.0, 60.0, 0.068, 18.0) * (0.35 + 0.65 * variation) +
			needles(angle, out_radius, 14.0, 0.4, 70.0, 0.034, 26.0) * 0.55 * variation +
			needles(angle, out_radius, 30.0, 1.9, 50.0, 0.018, 34.0) * 0.35 * variation;
	float halo = exp(-out_radius * halo_falloff);

	// Zero before the quad's own edge, so the square never shows.
	float mask = smoothstep(1.0, 0.72, radius);
	float presence = mix(near_presence, 1.0, smoothstep(blowout_near, blowout_far, length(VERTEX)));
	float total = (halo * halo_strength + rays * ray_strength) * mask * presence;
	if (total <= 0.002) {
		discard;
	}
	vec3 color = mix(glare_color, hot_color, clamp(total * 0.5, 0.0, 1.0));
	// Scale ALBEDO too: unshaded emits ALBEDO as-is.
	ALBEDO = color * total;
	EMISSION = color * total * intensity;
	ALPHA = clamp(total, 0.0, 1.0);
}
