# wimi_camera

Reusable cameras for 2D and 3D games. No autoloads, no input actions you have
to define first, no game state: every class takes what it frames as exports,
nodes or plain points.

| Class | Extends | What it does |
| --- | --- | --- |
| `WimiGroupCamera2D` | Camera2D | One shared camera framing every Node2D in a group |
| `WimiCameraLimits` | RefCounted (static) | Camera2D limits fitted, tweened or glided room to room to a rectangle or a TileMapLayer's used cells |
| `WimiFlyCamera` | Camera3D | Debug free-flight camera, actions auto-registered |
| `WimiFramingCamera3D` | Camera3D | Action camera keeping world points inside a HUD-safe rect |
| `WimiOrbitCamera` | Camera3D | RTS overview / follow / pan / zoom / orbit, height-field ground picking |
| `WimiChaseCamera` | Camera3D | Third-person chase camera with orbit, zoom, recentre, anti-clip |
| `WimiCameraShake` | Node | Decaying shake and FOV punch for Camera3D or Camera2D |

Demos: `demo/group_camera_2d.tscn` (group camera, limits, 2D shake) and
`demo/cameras_3d.tscn` (keys 1-4 switch orbit / framing / chase / fly).

## WimiGroupCamera2D

Centres on the middle of the group's bounding box and zooms so all of it fits
with `margin` pixels around it. Smoothing is `1 - e^(-rate * delta)`, so it is
the same at any frame rate. The first frame (and the first after `snap()`)
jumps straight there. Remember that Camera2D zoom > 1 magnifies: `min_zoom`
is the farthest out.

- Exports: `group` (`&"players"`), `margin` (150), `min_zoom` (0.5),
  `max_zoom` (1.4), `follow_speed` (6), `zoom_speed` (4), `above_fraction`
  (2/3 of the screen above the group, kept as a screen share at any zoom),
  `auto_update` (frame the group every physics frame), `make_current_on_ready`.
- `frame_points(positions: Array[Vector2], delta) -> bool`: frame any points
  yourself (turn `auto_update` off).
- `member_positions()`, `zoom_for(box_size, viewport_size)`, `snap()`,
  `static smoothing_weight(rate, delta)`.

## WimiCameraLimits

```gdscript
WimiCameraLimits.tween_to_layer($Camera2D, $Room/Ground, 2.0)   # returns the Tween
WimiCameraLimits.apply($Camera2D, WimiCameraLimits.layer_rect($Ground))
WimiCameraLimits.glide_to($Camera2D, next_room_rect, 2.0)       # room to room
```

- `layer_rect(layer) -> Rect2`: used cells in global pixels (position and
  scale of the layer applied).
- `apply(camera, rect)`, `tween_to(camera, rect, duration = 2.0, from_view = true)`,
  `tween_to_layer(camera, layer, duration, from_view)`, `visible_rect(camera)`,
  `limits_rect(camera)`, `has_unset_limit(camera)`.
- **One tween per camera.** A new `tween_to`/`glide_to`, `apply` or
  `stop(camera)` stops the camera's running limits tween
  (`running_tween(camera)`), so an older, longer one never pulls the limits
  back once a newer one ends.
- `from_view`: a limit that is not holding the camera back yet and must close
  in past the edge of the screen first moves to that edge, so the bounds close
  in smoothly instead of snapping at the very end of the tween. A limit that
  moves out starts where it is, so it never holds the camera back meanwhile.
  A limit still unset (the default ±10000000) is set at once when its end is
  off screen, else starts at the screen's edge. The part of a limit's way
  beyond the screen's edge (it changes nothing shown) happens at once: a
  limit closing in jumps to the screen's edge, and one moving out that is
  not holding the camera goes straight to its end. The screen is read each
  step, so a camera moving meanwhile is never pushed.
- `tween_to` and `glide_to` return null, with the limits set at once, when
  `duration` <= 0 or no limit has anywhere to go (1.0.x returned a Tween
  then too).
- `glide_to(camera, rect, duration = 2.0, from_view = true)`: a room-to-room
  glide that never shows past the two rooms (the current limits and `rect`)
  where they let it. When they share a band the view fits in (side by side, or
  one above the other) and touch or overlap along it, the limits narrow to the
  band, slide across along it, then widen into `rect`; otherwise they go
  straight there. Each leg takes a share of `duration` by how far its limits
  move where they show, so the time goes to the edges the player can see.
  `glide_legs(from, to, view_size)` gives those legs.
- `clamp_offset(camera, offset)`: `offset` (a screen shake's) cut so the
  camera shows nothing past its limits with it. Camera2D moves the view by
  its offset after the limits, so at a wall a raw offset shows past it.
- `fit_view(rect, view_size)`: a room smaller than the view, grown around its
  centre, so the camera shows as much past each side (Camera2D alone keeps
  the left and top edges).
- The returned Tween is bound to the camera, so it stops whenever the camera
  can't process (a paused tree). Call `set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)`
  on it to step it with the physics ticks, or `pause()` it and step it yourself
  with `custom_step(delta)` (a debugger's frame advance then moves it too). A paused
  tween is not running, so `running_tween(camera)` doesn't report one stepped by hand:
  keep the returned Tween and ask it (`is_valid()`) instead. A new tween, `apply` or
  `stop` still stops it.

## WimiFlyCamera

Hold `look_button` (left mouse) to look; the mouse is captured only while it
is held. Move with the fly actions; horizontal movement follows the view, up
and down stay world-vertical. Only acts while `current`.

- Exports: `speed` (14), `fast_multiplier` (4), `mouse_sensitivity`,
  `max_pitch_deg` (89), `look_button`, action names `action_forward/back/left/
  right/up/down/fast` (default `wimi_fly_*`), `register_actions` (true).
- With `register_actions`, any missing action is added to the InputMap on
  `_ready` with a default physical key: W S A D, Space, Ctrl, Shift.
- A game with its own fly actions in project.godot sets the names and turns
  `register_actions` off, in the scene or in a subclass's `_init()` (UnsTRUCK's
  `FlyCamera` does, for its `fly_*` actions).
- `look(relative)`, `fly(delta)`, `release_mouse()`, `add_default_actions()`.

## WimiFramingCamera3D

Each frame the game passes an aim point and the points that must stay visible;
the camera pans and zooms (ortho `size`, or distance for a perspective camera,
solved per point) so they stay inside the safe rect, keeping the orientation it
had on entering the tree.

```gdscript
var lead := camera.lead(ball.position, ball_velocity)          # capped lookahead
var aim := player.position.lerp(lead, 0.45)
camera.frame(aim, PackedVector3Array([player.position, player.position + Vector3.UP * 2.5, ball.position, lead]), delta)
camera.cut()     # snap on the next frame (respawn, replay, player switch)
camera.fixed = true   # comfort view: back to the rest pose, frame() ignored
```

- Exports: `min_size` (22, closest framing as visible height at the focus),
  `max_size` (0 = unlimited), `follow_rate` (5.5), `zoom_rate` (3),
  `fit_margin` (1.02), `lookahead_seconds` (0.18), `max_lookahead` (2.5),
  `focus_bounds` (AABB the aim is clamped to; zero size = none),
  `bias_to_safe_center`, `fixed`, and the safe area: `safe_left/right/top/
  bottom` in pixels, each at most `safe_max_share` (0.3) of the screen.
- `safe_rect_provider: Callable(viewport_size) -> Rect2` overrides the margins.
- Visibility wins over zoom easing (up to `max_size`) unless `edge_push` is on.
  Pass `delta = 0` while paused to hold the framing.
- Easing options, all off by default (since 1.2.0; without them it frames as before):
  - `pan_time`, `rise_time`, `zoom_out_time`, `zoom_in_time` (seconds): a critically
    damped spring each, for across, up and down (and depth), zooming out and zooming
    in, in place of `follow_rate` / `zoom_rate`. 0 keeps the rate.
  - `dead_zone` (Vector2, world units at `min_size`, growing with the zoom): how far
    the aim may wander before the view follows.
  - `edge_push` with `edge_margin`: a point closer than `edge_margin` to the safe
    rect's edge pushes the view along, `edge_push` world units a call at most, instead
    of zooming out at once. Points too far apart to fit wait for the zoom, so size
    the framing for them.
  - `upright`: these work along the world's up instead of the view's, for a side view
    with a slight pitch on an upright playfield.
- `ease_to(aim, wanted_size, points, delta, snap = false)`: the easing half of
  `frame()`, for a subclass that works out its own aim and size (felled's team camera
  adds the ground under each climber and more room above). Only `max_size` holds them.
- `frame(target, points, delta, snap = false)`, `cut()`, `lead(point, velocity)`,
  `safe_rect(viewport_size)`, `fit_size(center, points, viewport_size, safe)`,
  `capture_rest(rest_focus = Vector3.ZERO)`; read `focus` and `framing_size`.
- Assumes `keep_aspect` KEEP_HEIGHT or KEEP_WIDTH and no roll.

## WimiOrbitCamera

Orthographic camera orbiting a focus on the ground of `area` (a Rect2 in x/z).

- `show_overview()`, `follow(node)`, `pan_to(point)`, `pan(direction, delta)`,
  `zoom_by(amount)`, `rotate_by(relative)`, `fit_overview()`, `place()`.
- `ground_at(screen_point) -> Vector2` (x, z; `Vector2(INF, INF)` when the ray
  is parallel to the ground) and `ground_point(screen_point) -> Vector3`.
  With `height_at` (`func(point: Vector2) -> float`) set, the pick ray is
  marched through `ground_min_height..ground_max_height` in `march_step`
  steps and the first crossing refined by `refine_steps` bisections; without
  it the ground is y = 0. The pick goes through Camera3D's projection: in a
  project with physics interpolation on, that is the view last drawn, so a
  pick right after `place()` sees the view before it.
- Input (only while current): pan actions `action_pan_left/right/up/down`
  (default `ui_*` arrows; ignored while a LineEdit/TextEdit has focus),
  `orbit_button` (middle mouse) drag orbits, mouse wheel zooms by
  `wheel_zoom_step`.
- Other exports: `distance` (27.2), `play_size` (18), `min_size` (8),
  `max_size` (40), `pan_size_cap` (24), `overview_margin` (1.28),
  `yaw_degrees`, `pitch_degrees` (50) within `min/max_pitch_deg` (35..75),
  `orbit_sensitivity`, `follow_rate` (8), `pan_speed` (0.85 screens/s).

## WimiChaseCamera

Follows `target` from behind (`distance`, `height`, `look_ahead`) with
exponential smoothing (`position_smoothing`, `rotation_smoothing` in seconds),
pulling back with speed for a RigidBody3D / CharacterBody3D target.

- Orbit: hold `orbit_button` (left) or turn on `mouse_look`; right stick with
  `pad_look`. `invert_look` turns up and down around for both. The orbit is relative to the target and is kept until
  `reset_view()` (middle mouse or `action_reset`) eases it back; with
  `recenter_when_idle` it returns after `recenter_delay` seconds of no input.
- Zoom: mouse wheel, `zoom_by(factor)` within `min_zoom..max_zoom`.
- Anti-clip: set `world_collision_mask` and a ray from `clip_pivot_height`
  above the target keeps the camera `clip_margin` in front of walls and ground.
- `snap()`, `follow(delta)`, `set_orbit(yaw, pitch)`, `get_orbit()`,
  `orbit_by(relative)`, `release_mouse()`.

## WimiCameraShake

Add it anywhere in the scene; with no `camera` it uses the viewport's current
3D (else 2D) camera.

- `shake(strength = 1)`: jitter `h_offset/v_offset` (3D, up to `max_offset_3d`
  0.14) or `offset` (2D, added on top, up to `max_offset_2d` 12 px), losing
  `decay` (2) strength per second.
- `punch(strength = 1)`: shake plus a Camera3D FOV kick of `fov_punch_degrees`
  (8) in `fov_in_time`, eased back over `fov_out_time`; repeat punches within
  `fov_cooldown` only shake.
- `strength_scale` (0..1) multiplies everything: wire it to a comfort setting
  (`WimiComfortOptions.shake` in wimi_accessibility).
- With the clock stopped (`Engine.time_scale` 0) the camera is at rest, at no
  offset, and the rest of the shake goes on when the clock does. At rest rather
  than frozen at the last offset: behind a pause menu that would leave the view
  crooked, in 2D perhaps with a strip past the scene's edge. An FOV kick waits
  where it is. To drop the shake instead, call `stop()` as the game pauses. With
  `get_tree().paused` the node isn't processed at all, so there call `stop()`,
  or the view stays at the last offset.
- `stop()`, `set_seed(value)`, `trauma`.
