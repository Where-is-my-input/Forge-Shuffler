extends WimiNodeTestCase
## Fixture for runner_test.gd, never run directly: not named like a suite, so
## only a whole-path --test=res://…/report_harness.gd runs it (a report or
## measurement harness run on demand).


func run() -> void:
	print("REPORT HARNESS ran")
	check(is_inside_tree(), "the harness runs in the tree")
