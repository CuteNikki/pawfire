# How this project is built

Pawfire (`~/Code/pawfire`, three.js and TypeScript) is being rewritten in Godot 4.8. `PLAN.md` has the goal. This says how, so
that parts made at the same time fit together. **Pawfire itself is only read, never changed.**

## The rules

- **A complete rewrite.** No JavaScript runs in the game. GDScript everywhere, typed. Shapes that Pawfire makes with code may
  be converted once into Godot files by a tool in `tools/bakery` (Bun may import Pawfire's code there); what depends on an
  island's seed has to be worked out in GDScript.
- **It feels like Pawfire, but it's no exact copy** (Nikki, 2026-12-27: "if there is a better or more performant way to do any of
  this, we should try, even if the end result may not look the exact same"). Read the original for what there is and how it
  behaves, then do it the way that's best in Godot: its particles, shaders, shared pictures and shapes made beforehand come
  before copying what Pawfire does in code. Where the faster way looks a little different, take the faster way.
- **Exact is only what the server or other players have to agree on**: the land and its heights, movement, what comes out of a
  seed or the server's clock, and messages. That gets compared in numbers.
- Don't leave features out quietly: list what's missing, and what looks different on purpose.
- Look at pictures of both games next to each other (`tools/shot`, see its README): the same style, light, colors and outlines.
  Don't spend time on differences that nobody would notice while playing.
- **Fast on phones.** The browser on an iPhone is the slowest target: no per-frame loops over thousands of things in GDScript,
  as few draw calls as possible (MultiMesh, joined meshes), shaders for what moves by itself, nothing made anew every frame.
  Loading an island may take 2 seconds, spread over frames where possible.
- Compatibility renderer, one thread, no extensions in the browser.

## Writing

- Tabs, typed GDScript, `class_name` for everything others use, one class a file, `snake_case.gd`, one-line `if` where short.
- Short plain comments above what isn't obvious, saying why. No long dashes, no arrows, no curly quotes: `>` and `'` and `"`.
- No deprecated APIs. No magic numbers: named constants, as in the original.
- Text the player reads is the same as in Pawfire.

## Where things are

| Folder             | What                                                                                                   |
| ------------------ | ------------------------------------------------------------------------------------------------------ |
| `game/shared`      | The rules the server knows too: land, movement, time, weather, looks, messages (`packages/shared`)     |
| `game/net`         | The connection, the clock, others' motion                                                              |
| `game/characters`  | Animals: shapes, paint, faces, poses, clothes, what they hold                                          |
| `game/island`      | Everything that stands on or around an island: ground, sea, plants, buildings, fires, decorations      |
| `game/sky`         | Sun, moon, clouds, aurora, rain, snow, haze, lightning, particles in the air                            |
| `game/creatures`   | Birds, butterflies, fish and all the others                                                            |
| `game/doing`       | Fishing, cooking, snowballs, board games                                                               |
| `game/sound`       | Sounds and what plays them                                                                             |
| `game/ui`          | Theme, menus, chat, wheels, map, settings                                                              |
| `made`             | Files made by converters, never by hand. Compressed `.res` and `.scn`                                  |
| `tests`            | `godot --headless --path . --script tests/<name>.gd`, ends with exit code 0 or 1                       |

`main.gd`, `online.gd`, `convert.gd` and the scenes at the top are the old engine test. They go once `game/main.tscn` can do all that.

## Shared by everyone

- `Here.land` (`game/here.gd`) is the `Land` of the island the player is on.
- `game/light.gdshaderinc` works out all light and haze, for every shader in the world, to the same numbers as Pawfire. Read its
  top. `game/toon.gdshader` shows how to use it. Never use FOG, or Godot's own ambient light, fog and tone mapping.
- What glows or is only drawn over something (flames, water, clouds) is `unshaded`, with `ALBEDO` as the color on the screen:
  `screen(...)` turns linear colors into those. Blending happens in colors of the screen, as in Pawfire.
- The sun is a white `DirectionalLight3D` with energy 1, only for its shadows. A fire with shadows is a red `OmniLight3D`, the
  player's lamp a green one, both with `omni_attenuation = 0`. All others are pixels in the `lamps` picture.
- Global shader uniforms are in `project.godot`. `game/sky` sets those for light, haze and weather. Whoever needs another one adds
  it there, and says so.
- What's the front of a triangle is the other way around than in three.js. Everything else about space is the same: metres,
  y up, characters look along +z, `rotation.y` is yaw.
- Colors in Pawfire are sRGB hex, and linear once three.js has them. In shaders all math is linear: a color given as a uniform
  or from a picture has to go through `linear()` first, also with `source_color`. Corners and MultiMesh colors have linear ones.
- To check something in numbers: `bun tools/shot/pixel.ts <picture> 640,360 ...`.

## Working at the same time

Each part has its own worktree and branch (`~/Code/pawfire-godot-<part>`), and only changes its own folders, its own files in
`tests` and `tools/bakery`, and lines it adds to `project.godot`. One commit per finished step, by file name. Nothing is pushed.
Commit messages end with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
