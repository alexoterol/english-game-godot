class_name TestCase
extends Node
## Base for the headless self-checks. Unlike assert(), a failed check makes
## the process exit with code 1 instead of hanging.

var _failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)

func finish() -> void:
	print("%s: %s" % [name, "all checks passed" if _failures == 0 else "%d FAILED" % _failures])
	get_tree().quit(mini(_failures, 1))
