# Pictures of both games from the same spot

- `bun tools/shot/pawfire.ts '<spec>'` photographs Pawfire, `bun tools/shot/godot.ts '<spec>' [res://scene.tscn]` the Godot
  version, and puts both next to each other as `build/shots/<name>.png`: Pawfire left, Godot right.
- A spec is one object or a list of them, as JSON or a file with it: see `spec.ts`. Take several in one go, that's faster.
- In Godot, the scene has a `Shot` node (`game/shot.gd`), reads `Shot.spec` and calls `Shot.aim(camera)`.
- Pawfire comes from `build/reference`. To make it again, in `apps/game`:
  `bun --bun vite build --mode phone --outDir ../godot/build/reference --emptyOutDir`
