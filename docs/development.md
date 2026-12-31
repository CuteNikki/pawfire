# Working on Pawfire

How the game itself works is in [game.md](game.md), and how to run it for others in [hosting.md](hosting.md).

## Run it

You need [Bun](https://bun.sh) for the server and [Godot 4.8](https://godotengine.org), called `godot` here, for the game.

```sh
bun install
bun run dev
```

That's the server. The game is started next to it, where the first line is only needed once:

```sh
godot --headless --path apps/godot --import
godot --path apps/godot
```

Start it twice to see yourself from the other side. It goes to the server at http://localhost:3002, or to another one with
`-- --server=http://localhost:4000` at the end. Godot complains about a library that's missing: the voice chat of the program needs
[godot-livekit](https://github.com/NodotProject/godot-livekit) in `apps/godot/addons/godot-livekit/bin`. Everything else works
without it.

## How it's built

- `apps/godot`: the game, in Godot and GDScript, for browsers and as a program of its own. [PLAN.md](../apps/godot/PLAN.md) says how it's put
  together. All models are made in code: the characters are sculpted from distance fields and painted by shaders. `tools/bakery` turns that
  into the files in `made`.
- `apps/server`: the game server, on Bun's WebSockets. It checks every move and passes on moves, chat and emotes.
- `apps/web`: the website, on its own. The folders in `src/components/site` are named after the page that
  shows something, but for `frame` (around every page), `media` (films and pictures) and `parts` (what several pages are made of).
- `packages/shared`: what the game and its server need to agree on: the shape of the islands, how players move, and the messages.
  Its folders are `land` (islands and what's on them), `sky`, `play` (moving, cooking, fishing, snowballs), `games` (at the tables), `people`,
  `camps` and `math`.

Players move on their own screen right away, and send their position 15 times a second. Others are shown 150 ms late, so
there is always a next position to move towards. Those who are far away are heard of less often, shown a little later and
drawn with fewer details, which is what lets a hundred of them be in one place.

The server listens on `HOST` (`localhost`) and `PORT` (`3002`). With `GAME_FILES` it hands out the version for browsers too, from that folder.
Otherwise, a reverse proxy has to send `/ws`, `/api`, `/link` and `/join` to it and everything else to those files. Set `PROXIES` to how many proxies there are in front of it (usually `1`), so
that it reads players' addresses from `X-Forwarded-For`: without it, blocked guests are only known by the id their game made up.

What Steam and consoles want is in [platforms.md](platforms.md).

## Accounts

Players can sign in with Discord to have their name, characters and catches on all their devices. Without an account, or on a
server without accounts, everything stays in the browser, or in the program's own folder. Of a Discord account, only the ID, name and picture are saved.

Accounts need a Postgres database and an app from Discord's
[Developer Portal](https://discord.com/developers/applications):

1. Start a database: `docker compose -f compose.dev.yaml up -d`
2. In the app's OAuth2 settings, add the redirect `http://localhost:3002/api/auth/discord/callback`
3. Create `apps/server/.env.local`:

```sh
DATABASE_URL=postgres://pawfire:pawfire@localhost:5435/pawfire
DISCORD_CLIENT_ID=
DISCORD_CLIENT_SECRET=
# Where the server is, which is also where browsers open the game
PUBLIC_URL=http://localhost:3002
# Who looks after the game, see Moderation in docs/game.md: IDs at Discord, separated by commas
DEVELOPERS=
```

The server creates its tables by itself.

### Signing in outside of a browser

The game as a program never sees a browser's cookies. It makes up a secret, sends its SHA-256 hash to
`POST /api/program-sign-in`, together with a port at which it listens on its own computer, and gets a code such as `BCDF-GHJK`. Then it
opens `/link?code=BCDF-GHJK` in the browser. Whoever is signed in there only presses Continue, and everyone else goes straight to Discord.
The server then sends the browser to `http://127.0.0.1:<port>/?grant=...`, where only a program on the same computer can get it, and with
that and its secret, the program gets its session from `POST /api/program-sign-in/session` as a cookie, once.

Without a browser on that computer, the player opens `/link` on another device and types in the code. The page there asks whether the
program shows the same code, and the program asks the server meanwhile whether they have said yes. All of that is over after ten minutes,
and it's only in memory. The app at Discord needs no other settings for it.

Knowing a code isn't enough to get into someone's account. Someone could still send a player the link of their own program: what the
browser hands over then never gets to that program, as it's on another computer. Where a code is typed in, the page says when the program is
in another network, and it takes no code from links on other websites.
Set `SITE_URL` to where the website is, for the page to link to the terms.

### Signing in with Steam

The version of the program for Steam (`apps/godot/export-steam.sh`) gets a ticket from the Steam on the same computer and sends it to
`POST /api/steam-sign-in`. The server asks Steam whose it is, with a Web API key that only publishers have, and signs them in. It's off
without `STEAM_APP_ID` and `STEAM_KEY`. Of a Steam account, only the ID is saved.

An account can have Discord, Steam or both. Whoever is signed in with one can connect the other, also there in the program: Steam with
another ticket (`PUT /api/account/steam`), and Discord with the browser, which brings the program what it takes, as for signing in. If the
other one has an account already, nothing changes, and the game says so: two accounts never become one. A ban counts for both from then on.
The browser also says when nobody comes back from Discord, in the same way, and the program stops waiting once the link is over.

Under Escape > Account, whoever has both can disconnect either of them (`DELETE /api/account/discord` or `/steam`), but never the last one, as
nobody could get into the account then. Whoever is signed in stays so, on all devices. Bans keep both IDs, and nothing can be disconnected
while one is on.

Signing out ends the connection of that very session to the camp (`endLines` in `apps/server/src/index.ts`), as somebody else may sit there
by then. The game comes back to the same camp as a guest. The same account on another device stays signed in. Every ten minutes, the server
also looks for sessions that have run out meanwhile.

## Voice chat

It needs a [LiveKit](https://livekit.io) server, which passes the voices on. Without one, there's just no voice chat.
`docker compose -f compose.dev.yaml up -d` starts one for this computer. Add it to `apps/server/.env.local`:

```sh
LIVEKIT_URL=ws://localhost:7880
LIVEKIT_API_KEY=pawfire
LIVEKIT_API_SECRET=only-for-development-on-this-computer
```

## Commands in the chat

Everything the game knows about a command is in its entry, in one of the files in
[game/ui/chat/commands](../apps/godot/game/ui/chat/commands): how it's called, what it does and what comes after it. Reading, suggestions, hints,
"Did you mean" and `/help` all come from that, so a new one is a new entry and nothing else:

```gdscript
Command.new("volume", ["vol"], "How loud you hear them", {
	options = [PersonOption.new({ goes_on = true }), NumberOption.new(&"percent", "Volume", 0, 200, { is_optional = true })],
	ask = _tell_volume, run = _set_volume,
}),
```

- The file is the group that it's in, for `/help` and the website: `people_commands.gd`, `fun_commands.gd` and so on. The groups are in `commands.gd`.
- Then comes its name, other names that it has, and what it does, in a few words without a full stop.
- `options` are what comes after it: someone (`PersonOption`), one of some words (`WordOption`), a number, a time, a message and others. Each
  reads what's typed, suggests how it could go on and says what to write. `run` gets their values by their names, such as `asked.to` and `asked.percent`.
- A `PersonOption` with something after it needs `goes_on = true`. Without that, whatever comes after the name is a mistake, as it may belong to
  the longer name of someone who isn't there.
- `subs` is for one that does several things, such as `/party`: commands of their own again.
- `ask` is what it tells if its last option is left out. What else there is to set is explained at the top of
  [command.gd](../apps/godot/game/ui/chat/commands/command.gd), such as who may use it (`rank`), and whether it works in the menu (`in_menu`).
- Set `is_public` if everyone reads what comes of it as something the player says, such as `/me`. It's refused then while only someone or the
  party can read what's written, so nothing gets to everyone by mistake.

These write down what all of them do now. Look at what has changed in the files before you commit them:

```sh
cd apps/godot
godot --headless --path . --script tests/command_list.gd -- --write
godot --headless --path . --script tests/command_table.gd -- --write
```

The first list is also what the website's guide is compared with. `bun test` says what's missing in
[guide.ts](../apps/web/src/content/guide.ts), where the texts for the website are.

## Website

`apps/web` is the website about the game, in Next.js: what there is to do, who runs it, the privacy text and the credits.

```sh
bun run dev:web
```

Open http://localhost:3001. Its settings are listed in [.env.example](../apps/web/.env.example): where the game is, and who runs the website,
which the legal pages need. Put them into `apps/web/.env.local`. The addresses are built in, so they have to be there for
`bun run build` too.

### Its films and pictures

All of them are the real game, filmed by one command. After it has changed, this makes them anew, in about a quarter of an hour:

```sh
bun run films all
```

`bun run films` lists what there is, and names or how they begin make only those: `bun run films hero phone page-help`. The pictures that
links to the website show are made out of them, next to each page in `apps/web/src/app`, or only those with `bun run films share`. They're drawn in
[share.ts](../branding/src/share.ts), which needs `bun install` in `branding/src` once. Look at all of it with `bun run dev:web` before committing. The next build of the website has them, and browsers load the new ones right away.

Who is in a film, what they do and where the camera is stands in [film.ts](../apps/godot/tools/film/film.ts), which also says how to try
something without replacing what's there. It needs Linux with KDE's `kwin`, a graphics card, `ffmpeg` and Godot, and nothing of it is seen or
heard while it films.

### Its legal texts

They are in [apps/web/legal](../apps/web/legal), and describe what this repository does: whoever runs a changed version, or runs it
elsewhere, has to go over them.

## Export it

The version for browsers needs Godot's export templates. This makes it, and starts a server that hands it out at http://localhost:3002:

```sh
GODOT=godot apps/godot/tools/web.sh build/web
GAME_FILES=../godot/build/web bun run dev
```

It ends up in `apps/godot/build/web`. For link previews with a picture, make it with the address it will be at:
`PUBLIC_URL=https://example.com`, in front of the first line.

`apps/godot/export.sh` makes that one and the programs for Linux and Windows, all in `apps/godot/build`. It looks for Godot at
`~/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`, and stops if shaders have changed since they were last tried.

`apps/godot/export-steam.sh` makes the version for Steam. How it's set up there and uploaded is in
[apps/godot/tools/steam](../apps/godot/tools/steam/README.md).

To try it on a phone in the same network, start `bun apps/godot/tools/serve.ts` after that, which needs Docker, and open port 5174 of your
computer on it, such as `https://192.168.1.20:5174`. The phone warns about the certificate once, as it's made on your computer: open it anyway,
and load it again if nothing happens.

## Checks

```sh
bun run typecheck
bun run lint
bun run lint:classes
bun run format:check
bun test
bun run build
```

The game has tests of its own. This runs all of them, which takes a few minutes, or only those that are named:

```sh
bun apps/godot/tools/test.ts
bun apps/godot/tools/test.ts looks chat
```

Each gets a folder for its settings of its own. Whoever starts `run-session.ts` or `run-accounts.ts` in `tools/compare` without it should set
`XDG_DATA_HOME` to one, as two of them in the same folder disturb each other.

The server's tests for accounts, friends and saved camps are skipped without a database. They need one of their own, as they empty it:

```sh
docker compose -f compose.dev.yaml exec database createdb -U pawfire pawfire_test
TEST_DATABASE_URL=postgres://pawfire:pawfire@localhost:5435/pawfire_test bun test
```

GitHub runs all of it for every push and pull request: [checks.yml](../.github/workflows/checks.yml).
