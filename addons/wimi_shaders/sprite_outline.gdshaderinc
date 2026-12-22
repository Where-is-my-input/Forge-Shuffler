// An outline round a cut-out picture (a character drawn on a transparent
// background): her silhouette, smoothed and spread outward by two rings of
// samples, drawn behind her in one colour. For a Sprite3D or a QuadMesh whose
// picture is the whole texture, unflipped. The quad grows by `outline_pad`
// texels on every side, so a picture cropped tight to its texture keeps its
// outline there instead of losing it at the edge. GL Compatibility friendly:
// 32 texture reads a pixel, no screen texture.
//
// Use it from your own spatial shader (sprite_outline.gdshader is a ready
// one), with repeat_disable on the picture's sampler:
//   #include "res://addons/wimi_shaders/sprite_outline.gdshaderinc"
//   void vertex() {
//       VERTEX.xy += wimi_outline_grow(UV);
//       UV = wimi_outline_grow_uv(UV, vec2(textureSize(picture, 0)));
//   }
//   void fragment() {
//       vec4 art = wimi_outline_texel(picture, UV, 0.0);
//       vec4 c = wimi_outline_over(art, wimi_outline_amount(picture, UV, fwidth(UV)));
//       ALBEDO = c.rgb;
//       ALPHA = c.a;
//   }
// Set outline_pixel_size to the sprite's pixel_size, and give the sprite an
// extra_cull_margin of outline_pad * pixel_size.

// The outline's colour; its alpha scales it.
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Its width in the texture's own pixels (texels): it grows and shrinks with
// the picture.
uniform float outline_width : hint_range(0.0, 128.0) = 6.0;
// The thinnest it gets on screen, in screen pixels, however small the
// picture is drawn (0: no floor).
uniform float outline_min_pixels : hint_range(0.0, 16.0) = 0.0;
// How far the quad grows past the texture on every side, in texels: at least
// outline_width, plus room for outline_min_pixels when the picture is drawn
// small. An outline reaching further is cut at the grown edge.
uniform float outline_pad : hint_range(0.0, 512.0) = 8.0;
// One texel's size in the quad's own units: the Sprite3D's pixel_size.
uniform float outline_pixel_size = 0.01;
// How opaque the picture must be to count as her: fainter wisps (stray hair,
// a soft halo) get no outline of their own, so its edge stays clean.
uniform float outline_threshold : hint_range(0.0, 1.0) = 0.5;
// How much her silhouette is smoothed before it is spread, in mip levels
// (each halves the detail): thin strands melt into her shape instead of
// spiking the outline. Needs mipmaps on the texture; 0 follows every strand.
uniform float outline_smoothing : hint_range(0.0, 4.0) = 1.5;

// The quad's corner this vertex is (x and y from -1 to 1), from its UV: (0, 0)
// is the picture's top left, on the quad's -x, +y.
vec2 wimi_outline_corner(vec2 uv) {
	return vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
}

// How far this vertex moves out in the quad's plane: add it to VERTEX.xy.
vec2 wimi_outline_grow(vec2 uv) {
	return wimi_outline_corner(uv) * outline_pad * outline_pixel_size;
}

// The vertex's UV on the grown quad (past 0..1 on the new rim).
vec2 wimi_outline_grow_uv(vec2 uv, vec2 texture_size) {
	vec2 corner = wimi_outline_corner(uv);
	return uv + vec2(corner.x, -corner.y) * outline_pad / max(texture_size, vec2(1.0));
}

// The picture at `uv`, clear on the grown rim past its edges. `bias` shifts
// the mip level (negative: sharper).
vec4 wimi_outline_texel(sampler2D picture, vec2 uv, float bias) {
	vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return texture(picture, uv, bias) * (inside.x * inside.y);
}

// How much outline this pixel has (0..1, times outline_color's alpha): 1
// within the outline's width of her smoothed silhouette, blended over about
// a pixel at its edge. `uv_per_pixel` is fwidth(UV), for outline_min_pixels.
float wimi_outline_amount(sampler2D picture, vec2 uv, vec2 uv_per_pixel) {
	if (outline_width <= 0.0 && outline_min_pixels <= 0.0) {
		return 0.0;
	}
	vec2 size = max(vec2(textureSize(picture, 0)), vec2(1.0));
	vec2 radius = max(vec2(outline_width) / size, uv_per_pixel * outline_min_pixels);
	float most = 0.0;
	// Two rings, the inner one turned half a step, so small shapes and gaps
	// are caught too.
	for (int i = 0; i < 16; i++) {
		float angle = float(i) * 0.392699082;
		vec2 outer = vec2(cos(angle), sin(angle)) * radius;
		vec2 inner = vec2(cos(angle + 0.196349541), sin(angle + 0.196349541)) * radius * 0.5;
		most = max(most, wimi_outline_texel(picture, uv + outer, outline_smoothing).a);
		most = max(most, wimi_outline_texel(picture, uv + inner, outline_smoothing).a);
	}
	// Crisp: in or out at the threshold, blended over about a pixel only
	// where the smoothed silhouette crosses it, so no faint haze is left.
	float blend = max(fwidth(most), 0.01);
	float amount = smoothstep(outline_threshold - blend, outline_threshold + blend, most);
	return amount * outline_color.a;
}

// `picture` (straight alpha) drawn over an outline of `amount`.
vec4 wimi_outline_over(vec4 picture, float amount) {
	float behind = amount * (1.0 - picture.a);
	float alpha = picture.a + behind;
	vec3 rgb = (picture.rgb * picture.a + outline_color.rgb * behind) / max(alpha, 0.00001);
	return vec4(rgb, alpha);
}
