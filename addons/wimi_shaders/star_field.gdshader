shader_type sky;

// A fixed field of stars for a Sky: each a hot core, a soft halo and four thin
// spikes, twinkling gently. A star's direction comes only from its grid cell
// (never from TIME), so the field never drifts and players can navigate by it.
//
// Placement uses a spherical grid (longitude x latitude) and scales each
// cell's odds by sin(latitude), so stars spread evenly over the sphere
// instead of bunching at the poles. Expected count is about
// 0.64 * grid_cols * grid_rows * star_probability (~200 with the defaults).
//
// Optional supernovae: with supernova_period > 0, one star per period (picked
// from a hash of the period number, so every client agrees) blooms into a
// bright spot for supernova_bright_fraction of the period. Drive `clock` from
// your game's own time (it survives saves and joins); TIME is not used for it.

uniform float grid_cols : hint_range(4.0, 128.0) = 48.0;
uniform float grid_rows : hint_range(2.0, 64.0) = 24.0;
uniform float star_probability : hint_range(0.0, 1.0) = 0.27;
uniform float star_size_min : hint_range(0.0001, 0.02) = 0.0010;
uniform float star_size_max : hint_range(0.0001, 0.02) = 0.0035;
uniform float twinkle_speed : hint_range(0.0, 10.0) = 1.2;
uniform float twinkle_strength : hint_range(0.0, 1.0) = 0.35;
uniform float intensity : hint_range(0.0, 20.0) = 1.8;
uniform float spike_strength : hint_range(0.0, 5.0) = 0.6;
uniform float spike_sharpness : hint_range(1.0, 60.0) = 14.0;
uniform float spike_reach : hint_range(0.0001, 0.05) = 0.0012;
// Most stars are star_color; this share rerolls from the four tints below.
uniform float color_chance : hint_range(0.0, 1.0) = 0.12;
uniform vec3 base_color : source_color = vec3(0.015, 0.015, 0.03);
uniform vec3 star_color : source_color = vec3(1.0, 0.98, 0.92);
uniform vec3 hot_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 tint_a : source_color = vec3(0.55, 0.7, 1.0);
uniform vec3 tint_b : source_color = vec3(1.0, 0.92, 0.7);
uniform vec3 tint_c : source_color = vec3(1.0, 0.68, 0.4);
uniform vec3 tint_d : source_color = vec3(1.0, 0.42, 0.38);

// Supernovae (off while supernova_period is 0).
uniform float clock = 0.0;
uniform float supernova_period = 0.0;
uniform float supernova_bright_fraction : hint_range(0.01, 1.0) = 0.1;
uniform float supernova_expand : hint_range(1.0, 60.0) = 22.0;
uniform float supernova_peak_intensity : hint_range(1.0, 80.0) = 25.0;
uniform vec3 supernova_color : source_color = vec3(0.75, 0.85, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 tint_for(float h) {
	if (h < 0.25) {
		return tint_a;
	} else if (h < 0.5) {
		return tint_b;
	} else if (h < 0.75) {
		return tint_c;
	}
	return tint_d;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float theta = acos(clamp(dir.y, -1.0, 1.0));
	float phi = atan(dir.z, dir.x);
	vec2 grid = vec2(grid_cols, grid_rows);
	vec2 cell = floor(vec2((phi / TAU + 0.5) * grid.x, (theta / PI) * grid.y));

	float theta_center = (cell.y + 0.5) / grid.y * PI;
	float weight = sin(theta_center);
	float presence = hash21(cell);

	bool novae = supernova_period > 0.0001;
	float period = novae ? floor(clock / supernova_period) : 0.0;
	float period_time = novae ? mod(clock, supernova_period) : 0.0;
	vec2 nova_cell = floor(vec2(hash21(vec2(period, 71.3)) * grid.x, hash21(vec2(period, 133.7)) * grid.y));
	float bright_duration = supernova_period * supernova_bright_fraction;
	float nova_start = hash21(vec2(period, 257.9)) * max(supernova_period - bright_duration, 0.0);
	bool is_nova_star = novae && cell == nova_cell;

	vec3 light = base_color;
	if (presence < star_probability * weight || is_nova_star) {
		float theta_min = cell.y / grid.y * PI;
		float theta_max = (cell.y + 1.0) / grid.y * PI;
		float phi_min = cell.x / grid.x * TAU - PI;
		float phi_max = (cell.x + 1.0) / grid.x * TAU - PI;
		float star_theta = mix(theta_min, theta_max, hash21(cell + vec2(17.1, 3.7)));
		float star_phi = mix(phi_min, phi_max, hash21(cell + vec2(5.3, 29.2)));
		vec3 star_dir = vec3(sin(star_theta) * cos(star_phi), cos(star_theta), sin(star_theta) * sin(star_phi));

		float d = acos(clamp(dot(dir, star_dir), -1.0, 1.0));
		float size = mix(star_size_min, star_size_max, hash21(cell + vec2(41.7, 11.3)));
		float core = exp(-(d * d) / (size * size));

		// Spikes in the star's own tangent plane.
		vec3 up_helper = abs(star_dir.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 tangent = normalize(cross(up_helper, star_dir));
		vec3 bitangent = cross(star_dir, tangent);
		vec3 offset = dir - star_dir * dot(dir, star_dir);
		float local_angle = atan(dot(offset, bitangent), dot(offset, tangent));
		float spikes = pow(abs(cos(2.0 * local_angle)), spike_sharpness) * exp(-d / spike_reach);

		float phase = hash21(cell + vec2(63.1, 7.9)) * TAU;
		float twinkle = 1.0 - twinkle_strength + twinkle_strength * (0.5 + 0.5 * sin(TIME * twinkle_speed + phase));
		float total = (core + spikes * spike_strength) * twinkle;

		vec3 tint = star_color;
		if (hash21(cell + vec2(91.3, 2.2)) < color_chance) {
			tint = tint_for(hash21(cell + vec2(53.7, 77.1)));
		}
		vec3 color = mix(tint, hot_color, clamp(core, 0.0, 1.0));

		if (is_nova_star) {
			float t = period_time - nova_start;
			if (t < 0.0) {
				light += color * total * intensity;
			} else if (t < bright_duration) {
				float progress = t / bright_duration;
				float envelope = smoothstep(0.0, 0.06, progress) * (1.0 - smoothstep(0.85, 1.0, progress));
				float blast_size = mix(size, size * supernova_expand, min(progress / 0.2, 1.0));
				float blast_core = exp(-(d * d) / (blast_size * blast_size));
				vec3 blast_color = mix(hot_color, supernova_color, progress);
				light += blast_color * blast_core * envelope * supernova_peak_intensity;
			}
			// Spent for the rest of the period.
		} else {
			light += color * total * intensity;
		}
	}
	COLOR = light;
}
