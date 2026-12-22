shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Window glass in the rain: near-invisible when dry, beaded with refracting
// drops, runners sliding down with wet trails, a smeared water film, and
// optional snowflakes that sit and melt. Wipers clear it: each wiper sweeps a
// ring round its pivot, split into WIPE_BINS slices that remember when a
// blade last crossed them, and a drop is only drawn if it landed after that.
//
// Put it on a QuadMesh in the pane's plane: pane-local x right, y up, in
// metres (VERTEX.xy). Drive it from a script: `now` (seconds, the same clock
// you stamp wipe_time with), rain_amount, snow_amount, flow_dir/streak from
// the airflow, and wipe_time[wiper * 48 + bin] as blades pass.
//
// Transparent, not an opaque refraction pass: the screen texture only holds
// the opaque scene, so a pane painting itself over the view would erase the
// rain particles behind it. Alpha follows how much water is on the glass.
// (GL Compatibility has no screen-texture mipmaps: the film blur is lost
// there, the rest works.)

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

// 0 dry .. 1 downpour: how many drops, how fast they refill behind a wiper,
// how hard they bend the view.
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
// 0 none .. 1 heavy snowfall: flakes landing on the glass.
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;
// Screen-UV bend per drop at the lightest and the heaviest rain.
uniform float distortion_min : hint_range(0.0, 0.2) = 0.012;
uniform float distortion_max : hint_range(0.0, 0.2) = 0.06;
// The water film between drops: share of distortion, and blur (mip level).
uniform float film_strength : hint_range(0.0, 1.0) = 0.35;
uniform float film_blur : hint_range(0.0, 6.0) = 2.5;

// Seconds; from a script rather than TIME so wipe stamps share its clock.
uniform float now = 0.0;
// When the rain stopped (seconds on `now`'s clock), or -1 while it rains:
// no new drops, older ones run off and can still be wiped.
uniform float rain_stopped = -1.0;
// Pane-local direction water runs, and how far a drop drifts along it over
// its life (straight down when still, swept back along side glass at speed).
uniform vec2 flow_dir = vec2(0.0, -1.0);
uniform float flow_amount : hint_range(0.0, 1.0) = 0.1;
// Extra length of a drop along flow_dir (airflow dragging it into a streak).
uniform float streak : hint_range(0.0, 4.0) = 0.0;

// Runners: heavier drops sliding along flow_dir in lanes slide_lane_width
// wide, slide_lane_length long, leaving trail_length metres of wet trail.
uniform float slide_lane_width = 0.09;
uniform float slide_lane_length = 0.45;
uniform float slide_seconds_light = 4.0;
uniform float slide_seconds_heavy = 1.4;
uniform float slide_speed_boost = 0.0;
uniform float slide_distortion : hint_range(0.0, 4.0) = 1.8;
uniform float trail_length = 0.25;

// Up to two wipers, in pane-local metres: each sweeps the ring
// wiper_inner..wiper_outer round its pivot between wipe_angle_min and
// wipe_angle_max (radians).
const int WIPE_BINS = 48;
uniform int wiper_count = 0;
uniform vec2 wiper_pivot_a = vec2(0.0);
uniform vec2 wiper_pivot_b = vec2(0.0);
uniform float wiper_inner = 0.12;
uniform float wiper_outer = 0.8;
uniform float wipe_angle_min = 0.0;
uniform float wipe_angle_max = 2.0;
uniform float wipe_time[96];

varying vec2 pane_pos;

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

// Seconds since a blade last crossed `p` (a long time where none reaches).
float wiped_age(vec2 p) {
	float age = 1.0e4;
	for (int w = 0; w < 2; w++) {
		if (w >= wiper_count) {
			break;
		}
		vec2 d = p - (w == 0 ? wiper_pivot_a : wiper_pivot_b);
		float r = length(d);
		if (r < wiper_inner || r > wiper_outer) {
			continue;
		}
		float t = (atan(d.y, d.x) - wipe_angle_min) / (wipe_angle_max - wipe_angle_min);
		if (t < 0.0 || t > 1.0) {
			continue;
		}
		int bin = min(int(t * float(WIPE_BINS)), WIPE_BINS - 1);
		age = min(age, now - wipe_time[w * WIPE_BINS + bin]);
	}
	return age;
}

// One grid of drops, at most one per cell, each looping through its own life
// (lands, sits and drifts, runs off) and drawn only if it landed after the
// glass under it was last wiped. Returns slope in xy, coverage in z.
vec3 drop_layer(vec2 p, float cell, float seed, float density, float age) {
	vec2 g = p / cell;
	vec2 id = floor(g);
	float h_exist = hash12(id + seed);
	if (h_exist > density) {
		return vec3(0.0);
	}
	float h_life = hash12(id + seed + 17.3);
	float h_phase = hash12(id + seed + 41.9);
	float h_size = hash12(id + seed + 73.1);
	vec2 h_pos = vec2(hash12(id + seed + 5.7), hash12(id + seed + 11.2));
	float life = mix(2.0, 9.0, h_life) * mix(1.4, 0.5, rain_amount);
	float cycle = fract(now / life + h_phase);
	float alive = cycle * life;
	if (alive > age || (rain_stopped >= 0.0 && now - alive > rain_stopped)) {
		return vec3(0.0);
	}
	vec2 flow = normalize(flow_dir);
	vec2 centre = (h_pos - 0.5) * 0.35 + flow * flow_amount * 0.3 * (cycle - 0.5) * 2.0;
	vec2 f = fract(g) - 0.5 - centre;
	float along = dot(f, flow);
	vec2 across = f - flow * along;
	vec2 q = across + flow * along / (1.0 + streak * h_size);
	float radius = mix(0.12, 0.26, h_size);
	float d = length(q) / radius;
	float coverage = smoothstep(1.0, 0.75, d);
	coverage *= smoothstep(1.0, 0.85, cycle);
	// A drop is a lens: steepest at its rim, flat in the middle.
	vec2 slope = (q / radius) * sqrt(max(0.0, 1.0 - d * d * 0.5));
	return vec3(slope * coverage, coverage);
}

// One grid of ragged snowflakes that sit and melt. Returns coverage.
float flake_layer(vec2 p, float cell, float seed, float density, float age) {
	vec2 g = p / cell;
	vec2 id = floor(g);
	if (hash12(id + seed) > density) {
		return 0.0;
	}
	float h_life = hash12(id + seed + 17.3);
	float h_phase = hash12(id + seed + 41.9);
	float h_size = hash12(id + seed + 73.1);
	vec2 h_pos = vec2(hash12(id + seed + 5.7), hash12(id + seed + 11.2));
	float life = mix(3.0, 8.0, h_life);
	float cycle = fract(now / life + h_phase);
	if (cycle * life > age || (rain_stopped >= 0.0 && now - cycle * life > rain_stopped)) {
		return 0.0;
	}
	vec2 f = fract(g) - 0.5 - (h_pos - 0.5) * 0.4;
	float around = atan(f.y, f.x);
	float ragged = 0.86 + 0.09 * sin(around * 3.0 + h_phase * 6.28) + 0.05 * sin(around * 7.0 + h_life * 9.0);
	float radius = mix(0.08, 0.2, h_size) * ragged;
	float coverage = smoothstep(1.0, 0.45, length(f) / radius);
	return coverage * (1.0 - smoothstep(0.55, 1.0, cycle));
}

// Where a runner's lane meanders across itself at `along` (0..1 downstream).
float runner_path(float along, float h) {
	return 0.5 + (h - 0.5) * 0.4 + 0.12 * sin(along * 9.0 + h * 20.0)
		+ 0.05 * sin(along * 23.0 + h * 7.0);
}

// Drops running down the glass in lanes along flow_dir, in fits and starts,
// with a beaded wet trail. Returns slope in xy and coverage in z.
vec3 runner_layer(vec2 p, float density, float age, float rain) {
	vec2 flow = normalize(flow_dir);
	vec2 side = vec2(-flow.y, flow.x);
	vec2 f = vec2(dot(p, side), dot(p, flow));
	vec2 cell = vec2(slide_lane_width, slide_lane_length);
	float lane = floor(f.x / cell.x);
	f.y += hash12(vec2(lane, 7.7)) * cell.y;
	vec2 g = f / cell;
	vec2 id = floor(g);
	vec2 local = fract(g);
	if (hash12(id + 211.0) > density) {
		return vec3(0.0);
	}
	float h_path = hash12(id + 223.0);
	float h_life = hash12(id + 241.0);
	float h_phase = hash12(id + 257.0);
	float h_size = hash12(id + 263.0);
	float run = mix(slide_seconds_light, slide_seconds_heavy, rain) / (1.0 + slide_speed_boost);
	float life = run * mix(1.3, 2.5, h_life);
	float cycle = fract(now / life + h_phase);
	float alive = cycle * life;
	if (alive > age || (rain_stopped >= 0.0 && now - alive > rain_stopped)) {
		return vec3(0.0);
	}
	float t = clamp(alive / run, 0.0, 1.0);
	float prog = clamp(t + 0.045 * sin(t * TAU * 3.0 + h_size * 6.0), 0.0, 1.0);
	float drop_y = mix(0.06, 0.97, prog);
	float fade = 1.0 - smoothstep(0.9, 1.0, t);
	float radius = mix(0.009, 0.017, h_size) * (1.0 + rain * 0.35);
	vec2 d = vec2((local.x - runner_path(drop_y, h_path)) * cell.x, (local.y - drop_y) * cell.y);
	d.y /= 1.3 + streak * 0.4;
	float dist = length(d) / radius;
	float head = smoothstep(1.0, 0.7, dist) * fade;
	vec2 head_slope = (d / radius) * sqrt(max(0.0, 1.0 - dist * dist * 0.5)) * head;
	float behind = (drop_y - local.y) * cell.y;
	float trail = 0.0;
	vec2 trail_slope = vec2(0.0);
	if (behind > 0.0 && local.y > 0.04) {
		float across = (local.x - runner_path(local.y, h_path)) * cell.x;
		float wet = exp(-behind / max(0.001, trail_length)) * fade;
		float width = radius * 0.45;
		float streak_cov = smoothstep(width, width * 0.3, abs(across)) * wet;
		trail_slope.x = clamp(across / width, -1.0, 1.0) * streak_cov * 0.6;
		float spacing = 0.03;
		float slot = floor(local.y * cell.y / spacing);
		vec2 slot_id = vec2(slot, id.x + id.y * 31.0);
		float bead_at = (fract(local.y * cell.y / spacing) - mix(0.3, 0.7, hash12(slot_id + 3.1))) * spacing;
		float bead_r = radius * mix(0.2, 0.55, hash12(slot_id));
		float shed = step(hash12(slot_id + 9.4), 0.45);
		vec2 bd = vec2(across - (hash12(slot_id + 5.3) - 0.5) * radius * 0.8, bead_at);
		float bead_dist = length(bd) / bead_r;
		float bead = smoothstep(1.0, 0.7, bead_dist) * smoothstep(0.0, 0.5, wet) * fade * shed;
		trail_slope += (bd / bead_r) * bead * 0.8;
		trail = max(streak_cov * 0.6, bead);
	}
	vec2 s = head_slope + trail_slope;
	return vec3(side * s.x + flow * s.y, clamp(head + trail, 0.0, 1.0));
}

void vertex() {
	pane_pos = VERTEX.xy;
}

void fragment() {
	float rain = clamp(rain_amount, 0.0, 1.0);
	float age = wiped_age(pane_pos);
	vec3 big = drop_layer(pane_pos, 0.075, 0.0, mix(0.25, 0.85, rain), age);
	vec3 small = drop_layer(pane_pos, 0.03, 91.0, mix(0.15, 0.7, rain), age);
	vec3 runners = runner_layer(pane_pos, mix(0.2, 0.75, rain), age, rain);
	vec2 slope = big.xy + small.xy * 0.6 + runners.xy * slide_distortion;
	float drops = clamp(big.z + small.z * 0.8 + runners.z, 0.0, 1.0);
	if (rain <= 0.001) {
		drops = 0.0;
		slope = vec2(0.0);
	}
	// The film between the drops builds back up after a blade passes.
	float film = rain * smoothstep(0.0, 2.5, age);
	if (rain_stopped >= 0.0) {
		film *= exp(-(now - rain_stopped) / 2.5);
	}
	vec2 film_slope = vec2(
		value_noise(pane_pos * 6.0 + vec2(now * 0.15, 0.0)),
		value_noise(pane_pos * 6.0 + vec2(13.1, now * 0.12))) - 0.5;

	// Pane-local slope into a screen-UV offset through the pane's own axes as
	// seen from the camera, so the bend follows the glass however it is angled.
	vec3 axis_x = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 axis_y = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec2 bend = slope + film_slope * film * film_strength * 2.0;
	vec3 view_bend = axis_x * bend.x + axis_y * bend.y;
	float strength = mix(distortion_min, distortion_max, rain);
	vec2 offset = vec2(view_bend.x, -view_bend.y) * strength;

	float blur = film * film_blur * (1.0 - drops * 0.7);
	vec3 behind = textureLod(screen_texture, SCREEN_UV + offset, blur).rgb;
	// Highlights scale with how bright the scene is overall, so a wet pane
	// glints by day without glowing at night.
	vec3 ambient = textureLod(screen_texture, vec2(0.5), 8.0).rgb;
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 4.0);
	float rim = drops * smoothstep(0.4, 1.0, length(slope));
	ALBEDO = behind * mix(1.0, 0.9, drops) + ambient * (rim * 0.5 + fresnel * 0.25);
	float glass = 0.04 + fresnel * 0.3;
	ALPHA = clamp(max(glass, max(drops * 0.95, film * film_strength * 1.6)), 0.0, 1.0);

	if (snow_amount > 0.001) {
		float snow = clamp(snow_amount, 0.0, 1.0);
		float flakes = clamp(flake_layer(pane_pos, 0.05, 301.0, mix(0.08, 0.45, snow), age)
			+ flake_layer(pane_pos, 0.022, 419.0, mix(0.1, 0.5, snow), age) * 0.8, 0.0, 1.0);
		vec3 flake_lit = min(vec3(1.0), ambient * 1.6 + behind * 0.45 + vec3(0.02));
		ALBEDO = mix(ALBEDO, flake_lit, flakes);
		ALPHA = max(ALPHA, flakes * 0.92);
	}
}
