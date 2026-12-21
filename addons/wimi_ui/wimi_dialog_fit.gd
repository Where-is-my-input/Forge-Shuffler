class_name WimiDialogFit
extends RefCounted
## Keeps an AcceptDialog or ConfirmationDialog on the screen however long its
## words run: its body scrolls, never taller than leaves its title bar and its
## buttons inside the viewport, the buttons always at its foot. It is sized to
## its body, and again as that changes (a line added, a section opened, words
## wrapped once laid out) or as the window is resized.
##
##   var column := WimiDialogFit.body(dialog, 460.0)  # the body: rows go in it
##   column.add_child(some_label)
##   WimiDialogFit.popup(dialog)                       # centred, fitted
##
## Any popup of the dialog fits it (about_to_popup); popup() also centres it
## with its title bar counted. A wrapping Label wants a width of its own
## (custom_minimum_size.x) to be the right height from the first frame;
## without one it is fitted a frame later, once laid out. The scroll follows
## the focus, so a pad moving through the rows takes the body with it.
## All static.

## Room kept clear above the title bar and below the buttons, in pixels.
const MARGIN := 16.0
## The least a body shrinks to on a viewport too small for it.
const MIN_BODY := 80.0
## The ScrollContainer the body sits in, as the dialog's child.
const BODY_NAME := "FitBody"
const PENDING_META := &"wimi_dialog_fit_pending"
## How many times refit_later() fits a dialog in one frame: a body that never
## settles (words wrapping one way with the scroll bar, the other without)
## must not hang the game. Past this, the next frame's change fits it.
const MAX_REFITS_A_FRAME := 4
const REFITS_META := &"wimi_dialog_fit_refits"


## Makes `dialog`'s body: a scroll, as wide as its contents, holding a column
## `width` wide (wider for a row that will not fit), `separation` between its
## rows. Returns the column, to fill.
static func body(dialog: AcceptDialog, width: float, separation: int = 10) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = BODY_NAME
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# The scroll bar's room is always kept, shown or not, so the column is as
	# wide either way: words wrapped narrower under a bar that came and went
	# made the body taller, then shorter, without end.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.follow_focus = true
	var column := VBoxContainer.new()
	column.name = "Column"
	column.custom_minimum_size = Vector2(width, 0.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", separation)
	scroll.add_child(column)
	dialog.add_child(scroll)
	var ref: WeakRef = weakref(dialog)
	column.minimum_size_changed.connect(func() -> void: refit_later(ref.get_ref() as AcceptDialog))
	dialog.about_to_popup.connect(func() -> void:
		var live := ref.get_ref() as AcceptDialog
		fit(live, false)
		_fit_later(live))
	dialog.tree_entered.connect(func() -> void: _watch_viewport(ref.get_ref() as AcceptDialog))
	if dialog.is_inside_tree():
		_watch_viewport(dialog)
	return column


## Shows `dialog` (its body made by body()) fitted to the viewport, centred
## with its title bar.
static func popup(dialog: AcceptDialog) -> void:
	fit(dialog)
	dialog.popup_centered()
	place(dialog)


## The column body() made in `dialog`, or null.
static func column_of(dialog: AcceptDialog) -> VBoxContainer:
	var scroll := dialog.get_node_or_null(BODY_NAME)
	return scroll.get_child(0) as VBoxContainer if scroll != null and scroll.get_child_count() > 0 else null


## The most `dialog`'s body may be tall in its viewport: the viewport's height
## less the title bar, the buttons and margins, and MARGIN above and below.
static func room(dialog: AcceptDialog) -> float:
	var scroll := dialog.get_node_or_null(BODY_NAME) as ScrollContainer
	if scroll == null or not dialog.is_inside_tree():
		return 0.0
	var view := _view(dialog).size
	var kept := scroll.custom_minimum_size.y
	scroll.custom_minimum_size.y = 0.0
	var chrome := float(dialog.get_contents_minimum_size().y)
	scroll.custom_minimum_size.y = kept
	return maxf(view.y - _title(dialog) - chrome - MARGIN * 2.0, MIN_BODY)


## Sizes `dialog`'s body to its column - as tall as it is, but no taller than
## room(), scrolling past that - and the dialog to the body, shrinking it too.
## Without `force`, only when something is not that size already. A visible
## dialog is placed again.
static func fit(dialog: AcceptDialog, force: bool = true) -> void:
	if dialog == null or not dialog.is_inside_tree():
		return
	var scroll := dialog.get_node_or_null(BODY_NAME) as ScrollContainer
	var column := column_of(dialog)
	if scroll == null or column == null:
		return
	var height := minf(column.get_combined_minimum_size().y, room(dialog))
	var changed := not is_equal_approx(scroll.custom_minimum_size.y, height)
	scroll.custom_minimum_size.y = height
	var natural := Vector2i(dialog.get_contents_minimum_size().ceil()).max(dialog.min_size)
	if not force and not changed and dialog.size == natural:
		return
	dialog.reset_size()
	if dialog.visible:
		place(dialog)


## Centres `dialog` in its viewport, its title bar counted, never with the
## title bar above the top.
static func place(dialog: AcceptDialog) -> void:
	if dialog == null or not dialog.is_inside_tree():
		return
	var view := _view(dialog)
	var title := _title(dialog)
	var size := Vector2(dialog.size)
	var at := view.position + Vector2((view.size.x - size.x) * 0.5, (view.size.y - size.y - title) * 0.5 + title)
	at.x = maxf(at.x, view.position.x)
	at.y = maxf(at.y, view.position.y + title)
	dialog.position = Vector2i(at.round())


## fit() once, after this frame's layout: how a change in the column's height
## is taken up.
static func refit_later(dialog: AcceptDialog) -> void:
	if dialog == null or dialog.has_meta(PENDING_META):
		return
	dialog.set_meta(PENDING_META, true)
	var ref: WeakRef = weakref(dialog)
	(func() -> void:
		var live := ref.get_ref() as AcceptDialog
		if live == null:
			return
		live.remove_meta(PENDING_META)
		if not live.visible:
			return
		var frame := Engine.get_process_frames()
		var seen: Vector2i = live.get_meta(REFITS_META, Vector2i(-1, 0))
		var count := seen.y + 1 if seen.x == frame else 1
		live.set_meta(REFITS_META, Vector2i(frame, count))
		if count > MAX_REFITS_A_FRAME:
			return
		fit(live, false)).call_deferred()


static func _fit_later(dialog: AcceptDialog) -> void:
	var ref: WeakRef = weakref(dialog)
	(func() -> void:
		var live := ref.get_ref() as AcceptDialog
		if live != null and live.visible:
			fit(live)).call_deferred()


## Fits `dialog` again whenever its viewport changes size, while it is in the
## tree.
static func _watch_viewport(dialog: AcceptDialog) -> void:
	if dialog == null or dialog.get_parent() == null:
		return
	var viewport := dialog.get_parent().get_viewport()
	var ref: WeakRef = weakref(dialog)
	var refit := func() -> void:
		var live := ref.get_ref() as AcceptDialog
		if live != null and live.visible:
			fit(live)
	viewport.size_changed.connect(refit)
	dialog.tree_exiting.connect(func() -> void:
		if is_instance_valid(viewport) and viewport.size_changed.is_connected(refit):
			viewport.size_changed.disconnect(refit), CONNECT_ONE_SHOT)


static func _view(dialog: AcceptDialog) -> Rect2:
	var parent := dialog.get_parent()
	return parent.get_viewport().get_visible_rect() if parent != null else Rect2(Vector2.ZERO, Vector2(dialog.size))


## How tall `dialog`'s title bar is (an embedded window draws it over its top).
static func _title(dialog: AcceptDialog) -> float:
	return float(dialog.get_theme_constant(&"title_height"))
