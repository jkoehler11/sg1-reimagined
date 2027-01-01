extends Node
## For tests of the talk in the gate room and of the prologue: SG1_RECORD=1 keeps what is to be heard; SG1_SKIPS=1,2 skips those parts; pictures come from SG1_TIMES as elsewhere, or one for each camera; SG1_LATE=3 takes one more so many seconds later, SG1_LATE=3,5 two. SG1_HOLD=key (or pad) presses the real key: let go after 1.5 s nothing may happen, held on it skips after 3. SG1_HAND=oneill photographs his right hand from three sides twice a second (h-pictures; SG1_EVERY=1 waits a second between them).
var main: Node3D
var n := 0
var loads := []                                            # of the graphics card, in each view


func _ready() -> void:
	var b: Node = main.get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.get_file() in ["briefing.gd", "prologue.gd", "sos.gd", "talks.gd"])[0]
	var last := ""
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if OS.has_environment("SG1_RECORD"):
		for bus in ["Voice", "Effects"]:                    # music.gd does it for its own
			AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), AudioEffectRecord.new(), 0)
			(AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), 0) as AudioEffectRecord).set_recording_active(true)
	var part := 0
	var skips := OS.get_environment("SG1_SKIPS").split(",", false)
	var began := Time.get_ticks_msec()
	if OS.has_environment("SG1_HAND"):
		hand(b)
	if OS.has_environment("SG1_HOLD"):
		hold(OS.get_environment("SG1_HOLD") == "pad")
	while true:
		await get_tree().process_frame
		loads.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		if b.shot != last:
			loads.sort()
			print("piece load in %s: usually %.1f ms, slowest twentieth %.1f ms" % [last, loads[loads.size() / 2], loads[loads.size() * 19 / 20]])
			loads.clear()
			last = b.shot
			print("piece shot at %.1f s: %s, camera %s, talking %s" % [(Time.get_ticks_msec() - began) / 1000.0, last, get_viewport().get_camera_3d().global_position.snapped(Vector3.ONE * 0.01), main.screen.words[1] if main.screen.word_seen > 0.5 else "-"])
			take(last, 1.0)
			if OS.has_environment("SG1_LATE"):
				for late in OS.get_environment("SG1_LATE").split(","):
					take(last, late.to_float())
		if skips:
			if b.act != part:
				part = b.act
				if str(part) in skips:
					await get_tree().create_timer(1.6).timeout
					print("piece skips part ", part)
					main.mission.skip = true


## With SG1_RECORD=1: voices, effects and music each for itself, as voice.wav, effects.wav and music.wav.
func _exit_tree() -> void:
	if not OS.has_environment("SG1_RECORD"):
		return
	for bus in ["Voice", "Effects", "Music"]:
		var r: AudioStreamWAV = (AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), 0) as AudioEffectRecord).get_recording()
		if r:
			r.save_to_wav(OS.get_environment("SG1_TEST").path_join(bus.to_lower() + ".wav"))
	print("piece of music: %s" % " ".join(main.music.played))


func hold(pad: bool) -> void:
	var press := func(down: bool):
		var e: InputEvent = InputEventJoypadButton.new() if pad else InputEventKey.new()
		if pad:
			e.button_index = JOY_BUTTON_A
		else:
			e.physical_keycode = KEY_SPACE
		e.pressed = down
		Input.parse_input_event(e)
	await get_tree().create_timer(5.0).timeout
	for long in [1.5, 4.0]:
		press.call(true)
		take("held", 1.1)
		var t := 0.0
		var skipped := -1.0
		var was := 0.0
		while t < long:
			await get_tree().process_frame
			t += get_process_delta_time()
			if main.skip_held < was and skipped < 0:           # the clock begins anew: it has skipped
				skipped = t
			was = main.skip_held
		press.call(false)
		await get_tree().create_timer(0.3).timeout
		print("piece hold for %.1f s: %s; %.2f left on the clock" % [long, "skipped after %.2f s" % skipped if skipped >= 0 else "not skipped", main.skip_held])
		take("let-go", 0.1)
		await get_tree().create_timer(1.0).timeout


func hand(b: Node) -> void:
	var eye := Camera3D.new()
	eye.fov = 22.0
	eye.near = 0.02
	main.add_child(eye)
	var k := 0
	await get_tree().create_timer(1.2).timeout
	while true:
		var who: Node3D = main.person(OS.get_environment("SG1_HAND"))
		if who and who.visible:
			var was := get_viewport().get_camera_3d()
			for side in [Vector3(0.0, 0.05, -1.0), Vector3(1.0, 0.2, -0.25), Vector3(-1.0, 0.3, -0.6)]:
				var at: Vector3 = (who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.parts["bip01 r hand"])).origin
				var mid: Vector3 = at
				eye.look_at_from_position(mid + who.global_basis.orthonormalized() * side.normalized() * 0.75, mid)
				eye.current = true
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("h%03d-%d.jpg" % [k, int(side.x * 2) + 2]), 0.9)
			k += 1
			if was and is_instance_valid(was):
				was.current = true
		await get_tree().create_timer(OS.get_environment("SG1_EVERY").to_float() if OS.has_environment("SG1_EVERY") else 0.35).timeout


func take(what: String, after: float) -> void:
	await get_tree().create_timer(after).timeout
	await RenderingServer.frame_post_draw
	n += 1
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("b%02d-%s.jpg" % [n, what.replace("<", "_l")]), 0.9)
