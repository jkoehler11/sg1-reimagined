extends Node
## Photo mode, worked only by the events a keyboard and a controller send (SG1_PHOTO=1). Checks that pictures are saved and that all is put back.
var main: Node3D
var bad := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	play()


func wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func key(k: int, long := 0.1) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await wait(long)


func button(b: int, long := 0.1) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await wait(long)


func stick(axis: int, to: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = to
	Input.parse_input_event(e)


func say(what: String, good: bool, more := "") -> void:
	bad += int(not good)
	print("piece photo %s: %s %s" % [what, "works" if good else "FAILS", more])


func state() -> Array:
	var e: Environment = main.surround
	var p: CharacterBody3D = main.player
	return [get_tree().paused, get_viewport().get_camera_3d() == p.camera, main.hud["layer"].visible, p.visible, p.view.visible, snappedf(e.tonemap_exposure, 0.001), e.adjustment_enabled, e.adjustment_contrast, e.adjustment_saturation,
		e.adjustment_color_correction, main.plants.process_mode, snappedf(get_viewport().scaling_3d_scale, 0.01), get_viewport().scaling_3d_mode]


func saved(least: int) -> Array:
	var before: String = main.photo.last
	var end := Time.get_ticks_msec() + 12000                   # a 4K picture takes a few seconds to save
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if main.photo.last != before and not main.photo.busy:
			break
	var i := Image.load_from_file(main.photo.last) if main.photo.last else null
	return [i != null and main.photo.last != before and i.get_height() >= least, "%s %s" % [main.photo.last.get_file(), i.get_size() if i else ""]]


func play() -> void:
	while not main.begun:
		await get_tree().process_frame
	await wait(1.5)
	while main.mission and main.mission.scene_on:
		main.mission.skip = true
		await wait(0.3)
	await wait(1.0)
	var was := state()
	var ph: Control = main.photo
	await key(KEY_P)
	say("opens with P", ph.on and get_tree().paused and not main.hud["layer"].visible)
	await wait(0.4)
	await shoot("a-panel")
	var from: Vector3 = ph.eye.global_position
	await key(KEY_D, 0.6)
	await key(KEY_E, 0.4)
	say("W A S D and E move", from.distance_to(ph.eye.global_position) > 0.4, "%.2f m" % from.distance_to(ph.eye.global_position))
	for i in 3:
		await key(KEY_RIGHT, 0.04)                              # zoom
	for i in 2:
		await key(KEY_DOWN, 0.04)
	await key(KEY_RIGHT, 0.04)                                 # focus on the middle
	for i in 2:
		await key(KEY_DOWN, 0.04)
	for i in 4:
		await key(KEY_RIGHT, 0.04)
	say("arrows change the lines", ph.v["focus"] == 1 and ph.v["blur"] > 0.7, "zoom %d, blur %.1f, sharp at %.1f m" % [ph.v["zoom"], ph.v["blur"], ph.sharp])
	await wait(0.5)
	await key(KEY_ENTER, 0.02)
	var got: Array = await saved(600)
	say("Enter takes a picture", got[0], got[1])
	await shoot("b-blur")
	# as far as it goes, in all ways
	var far := 0.0
	var through := false
	for way in [KEY_W, KEY_D, KEY_S, KEY_A, KEY_Q]:
		ph.eye.global_position = from
		var e := InputEventKey.new()
		e.physical_keycode = way
		e.pressed = true
		Input.parse_input_event(e)
		var s := InputEventKey.new()
		s.physical_keycode = KEY_SHIFT
		s.pressed = true
		Input.parse_input_event(s)
		await wait(1.6)
		for one in [e, s]:
			one = one.duplicate()
			one.pressed = false
			Input.parse_input_event(one)
		await get_tree().process_frame
		far = maxf(far, ph.home.distance_to(ph.eye.global_position))
		through = through or ph.stuck(ph.eye.global_position) and not ph.free
	say("stays in reach and out of walls", far <= 20.05 and not through, "%.1f m" % far)
	await key(KEY_R)
	await key(KEY_ESCAPE)
	await wait(0.3)
	var now := state()
	say("Esc puts all back", now == was, "" if now == was else "%s %s" % [was, now])
	say("and no menu opened", not main.options.visible)
	# the controller, from his own eyes
	main.player.look_from(true)
	await wait(0.8)
	was = state()
	await button(JOY_BUTTON_BACK)
	say("opens with the back button", ph.on)
	await wait(0.3)
	from = ph.eye.global_position
	stick(JOY_AXIS_LEFT_Y, 1.0)
	stick(JOY_AXIS_RIGHT_X, 0.6)
	await wait(0.5)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	stick(JOY_AXIS_RIGHT_X, 0.0)
	say("the sticks move it", from.distance_to(ph.eye.global_position) > 0.1 or ph.free, "%.2f m" % from.distance_to(ph.eye.global_position))
	await key(KEY_R)
	for i in 13 - ph.row:
		await button(JOY_BUTTON_DPAD_DOWN, 0.03)
	await button(JOY_BUTTON_DPAD_RIGHT, 0.03)                  # 4K
	for i in 5:
		await button(JOY_BUTTON_DPAD_UP, 0.03)
	for i in 1:
		await button(JOY_BUTTON_DPAD_RIGHT, 0.03)              # a filter
	await wait(0.3)
	await shoot("c-pad")
	await button(JOY_BUTTON_A, 0.02)
	got = await saved(2160)
	say("A takes a 4K picture", got[0], got[1])
	await button(JOY_BUTTON_Y)
	say("Y hides the lines", not ph.panel)
	await button(JOY_BUTTON_B)
	await wait(0.3)
	now = state()
	say("B puts all back", now == was, "" if now == was else "%s %s" % [was, now])
	# from the menu
	await key(KEY_ESCAPE)
	var b: Array = main.options.find_children("*", "Button", true, false).filter(func(x): return x.text == "Photo mode")
	say("is in the menu", b.size() == 1)
	if b:
		b[0].grab_focus()
		await key(KEY_ENTER)
		await wait(0.3)
		say("opens from the menu", ph.on and not main.options.visible and get_tree().paused)
		await key(KEY_P)
		await wait(0.2)
	say("leaves the game running", not get_tree().paused and main.hud["layer"].visible)
	print("piece photo: %d faults" % bad)
	get_tree().quit()


func shoot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("p-%s.jpg" % name_), 0.9)
