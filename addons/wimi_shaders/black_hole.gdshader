shader_type canvas_item;
render_mode unshaded;

// A stylised black hole for a square sprite / ColorRect: a black core with a
// thin bright rim, a glowing accretion disc, and spiral arms that spin up
// with `active`. Drive `age` (seconds) from a script or turn use_time on.

uniform float age = 0.0;
uniform bool use_time = false;
uniform float active : hint_range(0.0, 1.0) = 0.0;
uniform vec3 inner_color : source_color = vec3(0.38, 0.15, 0.9);
uniform vec3 disc_color : source_color = vec3(1.0, 0.73, 0.4);
uniform vec3 core_color : source_color = vec3(0.012, 0.008, 0.025);
// Radii as shares of half the rect.
uniform float disc_radius = 0.42;
uniform float rim_radius = 0.29;
uniform float core_radius = 0.285;

void fragment() {
	float a = use_time ? TIME : age;
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float disk = exp(-abs(r - disc_radius) * 22.0);
	float spiral = pow(max(0.0, sin(angle * 3.0 + r * 25.0 - a * 5.0)), 5.0) * exp(-r * 3.0);
	float rim = exp(-abs(r - rim_radius) * 65.0);
	vec3 tint = mix(inner_color, disc_color, disk);
	float alpha = clamp(disk + spiral * active + rim, 0.0, 1.0) * smoothstep(1.0, 0.8, r);
	if (r < core_radius) {
		tint = core_color;
		alpha = 1.0;
	}
	COLOR = vec4(tint + rim * 0.6, alpha);
}
