extends ShotScene

func _ready() -> void:
	super()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/toon.gdshader")
	paint.set_shader_parameter("color", Color("#e5b36c"))
	for shape in [SphereMesh.new(), PlaneMesh.new()]:
		var node := MeshInstance3D.new()
		node.mesh = shape
		if shape is PlaneMesh: shape.size = Vector2(300, 300)
		else: node.position.y = 1.0
		node.material_override = paint
		add_child(node)
	if Shot.spec.time != "night": return
	# Only a fire with shadows, and the air of the night
	var night := { sun_light = Vector3(0.0783, 0.1089, 0.1974), air_above = Vector3(0.0314, 0.051, 0.1471), air_below = Vector3(0.0068, 0.0084, 0.0241), fire_at = Vector4(2, 1, 0, 14), fire_light = Vector4(4, 1.6, 0.5, 1.2) }
	for name in night: RenderingServer.global_shader_parameter_set(name, night[name])
	var fire := OmniLight3D.new()
	fire.position = Vector3(2, 1, 0)
	fire.omni_range = 14
	fire.omni_attenuation = 0
	fire.light_color = Color.RED
	fire.shadow_enabled = true
	add_child(fire)
