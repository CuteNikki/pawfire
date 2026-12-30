extends "res://tests/checks.gd"
# A name with something right behind it has as much room as it needs, also once it's another one

func run() -> void:
	var box := MarginContainer.new()
	box.size = Vector2(400, 40)
	root.add_child(box)
	for name: String in ["Camp", "Everyone's camp by the river", "معسكر الجميع بجانب النهر", "Camp"]:
		H.fill(box, UiSnug.of(H.label(name, &"Title", { &"size_flags_horizontal": H.FILL }), H.icon(&"tent")))
		for i in 3: await process_frame
		var label: Label = box.find_children("*", "Label", true, false)[0]
		var needs := label.get_theme_font(&"font").get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
		is_true(label.size.x >= needs and label.size.x < needs + 3, "%s is %d wide and has %d" % [name, needs, label.size.x])
	box.queue_free()
	await process_frame
