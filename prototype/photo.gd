extends Control
## Photo mode: the game stands still, the camera flies free. P or the back button of a controller, or from the menu. The pictures go to the
## user's pictures folder. Everything it changes for a picture is put back on leaving.

const REACH := 20.0                                        # metres from where one began
const GRADE := """shader_type canvas_item;
uniform float edges = 0.0;
uniform float grain = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.05, 0.95) * 2.0;
	float dark = smoothstep(0.35, 1.5, dot(p, p)) * edges;
	float n = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	float g = n * grain * 0.22;
	COLOR = vec4(vec3(step(0.0, g)), 1.0 - (1.0 - dark) * (1.0 - abs(g)));
	COLOR.rgb *= (1.0 - dark);
}
"""
const LOOKS := [["None", null], ["Warm", [Color(0.02, 0.0, 0.0), Color(0.56, 0.49, 0.41), Color(1.0, 0.95, 0.85)]], ["Cold", [Color(0.0, 0.01, 0.03), Color(0.42, 0.5, 0.57), Color(0.88, 0.96, 1.0)]],
	["Black and white", [Color(0, 0, 0), Color(0.5, 0.5, 0.5), Color(1, 1, 1)]], ["Old photograph", [Color(0.05, 0.03, 0.01), Color(0.55, 0.47, 0.37), Color(0.98, 0.93, 0.82)]],
	["Night vision", [Color(0.0, 0.03, 0.0), Color(0.12, 0.62, 0.16), Color(0.7, 1.0, 0.65)]]]
# key, words, lowest, highest, step, unit; or a list to choose from
const LINES := [["zoom", "Zoom", 12.0, 100.0, 2.0, "\u00b0"], ["tilt", "Tilt", -45.0, 45.0, 1.0, "\u00b0"], ["focus", "Focus", ["Everything sharp", "Middle of the picture", "By hand"]],
	["away", "Focus distance", 0.4, 60.0, 0.0, " m"], ["blur", "Blur", 0.1, 1.0, 0.1, ""], ["bright", "Brightness", 0.4, 2.5, 0.05, ""], ["contrast", "Contrast", 0.7, 1.4, 0.05, ""],
	["colour", "Colour", 0.0, 1.6, 0.1, ""], ["look", "Filter", ["None", "Warm", "Cold", "Black and white", "Old photograph", "Night vision"]], ["edges", "Dark edges", 0.0, 1.0, 0.1, ""],
	["grain", "Grain", 0.0, 1.0, 0.1, ""], ["border", "Border", ["None", "Cinema", "White frame"]], ["jack", "O'Neill", ["Shown", "Hidden"]], ["size", "Picture size", ["As on the screen", "4K"]]]
const FIRST := {"zoom": 50.0, "tilt": 0.0, "focus": 0, "away": 3.0, "blur": 0.4, "bright": 1.0, "contrast": 1.0, "colour": 1.0, "look": 0, "edges": 0.0, "grain": 0.0, "border": 0, "jack": 0, "size": 0}
const LIGHT := Color(0.42, 0.82, 1.0)

var main: Node3D
var on := false
var eye := Camera3D.new()
var lens := CameraAttributesPractical.new()
var v := FIRST.duplicate()
var row := 0
var turn := Vector2.ZERO                                   # yaw and pitch
var home := Vector3.ZERO
var free := false                                          # began inside a wall: then nothing holds it
var before := {}                                           # what to put back
var panel := true
var pad := false                                           # which buttons the lines name
var busy := false
var held := ""
var held_for := 0.0
var said := ""
var said_for := 0.0
var flash := 0.0
var sharp := 10.0
var lamps := 0.0
var frame_: Control
var last := ""                                             # the file saved last


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	eye.attributes = lens
	eye.near = 0.03
	eye.far = 1500.0
	main.add_child(eye)
	frame_ = grade()
	add_child(frame_)
	hide()


## Dark edges, grain and border: drawn over the screen, and over the large picture as well.
func grade() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = GRADE
	m.set_shader_parameter("edges", v["edges"])
	m.set_shader_parameter("grain", v["grain"])
	r.material = m
	c.add_child(r)
	c.draw.connect(func():
		var s := c.size
		if v["border"] == 1:
			var high := maxf((s.y - s.x / 2.39) / 2.0, 0.0)
			c.draw_rect(Rect2(0, 0, s.x, high), Color.BLACK)
			c.draw_rect(Rect2(0, s.y - high, s.x, high), Color.BLACK)
		elif v["border"] == 2:
			var w := s.y * 0.035
			for one in [Rect2(0, 0, s.x, w), Rect2(0, s.y - w, s.x, w), Rect2(0, 0, w, s.y), Rect2(s.x - w, 0, w, s.y)]:
				c.draw_rect(one, Color(0.95, 0.94, 0.91)))
	return c


func can_open() -> bool:
	return not on and main.begun and not main.front and not main.paused_by_menu and not main.lost.on and main.player != null and not main.leaving


func open() -> void:
	var p: CharacterBody3D = main.player
	var view := get_viewport()
	var c := view.get_camera_3d()
	if not c:
		return
	on = true
	var env: Environment = main.surround
	before = {"camera": c, "exposure": env.tonemap_exposure, "adjust": env.adjustment_enabled, "contrast": env.adjustment_contrast, "colour": env.adjustment_saturation, "ramp": env.adjustment_color_correction,
		"mouse": Input.mouse_mode}
	get_tree().paused = true
	main.hud["layer"].hide()
	p.view.visible = false
	for m in p.own_parts + p.own_cloth:
		m.set_shader_parameter("unseen", 0.0)
	p.hide_gun(false)
	for who in get_tree().get_nodes_in_group("people"):
		who.fade(0.0)
	main.plants.process_mode = PROCESS_MODE_ALWAYS           # grass grows where the camera goes
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = maxf(view.scaling_3d_scale, 1.0)
	view.use_taa = main.options.values["quality"] > 0
	home = p.global_position + Vector3.UP * 1.2 if c == p.camera else c.global_position
	reset()
	eye.global_position = c.global_position
	if c == p.camera and p.inside > 0.3:                       # out of his head
		eye.global_position = p.global_position + Vector3.UP * 1.5 - Vector3(c.global_basis.z.x, 0, c.global_basis.z.z).normalized() * 1.8
		turn = Vector2(c.global_rotation.y + PI, 0.0)
	free = stuck(eye.global_position)
	eye.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	panel = true
	pad = main.screen.pad
	said_for = 0.0
	show()


func reset() -> void:
	var c: Camera3D = before["camera"]
	v = FIRST.duplicate()
	v["zoom"] = clampf(snappedf(c.fov, 2.0), 12.0, 100.0)
	turn = Vector2(c.global_rotation.y, c.global_rotation.x)
	put()


func close() -> void:
	if not on or busy:
		return
	on = false
	hide()
	var env: Environment = main.surround
	env.tonemap_exposure = before["exposure"]
	env.adjustment_enabled = before["adjust"]
	env.adjustment_contrast = before["contrast"]
	env.adjustment_saturation = before["colour"]
	env.adjustment_color_correction = before["ramp"]
	if is_instance_valid(before["camera"]):
		before["camera"].current = true
	main.player.view.visible = true
	main.player.visible = true
	main.plants.process_mode = PROCESS_MODE_INHERIT
	main.hud["layer"].show()
	main.fineness()
	get_tree().paused = false
	Input.mouse_mode = before["mouse"] if before["mouse"] != Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_CAPTURED


## Sets everything as the lines say.
func put() -> void:
	var env: Environment = main.surround
	eye.fov = v["zoom"]
	eye.global_basis = Basis.from_euler(Vector3(turn.y, turn.x, 0)) * Basis(Vector3.BACK, deg_to_rad(v["tilt"]))
	env.tonemap_exposure = before["exposure"] * v["bright"]
	env.adjustment_enabled = true
	env.adjustment_contrast = v["contrast"]
	var plain: bool = LOOKS[v["look"]][0] in ["Black and white", "Old photograph", "Night vision"]
	env.adjustment_saturation = 0.0 if plain else v["colour"]
	var ramp: Variant = LOOKS[v["look"]][1]
	if ramp == null:
		env.adjustment_color_correction = before["ramp"]
	elif env.adjustment_color_correction == null or env.adjustment_color_correction.get_meta("look", -1) != v["look"]:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray(ramp)
		var t := GradientTexture1D.new()
		t.gradient = g
		t.set_meta("look", v["look"])
		env.adjustment_color_correction = t
	var far: float = sharp if v["focus"] == 1 else v["away"]
	lens.dof_blur_far_enabled = v["focus"] > 0
	lens.dof_blur_near_enabled = v["focus"] > 0
	lens.dof_blur_far_distance = far * 1.12 + 0.12
	lens.dof_blur_far_transition = far * 0.9 + 0.3
	lens.dof_blur_near_distance = far * 0.82
	lens.dof_blur_near_transition = far * 0.4
	lens.dof_blur_amount = 0.02 + v["blur"] * 0.16
	main.player.visible = v["jack"] == 0
	var m: ShaderMaterial = frame_.get_child(0).material
	m.set_shader_parameter("edges", v["edges"])
	m.set_shader_parameter("grain", v["grain"])
	frame_.queue_redraw()


func ball(at: Vector3) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.12
	q.shape = s
	q.transform.origin = at
	q.collision_mask = 1
	return q


func stuck(at: Vector3) -> bool:
	return not main.get_world_3d().direct_space_state.intersect_shape(ball(at), 1).is_empty()


## Moves the camera, but not through walls and not out of reach.
func fly(by: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for one in [Vector3(by.x, 0, 0), Vector3(0, by.y, 0), Vector3(0, 0, by.z)]:      # each way for itself, so that it slides along a wall
		if one.is_zero_approx():
			continue
		var share := 1.0
		if not free:
			var q := ball(eye.global_position)
			q.motion = one
			share = space.cast_motion(q)[0]
		eye.global_position += one * share
	var off := eye.global_position - home
	if off.length() > REACH:
		eye.global_position = home + off.normalized() * REACH
	if free and not stuck(eye.global_position):
		free = false


func alter(by: int) -> void:
	var l: Array = LINES[row]
	if l[2] is Array:
		v[l[0]] = posmod(v[l[0]] + by, l[2].size())
	elif l[0] == "away":                                       # finer steps near by
		v["away"] = clampf(v["away"] * pow(1.12, by), l[2], l[3])
		v["focus"] = 2
	else:
		v[l[0]] = clampf(snappedf(v[l[0]] + by * l[4], l[4]), l[2], l[3])
	put()


func act(what: String) -> void:
	match what:
		"up": row = posmod(row - 1, LINES.size())
		"down": row = posmod(row + 1, LINES.size())
		"less": alter(-1)
		"more": alter(1)


func _input(event: InputEvent) -> void:
	if not on:
		if event.is_action_pressed("photo") and can_open():
			open()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey or event is InputEventMouseButton:
		pad = false
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		pad = true
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			look(event.relative * 0.0022 * main.player.look_speed * eye.fov / 65.0)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			take()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			v["zoom"] = clampf(v["zoom"] + (2.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -2.0), 12.0, 100.0)
			put()
	elif event is InputEventKey or event is InputEventJoypadButton:
		if not event.is_echo():
			var k: int = event.physical_keycode if event is InputEventKey else -1
			var b: int = event.button_index if event is InputEventJoypadButton else -1
			var what: String = {KEY_UP: "up", KEY_DOWN: "down", KEY_LEFT: "less", KEY_RIGHT: "more"}.get(k, {JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_DPAD_LEFT: "less", JOY_BUTTON_DPAD_RIGHT: "more"}.get(b, ""))
			if what:
				if event.pressed:
					act(what)
					held = what
					held_for = 0.0
				elif held == what:
					held = ""
			elif event.pressed:
				if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or b == JOY_BUTTON_A:
					take()
				elif k in [KEY_ESCAPE, KEY_P] or b in [JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK]:
					close()
				elif k == KEY_TAB or b == JOY_BUTTON_Y:
					panel = not panel
				elif k == KEY_R or b == JOY_BUTTON_X:
					reset()
	else:
		return
	get_viewport().set_input_as_handled()


func look(by: Vector2) -> void:
	by = by.rotated(-deg_to_rad(v["tilt"]))
	turn = Vector2(turn.x - by.x, clampf(turn.y - by.y, -1.5, 1.5))
	put()


func _process(delta: float) -> void:
	if not on:
		return
	delta = minf(delta, 0.05)
	said_for -= delta
	flash = maxf(flash - delta * 3.0, 0.0)
	queue_redraw()
	if busy:
		return
	if held:
		held_for += delta
		if held_for > 0.35:
			held_for -= 0.05
			act(held)
	var go := Vector3(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if Vector2(go.x, go.z).length() < 0.18:
		go = Vector3(0, go.y if absf(go.y) > 0.05 else 0.0, 0)
	go += Vector3(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_E)) - int(Input.is_physical_key_pressed(KEY_Q)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	if go:
		var by := Basis.from_euler(Vector3(turn.y, turn.x, 0)) * Vector3(go.x, 0, go.z) + Vector3.UP * go.y
		fly(by.limit_length(1.0) * delta * (6.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.2))
	var see := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if see.length() > 0.18:
		look(see * delta * 1.7 * main.player.look_speed * eye.fov / 65.0)
	var zoom := int(Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)) - int(Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER))
	if zoom:
		v["zoom"] = clampf(v["zoom"] + zoom * delta * 30.0, 12.0, 100.0)
		put()
	if v["focus"] == 1:
		var from := eye.global_position
		var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - eye.global_basis.z * 60.0, 1 | 4 | 256))
		var far: float = from.distance_to(hit["position"]) if hit else 60.0
		sharp = lerpf(sharp, maxf(far, 0.3), 1.0 - exp(-delta * 8.0))
		put()
	lamps -= delta
	if lamps < 0:
		lamps = 0.5
		main.choose_lamps()


func folder() -> String:
	if OS.has_environment("SG1_TEST"):
		return OS.get_environment("SG1_TEST")
	var at := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return (at if at else OS.get_user_data_dir()).path_join("Alliance Reimagined")


## Draws once more without the lines, larger if asked, and saves it.
func take() -> void:
	if busy or not on:
		return
	busy = true
	var shown := panel
	panel = false
	flash = 0.0
	said_for = 0.0
	queue_redraw()
	var image: Image
	if v["size"] == 1:
		image = await large()
	if not image:
		for i in 3:
			await RenderingServer.frame_post_draw
		image = get_viewport().get_texture().get_image()
	panel = shown
	flash = 0.7
	main.options.click()
	var at := folder()
	DirAccess.make_dir_recursive_absolute(at)
	var name_ := "%s %s" % [main.MAP, Time.get_datetime_string_from_system(false, true).replace(":", ".")]
	var file := at.path_join(name_ + ".png")
	var n := 2
	while FileAccess.file_exists(file):
		file = at.path_join("%s (%d).png" % [name_, n])
		n += 1
	var done := [ERR_BUSY]
	var job := WorkerThreadPool.add_task(func(): done[0] = image.save_png(file))      # a large one takes a second or two
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	last = file if done[0] == OK else ""
	said = "Saved, %d x %d:  %s" % [image.get_width(), image.get_height(), file] if last else "Could not be saved in %s" % at
	said_for = 6.0
	busy = false


func large() -> Image:
	var s := get_viewport().get_visible_rect().size
	var big := SubViewport.new()
	big.size = Vector2i(roundi(2160.0 * s.x / s.y), 2160)
	big.world_3d = main.get_world_3d()
	big.use_taa = true
	big.positional_shadow_atlas_size = get_viewport().positional_shadow_atlas_size
	big.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(big)
	var c := Camera3D.new()
	big.add_child(c)
	c.attributes = lens
	c.near = eye.near
	c.far = eye.far
	c.fov = eye.fov
	c.global_transform = eye.global_transform
	c.current = true
	var over := grade()
	big.add_child(over)
	for i in 16:                                               # the smoothing over time needs a few
		await RenderingServer.frame_post_draw
	var image := big.get_texture().get_image()
	big.queue_free()
	return image if image and not image.is_empty() else null


func shown(l: Array) -> String:
	if l[2] is Array:
		return l[2][v[l[0]]]
	if l[0] in ["zoom", "tilt"]:
		return "%d%s" % [roundi(v[l[0]]), l[5]]
	if l[0] == "away":
		return "%.1f m" % (sharp if v["focus"] == 1 else v["away"]) if v["focus"] else "-"
	return "%d %%" % roundi(v[l[0]] * 100.0)


func _draw() -> void:
	var font := get_theme_default_font()
	if panel:
		var high := 34.0 * LINES.size() + 66.0
		var at := Vector2(36, size.y - high - 74.0)
		draw_rect(Rect2(at, Vector2(430, high)), Color(0.01, 0.03, 0.05, 0.62))
		draw_rect(Rect2(at, Vector2(3, high)), LIGHT)
		draw_string(font, at + Vector2(22, 38), "PHOTO MODE", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.93, 0.98, 1.0))
		for i in LINES.size():
			var y := at.y + 56.0 + 34.0 * i
			var here := i == row
			if here:
				draw_rect(Rect2(at.x + 3, y, 427, 32), Color(LIGHT, 0.17))
			draw_string(font, Vector2(at.x + 22, y + 23), LINES[i][1], HORIZONTAL_ALIGNMENT_LEFT, 170, 18, Color(0.88, 0.95, 1.0, 1.0 if here else 0.7))
			draw_string(font, Vector2(at.x + 196, y + 23), shown(LINES[i]), HORIZONTAL_ALIGNMENT_CENTER, 200, 18, Color.WHITE if here else Color(0.88, 0.95, 1.0, 0.85))
			if here:
				for side in [[at.x + 192, -1.0], [at.x + 404, 1.0]]:
					draw_colored_polygon(PackedVector2Array([Vector2(side[0], y + 10), Vector2(side[0] + side[1] * 8.0, y + 16), Vector2(side[0], y + 22)]), LIGHT)
		var help := "Left stick: move    RT LT: up, down    Right stick: look    LB RB: zoom    D-pad: settings    A: take the picture    Y: hide this    X: reset    B: back" if pad \
			else "W A S D: move    E Q: up, down    Shift: faster    Mouse: look    Wheel: zoom    Arrows: settings    Enter or click: take the picture    Tab: hide this    R: reset    P or Esc: back"
		draw_rect(Rect2(0, size.y - 46, size.x, 46), Color(0.01, 0.03, 0.05, 0.62))
		draw_string(font, Vector2(36, size.y - 17), help, HORIZONTAL_ALIGNMENT_LEFT, size.x - 72, 16, Color(0.88, 0.95, 1.0, 0.9))
	if said_for > 0 and not busy:
		var a := minf(said_for, 1.0)
		var wide := minf(font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 40.0, size.x - 60.0)
		draw_rect(Rect2(size.x / 2 - wide / 2, 34, wide, 42), Color(0.01, 0.03, 0.05, 0.7 * a))
		draw_string(font, Vector2(size.x / 2 - wide / 2 + 20, 61), said, HORIZONTAL_ALIGNMENT_LEFT, wide - 40, 18, Color(0.93, 0.98, 1.0, a))
	if flash > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash * 0.6))
