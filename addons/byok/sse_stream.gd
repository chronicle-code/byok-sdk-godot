class_name ByokSSEStream
extends RefCounted
## Parses Server-Sent Events from a chunked HTTP response body.
## Used internally by ChatAPI for streaming chat completions.

## Emitted for each content delta received from the stream.
signal chunk_received(content: String)
## Emitted when the stream is complete.
signal stream_completed()
## Emitted if a parse error or connection error occurs.
signal stream_error(error: ByokError)

var _buffer: String = ""
var _done: bool = false


## Feed raw bytes from the HTTP response body into the parser.
func feed(data: PackedByteArray) -> void:
	if _done:
		return
	_buffer += data.get_string_from_utf8()
	_process_buffer()


## Call when the HTTP connection has closed to flush any remaining data.
func finish() -> void:
	if _done:
		return
	# Process any trailing data
	if _buffer.strip_edges().begins_with("data: "):
		var data_str: String = _buffer.strip_edges().substr(6)
		if data_str == "[DONE]":
			_done = true
			stream_completed.emit()
	_buffer = ""
	if not _done:
		_done = true
		stream_completed.emit()


func _process_buffer() -> void:
	var lines: PackedStringArray = _buffer.split("\n")
	# Keep the last (possibly incomplete) line in the buffer
	_buffer = lines[lines.size() - 1]

	for i in range(lines.size() - 1):
		var line: String = lines[i].strip_edges()
		if line == "":
			continue
		if not line.begins_with("data: "):
			continue

		var data_str: String = line.substr(6)
		if data_str == "[DONE]":
			_done = true
			stream_completed.emit()
			return

		var json := JSON.new()
		var parse_err: int = json.parse(data_str)
		if parse_err != OK:
			continue

		var parsed: Variant = json.data
		if parsed is Dictionary:
			var choices: Variant = parsed.get("choices", [])
			if choices is Array and choices.size() > 0:
				var choice: Dictionary = choices[0]
				var delta: Variant = choice.get("delta", {})
				if delta is Dictionary and delta.has("content"):
					chunk_received.emit(delta["content"])
				if choice.get("finish_reason", "") != "" and choice["finish_reason"] != null:
					_done = true
					stream_completed.emit()
					return
