# BYOK SDK for Godot 4.x

GDScript SDK for [BYOK](https://byok.gg) — AI-powered NPC dialogue, game events, and player intelligence for Godot games.

## Quick Start

1. Copy the `addons/byok/` folder into your Godot project's `addons/` directory.
2. Enable the plugin in **Project > Project Settings > Plugins** (or use it directly without the autoload).

### Direct usage (recommended)

```gdscript
extends Node

var byok: ByokClient

func _ready():
    byok = ByokClient.create("byok_sk_your_key_here")
    add_child(byok)

    # Register the player using device ID
    var reg = await byok.players.register({
        "device_id": OS.get_unique_id(),
        "display_name": "Hero"
    })
    print("User ID: ", reg.get("user_id"))
```

### Autoload (plugin mode)

If you enable the plugin, a `Byok` autoload is registered automatically. Configure it in your main scene:

```gdscript
func _ready():
    Byok.configure("byok_sk_your_key_here", "", "https://byok.gg")
```

## Player Registration

BYOK supports three authentication methods. Provide exactly one when registering:

```gdscript
# 1. Device ID — great for anonymous/mobile players
var result = await byok.players.register({
    "device_id": OS.get_unique_id(),
    "display_name": "Anonymous Hero"
})

# 2. Steam ID — for Steam-integrated games
var result = await byok.players.register({
    "steam_id": "76561198012345678",
    "display_name": "SteamPlayer"
})

# 3. External ID — for your own auth system
var result = await byok.players.register({
    "external_id": "player_abc_123",
    "external_provider": "my_game_auth",
    "display_name": "CustomPlayer"
})
```

The returned dictionary contains:
- `user_id` — the BYOK user ID (use this as `user_id` in subsequent calls)
- `created` — `true` if a new account was created, `false` if existing

## Chat Completions

### Standard (await)

```gdscript
var response: Dictionary = await byok.chat.create({
    "messages": [{"role": "user", "content": "Tell me about your finest sword."}],
    "lorevault_entity_ref": "characters/blacksmith-thorn",
    "quality_tier": "standard",
    "game_state": {"location": "market_square", "gold": 150},
    "user_id": player_user_id,
})

if response.has("error"):
    printerr("Chat error: ", response["error"])
else:
    var text: String = response["choices"][0]["message"]["content"]
    dialogue_box.display(text)
```

### Streaming (signals)

```gdscript
var stream: ByokSSEStream = byok.chat.stream({
    "messages": [{"role": "user", "content": "What news from the kingdom?"}],
    "lorevault_entity_ref": "characters/town-crier",
    "user_id": player_user_id,
})

stream.chunk_received.connect(func(content: String):
    dialogue_box.append_text(content)
)
stream.stream_completed.connect(func():
    dialogue_box.finish()
)
stream.stream_error.connect(func(error: ByokError):
    printerr("Stream error: ", error)
)
```

## Game Events

```gdscript
# Ingest a world event (deterministic processing, no AI cost)
var result = await byok.events.ingest({
    "event_type": "world.discovery",
    "payload": {"location": "ancient_ruins", "item": "enchanted_map"},
}, player_user_id)

# Poll for unacknowledged events
var poll_result = await byok.events.poll({}, player_user_id)
for event in poll_result.get("events", []):
    print("Event: ", event["event_type"])
    # Process the event...
    await byok.events.ack(event["id"], player_user_id)

# Batch acknowledge
await byok.events.ack_batch(["event_id_1", "event_id_2"], player_user_id)
```

## Player State

```gdscript
# Get current state
var state: Dictionary = await byok.state.get_state(player_user_id)
print("Location: ", state.get("location"))

# Update state (markers merge additively, custom data deep-merges)
var updated = await byok.state.update({
    "markers_activated": ["shrine_of_light"],
    "location": "forest_clearing",
    "custom": {"quest_progress": {"main": 3}},
}, player_user_id)
```

## Wallet

```gdscript
var wallet_info: Dictionary = await byok.wallet.get_wallet(player_user_id)
print("Available: ", wallet_info.get("available_cents"), " cents")
```

## Player Intelligence

```gdscript
# Behavioral profile (for adaptive difficulty)
var profile = await byok.players.get_profile(player_user_id)
print("Curiosity: ", profile["dimensions"]["curiosity"])

# Highlight reel
var highlights = await byok.players.get_highlights(player_user_id, {"limit": 10})

# Spending intelligence
var spending = await byok.players.get_spending(player_user_id)

# Cross-game passport
var passport = await byok.players.get_passport(player_user_id)

# Consent management
await byok.players.set_passport_consent(true, player_user_id)
```

## Error Handling

All methods return a `Dictionary`. On error, the dictionary contains an `"error"` key with a `ByokError` object:

```gdscript
var result = await byok.chat.create({
    "messages": [{"role": "user", "content": "Hello!"}]
})

if result.has("error"):
    var err: ByokError = result["error"]
    match err.status:
        401:
            print("Authentication failed: ", err.message)
        402:
            print("Payment required: ", err.message)
        429:
            print("Rate limited, retry after: ", err.retry_after, "s")
        _:
            print("Error: ", err)
else:
    # Success — use the response
    print(result["choices"][0]["message"]["content"])
```

## File Structure

```
addons/byok/
  plugin.cfg         — Godot addon metadata
  byok_plugin.gd     — Editor plugin (registers autoload)
  byok_client.gd     — Main client (extends Node)
  chat_api.gd        — Chat completions endpoint
  players_api.gd     — Registration, profiles, highlights, spending, passport
  events_api.gd      — Event polling, ack, and world event ingest
  state_api.gd       — Player state (markers, location, custom data)
  wallet_api.gd      — Wallet balance and status
  sse_stream.gd      — SSE parser for streaming responses
  byok_error.gd      — Error type
```

## Requirements

- Godot 4.x (tested with 4.2+)
- A BYOK SDK API key from [byok.gg](https://byok.gg)

## License

MIT
