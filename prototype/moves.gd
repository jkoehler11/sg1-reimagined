extends "res://gym.gd"
## For tests (SG1_MOVES=1): the real player, moved with the real keys on a stage, filmed by his own camera and from outside; then shots at a wall,
## the view through his own eyes and a drive. SG1_ONLY=run,aim,first,shots,car picks parts. Every picture is kept as g*.jpg.
var outside := false
var turning_ := 0.0


func _process(delta: float) -> void:
	if turning_:
		main.player.yaw += turning_ * delta
	if outside:
		super(delta)


func press(keys: String, time: float) -> void:
	await get_tree().process_frame                           # after a timer the frame is over, and a press would go unseen
	if keys.contains("use"):
		await get_tree().physics_frame
	for k in keys.split(" ", false):
		Input.action_press(k)
	await wait(time)
	for k in keys.split(" ", false):
		Input.action_release(k)


func film(on: bool) -> void:
	filming = on
	while filming:
		await RenderingServer.frame_post_draw
		var p := get_viewport().get_texture().get_image()
		p.convert(Image.FORMAT_RGB8)
		p.save_jpg(OS.get_environment("SG1_TEST").path_join("g%05d.jpg" % pictures), 0.85)
		pictures += 1
		if OS.get_environment("SG1_FRAMES") == "both":
			main.options.values["frames"] = pictures % 2 == 1
		for i in 2:
			await get_tree().process_frame


func say_(what: String) -> void:
	print("film %05d %s" % [pictures, what])


func chest_free(p: Node3D, at: Vector3) -> bool:
	return main.clear(p.global_position + Vector3.UP * 1.5, at) and main.ground_under(at)


func play() -> void:
	await wait(3.0)
	for i in 40:                                             # until nobody else has the camera
		if main.mission.scene_on:
			main.mission.skip = true
		await wait(0.1)
	var p: CharacterBody3D = main.player
	var only := OS.get_environment("SG1_ONLY") if OS.has_environment("SG1_ONLY") else "run,aim,first,shots,car"
	for f in main.squad:
		f.hide()
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.global_position += Vector3.UP * 60
	var home_ := p.global_position
	p.free_will()
	p.scripted = false
	who = p
	var from := home_
	if only.contains("run") or only.contains("aim"):
		from = stage(home_ + Vector3.UP * 150.0)
	for part_ in [["run", ""], ["aim", "zoom"]]:
		if not only.contains(part_[0]):
			continue
		p.put(from + Vector3.RIGHT * 9.0)
		p.yaw = 0.0
		p.facing = 0.0
		p.pitch = -0.1
		await wait(0.5)
		film(true)
		for v in [false, true]:
			outside = v
			side = Vector3(0.45, 0.25, -1).normalized()
			if not v:
				p.camera.current = true
			for k in ["right", "left", "forward", "forward right", "back left", "back"]:
				p.put(from + Vector3.RIGHT * 9.0)
				last = {}; before = {}; rows.clear(); pause_ = 0.1
				say_("%s %s %s" % [part_[0], k, "outside" if v else "own"])
				await press(k + " " + part_[1], 1.4)
				if v:
					report("%s %s" % [part_[0], k])
				await wait(0.35)
		filming = false
		outside = false
		p.camera.current = true
	p.put(home_)
	await wait(0.3)
	if only.contains("shots"):
		p.camera.current = true
		film(true)
		if main.cars:
			var c: Node3D = main.cars[0]
			for own in [false, true]:
				p.look_from(own)
				p.put(c.global_position + c.global_basis.x * 4.2 + Vector3.UP * 0.4)
				await wait(0.4)
				var to: Vector3 = c.global_position + Vector3.UP * 1.3 - (p.global_position + Vector3.UP * 1.6)
				p.yaw = atan2(-to.x, -to.z)
				p.facing = p.yaw
				p.pitch = atan2(to.y, 4.2)
				await wait(0.4)
				say_("shots car %s" % own)
				await press("fire", 0.45)
				await wait(0.4)
			p.put(home_)
		for own in [false, true]:
			p.look_from(own)
			var done := {}
			for a in 48:                                     # a near wall of each kind
				var way := Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 48)
				for tall in [0.1, -0.45]:
					var chest := p.global_position + Vector3.UP * 1.5
					var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + (way + Vector3.UP * tall).normalized() * 25.0, 1))
					if hit and not done.has(main.stuff_at(hit)):
						done[main.stuff_at(hit)] = [atan2(-way.x, -way.z), atan(tall), hit["position"] - way * 2.6]
			print("piece kinds near: ", done.keys())
			for k in done:
				if chest_free(p, done[k][2]):
					p.put(done[k][2])
				p.yaw = done[k][0]
				p.facing = p.yaw
				p.pitch = done[k][1]
				await wait(0.5)
				say_("shots %s %s" % [k, own])
				await press("fire", 0.45)
				await wait(0.5)
				p.put(home_)
		filming = false
	if only.contains("orders"):
		await orders(p)
	if only.contains("show"):
		await show_(p)
	if only.contains("close"):
		await close(p)
	if only.contains("hud"):
		await signs(p)
	if only.contains("first"):
		await press("view", 0.1)
		await wait(0.4)
		print("piece view toggled by its key: %s, camera at the eyes %.2f" % [p.first, p.inside])
		p.pitch = 0.0
		film(true)
		say_("first still"); await wait(0.6)
		say_("first forward"); await press("forward", 0.9)
		say_("first right"); await press("right", 0.7)
		say_("first zoom"); await press("zoom", 0.7)
		say_("first fire"); await press("fire", 0.5)
		say_("first reload"); await press("reload", 1.6)
		p.pitch = -1.1
		say_("first down"); await wait(0.6)
		p.pitch = 0.6
		say_("first up"); await wait(0.5)
		p.pitch = 0.0
		say_("first crouch"); await press("crouch forward", 1.0)
		filming = false
		await press("view", 0.1)
		await wait(0.4)
		print("piece view toggled back: %s, %.2f" % [not p.first, p.inside])
	if only.contains("jump"):
		await jumps(p, stage(home_ + Vector3.UP * 150.0))
	if only.contains("gaps"):
		await gaps(p)
	if only.contains("line"):
		await lines(p)
	if only.contains("out") and main.cars:
		await ways_out(p, main.cars[0])
	if only.contains("car") and main.cars:
		var c: Node3D = main.cars[0]
		p.enter_car(c)
		who = p
		var eye_ := eye
		film(true)
		say_("car ahead")
		for k in [["forward", 1.6], ["forward left", 1.2], ["back", 1.2]]:
			for x in String(k[0]).split(" "):
				Input.action_press(x)
			var t := 0.0
			while t < k[1]:
				await get_tree().process_frame
				t += get_process_delta_time()
				eye_.current = true
				eye_.fov = 45
				eye_.look_at_from_position(c.global_position + c.global_basis * Vector3(-5.0, 1.3, -3.4), c.global_position + Vector3.UP * 0.7)
				if Engine.get_process_frames() % 20 == 0:
					print("piece car %.1f m/s rolled %.2f steered %.2f springs %s" % [c.speed, c.rolled, c.steered, c.wheels.map(func(w): return snappedf(w[3], 0.01))])
			for x in String(k[0]).split(" "):
				Input.action_release(x)
		filming = false
	get_tree().quit()


## Gets out with the button, all over the map and at speed, then walks off. Counts how often that goes wrong.
func ways_out(p: CharacterBody3D, c: CharacterBody3D) -> void:
	var map := p.get_world_3d().navigation_map
	var start := c.global_position
	var bad := 0
	var done := 0
	seed(7)
	for i in 24:
		var near := NavigationServer3D.map_get_closest_point(map, start + Vector3(randf_range(-70, 70), 0, randf_range(-70, 70)))
		c.global_position = near + Vector3.UP * 0.6
		c.rotation.y = randf() * TAU
		c.speed = 0.0
		p.enter_car(c)
		await press("forward", 0.8 if i % 2 else 0.05)       # often into a wall
		var fast: float = c.speed
		await press("use", 0.1)
		var t := 0.0
		while p.car and t < 3.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		await wait(0.15)
		var from := p.global_position
		var far := 0.0
		for k in ["forward", "right", "back", "left"]:
			await press(k, 0.3)
			far = maxf(far, p.global_position.distance_to(from))
		done += 1
		var wrong: bool = p.car != null or far < 0.8 or p.global_position.distance_to(c.global_position) > 9.0
		if wrong:
			bad += 1
		print("piece out %d at %.1f m/s took %.2f s, walked %.1f m, %.1f m from the car%s" % [i, fast, t, far, from.distance_to(c.global_position), "  WRONG" if wrong else ""])
	print("piece out: %d of %d wrong" % [bad, done])


## One hit on each kind of surface, seen from close by.
func close(p: Node3D) -> void:
	var done := {}
	var space := p.get_world_3d().direct_space_state
	for i in 900:
		var way := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.2), randf_range(-1, 1)).normalized()
		var from := p.global_position + Vector3.UP * 1.5
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 40.0, 1))
		if hit and not done.has(main.stuff_at(hit)):
			done[main.stuff_at(hit)] = [hit, way]
	done["staff"] = done["stone"]
	for k in done:
		var hit: Dictionary = done[k][0]
		eye.current = true
		eye.fov = 50
		eye.look_at_from_position(hit["position"] - done[k][1] * 1.6 + hit["normal"] * 0.3 + Vector3.UP * 0.1, hit["position"])
		await wait(0.3)
		say_("close %s %s" % [k, hit["position"]])
		film(true)
		if k == "staff":
			main.bolt(p, hit["position"] - done[k][1] * 1.4, done[k][1])
			await wait(0.9)
			filming = false
			await wait(0.1)
			continue
		main.fx.impact(hit)
		for i in 5:
			await main.get_tree().process_frame
		for q in main.fx.get_children():
			if q is CPUParticles3D:
				print("piece particles %s %s emitting %s time %.2f box %s mesh %s" % [q.global_position, q.amount, q.emitting, q.lifetime, q.capture_aabb(), q.mesh])
		main.fx.impact(hit)
		await wait(0.06)
		main.fx.impact(hit)
		await wait(0.5)
		filming = false
		await wait(0.1)
	p.camera.current = true


func key(k: Key) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.12)


func look_at_(p: CharacterBody3D, at: Vector3) -> void:
	for i in 20:                                             # the camera follows after him, so more than once
		var d: Vector3 = at - p.camera.global_position
		p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), 0.6)
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await main.get_tree().physics_frame


func team_line(what: String, p: Node3D) -> void:
	for f in main.squad:
		var far: float = f.global_position.distance_to(f.cover) if f.cover != Vector3.INF else -1.0
		print("piece orders, %s: %s covering %s, %.1f m from it, low %s, crouched %s, %.1f m from O'Neill, fires %s, health %d, at %s, way %d, awake %s, script %s, think %.2f, tries %d, called %.1f, firing %.2f, scene %s, velocity %s" % [what, f.tag, f.covering, far, f.cover_low, f.crouched, f.global_position.distance_to(p.global_position), main.team_view.fires(f), f.health, f.global_position.snappedf(0.1), f.path.size(), f.awake, f.script_of, f.think, f.cover_tries, f.called, f.firing, main.mission.scene_on, f.velocity.snappedf(0.1)])


## The orders to the team, with the real keys: all into cover, a Jaffa, back, one alone, and fire.
func orders(p: CharacterBody3D) -> void:
	for f in main.squad:
		f.show()
		f.process_mode = Node.PROCESS_MODE_INHERIT
		f.free_will()
		f.put(main.beside(f.squad_place))
	await wait(1.5)
	film(true)
	var t := Time.get_ticks_msec()
	await key(KEY_T)
	say_("orders all cover"); await wait(5.0)
	team_line("all into cover", p)
	var j: CharacterBody3D = main.spawn_jaffa(main.free_place(p.global_position - Basis(Vector3.UP, p.yaw).z * 18.0) + Vector3.UP * 0.3)
	say_("orders a Jaffa"); 
	for i in 4:
		await wait(1.0)
		team_line("fight %d, he has %d" % [i, j.health], p)
	j.hurt(9999.0, Vector3.FORWARD, p)
	await key(KEY_T)
	say_("orders back")
	for i in 5:
		await wait(1.0)
		team_line("back %d" % i, p)
	var c: Node3D = main.squad[1]
	await look_at_(p, c.global_position + Vector3.UP * 1.1)
	await key(KEY_T)
	say_("orders one cover"); await wait(3.0)
	team_line("only " + c.tag, p)
	j = main.spawn_jaffa(main.free_place(p.global_position + Basis(Vector3.UP, p.yaw).x * 14.0) + Vector3.UP * 0.3)
	p.health = 1000.0
	await look_at_(p, j.global_position + Vector3.UP)
	await key(KEY_G)
	say_("orders fire"); await wait(0.3)
	team_line("fire", p)
	await wait(1.5)
	filming = false
	j.hurt(9999.0, Vector3.FORWARD, p)
	if main.squad[1].covering:
		main.squad[1].leave_cover()
	p.pitch = -0.9                                           # at the ground, so that nobody is meant
	await wait(0.3)
	await key(KEY_T)
	await wait(1.5)
	team_line("before he leaves", p)
	p.put(main.free_place(p.global_position + Basis(Vector3.UP, p.yaw).z * 45.0))
	await wait(1.0)
	team_line("too far away", p)


## The screen in every state that matters. SG1_FRAMES=1: with the original's border round the team; both: every second picture.
func signs(p: CharacterBody3D) -> void:
	main.options.values["frames"] = OS.get_environment("SG1_FRAMES") == "1"
	film(true)
	say_("hud calm"); await wait(0.4)
	var j: CharacterBody3D = main.spawn_jaffa(p.global_position - Basis(Vector3.UP, p.yaw).z * 9.0 + Vector3.UP * 0.3)
	await wait(0.15)
	say_("hud noticing"); await wait(0.5)
	p.hurt(420.0, Vector3.RIGHT)
	if main.squad.size() > 2:                               # one of them well, one hurt, one down
		main.squad[1].health = main.squad[1].full * 0.4
		main.squad[2].health = 0.0
		main.squad[2].down = 5.0
		main.squad[0].ordered = j                            # one has an order, the next is for another
		main.squad[0].covering = true
		main.chosen_one = main.squad[1]
	say_("hud hurt"); await wait(0.3)
	p.clip = 12
	p.scripted = false
	say_("hud shoots")
	for i in 12:
		var d: Vector3 = j.global_position + Vector3.UP * 1.3 - p.camera.global_position
		p.yaw = atan2(-d.x, -d.z)
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await press("fire", 0.08)
	await wait(0.3)
	p.take("P90Pickup"); p.take("HealthPickup")
	main.screen.feed("Checkpoint reached", Color(0.45, 0.95, 0.6))
	main.screen.goal_time = 5.0
	if main.squad:
		main.squad[0].drill = p.global_position
	say_("hud feed"); await press("crouch", 0.5)
	p.hurt(400.0, Vector3.LEFT)
	say_("hud low"); await wait(0.4)
	filming = false


## A little tour of all this for a film.
func show_(p: CharacterBody3D) -> void:
	for f in main.squad:
		f.show()
		f.global_position -= Vector3.UP * 60
		f.process_mode = Node.PROCESS_MODE_INHERIT
	p.pitch = -0.08
	await wait(0.6)
	print("film starts at %.2f" % (Engine.get_process_frames() / 30.0))
	await press("forward", 0.7)
	Input.action_press("forward")
	await press("jump", 0.1)
	await wait(0.95)
	Input.action_release("forward")
	await wait(0.35)
	await press("jump", 0.1)
	await wait(1.0)
	await press("right", 1.0)
	await press("left", 1.0)
	await press("forward right", 1.0)
	await press("zoom left", 1.4)
	await press("zoom right", 1.4)
	var c: Node3D = main.cars[0]
	var d: Vector3 = c.global_position + Vector3.UP * 1.0 - p.global_position - Vector3.UP * 1.6
	for i in 30:
		p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), 0.15)
		p.pitch = lerpf(p.pitch, atan2(d.y, Vector2(d.x, d.z).length()), 0.15)
		await main.get_tree().process_frame
	await press("fire", 0.8)
	await press("view", 0.1)
	await wait(0.6)
	await press("fire", 0.7)
	turning_ = 0.7
	await press("right forward", 1.2)
	await press("fire", 0.9)
	turning_ = 0.0
	await press("reload", 2.4)
	await press("view", 0.1)
	p.put(c.global_position + c.global_basis.x * 2.6 + Vector3.UP * 0.4)
	await wait(0.6)
	await press("use", 0.1)
	for i in 60:
		if main.mission.scene_on:
			main.mission.skip = true
		await wait(0.05)
	p.yaw = c.rotation.y + 1.0
	await press("forward", 1.6)
	await press("forward left", 1.6)
	await press("forward right", 1.2)
	await press("use", 0.1)
	await wait(1.6)


## Jumps from standing, walking on, sideways and off a height, from the side.
func jumps(p: CharacterBody3D, from: Vector3) -> void:
	for v in [["stand", "", 0.0], ["run", "forward", 0.0], ["side", "right", 0.0], ["aim", "zoom", 0.0], ["fall", "", 4.0]]:
		p.put(from + Vector3.RIGHT * 9.0 + Vector3.UP * v[2])
		p.global_position.y = from.y + v[2] + 0.05
		p.yaw = 0.0
		p.facing = 0.0
		p.pitch = 0.0
		eye.current = true
		eye.fov = 42
		film(true)
		if v[1]:
			Input.action_press(v[1])
		await wait(0.55 if not v[2] else 0.0)
		say_("jump " + v[0])
		var began := p.global_position
		var top := 0.0
		if not v[2]:
			await get_tree().process_frame
			Input.action_press("jump")
		var t := 0.0
		var air := 0.0
		var knee := 0.0
		while t < 1.5:
			await get_tree().process_frame
			var d := get_process_delta_time()
			t += d
			if t > 0.1:
				Input.action_release("jump")
			air += d if not p.is_on_floor() else 0.0
			top = maxf(top, p.global_position.y - began.y)
			knee = minf(knee, p.dip)
			eye.look_at_from_position(p.global_position + Vector3(5.2, 1.1, -1.2) if v[1] != "right" else p.global_position + Vector3(0.8, 1.1, -5.2), p.global_position + Vector3.UP * 0.95)
		if v[1]:
			Input.action_release(v[1])
		filming = false
		print("piece jump %s: %.2f m high, %.2f s in the air, %.1f m far, knees gave %.2f m" % [v[0], top, air, Vector2(p.global_position.x - began.x, p.global_position.z - began.z).length(), -knee])
		await wait(0.3)
	p.camera.current = true


## Does the barrel point at what is hit? Standing, moving, up, down, close to a wall and in both views, while firing.
func lines(p: CharacterBody3D) -> void:
	for own in [false, true]:
		p.look_from(own)
		for v in [["still", ""], ["forward", "forward"], ["left", "left"], ["right", "right"], ["back", "back"], ["crouch", "crouch"], ["zoom", "zoom"]]:
			var worst := 0.0
			var sum := 0.0
			var n := 0
			for k in String(v[1]).split(" ", false):
				Input.action_press(k)
			await get_tree().process_frame
			Input.action_press("fire")
			for i in 6:
				p.yaw += 1.05
				p.pitch = [0.0, 0.45, -0.5, 0.2, -0.25, 0.0][i]
				p.clip = 50
				var t := 0.0
				while t < 0.45:
					await RenderingServer.frame_post_draw
					t += get_process_delta_time()
					if i == 5 and t > 0.3 and n % 9 == 0 and p.muzzle:
						var c: Camera3D = p.camera
						var lit: Array = main.fx.get_children().filter(func(q): return q is CPUParticles3D and q.mesh is QuadMesh and q.lifetime < 0.06).map(func(q): return "%s at %.2f m off, age %d" % [c.unproject_position(q.global_position).round(), q.global_position.distance_to(p.barrel_mouth()), Time.get_ticks_msec() - int(q.get_meta("at", 0))])
						print("piece mouth on screen %s, flashes %s" % [c.unproject_position(p.barrel_mouth()).round(), lit])
					if t > 0.3:
						worst = maxf(worst, p.off_line)
						sum += p.off_line
						n += 1
				if i in [1, 2, 5] or true:
					get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("line-%s-%s-%d.jpg" % ["own" if own else "behind", v[0], i]), 0.85)
			Input.action_release("fire")
			for k in String(v[1]).split(" ", false):
				Input.action_release(k)
			print("piece line %s %s: off by %.1f degrees on average, %.1f at worst" % ["own eyes" if own else "behind", v[0], rad_to_deg(sum / n), rad_to_deg(worst)])
			await wait(0.2)
	p.look_from(false)


## Looks for gaps all over the map that only a long jump crosses, runs at them and jumps.
func gaps(p: CharacterBody3D) -> void:
	seed(11)
	var map := p.get_world_3d().navigation_map
	var all := NavigationServer3D.map_get_regions(map)
	var found := []
	var looked := 0
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 9000 and found.size() < 60:
		looked += 1
		var at := NavigationServer3D.region_get_random_point(all[randi() % all.size()], 1, true)
		if at == Vector3.ZERO:
			continue
		p.global_position = at + Vector3.UP * 0.05
		for k in 12:
			var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12)
			p.velocity = way * 6.0
			var up: float = p.leap()
			if p.heavy < p.WEIGHT - 0.1 and not is_nan(p.floor_at(way * 0.5)) and not is_nan(p.floor_at(-way * 0.8)) and main.clear(at + Vector3.UP * 1.0, at + way * 7.0 + Vector3.UP * 1.6):
				found.append([at, way, p.heavy])
				break
	print("piece gaps: %d found from %d places" % [found.size(), looked])
	var good := [0, 0]
	var lost := 0
	for f in found.slice(0, 13):
		var res := []
		for old in [true, false]:
			p.as_before = old
			p.put(f[0] - f[1] * 0.1 + Vector3.UP * 0.05)
			p.velocity = f[1] * 6.0
			p.yaw = atan2(-f[1].x, -f[1].z)
			p.facing = p.yaw
			p.first = false
			Input.action_press("forward")
			await p.get_tree().physics_frame
			p.velocity = f[1] * 6.0
			Input.action_press("jump")
			await wait(0.1)
			Input.action_release("jump")
			var t := 0.0
			while (p.hopped or p.winding >= 0) and t < 1.5:
				await main.get_tree().process_frame
				t += get_process_delta_time()
			var far: float = (p.global_position - f[0]).dot(f[1])
			var fell: float = p.global_position.y - f[0].y
			Input.action_release("forward")
			var ok := far > 4.0 and fell > -1.8
			res.append(ok)
			good[1 if old else 0] += 1 if ok else 0
			print("piece gap from %s %s: %.1f m far, %.1f m down, weight %.1f %s" % [f[0].round(), "original" if old else "ours", far, -fell, 9.5 if old else f[2], "" if ok else "  MISSED"])
			await wait(0.05)
		lost += 1 if res[0] and not res[1] else 0
	p.as_before = false
	print("piece gaps: %d crossed, %d with the original's jump, %d only with that" % [good[0], good[1], lost])
