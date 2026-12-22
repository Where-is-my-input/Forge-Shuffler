class_name PromptLine
extends Label
## One line that names the buttons of the keyboard or the pad in use, whichever led
## last ("A play · Start: pause"). Hidden while the mouse leads.

## What it names, in Controls.prompt's words.
@export var jobs: PackedStringArray = PackedStringArray():
	set(value):
		if jobs != value:
			jobs = value
			refresh()
## One under the other, where the line has little room.
@export var stacked: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Controls.deviceChanged.connect(refresh)
	refresh()


func refresh() -> void:
	if !is_node_ready():
		return
	visible = Controls.keysLead()
	text = Controls.prompt(jobs, "\n" if stacked else " · ")
