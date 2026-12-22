shader_type canvas_item;
render_mode unshaded;

// A psychedelic screen overlay (a ColorRect over the view): wavy warping,
// chromatic split, hue rotation pulsing with `age`, and a faint swapped-
// channel afterimage. `intensity` fades the whole effect in and out; drive
// `age` (seconds since the effect began) from a script, or leave
// use_time on to run it from TIME.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float age = 0.0;
uniform bool use_time = false;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
// Screen-UV amplitude of the warp, and the chromatic split.
uniform vec2 warp = vec2(0.023, 0.016);
uniform float split = 0.012;
// The afterimage only shows between these SCREEN_UV.y bounds (to keep it off
// a HUD bar), fading over afterimage_soft at each edge.
uniform vec2 afterimage_band = vec2(0.0, 1.0);
uniform float afterimage_soft = 0.04;
uniform float afterimage_strength = 0.08;

void fragment() {
	float a = use_time ? TIME : age;
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * 28.0 + a * 2.5) * warp.x;
	uv.y += sin(uv.x * 24.0 - a * 2.0) * warp.y;
	vec3 c = texture(screen_texture, uv).rgb;
	c.r = texture(screen_texture, uv + vec2(split, 0.0)).r;
	c.b = texture(screen_texture, uv - vec2(split, 0.0)).b;
	vec3 shifted = c.gbr * vec3(1.6, 1.15, 1.45);
	vec3 burn = texture(screen_texture, SCREEN_UV + vec2(sin(a) * 0.007, 0.0)).bgr;
	float band = smoothstep(afterimage_band.x - afterimage_soft, afterimage_band.x, SCREEN_UV.y)
		* (1.0 - smoothstep(afterimage_band.y, afterimage_band.y + afterimage_soft, SCREEN_UV.y));
	vec3 afterimage = burn * band * afterimage_strength;
	vec3 original = texture(screen_texture, SCREEN_UV).rgb;
	COLOR = vec4(mix(original, mix(c, shifted, 0.65 + 0.2 * sin(a)) + afterimage, intensity), 1.0);
}
