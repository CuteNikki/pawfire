class_name ShaderKinds
extends RefCounted
# How everything in the world is drawn: with which shader, one at a time or many at once, and what has light and shadows of it, as each
# of that takes programs of its own on the graphics card. `tools/shaders/kinds.gd` goes through the whole game for it and writes it down,
# and `tests/shaders.gd` says when that has to run again.

const FILE := "res://made/shader-kinds.bytes"
const FOLDER := "res://game"
# Instead of a shader, for shadows of what isn't painted by itself
const NONE := ""
# What each corner has of quads, balls and all others that Godot makes itself
const SIMPLE := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV

class Kind:
	extends RefCounted
	# Where it is, or `NONE`
	var shader: String
	# Whether it's drawn as many copies
	var is_many := false
	# Whether it's more than a shadow, and whether it has one
	var is_seen := false
	var casts := false
	# Whether light falls on it at all
	var is_lit := false
	# All the layers something of it is on, as fires, lamps and their shadows leave some out
	var layers := 0
	# What the meshes are made of that are drawn with it, each as [what its corners make, what each of them has]: `Pipelines` needs one of each
	var makes: Array[Array] = []

	# Whether it's drawn once more for every lamp close to it
	func is_lit_by_lamps() -> bool: return is_lit and layers & Lamps.LIGHTS != 0

var all: Array[Kind] = []
var _known: Dictionary[String, Kind] = {}

static func read() -> ShaderKinds:
	var kinds := ShaderKinds.new()
	for about: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(FILE)):
		var kind := kinds._of(about.shader, about.many)
		kind.is_seen = about.seen
		kind.casts = about.casts
		kind.is_lit = about.lit
		kind.layers = int(about.layers)
		for make: Array in about.makes: kind.makes.append([int(make[0]), int(make[1])])
	return kinds

func write() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	all.sort_custom(func(a: Kind, b: Kind) -> bool: return a.shader < b.shader or a.shader == b.shader and a.is_many < b.is_many)
	file.store_line("[\n%s\n]" % ",\n".join(all.map(func(kind: Kind) -> String: return JSON.stringify({ shader = kind.shader, many = kind.is_many, seen = kind.is_seen, casts = kind.casts, lit = kind.is_lit, layers = kind.layers, makes = kind.makes }))))

func has(shader: String, is_many: bool) -> bool: return _known.has(_key(shader, is_many))

# Takes in everything there is below a node, whether it can be seen right now or not
func collect(from: Node) -> void:
	for node: GeometryInstance3D in from.find_children("*", "GeometryInstance3D", true, false):
		var mesh := _mesh_of(node)
		if node.material_override:
			add(node.material_override, node)
			continue
		for surface in mesh.get_surface_count() if mesh else 0:
			var own: Material = node.get_active_material(surface) if node is MeshInstance3D else mesh.surface_get_material(surface)
			add(own, node, surface)

static func _mesh_of(node: GeometryInstance3D) -> Mesh:
	if node is MeshInstance3D: return node.mesh
	if node is GPUParticles3D: return node.draw_pass_1
	return node.multimesh.mesh if node is MultiMeshInstance3D and node.multimesh else null

# What something has instead of its own material while it's between the camera and the player
func collect_clear(from: GivingWay) -> void: for thing in from.things: add(thing.clear, thing.node)

# Shadows alone may be of nothing in particular, which is null. It's for all surfaces of the mesh, or `only` for one.
func add(material: Material, from: GeometryInstance3D, only := -1) -> void:
	if not material or material is ShaderMaterial and material.shader.resource_path:
		var path: String = material.shader.resource_path if material else NONE
		var kind := _of(path, not from is MeshInstance3D)
		if from.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: kind.is_seen = true
		if from.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: kind.casts = true
		if material and "unshaded" not in material.shader.code: kind.is_lit = true
		kind.layers |= from.layers
		var mesh := _mesh_of(from)
		for surface in range(mesh.get_surface_count()) if mesh else []:
			var make := _make_of(mesh, surface)
			if only in [-1, surface] and make not in kind.makes: kind.makes.append(make)
	if material and material.next_pass: add(material.next_pass, from, only)

static func _make_of(mesh: Mesh, surface: int) -> Array:
	return [int(mesh.surface_get_primitive_type(surface)), int(mesh.surface_get_format(surface))] if mesh is ArrayMesh else [int(Mesh.PRIMITIVE_TRIANGLES), SIMPLE]

func _of(shader: String, is_many: bool) -> Kind:
	var key := _key(shader, is_many)
	if not _known.has(key):
		var kind := Kind.new()
		kind.shader = shader
		kind.is_many = is_many
		_known[key] = kind
		all.append(kind)
	return _known[key]

static func _key(shader: String, is_many: bool) -> String: return "%s %s" % [shader, is_many]

# All shaders of the game, for things in the world ("spatial") or for what lies over it ("canvas_item")
static func shaders(type: String, at := FOLDER) -> PackedStringArray:
	var found: PackedStringArray = []
	for name in ResourceLoader.list_directory(at):
		var path := at.path_join(name)
		if name.ends_with("/"): found.append_array(shaders(type, path.trim_suffix("/")))
		elif name.ends_with(".gdshader") and FileAccess.get_file_as_string(path).strip_edges().begins_with("shader_type %s;" % type): found.append(path)
	return found
