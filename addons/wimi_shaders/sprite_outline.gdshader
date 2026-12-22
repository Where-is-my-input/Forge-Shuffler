shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;

// A cut-out picture with an outline round her (sprite_outline.gdshaderinc),
// ready for a Sprite3D's material_override: set albedo_texture to the
// sprite's texture and outline_pixel_size to its pixel_size (and the sprite's
// extra_cull_margin to outline_pad * pixel_size). Unshaded, both faces; with
// `billboard` on it faces the camera whole, keeping the node's scale (leave
// the Sprite3D's own billboard off or on, the shader decides). The sprite's
// modulate tints the picture, not the outline; its alpha fades both.

#include "sprite_outline.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
// Faces the camera, like BaseMaterial3D's billboard (keeping the scale).
uniform bool billboard = true;
// Shifts the picture's mip level (negative: sharper when drawn small).
uniform float mip_bias = 0.0;

void vertex() {
	VERTEX.xy += wimi_outline_grow(UV);
	UV = wimi_outline_grow_uv(UV, vec2(textureSize(albedo_texture, 0)));
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
				vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
				vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
				vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
				vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec4 picture = wimi_outline_texel(albedo_texture, UV, mip_bias);
	picture.rgb *= COLOR.rgb;
	vec4 colour = wimi_outline_over(picture, wimi_outline_amount(albedo_texture, UV, fwidth(UV)));
	ALBEDO = colour.rgb;
	ALPHA = colour.a * COLOR.a;
}
