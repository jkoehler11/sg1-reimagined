extends Node
## For tests (SG1_BOXES=1, in the cave): O'Neill runs against the chests there, crouches behind them and goes along them. Says how often a foot is
## inside something, how often a knee is drawn up beside something he stands next to, and how much the legs jerk. Pictures as b*.jpg.
const PLACES := [Vector3(-7.4, -0.9, -19.9), Vector3(15.15, 1.3, 0.9)]
var main: Node3D
var eye := Camera3D.new()
var counts := {}
var part := ""
var last := {}
var before := {}
var pictures := 0
var place_ := ""


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _process(delta: float) -> void:
	var p: CharacterBody3D = main.player
	if part == "" or not p or delta <= 0:
		return
	var c: Dictionary = counts.get_or_add(part + (place_ if OS.has_environment("SG1_EACH") else ""), {"n": 0, "in": 0, "up": 0, "jerk": [], "y": []})
	c["n"] += 1
	c["y"].append(p.shown().origin.y)
	var space := p.get_world_3d().direct_space_state
	var world: Transform3D = p.skeleton.global_transform
	for side in ["l", "r"]:
		var toe: Vector3 = world * p.skeleton.get_bone_global_pose(p.parts["bip01 %s toe0" % side]).origin
		var knee: Vector3 = world * p.skeleton.get_bone_global_pose(p.parts["bip01 %s calf" % side]).origin
		for at in [toe, knee]:
			var from := Vector3(p.global_position.x, at.y + 0.02, p.global_position.z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at + Vector3.UP * 0.02, 1))
			if hit and hit["normal"].y < 0.6 and hit["position"].distance_to(at) > 0.03:
				c["in"] += 1
				break
		if toe.y - p.global_position.y > 0.3 and p.air_time <= 0:
			c["up"] += 1
			if randf() < 0.02:
				print("piece up %s: toe %.2f over the body, body at %.2f seen at %.2f, speed %s, ground %s, jolt %.2f, clip %s, standing %s, held %s" % [place_, toe.y - p.global_position.y, p.global_position.y, p.shown().origin.y, p.velocity.snappedf(0.1), p.ground, p.jolt, p.legs.current_animation, p.standing, p.held])
		var rel: Vector3 = p.shown().affine_inverse() * knee
		if last.has(side):
			var v: Vector3 = (rel - last[side]) / delta
			if before.has(side):
				c["jerk"].append((v - before[side]).length())
			before[side] = v
		last[side] = rel


func _ready() -> void:
	main.add_child(eye)
	eye.fov = 50
	await wait(2.0)
	var p: CharacterBody3D = main.player
	p.health = 1e9
	for j in get_tree().get_nodes_in_group("jaffa"):
		j.queue_free()
	main.set("quiet", true)
	for n in ([OS.get_environment("SG1_BOXES").to_int() % 10] if OS.get_environment("SG1_BOXES").to_int() >= 10 else range(PLACES.size())):
		var free := []
		for i in 12:                                             # sides from which one can come
			var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12)
			var at := NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, PLACES[n] + way * 2.6)
			if Vector2(at.x - PLACES[n].x, at.z - PLACES[n].z).length() > 1.6 and absf(at.y - PLACES[n].y) < 1.5 and not free.any(func(f): return f.distance_to(at) < 0.8):
				free.append(at)
		for i in mini(free.size(), 5):
			for j in get_tree().get_nodes_in_group("jaffa"):
				j.queue_free()
			p.put(free[i])
			place_ = " %d%d" % [n, i]
			var d: Vector3 = PLACES[n] - p.global_position
			p.yaw = atan2(-d.x, -d.z)
			p.facing = p.yaw
			var side := d.cross(Vector3.UP).normalized()
			var aim: Vector3 = p.global_position + d.normalized() * maxf(d.length() - 1.1, 0.0) + Vector3.UP * 0.7
			for way in [side * 2.7 - d.normalized(), -side * 2.7 - d.normalized(), side * 1.8 - d.normalized() * 2.0, -side * 1.8 - d.normalized() * 2.0, -d.normalized() * 2.6 + side * 0.6]:
				eye.look_at_from_position(aim + way + Vector3.UP * 0.5, aim)
				if main.clear(aim, eye.global_position) and main.clear(aim + Vector3.DOWN * 0.4, eye.global_position):
					break
			eye.current = true
			await wait(0.25)
			for what in [["run", ["forward"], 0.9], ["press", ["forward"], 0.5], ["crouch", ["crouch"], 0.9], ["creep", ["crouch", "right"], 0.7], ["creep back", ["crouch", "left"], 0.8], ["along", ["right", "forward"], 0.6], ["stand", [], 0.5]]:
				last = {}; before = {}
				part = what[0]
				for k in ["forward", "crouch", "right", "left"]:
					if k in what[1]:
						Input.action_press(k)
					else:
						Input.action_release(k)
				await wait(what[2] * 0.5)
				await snap("%d%d-%s-a" % [n, i, what[0].replace(" ", "_")])
				await wait(what[2] * 0.5)
				await snap("%d%d-%s-b" % [n, i, what[0].replace(" ", "_")])
			part = ""
	for k in counts:
		var c: Dictionary = counts[k]
		c["jerk"].sort()
		var hop := 0.0
		for i in range(1, c["y"].size()):
			hop += maxf(absf(c["y"][i] - c["y"][i - 1]) - 0.004, 0.0) if absf(c["y"][i] - c["y"][i - 1]) < 0.4 else 0.0
		print("piece box %-13s pictures %d, foot or knee inside %.1f%%, foot up high %.1f%%, jerk p95 %.2f, body hops %.2f m" % [k, c["n"], 100.0 * c["in"] / maxi(c["n"], 1), 100.0 * c["up"] / maxi(c["n"], 1), c["jerk"][c["jerk"].size() * 95 / 100] if c["jerk"] else 0.0, hop])
	get_tree().quit()


func snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var i := get_viewport().get_texture().get_image()
	i.convert(Image.FORMAT_RGB8)
	i.save_jpg(OS.get_environment("SG1_TEST").path_join("b%s.jpg" % name_), 0.85)
