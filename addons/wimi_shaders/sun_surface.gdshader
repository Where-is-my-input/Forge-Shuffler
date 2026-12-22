shader_type spatial;
render_mode unshaded, cull_back;

// A self-lit star for a sphere mesh: churning procedural plasma (two drifting
// fBm fields of value noise) grading from a white-hot core through orange to
// red, plus a fresnel rim that brightens toward the limb so glow/bloom has a
// gradient to pick out. Past blowout_near..blowout_far (view distance) the
// pattern washes out to core_color, the way a star too bright to resolve
// reads as a hole burned in the sky. Pair it with sun_glare.gdshader.

uniform vec3 core_color : source_color = vec3(1.0, 0.97, 0.85);
uniform vec3 mid_color : source_color = vec3(1.0, 0.6, 0.12);
uniform vec3 edge_color : source_color = vec3(0.85, 0.18, 0.04);
uniform float emission_energy : hint_range(0.0, 20.0) = 6.0;
uniform float turbulence_scale : hint_range(0.1, 20.0) = 3.0;
uniform float turbulence_speed : hint_range(0.0, 1.0) = 0.05;
uniform float fresnel_power : hint_range(0.1, 8.0) = 2.5;
uniform float fresnel_strength : hint_range(0.0, 10.0) = 3.0;
// View distances over which the plasma gives way to plain core_color
// (scale them with the body: e.g. 8x and 37x its radius).
uniform float blowout_near = 4800.0;
uniform float blowout_far = 22400.0;
uniform float blowout_energy : hint_range(1.0, 20.0) = 3.5;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

// A hash that decorrelates well in all three axes (a cheaper one shows
// straight-edged rectangular patches across the surface).
float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z);
}

float fbm(vec3 p) {
	float total = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 5; i++) {
		total += amplitude * value_noise(p);
		p *= 2.0;
		amplitude *= 0.5;
	}
	return total;
}

void fragment() {
	vec3 p = normalize(local_position) * turbulence_scale;
	float t = TIME * turbulence_speed;
	float n1 = fbm(p + vec3(t, -t * 0.6, 0.0));
	float n2 = fbm(p * 1.9 + vec3(0.0, t * 1.3, -t));
	float plasma = clamp(n1 * 0.65 + n2 * 0.35, 0.0, 1.0);

	vec3 surface_color = mix(edge_color, mid_color, smoothstep(0.15, 0.6, plasma));
	surface_color = mix(surface_color, core_color, smoothstep(0.6, 0.95, plasma));

	// A bright limb reads as "radiant" rather than "painted sphere".
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), fresnel_power);
	vec3 glow = mix(mid_color, core_color, fresnel) * fresnel * fresnel_strength;
	vec3 final_color = surface_color + glow;

	// VERTEX is in view space here: its length is the distance to the camera.
	float blowout = smoothstep(blowout_near, blowout_far, length(VERTEX));
	final_color = mix(final_color, core_color, blowout);

	ALBEDO = final_color;
	EMISSION = final_color * emission_energy * mix(1.0, blowout_energy, blowout);
}
