class_name ByokError
extends RefCounted
## Error type returned by all BYOK SDK operations.

## HTTP status code (0 for network/parse errors).
var status: int = 0
## Human-readable error message.
var message: String = ""
## Machine-readable error code from the API (may be empty).
var code: String = ""
## Machine-readable error type from the API (may be empty).
var type: String = ""
## Additional error details (may be null).
var details: Variant = null
## Seconds to wait before retrying (only set for 429 responses).
var retry_after: int = -1


static func from_response(status_code: int, body: Dictionary) -> ByokError:
	var err := ByokError.new()
	err.status = status_code
	if body.has("error"):
		var e: Variant = body["error"]
		if e is String:
			err.message = e
		elif e is Dictionary:
			err.message = e.get("message", "BYOK API error (%d)" % status_code)
			err.code = e.get("code", "")
			err.type = e.get("type", "")
			err.details = e.get("details")
	else:
		err.message = "BYOK API error (%d)" % status_code
	return err


static func network_error(msg: String) -> ByokError:
	var err := ByokError.new()
	err.message = msg
	return err


static func parse_error(msg: String) -> ByokError:
	var err := ByokError.new()
	err.message = msg
	err.code = "parse_error"
	return err


func _to_string() -> String:
	if code != "":
		return "ByokError(%d, %s): %s" % [status, code, message]
	return "ByokError(%d): %s" % [status, message]
