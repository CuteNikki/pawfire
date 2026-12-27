extends Node3D
# A test of the engine: Pawfire's island and characters, alone or on a real Pawfire server, and how smoothly that runs.

const WALK := 3.6
const RUN := 6.4
const CROWDS := [0, 10, 30, 60, 99]
# Phones draw as many pixels as Pawfire does there: 1.5 for each of the page's
const PHONE_PIXELS := 1.5
const NEAR := 8.0
const JUMP := 6.8
const GRAVITY := 17.0
const LOG := 6
const LIVE := "wss://play.pawfire.xyz"
const EMOTES := ["wave", "cheer", "dance", "sit", "lie"]
const Online := preload("res://online.gd")
const FONT := preload("res://nunito.woff2")

var land: Dictionary
var island: Node3D
var me: Node3D
var others: Array[Dictionary] = []
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var yaw := 0.0
var pitch := 0.3
var facing := 0.0
var stick := { held = false, finger = 0, from = Vector2.ZERO, way = Vector2.ZERO }
# Where the looking finger was last. Godot's own `relative` mixes up fingers on the web when several move
var look := { held = false, finger = 0, at = Vector2.ZERO }
var label := Label.new()
var report := Label.new()
var gaps: Array[float] = []
var shown_at := 0.0
var last := 0
var measuring := false
var started := Time.get_ticks_msec()
var logs := false
var talks := false
var ring := Control.new()
var theme := Theme.new()
var folded := VBoxContainer.new()
var hop := Button.new()
var say_it := Button.new()
# The finger that holds the button to talk
var talker := { held = false, finger = 0 }
var copy := Button.new()
var online := Online.new()
var looks: Array
# What the player does while they stand, as online.gd keeps it for the others
var doing := { emote = "", began = false }
var rise := 0.0
var above := 0.0
var speed := 0.0
var talk := LineEdit.new()
var chat := Label.new()
var lines: Array[String] = []

func _ready() -> void:
	var file := FileAccess.open("res://made/land.res.bytes", FileAccess.READ)
	land = file.get_var()
	Engine.max_fps = 0
	island = load("res://made/island.scn").instantiate()
	add_child(island)
	looks = FileAccess.open("res://made/looks.res.bytes", FileAccess.READ).get_var()
	var bold := FontVariation.new()
	bold.base_font = FONT
	bold.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): 800 }
	theme.default_font = bold
	for kind in ["Button", "LineEdit"]:
		for state in ["normal", "hover", "pressed", "focus"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(0.17, 0.1, 0.13, 0.8 if state == "pressed" else 0.55)
			if state == "focus": box.draw_center = false
			box.set_corner_radius_all(10)
			box.content_margin_left = 12
			box.content_margin_right = 12
			theme.set_stylebox(state, kind, box)
	online.font = bold
	online.add_cat = add_cat
	for i in range(1, looks.size()): online.species[looks[i].species] = i
	online.welcomed.connect(func(pose: Dictionary) -> void:
		put(pose)
		yaw = facing + PI)
	online.corrected.connect(put)
	online.emoted.connect(func(emote: String) -> void: doing = { emote = emote, began = true })
	online.said.connect(hear)
	online.ended.connect(func(why: String) -> void: hear("", why))
	add_child(online)
	make_sky()
	make_sea()
	me = add_cat(0)
	var fire: Dictionary = land.fires[0]
	me.position = on_ground(land.spawn.x, land.spawn.z)
	facing = atan2(fire.x - me.position.x, fire.z - me.position.z)
	yaw = facing + PI
	camera.fov = 50
	camera.near = 0.1
	camera.far = 600
	add_child(camera)
	make_menu()
	get_viewport().size_changed.connect(fit)
	fit()
	print("ready after ", Time.get_ticks_msec() - started, " ms")
	var arguments := OS.get_cmdline_user_args()
	if "--online" in arguments: go_online("Godot program")
	talks = "--talk" in arguments
	logs = "--log" in arguments
	if "--measure" in arguments:
		await get_tree().create_timer(1.0).timeout
		await measure()
		get_tree().quit()

# Where the page came from, or the server on this computer
func address(scheme: String) -> String:
	if not OS.has_feature("web"):
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with("--server="): return "%s://%s" % [scheme, argument.trim_prefix("--server=")]
		return "%s://localhost:5175" % scheme
	var safe: bool = JavaScriptBridge.eval("location.protocol") == "https:"
	return "%s%s://%s" % [scheme, "s" if safe else "", JavaScriptBridge.eval("location.host")]

func go_online(by: String, where := address("ws")) -> void:
	set_crowd(0)
	online.join(where + "/ws", by, looks[0])

func put(pose: Dictionary) -> void:
	me.position = Vector3(pose.x, pose.y, pose.z)
	above = 0.0
	rise = 0.0
	facing = pose.yaw
	me.rotation.y = facing

func hear(who: String, text: String) -> void:
	lines.append(text if who == "" else "%s: %s" % [who, text])
	lines = lines.slice(-LOG)
	chat.text = "\n".join(lines)

func act(emote: String) -> void:
	if above > 0.0 or speed > 0.0: return
	doing = { emote = emote, began = true }
	online.tell({ type = "emote", emote = emote, seed = randi() % 1000 })

func jump() -> void:
	if above == 0.0 and rise == 0.0: rise = JUMP

# Others on the server are bots there, which everyone sees, also those in the browser
func ask_for(count: int) -> void:
	if not online.is_in():
		set_crowd(count)
		return
	var request := HTTPRequest.new()
	add_child(request)
	request.request_completed.connect(func(_result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void: request.queue_free())
	request.request("%s/bots?n=%d" % [address("http"), count])

func fit() -> void:
	var ratio := DisplayServer.screen_get_scale()
	var touch := DisplayServer.is_touchscreen_available() or OS.has_feature("web_ios") or OS.has_feature("web_android")
	get_viewport().scaling_3d_scale = minf(1.0, PHONE_PIXELS / ratio) if touch else 1.0
	get_window().content_scale_factor = ratio

func make_sky() -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#4f9fd6")
	sky.sky_horizon_color = Color("#cfe6f5")
	sky.ground_horizon_color = Color("#cfe6f5")
	sky.ground_bottom_color = Color("#6fb2cf")
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dce8f0")
	environment.ambient_light_energy = 0.42
	environment.fog_enabled = true
	environment.fog_light_color = Color("#cfe6f5")
	environment.fog_density = 0.0015
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun.light_color = Color("#fff0da")
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45
	sun.look_at_from_position(Vector3(20, 40, 40), Vector3.ZERO)
	add_child(sun)

func make_sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1200, 1200)
	var sea := MeshInstance3D.new()
	sea.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = load("res://sea.gdshader")
	sea.material_override = paint
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

func add_cat(number: int) -> Node3D:
	var cat: Node3D = load("res://made/cat%d.scn" % number).instantiate()
	add_child(cat)
	cat.get_node("Moves").play("idle")
	return cat

func height(x: float, z: float) -> float:
	var across := clampf((x + land.half) / land.step, 0, land.n - 1.001)
	var down := clampf((z + land.half) / land.step, 0, land.n - 1.001)
	var at := int(down) * int(land.n) + int(across)
	var a: float = lerpf(land.heights[at], land.heights[at + 1], fmod(across, 1.0))
	var b: float = lerpf(land.heights[at + land.n], land.heights[at + land.n + 1], fmod(across, 1.0))
	return lerpf(a, b, fmod(down, 1.0))

func is_blocked(x: float, z: float) -> bool:
	var across := roundi((x + land.half) / land.step)
	var down := roundi((z + land.half) / land.step)
	if across < 0 or down < 0 or across >= land.n or down >= land.n: return true
	return land.blocked[down * int(land.n) + across] == 1 or height(x, z) < -0.5

func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)

func play(cat: Node3D, what: String) -> void:
	var moves: AnimationPlayer = cat.get_node("Moves")
	if moves.current_animation != what: moves.play(what, 0.2)

func set_crowd(count: int) -> void:
	while others.size() > count: others.pop_back().cat.queue_free()
	var random := RandomNumberGenerator.new()
	var fire: Dictionary = land.fires[0]
	for i in range(others.size(), count):
		random.seed = i + 1
		var cat := add_cat(1 + i % (looks.size() - 1))
		var away := 3.2 + sqrt(i) * 1.1
		var turn := i * 2.399
		var other := { cat = cat, away = away, turn = turn, walks = i % 3 == 0, near = true }
		cat.position = on_ground(fire.x + cos(turn) * away, fire.z + sin(turn) * away)
		cat.rotation.y = atan2(fire.x - cat.position.x, fire.z - cat.position.z)
		var moves: AnimationPlayer = cat.get_node("Moves")
		moves.play("walk" if other.walks else ("dance" if i % 3 == 1 else "idle"))
		moves.advance(random.randf() * 2.0)
		others.append(other)
		show_level(other, false)

func show_level(other: Dictionary, near: bool) -> void:
	if other.near == near: return
	other.near = near
	var bones: Node = other.cat.get_node("Bones")
	for part in ["Body", "Line"]:
		bones.get_node(part + "0").visible = near
		bones.get_node(part + "1").visible = not near

func _process(seconds: float) -> void:
	var now := Time.get_ticks_usec()
	if last: gaps.append((now - last) / 1000.0)
	last = now
	if measuring: yaw += seconds * 0.5
	move(minf(seconds, 0.05))
	var fire: Dictionary = land.fires[0]
	for other in others:
		var cat: Node3D = other.cat
		if other.walks:
			other.turn += seconds * WALK / other.away
			cat.position = on_ground(fire.x + cos(other.turn) * other.away, fire.z + sin(other.turn) * other.away)
			cat.rotation.y = atan2(-sin(other.turn), cos(other.turn))
		show_level(other, cat.position.distance_squared_to(camera.position) < NEAR * NEAR)
	for id in online.others:
		var other: Dictionary = online.others[id]
		show_level(other, other.cat.position.distance_squared_to(camera.position) < NEAR * NEAR)
	var middle := me.position + Vector3(0, 0.9, 0)
	online.step_voices(me.position, yaw)
	if talks and online.voice == "ready": online.talk(true)
	say_it.text = "Talking" if online.is_talking else "Talk"
	say_it.visible = online.is_in()
	camera.position = middle + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * 5.2
	camera.position.y = maxf(camera.position.y, height(camera.position.x, camera.position.z) + 0.3)
	camera.look_at(middle)
	if not measuring and now - shown_at > 500_000 and gaps.size() > 5:
		label.text = "%s   %d others%s" % [summary(gaps), others.size() + online.others.size(), "   ping %.0f ms" % online.delay if online.is_in() and online.delay >= 0 else ""]
		if online.is_in() and online.voice != "ready": label.text += "\nvoice: " + online.voice
		if logs: print(Time.get_ticks_msec(), " ", label.text.replace("\n", "   "), "   voice ", online.voice, ", talks " if online.is_talking else ", quiet", ", hears ", online.talkers)
		gaps.clear()
		shown_at = now

func move(seconds: float) -> void:
	var way: Vector2 = stick.way
	if not talk.has_focus():
		way += Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		way += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	way = way.limit_length(1.0)
	var pace := way.length()
	speed = 0.0
	if pace >= 0.15:
		var runs: bool = pace > 0.92 and (stick.held or Input.is_physical_key_pressed(KEY_SHIFT))
		speed = RUN if runs else WALK * minf(1.0, pace * 1.2)
		var to := Vector2(way.x * cos(yaw) + way.y * sin(yaw), way.y * cos(yaw) - way.x * sin(yaw)).normalized() * speed * seconds
		if not is_blocked(me.position.x + to.x, me.position.z): me.position.x += to.x
		if not is_blocked(me.position.x, me.position.z + to.y): me.position.z += to.y
		facing = lerp_angle(facing, atan2(to.x, to.y), 1.0 - exp(-12.0 * seconds))
		me.rotation.y = facing
	var floor_at := height(me.position.x, me.position.z)
	if rise != 0.0 or above > 0.0:
		rise -= GRAVITY * seconds
		above = maxf(0.0, above + rise * seconds)
		if above == 0.0: rise = 0.0
		me.position.y = floor_at + above
	else: me.position.y = lerpf(me.position.y, floor_at, 1.0 - exp(-18.0 * seconds))
	if speed > 0.0 or above > 0.0: doing.emote = ""
	online.animate(me, speed, above == 0.0, false, doing)
	online.tell_pose(Vector3(me.position.x, floor_at + above, me.position.z), facing, speed, above == 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_V and not event.echo: online.talk(event.pressed)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE: jump()
		elif event.keycode == KEY_ENTER:
			folded.visible = true
			talk.grab_focus()
	if event is InputEventScreenTouch:
		if event.pressed and hop.get_global_rect().has_point(event.position): jump()
		elif event.pressed and say_it.visible and say_it.get_global_rect().has_point(event.position):
			talker = { held = true, finger = event.index }
			online.talk(true)
		elif talker.held and event.index == talker.finger:
			talker.held = false
			online.talk(false)
		elif event.pressed and event.position.x < get_viewport().get_visible_rect().size.x * 0.45 and not stick.held:
			stick = { held = true, finger = event.index, from = event.position, way = Vector2.ZERO }
		elif event.pressed: look = { held = true, finger = event.index, at = event.position }
		elif stick.held and event.index == stick.finger: stick = { held = false, finger = 0, from = Vector2.ZERO, way = Vector2.ZERO }
		elif look.held and event.index == look.finger: look.held = false
		ring.queue_redraw()
	elif event is InputEventScreenDrag:
		if stick.held and event.index == stick.finger:
			stick.way = ((event.position - stick.from) / 60.0).limit_length(1.0)
			ring.queue_redraw()
		elif look.held and event.index == look.finger:
			var moved: Vector2 = event.position - look.at
			look.at = event.position
			yaw -= moved.x * 0.006
			pitch = clampf(pitch + moved.y * 0.005, -0.1, 1.2)

func summary(all: Array[float]) -> String:
	var sorted := all.duplicate()
	sorted.sort()
	var total := 0.0
	for gap in sorted: total += gap
	return "%d FPS, 1%% low %d, slowest %.0f ms" % [roundi(1000.0 * sorted.size() / total), roundi(1000.0 / sorted[int((sorted.size() - 1) * 0.99)]), sorted[-1]]

func measure() -> void:
	if measuring: return
	measuring = true
	var results := ["Godot test %s, %s" % ["online" if online.is_in() else "alone", RenderingServer.get_video_adapter_name()], "%s, drawn at %.2f" % [get_window().size, get_viewport().scaling_3d_scale]]
	var there := online.others.size() if online.is_in() else 0
	for count in CROWDS:
		label.text = "Measuring with %d others" % count
		gaps.clear()
		ask_for(count)
		await get_tree().create_timer(3.0 if online.is_in() else 1.5).timeout
		var arriving: float = gaps.max()
		gaps.clear()
		var heard_before := online.heard
		await get_tree().create_timer(4.0).timeout
		var info := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var shown := online.others.size() if online.is_in() else others.size()
		results.append("%d others: %s, at first %.0f ms (%dk triangles, %d calls%s)" % [shown, summary(gaps), arriving, info / 1000, calls, ", %.1f KB/s, ping %.0f ms" % [(online.heard - heard_before) / 4096.0, online.delay] if online.is_in() else ""])
		report.text = "\n".join(results)
		report.visible = true
	ask_for(there)
	results.append("put back by the server: %d times" % online.corrections)
	measuring = false
	report.text = "\n".join(results)
	copy.visible = true
	print(report.text)

func make_menu() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func() -> void:
		if not stick.held: return
		ring.draw_circle(stick.from, 60, Color(1, 1, 1, 0.25))
		ring.draw_circle(stick.from + stick.way * 60, 26, Color(1, 1, 1, 0.7)))
	layer.add_child(ring)
	var box := VBoxContainer.new()
	box.theme = theme
	box.position = Vector2(16, 16)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	for text in [label, report]:
		text.add_theme_color_override("font_outline_color", Color(0.17, 0.1, 0.13))
		text.add_theme_constant_override("outline_size", 6)
		text.add_theme_font_size_override("font_size", 14)
	report.add_theme_font_size_override("font_size", 11)
	box.add_child(label)
	var fold := Button.new()
	fold.text = "Menu"
	fold.custom_minimum_size.y = 40
	fold.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(fold)
	folded.mouse_filter = Control.MOUSE_FILTER_IGNORE
	folded.visible = false
	fold.pressed.connect(func() -> void: folded.visible = not folded.visible)
	box.add_child(folded)
	var row := HBoxContainer.new()
	folded.add_child(row)
	for count in CROWDS:
		var button := Button.new()
		button.text = str(count)
		button.custom_minimum_size = Vector2(40, 40)
		button.pressed.connect(func() -> void: ask_for(count))
		row.add_child(button)
	var second := HBoxContainer.new()
	folded.add_child(second)
	var shade := Button.new()
	shade.text = "Shadows"
	shade.custom_minimum_size.y = 40
	shade.pressed.connect(func() -> void: sun.shadow_enabled = not sun.shadow_enabled)
	second.add_child(shade)
	var start := Button.new()
	start.text = "Measure"
	start.custom_minimum_size.y = 40
	start.pressed.connect(measure)
	second.add_child(start)
	copy.text = "Copy"
	copy.visible = false
	copy.custom_minimum_size.y = 40
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(report.text))
	second.add_child(copy)
	report.visible = false
	box.add_child(report)
	var third := HBoxContainer.new()
	folded.add_child(third)
	for emote in EMOTES:
		var button := Button.new()
		button.text = emote.capitalize()
		button.custom_minimum_size.y = 40
		button.pressed.connect(func() -> void: act(emote))
		third.add_child(button)
	talk.placeholder_text = "Say something"
	talk.max_length = 160
	talk.custom_minimum_size = Vector2(250, 40)
	talk.text_submitted.connect(func(text: String) -> void:
		if text.strip_edges() != "": online.tell({ type = "chat", text = text })
		talk.clear()
		talk.release_focus())
	folded.add_child(talk)
	chat.add_theme_color_override("font_outline_color", Color(0.17, 0.1, 0.13))
	chat.add_theme_constant_override("outline_size", 6)
	chat.add_theme_font_size_override("font_size", 14)
	chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chat.custom_minimum_size.x = 320
	box.add_child(chat)
	# Godot's own buttons only know the first finger, which may be walking
	for big in [[hop, "Jump", 48], [say_it, "Talk", 136]]:
		var button: Button = big[0]
		button.text = big[1]
		button.theme = theme
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.custom_minimum_size = Vector2(88, 72)
		button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		button.position -= Vector2(24, big[2])
		layer.add_child(button)
	for button in box.find_children("*", "Button", true, false) + [hop, say_it]: button.focus_mode = Control.FOCUS_NONE
	make_door(layer)

# The first thing to see: who to join as, or the test without a server
func make_door(layer: CanvasLayer) -> void:
	var middle := CenterContainer.new()
	middle.theme = theme
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(middle)
	var panel := PanelContainer.new()
	middle.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var called := LineEdit.new()
	called.text = "Godot player"
	called.max_length = 20
	called.custom_minimum_size = Vector2(240, 44)
	column.add_child(called)
	var enter := func(where: String) -> void:
		var by := called.text.strip_edges()
		go_online(by if by != "" else "Godot player", where)
		middle.queue_free()
	called.text_submitted.connect(func(_text: String) -> void: enter.call(address("ws")))
	var choices := [["Play online", enter.bind(address("ws"))], ["Only test the engine", middle.queue_free]]
	if not OS.has_feature("web"): choices = [["Play on the test server", enter.bind(address("ws"))], ["Play on pawfire.xyz", enter.bind(LIVE)], choices[1]]
	for choice in choices:
		var button := Button.new()
		button.text = choice[0]
		button.custom_minimum_size.y = 44
		button.pressed.connect(choice[1])
		column.add_child(button)
	if "--online" in OS.get_cmdline_user_args() or "--measure" in OS.get_cmdline_user_args(): middle.queue_free()
