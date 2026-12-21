extends "res://addons/wimi_test/tests/_node_fixtures/test_shared_base.gd"
## Fixture for runner_test.gd, never run directly (its folder starts with "_").
## A suite ported from an older runner: one run() and helpers, one of them
## named like a test. The runner must run run() once, after the base's
## before_each, and never test_helper_named_like_a_test() on its own.


func run() -> void:
	check(prepared, "the base's before_each ran in the tree")
	await frames(1)
	test_helper_named_like_a_test()


func test_helper_named_like_a_test() -> void:
	print("RUN FIXTURE helper, called from run() on node ", name)
	check(is_inside_tree(), "the helper runs inside run()")
