shader_type canvas_item;

// The last step of a 1990s console's picture: few levels of each colour, and a
// 4x4 pattern of dots that hides the steps between them. Put it on whatever shows
// a small picture blown up (a Sprite2D or a TextureRect with a SubViewport's
// texture and texture_filter = Nearest): the dots are the picture's own pixels,
// whatever size it is shown at.
//
// dither 0 leaves the bands bare, and strength 0 the picture as it came.

// Levels of red, green and blue each: 32 is 15-bit colour.
uniform float levels : hint_range(2.0, 256.0) = 32.0;
uniform float dither : hint_range(0.0, 1.0) = 1.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

const float DOTS[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	ivec2 at = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	vec4 seen = textureLod(TEXTURE, (vec2(at) + 0.5) * TEXTURE_PIXEL_SIZE, 0.0);
	ivec2 dot_at = at & ivec2(3);
	float dots = (DOTS[dot_at.y * 4 + dot_at.x] + 0.5) / 16.0 - 0.5;
	vec3 stepped = floor(seen.rgb * (levels - 1.0) + 0.5 + dots * dither) / (levels - 1.0);
	COLOR = vec4(mix(seen.rgb, clamp(stepped, 0.0, 1.0), strength), seen.a) * tint;
}
