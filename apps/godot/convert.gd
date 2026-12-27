extends SceneTree
# Turns what was exported from Pawfire into Godot's own files: godot --path . --script convert.gd
var bytes: PackedByteArray
var base := 0

func open(path: String) -> Dictionary:
	bytes = FileAccess.get_file_as_bytes(ProjectSettings.globalize_path(path))
	var size := bytes.decode_u32(0)
	base = 4 + size
	return JSON.parse_string(bytes.slice(4, base).get_string_from_utf8())

func part(at: Array) -> PackedByteArray:
	return bytes.slice(base + int(at[0]), base + int(at[0]) + int(at[1]))

func turned(index: PackedInt32Array) -> PackedInt32Array:
	# Godot has the front on the other side
	for i in range(0, index.size(), 3):
		var one := index[i + 1]
		index[i + 1] = index[i + 2]
		index[i + 2] = one
	return index

func colors(from: PackedByteArray, alpha := PackedFloat32Array()) -> PackedColorArray:
	var all := PackedColorArray()
	all.resize(from.size() / 4)
	for i in all.size():
		all[i] = Color8(from[i * 4], from[i * 4 + 1], from[i * 4 + 2])
		if alpha.size(): all[i].a = 1.0 - alpha[i]
	return all

func matrix(m: Array) -> Transform3D:
	return Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]), Vector3(m[12], m[13], m[14]))

var materials := {}
func material_for(item: Dictionary, tinted: bool) -> ShaderMaterial:
	var key := str(item.line, item.both, item.color, tinted, item.width if item.line else 0)
	if not materials.has(key):
		var made := ShaderMaterial.new()
		made.shader = load("res://line.gdshader" if item.line else ("res://toon-both.gdshader" if item.both else "res://toon.gdshader"))
		made.set_shader_parameter("paint", Color8(int(item.color[0]), int(item.color[1]), int(item.color[2])))
		if item.line: made.set_shader_parameter("width", float(item.width))
		materials[key] = made
	return materials[key]

func _initialize() -> void:
	island()
	cats()
	quit()

func island() -> void:
	var info := open("res://raw/island.bin")
	var shapes := []
	for shape in info.shapes:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part(shape.position).to_vector3_array()
		if shape.has("normal"): arrays[Mesh.ARRAY_NORMAL] = part(shape.normal).to_vector3_array()
		arrays[Mesh.ARRAY_INDEX] = turned(part(shape.index).to_int32_array())
		shapes.append([arrays, colors(part(shape.color)) if shape.has("color") else null])
	var root := Node3D.new()
	root.name = "Island"
	var meshes := {}
	for item in info.items:
		var key := str(item.shape, item.colored)
		if not meshes.has(key):
			var arrays: Array = shapes[item.shape][0].duplicate()
			var tone = shapes[item.shape][1]
			if tone == null or not item.colored:
				tone = PackedColorArray()
				tone.resize(arrays[Mesh.ARRAY_VERTEX].size())
				tone.fill(Color.WHITE)
			arrays[Mesh.ARRAY_COLOR] = tone
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			meshes[key] = mesh
		var node: GeometryInstance3D
		if item.has("copies"):
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_colors = item.has("tints")
			many.mesh = meshes[key]
			many.instance_count = int(item.count)
			var from := part(item.copies).to_float32_array()
			var tints := part(item.tints) if item.has("tints") else PackedByteArray()
			var step := 16 if item.has("tints") else 12
			var into := PackedFloat32Array()
			into.resize(int(item.count) * step)
			for i in int(item.count):
				for row in 3:
					for column in 4: into[i * step + row * 4 + column] = from[i * 16 + column * 4 + row]
				if step == 16:
					var tint := Color8(tints[i * 4], tints[i * 4 + 1], tints[i * 4 + 2])
					into[i * step + 12] = tint.r; into[i * step + 13] = tint.g; into[i * step + 14] = tint.b; into[i * step + 15] = 1.0
			many.buffer = into
			node = MultiMeshInstance3D.new()
			node.multimesh = many
		else:
			node = MeshInstance3D.new()
			node.mesh = meshes[key]
		node.material_override = material_for(item, item.has("tints"))
		node.transform = matrix(item.matrix)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if item.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		node.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	print("island ", ResourceSaver.save(scene, "res://made/island.scn", ResourceSaver.FLAG_COMPRESS), " ", root.get_child_count())
	root.free()
	var ground := open("res://raw/land.bin")
	var kept := FileAccess.open("res://made/land.res.bytes", FileAccess.WRITE)
	kept.store_var({ half = ground.half, step = ground.step, n = int(ground.n), heights = part(ground.heights).to_float32_array(), blocked = part(ground.blocked), spawn = ground.spawn, fires = ground.fires, heading = ground.heading })
	kept.close()

func cats() -> void:
	var info := open("res://raw/cats.bin")
	var number := 0
	var looks := FileAccess.open("res://made/looks.res.bytes", FileAccess.WRITE)
	looks.store_var(info.cats.map(func(cat: Dictionary) -> Dictionary: return cat.look))
	looks.close()
	for cat in info.cats:
		var root := Node3D.new()
		root.name = "Cat"
		var skeleton := Skeleton3D.new()
		skeleton.name = "Bones"
		root.add_child(skeleton)
		skeleton.owner = root
		var skin := Skin.new()
		for i in int(cat.bones):
			skeleton.add_bone("b%d" % i)
			skin.add_bind(i, matrix(cat.rests[i]))
		var far := 0
		for level in cat.levels:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = part(level.position).to_vector3_array()
			arrays[Mesh.ARRAY_NORMAL] = part(level.normal).to_vector3_array()
			arrays[Mesh.ARRAY_INDEX] = turned(part(level.index).to_int32_array())
			arrays[Mesh.ARRAY_BONES] = part(level.bones).to_int32_array()
			arrays[Mesh.ARRAY_WEIGHTS] = part(level.weights).to_float32_array()
			arrays[Mesh.ARRAY_COLOR] = colors(part(level.color), part(level.fold).to_float32_array())
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, material_for({ line = false, both = false, color = [255, 255, 255], width = 0 }, false))
			for line in [false, true]:
				var shown := MeshInstance3D.new()
				shown.name = "%s%d" % ["Line" if line else "Body", far]
				shown.mesh = mesh
				shown.skin = skin
				skeleton.add_child(shown)
				shown.owner = root
				shown.skeleton = NodePath("..")
				if line:
					shown.material_override = material_for({ line = true, both = false, color = [43, 26, 33], width = 0.011 }, false)
					shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			far += 1
		var library := AnimationLibrary.new()
		for name in cat.moves:
			var move: Dictionary = cat.moves[name]
			var data := part(move.data).to_float32_array()
			var animation := Animation.new()
			animation.length = move.frames / info.fps
			animation.loop_mode = Animation.LOOP_NONE if move.once else Animation.LOOP_LINEAR
			for i in int(cat.bones):
				var path := NodePath("Bones:b%d" % i)
				var tracks := [animation.add_track(Animation.TYPE_POSITION_3D), animation.add_track(Animation.TYPE_ROTATION_3D), animation.add_track(Animation.TYPE_SCALE_3D)]
				for track in tracks: animation.track_set_path(track, path)
				for frame in int(move.frames):
					var at := (frame * int(cat.bones) + i) * 10
					var time: float = frame / info.fps
					animation.position_track_insert_key(tracks[0], time, Vector3(data[at], data[at + 1], data[at + 2]))
					animation.rotation_track_insert_key(tracks[1], time, Quaternion(data[at + 3], data[at + 4], data[at + 5], data[at + 6]).normalized())
					animation.scale_track_insert_key(tracks[2], time, Vector3(data[at + 7], data[at + 8], data[at + 9]))
			library.add_animation(name, animation)
		var player := AnimationPlayer.new()
		player.name = "Moves"
		root.add_child(player)
		player.owner = root
		player.add_animation_library("", library)
		var scene := PackedScene.new()
		scene.pack(root)
		print("cat ", number, " ", ResourceSaver.save(scene, "res://made/cat%d.scn" % number, ResourceSaver.FLAG_COMPRESS))
		root.free()
		number += 1
