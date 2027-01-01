extends Node
## Where does the time go? SG1_PERF=1: stands at each objective of the map and at its start, looks three ways, and switches one thing off at a time at the slowest.
var main: Node3D
var end_ := Node.new()


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	end_.set_script(load("res://stopwatch.gd"))
	var start := Node.new()
	start.set_script(load("res://stopwatch.gd"))
	start.last = end_
	for n in [start, end_]:
		n.process_priority = -10000 if n == start else 10000
		n.process_physics_priority = n.process_priority
		add_child(n)
	go()


func wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func measure(name_: String, time := 0.8) -> float:
	var v := get_viewport().get_viewport_rid()
	await wait(0.5)
	var n := Engine.get_process_frames()
	var t := Time.get_ticks_usec()
	var card := 0.0
	var cpu := 0.0
	var worst := 0.0
	var last := t
	end_.sum = [0, 0]
	end_.steps = 0
	end_.peaks = []
	while Time.get_ticks_usec() - t < time * 1e6:
		await get_tree().process_frame
		card += RenderingServer.viewport_get_measured_render_time_gpu(v)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(v) + RenderingServer.get_frame_setup_time_cpu()
		worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
	n = Engine.get_process_frames() - n
	var ms := (Time.get_ticks_usec() - t) / 1000.0 / n
	print("perf %-34s %5.1f ms a frame (worst %5.1f): card %5.1f, drawing cpu %4.1f, scripts %4.1f a frame, %4.2f a step x%.1f; calls %d, triangles %dk, people %d" % [name_, ms, worst, card / n, cpu / n,
		end_.sum[1] / 1000.0 / n, end_.sum[0] / 1000.0 / maxi(end_.steps, 1), float(end_.steps) / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, get_tree().get_nodes_in_group("people").size()], " peaks " + ", ".join(end_.peaks.slice(0, 5)) if end_.peaks else "")
	return ms


func go() -> void:
	while not main.begun:
		await get_tree().process_frame
	await wait(1.5)
	while main.mission and main.mission.scene_on:
		main.mission.skip = true
		await wait(0.3)
	await wait(1.0)
	var p: CharacterBody3D = main.player
	var map := p.get_world_3d().navigation_map
	if OS.has_environment("SG1_FIGHT"):                      # a dozen Jaffa round him, awake
		await fight(p)
		get_tree().quit()
		return
	var places := [["start", p.global_position]]
	if main.mission:
		for o in main.mission.objectives:
			if o["name"]:
				places.append([o["name"].left(22), NavigationServer3D.map_get_closest_point(map, o["at"]) + Vector3.UP * 0.3])
	var slow := 0.0
	var at := []
	for x in places:
		if main.leaving:
			break
		p.put(x[1])
		for turn in 3:
			p.yaw += TAU / 3
			p.health = 1000
			var ms: float = await measure("%s %d" % [x[0], turn], 0.6)
			if ms > slow:
				slow = ms
				at = [p.global_position, p.yaw]
	print("perf video memory %d MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576))
	p.put(at[0])
	p.yaw = at[1]
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("m00-slow.jpg"), 0.85)
	await measure("SLOWEST as it is")
	var s: Environment = main.surround
	var v := get_viewport()
	for k in [] if DisplayServer.get_name() == "headless" else ["ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled"]:
		var was: bool = s.get(k)
		s.set(k, false)
		await measure("without " + k)
		s.set(k, was)
	main.plants.visible = false
	await measure("without plants")
	main.plants.visible = true
	for x in main.suns: x.shadow_enabled = false
	await measure("without moon shadow")
	for x in main.suns: x.shadow_enabled = true
	var people := get_tree().get_nodes_in_group("people")
	for w in people: w.process_mode = PROCESS_MODE_DISABLED
	await measure("people standing still")
	for h in get_tree().root.find_children("*_hair*", "MeshInstance3D", true, false): h.visible = false
	await measure("and without hair")
	for h in get_tree().root.find_children("*_front", "MeshInstance3D", true, false): h.visible = false
	await measure("and without faces")
	for h in get_tree().root.find_children("*_hair*", "MeshInstance3D", true, false) + get_tree().root.find_children("*_front", "MeshInstance3D", true, false): h.visible = true
	for w in people: w.visible = false
	await measure("without people")
	for w in people:
		w.visible = true
		w.process_mode = PROCESS_MODE_INHERIT
	var was_scale := v.scaling_3d_scale
	v.scaling_3d_scale = 0.5
	await measure("half the pixels a side")
	v.scaling_3d_scale = was_scale
	get_tree().quit()


func fight(p: CharacterBody3D) -> void:
	var map := p.get_world_3d().navigation_map
	if main.mission:
		for o in main.mission.objectives:
			if o["name"]:
				p.put(NavigationServer3D.map_get_closest_point(map, o["at"]) + Vector3.UP * 0.3)
				break
	await wait(0.5)
	for i in 12:
		var way := Vector3(randf_range(9, 20), 0, 0).rotated(Vector3.UP, i * TAU / 12)
		var who: Node3D = main.spawn_jaffa(NavigationServer3D.map_get_closest_point(map, p.global_position + way) + Vector3.UP * 0.3, true)
		if who:
			who.awake = true
			who.health = 100000.0
	for i in 6:
		p.health = 1000
		p.yaw += TAU / 6
		await measure("fight %d" % i, 1.2)
	print("perf video memory %d MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576))
