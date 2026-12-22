shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

// Falling rain streaks for a particle system (CPUParticles3D or
// GPUParticles3D) whose draw mesh is a thin CapsuleMesh: each drop a pale,
// light-catching line that takes its brightness from the scene's overall
// light level (so it does not glow at night), bending the background a little
// at its edges and fading toward both ends like a motion-blurred smear.
// Streak length is randomised per particle (INSTANCE_ID) independently of the
// particle's uniform scale, so streaks vary in length but not thickness.
// (GL Compatibility has no screen-texture mipmaps, so the scene light level
// there is read from the screen's centre pixel instead of its average.)

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
// Screen-UV bend of the background by the drop's surface normal.
uniform float distortion_strength : hint_range(0.0, 0.2) = 0.03;
// Brightness relative to the scene's light level, and opacity at the middle.
uniform float brightness : hint_range(0.0, 3.0) = 1.3;
uniform float opacity : hint_range(0.0, 1.0) = 0.45;
uniform vec3 tint : source_color = vec3(0.04, 0.045, 0.05);
// Streak length range, as a multiplier on the capsule's own height.
uniform float length_scale_min : hint_range(0.3, 2.0) = 0.6;
uniform float length_scale_max : hint_range(0.3, 3.0) = 1.5;

void vertex() {
	float h = fract(sin(float(INSTANCE_ID) * 91.345) * 47453.7);
	float length_scale = mix(length_scale_min, length_scale_max, h);
	VERTEX.y *= length_scale;
	// Non-uniform scale: the inverse on the normal keeps the rim right.
	NORMAL.y /= length_scale;
	NORMAL = normalize(NORMAL);
}

void fragment() {
	vec2 offset = NORMAL.xy * distortion_strength;
	vec3 behind = textureLod(screen_texture, SCREEN_UV + offset, 0.0).rgb;
	vec3 ambient = textureLod(screen_texture, vec2(0.5), 8.0).rgb;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 lit = ambient * brightness + tint;
	ALBEDO = mix(lit, behind, fresnel * 0.5);
	// UV.y runs along the capsule: fade both ends.
	float along = sin(clamp(UV.y, 0.0, 1.0) * PI);
	ALPHA = opacity * along * (1.0 - fresnel * 0.6);
}
