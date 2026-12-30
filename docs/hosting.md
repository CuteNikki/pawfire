# Put Pawfire online

[compose.yaml](../compose.yaml) runs the game, the website, the database and, if you want one, the voice server. You need Docker and a
reverse proxy that serves two addresses over HTTPS.

```sh
cp .env.example .env
```

Fill in `.env`, which explains each setting, then start it. The same command updates it after a `git pull`:

```sh
export BUILD="$(git rev-list --count HEAD) $(git describe --always)"
docker compose up -d --build
```

`BUILD` is the number that the game shows on its loading screen. The first time takes a while, as it downloads
[Godot](https://godotengine.org), which makes the version for browsers. That needs nothing else on your machine.

The server changes its tables by itself when it starts with a newer version. An older one still runs on them, but doesn't know accounts from Steam:
if it bans or reports a player who only has Steam, that has no ID and counts for nobody. So after going back to a version from before signing in with Steam,
ban them once more with the newer one. Bans of players who have connected both Discord and Steam only count for Discord with the older one, and for both as
soon as the newer one starts.

The game is at port 3002 and the website at 3001, both only for this machine: point the reverse proxy there. `/ws` needs
WebSockets, which some proxies have to be told. With voice chat, port 7880 needs an address as well, and 7881 (TCP) and 7882 (UDP) have to
be open to the internet.

## Accounts

They need an app at Discord: [development.md](development.md#accounts) says how to make one. Its redirect is the address of your game with `/api/auth/discord/callback` at the end.

## Voice chat

For playing over the internet, give [LiveKit](https://livekit.io) keys of its own (`docker run --rm livekit/livekit-server generate-keys`) and set `LIVEKIT_URL` to the
`wss://` address at which browsers reach it. Port 7880 can be behind a reverse proxy, but 7881 (TCP) and 7882 (UDP) have to be reachable
directly, at the address in `node_ip`. The game server has to reach it as well: `LIVEKIT_INSIDE_URL` is the address for that, if it's another
one than for browsers.
