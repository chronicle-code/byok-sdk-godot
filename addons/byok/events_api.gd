class_name ByokEventsAPI
extends RefCounted
## Game events: poll for notifications, acknowledge, and ingest world events.

var _base_url: String
var _api_key: String
var _default_user_id: String
var _client: Node


func _init(base_url: String, api_key: String, default_user_id: String, client: Node) -> void:
	_base_url = base_url
	_api_key = api_key
	_default_user_id = default_user_id
	_client = client


## Poll for unacknowledged game events.
##
## [code]params[/code] keys (all optional):
##   - since: String — ISO 8601 timestamp, only return events after this time
##
## Returns: Dictionary with key "events" (Array of event dictionaries).
func poll(params: Dictionary = {}, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/events"
	if params.has("since"):
		url += "?since=" + str(params["since"]).uri_encode()
	return await _get(url, user_id)


## Acknowledge a single event so it won't be returned again.
##
## POST /api/v1/events/:id/ack
func ack(event_id: String, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/events/" + event_id.uri_encode() + "/ack"
	return await _post(url, user_id, {})


## Batch-acknowledge multiple events at once.
##
## POST /api/v1/events/ack
func ack_batch(event_ids: Array, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/events/ack"
	return await _post(url, user_id, {"event_ids": event_ids})


## Ingest a game world event for deterministic processing (no AI cost).
##
## [code]request[/code] keys:
##   - event_type: String (required) — e.g. "world.kill", "world.discovery"
##   - payload: Dictionary (required) — event-specific data
##
## Returns: Dictionary with keys: processed, event_type, effects_count
func ingest(request: Dictionary, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/events/ingest"
	var body: Dictionary = {
		"event_type": request.get("event_type", ""),
		"payload": request.get("payload", {}),
	}
	return await _post(url, user_id, body)


func _auth_headers(user_id: String = "") -> PackedStringArray:
	var uid: String = user_id if user_id != "" else _default_user_id
	return PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + _api_key,
		"X-Byok-User: " + uid,
	])


func _get(url: String, user_id: String = "") -> Dictionary:
	var headers: PackedStringArray = _auth_headers(user_id)
	var http := HTTPRequest.new()
	_client.add_child(http)
	var err: int = http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return {"error": ByokError.network_error("HTTPRequest failed to start: %d" % err)}

	var result: Array = await http.request_completed
	http.queue_free()
	return _parse_response(result)


func _post(url: String, user_id: String, body: Dictionary) -> Dictionary:
	var headers: PackedStringArray = _auth_headers(user_id)
	var http := HTTPRequest.new()
	_client.add_child(http)
	var json_body: String = JSON.stringify(body) if body.size() > 0 else ""
	var err: int
	if json_body != "":
		err = http.request(url, headers, HTTPClient.METHOD_POST, json_body)
	else:
		err = http.request(url, headers, HTTPClient.METHOD_POST)
	if err != OK:
		http.queue_free()
		return {"error": ByokError.network_error("HTTPRequest failed to start: %d" % err)}

	var result: Array = await http.request_completed
	http.queue_free()
	return _parse_response(result)


func _parse_response(result: Array) -> Dictionary:
	var response_code: int = result[1]
	var body: PackedByteArray = result[3]
	var json := JSON.new()
	var text: String = body.get_string_from_utf8()
	if json.parse(text) == OK and json.data is Dictionary:
		if response_code >= 400:
			return {"error": ByokError.from_response(response_code, json.data)}
		return json.data
	if response_code >= 400:
		return {"error": ByokError.from_response(response_code, {})}
	if json.parse(text) == OK and json.data is Array:
		return {"data": json.data}
	return {"error": ByokError.parse_error("Response was not a JSON object")}
