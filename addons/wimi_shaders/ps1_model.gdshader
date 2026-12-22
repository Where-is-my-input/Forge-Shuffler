shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled, fog_disabled;

// A model as a 1990s console drew it, for a scene rendered very small (a
// SubViewport of 384x216 or so, blown up without smoothing): corners that jump
// to the nearest big pixel, textures that bend because they are stretched flat
// across each triangle, light painted into the corners, and fog worked out at
// the corners too. Put ps1_picture.gdshader on the blown-up picture for the
// colours and the dots.
//
// Every effect has a strength, and 0 turns it off.
//
// The light is painted into the mesh: COLOR is the still light, and UV2 how much
// of two lamps reaches the corner (x the first, y the second), so a script can
// make them flicker by changing lamp_a and lamp_b alone. A mesh without vertex
// colours is fully lit; one without UV2 gets no lamp.
//
// A flat figure cut out of a picture (a quad): alpha_cut takes the edge,
// soft_alpha turns what is half see-through into dots, lamp_rim lights its left
// edge with lamp_a and its right edge with lamp_b, flash paints it over, and
// vanish makes it go away in dots.

group_uniforms picture;
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
// Under 0 the texture is sharper than its size on the picture asks for, down to a sparkle:
// the console had no smaller copies of a texture for what is far away.
uniform float mip_bias : hint_range(-4.0, 4.0) = 0.0;

group_uniforms console;
// How far a corner goes to the nearest step, and how many pixels a step is.
uniform float wobble : hint_range(0.0, 1.0) = 1.0;
uniform float wobble_pixels : hint_range(0.25, 8.0) = 1.0;
// How much the texture bends.
uniform float affine : hint_range(0.0, 1.0) = 1.0;

group_uniforms light;
// How much of the painted light is used: 0 shows the texture as it is.
uniform float light_strength : hint_range(0.0, 1.0) = 1.0;
// The colour of the still light, and of each lamp. Linear, and may go over 1.
uniform vec3 light_color = vec3(1.0);
uniform vec3 lamp_a = vec3(0.0);
uniform vec3 lamp_b = vec3(0.0);
// What a lamp leaves on a surface whatever its colour, of its light: black cloth has nothing
// to multiply, and without this it stays a hole in the picture right beside a fire.
uniform float lamp_sheen : hint_range(0.0, 1.0) = 0.0;

group_uniforms fog;
uniform vec4 fog_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// How thick it gets, from fog_near on, all of it at fog_far (metres from the camera).
uniform float fog_strength : hint_range(0.0, 1.0) = 1.0;
uniform float fog_near = 5.0;
uniform float fog_far = 20.0;

group_uniforms cut_out;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
uniform float soft_alpha : hint_range(0.0, 1.0) = 0.0;
// The lamps on its edges. It fades where the picture is pale already, where it would
// only be loose bright dots.
uniform float lamp_rim : hint_range(0.0, 1.0) = 0.0;
// The rim's width, in the texture's own pixels.
uniform float rim_texels = 2.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float vanish : hint_range(0.0, 1.0) = 0.0;

const float DOTS[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

// The texture's place times its distance, and that distance: dividing one by the
// other in fragment() undoes the correction the graphics card makes.
varying vec3 bent_uv;
varying vec3 shade;
varying vec3 sheen;
varying float haze;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (clip.w > 0.01) {
		vec2 steps = VIEWPORT_SIZE * 0.5 / wobble_pixels;
		vec2 at = clip.xy / clip.w;
		clip.xy = mix(at, round(at * steps) / steps, wobble) * clip.w;
	}
	POSITION = clip;
	float away = mix(1.0, max(clip.w, 0.05), affine);
	bent_uv = vec3((UV * uv_scale + uv_offset) * away, away);
	vec3 lamps = UV2.x * lamp_a + UV2.y * lamp_b;
	shade = mix(vec3(1.0), COLOR.rgb * light_color + lamps, light_strength);
	sheen = lamps * lamp_sheen * light_strength;
	float depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	haze = clamp((depth - fog_near) / max(fog_far - fog_near, 0.001), 0.0, 1.0) * fog_strength;
}

void fragment() {
	vec2 uv = bent_uv.xy / bent_uv.z;
	vec4 texel = texture(albedo_texture, uv, mip_bias) * albedo_color;
	ivec2 dot_at = ivec2(FRAGCOORD.xy) & ivec2(3);
	float dots = (DOTS[dot_at.y * 4 + dot_at.x] + 0.5) / 16.0;
	// The dots thin out from the cut down: what is over it is solid.
	if (texel.a < mix(alpha_cut, dots * alpha_cut, soft_alpha) || vanish > dots) {
		discard;
	}
	vec3 lit = texel.rgb * shade + sheen;
	if (lamp_rim > 0.0) {
		vec2 reach = vec2(rim_texels / float(textureSize(albedo_texture, 0).x), 0.0);
		float left = step(texture(albedo_texture, uv - reach).a, alpha_cut);
		float right = step(texture(albedo_texture, uv + reach).a, alpha_cut);
		float pale = smoothstep(0.12, 0.45, dot(texel.rgb, vec3(0.2126, 0.7152, 0.0722)));
		lit += (lamp_a * left + lamp_b * right) * lamp_rim * (1.0 - pale) * (texel.rgb + vec3(0.03));
	}
	lit = mix(lit, fog_color.rgb, haze);
	ALBEDO = mix(lit, flash_color.rgb, flash);
}
