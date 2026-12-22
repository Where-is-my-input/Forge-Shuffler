class_name WimiFitScroll
extends ScrollContainer
## Holds a column of a menu as tall as it wants to be while its panel fits on the
## screen. When it doesn't, the column scrolls, and follows the focus: a pad has no
## other way to see what it is on.
##
##   WimiFitScroll.around(options_column, options_panel)

## Kept free above and below the panel.
@export var margin: float = 10.0
## Never lower than this, however little room there is.
@export var least: float = 80.0

var _column: Control
var _frame: Control
var _pending: bool = false


## Puts `column` in one, where it was. `frame` is the panel it is in, whose height
## is what has to fit.
static func around(column: Control, frame: Control) -> WimiFitScroll:
	var scroll := WimiFitScroll.new()
	scroll._column = column
	scroll._frame = frame
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var parent := column.get_parent()
	var at := column.get_index()
	parent.add_child(scroll)
	parent.move_child(scroll, at)
	column.reparent(scroll, false)
	scroll.name = column.name # a tab is titled by it
	column.visible = true # a TabContainer hides the tabs it doesn't show; that is the scroll's part now
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return scroll


func _ready() -> void:
	_column.minimum_size_changed.connect(_fit_later)
	_frame.minimum_size_changed.connect(_fit_later)
	visibility_changed.connect(_fit_later)
	get_viewport().size_changed.connect(_fit_later)
	_fit_later()


func _fit_later() -> void:
	if not _pending:
		_pending = true
		_fit.call_deferred()


func _fit() -> void:
	_pending = false
	# Hidden (another tab shows), it isn't part of the panel's height.
	if not is_visible_in_tree():
		return
	var others := _frame.get_combined_minimum_size().y - get_combined_minimum_size().y
	var room := get_viewport_rect().size.y - others - 2.0 * margin
	custom_minimum_size.y = maxf(minf(_column.get_combined_minimum_size().y, room), least)
