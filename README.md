# Pawfire

A cozy multiplayer island, for the browser and as a program for Linux and Windows. Make your own cat, dog, fox, axolotl or one of nine other animals, walk around, chat, talk to those close by, fish and sit by the fire, by day and by night, on a big island with up to 100 players or at a camp of your own with up to 49 friends.

It's still early, and there's more to come.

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

It plays with a keyboard and mouse, a controller, or on a phone. The hints on screen follow whatever was used last.

| Key            | What it does                                                                                                         |
| -------------- | -------------------------------------------------------------------------------------------------------------------- |
| WASD or arrows | Walk. A short tap only turns, also while sitting, lying or dancing                                                   |
| Shift          | Run                                                                                                                  |
| Space          | Jump, or get up                                                                                                      |
| C              | Crouch. Hold it or press it again to crawl, and jump, run or press it once more to get up                            |
| Mouse, scroll  | Look around, zoom. Esc gives the cursor back                                                                         |
| Enter          | Chat. `/help` lists the commands, `@` finds names. `/` opens it with a command                                       |
| Q              | Emote wheel: hold, point and let go, or tap and click                                                                |
| 1 to 6         | Emotes, straight away. Again to stop, or to roll over                                                                |
| E              | Interact with whoever is next to you: pat, hug, whisper, add as a friend, block and more. Works like the emote wheel |
| Escape         | The menu: your character, your catches, camps, friends, the settings. Again to go back                               |
| F              | Do what's offered right there: light a fire, cook at it, fish, eat, take a floatie from the rack, or play at a table |
| R              | Accept a hug from someone with open arms, food that someone holds out to you, or an invitation to a party            |
| T              | Take out your lantern or torch, or put it away                                                                       |
| X              | Make a snowball where there's snow, and throw it                                                                     |
| V              | Talk to those close by, while held                                                                                   |
| B              | Talk to your party, while held                                                                                       |
| Tab            | See who is here and how good their connection is, while held                                                         |
| M              | The map of the island, with everyone on it                                                                           |
| P              | Hide all buttons, names and the chat for a picture. Again to have them back                                          |

The keys are the ones to start with, all but Escape, the arrows and the numbers can be changed in Settings > Controls.

With a controller, the left stick walks (a little push only turns) and the right one looks around. The other buttons are
listed in Settings > Controls. On a phone, the left thumb walks, the right one looks around, and two fingers zoom.

The big island has smaller camps to find: a grove, a meadow, a cove by the sea and a lookout, each with a way that leads there. Their
fires are out until someone lights them with F, and go out again a while after everyone has left. The one in the middle always burns.
Whoever gets stuck can go back to it, with 'Back to the fire' in the menu or `/respawn`. The tables with board games are only on the big island.

At the fire, F puts something on a stick: a marshmallow, stick bread, a sausage, corn, mushrooms, or the fish on your rod. It
takes 9 to 15 seconds to be just right, and burns if you forget it. Off the fire it can be eaten, or shared with someone
next to you.

Nearly everything can be typed as well: `/wave` and all other emotes, `/dance disco`, `/pat @name`, `/hug @name`, `/light`, `/floatie`,
`/snowball`, `/cook corn`, `/map`, `/players` and `/photo`. `/me looks at the stars` tells everyone what you do, `/afk` that you're away,
and `/roll` and `/flip` leave it to luck. `/camp` says which camp this is, `/camp` with a code goes to another one, and `/invite` copies the link. Whoever opens that is right at the camp, in the program if they have it open.

A day at the camp takes 20 minutes. `/time` in the chat tells what time it is, and `/time night`, `/time 18:30`, `/time stop`
or `/time go` changes it for everyone there. `/time Tokyo`, or another big city, lets the camp follow the real time there, and `/time here`
your own. The weather comes and goes by itself: `/weather` tells what it's like, and `/weather snow`,
`/weather blizzard`, `/weather rain`, `/weather storm`, `/weather fog`, `/weather cloudy` or `/weather clear` picks one for everyone.
Some nights have an aurora, and `/weather aurora` brings one up. `/weather stop` keeps it from changing and `/weather go` lets it go on. The seasons follow the calendar, with their
own colors and weather, and `/season` does the same for them: `spring`, `summer`, `fall`, `winter`, `valentines`, `easter`, `pride`, `halloween`, `christmas`, `newyear`,
`stop` and `go`.

`/gamerules` lists what goes on by itself and how fast: `timeCycle`, `dayMinutes`, `weatherCycle`, `weatherMinutes`,
`seasonCycle`, `seasonDays` and `auroras`. `/gamerules dayMinutes 60` makes a day an hour long, and `/gamerules seasonDays 3` brings a new
season every three days at the camp instead of following the calendar. `/gamerules auroras always` brings northern lights every night, in
any weather.

All of this is for the camp's owner, and in the menu as well, under Camp. With a database (see [Accounts](#accounts)) the camp is still
like that after the server has started again, and time has gone on meanwhile.

Settings > Graphics has what matters for slower computers, such as resolution, shadows, plants and frame rate.
If the game doesn't run smoothly and nothing was picked there yet, it goes down with the quality by itself.
The benchmark there plays through all kinds of places, weather and crowds, who write and talk too, by itself, in
about five minutes. Its report says how fast each of them ran, what every slow moment went to, and what each part of the game costs. With a problem
that only one device has, a copy of that is the best place to start.
Settings > View is about how you like to see the world: a time, weather and season of your own, brightness, colors, and light or dark menus.
Settings > Controls has the keys, how fast looking around and zooming go,
the field of view, looking up and down the other way around, and running with one press instead of holding a key. Controllers have a sensitivity, a dead zone,
vibration and swapped sticks there. On phones it's about the stick and the buttons: which thumb walks, whether the stick stays in its corner, and their size and visibility.

Everything makes a sound: steps on whatever is under them, bushes, water, the animals that are out, weather, menus and messages.
Some of it is made in code, and what's hard to make is recorded: [made/sounds](apps/godot/made/sounds/README.md) says where from.
Settings > Audio says how loud nature, steps, messages, menus and the music are. Single sounds, such as collar bells or waves, can be turned off there.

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
[apps/godot/tools/steam](apps/godot/tools/steam/README.md).

To try it on a phone in the same network, start `bun apps/godot/tools/serve.ts` after that, which needs Docker, and open port 5174 of your
computer on it, such as `https://192.168.1.20:5174`. The phone warns about the certificate once, as it's made on your computer: open it anyway,
and load it again if nothing happens.

## Camps

Everyone's camp is always open, and belongs to nobody. It's on a huge island, with room for 100 players.
Whoever signs in can make one camp of their own under Camps: its
name, how many fit in, whether it's on the list or only for those with an invite, and what the time and weather are like.
The list says whether there's voice chat and how big the island is, and shows its map.
Friends get there with its code of six letters and numbers or the link from Escape > Camp, also without an account unless the
owner only lets in players who have one.

Only its owner can change a camp: there, in the menu or with the commands above, or from anywhere under Your camp in the menu that
the game opens with. Going to another camp works from Escape > Other
camps. On a server without accounts there's only the one camp, and anyone there can change it.

## Islands

Every camp is on an island of its own, which is small, medium, large or huge, round, long, around a bay or with arms into the sea,
full of woods or mostly meadows. All have a lookout, a beach and a dock, and nearly all a river or a lagoon with a bridge. Docks are
as long as it takes to get to deep water, and larger islands have a big one where the sea is wide open. A number decides what an
island looks like, its seed: the same one always makes the same island of each size, down to the last tree. Large and huge ones have
smaller camps to find as well. Owners look through others on the map under Escape > Camp > Island and take everyone there, or type in
the seed of an island that they liked. `/seed` tells the one of this island, and `/seed new` or `/seed 123456` goes to another.

There are places to find, more of them on larger islands: an old tree with lanterns and a bench around it, a ring of standing stones,
a hot spring to sit in, a field of flowers, a grove of birches, a stranded boat and a lighthouse. Many islands have a tiny one next to
them with a fire and one of those places, which only those with a floatie get to.

Nothing of an island is stored or sent but its size and its seed. The server and every game grow it by themselves, from
[land.ts](packages/shared/src/land.ts) and [land.gd](apps/godot/game/shared/land.gd), with math that has the same result everywhere
([exact.ts](packages/shared/src/exact.ts)).

## Friends

Players with an account can be friends: interact with someone (E), find them in the list of players (Tab), or type `/friend add @name`.
Escape > Friends shows who is online and at which camp, to join them there or to invite them. At a camp that is only for those with
an invite, friends just see that someone is online. They see each other's characters, never the names at Discord.

Friends can write to each other from any camp, and from the menu that the game opens with: with Message under Friends, or with `/w @name`,
as for whispers to anyone at the same camp. It only gets to those who are online, and nothing of it is saved.

Players with an account can also block someone, from the same places or with `/block @name`. That keeps them out of your camp and hides what they write. The two can't pat or
hug each other or hear each other's voice, they can't ask to be friends either, and they aren't told. If it's a guest who is blocked, it lasts a day: the server knows them by an id their
game gives itself and by their IP address, which it only keeps in memory. That also keeps someone with a blocked account from coming back
as a guest.

## Parties

Up to 8 players can stay together in a party, at whichever camps they are. Guests can too, on servers that have accounts: the server knows
them by the random id their game made up, as it does for blocks. Party in the menu, also in the one that the game opens with, or `/party create` starts one, and
inviting someone does too: the interact wheel, the list of players and `/party invite @name` ask anyone at the same camp, and friends
wherever they are. The leader can also make it public (`/party public`, and `/party private` again). Then it shows under Escape > Party for
everyone, and anyone can join there or with `/party join @name`, except those the leader took out.

When the leader goes to another camp, or to the first one from the menu, everyone goes along, also to private ones, unless they have turned that off for themselves. The leader
can call everyone (`/party warp`), have someone else lead (`/party promote @name`), take someone out (`/party kick @name`) and end the party
(`/party disband`). Hold B to talk only to your party, or write to it with `/pc`, also from the menu
that the game opens with. Parties last as long as their members have the game open.

## Moderation

Whoever is listed in `DEVELOPERS` looks after the whole game, by their IDs at Discord (turn on Discord's Settings > Advanced > Developer
Mode, then right-click a name and copy the user ID). Developers pick game moderators under Escape > Game moderation > Tools, and only there: a
window says what it means for the whole game, and wants the name typed before it does anything. A shield beside their name shows who is one,
which nobody can fake. Everyone who looks after the game hears when someone is picked or removed.

Both warn, kick and ban: from writing, from talking or from the whole game, for an hour or for good, with a reason that the player gets to
read. That's in the interact wheel, in the list of players and under Escape > Game moderation, which also has what players reported, who plays at
which camp, and everything that was done. They can fly (G), be invisible (H), go to anyone at any camp (`/goto @name`) and bring someone at
the same camp to them (`/bring @name`). Nobody can do any of that to someone of their own rank or above. Only developers write to everyone
who plays (`/announce`), and decide on everyone's camp under Escape > Camp: its name and tags, voice chat, how many fit in, whether guests can come, and the time, weather and season.

Bans are for the account at Discord, so deleting the account at Pawfire doesn't end them, and coming back as a guest doesn't either. Guests are
known by the id their game made up, and by their IP address for a day, which is only kept in memory.

Everyone can report someone at the same camp. The report has what they wrote last, as far as whoever reports them could read it. Join unseen,
next to a report, takes whoever looks into it right next to that player, wherever they are, without anyone seeing it. If the report is about
the voice chat, they also hear those around them, until they show themselves, go somewhere else or the report is done. Otherwise nobody
hears anyone while they are invisible. Such a report also has what the player said in the voice chat a minute before and after it, if they said
anything: only their own voice, for game moderators to play until one of them is done with the report, and for two weeks at most.

Game moderation > History has everything they did for a year: warnings, kicks and bans, and who ended them, reports they dealt with, who was
picked and removed, announcements, changes to everyone's camp and where they were unseen.

Whoever runs the benchmark can share what it found. That says a lot about their device and nothing about who they are. Developers read those under
Escape > Game moderation > Tools. They stay for 90 days, and never more than the newest 200.

### At a camp

Owners can send players out of their camp, or keep them out until they let them in again under Camp > People. They can also pick up to ten
camp moderators among those who are there and have an account: in the interact wheel, in the list of players, under Camp > People or with
`/camp-moderator @name`. A tent beside their name shows who is one. That has nothing to do with the game moderators, and counts only at that
camp. Camp moderators send visitors out, keep them out and let them in again, and change the camp's name and tags, its time, weather and
season. Everything else stays with the owner, and nobody can do that to the owner, to each other or to those who look after the game.

Camp > History shows both of them who did what there in the last 90 days, and what it was like before.

## Privacy

Under Settings > Privacy, players with an account choose what their friends and their party see (the camp they are at, only that they are
online, or nothing), who can whisper to them and invite them to parties, and whether they take friend requests and invites to camps. It's
saved with their account and kept by the server, so a changed game can't get around it. Players at the same camp always see each other, a
party always knows who of it is playing, and whoever leads a party still takes it along.

The program also tells the Discord app on the same computer that someone plays Pawfire, as which animal, at which camp, how many are
there, what they're doing or where on the island they are, and how to join them. That page has switches for each of it. An invite-only camp keeps its name and its code, unless its owner
wants others to come. Other servers need another app at Discord for that, whose ID is in
[discord_status.gd](apps/godot/game/net/discord/discord_status.gd). `bun tools/discord/check.ts` in `apps/godot` tries it with a made-up
Discord.

## Voice chat

Players hear those who are close to them: from where they are on the screen, quieter the further away they are, and not at all from 20
meters on. Settings > Audio changes that to anything from 5 to 40 meters: how far you hear others, and how far they
hear you. Voices from further away aren't sent to anyone, not even to a changed game. A microphone beside someone's name shows that
theirs is on, and fills up with how loud they are. Hold V to talk, or keep the microphone on with Settings > Audio, where voice chat can be
turned off too. Owners can turn it off for their camp, where only parties hear each other then. The interact wheel (E), the list of players (Tab) and `/mute @name` turn off a single voice, and `/volume @name 50` makes it quieter or louder, up to 200. The microphone beside their name
stays, struck through, so you still see that they talk to others. The server keeps whom you have muted with your account.

On servers with accounts, only those who have one can talk: someone who bothers others would otherwise just be the next guest. Guests
hear everyone, though.

The game server remembers the last minute of what everyone says, for [reports](#moderation) about it. A program of its own
([listener.ts](apps/server/src/recorder/listener.ts)) is in every voice chat for that, unseen, and keeps it only in memory. Servers without
accounts don't have it. Players agree to it with the terms on the website, which the game links to wherever they sign in if it's built with
the website's address in `SITE_URL`. Recording people who haven't agreed is a crime in some countries.

It needs a [LiveKit](https://livekit.io) server, which passes the voices on. Without one, there's just no voice chat.
`docker compose -f compose.dev.yaml up -d` starts one for this computer. Add it to `apps/server/.env.local`:

```sh
LIVEKIT_URL=ws://localhost:7880
LIVEKIT_API_KEY=pawfire
LIVEKIT_API_SECRET=only-for-development-on-this-computer
```

For playing over the internet, give it keys of its own (`docker run --rm livekit/livekit-server generate-keys`) and set `LIVEKIT_URL` to the
`wss://` address at which browsers reach it. Port 7880 can be behind a reverse proxy, but 7881 (TCP) and 7882 (UDP) have to be reachable
directly, at the address in `node_ip`. The game server has to reach it as well: `LIVEKIT_INSIDE_URL` is the address for that, if it's another
one than for browsers.

## Website

`apps/web` is the website about the game, in Next.js: what there is to do, who runs it, the privacy text and the credits.

```sh
bun run dev:web
```

Open http://localhost:3001. Its settings are listed in [.env.example](apps/web/.env.example): where the game is, and who runs the website,
which the legal pages need. Put them into `apps/web/.env.local`. The addresses are built in, so they have to be there for
`bun run build` too.

### Its films and pictures

All of them are the real game, filmed by one command. After it has changed, this makes them anew, in about a quarter of an hour:

```sh
bun run films all
```

`bun run films` lists what there is, and names or how they begin make only those: `bun run films hero phone page-help`. The pictures that
links to the website show are made out of them, next to each page in `apps/web/src/app`, or only those with `bun run films share`. They're drawn in
[share.ts](branding/src/share.ts), which needs `bun install` in `branding/src` once. Look at all of it with `bun run dev:web` before committing. The next build of the website has them, and browsers load the new ones right away.

Who is in a film, what they do and where the camera is stands in [film.ts](apps/godot/tools/film/film.ts), which also says how to try
something without replacing what's there. It needs Linux with KDE's `kwin`, a graphics card, `ffmpeg` and Godot, and nothing of it is seen or
heard while it films.

### Its legal texts

They are in [apps/web/legal](apps/web/legal), and describe what this repository does: whoever runs a changed version, or runs it
elsewhere, has to go over them.

## How it's built

- `apps/godot`: the game, in Godot and GDScript, for browsers and as a program of its own. [PLAN.md](apps/godot/PLAN.md) says how it's put
  together. All models are made in code: the characters are sculpted from distance fields and painted by shaders. `tools/bakery` turns that
  into the files in `made`.
- `apps/server`: the game server, on Bun's WebSockets. It checks every move and passes on moves, chat and emotes.
- `apps/web`: the website, on its own.
- `packages/shared`: what the game and its server need to agree on: the shape of the islands, how players move, and the messages.

Players move on their own screen right away, and send their position 15 times a second. Others are shown 150 ms late, so
there is always a next position to move towards. Those who are far away are heard of less often, shown a little later and
drawn with fewer details, which is what lets a hundred of them be in one place.

The server listens on `HOST` (`localhost`) and `PORT` (`3002`). With `GAME_FILES` it hands out the version for browsers too, from that folder.
Otherwise, a reverse proxy has to send `/ws`, `/api`, `/link` and `/join` to it and everything else to those files. Set `PROXIES` to how many proxies there are in front of it (usually `1`), so
that it reads players' addresses from `X-Forwarded-For`: without it, blocked guests are only known by the id their game made up.

What it would take to get to consoles is in [docs/platforms.md](docs/platforms.md), which is from before the game was made in Godot.

## Put it online

[compose.yaml](compose.yaml) runs the game, the website, the database and, if you want one, the voice server. You need Docker and a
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

The game is at port 3002 and the website at 3001, both only for this machine: point the reverse proxy there. `/ws` needs
WebSockets, which some proxies have to be told. With voice chat, port 7880 needs an address as well, and 7881 (TCP) and 7882 (UDP) have to
be open to the internet.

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
# Who looks after the game, see Moderation: IDs at Discord, separated by commas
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

## Checks

```sh
bun run typecheck
bun run lint
bun run lint:classes
bun run format:check
bun test
bun run build
```

The game has tests of its own, in `apps/godot`. Some compare it with what the server's rules say, which the first line writes down:

```sh
bun tools/compare/all.ts
godot --headless --path . --script tests/looks.gd
```

The server's tests for accounts, friends and saved camps are skipped without a database. They need one of their own, as they empty it:

```sh
docker compose -f compose.dev.yaml exec database createdb -U pawfire pawfire_test
TEST_DATABASE_URL=postgres://pawfire:pawfire@localhost:5435/pawfire_test bun test
```
