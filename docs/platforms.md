# Pawfire beyond the browser

The game is made in Godot, so the same one runs in browsers and as a program for Windows and Linux. This is what other places want on
top of that. Prices and rules were looked up in December 2026.

## Steam

**It's built, but not uploaded yet.** `apps/godot/export-steam.sh` makes a version of the game that talks to Steam. What's left is in
Steamworks: [apps/godot/tools/steam](../apps/godot/tools/steam/README.md). The website's privacy policy, terms and help have to be live with
Steam in them before the server gets its `STEAM_KEY`, as that's what lets people sign in.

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

On 2026-12-04, Godot's foundation got the console tools that [cost at least 800 dollars a year
before](https://automaton-media.com/en/news/open-source-game-engine-godot-to-make-console-porting-tools-free-of-charge-eliminating-fees-of-at-least-800-per-year/). They
become [free for everyone whom the console's maker lets in, some time in
2027](https://godotengine.org/article/godot-foundation-receives-donation-of-console-porting-technology-from-w4-games/), with PlayStation 5 and
Xbox Series first. That's a good moment to look again.

Nothing replaces the approval by Sony, Microsoft or Nintendo, their development hardware and their checks. Consoles also want things that
other places don't: signing in with the console's account, blocking and reporting through it, and age ratings. And there's no way yet to
have voices there, see [PLAN.md](../apps/godot/PLAN.md).

## What to keep in mind until then

- Rules belong in `packages/shared` and on the server, not into what's drawn.
- Islands only use the exact math in [exact.ts](../packages/shared/src/math/exact.ts), so that any language gets the same island from the same seed.
- Everything has to work with a controller, and nothing may depend on hovering with a mouse.
- Accounts shouldn't be tied to Discord more than they are.
- Nothing may need a browser's window, such as pop-ups or links that leave the game.
