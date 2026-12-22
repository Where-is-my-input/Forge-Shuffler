# wimi_shaders

Self-contained, uniform-driven shaders (all noise is procedural, no
textures), plus a few small helper nodes. Every shader below renders on
**GL Compatibility** (checked windowed in the demos, and sprite_outline and the
ps1 pair by their tests' pixel checks). Includes use relative paths, so the folder can live
anywhere.

Demos: `demo/screen_effects.tscn` (the canvas_item overlays side by side),
`demo/space.tscn` (sky, sun, atmosphere), `demo/surfaces.tscn` (grid, sea,
inflatable, distance fade), `demo/weather.tscn` (lamps, rain, snow, rain
glass, hit bursts), `demo/ps1_look.tscn` (a room as a 1990s console drew it).

## Screen overlays (canvas_item, on a ColorRect over the view)

| Shader | What | Main uniforms |
| --- | --- | --- |
| `underwater.gdshader` | Tint toward deep water, wave wobble, red/green absorbed first, caustic shimmer, vignette | `strength` (0..1 fade), `tint`, `wobble`, `murk`, `absorption`, `caustic_color`, `vignette` |
| `acid_vision.gdshader` | Wavy warp, chromatic split, pulsing hue rotation, afterimage | `intensity`, `age` or `use_time`, `warp`, `split`, `afterimage_band` (SCREEN_UV y range, default full screen) |
| `black_hole_lens.gdshader` | Swirling gravitational lens with black core and photon ring | `centre` (SCREEN_UV), `radius` / `core_radius` / `ring_width` / `split` in screen heights, `age`, `onset` (ramp seconds), `envelope`, `band` |
| `black_hole.gdshader` | The disc for the lens: core, rim, accretion disc, spiral arms | `age` or `use_time`, `active`, colours, radii |
| `rain_lens.gdshader` | Rain drops beading on the camera lens, streaking with speed | `rain_amount`, `now` (seconds), `flow_dir`, `speed`, `drop_size`, `distortion_min/max` |
| `scope_vignette.gdshader` | Round eyepiece darkening (samples nothing) | `inner_radius`, `outer_radius`, `vignette_color`, `aspect` (rect width/height) |
| `hurt_edge.gdshader` | The view's edges turning red, soft, the middle clear (samples nothing) | `strength`, `tint`, `inner`, `outer` |

`WimiFadingOverlay` (ColorRect): full-rect, mouse-ignoring overlay for any of
these. Set `shader`, then `active = true/false`; it eases the uniform named
`strength_parameter` (`strength`) at `fade_speed` (4/s) and hides itself at 0.
`snap_to(value)` jumps. `flash(peak, rise, fade)` goes up once and back: a hit, stronger
the more it took; one on top of another only goes up from where it is. `is_flashing()`.

```gdscript
var water := WimiFadingOverlay.new()
water.shader = preload("res://addons/wimi_shaders/underwater.gdshader")
hud.add_child(water)
water.active = camera.global_position.y < sea_level

var hurt := WimiFadingOverlay.new()
hurt.shader = preload("res://addons/wimi_shaders/hurt_edge.gdshader")
hud.add_child(hurt)
hurt.flash(lerpf(0.25, 0.65, float(damage) / max_hp))
```

## Sky and space (spatial / sky)

- `star_field.gdshader` (sky): ~200 fixed stars on a spherical grid, cores,
  halos, spikes, twinkle, a few tinted ones. `grid_cols`, `grid_rows`,
  `star_probability`, sizes, `twinkle_*`, `spike_*`, `intensity`, `tint_a..d`.
  Optional supernovae: `supernova_period` > 0 (one star per period, chosen by
  hash so all clients agree), driven by your own `clock`.
- `sun_surface.gdshader`: churning plasma for a sphere, fresnel limb, washes
  out to `core_color` between `blowout_near` and `blowout_far` (view distance;
  scale them with the radius, e.g. 8x and 37x).
- `sun_glare.gdshader`: camera-facing QuadMesh at the sun's centre, additive
  halo + tapering needles. Make the quad `2 * radius / disc_radius` wide.
  Shares `blowout_near/far` with the surface; `near_presence` is how much
  glare shows up close.
- `atmosphere.gdshader`: analytic single-scattering air (Rayleigh + Mie, 16
  samples) on a sphere at least `atmosphere_radius` big, centred on the planet.
  Only sunlit air glows or veils, so nights stay clear. `sun_position`,
  `sun_radius`, `planet_radius`, `atmosphere_radius`, `scale_height`,
  `rayleigh`, `mie`, `mie_anisotropy`, `sun_intensity`, `max_opacity`,
  `opacity_density`, `sun_clearing(_reach)`.
- `atmosphere_eclipse.gdshader`: the same plus moon shadows on the air. Feed
  `eclipse_sun_position`, `eclipse_sun_radius` and `eclipse_occluders[4]`
  (xyz centre, w radius; a PackedVector4Array) every frame.
- `eclipse.gdshaderinc`: `eclipse_sunlight(world_point)` (0..1 of the sun's
  disc visible past the occluders) and `eclipse_light(...)` (Godot's
  Lambert + GGX with the sun eclipsed) for your own surface shaders.
- `atmosphere.gdshaderinc`: the shared body of both atmosphere shaders.
  Include it from your own shader for a variant: define
  `WIMI_ATMOSPHERE_ECLIPSE` first for the eclipses, and
  `WIMI_ATMOSPHERE_DECK` for a world wrapped whole in cloud (below). The
  include declares the `render_mode`, so your shader is just
  `shader_type spatial;`, the defines and the `#include`.
- **Cloud deck** (`WIMI_ATMOSPHERE_DECK`): the sky of a planet under an
  unbroken deck of cloud that your own shader draws between
  `deck_base_radius` and `deck_top_radius` (world units), solid up to
  `deck_solid` of the way from its bases to its tops (the deck's floor) and
  thickening in from its bases over `deck_ramp` of that height. From above,
  the sky covers the whole deck down to its floor (the shell does its own
  depth test, so the ground under the cloud never shows as a disc inside the
  disc); under it the sky stops at the bases, and the air in and under the
  deck gets only `deck_air_light` of the sunlight, thrown every way: no glow
  round a sun nobody can see. Inside the solid part there is no sky at all.
  Draw at least an opaque sphere at the floor radius
  (`deck_base_radius + deck_solid * (deck_top_radius - deck_base_radius)`).
  Zero radii (the defaults) are no deck. The same material can swap between
  the plain shader and a decked one and keep its uniforms.

```gdshader
shader_type spatial;
#define WIMI_ATMOSPHERE_ECLIPSE
#define WIMI_ATMOSPHERE_DECK
#include "res://addons/wimi_shaders/atmosphere.gdshaderinc"
```

## World surfaces (spatial)

- `grid_surface.gdshader`: world-space emissive grid on whichever plane a
  face points along, optional diagonal hazard stripes. `cell_size`,
  `line_width`, `line_color`, `base_color`, `emission_strength`, `stripe_mix`
  (1 = stripes), `stripe_color`, `stripe_width`, `stripe_emission`.
- `sea_water.gdshader`: low-poly sea coloured by the depth of water over the
  ground behind it (depth texture), breathing foam at the shore, two swell
  trains, murky underside. Colours, `shallow_depth`, `deep_depth`,
  `clear_depth`, `edge_alpha`, `deep_alpha`, `foam_depth`, `foam_alpha`,
  `swell_slope`, `swell_length_a/b`, `roughness`, `under_color/alpha`. Give
  its material a low `render_priority`.
- `inflatable.gdshader` + `inflatable_overlay.gdshader` (shared
  `inflatable.gdshaderinc`): a bouncy-castle floor (subdivided PlaneMesh)
  with chamber ridges, dented by up to 8 `loads` (xyz + depth in w, a
  PackedVector4Array), and walls (`wall = true`) that bulge where a load
  comes within `wall_reach` of a side of the `arena_center` +-
  `arena_half_size` rectangle. Floor shape: `rest_height`, `chamber_height`,
  `chamber_spacing`, `dent_sharpness`, `max_dent`. The overlay (markings,
  `disk` circles) rides the same surface at `surface_offset`; give it the
  same loads and floor uniforms.
- `distance_fade.gdshaderinc` + `distance_fade.gdshader`: per-instance dither
  fade by the instance centre's distance from the main camera (shadows fade
  too), `fade` = (in from, in full, out from, out gone) metres; two layers on
  the same stretch cross over without a seam. The ready shader takes
  `albedo_color`, `albedo_texture` (palette textures work well; vertex colours
  through a MultiMesh render black on Compatibility, so `use_vertex_color` is
  off by default) and `roughness`. Define `WIMI_FADE_APPEAR` before including
  for an `appear` instance uniform.

## A 1990s console's look (PS1)

Render a 3D scene small in a SubViewport (384x216 or so) and show its texture
blown up a whole number of times with `texture_filter` = Nearest: that and
these two make the look. Whatever is drawn over it in 2D stays sharp.

- `ps1_model.gdshader` (spatial, unshaded): what stands in the scene. Corners
  jump to the nearest big pixel (`wobble`, `wobble_pixels`), textures bend
  across each triangle (`affine`; use 0 on a flat figure), and fog is worked
  out at the corners (`fog_color`, `fog_strength`, `fog_near`, `fog_far`).
  No Godot light reaches it: the light is painted into the mesh. The vertex
  colour is the still light (times `light_color`), and UV2 how much of two
  lamps reaches the corner (x times `lamp_a`, y times `lamp_b`), so a script
  makes torches flicker by changing two colours. A mesh with neither is fully
  lit; `light_strength` 0 ignores it all.
  `lamp_sheen` is how much of the lamps a surface shows whatever its colour:
  black cloth and hair have nothing to multiply, and a little of it (0.02)
  shows their folds beside a fire. 0, as it comes, is none.
  For a figure cut out of a picture: `alpha_cut`, `soft_alpha` (half
  see-through becomes dots), `lamp_rim` + `rim_texels` (the lamps light its
  left and right edges, except where the picture is pale), `flash_color` +
  `flash` (a hit) and `vanish` (0..1, it goes away in dots).
  `albedo_texture` (give it mipmaps), `albedo_color`, `uv_scale`, `uv_offset`.
  `mip_bias` chooses between the texture's smaller copies: under 0 a sharper one
  than its size on the picture asks for (-0.8 keeps a small face readable; too
  far down it sparkles as it moves), over 0 a softer one.
- `ps1_picture.gdshader` (canvas_item): on the Sprite2D or TextureRect that
  shows the SubViewport. `levels` of each colour (32 = 15-bit colour), with a
  4x4 pattern of dots between them (`dither`), as big as the picture's own
  pixels; `strength` 0 shows the picture as it came.

```gdscript
picture.texture = viewport.get_texture()
picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
picture.scale = Vector2(3.0, 3.0)
picture.material = ps1_picture_material
```

## Effects (spatial)

- `lamp_halo.gdshader`: camera-facing QuadMesh glow round a lamp, additive,
  fog-safe (glow in ALPHA). `glow_color`, `strength`, `intensity` (your
  day/night value; 0 draws nothing), `falloff`.
- `rain_drop.gdshader`: rain streaks for a particle system drawing a thin
  CapsuleMesh: pale, scene-lit, length randomised per particle.
  `distortion_strength`, `brightness`, `opacity`, `tint`,
  `length_scale_min/max`.
- `snow_flake.gdshader`: snow for a particle system drawing a small QuadMesh:
  camera-facing lit flecks that glow with `air_glow` and what is behind them;
  fade with the particle colour's alpha. `opacity`, `flake_color`,
  `air_glow`, `behind_glow`.
- `rain_glass.gdshader`: window glass in the rain (QuadMesh in the pane's
  plane, metres): beads, runners with wet trails, film, snowflakes, and up to
  two wipers that clear it. Drive `now`, `rain_amount`, `snow_amount`,
  `flow_dir`, `streak`, `rain_stopped`, wipers (`wiper_count`,
  `wiper_pivot_a/b`, `wiper_inner/outer`, `wipe_angle_min/max`) and
  `wipe_time[96]` (seconds on `now`'s clock when a blade last crossed each of
  48 bins per wiper). The film blur needs screen-texture mipmaps, which GL
  Compatibility does not make: there it is sharp, the rest is the same.
- `screen_outline.gdshader` with `WimiScreenOutline` (1.7): a thin dark line where one thing stands
  in front of another, on a whole 3D scene at once, whatever its models and materials:
  `world.add_child(WimiScreenOutline.make(color, opacity, priority))`. It reads the depth
  picture, so see-through things have none; `set_look(parameter, value)` for `threshold`, `fade_start`,
  `fade_end` (metres).
- `WimiFxPool` (MultiMeshInstance3D, 1.7): short-lived copies of one mesh in one draw call, for tracers,
  sparks, rings, wrecks: `make(mesh, shader, room, tinted, area)`, `add(place, kind, life, strength,
  seed_of, color)`, `advance(delta)`, `live()`, `clear()`. Its shader reads `INSTANCE_CUSTOM`: x kind, y age 0..1,
  z seed 0..1, w strength (`COLOR` too when tinted). Full, the oldest make way.
- `hit_ring.gdshader`: procedural expanding ring; `progress` (0..1),
  `intensity`, `ring_color`, `inner/outer_softness`, `fill` (faint disc
  inside), `solid` (1 = a plain solid disc whose edge is at `progress`, no ring).
- `sprite_outline.gdshader` (+ `sprite_outline.gdshaderinc`): an outline in
  one colour all round a cut-out picture (a character on a transparent
  background) on a Sprite3D or QuadMesh, so she reads apart from the rest:
  her silhouette, smoothed, spread outward by two rings of samples and drawn
  behind her. The quad grows by `outline_pad` texels on every side, so art
  cropped tight to its texture keeps its outline at the texture's edge.
  Uniforms: `outline_color`, `outline_width` (texels: it scales with the
  picture), `outline_min_pixels` (the thinnest it gets on screen when she is
  drawn small; 0 = no floor), `outline_pad` (texels; at least the widest the
  outline gets), `outline_pixel_size` (the sprite's `pixel_size`),
  `outline_threshold` (how opaque counts as her: fainter wisps get no
  outline; 0.5) and `outline_smoothing` (mip levels of blur before spreading,
  so thin strands don't spike it; 1.5, needs mipmaps). The ready
  shader adds `albedo_texture`, `billboard` (faces the camera whole, keeping
  the node's scale; on by default) and `mip_bias`; it is unshaded and
  two-sided with a depth prepass, and the sprite's modulate tints the picture
  but not the outline (its alpha fades both). The picture must be the whole
  texture, unflipped (no region, frames or flip). For your own art shader,
  include the `.gdshaderinc` instead: its header shows the four calls.

```gdscript
var outline := ShaderMaterial.new()
outline.shader = preload("res://addons/wimi_shaders/sprite_outline.gdshader")
outline.set_shader_parameter("albedo_texture", sprite.texture)
outline.set_shader_parameter("outline_color", Color("ff8a3d"))
outline.set_shader_parameter("outline_width", 12.0)
outline.set_shader_parameter("outline_pad", 16.0)
outline.set_shader_parameter("outline_pixel_size", sprite.pixel_size)
sprite.material_override = outline
sprite.extra_cull_margin = 16.0 * sprite.pixel_size
```

`WimiHitBurst3D` (Node3D): ring + spark burst (CPUParticles3D), scaled by
strength; a miss is a small dull ring. `static spawn(parent, at, strength,
miss = false)`, `play(strength, miss)`, signal `played(strength, miss)` for
sounds. Colours (`low_color`, `high_color`, `miss_color`), `ring_scale`,
`ring_alpha`, `spark_count`, `spark_speed`, `spark_size`, timings,
`soft_sparks` (round dots, or flat squares when off), `solid_disc` (a plain
growing disc instead of a ring, the hit_ring `solid` uniform) and
`free_when_done` are exported.
