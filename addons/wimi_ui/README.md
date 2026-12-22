# wimi_ui: controller-first UI kit

Menus and HUD pieces that work the same with a keyboard, a mouse and a
gamepad: settings rows that change with Left / Right, focus that always goes
where the eye expects, one Back for Esc, a pad's B and Android's Back, text
that shrinks to fit long translations, and a theme built in code from a few
colours, upright and rounded or slanted with cut corners. No fonts, images or
third-party code are shipped: icons are drawn from SVG strings, switches pixel
by pixel, CJK text uses the system's fonts (or fonts the game bundles).

Demos: `demo/ui_demo.tscn` (rows, focus, keypad and its dialog, toasts, cue, formats, a
fitted dialog) and `demo/menu_demo.tscn` (menu stack, footer, confirm, hold
button, icons). Both run without autoloads, from the gallery.

## Setup

- **Gamepad Accept / Back.** Godot 4.8 maps no joypad button to `ui_accept`
  or `ui_cancel`. Map them in the project's Input Map, or call
  `WimiFocus.ensure_pad_actions()` once at boot (A = accept, B = cancel;
  pass `JOY_BUTTON_B, JOY_BUTTON_A` for the Nintendo layout).
- Everything else uses the built-in `ui_*` actions (`ui_up/down/left/right`,
  `ui_accept`, `ui_cancel`, `ui_focus_next/prev`). LB / RB and Start are
  read off the raw joypad button (see `WimiMenuKeys.pad_buttons`).
- **Optional autoloads** (any name; none of the code names them):
  - `SafeArea` → `wimi_safe_area.gd` (insets scenes on phones);
  - `BackNavigation` → `wimi_back_navigation.gd` (and set
    `application/config/quit_on_go_back=false` for Android).
- Theme: `get_tree().root.theme = WimiThemeBuilder.build(palette)` (or set it
  on a menu's root). The widgets read their arrow / title colours from the
  theme type `WimiRow`, so they also look right with the default theme.

## Settings rows

| Class | What it is |
|---|---|
| `WimiCycler` (OptionButton) | `title` left, `‹ value ›` right. Left / Right step enabled items in place (`wrap_around`) and emit `item_selected`; Accept or a click on the value opens the list; a click on ‹ › steps. `step(direction) -> bool`. Title then value shrink to fit. |
| `WimiNumberRow` (SpinBox) | Numbers drawn like a cycler. Left / Right step, Up / Down leave the row, typed digits replace (`max_digits`), Backspace corrects, Accept steps up (`accept_steps`; with it off Accept emits `activated`, to open a keypad, say), clicks on ‹ › step. Never wraps. A `step` with decimals shows as many places ("4.0"; `decimals` sets them by hand, `shown_decimals()` reads them) and "." or "," types the point. Off by default: `big_step_multiplier` (steps moved with Shift held) and `wheel_steps` (the wheel over the row steps it instead of scrolling the list). `drag_steps` off stops a press off the arrows from scrubbing the value when dragged. `row_look` uses the Button box. |
| `WimiToggleRow` (CheckButton) | Right on, Left off, Accept flips; the caption shrinks beside the switch. |
| `WimiFitLabel` (Label) | Shrinks its font (to `min_font_size`) until the translated text fits `fit_size` (x 0 = own width, y 0 = any height). `fitted_size()`. |
| `WimiFitButton` (Button) | Keeps its whole caption visible; `room()` (less `room_margin`), `fitted_size()`. |
| `WimiFontFit` | The shrink-to-fit bookkeeping the above share (`base_size()`, `apply()`, `theme_changed()`, `largest_size()`), for your own controls. A `font_size` override set after the control is in the tree becomes its preferred size, as one set before. |

A game with its own row look keeps it through these (each defaults to the
look above): the cycler's `title_font_size`, `arrow_font_size` and
`title_gap` (room left between the title and ‹ when fitting); both arrow rows'
`left_arrow_offset` (where ‹ starts, left of the value) and
`right_arrow_inset` (where › starts, left of the right edge); the toggle's
`switch_room`; the label's `keep_box` (its size goes back to `fit_size` after
fitting, so a centred line that grew round a long text shrinks back, and so
does one left wide when a larger font, such as a HUD text size, was fitted
down again: a right-aligned line keeps its right edge). A
label's `text_overrun_behavior` set once it is in the tree stays (it is set to
an ellipsis only on ready). A cycler's title is cut short of the ‹, never
drawn over it; a read-only number row keeps its value where it was.

A held stick steps a row once per push; held keys repeat as usual (inside a
`WimiMenuStack` held d-pad / stick directions repeat too).

## Focus and Back

- `WimiFocus` (Node): add under a page. It collects the visible, enabled,
  focusable controls (`collect()`), sets every `focus_neighbor_*` to the
  nearest control that way (left / right only within a row; none = stay) and
  `focus_next / previous` in tree order (`wire_controls()`, `neighbor()`),
  re-wires when the page changes (`wire_later()` after enable/disable; a page freed
  in the frame it would be wired in leaves no error), and
  focuses the page when nothing is focused (`focus_first()`, `preferred`).
  LB / RB (or `previous_action` / `next_action`) walk the page, or switch
  `tabs` (TabContainer / TabBar; `tab_switched`), focusing the tab's first control.
  `tab_bar_in_page` (off by default): a TabContainer's own bar is one of the
  controls, so the tabs are found with the d-pad too (left / right on it only switch
  tabs). A ScrollContainer's list longer
  than what shows is walked row by row before the focus leaves it (give it
  `follow_focus`). ItemLists keep Up / Down
  until their ends. Statics: `horizontal_step(event)`, `page_step(event)`,
  `link()`, `ensure_pad_actions()`. With `handles_input` off it reads no
  input: the game passes events to `handle_input(event) -> bool` where its
  own input handling puts them (after a dialog or a rebinding prompt, say).
  `overlay_toggled(open)` (wire it to GodotSteam's `overlay_toggled`, or any
  overlay) remembers the focused control when an overlay opens and, a frame
  after it closes, puts the focus back if it went missing; so does the
  application getting its window back with nothing focused
  (`restore_lost_focus`). Statics: `restore(control, fallback) -> bool` (what a
  popup calls when it closes: the focus goes back to its opener, or the
  fallback, without a LineEdit starting to edit) and `can_focus(control)`.
  `is_overlay_open()` lets a game that refocuses a page whose focus went
  missing wait while an overlay is up.
  `shows_focus` (a `func() -> bool`, true while the player navigates) is for a
  game also played by touch or mouse: while it is false a page opens with its
  focus not drawn, and the first direction or Accept only shows where it is.
- `WimiBackNavigation` (Node, autoload): Esc / pad B (`joypad_button`) /
  Android Back → 1. a visible node in group `wimi_back_dismissable` with
  `dismiss()`; 2. a visible popup / dialog in the screen (hidden, `canceled`);
  3. a visible enabled button named in `back_button_names` ("BackButton");
  4. on the main menu (`main_menu_path` or group `wimi_main_menu`):
  `quit_requested`, then quits (`auto_quit`). `handle_back() -> StringName`,
  `back_handled(how, target)`, `screen` overrides the current scene. A press
  is taken only when Back did something, so it also works as a plain node in
  a menu (`screen` = the menu) beside the game's own Back key, which still
  gets Esc while that menu is shut; `joypad_button = JOY_BUTTON_INVALID`
  leaves Back to `ui_cancel` alone (a game whose B is an attack).
  `cancel_quits = false`: on the main menu only Android's Back quits, not Esc or B.
  `over_fields = true`: Esc goes back at once from a text field being typed in
  (Godot's fields take the first Esc to end the typing).
- `WimiSafeArea` (Node, autoload): insets every full-rect Control added under
  the root by the display cutout. Mobile only (`mobile_only`); fake it with
  `-- --fake-safe-area` in debug builds or `fake = true` (`fake_top`...).
  `get_insets()` is all 0 while it is inactive (desktop with `mobile_only`),
  so a layout asking for its room on any platform gets the whole screen; a
  `fake` switched on later counts too.
  `get_insets()`, `apply_to()`, `skip_group`; statics `display_insets()`,
  `compute_insets()`, `safe_top()`.

## Screens and HUD

- `WimiToastLog` (VBoxContainer): `push(text, color, hold_for) -> PanelContainer`
  (`hold_for` below 0: the log's `hold`; a notice can stay longer than a
  "Saved"), `count()`, `texts()`, `clear()`, `fit(entry)`; `max_visible`,
  `fade_in / hold / fade_out` (`fade_in` 0: shown at once), `panel_style`
  (else theme type `ToastPanel`), `newest_first`, `outline_size` and `outline_color`
  (0, the default: none; for text over the game, with a `StyleBoxEmpty` panel). `max_width` (0: fill the
  log) makes each toast as wide as its text, a long one wrapped inside
  max_width (padding included), placed and its lines aligned by
  `toast_align`. Style a toast on the returned panel (its stylebox, its
  `Text` label's font or size): it fits again on its own; after changing its
  text, call `fit(entry)`.
- `WimiDialogFit` (static): `body(dialog, width) -> VBoxContainer` (a
  scrolling body), `popup(dialog)`, `fit()`, `place()`, `room()`,
  `column_of()`. Keeps title bar and buttons on screen; refits on changes.
- `WimiHudScale` (Control): HUD root drawn at `hud_scale`, children still
  anchored to the screen's corners. Optionally follows a settings node:
  `settings_path` (e.g. `^"/root/Settings"`), `scale_property`,
  `scale_signal`, or `follow(node)`: read on its signal and again on every
  `apply()` (a resize). `room()`, `to_local_point/rect()`, `rescaled` (once
  as it is ready). Static `read_scale(path, property)`: the scale a node
  holds, for code that sizes by it without a WimiHudScale (1 if none).
- `WimiWaitingCue` (Control): spinner ring + comet, elapsed time in the
  middle (`show_elapsed`), optional `spokes`; a wheel's look with `hub_size`,
  `spoke_orbit` and `centre_dot` (shares of the ring's radius); `restart()`,
  `elapsed_seconds()`, `second_changed`, static `clock_text()`.
- `WimiNumericKeypad` (GridContainer): `keys` (exported; default digits),
  `backspace_key`, `focusable` (pad/keyboard use, off for touch-only; it can change
  while the keypad is up, the keys stay the same buttons),
  `target` LineEdit (types at its caret, keeps `max_length`, emits its
  `text_changed`); signals `key_pressed(text)`, `backspace_pressed`;
  `press(key)`, `key_button(key)`. `action_keys`: keys that do something instead
  of typing ("C", "✓"): they emit `action_pressed(key)` and type nothing.
- `WimiKeypadDialog` (Control, full-rect overlay, hidden until opened): a number
  pad over the screen for typing digits with a pad - a lobby ID, a seed, a
  code. `open(text, opener, heading)`; `submitted(text)` / `canceled`; `finish()`,
  `cancel()`, `dismiss()` (so WimiBackNavigation cancels it). A takes a key, the
  d-pad / stick moves, B cancels (the old value stays), X deletes, Y pastes,
  Start finishes; on a keyboard digits type, Backspace deletes, Delete
  clears, Esc cancels, and typing moves the focus to Done so Enter finishes.
  Rules: digits only, `max_length` (0: none), `max_value` (-1: none; a digit
  past it is refused); `sanitize(text)` cuts text from elsewhere to them.
  While open it takes every input: the page under it gets no Back, Start or
  shoulders, and the focus cannot leave it (strays are pulled back); closing
  gives the focus back to `opener`, else `focus_fallback`. `external_entry`:
  a Callable `func(text, title, max_length, done) -> bool` for a platform
  keyboard (Steam's gamepad text input) to answer instead - return true when
  it took the entry and later call `done.call(accepted, text)`; false opens the
  dialog as usual. `card_style`, `backdrop_color`, `title`, `note`, `done_text`,
  `cancel_text`, `paste_text`, `allow_paste`, `focus_controls()`, `type_text()`,
  `backspace()`, `clear()`, `paste(text)`. The hints under the keys use the
  translated verbs "press", "cancel", "delete", "done" and "paste".
- `WimiTextDialog` (Control, full-rect overlay, hidden until opened): the same for
  text - a room's name, a sign's lines. `open(text, opener, heading)`;
  `submitted(text)` / `canceled`; `finish()`, `cancel()`, `dismiss()`. On the
  keyboard it is a plain field with the focus (accents and an IME work): Enter
  finishes, or breaks the line when `max_lines` is above 1 (Ctrl+Enter
  finishes), Tab goes to the buttons, Esc cancels. With a pad it shows letters,
  accents and symbols (`pages`: rows of any alphabet, `page_names`; Russian is
  ready in `CYRILLIC`, for a game to add), up from the
  start with `keys_on_open` or at the pad's first press: A types, X deletes, Y is
  a space, LB / RB move the caret, Start finishes, B cancels. `max_length` and
  `max_lines` cut what was just typed or pasted, never the text already there
  (`fit(text)` applies them to text from elsewhere); `note` may carry "{left}",
  the characters that still fit. X held goes on deleting. `ask_before_losing`
  (off by default) makes Esc, B and Cancel ask first when the text changed, in
  the words of `lose_text`, `keep_text` and `throw_text`; `throw_away()` closes
  without asking, `is_asking()` says so. The hint line names the pad's buttons as
  the pad in hand does (Xbox, PlayStation) when wimi_input is in the project, or
  as `pad_button_name(button) -> String` does; `hint_line(on_pad, max_lines) ->
  String` is for a game's own words, written again with `refresh_hints()`.
  `external_entry` as above, for one line only.
- `WimiHoverTip` (Control): a tooltip that wraps at a readable width on a solid
  panel (Godot's own is one long line). Attach it to a Label or a TextureRect with
  a `tooltip_text`, or return the static `panel(for_text, self)` from a control's
  own `_make_custom_tooltip`. Theme type `WimiTip`: stylebox `panel`,
  `font_color`, `font_size`, constants `width` (300) and `min_width` (0). A
  Label's `mouse_filter` must not be IGNORE for the mouse to find it.
- `WimiFocusTip` (CanvasLayer): shows the focused control's tooltip beside it,
  for a keyboard or a pad, which have no pointer to hover with. One for the whole
  game follows the focus: `add_child(WimiFocusTip.new())`. `delay` (0.35 s, real
  time), `sides` (the first with room), `gap`, `margin`; `is_showing()`,
  `shown_text()`, `shown_rect()`, `clear()`. A focus that isn't drawn (a click's)
  shows none.
- `WimiFitScroll` (ScrollContainer, 1.24): a menu's column as tall as it wants to be while its
  panel fits on the screen, scrolled (following the focus) when it doesn't:
  `WimiFitScroll.around(column, panel)`, once the column is in the panel. `margin`, `least`.
- `WimiColorSwatches` (Control, 1.24): a row of ready-made colours a pad can choose from, Left /
  Right going round, or a click. `value`, `colors`, signal `color_picked(color)`; a colour that is
  none of them (from a full picker beside it) shows none.
- `WimiKeyLine` (HFlowContainer, 1.24): a sentence with its buttons drawn as key caps:
  `say(tr("Press {keys} to dash"), {"keys": ["X", "Shift"]})`. The names come from the game
  (`WimiInputDevice.prompt()` of wimi_input). `widest` before it goes on in a new line; theme type
  variations `key_look` (`Key`; a plain cap where the theme has none) and `word_look`; `spoken()` for a test.
- `WimiLabelRoom` (RefCounted, 1.24): room for labels over a world, so none lies under a HUD panel or
  over another: `begin(screen, panels)` each frame, then `place(wanted, reach) -> Vector2` for each, the
  most important first: how far to move it, `Vector2.INF` when there is no room.
- `WimiNewsLine` (RefCounted, 1.24): one line for news and who has it: `say(text, rank, seconds)`
  with `Rank` NEWS, PRIZE, DANGER (takes the line at once) or OUT (ends all before it); `advance(delta)`,
  `text()`, `strength()`. What had to give way comes back while it is still news.
- `WimiSaveWarning` (RefCounted, 1.24): `report(tree, error)` with what each write of a save returned: a
  dialog tells the player once that nothing is being saved, and again only after a save has worked.
  `title`, `text`, `ok_text`, `width`, and `show`, a Callable for a game with a way of its own; `forget()`.

## Numbers

`WimiNumberFormat` (static): `compact(1234567) = "1.23M"`,
`stopwatch(3729) = "1:02:09"`, `race_time(65.25) = "1:05.25"`,
`clock(14, 5) = "14:05"`, and per locale (`""` = current):
`grouped(12500, "de") = "12.500"`, `decimal()`, `percent(85, "tr") = "%85"`,
`money(1250, "€", false, "de") = "1.250 €"`, `money_cents()`,
`first_capital("itfaiye", "tr") = "İtfaiye"`.

## Theme

- `WimiUiPalette` (Resource): colours (`background, panel, row, row_hover,
  field, border, accent, accent_text, text, text_muted, text_disabled, good,
  warn, danger`), sizes (`font_size*`, `corner_radius`, `row_height`,
  `padding`, `panel_padding`, `focus_width`), fonts (`font_names` system
  families, weights, `cjk_fallbacks`, `cjk_locale`; bundled `font` and
  `title_font`, any Font, with `title_weight`: a variable font is set through
  its "wght" axis, a static one emboldened), shape (`skew` and `max_slant`
  for buttons and tabs, `chamfer` and `chamfer_corners` for cut corners,
  `row_border_width`, `hatch` for the primary button's stripes,
  `filled_tabs`), focus (`focus` colour, else the accent; `focus_brackets`,
  `bracket_length`; `focus_even`, an outline the same width all round with
  nothing over the control; `field_focus`, a focused text field edged in a
  colour of its own) and the status bar (`status_from`, `status_to`, else
  good and accent). Also depth (`shadow_size`, `shadow_color`,
  `shadow_offset` under buttons, rows and panels; `label_outline`,
  `label_outline_color` round the letters of every Label), a button's states
  (`hover_border`, the width of the accent edge when hovered or pressed;
  `text_hover`, `row_pressed`, `row_pressed_border`, `row_disabled`) and one
  kind's own shape (`field_radius`, `slider_radius`, `bar_radius`,
  `field_padding`, `panel_padding_side`, `slider_height`, `slider_plain`).
  All of these are off by default. With the shape and focus options at
  their defaults the theme is the look before 1.7.
- `WimiThemeBuilder.build(palette) -> Theme`: rows, a loud focus ring (or
  corner brackets), drawn switches, fields, sliders, progress, panels,
  dialogs, popups, item lists, tabs, tooltips, and variations
  `PrimaryButton` (striped at its right end with `hatch`),
  `SecondaryButton` (an accent outline), `TabButton` (a toggle Button,
  filled with the accent while pressed: tabs made of buttons),
  `DangerButton`, `FlatButton`, `TitleLabel`, `HeadingLabel`, `MutedLabel`,
  `HelpLabel`, `GoodLabel`, `WarningLabel`, `DangerLabel`, `CardPanel`,
  `ToastPanel`, `WarningPanel` (a warn edge and tint) and `StatusBar` (a
  ProgressBar variation; WimiStatusBar draws from it). Buttons and tabs lean
  with `skew`; settings rows, fields and panels stay upright. With a
  `title_font`, buttons, tabs, titles and headings take it and settings rows
  keep the body font. WimiRow also holds `row`, the upright row box
  WimiNumberRow's `row_look` uses. Also `default_font()`, `bold_font()`,
  `title_font()`, `weighted(font, weight)`, `system_font()`,
  `cjk_fallbacks()`, `apply_cjk_fallbacks()`, `box()`, `chamfer(style,
  depth, corners)` (CORNER_* flags), `shaped(palette, ...)` (a box in the
  palette's corners), `shadowed(palette, flat)` (with the palette's drop
  shadow), `slanted(palette, flat)`, `focus_ring()`,
  `focus_frame()` (ring or brackets), `switch_icon()`, `row_color()`.
- `WimiShapeBox` (StyleBox): a StyleBoxFlat `base` drawn leaning by `skew`
  (StyleBoxFlat's skew.x) yet kept inside its rect, `max_slant` pixels at
  most; a left-to-right gradient fill (`fill_from`, `fill_to`); diagonal
  stripes at the right end (`hatch_color`, `hatch_stripes`, `hatch_room`,
  `hatch_stripe`, `hatch_height`). `wrap(flat, skew, max_slant)`,
  `slant(height)`, `outline(rect)`.
- `WimiBracketFrame` (StyleBox): four corner brackets `grow` pixels outside
  the control (`color`, `width`, `arm`), an optional faint `fill` and thin
  `edge`. `make()`, `bracket_rects(rect)`.
- `WimiStatusBar` (Range): an HP / status bar from the theme type StatusBar
  (`background`, `fill`, `pip_color`, `pip_off_color`, `pip_size`,
  `pip_gap`): a slanted fill that keeps its slant as it empties, then `pips`
  diamonds (`pips_lit` lit). `track_rect()`, `fill_rect()`, `ratio()`,
  `pip_center()`, static `draw_diamond()` for a HUD drawn by hand.
- `WimiBarChunk` (Control): a piece of an HP bar between two values, a child of a
  ProgressBar or a WimiStatusBar (leaning ends included): `show_range(from, to)` for what
  a move would take (`loss_color`) or give (`gain_color`), `clear()`. `WimiBarLag`: what
  the last hit took, `fall_from(old_value)` once the bar is at its new value; it stays
  `hold_seconds`, drains in `drain_seconds`, two hits show as one, a heal covers it;
  `reset()`.
- `WimiPops` (Node2D): hit numbers. `pop(words, at, color, font_size, from_left)` jumps in,
  rises, fades and frees itself; one that starts where another is still up goes under it
  and they stay apart. `size_for(amount, whole)`, `pops()`, `clear()`. Each is a
  `WimiPopText` (Label), usable alone: `say()`, `start`, `go()`, `say_again()`.
- `WimiUiFactory` (static): `background()`, `page()` (padded column,
  optional safe top), `label()`, `button()` (a WimiFitButton), `cycler()`,
  `toggle()`, `number()` (whole), `decimal()`, `warning(text)` (a WarningPanel with a warning
  triangle), `status_bar(value, high, pips, lit)`, `anchor()`.

## Menu stack

- `WimiMenuStack` (Container): `push(screen, args)`, `pop()`, `pop_to()`,
  `replace()`, `reset()`, `back()`, `top()`, `depth()`, `path()`,
  `titles()`, `crumb()`, `focus_primary()`; `locked`, `repeat_delay`,
  `repeat_interval`; signals `pushed`, `popped`, `changed`,
  `sound_requested(&"ui_back")`. Back = `ui_cancel` or the mouse's back
  button; Start focuses the primary button; held pad directions repeat.
- `WimiMenuScreen` (VBoxContainer): `screen_id`, `title`, `primary`,
  `focus_first`, `remember_focus`, `hint_jobs`, `compact_footer` (the footer keeps no empty
  lines: more room for a long text), `preferred`, `can_back`;
  `rows()`, `chain_focus()` (one column, no wrap), `default_focus()`,
  `display_title()`, `path_id()`; signals `entered(args)`, `left`,
  `back_requested`, `chained`. Meta `WimiMenuNav.ROW_META` on a container
  makes a Left / Right row group; `SKIP_META` leaves a control out.
- `WimiMenuNav` (static): `cycle_keys(option)`, `toggle_keys(button)`,
  `number_keys(spin)` (a plain SpinBox, decimals too: Left / Right step it, held on a
  pad they repeat, digits and Enter type into it, the look unchanged),
  `cycle_callable()`, `text_row(line_edit)`, `adopt_tooltips(root)`,
  `set_help()`, `help_of()`, `focus()` (no edit), `pad_cancels(dialog)`.
- `WimiMenuFooter` (VBoxContainer): Status / Help / Hints lines;
  `follow(stack, scope)`, `set_status(text, hold)`, `clear_status()`,
  `set_hint_jobs()`, `set_help_lines()`, `refresh_help()`.
- `WimiMenuKeys` (static): `page_step()`, `is_launch()`, `is_secondary()`,
  `device_kind()`, `hint_text(kind, jobs)` ("A select · B back · Start:
  launch"), `button_name()`, `is_typing()`; `pad_buttons`, `page_keys`.
- `WimiMenuConfirm` (Control): `ask(host, question, detail, act_text, on_act,
  safe_text, danger, on_safe)`; safe button focused, Back = safe; `choose()`,
  `dismiss()`, `show_hints()`, `decided(acted)`. `block_launch` (default true)
  swallows Start; false lets the host handle it while the question stays up.
- `WimiStickScroll` (Node): right stick scrolls `scroll` while the focus is in
  `scope`; `overflows()`. `reads_device` (Callable, device id -> bool) leaves
  a device out (a racing wheel or pedals); `is_question` (Callable, node ->
  bool) names a game's own confirm, under which it stops as under a
  `WimiMenuConfirm`.
- `WimiTextScroll` (ScrollContainer): a long `text` (how to play, credits) in
  the room its screen gives it, with the rows under it (Back) kept on screen
  and focused. Wheel, touch, scroll bar, right stick, Page Up / Down, Home /
  End, and Up / Down (a step, on while held) where the focus has nowhere to go
  that way. `step`, `speed`, `variation`, `top_when_shown`, `scope`;
  `overflows()`, `can_scroll(direction)`.
  Very long texts go in as sections: `show_sections([WimiLicences.engine(), …])`
  lays them out over a few frames in many labels, titles in `title_variation`, so
  the menu never stops for 90,000 letters; `clear_sections()` as the screen is left;
  `is_filled()`, `filled`, `shown_text()`, `letters_a_frame`, `letters_a_label`.
- `WimiLicences` (static): the notices a released game must show, as data:
  sections `{title, paragraphs}` for a screen to lay out. `engine(title)` is
  Godot's licence, `components(title)` what Godot is made with, `licences()` the
  text of each licence those cite (`cited()`), all read from the engine, and
  `section(title, text)` a text of the game's (a plugin's licence; a `.md` or
  `.txt` must be in the export's `include_filter`). `paragraphs_of(text)` joins
  the lines a file breaks at 80 columns and keeps lists and short lines.
  About 90,000 characters in all: lay them out in pieces, not in one label.
- `WimiHoldButton` (Button): `confirmed` after holding `hold_seconds`.
- `WimiPressGuard` (Node, under a panel): for one that comes up by itself while
  people play (an end screen, a reward). Each time the panel is shown its
  buttons take nothing for `wait` seconds (1), dimmed, and longer while accept
  or the mouse is still held, so the jump somebody was making doesn't pick the
  first button; then `released`. Give it the panel's `focus` (WimiFocus); a
  `WimiMenuScreen` needs nothing. `hold()` starts it again. It works paused and in
  real seconds. Set which buttons are disabled before showing the panel or after
  `released`, not in between; a panel that closes on Back asks `is_holding()` first.
- `WimiRefusedPress` (Node, under any button): says when the button is pressed while
  disabled (`refused`, once per press, by mouse, key or pad), which Godot keeps quiet,
  and when it is let go of (`let_go`, disabled or not). Not for a menu whose focus
  skips disabled buttons, but for the mouse there.
- `WimiShake` (static): `play(control, tint)` shakes a Control from side to side and
  turns `tint` (a number, say) red for a moment: "you can't pay for that". It only
  moves how it is drawn, so its container lays nothing out again. `stop(control)`,
  `is_playing(control)`; reach, swings, seconds and colour are arguments.
- `WimiHudPaint` (static): `color(control, c)`, `font_size(control, n)` and
  `border(style, c, w)` for a HUD written every frame: set only when they change, for
  an override set again redraws its panel each time. `with_name(line, who, font, size,
  room)` cuts a name too long for its line, not the line.
- `WimiIconFactory` (static): `icon(key, color, size, stroke)` cached,
  `register(key, svg_drawing)`, `from_svg()`, `has_icon()`; built-ins close,
  check, plus, minus, info, reset, play, back, next, lock, heart, bolt, move,
  stop, crosshair, shield, crate, gear, hanger, power, warning, film.
  `WimiIconButton` (Button): `configure(key_or_texture, title, hotkey,
  caption)`, `set_state(status, unavailable, selected)`.

## Usage

```gdscript
func _ready() -> void:
	WimiFocus.ensure_pad_actions()
	theme = WimiThemeBuilder.build()
	var column := WimiUiFactory.page(self)
	column.add_child(WimiUiFactory.label("Options", &"TitleLabel"))
	column.add_child(WimiUiFactory.cycler("Window mode", ["Windowed", "Fullscreen"], _on_mode))
	column.add_child(WimiUiFactory.toggle("Subtitles", _on_subtitles, true))
	column.add_child(WimiUiFactory.number("Players", 1, 4, 2))
	column.add_child(WimiUiFactory.button("Back", _close))
	add_child(WimiFocus.new())   # spatial focus + LB / RB for the page
```

A slanted "high tech" look with bundled fonts:

```gdscript
var palette := WimiUiPalette.new()
palette.font = load("res://fonts/Body.ttf")          # or a FontVariation with your own fallbacks
palette.title_font = load("res://fonts/Display.ttf")
palette.skew = 0.35            # buttons and tabs lean; rows and panels stay upright
palette.max_slant = 14.0
palette.chamfer = 10           # cut corners...
palette.chamfer_corners = WimiThemeBuilder.CORNER_TOP_LEFT | WimiThemeBuilder.CORNER_BOTTOM_RIGHT
palette.focus = Color("00e5ff")
palette.focus_brackets = true  # focus as corner brackets
palette.hatch = true           # stripes on the primary button
palette.filled_tabs = true
get_tree().root.theme = WimiThemeBuilder.build(palette)
$Hud.add_child(WimiUiFactory.status_bar(72, 100, 3, 1))
$Hud.add_child(WimiUiFactory.warning("Incoming: lightning"))
```

## Tests

`tests/ui_*_test.gd` (input is sent through `Input.parse_input_event`, as a
player sends it): rows, fitting, focus, screens (safe area, Back, toasts, HUD
scale, dialog fit, cue), kit (formats, keypad, theme, factory), the 1.7 theme
options (leaning and chamfered boxes, brackets, status bar, bundled fonts,
icons) and the 1.14 ones (and that a default palette builds what it always did,
item by item: `_default_theme.txt`), the menu framework, the scrolling text, the text dialog and
the hover and focus tips.

Each test temporarily binds its menu pad events to device 3, puts Godot's own
default keys on the `ui_*` actions (a game may add more, WASD say) and restores the
host's input events and deadzones afterwards. Non-UI action events are cleared
for the test too, so a game's input handlers cannot consume its test keys.
