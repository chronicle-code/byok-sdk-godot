class_name ByokPlayersAPI
extends RefCounted
## Player registration, profiles, highlights, spending, and passport endpoints.

var _base_url: String
var _api_key: String
var _default_user_id: String
var _client: Node


func _init(base_url: String, api_key: String, default_user_id: String, client: Node) -> void:
	_base_url = base_url
	_api_key = api_key
	_default_user_id = default_user_id
	_client = client


## Register a player using one of three auth methods.
##
## [code]request[/code] keys (provide exactly one auth method):
##   - steam_id: String — Steam ID (e.g. "76561198...")
##   - device_id: String — device/anonymous UUID (e.g. OS.get_unique_id())
##   - external_id: String + external_provider: String — custom game auth
##   - display_name: String (optional)
##
## Returns: Dictionary with keys: user_id, created
func register(request: Dictionary) -> Dictionary:
	var url: String = _base_url + "/api/v1/users/register"

	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + _api_key,
	])

	var body: Dictionary = {}
	if request.has("steam_id"):
		body["steam_id"] = request["steam_id"]
	elif request.has("device_id"):
		body["device_id"] = request["device_id"]
	elif request.has("external_id") and request.has("external_provider"):
		body["external_id"] = request["external_id"]
		body["external_provider"] = request["external_provider"]
	if request.has("display_name"):
		body["display_name"] = request["display_name"]

	return await _post(url, headers, body)


## Get a player's behavioral profile for adaptive difficulty.
##
## GET /api/v1/players/:id/profile
func get_profile(player_id: String, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/players/" + player_id.uri_encode() + "/profile"
	return await _get(url, user_id)


## Get a player's highlight reel.
##
## [code]params[/code] keys (all optional):
##   - limit: int — max highlights (server default: 50, max: 200)
##   - since: String — ISO 8601 timestamp filter
func get_highlights(player_id: String, params: Dictionary = {}, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/players/" + player_id.uri_encode() + "/highlights"
	var query_parts: PackedStringArray = PackedStringArray()
	if params.has("limit"):
		query_parts.append("limit=" + str(params["limit"]))
	if params.has("since"):
		query_parts.append("since=" + str(params["since"]).uri_encode())
	if query_parts.size() > 0:
		url += "?" + "&".join(query_parts)
	return await _get(url, user_id)


## Get a player's spending intelligence — narrative-value breakdown.
##
## GET /api/v1/players/:id/spending
func get_spending(player_id: String, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/players/" + player_id.uri_encode() + "/spending"
	return await _get(url, user_id)


## Get a player's cross-game passport.
##
## GET /api/v1/passport/:user_id
func get_passport(target_user_id: String, user_id: String = "") -> Dictionary:
	var url: String = _base_url + "/api/v1/passport/" + target_user_id.uri_encode()
	return await _get(url, user_id)


## Grant or revoke cross-game passport sharing consent.
##
## POST /api/v1/passport/consent
func set_passport_consent(consent: bool, user_id: String = "") -> Dictionary:
	var uid: String = user_id if user_id != "" else _default_user_id
	var url: String = _base_url + "/api/v1/passport/consent"
	var headers: PackedStringArray = _auth_headers(uid)
	return await _post(url, headers, {"consent": consent})


func _auth_headers(user_id: String = "") -> PackedStringArray:
	var uid: String = user_id if user_id != "" else _default_user_id
	return PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + _api_key,
		"X-Byok-User: " + uid,
	])


func _get(url: String, user_id: String = "") -> Dictionary:
	var uid: String = user_id if user_id != "" else _default_user_id
	var headers: PackedStringArray = _auth_headers(uid)
	var http := HTTPRequest.new()
	_client.add_child(http)
	var err: int = http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return {"error": ByokError.network_error("HTTPRequest failed to start: %d" % err)}

	var result: Array = await http.request_completed
	http.queue_free()
	return _parse_response(result)


func _post(url: String, headers: PackedStringArray, body: Dictionary) -> Dictionary:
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
