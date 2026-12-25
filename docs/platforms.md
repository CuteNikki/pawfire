# Pawfire beyond the browser

What it takes to get to Steam, and to consoles such as the PlayStation. Looked up on 2026-12-25.

## In short

- **Steam and the Steam Deck: keep the game as it is.** It goes into a window of its own with Electron, which comes with
  the same Chromium everywhere. No other engine is needed.
- **PlayStation, Xbox and Switch: the part that players see has to be built again**, in an engine that runs there. The
  server, what it says and hears, the islands, the shapes, the sounds and all the decisions stay.
- **Not now, though.** The game still changes every day, and doing everything twice from here on would slow it down.
  Godot's console tools become free in 2027, which is a good moment to look again.

## Steam

The game runs in Electron, and a library such as [steamworks.js](https://github.com/ceifa/steamworks.js/) or
[steamworks-ffi-node](https://github.com/ArtyProf/steamworks-ffi-node) connects it to Steam.

What has to be done:

1. **The app:** a window without the browser around it, full screen, a way to quit in the menu, and builds for Windows and
   Linux.
2. **Signing in with Steam.** Accounts only know Discord so far. Steam hands the game a ticket that the server can check,
   so nobody has to type anything. Players should be able to connect both to one account.
3. **Invites:** "Join game" in the friends list of Steam leads to a camp or a party, as links to camps do now.
4. **Steam Deck:** it asks for [a controller that can do everything, text of at least 9 pixels at 1280x800, and 30 frames a
   second](https://partner.steamgames.com/doc/steamdeck/compat). The controller, the hints and the text are there already.
   Missing is a keyboard on screen for the chat and names, which Steam can open.
5. **The overlay (Shift + Tab) is the risky part** with Electron: there are open reports about it
   [not showing](https://github.com/ceifa/steamworks.js/issues/97) or
   [getting stuck on Linux](https://github.com/ArtyProf/steamworks-ffi-node/issues/86). To be tried first, before anything
   is built around it.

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
