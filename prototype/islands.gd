extends Node
## Which parts of a map's ground connect: prints the pieces of the walkways, largest first.
var main: Node3D
func _ready() -> void:
	await get_tree().create_timer(3.0).timeout
	var nav: NavigationMesh = main.region.navigation_mesh
	var v := nav.get_vertices()
	var up := {}
	var top := func(x): 
		while up[x] != x: x = up[x]
		return x
	for i in v.size(): up[i] = i
	for n in nav.get_polygon_count():
		var p := nav.get_polygon(n)
		for k in range(1, p.size()):
			var a: int = top.call(p[0])
			var b: int = top.call(p[k])
			up[a] = b
	var size := {}
	for n in nav.get_polygon_count():
		var p := nav.get_polygon(n)
		var r: int = top.call(p[0])
		var area := 0.0
		for k in range(2, p.size()): area += (v[p[k - 1]] - v[p[0]]).cross(v[p[k]] - v[p[0]]).length() / 2
		var s: Array = size.get_or_add(r, [0.0, AABB(v[p[0]], Vector3.ZERO)])
		s[0] += area
		for x in p: s[1] = s[1].expand(v[x])
	var list := size.values()
	list.sort_custom(func(a, b): return a[0] > b[0])
	for s in list.slice(0, 14): print("piece %.0f m2 from %s to %s" % [s[0], s[1].position.round(), s[1].end.round()])
	var map: RID = main.get_world_3d().navigation_map
	var here: Vector3 = main.cars[0].global_position if main.cars else main.player.global_position
	var bad := 0
	var all := 0
	for a in main.actors.values():
		if a["class"] in ["RoadPathNode", "SGUseTrigger", "TriggeredScript", "Trigger", "IntelligentSpawner", "MissionObjective"]:
			var at: Vector3 = main.place(a["properties"]["Location"])
			var ask := NavigationPathQueryParameters3D.new()
			ask.map = map
			ask.start_position = here
			ask.target_position = at
			ask.path_search_max_polygons = 0
			var out := NavigationPathQueryResult3D.new()
			NavigationServer3D.query_path(ask, out)
			var gap: float = out.path[-1].distance_to(at) if out.path else INF
			all += 1
			if gap > 6.0:
				bad += 1
				print("piece-node %s %s %s gap %.0f, stops at %s" % [a["name"], a["properties"].get("Tag", ""), at.round(), gap, out.path[-1].round() if out.path else ""])
	print("piece: %d of %d places not reached from %s" % [bad, all, here.round()])
	if OS.has_environment("SG1_LINKS"):
		var reach := {}
		for a in main.actors.values():
			if a["class"] == "ReachSpec":
				for end in ["Start", "End"]:
					var n: String = String(a["properties"].get(end, "")).get_slice("'", 1)
					if n and not reach.has(n) and main.actors.has(n) and main.actors[n]["properties"].has("Location"):
						var at: Vector3 = main.place(main.actors[n]["properties"]["Location"])
						var ask := NavigationPathQueryParameters3D.new()
						ask.map = map
						ask.start_position = here
						ask.target_position = at
						ask.path_search_max_polygons = 0
						var out := NavigationPathQueryResult3D.new()
						NavigationServer3D.query_path(ask, out)
						reach[n] = out.path and out.path[-1].distance_to(at) < 2.6
		for a in main.actors.values():
			if a["class"] == "ReachSpec":
				var p: Dictionary = a["properties"]
				var x := String(p.get("Start", "")).get_slice("'", 1)
				var y := String(p.get("End", "")).get_slice("'", 1)
				if reach.get(x, false) and reach.has(y) and not reach[y]:
					print("piece-link flags %s: %s %s to %s %s" % [p.get("reachFlags"), x, main.place(main.actors[x]["properties"]["Location"]).snapped(Vector3.ONE * 0.1), y, main.place(main.actors[y]["properties"]["Location"]).snapped(Vector3.ONE * 0.1)])
		print("piece nodes reached: %d of %d" % [reach.values().count(true), reach.size()])
	if OS.has_environment("SG1_PROFILE"):
		for pair in OS.get_environment("SG1_PROFILE").split(","):
			var x: Vector3 = main.place(main.actors[pair.get_slice(":", 0)]["properties"]["Location"])
			var y: Vector3 = main.place(main.actors[pair.get_slice(":", 1)]["properties"]["Location"])
			var line := ""
			var n := int(x.distance_to(y) / 0.2)
			var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
			for i in n + 1:
				var at := x.lerp(y, float(i) / n) + Vector3.UP * 0.7
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 6.0, 1))
				line += "%.2f " % (hit["position"].y - x.y) if hit else "- "
			var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(x, y, 1 | 8))
			print("piece profile %s: %s wall %s" % [pair, line, [wall["collider"].collision_layer, wall["position"].snapped(Vector3.ONE * 0.1)] if wall else "none"])
	if OS.has_environment("SG1_PROBE"):
		var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
		for spot in OS.get_environment("SG1_PROBE").split(";"):
			var f := spot.split_floats(",")
			var at := Vector3(f[0], f[1], f[2])
			print("piece probe %s nearest walkway %s" % [at, NavigationServer3D.map_get_closest_point(map, at).snapped(Vector3.ONE * 0.01)])
			for way in [Vector3.DOWN, Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + way * 12.0, 1 | 8))
				if hit:
					print("piece    %s %.2f m, layer %d, slope %.0f, %s" % [way, at.distance_to(hit["position"]), hit["collider"].collision_layer, rad_to_deg(hit["normal"].angle_to(Vector3.UP)), hit["collider"].get_class()])
	if OS.has_environment("SG1_WALK"):
		await afoot(OS.get_environment("SG1_WALK").split(","))
	get_tree().quit()


## Steers the player over the ground with the real controls, from the first place to each of the others.
func afoot(names: PackedStringArray) -> void:
	Engine.time_scale = 3.0
	Engine.max_physics_steps_per_frame = 32
	var p: CharacterBody3D = main.player
	main.mission.over = true
	main.mission.zones.clear()
	while main.mission.scene_on:
		main.mission.skip = true
		await get_tree().process_frame
	main.mission.over = false
	main.mission.fire(OS.get_environment("SG1_FIRE"))
	await get_tree().create_timer(6.0).timeout
	p.put(main.place(main.actors[names[0]]["properties"]["Location"]))
	for n in names.slice(1):
		var to: Vector3 = main.place(main.actors[n]["properties"]["Location"])
		var ask := NavigationPathQueryParameters3D.new()
		ask.map = main.get_world_3d().navigation_map
		ask.start_position = p.global_position
		ask.target_position = to
		ask.path_search_max_polygons = 0
		var out := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(ask, out)
		var way := Array(out.path)
		var still := 0.0
		var clock := 0.0
		var jumps := 0
		var last := p.global_position
		Input.action_press("forward")
		while way and clock < 100.0:
			var d: Vector3 = way[0] - p.global_position
			d.y = 0
			if d.length() < 0.5:
				way.pop_front()
				continue
			p.yaw = atan2(-d.x, -d.z)
			p.health = 1000
			await get_tree().physics_frame
			clock += 1.0 / 120
			still = still + 1.0 / 120 if p.global_position.distance_to(last) < 0.01 else 0.0
			last = p.global_position
			if still > 0.4:
				Input.action_press("jump")
				await get_tree().physics_frame
				Input.action_release("jump")
				jumps += 1
				still = 0.0
			if jumps > 12:
				break
		Input.action_release("forward")
		print("piece walk to %s: %s, %.1f m from it after %.0f s, %d jumps, at %s" % [n, "there" if way.is_empty() else "STUCK", p.global_position.distance_to(to), clock, jumps, p.global_position.round()])
