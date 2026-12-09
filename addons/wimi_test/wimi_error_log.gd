class_name WimiErrorLog
extends Logger
## Collects SCRIPT ERRORs (and, optionally, engine errors) while it is
## registered with OS.add_logger(). The test runner and the compile check use
## it so a runtime error fails the test it happened in, even when the test's
## own checks all passed. Engine loggers can be called from any thread, so
## every access goes through a mutex.

## Also collect engine errors (ERR_FAIL_* and push_error), not just script errors.
var include_engine_errors := false

var _mutex := Mutex.new()
var _errors: PackedStringArray = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	var is_script := error_type == ERROR_TYPE_SCRIPT
	var is_engine := error_type == ERROR_TYPE_ERROR
	if not is_script and not (is_engine and include_engine_errors):
		return
	var what := rationale if rationale != "" else code
	var entry := "%s: %s (%s:%d in %s)" % ["SCRIPT ERROR" if is_script else "ERROR", what, file, line, function]
	_mutex.lock()
	_errors.append(entry)
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


## Errors collected since the last take(), cleared.
func take() -> PackedStringArray:
	_mutex.lock()
	var out := _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return out
