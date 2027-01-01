extends Node
## For tests: sends one person after another round a course at many speeds and measures what makes a gait look wrong:
## slip (the lowest point of a standing foot moves), sink and float (soles under or over the ground), snap (a joint turns in one picture far more
## than in those beside it), bob (the head goes up and down). SG1_GYM=oneill,jaffa ; SG1_FILM=1 keeps every picture as a film.
var main: Node3D
var eye := Camera3D.new()
var who: CharacterBody3D
var side := Vector3.RIGHT
var rows := []
var last := {}
var pause_ := 0.0
var before := {}
var pictures := 0
var filming := false
const JOINTS := ["bip01 l thigh", "bip01 r thigh", "bip01 l calf", "bip01 r calf", "bip01 l foot", "bip01 r foot", "bip01 spine1", "bip01 head", "bip01 l upperarm", "bip01 r upperarm"]


func _ready() -> void:
	process_priority = 50
	main.add_child(eye)
	eye.fov = 38
	var lamp := OmniLight3D.new()
	lamp.omni_range = 16.0
	lamp.light_energy = 1.6
	eye.add_child(lamp)
	play()


func part(name_: String) -> Transform3D:
	return who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.parts[name_])


func _process(delta: float) -> void:
	if main.mission and main.mission.scene_on:
		main.mission.skip = true
	if not is_instance_valid(who):
		return
	if OS.has_environment("SG1_GYM_DBG"):
		var p_: CharacterBody3D = main.player
		print("dbg x %.2f y %.2f v %.2f floor %s scripted %s stepup %d crouch %s" % [p_.global_position.x, p_.global_position.y, Vector2(p_.velocity.x, p_.velocity.z).length(), p_.is_on_floor(), p_.scripted, p_.stepup, p_.crouched])
	eye.current = true
	var body: Transform3D = who.shown()
	var at := body.origin + Vector3.UP * 0.95
	eye.look_at_from_position(at + side * 3.6 + Vector3.UP * 0.3, at)
	var now := {"feet": [], "turn": {}, "head": 0.0}
	for s in ["l", "r"]:
		now["feet"].append(part("bip01 %s toe0" % s).origin)
	for j in JOINTS:
		if who.parts.has(j):
			now["turn"][j] = who.skeleton.get_bone_pose_rotation(who.parts[j])
	now["head"] = part("bip01 head").origin.y - body.origin.y
	pause_ -= delta
	now["delta"] = delta
	if last and delta > 0 and pause_ < 0:
		var row := {"slip": [], "gap": [], "snap": 0.0, "joint": "", "head": now["head"]}
		for i in 2:
			var p: Vector3 = now["feet"][i]
			var hit := who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 1.0, 1))
			var high: float = p.y - hit["position"].y if hit else 9.0
			row["gap"].append(high)
			if who.held[i]:
				var went := Vector2(p.x - last["feet"][i].x, p.z - last["feet"][i].z).length() / delta
				row["slip"].append(went)
				down_for[i] += delta
				var asks: Vector3 = who.placed[i]
				if OS.has_environment("SG1_SLIP") and went > 0.35 and asked_:
					var meant := Vector2(asks.x - asked_[i].x, asks.z - asked_[i].z).length() / delta
					print("slip %d after %.3f s: %.2f m/s, asked for %.2f, off by %.3f m, v %.1f, %s %s x%.2f" % [i, down_for[i], went, meant, Vector2(p.x - asks.x, p.z - asks.z).length(), Vector2(who.velocity.x, who.velocity.z).length(), "standing" if who.standing else "going", who.legs.current_animation, who.legs.speed_scale])
			else:
				down_for[i] = 0.0
		var spikes := []
		if before:
			for j in now["turn"]:
				var a: float = before["turn"][j].angle_to(last["turn"][j])
				var b: float = last["turn"][j].angle_to(now["turn"][j])
				var jump := absf(b / delta - a / last["delta"])
				if jump > 20.0:
					spikes.append("%s %.0f" % [j.substr(6), jump])
				if jump > row["snap"]:
					row["snap"] = jump
					row["joint"] = j
		var bad := 0
		for knee_leg in ["l", "r"]:
			var kto: Transform3D = who.skeleton.get_bone_global_pose(who.parts["bip01 %s thigh" % knee_leg])
			var ktr: Transform3D = who.skeleton.get_bone_global_rest(who.parts["bip01 %s thigh" % knee_leg])
			var kright: Vector3 = (kto.basis.orthonormalized() * (ktr.basis.orthonormalized().inverse() * knee_rest_side())).normalized()
			var kh: Vector3 = who.skeleton.get_bone_global_pose(who.parts["bip01 %s thigh" % knee_leg]).origin
			var kk: Vector3 = who.skeleton.get_bone_global_pose(who.parts["bip01 %s calf" % knee_leg]).origin
			var ka: Vector3 = who.skeleton.get_bone_global_pose(who.parts["bip01 %s foot" % knee_leg]).origin
			var kthigh := (kk - kh).normalized()
			var kshin := (ka - kk).normalized()
			var kbend := kthigh.cross(kshin)                    # a knee folds the shin one way about the leg's own right: that is the hinge
			if kbend.length() > 0.3 and kbend.dot(kright) > 0.0:
				bad += 1
		row["knee"] = bad
		rows.append(row)
		for i in 2:
			var asked: Vector3 = who.placed[i]
			var got: Vector3 = now["feet"][i]
			if asked.distance_to(got) > 0.04:
				row["miss"] = row.get("miss", 0) + 1
				var hipbone := part("bip01 %s thigh" % ["l", "r"][i]).origin
				print("miss %d by %s asked-ground %.3f hip-to-ankle %.3f reach %.3f low %.3f held %s %s sunk %.3f v %.1f" % [i, got - asked, asked.y - (got.y - row["gap"][i]), hipbone.distance_to(part("bip01 %s foot" % ["l", "r"][i]).origin), hipbone.distance_to(part("bip01 %s calf" % ["l", "r"][i]).origin) + part("bip01 %s calf" % ["l", "r"][i]).origin.distance_to(part("bip01 %s foot" % ["l", "r"][i]).origin), who.low, who.held[i], who.legs.current_animation, who.sunk, who.velocity.length()])
		if spikes and OS.has_environment("SG1_TRACE"):
			print("spike %.3f dt %.4f %s held %s loose %.2f/%.2f step %.2f/%.2f drift %.2f/%.2f need-low %.3f clip %s@%.3f gap %.2f/%.2f v %.1f under %.2f/%.2f feet %.2f/%.2f base %.2f" % [Time.get_ticks_msec() / 1000.0, delta, spikes, who.held, who.loose[0], who.loose[1], who.step_[0], who.step_[1], who.drift[0].length(), who.drift[1].length(), who.low, who.legs.current_animation, who.legs.current_animation_position, row["gap"][0], row["gap"][1], who.velocity.length(), who.ground[0], who.ground[1], now["feet"][0].y - body.origin.y, now["feet"][1].y - body.origin.y, body.origin.y])
	before = last
	last = now
	asked_ = who.placed.duplicate()


var down_for := [0.0, 0.0]
var asked_ := []
var knee_side := Vector3.ZERO


## Which way the right side of the body lies in the rest pose, for the knee test.
func knee_rest_side() -> Vector3:
	if knee_side == Vector3.ZERO and who and who.parts.has("bip01 pelvis"):
		var sk: Skeleton3D = who.skeleton
		knee_side = (sk.get_bone_global_rest(who.parts["bip01 r thigh"]).origin - sk.get_bone_global_rest(who.parts["bip01 l thigh"]).origin).normalized()
	return knee_side


func report(name_: String) -> void:
	var slips := [0.0]
	var gaps := []
	var snaps := [0.0]
	var heads := []
	var worst := {}
	var knees := 0
	var misses := 0
	for r in rows:
		knees += r.get("knee", 0)
		misses += r.get("miss", 0)
		slips.append_array(r["slip"])
		gaps.append(minf(r["gap"][0], r["gap"][1]))
		snaps.append(r["snap"])
		heads.append(r["head"])
		if r["snap"] > 6.0:
			worst[r["joint"]] = worst.get(r["joint"], 0) + 1
	slips.sort(); gaps.sort(); snaps.sort()
	var v := Vector2(who.velocity.x, who.velocity.z).length()
	print("piece %-22s %.1f m/s | slip mid %.2f p90 %.2f | toe over ground %.3f..%.3f | snap p99 %.1f max %.1f %s | bob %.3f | %s x%.2f step x%.2f" % [name_, v, slips[slips.size() / 2], slips[slips.size() * 9 / 10],
		gaps[gaps.size() / 20], gaps[gaps.size() * 19 / 20], snaps[snaps.size() * 99 / 100], snaps[-1], worst, heads.max() - heads.min(), who.legs.current_animation, who.legs.speed_scale, who.stretch])
	print("piece   %-22s knee wrong %d of %d frames, miss %d" % [name_, knees, rows.size() * 2, misses])
	rows.clear()


func film(on: bool) -> void:
	filming = on and OS.has_environment("SG1_FILM")
	while filming:
		await RenderingServer.frame_post_draw
		var p := get_viewport().get_texture().get_image()
		p.convert(Image.FORMAT_RGB8)
		p.save_jpg(OS.get_environment("SG1_TEST").path_join("g%05d.jpg" % pictures), 0.85)
		pictures += 1


## A stage of its own, high over the map: a floor with a line every metre, a ramp up and down, and stairs.
func stage(at: Vector3) -> Vector3:
	var room := StaticBody3D.new()
	main.add_child(room)
	room.global_position = at
	var box := func(size: Vector3, where: Vector3, tint: Color, tilt := 0.0, solid := true) -> void:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.mesh.size = size
		m.mesh.material = StandardMaterial3D.new()
		m.mesh.material.albedo_color = tint
		m.position = where
		m.rotation.z = tilt
		room.add_child(m)
		if solid:
			var c := CollisionShape3D.new()
			c.shape = BoxShape3D.new()
			c.shape.size = size
			c.transform = m.transform
			room.add_child(c)
	box.call(Vector3(40, 1, 24), Vector3(10, -0.5, 0), Color(0.45, 0.47, 0.5))
	for i in 24:
		box.call(Vector3(0.03, 0.004, 24), Vector3(i - 2, 0.0, 0), Color(0.85, 0.7, 0.2), 0.0, false)
	var slope := deg_to_rad(20.0)
	box.call(Vector3(5, 0.4, 3), Vector3(2, 0, 6) + Vector3(cos(slope), sin(slope), 0) * 2.5 - Vector3(-sin(slope), cos(slope), 0) * 0.2, Color(0.4, 0.5, 0.42), slope)
	box.call(Vector3(5, 0.4, 3), Vector3(2 + 10 * cos(slope), 0, 6) + Vector3(-cos(slope), sin(slope), 0) * 2.5 - Vector3(sin(slope), cos(slope), 0) * 0.2, Color(0.4, 0.5, 0.42), -slope)
	for i in 14:
		var n := mini(i, 13 - i) + 1
		box.call(Vector3(0.32, 0.17 * n, 3), Vector3(2.16 + 0.32 * i, 0.085 * n, -6), Color(0.5, 0.42, 0.4))
	if OS.get_environment("SG1_ONLY") == "stones":               # an uneven boulder, in flat pieces as the rocks of the maps are
		var bumps := FastNoiseLite.new()
		bumps.seed = 4
		bumps.frequency = 0.55
		var high := func(x: float, z: float) -> float: return maxf(1.25 * (1.0 - pow(Vector2(x / 2.6, z / 2.2).length(), 2.0)) + bumps.get_noise_2d(x, z) * 0.45, -0.2)
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_smooth_group(-1)
		var points := PackedVector3Array()
		for i in 16:
			for k in 14:
				var q := []
				for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var x: float = -2.8 + (i + c[0]) * 0.35
					var z: float = -2.45 + (k + c[1]) * 0.35
					q.append(Vector3(x, high.call(x, z), z))
				points.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
		for v in points:
			s.add_vertex(v)
		s.generate_normals()
		var rock := MeshInstance3D.new()
		rock.mesh = s.commit()
		rock.material_override = StandardMaterial3D.new()
		rock.material_override.albedo_color = Color(0.42, 0.4, 0.36)
		rock.position = Vector3(5, 0, 0)
		room.add_child(rock)
		var c := CollisionShape3D.new()
		c.shape = ConcavePolygonShape3D.new()
		c.shape.set_faces(points)
		c.shape.backface_collision = true
		c.position = rock.position
		room.add_child(c)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	main.add_child(sun)
	return at


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Sets the map's scenes off until there has been none for a while: one moves whoever stands in it and puts him under its script.
func settle(longest := 30.0) -> float:
	var waited := 0.0
	var quiet := 0.0
	while waited < longest and quiet < 0.7:
		if main.mission and (main.mission.scene_on or main.player.scripted):
			main.mission.skip = true
			quiet = 0.0
		else:
			quiet += get_process_delta_time()
		waited += get_process_delta_time()
		await get_tree().process_frame
	return waited


func play() -> void:
	if OS.has_environment("SG1_FILM"):
		Engine.max_fps = 0
	await wait(1.5)
	while not main.begun:                                        # the map is still loading: its opening scene comes with it
		await get_tree().process_frame
	var waited := await settle()
	print("piece gym: the opening is over after %.1f s" % waited)
	if not OS.has_environment("SG1_FILM"):
		Engine.max_fps = 60                                         # the same frames a second every run, or no two reports can be compared
	var p: CharacterBody3D = main.player
	for f in main.squad:
		f.hide()
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.global_position += Vector3.UP * 60
	p.hide()
	var from := stage(p.global_position + Vector3.UP * 150.0)
	var ahead := Vector3.RIGHT
	side = Vector3.BACK
	await wait(0.2)
	film(true)
	for w in OS.get_environment("SG1_GYM").split(","):
		if w == "player":
			p.show()
			p.scripted = false                                    # a map's opening scene leaves him under its script
			p.free_will()
			who = p
			for c in p.gaits:
				print("gait player %s speed %.2f way %.2f time %.2f" % [c, p.gaits[c]["speed"], p.gaits[c]["way"], p.gaits[c]["time"]])
			p.put(from + ahead * 8.0)
			var list := ["forward", "back", "left", "right", "forward left", "forward right", "back left", "back right", "forward crouch", "back crouch", "left crouch", "forward zoom", "left zoom", "forward", "left", "right", "forward", "back", "forward right", "forward left"]
			if OS.has_environment("SG1_KEYS"):                    # only these, e.g. "crouch,forward crouch"
				list = Array(OS.get_environment("SG1_KEYS").replace("~", " ").split(","))
			for keys in list:
				await settle()                                       # a scene of the map would take him over mid-run
				last = {}; before = {}; rows.clear()
				p.put(from + ahead * 8.0) if p.global_position.distance_to(from + ahead * 8.0) > 6.0 else null
				p.yaw = atan2(-ahead.x, -ahead.z)                      # the stage runs along ahead; he has to face that way
				p.facing = p.yaw
				p.pitch = 0.0
				pause_ = 0.12
				for k in String(keys).split(" "):
					Input.action_press(k)
				print("film %05d %s" % [pictures, keys])
				await wait(0.4)
				report("player turn-in " + keys)
				await wait(0.9)
				report("player " + keys)
				for k in String(keys).split(" "):
					Input.action_release(k)
			await wait(0.6)
			report("player stop")
			continue
		who = main.pawn(w, "staff" if w in ["jaffa", "tealc"] else "p90", from + Vector3.UP * 0.3, 0)
		who.tag = w
		who.script_of = "gym"
		await get_tree().process_frame
		for c in who.gaits:
			var g: Dictionary = who.gaits[c]
			print("gait %s %s off %s speed %.2f way %.2f time %.2f bob %.3f L %s R %s" % [w, c, g["off"], g["speed"], g["way"], g["time"], g["bob"], "".join(g["bears"][0].map(func(b): return "#" if b else ".")), "".join(g["bears"][1].map(func(b): return "#" if b else "."))])
		var steep := OS.get_environment("SG1_ONLY") == "stairs"
		for g in [] if steep or OS.get_environment("SG1_ONLY") == "stones" else [[1.2, 0], [1.8, 0], [1.8, 3], [2.6, 3], [3.75, 3], [5.6, 3], [2.0, 4]]:          # 4: crouched
			if w == "jaffa" and g[0] > 4.0 or OS.get_environment("SG1_ONLY") == "sprint" and g[0] < 5.0 or OS.get_environment("SG1_ONLY") == "walk" and (g[0] > 2.0 or g[1] > 0):
				continue
			who.pace = g[0]
			who.gait = "sprint"
			who.alertness = mini(g[1], 3)
			who.crouched = g[1] == 4
			print("film %05d %s %s" % [pictures, w, g])
			who.put(from)
			who.rotation.y = atan2(-ahead.x, -ahead.z)
			await wait(0.5)                                       # it stands first: being put here is no start
			last = {}; before = {}; rows.clear()
			pause_ = 0.03
			who.path = PackedVector3Array([from + ahead * 16.0])
			await wait(0.45)
			report("%s start %.1f" % [w, g[0]])
			await wait(1.3)
			report("%s %.1f %s" % [w, g[0], ["calm", "", "", "ready", "crouched"][g[1]]])
			who.path = PackedVector3Array()
			await wait(0.55)
			report("%s stop %.1f" % [w, g[0]])
		if OS.get_environment("SG1_ONLY") == "stones":
			for g in [[1.6, 0], [2.6, 3], [3.75, 3]]:
				for z in [-0.6, 0.0, 0.7]:
					who.path = PackedVector3Array()
					who.put(from + Vector3(1.2, 0.05, z))
					who.rotation.y = atan2(-ahead.x, -ahead.z)
					who.pace = g[0]
					who.alertness = g[1]
					last = {}; before = {}; rows.clear()
					pause_ = 0.12
					who.path = PackedVector3Array([from + Vector3(9.0, 0, z)])
					for i in 6:
						await wait(5.6 / g[0] / 6.0)
						if z == 0.0:
							await RenderingServer.frame_post_draw
							var p_ := get_viewport().get_texture().get_image()
							p_.convert(Image.FORMAT_RGB8)
							p_.save_jpg(OS.get_environment("SG1_TEST").path_join("s%.0f-%d.jpg" % [g[0] * 10, i]), 0.9)
					report("%s stone %.1f z%.1f" % [w, g[0], z])
			who.queue_free()
			continue
		if OS.get_environment("SG1_ONLY") in ["sprint", "walk"]:
			who.queue_free()
			continue
		if not steep:
			who.crouched = false
			who.put(from + ahead * 4.0)
			who.pace = 2.0
			who.alertness = 0
			last = {}; before = {}; rows.clear()
			pause_ = 0.12
			who.path = PackedVector3Array([from + ahead * 7.0, from + ahead * 7.0 + side * 2.0, from + ahead * 4.0 + side * 2.0, from + ahead * 4.0])
			await wait(4.5)
			report(w + " corners")
		for g in [[2.0, 0], [3.75, 3]]:
			for way in [["ramp", 6.0], ["stairs", -6.0]]:
				who.path = PackedVector3Array()
				var foot: Vector3 = from + Vector3(0, 0, way[1])
				who.put(foot)
				who.rotation.y = atan2(-ahead.x, -ahead.z)
				who.pace = g[0]
				who.alertness = g[1]
				last = {}; before = {}; rows.clear()
				pause_ = 0.12
				who.path = PackedVector3Array([foot + ahead * 14.0])
				await wait(12.0 / g[0])
				report("%s %s %.1f" % [w, way[0], g[0]])
		who.queue_free()
		await wait(0.1)
	filming = false
	get_tree().quit()
