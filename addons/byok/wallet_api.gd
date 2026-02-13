class_name ByokWalletAPI
extends RefCounted
## Wallet endpoint: check player balance and status.

var _base_url: String
var _api_key: String
var _default_user_id: String
var _client: Node


func _init(base_url: String, api_key: String, default_user_id: String, client: Node) -> void:
	_base_url = base_url
	_api_key = api_key
	_default_user_id = default_user_id
	_client = client


## Get the current user's wallet info.
##
## GET /api/v1/wallet
##
## Returns: Dictionary with keys: id, balance_cents, held_cents, available_cents,
##          currency, status, quality_preference
func get_wallet(user_id: String = "") -> Dictionary:
	var uid: String = user_id if user_id != "" else _default_user_id
	var url: String = _base_url + "/api/v1/wallet"
	var headers: PackedStringArray = PackedStringArray([
		"Authorization: Bearer " + _api_key,
		"X-Byok-User: " + uid,
	])
	var http := HTTPRequest.new()
	_client.add_child(http)
	var err: int = http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return {"error": ByokError.network_error("HTTPRequest failed to start: %d" % err)}

	var result: Array = await http.request_completed
	http.queue_free()
	return _parse_response(result)


## Create a Stripe Checkout session for wallet top-up.
##
## POST /api/v1/wallet/checkout
##
## [code]amount_cents[/code]: Amount in cents (100-50000). e.g. 1000 = $10.00
## [code]success_url[/code]: Custom success redirect URL (optional).
## [code]cancel_url[/code]: Custom cancel redirect URL (optional).
##
## Returns: Dictionary with key: checkout_url (Stripe Checkout URL to open in browser/webview)
func checkout(amount_cents: int, success_url: String = "", cancel_url: String = "", user_id: String = "") -> Dictionary:
	var uid: String = user_id if user_id != "" else _default_user_id
	var url: String = _base_url + "/api/v1/wallet/checkout"
	var headers: PackedStringArray = PackedStringArray([
		"Authorization: Bearer " + _api_key,
		"X-Byok-User: " + uid,
		"Content-Type: application/json",
	])
	var body: Dictionary = {"amount_cents": amount_cents}
	if success_url != "":
		body["success_url"] = success_url
	if cancel_url != "":
		body["cancel_url"] = cancel_url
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
