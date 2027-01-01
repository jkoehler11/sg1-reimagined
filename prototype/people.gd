extends Node
## For tests (SG1_PEOPLE=names or 1): everybody in a plain room with good light, from near and as a whole.
var main: Node3D
const UP := 400.0
var room: SubViewport                                      # where own_pictures.gd takes the portraits; in tests it is the window


func lamp(at: Vector3, to: Vector3, strong: float, colour: Color) -> void:
	var l := SpotLight3D.new()
	main.add_child(l)
	l.spot_range = 12.0
	l.spot_angle = 40.0
	l.light_energy = strong
	l.light_color = colour
	l.light_size = 0.25
	l.shadow_enabled = true
	l.shadow_bias = 0.01                                       # the shadow of a nose begins at the nose
	l.shadow_normal_bias = 0.3
	if OS.has_environment("SG1_NOSHADE"):
		l.shadow_enabled = false
	l.look_at_from_position(at, to)


## The small picture beside what somebody says: content/portraits/NAME.png, with round corners.
func icon(w: String, who: Node3D, eye: Camera3D) -> void:
	var names := {"oneill": "O'Neill", "selmak": "Jacob", "carter": "Carter", "jackson": "Daniel", "tealc": "Teal'c", "doctor": "Dr. Fraiser", "hammond": "Hammond", "grey": "Grey", "walter": "Walter", "siler": "Siler", "thor": "Thor"}
	var colour: Color = main.screen.VOICES.get(names.get(w, ""), Color(0.7, 0.8, 0.9))
	eye.environment.background_color = Color(0.035, 0.045, 0.06).lerp(colour, 0.13)
	await get_tree().create_timer(1.1).timeout
	var head: Vector3 = who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.parts["bip01 head"]).origin
	who.look_point = head + Vector3(0.05, 0.03, 3.0)
	if who.face:
		who.face.blink = 9.0
		who.face.glance = Vector2.ZERO
		who.face.glance_in = 9.0
	var fill := OmniLight3D.new()                             # under the peak of a cap too
	main.add_child(fill)
	fill.global_position = head + Vector3(0.25, -0.12, 0.8)
	fill.light_energy = 0.35
	fill.omni_range = 2.0
	eye.fov = 14.0 if w != "thor" else 20.0
	var up := 0.045 if w != "thor" else 0.085
	eye.look_at_from_position(head + Vector3(0.3, up + 0.005, 1.05), head + Vector3(0.0, up, 0.0))
	for i in 40:
		if who.face:
			who.face.blink = 9.0
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	fill.queue_free()
	var p := (room if room else get_viewport()).get_texture().get_image()
	var wide := p.get_height()
	p = p.get_region(Rect2i((p.get_width() - wide) / 2, 0, wide, wide))
	p.convert(Image.FORMAT_RGBA8)
	p.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	const ROUND := 25.0
	for y in 256:
		for x in 256:
			var away := (Vector2(absf(x + 0.5 - 128.0), absf(y + 0.5 - 128.0)) - Vector2(128.0 - ROUND, 128.0 - ROUND)).max(Vector2.ZERO).length()
			var c := p.get_pixel(x, y)
			c.a = clampf(ROUND - away, 0.0, 1.0)
			p.set_pixel(x, y, c)
	DirAccess.make_dir_recursive_absolute(main.content.path_join("portraits"))
	p.save_png(main.content.path_join("portraits/%s.png" % w))


func _ready() -> void:
	if room:
		return
	await get_tree().create_timer(0.6).timeout
	while main.mission and main.mission.scene_on:
		main.mission.skip = true
		await get_tree().create_timer(0.3).timeout
	for l in main.find_children("*", "Light3D", true, false):
		l.visible = false
	var floor_ := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(40, 1, 40)
	floor_.add_child(box)
	main.add_child(floor_)
	floor_.global_position = Vector3(0, UP - 0.5, 0)
	var plate := MeshInstance3D.new()
	plate.mesh = PlaneMesh.new()
	plate.mesh.size = Vector2(40, 40)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.2, 0.21, 0.22)
	plate.material_override = grey
	main.add_child(plate)
	plate.global_position = Vector3(0, UP, 0)
	var eye := Camera3D.new()
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = Color(0.16, 0.18, 0.2)
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	eye.environment.ambient_light_energy = 0.35
	eye.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	eye.environment.ssao_enabled = true
	main.add_child(eye)
	if OS.has_environment("SG1_DRAW"):                         # 1 colours only, 2 light only, 5 which way surfaces look
		get_viewport().debug_draw = int(OS.get_environment("SG1_DRAW")) as Viewport.DebugDraw
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var want := OS.get_environment("SG1_PEOPLE")
	var names: Array = ["oneill", "carter", "jackson", "tealc", "grey", "soldier", "jaffa"] if want == "1" else Array(want.split(","))
	var n := 0
	for w in names:
		var at := Vector3(0, UP + 0.05, 0)
		var who: Node3D
		if w in ["replicator", "queen", "reetou"]:               # no people, but they stand here too
			if n == 0:
				lamp(at + Vector3(3.0, 4.5, 4.0), at, 14.0, Color(1.0, 0.95, 0.88))
				lamp(at + Vector3(-4.5, 3.0, 2.5), at, 5.0, Color(0.75, 0.85, 1.0))
				lamp(at + Vector3(-1.5, 4.5, -4.5), at, 9.0, Color(0.9, 0.95, 1.0))
			await creature(w, at, eye)
			n += 1
			continue
		if w == "thor":                                          # he only stands and talks
			who = Node3D.new()
			who.set_script(load("res://thor.gd"))
			who.main = main
			main.add_child(who)
			who.dress(false)
			who.model.show()
		else:
			who = main.pawn(w, "staff" if w in ["jaffa", "tealc"] else "p90", at, 0)
			who.tag = w
			who.script_of = "studio"
			who.alertness = 0
		who.global_position = at
		who.rotation.y = PI                                      # looks to +z
		if n == 0:
			lamp(at + Vector3(1.6, 2.6, 2.2), at + Vector3.UP * 1.4, 5.0, Color(1.0, 0.95, 0.88))
			lamp(at + Vector3(-2.4, 1.8, 1.6), at + Vector3.UP * 1.3, 1.4, Color(0.75, 0.85, 1.0))
			lamp(at + Vector3(-0.8, 2.6, -2.4), at + Vector3.UP * 1.4, 2.6, Color(0.9, 0.95, 1.0))
		eye.current = true
		if OS.has_environment("SG1_ICONS"):
			plate.visible = false
			await icon(w, who, eye)
			who.queue_free()
			n += 1
			await get_tree().process_frame
			continue
		await get_tree().create_timer(1.1).timeout
		who.global_position = at
		await get_tree().process_frame
		var head: Vector3 = who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.parts["bip01 head"]).origin
		print("piece %s stands at %s, the head at %s" % [w, who.global_position - at, head - at])
		who.look_point = head + Vector3(0.3, 0.0, 3.0)
		for l in [["face", head + Vector3(0.02, 0.05, 0.0), Vector3(0.28, 0.02, 0.95), 24.0], ["side", head + Vector3(0, 0.05, 0), Vector3(1.0, 0.04, 0.35), 24.0], ["front", head + Vector3(0, 0.055, 0), Vector3(0.0, -0.03, 1.0), 17.0], ["back", head + Vector3(0, 0.05, 0), Vector3(-0.55, 0.12, -0.85), 24.0], ["body", at + Vector3.UP * 0.98, Vector3(0.9, 0.35, 2.9), 40.0], ["far", head + Vector3(0, 0.02, 0), Vector3(1.6, 0.15, 5.0), 6.0]]:
			eye.fov = l[3]
			eye.look_at_from_position(l[1] + l[2], l[1])
			for i in 14:
				who.global_position = at                      # who has nothing to do here may walk off
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var p := get_viewport().get_texture().get_image()
			var wide := int(p.get_height() * 0.8)
			p.get_region(Rect2i((p.get_width() - wide) / 2, 0, wide, p.get_height())).save_jpg(OS.get_environment("SG1_TEST").path_join("h%02d-%s-%s.jpg" % [n, w, l[0]]), 0.93)
		if OS.has_environment("SG1_NEAR"):                       # skin and hair from as near as a scene ever comes, and nearer
			if who.face:
				who.face.blink = 9.0
			for l in [["cheek", Vector3(0.035, 0.02, 0.10), Vector3(0.12, 0.02, 0.95), 6.0], ["hairline", Vector3(0.02, 0.125, 0.09), Vector3(0.12, 0.10, 0.95), 7.0], ["temple", Vector3(0.07, 0.085, 0.03), Vector3(0.62, 0.05, 0.75), 7.0], ["crown", Vector3(0.0, 0.14, 0.0), Vector3(-0.3, 0.45, -0.9), 14.0]] + ([["chest", Vector3(0.0, -0.36, 0.1), Vector3(0.25, 0.1, 0.95), 26.0], ["sleeve", Vector3(0.24, -0.38, 0.0), Vector3(0.75, 0.05, 0.65), 24.0], ["hips", Vector3(0.0, -0.75, 0.05), Vector3(0.3, 0.05, 0.95), 26.0], ["knee", Vector3(0.08, -1.12, 0.05), Vector3(0.35, 0.1, 0.94), 26.0], ["back", Vector3(0.0, -0.4, -0.1), Vector3(-0.3, 0.1, -0.95), 30.0], ["boot", Vector3(0.06, -1.52, 0.08), Vector3(0.6, 0.35, 0.72), 24.0], ["waist", Vector3(0.1, -0.52, 0.0), Vector3(0.8, 0.0, 0.6), 24.0], ["thigh", Vector3(-0.1, -0.85, 0.0), Vector3(-0.85, 0.05, 0.5), 26.0], ["belt", Vector3(0.12, -0.72, -0.05), Vector3(0.9, 0.15, -0.45), 34.0], ["holster", Vector3(-0.12, -0.85, 0.0), Vector3(-0.95, 0.1, 0.1), 34.0]] if OS.has_environment("SG1_CLOTHES") else []):
				eye.fov = l[3]
				eye.look_at_from_position(head + l[1] + l[2], head + l[1])
				for i in 14:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var p := get_viewport().get_texture().get_image()
				var wide := p.get_height()
				p.get_region(Rect2i((p.get_width() - wide) / 2, 0, wide, wide)).save_jpg(OS.get_environment("SG1_TEST").path_join("n%02d-%s-%s.jpg" % [n, w, l[0]]), 0.95)
		if OS.has_environment("SG1_SAY"):                        # for films: says a line of the mission, the camera going slowly round
			var line: String = {"oneill": "m02_01_e_oneill", "tealc": "m02_18_f_tealc", "jackson": "m02_15_b_daniel", "carter": "m02_16_e_carter"}.get(w, "m02_24_b_grey")
			var sound: AudioStreamWAV = main.speech(line)
			var voice := AudioStreamPlayer.new()
			voice.stream = sound
			voice.bus = "Voice"
			main.add_child(voice)
			voice.play()
			who.speak(line, sound)
			eye.fov = 20.0
			var gone_ := 0.0
			print("piece film %s from picture %d" % [w, Engine.get_process_frames()])
			while gone_ < clampf(sound.get_length() + 0.5, 3.0, 6.0):
				eye.look_at_from_position(head + Vector3(sin(0.75 - gone_ * 0.17), 0.06, cos(0.75 - gone_ * 0.17)), head + Vector3(0, 0.04, 0))
				await get_tree().process_frame
				gone_ += get_process_delta_time()
		if OS.has_environment("SG1_TALK") and who.face and not (who.face.bones.is_empty() and who.face.heads.is_empty()):      # an open mouth, a round one, and eyes shut
			eye.fov = 17.0
			eye.look_at_from_position(head + Vector3(0.12, 0.05, 1.0), head + Vector3(0, 0.05, 0))
			for l in [["talk", {3: 0.9, 14: 0.4}], ["round", {4: 0.9}], ["shut", {17: 1.0, 18: 1.0}]]:
				var c := []
				for i in 25:
					c.append([0.0, l[1].get(i, 0.0)])
				who.face.curves = c
				who.face.clock = 0.0
				who.face.long = 60.0
				for i in 21:
					who.global_position = at
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var p := get_viewport().get_texture().get_image()
				var wide := int(p.get_height() * 0.8)
				p.get_region(Rect2i((p.get_width() - wide) / 2, 0, wide, p.get_height())).save_jpg(OS.get_environment("SG1_TEST").path_join("h%02d-%s-%s.jpg" % [n, w, l[0]]), 0.93)
		who.queue_free()
		n += 1
		await get_tree().process_frame
	get_tree().quit()


## One of those that walk on more legs: from before it (where it looks and goes), from the side, behind and above, and in each of its moves.
func creature(w: String, at: Vector3, eye: Camera3D) -> void:
	var it: Node3D = main.copy_of(w)
	main.add_child(it)
	it.global_position = at
	it.rotation.y = load("res://creature.gd").AHEAD.get(w, 0.0)
	var moves: AnimationPlayer = it.find_children("*", "AnimationPlayer", true, false)[0]
	moves.play("Idle")
	moves.advance(0.1)
	var box: AABB = main.bounds(it)
	it.position.y = UP - load("res://creature.gd").SOLE.get(w, box.position.y)
	var far := box.size.length() * 1.25
	print("piece %s is %.2f m wide, %.2f high and %.2f long, %d triangles, moves %s" % [w, box.size.x, box.size.y, box.size.z,
		main.meshes(it).reduce(func(sum, m): return sum + range(m.mesh.get_surface_count()).reduce(func(k, i): return k + m.mesh.surface_get_array_index_len(i) / 3, 0), 0), moves.get_animation_list()])
	eye.current = true
	eye.fov = 40.0
	var shots := [["front", Vector3(0.0, 0.25, -1.0), "Idle", 0.1], ["corner", Vector3(-0.7, 0.45, -0.8), "Idle", 0.1], ["side", Vector3(1.0, 0.15, 0.0), "Idle", 0.1], ["back", Vector3(0.3, 0.5, 1.0), "Idle", 0.1], ["above", Vector3(0.0, 1.0, -0.25), "Idle", 0.1]]
	for m in moves.get_animation_list():
		for part in [0.33, 0.66] if m != "Idle" else []:
			shots.append(["%s-%d" % [m, part * 100], Vector3(-0.7, 0.35, -0.8), m, moves.get_animation(m).length * part])
	for s in shots:
		moves.play(s[2])
		moves.seek(s[3], true)
		moves.pause()
		var middle := at + Vector3.UP * box.size.y * 0.45
		eye.look_at_from_position(middle + s[1].normalized() * far, middle)
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("%s-%s.jpg" % [w, s[0]]), 0.92)
	it.queue_free()
