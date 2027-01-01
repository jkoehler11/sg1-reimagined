extends Node
## For films (SG1_SHOW=1): a Jaffa falls, his weapons are picked up, tried and switched.
var main: Node3D
var p: CharacterBody3D
var foe: Variant = null
var home := Vector3.ZERO


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func press(what: String, s := 0.1) -> void:
	await get_tree().process_frame                               # as a real key: before anyone looks
	Input.action_press(what)
	await wait(s)
	Input.action_release(what)


func turn_to(at: Vector3, s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		t += delta
		var d: Vector3 = at - p.camera.global_position
		p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), 1.0 - exp(-delta * 9.0))
		p.pitch = lerpf(p.pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.9, 0.5), 1.0 - exp(-delta * 9.0))


func meet(ahead: Vector3, far: float) -> void:
	for j in get_tree().get_nodes_in_group("jaffa"):
		if j.dead <= 0:
			j.queue_free()
	p.put(home)
	foe = main.spawn_jaffa(NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, p.global_position + ahead * far))


func fight(shots: int, hold := 0.1) -> void:
	for i in shots:
		if not is_instance_valid(foe) or foe.dead > 0:
			break
		p.health = maxf(p.health, 60.0)
		await turn_to(foe.global_position + Vector3.UP * 1.15, 0.45)
		await press("fire", hold)
	await wait(1.0)


func go_to(at: Vector3, near := 0.9) -> void:
	var t := 0.0
	Input.action_press("forward")
	while t < 2.5 and Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() > near:
		await turn_to(at + Vector3.UP * 0.5, 0.05)
		t += 0.05
	Input.action_release("forward")


func take_all() -> void:
	for k in 3:
		var best: Node3D = null
		for l in main.loose:
			if is_instance_valid(l["node"]) and not p.kit.has(l["kind"]) and l["node"].global_position.distance_to(p.global_position) < 14.0:
				best = l["node"]
		if best == null:
			return
		await go_to(best.global_position)
		await wait(0.9)
		await press("use")
		await wait(1.3)


func _ready() -> void:
	await wait(1.0)
	p = main.player
	var at_: Vector3 = p.global_position
	var best := 0.0
	var way_ := Vector3.FORWARD
	for s in main.starts:
		for i in 12:
			var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12)
			var free := 99.0
			for tall in [0.4, 1.2]:
				for off in [-0.6, 0.0, 0.6]:
					var from: Vector3 = s["at"] + Vector3.UP * tall + way.cross(Vector3.UP) * off
					var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 14.0, 1))
					free = minf(free, from.distance_to(hit["position"]) if hit else 14.0)
			if free > best:
				best = free
				at_ = s["at"]
				way_ = way
	home = at_
	p.put(at_)
	p.yaw = atan2(-way_.x, -way_.z)
	if OS.get_environment("SG1_SHOW") == "zat":
		await zat(way_)
		return
	await wait(0.8)
	meet(way_, 5.5)
	await fight(8, 0.35)
	await wait(1.2)                                              # the body comes to rest
	if not p.kit.has("zat"):
		main.lay_down("zat", p.global_position + way_ * 2.5 + way_.cross(Vector3.UP) * 1.2 + Vector3.UP)
	await take_all()
	for i in 4:
		await press("arm_next")
		await wait(1.1)
	for kind in ["zat", "staff"]:
		p.change_to(kind)
		await wait(0.8)
		meet(way_, 5.5)
		await fight(6)
	await press("view")
	p.change_to("pistol")
	meet(way_, 5.5)
	await wait(0.8)
	await fight(8)
	await press("arm_before")
	await wait(1.5)
	print("piece show: carries %s" % [p.carried()])


func zat(way: Vector3) -> void:
	p.pick_up("zat", 0)
	await wait(1.2)
	for view in 2:
		meet(way, 3.2)
		await turn_to(foe.global_position + Vector3.UP * 1.1, 0.7)
		await press("fire")
		await wait(2.2)
		if is_instance_valid(foe) and foe.doll:
			await turn_to(foe.doll.middle(), 0.8)
			await press("fire")
			await wait(1.3)
			await turn_to(foe.doll.middle(), 0.4)
			await press("fire")
		await wait(2.2)
		if OS.get_environment("SG1_ZAT") == "third":              # only the hits
			if view == 0:
				await press("view")
				await wait(0.5)
			continue
		p.put(home)
		p.pitch = 0.0
		p.yaw = atan2(-way.x, -way.z) + PI * 0.55                  # off it goes, and the weapon closes
		Input.action_press("forward")
		await wait(2.6)
		Input.action_release("forward")
		await wait(0.5)
		p.put(home)
		p.yaw = atan2(-way.x, -way.z)
		if view == 0:
			await press("view")
			await wait(0.6)
	print("piece show: done")
