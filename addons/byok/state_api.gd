class_name ByokStateAPI
extends RefCounted
## Player state: markers, location, and custom persistent data.

var _base_url: String
var _api_key: String
var _default_user_id: String
var _client: Node


func _init(base_url: String, api_key: String, default_user_id: String, client: Node) -> void:
	_base_url = base_url
	_api_key = api_key
	_default_user_id = default_user_id
	_client = client


## Get the current player state for the authenticated game+user.
##
## GET /api/v1/state
##
## Returns: Dictionary with keys: markers_activated, location, custom
func get_state(user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/state"
	return await _get(url, user_id)


## Update player state. Markers are merged additively, custom data is deep-merged.
##
## POST /api/v1/state
##
## [code]request[/code] keys (all optional):
##   - markers_activated: Array[String] — markers to add
##   - location: String or null — current player location
##   - custom: Dictionary — custom key-value data (deep-merged)
##
## Returns: Dictionary with the updated state.
func update(request: Dictionary, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/state"
	return await _post(url, user_id, request)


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
	var err: int = http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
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
