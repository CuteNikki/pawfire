# Pawfire beyond the browser

The game is made in Godot, so the same one runs in browsers and as a program for Windows and Linux. This is what other places want on
top of that. Prices and rules were looked up in December 2026.

## Steam

[100 dollars for each game, a page that says "coming soon" for at least two weeks, and 21 days of waiting after
paying](https://partner.steamgames.com/doc/gettingstarted/onboarding) for the first games. Valve wants the legal name, a bank account and
tax papers.

- **Updates** come from Steam there, so the game's own have to be off.
- **Signing in** goes through Steam: it hands the game a ticket that the server can check, so nobody has to type anything.
- **Steam Deck:** it asks for [a controller that can do everything, text of at least 9 pixels at 1280x800, and 30 frames a
  second](https://partner.steamgames.com/doc/steamdeck/compat). It also needs a keyboard on the screen for the chat and names, which Steam
  can open.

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
- Islands only use the exact math in [exact.ts](../packages/shared/src/exact.ts), so that any language gets the same island from the same seed.
- Everything has to work with a controller, and nothing may depend on hovering with a mouse.
- Accounts shouldn't be tied to Discord more than they are.
- Nothing may need a browser's window, such as pop-ups or links that leave the game.
