extends Node

class FileLogger extends Logger:
	var _file: FileAccess
	var _mutex := Mutex.new()

	func open(path: String) -> Error:
		_file = FileAccess.open(path, FileAccess.WRITE)
		if _file == null:
			return FileAccess.get_open_error()
		return OK

	func write_record(record: Dictionary) -> void:
		_write(JSON.stringify(record))

	func _log_message(message: String, error: bool) -> void:
		if error:
			write_record({"kind": "stderr", "message": message})

	func _log_error(
		function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		editor_notify: bool,
		error_type: int,
		script_backtraces: Array[ScriptBacktrace]
	) -> void:
		write_record({
			"kind": "engine_error",
			"error_type": error_type,
			"function": function,
			"file": file,
			"line": line,
			"code": code,
			"rationale": rationale,
			"backtrace": str(script_backtraces)
		})

	func _write(message: String) -> void:
		_mutex.lock()
		if _file != null:
			_file.store_line(message)
			_file.flush()
		_mutex.unlock()

var _logger: FileLogger

func _init() -> void:
	var log_dir := ProjectSettings.globalize_path("user://xyds")
	var dir_error := DirAccess.make_dir_recursive_absolute(log_dir)
	if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
		printerr("DSWS diagnostics could not create log directory: ", dir_error)
		return

	_logger = FileLogger.new()
	var log_path := "user://xyds/startup.log"
	var open_error := _logger.open(log_path)
	if open_error != OK:
		printerr("DSWS diagnostics could not open log file: ", open_error)
		_logger = null
		return

	OS.add_logger(_logger)
	record("diagnostics_started", {
		"os": OS.get_name(),
		"app_version": ProjectSettings.get_setting("application/config/version"),
		"log_path": ProjectSettings.globalize_path(log_path)
	})

func record(event: String, details: Dictionary = {}) -> void:
	if _logger == null:
		return
	var entry := {
		"time": Time.get_datetime_string_from_system(),
		"event": event
	}
	entry.merge(details)
	_logger.write_record(entry)
