class_name ByokClient
extends Node
## Main BYOK SDK client for Godot 4.x.
##
## Add as a child node or enable the plugin to register as an autoload.
## All API methods are async — use [code]await[/code] to get results.
##
## [codeblock]
## var byok := ByokClient.new()
## byok.configure("byok_sk_...", "player_123")
## add_child(byok)
##
## var response: Dictionary = await byok.chat.create({
##     "messages": [{"role": "user", "content": "Hello blacksmith!"}],
##     "lorevault_entity_ref": "characters/blacksmith-thorn",
## })
## [/codeblock]

const DEFAULT_BASE_URL: String = "https://byok.gg"

## Chat completions (synchronous and streaming).
var chat: ByokChatAPI
## Player registration, profiles, highlights, spending, passport.
var players: ByokPlayersAPI
## Game event polling, acknowledgement, and world event ingest.
var events: ByokEventsAPI
## Per-player persistent state (markers, location, custom data).
var state: ByokStateAPI
## Player wallet balance and status.
var wallet: ByokWalletAPI

var _api_key: String = ""
var _base_url: String = DEFAULT_BASE_URL
var _default_user_id: String = ""
var _configured: bool = false


## Configure the client with your SDK API key.
##
## [code]api_key[/code]: Your SDK API key (e.g. "byok_sk_...").
## [code]default_user_id[/code]: Default user ID sent via X-Byok-User header.
## [code]base_url[/code]: Base URL of the BYOK API (defaults to "https://byok.gg").
func configure(api_key: String, default_user_id: String = "", base_url: String = DEFAULT_BASE_URL) -> void:
	_api_key = api_key
	_default_user_id = default_user_id
	_base_url = base_url.rstrip("/")
	_init_apis()
	_configured = true


## Shorthand constructor — create and configure in one call.
## You still need to add the returned node to the scene tree.
##
## [codeblock]
## var byok := ByokClient.create("byok_sk_...", "player_123")
## add_child(byok)
## [/codeblock]
static func create(api_key: String, default_user_id: String = "", base_url: String = DEFAULT_BASE_URL) -> ByokClient:
	var client := ByokClient.new()
	client.configure(api_key, default_user_id, base_url)
	return client


func _init_apis() -> void:
	chat = ByokChatAPI.new(_base_url, _api_key, _default_user_id, self)
	players = ByokPlayersAPI.new(_base_url, _api_key, _default_user_id, self)
	events = ByokEventsAPI.new(_base_url, _api_key, _default_user_id, self)
	state = ByokStateAPI.new(_base_url, _api_key, _default_user_id, self)
	wallet = ByokWalletAPI.new(_base_url, _api_key, _default_user_id, self)
