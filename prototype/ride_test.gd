extends Node
## For tests (SG1_RIDE=1, on M02A): a picture of what lies in the tent, then a drive. Says how evenly the vehicle moves from picture to picture and how
## much it shakes before the camera, which is what is seen as stutter.
## SG1_RIDE=out drives off and gets out while it still goes, six times: what each picture costs then, who takes long, and how often the Zat opens or folds.
var main: Node3D
var slow := {}                                             # who: [longest step, all of them, how many], in millionths
var names := {}


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## SG1_RIDE=seats: pictures of those who sit in the vehicle, from all sides and from within, of their hands, and of the two at the guns wherever these point.
func seats(c: Node3D) -> void:
	var eye := Camera3D.new()
	eye.fov = 50
	c.model.add_child(eye)
	var lamp := OmniLight3D.new()
	lamp.light_energy = 1.5
	eye.add_child(lamp)
	eye.current = true
	var views := {"left": [Vector3(0.6, 0.7, -3.4), Vector3(0.2, 0.3, 0)], "right": [Vector3(0.6, 0.7, 3.4), Vector3(0.2, 0.3, 0)], "front": [Vector3(4.2, 1.5, -0.8), Vector3(0.4, 0.4, 0)],
		"back": [Vector3(-4.8, 1.2, 0.9), Vector3(-1.4, 0.4, 0)], "wheel": [Vector3(0.75, 0.75, 0.25), Vector3(0.95, 0.2, -0.7)], "guns": [Vector3(-3.4, 1.1, -2.6), Vector3(-1.7, 0.4, -0.7)],
		"hands-left": [Vector3(-1.45, 1.05, -1.75), Vector3(-1.75, 0.62, -1.0)], "hands-right": [Vector3(-2.3, 1.1, 0.75), Vector3(-1.75, 0.62, 1.05)], "hands-wheel": [Vector3(0.72, 0.95, -0.35), Vector3(1.0, 0.48, -0.62)],
		"hands-behind": [Vector3(1.25, 0.95, -0.25), Vector3(1.0, 0.48, -0.62)], "hands-wheel-left": [Vector3(0.85, 0.8, -1.15), Vector3(1.02, 0.5, -0.7)], "hands-lap": [Vector3(1.25, 0.85, 0.35), Vector3(0.9, 0.3, 0.6)]}
	main.hud["layer"].hide()
	for v in views:
		eye.position = views[v][0]
		eye.look_at(c.model.to_global(views[v][1]), c.global_basis.y)
		await wait(0.6)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("seat-%s.jpg" % v), 0.92)
	c.guns.set_physics_process(false)
	for turn in [[-100.0, 0.0], [-75.0, 0.5], [-45.0, -0.35], [-10.0, 0.3], [10.0, 0.0]]:      # as far as each gun turns, up and down
		for left in [true, false]:
			for g in c.guns.guns:
				var side: float = c.guns.side_of(g)
				g[3] = deg_to_rad(-turn[0] * side)
				g[4] = turn[1]
				c.guns.turn(g)
			eye.position = Vector3(-2.9, 1.3, -0.1 if left else 0.1) if turn[0] < -60 else Vector3(-1.2, 1.25, -2.2 if left else 2.2)
			eye.look_at(c.model.to_global(Vector3(-1.65, 0.55, -0.85 if left else 0.85)), c.global_basis.y)
			await wait(0.3)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("turn%d-%s.jpg" % [turn[0], "left" if left else "right"]), 0.9)
	main.player.camera.current = true
	await wait(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("seat-player.jpg"), 0.92)
	print("piece seats: %d sit in the %s" % [c.riders.dolls.size(), c.kind])
	main.player.leave_car()
	await wait(0.5)
	print("piece seats: %d after getting out, O'Neill is seen: %s" % [c.riders.dolls.size(), main.player.visible])
	get_tree().quit()


## SG1_RIDE=guns: stands in the vehicle among Jaffa; first the team fires by itself, then the trigger is held.
func guns(c: Node3D) -> void:
	var foes := []
	for i in 8:
		for far in [22.0, 16.0, 11.0]:
			var at: Vector3 = c.global_position + Vector3.BACK.rotated(Vector3.UP, i * TAU / 8) * far
			var hit := c.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6.0, at + Vector3.DOWN * 8.0, 1))
			if hit and main.clear(c.global_position + Vector3.UP * 2.0, hit["position"] + Vector3.UP):
				foes.append(main.spawn_jaffa(hit["position"] + Vector3.UP * 0.1, true))
				break
	print("piece guns of %s: %d Jaffa round it" % [c.kind, foes.size()])
	for turn in 2:
		if turn == 1:
			Input.action_press("fire")
		for k in 6:
			await wait(1.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("guns%d%d.jpg" % [turn, k]), 0.9)
		print("piece guns, %s: %d of %d stand, health %s" % ["held" if turn else "by themselves", foes.filter(func(j): return is_instance_valid(j) and j.health > 0).size(), foes.size(), foes.map(func(j): return roundi(j.health) if is_instance_valid(j) else 0)])
	Input.action_release("fire")
	get_tree().quit()


## SG1_RIDE=out: drives off, asks to get out while it still goes, and says what each picture costs then; again and again, from other places.
func out(c: Node3D) -> void:
	var p: CharacterBody3D = main.player
	p.kit["zat"] = p.Arsenal.full("zat")
	p.take_up("zat")
	var flips := [0]
	var open_ := [p.opening]
	get_tree().process_frame.connect(func(): flips[0] += int(p.car != null and p.opening != open_[0]); open_[0] = p.opening)
	for who in [p, c] + main.squad:                            # their steps are called from here, to see who takes long
		names[who] = "oneill" if who == p else "vehicle" if who == c else who.tag
		slow[who] = [0, 0, 0]
	p.look_from(true)                                         # through his own eyes the Zat is open while he stands
	for turn in 6:
		if not p.car:
			p.enter_car(c)
		await wait(0.4)
		var side: String = ["left", "right", ""][turn % 3]
		Input.action_press("forward")
		if side:
			Input.action_press(side, 0.5)
		await wait(1.2 + 0.35 * (turn % 5))
		var driving := await cost(0.6)
		var fast: float = c.speed
		Input.action_press("use")
		await get_tree().process_frame
		await get_tree().process_frame
		Input.action_release("use")
		if side:
			Input.action_release(side)
		if turn % 2:
			Input.action_release("forward")                    # else he goes on walking with the key he drove with
		for i in 200:
			if not p.car:
				break
			await get_tree().process_frame
		var after := await cost(1.0)
		Input.action_release("forward")
		var later := await cost(1.5)
		print("piece out %d: at %.1f m/s near %s; driving %s | just out %s | later %s" % [turn, fast, c.global_position.snappedf(0.1), driving, after, later])
		for who in [p] + main.squad:
			var at: Vector3 = c.global_transform.affine_inverse() * who.global_position
			print("piece   %s stands %s of it, floor %s, meets %d" % [who.tag if who != p else "oneill", at.snappedf(0.1), who.is_on_floor(), who.get_slide_collision_count()])
		var most := []
		for who in [p, c] + main.squad:
			most.append([names[who], snappedf(slow[who][0] / 1000.0, 0.1), snappedf(slow[who][1] / 1000.0 / maxi(slow[who][2], 1), 0.01)])
			slow[who] = [0, 0, 0]
		print("piece   longest and usual step (ms): ", most)
	print("piece out: the Zat opened or closed %d times in the vehicle" % flips[0])
	get_tree().quit()


func _physics_process(delta: float) -> void:
	for who: Node in slow:
		if who.is_physics_processing():
			who.set_physics_process(false)
		if who.can_process():
			var t := Time.get_ticks_usec()
			who._physics_process(delta)
			t = Time.get_ticks_usec() - t
			slow[who] = [maxi(slow[who][0], t), slow[who][1] + t, slow[who][2] + 1]


## Milliseconds a picture, its scripts, and one step of the physics.
func cost(time: float) -> String:
	var t := Time.get_ticks_usec()
	var n := 0
	var a := 0.0
	var b := 0.0
	var worst := 0
	var last := t
	while Time.get_ticks_usec() - t < time * 1e6:
		await get_tree().process_frame
		n += 1
		a += Performance.get_monitor(Performance.TIME_PROCESS)
		b += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		worst = maxi(worst, Time.get_ticks_usec() - last)
		last = Time.get_ticks_usec()
	return "%.1f ms (worst %.0f; process %.1f, physics %.1f)" % [(Time.get_ticks_usec() - t) / 1000.0 / n, worst / 1000.0, a * 1000.0 / n, b * 1000.0 / n]


func trace(c: Node3D) -> void:
	var met := []
	for i in c.get_slide_collision_count():
		var k: KinematicCollision3D = c.get_slide_collision(i)
		met.append("%s %.2f" % [k.get_collider().get_class() if k.get_collider() else "-", k.get_normal().y])
	print("trace %s asked %.1f real %.1f floor %s wall %s met %s" % [c.global_position.snappedf(0.1), c.speed, c.get_real_velocity().length(), c.is_on_floor(), c.is_on_wall(), met])


func _ready() -> void:
	await wait(2.0)
	for i in 60:
		if not main.mission.scene_on:
			break
		main.mission.skip = true
		await wait(0.25)
	var p: CharacterBody3D = main.player
	if main.nodes.has("Mover6"):
		var eye := Camera3D.new()
		main.add_child(eye)
		var lamp := OmniLight3D.new()
		lamp.light_energy = 0.6
		eye.add_child(lamp)
		var at: Vector3 = main.nodes["Mover6"][0].global_transform * main.nodes["Mover6"][0].get_aabb().get_center()
		for i in 8:
			var way := Vector3(0.9, 0.5, 0).rotated(Vector3.UP, i * TAU / 8)
			if main.clear(at + way, at + way.normalized() * 0.4):
				eye.look_at_from_position(at + way, at)
				break
		eye.current = true
		for i in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("tent.jpg"), 0.92)
		print("piece tent: %s, drawn with %s" % [main.nodes["Mover6"][0].visible, main.nodes["Mover6"][0].get_active_material(0)])
		eye.queue_free()
	p.camera.current = true
	var c: Node3D = main.cars[0]
	p.enter_car(c)
	await wait(0.5)
	if OS.get_environment("SG1_RIDE") == "seats":
		await seats(c)
		return
	if OS.get_environment("SG1_RIDE") == "out":
		await out(c)
		return
	if OS.get_environment("SG1_RIDE") == "guns":
		await guns(c)
		return
	print("piece from %s heading %.2f" % [c.global_position.snappedf(0.1), c.rotation.y])
	Input.action_press("forward")
	for i in 10:
		await wait(0.2)
		trace(c)
	var speeds := []
	var asides := []
	var was: Vector3 = c.model.global_position
	var view_was: Vector3 = p.camera.global_transform.affine_inverse() * was
	var t := 0.0
	while t < 5.0:
		await get_tree().process_frame
		await RenderingServer.frame_pre_draw
		var d := get_process_delta_time()
		t += d
		var now: Vector3 = c.model.global_position
		var view: Vector3 = p.camera.global_transform.affine_inverse() * now
		if int(t * 4.0) != int((t - d) * 4.0):
			trace(c)
		speeds.append(Vector2(now.x - was.x, now.z - was.z).length() / d)
		asides.append((view - view_was).length() * 1000.0)
		was = now
		view_was = view
	Input.action_release("forward")
	var jumps := []
	for i in range(1, speeds.size()):
		jumps.append(absf(speeds[i] - speeds[i - 1]))
	jumps.sort()
	asides.sort()
	print("piece ride: %d pictures, speed about %.1f m/s, changes from one picture to the next by %.2f m/s (middle), %.2f (worst twentieth); moves before the camera %.1f mm a picture (middle), %.1f (worst twentieth)" % [speeds.size(), speeds.reduce(func(a, b): return a + b, 0.0) / speeds.size(), jumps[jumps.size() / 2], jumps[jumps.size() * 19 / 20], asides[asides.size() / 2], asides[asides.size() * 19 / 20]])
	get_tree().quit()
