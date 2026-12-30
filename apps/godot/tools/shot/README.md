# Pictures of the game

- `bun tools/shot/godot.ts '<spec>' [res://scene.tscn]` photographs the game, or a scene of it, as `build/shots/<name>.png`.
- A spec is one object or a list of them, as JSON or a file with it: see `spec.ts`. Take several in one go, that's faster.
- The scene has a `Shot` node (`game/shot.gd`), reads `Shot.spec` and calls `Shot.aim(camera)`.
- `bun tools/shot/menus.ts home,settings` does the same for pages of the interface.
