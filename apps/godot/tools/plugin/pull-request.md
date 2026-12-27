## What

Adds `LiveKitLocalParticipant.set_track_subscription_permissions(allow_all_participants, allowed_identities = [])`, natively and on the web. It chooses who may subscribe to the local participant's tracks: everyone, or only participants with the given identities.

```gdscript
# Only these two get our tracks, whatever others ask for
room.get_local_participant().set_track_subscription_permissions(false, ["alice", "bob"])
```

## Why

I'm using the plugin for proximity voice chat in a game. Clients only subscribe to players nearby, but without this a modified client can subscribe to anyone and listen in from across the map. LiveKit has the server enforce it, and both SDKs already support it. The plugin just didn't expose it.

## How

- **Native:** calls the C++ SDK's `setTrackSubscriptionPermissions`, through `call_sdk` like the methods around it.
- **Web:** calls livekit-client's `setTrackSubscriptionPermissions` through the bridge.
- Permissions are per participant. Allowing only some of a participant's tracks (`allowed_track_sids`) isn't exposed.
- Added to the API docs.

## Testing

- New integration test: with nobody allowed, the second room doesn't get the track. Once its identity is allowed, it does.
- New unit test for an unbound participant.
- **Linux (Godot 4.5):** integration 17/17. Unit 157/158: the failing one expects `LiveKitScreenCapture`, which I left out of my build (`screen_capture=no`).
- **Web (Emscripten 4.0.11, Godot 4.5, headless Chrome):** `test_web.sh` with the integration tests, 166 tests, no failures (3 pending).
- In the game (Godot 4.8, Linux), a far away client that subscribed to everything got silence, while one nearby heard the voice. With v0.4.0 both heard it.
- Not tested on Windows, macOS, Android or iOS.

Generated with [Claude Code](https://claude.com/claude-code)
