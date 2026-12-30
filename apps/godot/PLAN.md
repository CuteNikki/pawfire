# Pawfire in Godot

Goal: everything Pawfire can do today, in Godot, for the browser, phones and Steam, and later perhaps consoles.

## How it's made

- **A complete rewrite in Godot.** None of Pawfire's JavaScript runs in it, not even hidden next to it.
- **Shapes are converted once** into Godot's own model files, as a model from Blender would be. `tools/bakery` does that. From then on they belong to this project, and the finished game knows nothing about where they came from.
- **Written in Godot:** everything else: poses, faces, movement, islands from a seed, shaders, sky, weather, water, menus, controls, sounds playing, and everything the player does.
- **The server stays as it is**, in TypeScript.

## How it's put together

- `game/main.gd` is the whole game: `Session` (who plays, what the server says), `World` (`game/play`: what there is to see and do), `Soundscape` (sounds, voices) and `GameUi` (`game/ui`). `PawfireGame` does what the interface asks for, `SessionBridge` shows it what the session knows.
- `bun tools/play.ts steps.ts` plays it in a hidden browser on a server of its own; `tools/bots.ts` fills the camp. `--frames` as an argument of the game says what each frame is spent on.
- `bun tools/serve.ts` lets others try it: http://localhost:5175/godot/, phones over https on port 5174. `export.sh` builds what it shows (`tools/web.sh`, as the server's image does), next to it in `build/next`, and `tools/publish.ts` then puts that in place while others play: everything but the page goes to `assets/`, named after its content, so browsers keep it, and the files of the two builds before stay for tabs that are open. The presets "Web with tests" are for tools only.
- After changes to shaders or Godot's version, `bun tools/play.ts tools/shaders/record.ts --release --cold` records again what browsers compile beforehand (7 minutes). `export.sh` says at its end when that's due (`tools/shaders/check.ts`).
- Programs draw with Vulkan, or OpenGL where there is none; browsers only have OpenGL. After something new is drawn, `tools/shaders/kinds.gd` writes down what it's made of (`tests/shaders.gd` says when), for `Pipelines` to have it ready at the start. `export.sh` translates the shaders beforehand, on a desktop that nobody sees (`tools/hidden.sh`), as that takes a graphics card.
- `tools/check.py game tests` says what doesn't parse. `tools/compare` writes down what the server's rules say, for the tests to compare with, and `tests/expected` has what the first Pawfire said. `tools/shot` takes pictures.

## Steps

Each one ends with something to play and compare next to Pawfire.

1. **Characters:** everyone's real look: animal, colors, pattern, face, clothes, hat, neckwear. Faces that blink and talk.
2. **Islands:** any camp's island from its seed, worked out in Godot, with collisions, paths, water, docks, bridges and shelters. Everyone's camp ships with the game.
3. **Sky and weather:** time of day, sun, moon, stars, aurora, clouds, rain, snow, storms, fog, puddles, footprints. Seasons and holidays with their decorations.
4. **Moving:** all animations, tails and ears, swimming and floatie, sitting on things, ducking, flying, game moderators' hiding.
5. **Doing:** campfires, cooking and eating, fishing and the collection, lantern and torch, snowballs, pats and hugs, board games.
6. **Sounds:** recordings and the ones made by code, saved as files, with volumes per kind.
7. **Menus:** home screen, look editor, chat with commands and mentions, wheels, map, player list, settings, keys, controllers, phones.
8. **People:** accounts through Discord, friends, blocking, parties, own camps, privacy, moderation and reports.
9. **Speed and size:** levels of detail, quality settings, benchmark, loading time on phones.
10. **Steam:** Windows and Linux builds, overlay, invites, signing in.

## Open

- The browser version loads 17.7 MB before the menu (11.0 of the game, 6.7 of the engine) and 10.9 MB more meanwhile, where Pawfire has 10 MB. An engine without what the game doesn't use would save the most now.
- Updates for the program: `boot/` runs before the game, asks the newest release at GitHub for `update.txt`, checks its signature, loads that build's game to `user://updates` and starts with it. Without a network, or if anything goes wrong, it starts with what it has, and a build that never gets to its menu isn't tried more than three times: the update before it is kept for that. Whatever was started within a day stays as well, as a program reads from its file for as long as it runs. Another engine, plugin or `project.godot` (`tools/needs.ts`) needs a whole new program, which it says with a link. Steam and consoles update by themselves, so it's off there. `bun tools/release.ts` makes everything for a release after `export.sh`. The key it signs with is in `~/.config/pawfire`, never in here: without it, programs that are out there can't be updated anymore.
- Voice: only those close by may get it. Done for Linux, and on Windows. It needs NodotProject/godot-livekit#34 (merged 2026-12-27), which v0.4.0 doesn't have yet. Until the next release the files for Windows come from the makers' run of "Build Release" for 27836d6f (Actions run 52161986337, which GitHub deletes after a while), and `export.sh` stops if a file can't do it. `tools/voice/plugin.sh` puts all of them where they belong. `tools/voice/check.ts` tries both, the one for Windows under Wine. No way for consoles yet.
- The status at Discord goes through the socket of its app, or its pipe on Windows. Godot only makes pipes in a folder of its own, so `DiscordLine` goes up from there with `..`, and looks first whether there is one, as Godot would make it otherwise. Tried with Node's pipes, which Discord uses, under Wine: `tools/discord/check.ts`. Discord's own window for signing in is only for testers until Discord approves an app.
- Macs: made on Linux, and nobody has tried it on a Mac yet. `tools/mac/template.sh` gets Godot's part for it once, and from then on `export.sh` makes `build/macos/Pawfire.app` for Apple silicon and Intel in one, signed without an account at Apple. So a Mac only opens it after a visit to its settings: `tools/mac/opening.txt`, which comes along in the download. An account ($99 a year) would end that, with `rcodesign` for signing on Linux. `tools/mac/check.ts` works out all hashes of the signature again. It draws with Metal, with Vulkan on Intel, and with OpenGL if neither works. Shaders for Metal can only be translated beforehand on a Mac, so the first start takes longer there. Its voices need the plugin's files for both kinds of Macs, which `tools/voice/plugin.sh` puts into one file each, as Godot would put them into the same place. That run's job for Apple silicon never got a machine at GitHub, so those come from another run of the same code. What a Mac still has to show: whether it starts, asks for the microphone, and hears it right after that or only the next time.
- The first Pawfire goes once this one runs online. Nothing needs it anymore: `tools/bakery/original` has the part of its code that shapes and sounds are made from.
