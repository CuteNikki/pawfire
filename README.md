# Pawfire

A cozy multiplayer island for the browser. Make your own cat, dog, fox, axolotl or one of nine other animals, walk around, chat, fish and sit by the fire, by day and by night, with up to 12 friends.

It's still early: cooking, proximity voice chat, camps with
lobby codes and a bigger map are planned.

## Run it

You need [Bun](https://bun.sh).

```sh
bun install
bun run dev
```

Open http://localhost:5173 in two windows to see yourself from the other side.

It plays with a keyboard and mouse, a controller, or on a phone. The hints on screen follow whatever was used last.

| Key            | What it does                                                                                     |
| -------------- | ------------------------------------------------------------------------------------------------ |
| WASD or arrows | Walk. A short tap only turns, also while sitting, lying or dancing                               |
| Shift          | Run                                                                                              |
| Space          | Jump, or get up                                                                                  |
| Mouse, scroll  | Look around, zoom. Esc gives the cursor back                                                     |
| Enter          | Chat. `/help` lists the commands, `@` finds names                                                |
| Q              | Emote wheel: hold, point and let go, or tap and click                                            |
| 1 to 6         | Emotes, straight away. Again to stop, or to roll over                                            |
| E              | Interact with whoever is next to you: pat, hug, dance along, whisper. Works like the emote wheel |
| Escape         | The menu: your character, the settings, leaving. Again to go back                                |
| F              | Do what's offered right there, such as fishing, or taking a floatie from the rack by the dock    |
| R              | Accept a hug from someone with open arms                                                         |
| T              | Take out your lantern or torch, or put it away                                                   |
| Tab            | See who is here, while held                                                                      |

With a controller, the left stick walks (a little push only turns) and the right one looks around. The other buttons are
listed in Settings > Controls. On a phone, the left thumb walks, the right one looks around, and two fingers zoom.

For link previews with a picture, build it with the address it will be at: `PUBLIC_URL=https://example.com bun run build`.

To try it on a phone in the same network, start it with `LAN=1 bun run dev` and open the address it prints under
`Network`.

A day at the camp takes 20 minutes. `/time` in the chat tells what time it is, and `/time night`, `/time 18:30`, `/time stop`
or `/time go` changes it for everyone there. `/time Tokyo`, or another big city, lets the camp follow the real time there, and `/time here`
your own. The weather comes and goes by itself: `/weather` tells what it's like, and `/weather snow`,
`/weather rain`, `/weather storm`, `/weather fog`, `/weather cloudy` or `/weather clear` picks one for everyone.
Some nights have an aurora, and `/weather aurora` brings one up. `/weather stop` keeps it from changing and `/weather go` lets it go on. The seasons follow the calendar, with their
own colors and weather, and `/season` does the same for them: `spring`, `summer`, `fall`, `winter`, `christmas`,
`stop` and `go`.

`/gamerules` lists what goes on by itself and how fast: `timeCycle`, `dayMinutes`, `weatherCycle`, `weatherMinutes`,
`seasonCycle` and `seasonDays`. `/gamerules dayMinutes 60` makes a day an hour long, and `/gamerules seasonDays 3` brings a new
season every three days at the camp instead of following the calendar.

Settings in the menu has graphics settings for slower computers: resolution, shadows, plants and animals.

## How it's built

- `apps/web`: the game. Three.js draws the world (`src/game`), React and shadcn the interface (`src/ui`). All models are
  made in code: the characters are sculpted from
  distance fields (`sculpt.ts`, `cat-shapes.ts`) and painted by shaders (`cat-paint.ts`).
- `apps/server`: the game server, on Bun's WebSockets. It checks every move and passes on moves, chat and emotes.
- `packages/shared`: what both need to agree on: the island's shape, how players move, and the messages.

Players move on their own screen right away, and send their position 15 times a second. Others are shown 150 ms late, so
there is always a next position to move towards.

The server listens on `HOST` (`localhost`) and `PORT` (`3002`). Behind a reverse proxy, send `/ws` to it and everything
else to the built files in `apps/web/dist`.

## Checks

```sh
bun run typecheck
bun run lint
bun run lint:classes
bun run format:check
bun test
bun run build
```
