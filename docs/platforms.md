# Pawfire beyond the browser

What it takes to get to Steam, and to consoles such as the PlayStation. Looked up on 2026-12-25.

## In short

- **Steam and the Steam Deck: built, but not uploaded yet.** Since 2026-12-30, the game is made with Godot, and
  `apps/godot/export-steam.sh` makes a version of it that talks to Steam. What's left is in Steamworks:
  [apps/godot/tools/steam](../apps/godot/tools/steam/README.md). The website's privacy policy, terms and help have to be live with Steam in them
  before the server gets its `STEAM_KEY`, as that's what lets people sign in.
- **PlayStation, Xbox and Switch: the part that players see has to be built again**, in an engine that runs there. The
  server, what it says and hears, the islands, the shapes, the sounds and all the decisions stay.
- **Not now, though.** The game still changes every day, and doing everything twice from here on would slow it down.
  Godot's console tools become free in 2027, which is a good moment to look again.

## Steam

[GodotSteam](https://codeberg.org/godotsteam/godotsteam) connects the game to Steam. It's a library that Godot loads by itself, so the engine
stays the same, and only Steam's version has it: `game/net/steam` in `apps/godot`. It does nothing without Steam running.

1. **Updates** come from Steam alone. The program's own are off there, as Steam wants.
2. **Signing in with Steam** takes one press and nothing to type. An account can have Discord, Steam or both.
3. **Friends** see in Steam which camp someone is at, and "Join game" leads there. It follows the settings for the Discord status.
4. **Steam Deck:** it asks for [a controller that can do everything, text of at least 9 pixels at 1280x800, and 30 frames a
   second](https://partner.steamgames.com/doc/steamdeck/compat). `tests/steam_deck.gd` goes through every page of the menu with only a controller,
   and Steam's keyboard comes up wherever there's something to type into. What only a real one can show is how fast it is there.
5. **Not there:** inviting friends out of Steam's own list, and achievements.

What it costs: [100 dollars for each game, a page that says "coming soon" for at least two weeks, and 21 days of waiting
after paying](https://partner.steamgames.com/doc/gettingstarted/onboarding) for the first games. Valve wants the legal name,
a bank account and tax papers.

## Consoles

PlayStation and Switch have no way to run a game made for browsers:
["It currently doesn't seem possible to publish JavaScript games to PlayStation or Nintendo Switch."](https://www.webgamedev.com/publishing/consoles)
Others were in the same place:

- **Vampire Survivors** began in the browser and was [made anew in Unity, only because of the
  consoles](https://primagames.com/tips/vampire-survivors-1-7-0-patch-notes).
- **CrossCode** has a compiler of its own that turns its JavaScript into C++. That's a project by itself.

### Which engine

**Godot**, as things are today:

- It's free, and on 2026-12-04 its foundation got the console tools that [cost at least 800 dollars a year
  before](https://automaton-media.com/en/news/open-source-game-engine-godot-to-make-console-porting-tools-free-of-charge-eliminating-fees-of-at-least-800-per-year/). They
  become [free for everyone whom the console's maker lets in, some time in
  2027](https://godotengine.org/article/godot-foundation-receives-donation-of-console-porting-technology-from-w4-games/),
  with PlayStation 5 and Xbox Series first.
- Unity needs [its paid licence for consoles, about 2300 dollars a year for each
  person](https://oryn.dev/blog/godot-vs-unity).
- Unreal is made for a very different kind of picture, and is a lot for a small game.

No engine replaces the approval by Sony, Microsoft or Nintendo, their development hardware and their checks.

### What stays, and what doesn't

| Stays                                                      | Has to be built again                                  |
| ---------------------------------------------------------- | ------------------------------------------------------ |
| The server with camps, accounts, friends and parties       | Drawing: shaders, water, sky, weather, shadows         |
| The protocol, which is plain WebSockets                    | Moving the characters: poses, tails, ears, expressions |
| The rules in `packages/shared`, though written anew        | The interface                                          |
| Shapes and islands, which can be exported or made the same | Sound and voices                                       |

It would be months of work, not weeks. Consoles also want things that a browser game doesn't: signing in with the console's
account, blocking and reporting through it, and age ratings.

## What to keep in mind until then

Small habits that keep both ways open:

- Rules belong in `packages/shared` and on the server, not into what's drawn.
- Islands only use the exact maths in `exact.ts`, so that any language gets the same island from the same seed.
- Everything has to work with a controller, and nothing may depend on hovering with a mouse.
- Accounts shouldn't be tied to Discord more than they are.
- Nothing may need a browser's window, such as pop-ups or links that leave the game.
