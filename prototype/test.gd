extends Node
## A run without a player: presses keys, takes pictures into $SG1_TEST and says what happened.

var main: Node3D
var clock := 0.0
var done := {}
var shots := [2.0, 4.0, 5.2, 7.0, 9.5, 12.0, 14.0, 16.0, 20.0]
var start := Vector3.ZERO
var far := 0.0
var was := Vector3.ZERO
var frames := 0
var worst := 0.0
var gpu := []


func once(at: float, what: String, call_: Callable) -> void:
	if clock >= at and not done.has(what):
		done[what] = true
		call_.call()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	if clock > 2.0 and clock < 20.0:
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	clock += delta
	var p: CharacterBody3D = main.player
	far = maxf(far, p.global_position.distance_to(start)) if start else 0.0
	once(0.5, "place", func(): p.spawn(main.starts[OS.get_environment("SG1_START").to_int()]))
	once(1.0, "begin", func(): start = p.global_position; print("on the floor: ", p.is_on_floor(), " at ", p.global_position))
	once(2.5, "run", func(): Input.action_press("forward"))
	once(4.5, "stop", func(): Input.action_release("forward"); print("ran ", far, " m"))
	once(4.6, "side", func(): start = p.global_position; far = 0.0; Input.action_press("back"))
	once(6.0, "side end", func(): Input.action_release("back"); print("ran back ", far, " m"))
	once(4.6, "jaffa", func():
		var at := NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, p.global_position - Basis(Vector3.UP, p.yaw).z * 5.0)
		main.spawn_jaffa(at, true); print("Jaffa at ", at))
	once(5.9, "hit", func():                                  # a Jaffa right in front, whatever the map has there
		for j in get_tree().get_nodes_in_group("jaffa"):
			j.global_position = p.global_position - Basis(Vector3.UP, p.yaw).z * 2.5
			break)
	once(6.0, "fire", func(): Input.action_press("fire"))
	once(8.0, "hold", func(): Input.action_release("fire"); print("clip ", p.clip, ", kills ", main.kills))
	once(8.2, "reload", func(): Input.action_press("reload"))
	once(11.0, "switch", func(): main.mission.fire("ST_Crystals_CloseTunnels"))
	once(13.0, "pause", func(): main.menu(true); was = p.global_position; Input.action_press("forward"))
	once(14.5, "paused", func(): Input.action_release("forward"); print("moved while paused: ", p.global_position.distance_to(was)); main.menu(false); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	once(18.0, "moved", func(): for m in main.movers["m_crystals_tunnels"]: print("crystal moved ", m["body"].position.distance_to(m["home"])))
	for o in [[5.4, 0.0], [5.7, 1.0], [6.3, 0.0], [6.6, 1.0], [8.8, 0.0], [10.4, 1.0]]:
		once(o[0], "out%s" % o[0], func(): outside(o[1] > 0, o[0]))
	for s in shots:
		once(s, "shot%s" % s, func(): get_viewport().get_texture().get_image().save_png(OS.get_environment("SG1_TEST").path_join("t%04.1f.png" % s)))
	if clock > 4.7 and clock < 11.0:                       # keep the nearest Jaffa in the sights
		for j in get_tree().get_nodes_in_group("jaffa"):
			var d: Vector3 = j.global_position + Vector3.UP * 1.2 - p.camera.global_position
			p.yaw = atan2(-d.x, -d.z)
			p.pitch = asin(d.normalized().y)
			break
	if clock > 2.0 and clock < 20.0:
		frames += 1
		worst = maxf(worst, delta)
	once(21.0, "end", func():
		print("frames %.1f a second on average, longest %.0f ms" % [frames / 18.0, worst * 1000])
		print("health %d, wave %d, kills %d, clip %d, frames a second %d" % [p.health, main.wave, main.kills, p.clip, Engine.get_frames_per_second()])
		gpu.sort()
		print("graphics card %.1f ms a frame, slowest twentieth %.1f ms" % [gpu[gpu.size() / 2], gpu[gpu.size() * 19 / 20]])
		get_tree().quit())


func outside(jaffa: bool, name_: float) -> void:
	var who: Node3D = main.player
	if jaffa:
		var all := get_tree().get_nodes_in_group("jaffa")
		if all.is_empty():
			return
		who = all[0]
	var c := Camera3D.new()
	main.add_child(c)
	c.global_position = who.global_position + who.global_basis * Vector3(1.3, 1.5, -1.9)
	c.look_at(who.global_position + Vector3.UP * 0.95)
	c.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SG1_TEST").path_join("o%04.1f.png" % name_))
	main.player.camera.current = true
	c.queue_free()
