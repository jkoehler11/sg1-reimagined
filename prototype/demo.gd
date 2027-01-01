extends Node
## For films (SG1_DEMO=start or the name of an actor, SG1_LONG=seconds): plays by itself, with the keys, as somebody would.
var main: Node3D
var clock := 0.0
var way := PackedVector3Array()
var step := 0
var again := 0.0
var burst := 0.0
var rest := 0.0
var side := 1.0
var swap := 0.0
var foe: Node3D
var stuck := 0.0
var ready_ := false
var switched := false
var look := Vector2.ZERO


func hold(action: String, on: float) -> void:
	if on > 0.08:
		Input.action_press(action, minf(on, 1.0))
	else:
		Input.action_release(action)


func _ready() -> void:
	while not main.begun:
		await get_tree().process_frame
	var p: CharacterBody3D = main.player
	var where := OS.get_environment("SG1_DEMO")
	await get_tree().create_timer(1.0).timeout
	while main.mission.scene_on:
		main.mission.skip = true
		await get_tree().create_timer(0.2).timeout
	if where != "start":
		var map := p.get_world_3d().navigation_map
		var at: Vector3 = NavigationServer3D.map_get_closest_point(map, main.place(main.actors[where]["properties"]["Location"]))
		var path := NavigationServer3D.map_get_path(map, p.global_position, at, true)
		var back := 0.0
		var i := path.size() - 1
		while i > 0 and back < 14.0:
			back += path[i].distance_to(path[i - 1])
			i -= 1
		p.put((path[i] if path.size() > 1 else at) + Vector3.UP * 0.4)
		p.yaw = atan2(-(at - p.global_position).x, -(at - p.global_position).z)
		for k in main.squad.size():
			main.squad[k].put(main.beside(k))
		way = NavigationServer3D.map_get_path(map, p.global_position, at, true)
		step = 1
		again = 8.0
	if OS.has_environment("SG1_DRIVE"):
		p.enter_car(main.cars[0])
	print("piece film begins at picture %d" % Engine.get_process_frames())
	ready_ = true


func choose(p: CharacterBody3D) -> void:
	foe = null
	var best := 32.0
	for j in get_tree().get_nodes_in_group("team1"):
		var d: float = j.global_position.distance_to(p.global_position)
		if j.health > 0 and j.is_visible_in_tree() and d < best and main.clear(p.global_position + Vector3.UP * 1.5, j.global_position + Vector3.UP * 1.1):
			best = d
			foe = j


func _physics_process(delta: float) -> void:
	if not ready_:
		return
	clock += delta
	var p: CharacterBody3D = main.player
	if OS.has_environment("SG1_SWITCH") and clock > OS.get_environment("SG1_SWITCH").to_float() and not switched:      # into the other view, half-way
		switched = true
		p.look_from(not p.first)
	if clock > OS.get_environment("SG1_LONG").to_float() or main.leaving:
		print("piece film: %d Jaffa down, health %d" % [main.kills, p.health])
		ready_ = false
		get_tree().quit()
		return
	if main.mission.scene_on or p.dead > 0:
		for a in ["forward", "back", "left", "right", "fire", "zoom"]:
			Input.action_release(a)
		return
	if p.car:
		drive(p, delta)
		return
	swap -= delta
	if swap < 0 or foe == null or not is_instance_valid(foe) or foe.health <= 0:
		if swap < 0:
			side = [-1.0, 1.0].pick_random()
			swap = randf_range(0.9, 1.8)
		choose(p)
	var go := Vector3.ZERO
	var to := Vector2(p.yaw, 0.0)
	if foe:
		var d: Vector3 = foe.global_position + Vector3.UP * 1.2 - p.camera.global_position
		to = Vector2(atan2(-d.x, -d.z), asin(d.normalized().y))
		var ahead := Vector3(d.x, 0, d.z)
		go = ahead.normalized().cross(Vector3.UP) * side * 0.8 + ahead.normalized() * (0.5 if ahead.length() > 14.0 else -0.4 if ahead.length() < 6.0 else 0.0)
	else:
		again -= delta
		if step >= way.size() or again < 0:
			again = 4.0
			var goal := p.global_position
			var near := 90.0
			for j in get_tree().get_nodes_in_group("team1"):
				if j.health > 0 and j.global_position.distance_to(p.global_position) < near:
					near = j.global_position.distance_to(p.global_position)
					goal = j.global_position
			if near >= 90.0:
				var o: Dictionary = main.mission.objective()
				goal = o["at"] if o else goal
			var map := p.get_world_3d().navigation_map
			way = NavigationServer3D.map_get_path(map, p.global_position, NavigationServer3D.map_get_closest_point(map, goal), true)
			step = 1
		while step < way.size() and Vector2(way[step].x - p.global_position.x, way[step].z - p.global_position.z).length() < 0.7:
			step += 1
		if step < way.size():
			go = way[step] - p.global_position
			go.y = 0
			var far := way[step]
			for k in range(step, mini(step + 4, way.size())):      # the eyes are further along than the feet
				far = way[k]
				if far.distance_to(p.global_position) > 5.0:
					break
			var d := far - p.global_position
			to = Vector2(atan2(-d.x, -d.z) + sin(clock * 0.7) * 0.18, clampf(d.y / maxf(Vector2(d.x, d.z).length(), 1.0), -0.3, 0.3) * 0.6 - 0.04 + sin(clock * 0.5) * 0.03)
			go = go.normalized()
	var want := Vector2(angle_difference(p.yaw, to.x), to.y - p.pitch)
	look = look.lerp(want * (7.0 if foe else 2.6), 1.0 - exp(-delta * 10.0))      # turns as a hand does, not at once
	p.yaw += look.x * delta
	p.pitch = clampf(p.pitch + look.y * delta, -1.0, 1.0)
	var keys := Basis(Vector3.UP, p.yaw).inverse() * go
	hold("forward", -keys.z)
	hold("back", keys.z)
	hold("left", -keys.x)
	hold("right", keys.x)
	hold("zoom", 1.0 if foe and foe.global_position.distance_to(p.global_position) > 9.0 else 0.0)
	rest -= delta
	burst -= delta
	if foe and absf(want.x) < 0.06 and absf(want.y) < 0.06 and rest < 0 and burst < 0:
		burst = randf_range(0.35, 0.7)
		rest = burst + randf_range(0.2, 0.45)
	hold("fire", 1.0 if foe and burst > 0 else 0.0)
	hold("reload", 1.0 if not foe and p.clip < 35 and fmod(clock, 1.0) < 0.1 else 0.0)
	stuck = stuck + delta if go.length() > 0.5 and Vector2(p.velocity.x, p.velocity.z).length() < 0.4 else 0.0
	hold("jump", 1.0 if stuck > 0.6 and stuck < 0.7 else 0.0)
	if stuck > 1.4:
		stuck = 0.0
		way = PackedVector3Array()


func drive(p: CharacterBody3D, delta: float) -> void:
	again -= delta
	var map := p.get_world_3d().navigation_map
	if step >= way.size() or again < 0:
		again = 6.0
		var goal: Vector3 = main.place(main.actors[OS.get_environment("SG1_DRIVE")]["properties"]["Location"])
		way = NavigationServer3D.map_get_path(map, p.car.global_position, NavigationServer3D.map_get_closest_point(map, goal), true)
		step = 1
	while step < way.size() and Vector2(way[step].x - p.car.global_position.x, way[step].z - p.car.global_position.z).length() < 4.0:
		step += 1
	if step >= way.size():
		hold("forward", 0.0)
		return
	var d: Vector3 = way[step] - p.car.global_position
	var off: float = (-p.car.global_basis.z).signed_angle_to(Vector3(d.x, 0, d.z), Vector3.UP)
	hold("forward", 1.0 if absf(off) < 0.5 else 0.6)
	hold("left", clampf(off * 2.0, 0.0, 1.0))
	hold("right", clampf(-off * 2.0, 0.0, 1.0))
	p.yaw = lerp_angle(p.yaw, atan2(p.car.global_basis.z.x, p.car.global_basis.z.z), 1.0 - exp(-delta * 2.0))
