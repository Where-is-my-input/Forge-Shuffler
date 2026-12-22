shader_type canvas_item;
render_mode unshaded;

// Rain on the camera lens, as an overlay (a ColorRect over the view; any
// axis-aligned rect works, drops stay round): two grids of beaded drops that bend the picture behind them, each
// looping through its own life, streaking along flow_dir as `speed` rises.
// No wipers and no film: only the drops bend light. Drive `now` (seconds)
// and rain_amount from a script; flow_dir is in screen space (y down).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float now = 0.0;
uniform vec2 flow_dir = vec2(0.0, 1.0);
// 0 still .. 1+ fast: drops live shorter and stretch into streaks.
uniform float speed = 0.0;
// Screen-UV bend at the lightest and heaviest rain.
uniform float distortion_min = 0.004;
uniform float distortion_max = 0.012;
// Drop size: 1 sizes the drop grid to 0.075 of the rect's height.
uniform float drop_size = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// One lens per cell: slope of its rim in xy, coverage in z.
vec3 drop_layer(vec2 p, float cell, float seed, float density) {
	vec2 g = p / cell;
	vec2 id = floor(g);
	if (hash12(id + seed) > density) {
		return vec3(0.0);
	}
	float h_life = hash12(id + seed + 17.3);
	float h_phase = hash12(id + seed + 41.9);
	float h_size = hash12(id + seed + 73.1);
	vec2 h_pos = vec2(hash12(id + seed + 5.7), hash12(id + seed + 11.2));
	float life = mix(2.0, 5.0, h_life) / (1.0 + speed * 0.7);
	float cycle = fract(now / life + h_phase);
	vec2 flow = normalize(flow_dir);
	float radius = mix(0.10, 0.20, h_size);
	float stretch = 1.0 + speed * 1.2 * h_size;
	vec2 centre = (h_pos - 0.5) * 0.3 + flow * (0.12 + speed * 0.08) * (cycle - 0.5) * 2.0;
	// Even a fast streak stays whole inside its cell as it drifts.
	vec2 extent = radius * sqrt(vec2(1.0) + (stretch * stretch - 1.0) * flow * flow);
	centre = clamp(centre, extent - vec2(0.49), vec2(0.49) - extent);
	vec2 f = fract(g) - 0.5 - centre;
	float along = dot(f, flow);
	vec2 across = f - flow * along;
	vec2 q = across + flow * along / stretch;
	float d = length(q) / radius;
	float coverage = smoothstep(1.0, 0.75, d);
	coverage *= smoothstep(0.0, 0.08, cycle) * (1.0 - smoothstep(0.75, 1.0, cycle));
	vec2 slope = (q / radius) * sqrt(max(0.0, 1.0 - d * d * 0.5));
	return vec3(slope * coverage, coverage);
}

void fragment() {
	float rain = clamp(rain_amount, 0.0, 1.0);
	// The rect's own aspect, from how fast UV changes per pixel each way.
	float aspect = abs(dFdy(UV.y)) / max(abs(dFdx(UV.x)), 1e-6);
	vec2 p = UV * vec2(aspect, 1.0);
	float size = max(drop_size, 0.01);
	vec3 big = drop_layer(p, 0.075 * size, 0.0, rain * 0.85);
	vec3 small = drop_layer(p, 0.03 * size, 91.0, rain * 0.7);
	vec2 slope = big.xy + small.xy * 0.6;
	float drops = clamp(big.z + small.z * 0.8, 0.0, 1.0);
	float ripple = value_noise(p * 6.0 + vec2(now * 0.15, 0.0));
	float screen_aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 offset = slope * mix(distortion_min, distortion_max, rain) * vec2(1.0 / screen_aspect, 1.0);
	vec3 behind = texture(screen_texture, clamp(SCREEN_UV + offset, vec2(0.001), vec2(0.999))).rgb;
	float rim = drops * smoothstep(0.4, 1.0, length(slope));
	COLOR = vec4(behind * (1.0 - drops * 0.1 + rim * (0.35 + ripple * 0.15)), drops * 0.95);
}
