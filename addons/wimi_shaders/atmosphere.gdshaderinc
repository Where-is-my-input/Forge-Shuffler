// The analytic atmosphere shared by atmosphere.gdshader and
// atmosphere_eclipse.gdshader (which defines WIMI_ATMOSPHERE_ECLIPSE first).
//
// Sunlight scattered toward the camera by a thin shell of gas round a planet
// (Rayleigh + Mie, single scattering, 16 samples along the view ray, solved
// against the true spheres so tessellation never shows). Put it on a sphere a
// little larger than the planet, centred on it; it is drawn from the inside
// (cull_front) so it works from the ground and from space.
//
// Opacity comes from *sunlit* air only: air in the planet's shadow neither
// glows nor veils, so night skies stay clear and day and night fall out of
// the geometry. All lengths are in units of the shell's thickness, so the
// look is the same for a small planet and a large one.
//
// A world wrapped whole in cloud: define WIMI_ATMOSPHERE_DECK before the
// include (see the deck uniforms below). Without it, nothing of the deck is
// compiled and the air is drawn exactly as before.

#ifdef WIMI_ATMOSPHERE_DECK
// The deck does the depth test itself (see fragment()).
render_mode unshaded, blend_mix, cull_front, depth_draw_never, depth_test_disabled, fog_disabled;
#else
render_mode unshaded, blend_mix, cull_front, depth_draw_never, fog_disabled;
#endif

#ifdef WIMI_ATMOSPHERE_ECLIPSE
#include "eclipse.gdshaderinc"
#endif

// World-space centre of the star lighting this planet, and its radius (used
// only to keep the sky clear over its disc).
uniform vec3 sun_position = vec3(0.0, 0.0, -20000.0);
uniform float sun_radius = 1600.0;
// The planet's ground and the top of its air, in world units. The mesh's
// own radius must be at least atmosphere_radius.
uniform float planet_radius = 600.0;
uniform float atmosphere_radius = 690.0;
// e-folding height of the air as a share of the shell's thickness.
uniform float scale_height : hint_range(0.05, 1.0) = 0.25;
// Scattering per shell thickness at ground density; the blue-heavy ratio is
// why the sky is blue and a low sun orange.
uniform vec3 rayleigh = vec3(0.17, 0.42, 1.1);
uniform float mie : hint_range(0.0, 2.0) = 0.1;
uniform float mie_anisotropy : hint_range(0.0, 0.99) = 0.85;
uniform float sun_intensity : hint_range(0.0, 100.0) = 11.0;
// How much lit air hides what is behind it (below 1 keeps other bodies
// faintly visible through a day sky).
uniform float max_opacity : hint_range(0.0, 1.0) = 0.72;
uniform float opacity_density : hint_range(0.0, 20.0) = 3.0;
// How much of that veil lifts over the sun's own disc, and out to how many
// disc radii it fades back in.
uniform float sun_clearing : hint_range(0.0, 1.0) = 0.9;
uniform float sun_clearing_reach : hint_range(1.0, 10.0) = 2.5;

#ifdef WIMI_ATMOSPHERE_DECK
// An unbroken deck of cloud between two radii (world units) that your own
// cloud shader draws: opaque up to deck_solid of the way from its bases to
// its tops (its "floor"), thickening in from its bases over deck_ramp of
// that height. From above, the sky covers the whole deck: this shell is drawn
// without the depth test and does it by hand, stopping each ray at the floor
// (so the ground under the cloud never shows as a disc inside the disc), and
// the air in front of the deck veils it alike out to the tops' limb. Under
// the deck the sky stops at its bases, and the air in and under it is lit
// only by deck_air_light of the sunlight, thrown every way (no glow round a
// sun nobody can see, and no clearing over it); the floor throws the night
// shadow instead of the ground. Inside the solid part there is no sky at all.
// Draw the floor as at least an opaque sphere at
// deck_base_radius + deck_solid * (deck_top_radius - deck_base_radius).
uniform float deck_base_radius = 0.0;
uniform float deck_top_radius = 0.0;
uniform float deck_air_light = 0.18;
uniform float deck_solid = 0.233;
uniform float deck_ramp = 0.07;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
#endif

varying vec3 world_position;

const int ATMOSPHERE_STEPS = 16;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float thickness = max(atmosphere_radius - planet_radius, 0.0001);
	float rp = planet_radius / thickness;
	float ra = atmosphere_radius / thickness;
	float h_scale = scale_height;

	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 dir = normalize(world_position - cam);
	vec3 oc = (cam - centre) / thickness;

	// Ray against both spheres via the point of closest approach (exact far
	// out in space, where b*b - c would cancel every digit that matters).
	float t_mid = -dot(oc, dir);
	vec3 perp = oc + dir * t_mid;
	float miss2 = dot(perp, perp);
	if (miss2 >= ra * ra) {
		discard;
	}
	float half_chord = sqrt(ra * ra - miss2);
	float t0 = max(t_mid - half_chord, 0.0);
	float t1 = t_mid + half_chord;
	if (miss2 < rp * rp) {
		float t_ground = t_mid - sqrt(rp * rp - miss2);
		if (t_ground > 0.0) {
			t1 = min(t1, t_ground);
		}
	}
#ifdef WIMI_ATMOSPHERE_DECK
	float deck_base = deck_base_radius / thickness;
	float deck_top = deck_top_radius / thickness;
	// The top of the deck's solid part (its floor), and how far into the
	// deck the camera is.
	float deck_floor = deck_base + deck_solid * (deck_top - deck_base);
	float cam_r = length(oc);
	float cam_h = (cam_r - deck_base) / (deck_top - deck_base);
	// Where the deck stops the ray: in at its floor from above it, out at its
	// bases from under them. Past its floor, from above, nothing shows.
	float t_deck = -1.0;
	bool above_deck = cam_r > deck_floor;
	if (above_deck && miss2 < deck_floor * deck_floor) {
		t_deck = t_mid - sqrt(deck_floor * deck_floor - miss2);
	} else if (cam_r < deck_base) {
		t_deck = t_mid + sqrt(max(deck_base * deck_base - miss2, 0.0));
	}
	// The depth test, by hand: what is drawn in front of the far side of the
	// shell hides it, as it does without a deck, except what lies past the
	// deck from above, which the deck hides instead. So from above the deck
	// one sky covers it all, wherever the ground under it is.
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// OpenGL's clip-space depth runs -1..1.
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
#else
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	float t_scene = length(view.xyz / view.w) / thickness;
	// (A flat deck, an opaque sphere, stands right at the floor.)
	bool under_deck = above_deck && t_deck > 0.0 && t_scene >= t_deck - 0.02;
	if (!under_deck && t_scene < length(world_position - cam) / thickness) {
		discard;
	}
	if (t_deck > 0.0) {
		t1 = min(t1, t_deck);
	} else if (above_deck && miss2 < deck_top * deck_top && t_mid > 0.0) {
		// Past the floor but down through the tops: the deck hides the far
		// side of the air, wholly where the ray all but grazes the floor (so
		// the sky meets the stop there without a seam), less the higher it
		// passes, none at the tops' own limb.
		float hidden = (1.0 - smoothstep(deck_floor, deck_top, sqrt(miss2))) * smoothstep(0.0, 0.1, t_mid);
		t1 -= (t1 - t_mid) * hidden;
	}
#endif
	if (t1 <= t0) {
		discard;
	}

	vec3 sun_dir = normalize(sun_position - centre);
	vec3 extinction = rayleigh + vec3(mie * 1.1);
	// Grazing optical depth (Chapman's function at the horizon) caps the
	// sun's path length for air at the terminator.
	float grazing = h_scale * sqrt(PI * rp / (2.0 * h_scale));

	vec3 view_depth = vec3(0.0);
	vec3 scattered = vec3(0.0);
	float lit_air = 0.0;
#ifdef WIMI_ATMOSPHERE_DECK
	// The light the deck lets down into the air under it, which comes from
	// the whole of its underside: thrown every way, with no glow round the sun.
	vec3 diffuse = vec3(0.0);
#endif
	float span = t1 - t0;
	float t_prev = t0;
	for (int i = 0; i < ATMOSPHERE_STEPS; i++) {
		// Quadratic spacing: more samples near the camera.
		float s = float(i + 1) / float(ATMOSPHERE_STEPS);
		float t = t0 + span * s * s;
		float ds = t - t_prev;
		vec3 p = oc + dir * (0.5 * (t + t_prev));
		t_prev = t;

		float r = length(p);
		float density = exp(-max(r - rp, 0.0) / h_scale);
		float mu = dot(p / r, sun_dir);

		// Planet shadow: air past the terminator stays lit while the line to
		// the sun clears the ground (the glow after sunset).
		float shadow = 1.0;
		if (mu < 0.0) {
			float clearance = r * sqrt(max(1.0 - mu * mu, 0.0));
#ifdef WIMI_ATMOSPHERE_DECK
			// The deck's solid part throws its shadow as the ground does, a
			// little wider: the air over its night side is dark.
			shadow = smoothstep(deck_floor - 0.05, deck_floor + 0.2, clearance);
#else
			shadow = smoothstep(rp - 0.05, rp + 0.2, clearance);
#endif
		}
#ifdef WIMI_ATMOSPHERE_ECLIPSE
		shadow *= eclipse_sunlight(centre + p * thickness);
#endif

		vec3 sun_depth = extinction * density * min(h_scale / max(mu, 0.0001), grazing);
		vec3 sun_through = exp(-sun_depth);

#ifdef WIMI_ATMOSPHERE_DECK
		// In and under the deck the sun's beam fades out (from the tops to
		// the bases) and what the deck lets down takes its place.
		float clear = smoothstep(0.0, 1.0, (r - deck_base) / (deck_top - deck_base));
		float let_down = shadow * deck_air_light * (1.0 - clear);
		shadow *= clear;
		diffuse += density * ds * let_down * sun_through * exp(-view_depth - extinction * density * ds * 0.5);
		lit_air += density * ds * let_down * dot(sun_through, vec3(1.0 / 3.0));
#endif

		view_depth += extinction * density * ds * 0.5;
		scattered += density * ds * shadow * sun_through * exp(-view_depth);
		view_depth += extinction * density * ds * 0.5;

		lit_air += density * ds * shadow * dot(sun_through, vec3(1.0 / 3.0));
	}

	vec3 to_sun = sun_position - cam;
	float sun_distance = length(to_sun);
	float cos_sun = dot(dir, to_sun / sun_distance);
	float phase_rayleigh = 0.0596831 * (1.0 + cos_sun * cos_sun);
	float g = mie_anisotropy;
	float phase_mie = 0.0795775 * (1.0 - g * g) / pow(max(1.0 + g * g - 2.0 * g * cos_sun, 0.0001), 1.5);
	vec3 light = sun_intensity * scattered * (rayleigh * phase_rayleigh + vec3(mie * phase_mie));
	float clearing = sun_clearing;
#ifdef WIMI_ATMOSPHERE_DECK
	light += sun_intensity * diffuse * (rayleigh + vec3(mie)) * 0.0795775;
	// Under the deck there is no sun to keep the sky clear over.
	clearing *= smoothstep(0.0, 1.0, cam_h);
#endif

	float opacity = max_opacity * (1.0 - exp(-lit_air * opacity_density));
	float sun_angle = acos(clamp(cos_sun, -1.0, 1.0));
	float disc_angle = asin(clamp(sun_radius / sun_distance, 0.0, 1.0));
	opacity *= 1.0 - clearing * (1.0 - smoothstep(disc_angle, disc_angle * sun_clearing_reach, sun_angle));
#ifdef WIMI_ATMOSPHERE_DECK
	// Inside the deck's solid part the cloud is all there is to see, a few
	// metres off: no sky over it. It fades out as the camera climbs into the
	// bases and back in as it comes out over the solid part.
	float in_cloud = smoothstep(0.0, deck_ramp, cam_h) * (1.0 - smoothstep(deck_solid, deck_solid + 0.15, cam_h));
	light *= 1.0 - in_cloud;
	opacity *= 1.0 - in_cloud;
#endif

	if (opacity < 0.001 && dot(light, vec3(1.0)) < 0.001) {
		discard;
	}
	// blend_mix writes ALBEDO * ALPHA + behind * (1 - ALPHA); dividing by the
	// opacity makes that `light + behind * (1 - ALPHA)`.
	ALPHA = max(opacity, 0.001);
	ALBEDO = min(light / ALPHA, vec3(64.0));
}
