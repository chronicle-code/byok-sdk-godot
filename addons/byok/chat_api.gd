class_name ByokChatAPI
extends RefCounted
## Chat completions endpoint — synchronous and streaming.

var _base_url: String
var _api_key: String
var _default_user_id: String
var _client: Node  # ByokClient parent for creating HTTPRequest nodes


func _init(base_url: String, api_key: String, default_user_id: String, client: Node) -> void:
	_base_url = base_url
	_api_key = api_key
	_default_user_id = default_user_id
	_client = client


## Send a chat completion request and return the full response dictionary.
##
## [code]request[/code] keys:
##   - messages: Array[Dictionary] (required) — each with "role" and "content"
##   - quality_tier: String — "budget", "standard", or "ultra"
##   - lorevault_entity_ref: String — e.g. "characters/blacksmith-thorn"
##   - game_state: Dictionary — arbitrary context
##   - user_id: String — overrides default_user_id
##   - session_token: String — LoreVault worker session token
##
## Returns: Dictionary with keys: id, object, model, choices, usage
## On error returns: Dictionary with key "error" containing a ByokError.
func create(request: Dictionary) -> Dictionary:
	var url: String = _base_url + "/api/v1/chat/completions"
	var user_id: String = request.get("user_id", _default_user_id)

	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + _api_key,
		"X-Byok-User: " + user_id,
	])
	if request.has("session_token"):
		headers.append("X-Byok-Session: " + str(request["session_token"]))

	var body: Dictionary = {
		"messages": request.get("messages", []),
		"stream": false,
	}
	if request.has("quality_tier"):
		body["quality_tier"] = request["quality_tier"]
	if request.has("lorevault_entity_ref"):
		body["lorevault_entity_ref"] = request["lorevault_entity_ref"]
	if request.has("game_state"):
		body["game_state"] = request["game_state"]

	var http := HTTPRequest.new()
	_client.add_child(http)
	var err: int = http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		return {"error": ByokError.network_error("HTTPRequest failed to start: %d" % err)}

	var result: Array = await http.request_completed
	http.queue_free()
	return _parse_response(result)


## Start a streaming chat completion. Returns a ByokSSEStream whose signals
## you can connect to for real-time content deltas.
##
## [code]request[/code] has the same keys as [method create] (stream is forced true).
##
## Connect to the returned stream's signals:
##   - chunk_received(content: String)
##   - stream_completed()
##   - stream_error(error: ByokError)
func stream(request: Dictionary) -> ByokSSEStream:
	var url: String = _base_url + "/api/v1/chat/completions"
	var user_id: String = request.get("user_id", _default_user_id)

	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + _api_key,
		"X-Byok-User: " + user_id,
	])
	if request.has("session_token"):
		headers.append("X-Byok-Session: " + str(request["session_token"]))

	var body: Dictionary = {
		"messages": request.get("messages", []),
		"stream": true,
	}
	if request.has("quality_tier"):
		body["quality_tier"] = request["quality_tier"]
	if request.has("lorevault_entity_ref"):
		body["lorevault_entity_ref"] = request["lorevault_entity_ref"]
	if request.has("game_state"):
		body["game_state"] = request["game_state"]

	var sse := ByokSSEStream.new()
	var http := HTTPRequest.new()
	_client.add_child(http)

	# Connect to receive chunked body data
	http.request_completed.connect(func(_result: int, response_code: int, _response_headers: PackedStringArray, response_body: PackedByteArray) -> void:
		if response_code >= 400:
			var parsed: Dictionary = _try_parse_json(response_body)
			sse.stream_error.emit(ByokError.from_response(response_code, parsed))
		else:
			sse.feed(response_body)
			sse.finish()
		http.queue_free()
	)

	var err: int = http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		sse.stream_error.emit(ByokError.network_error("HTTPRequest failed to start: %d" % err))

	return sse


func _parse_response(result: Array) -> Dictionary:
	var response_code: int = result[1]
	var body: PackedByteArray = result[3]

	var parsed: Dictionary = _try_parse_json(body)
	if response_code >= 400:
		return {"error": ByokError.from_response(response_code, parsed)}
	return parsed


func _try_parse_json(body: PackedByteArray) -> Dictionary:
	var json := JSON.new()
	var text: String = body.get_string_from_utf8()
	if json.parse(text) == OK and json.data is Dictionary:
		return json.data
	return {}
