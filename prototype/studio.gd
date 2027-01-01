extends Node
## For tests: films one person who walks, runs, goes sideways, turns and speaks, and measures how far feet slide while they should stand.
var main: Node3D
var eye := Camera3D.new()
var who: CharacterBody3D
var side := Vector3.RIGHT
var far := 3.2
var high := 0.95
var feet := []
var slid := []
var run_ := 0


func _ready() -> void:
	process_priority = 50
	main.add_child(eye)
	eye.fov = 40
	var lamp := OmniLight3D.new()
	lamp.omni_range = 14.0
	lamp.light_energy = 1.0
	eye.add_child(lamp)
	play()


func _process(delta: float) -> void:
	if not is_instance_valid(who) or main.mission.scene_on:
		return
	eye.current = true
	var at: Vector3 = who.shown().origin + Vector3.UP * high
	eye.look_at_from_position(at + side * far, at)
	var now := []
	for f in ["bip01 l toe0", "bip01 r toe0"]:
		now.append(who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.parts[f]).origin)
	if feet:
		for i in 2:
			if who.held[i]:
				slid.append(Vector2(now[i].x - feet[i].x, now[i].z - feet[i].z).length() / maxf(delta, 0.001))
	feet = now


func strip(name_: String, count: int, every: float) -> void:
	slid.clear()
	var sheet: Image
	for i in count:
		await get_tree().create_timer(every).timeout
		await RenderingServer.frame_post_draw
		var p := get_viewport().get_texture().get_image()
		var wide := int(p.get_height() * 0.62)
		p = p.get_region(Rect2i((p.get_width() - wide) / 2, 0, wide, p.get_height()))
		p.resize(p.get_width() / 2, p.get_height() / 2)
		p.convert(Image.FORMAT_RGB8)
		if not sheet:
			sheet = Image.create(p.get_width() * count, p.get_height(), false, Image.FORMAT_RGB8)
		sheet.blit_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), Vector2i(i * p.get_width(), 0))
	sheet.save_jpg(OS.get_environment("SG1_TEST").path_join("s%02d-%s.jpg" % [run_, name_]), 0.88)
	run_ += 1
	slid.append(0.0)
	slid.sort()
	print("piece %s: body %.2f m/s, standing foot slides %.2f m/s (median), %.2f (three quarters); clip %s x%.2f, step x%.2f, hips %.0f" % [name_, Vector2(who.velocity.x, who.velocity.z).length(), slid[slid.size() / 2], slid[slid.size() * 3 / 4], who.legs.current_animation, who.legs.speed_scale, who.stretch, rad_to_deg(who.hip)])


func play() -> void:
	await get_tree().create_timer(1.5).timeout
	var p: CharacterBody3D = main.player
	for f in main.squad:
		f.put(p.global_position - Vector3.FORWARD * 0.1)
		f.hide()
		f.process_mode = Node.PROCESS_MODE_DISABLED
	p.hide()
	var map := p.get_world_3d().navigation_map
	var from := p.global_position
	var to := from
	for i in 16:                                               # the longest straight way from here
		var d := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16)
		for l in [16.0, 12.0, 8.0]:
			var end := NavigationServer3D.map_get_closest_point(map, from + d * l)
			if NavigationServer3D.map_get_path(map, from, end, true).size() <= 3 and end.distance_to(from) > to.distance_to(from) and absf(end.y - from.y) < 1.5:
				to = end
	print("piece way %.1f m" % from.distance_to(to))
	var ahead := (to - from).normalized()
	side = ahead.cross(Vector3.UP).normalized()
	for w in OS.get_environment("SG1_STUDIO").split(","):
		if w == "player":
			who = p
			p.show()
			p.yaw = atan2(-ahead.x, -ahead.z)
			for keys in [["forward", "right"], ["left"], ["back"], ["back", "left"], ["crouch", "forward"], ["crouch"]]:
				p.put(from + ahead * 5.0)
				p.yaw = atan2(-ahead.x, -ahead.z)
				for k in keys:
					Input.action_press(k)
				await get_tree().create_timer(0.6).timeout
				await strip("player-" + "-".join(PackedStringArray(keys)), 6, 0.1)
				for k in keys:
					Input.action_release(k)
				await get_tree().create_timer(0.4).timeout
			continue
		who = main.pawn(w, "staff" if w in ["jaffa", "tealc"] else "p90", from + Vector3.UP * 0.3, 0)
		who.tag = w
		who.script_of = "studio"
		for g in [["walk", 0], ["run", 3]]:
			who.gait = g[0]
			who.alertness = g[1]
			who.put(from)
			who.rotation.y = atan2(-ahead.x, -ahead.z)
			who.go(to)
			await get_tree().create_timer(0.9).timeout
			await strip(w + "-" + g[0], 8, 0.09)
		who.put(from)
		who.gait = "walk"
		who.alertness = 0
		await get_tree().create_timer(0.8).timeout
		who.look_point = who.global_position + side * 5.0
		await strip(w + "-turn", 8, 0.12)
		far = 0.75
		high = 1.64
		var line: String = {"oneill": "m02_01_e_oneill", "tealc": "m02_18_f_tealc", "jackson": "m02_15_b_daniel", "carter": "m02_16_e_carter"}.get(w, "m02_24_b_grey")
		var sound: AudioStreamWAV = main.speech(line)
		await get_tree().create_timer(0.8).timeout
		who.speak(line, sound)
		await strip(w + "-talk", 8, 0.17)
		print("piece %s speaks %s: %d curves, %d loudness, %d face bones, clock %.1f of %.1f; loud %s" % [w, line, who.face.curves.size() if who.face else -1, who.face.loud.size() if who.face else -1, who.face.bones.size() if who.face else -1, who.face.clock if who.face else -1.0, sound.get_length(), Array(who.face.loud).slice(0, 60).map(func(x): return int(x * 9)) if who.face else ""])
		far = 3.2
		high = 0.95
		who.queue_free()
	get_tree().quit()
