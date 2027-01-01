extends Node
## Plays a mission without a player: goes to whatever the script waits for next, and says what happened.
var main: Node3D
var clock := 0.0
var shot := 0
var stuck := 0.0
var goals := []
var pace := {}
var gpu := []


func _ready() -> void:
	Engine.time_scale = OS.get_environment("SG1_SPEED").to_float() if OS.has_environment("SG1_SPEED") else 1.0
	Engine.max_physics_steps_per_frame = 32
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	play()


func _process(delta: float) -> void:
	clock += delta
	if clock > 3.0:
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))


func picture(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("m%02d-%s.jpg" % [shot, name_]), 0.85)
	shot += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func scene() -> void:
	var n := 0
	while main.mission.scene_on:
		n += 1
		if n % 8 == 1 and n < 60:
			await picture("scene")
		if OS.has_environment("SG1_SKIP") and n > 4:
			main.mission.skip = true
		await wait(0.5)


func numbers() -> void:
	if OS.has_environment("SG1_RECORD"):
		var r := AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0) as AudioEffectRecord
		r.get_recording().save_to_wav(OS.get_environment("SG1_TEST").path_join("music.wav"))
	print("piece of music: %d played, mood %s, ran dry %d times: %s" % [main.music.played.size(), main.music.MOODS[main.music.mood], main.music.short, " ".join(main.music.played)])
	gpu.sort()
	print("graphics card %.1f ms a frame, slowest twentieth %.1f ms; frames a second %d; video memory %d MB" % [gpu[gpu.size() / 2], gpu[gpu.size() * 19 / 20], Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])


## Only looks around, and measures: from the start, then from the places of the objectives.
func look() -> void:
	var p: CharacterBody3D = main.player
	gpu.clear()
	var map := p.get_world_3d().navigation_map
	var from := p.global_position
	for o in main.mission.objectives:
		if o["name"]:
			var way := NavigationServer3D.map_get_path(map, from, o["at"], true)
			var long := 0.0
			for i in range(1, way.size()):
				long += way[i].distance_to(way[i - 1])
			print("path to %s: %.0f m, ends %.1f m from it" % [o["name"], long, way[-1].distance_to(o["at"]) if way else INF])
	for o in main.mission.objectives:
		if o["name"] and not main.leaving:
			p.put(NavigationServer3D.map_get_closest_point(map, o["at"]) + Vector3.UP * 0.3)   # markers can lie under the ground
			for turn in 2:
				p.yaw += PI * 0.7
				await wait(1.2)
				if main.leaving:
					break
				await picture("look")
				print("piece %s: on the ground %s, %.1f m from where it was put" % [o["name"], p.is_on_floor(), p.global_position.distance_to(NavigationServer3D.map_get_closest_point(map, o["at"]))])
	for shown in [true, false, true]:                          # what the plants cost, standing still
		main.plants.visible = shown
		await wait(1.0)
		var first := Engine.get_process_frames()
		await wait(2.5)
		print("plants %s: %.0f frames a second" % [shown, (Engine.get_process_frames() - first) / 2.5])
		print("time: process %.1f ms, physics %.1f ms a step, graphics card %.1f, setting up %.1f, drawing calls %d, at %s" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), p.global_position.snapped(Vector3.ONE * 0.1)])
	numbers()
	get_tree().quit()


## SG1_CALLS=1: those of the map whose death calls others (DeathEvent of a single one, not of his squad) are let in and fall. Tells who came.
func calls() -> void:
	for a in main.actors.values():
		var rings: bool = a["class"] == "TransportRings"
		if not rings and a["class"] != "IntelligentSpawner":
			continue
		var squad: Dictionary = main.actors.get(main.Mission.object(a["properties"].get("SpawnRoster" if rings else "Squad")), {})
		var asks := []
		for ref in squad.get("properties", {}).get("Members", []):
			var e := String(main.actors.get(main.Mission.object(ref), {}).get("properties", {}).get("DeathEvent", ""))
			if e:
				asks.append(e)
		if asks.is_empty():
			continue
		var before := get_tree().get_nodes_in_group("team1")
		main.mission.trigger(a)
		await wait(8.0 if rings else 1.0)
		var new_ := get_tree().get_nodes_in_group("team1").filter(func(j): return not j in before)
		before = get_tree().get_nodes_in_group("team1")
		for j in new_:
			j.hurt(9999.0, Vector3.FORWARD, main.player)
			await wait(0.3)
		await wait(12.0)
		var came := get_tree().get_nodes_in_group("team1").filter(func(j): return not j in before)
		print("piece calls %s: %d fell, asked for %s, %d came %s" % [a["name"], new_.size(), asks, came.size(), came.map(func(j): return j.global_position.snappedf(0.1))])
	get_tree().quit()


## SG1_SAYS=m02_22_i_oneill,...: the map's own talk with these names, and what is said before and after it (mission.gd, BESIDE). Tells what is
## said, by its length in seconds. SG1_SAYS=- only listens to what the map says by itself.
func says() -> void:
	var names := OS.get_environment("SG1_SAYS").to_lower().split(",")
	var last := [""]
	var watch := Timer.new()
	add_child(watch)
	watch.timeout.connect(func():
		var m: Node = main.mission
		if m.speaker.playing and str(m.speaker.stream) != last[0]:
			last[0] = str(m.speaker.stream)
			print("piece says ", m.talker.kind if m.talker and "kind" in m.talker else "somebody", " %.2f" % m.speaker.stream.get_length(), " scene " if m.scene_on else ""))
	watch.start(0.05)
	for a in main.actors.values():
		var p: Dictionary = a["properties"]
		if String(p.get("DialogueName", "")).to_lower() in names:
			print("piece talk ", p["DialogueName"], " ", p.get("TalkerTag", ""))
			await main.mission.talk(p)
			print("piece talk over at ", Time.get_ticks_msec())
	if names[0] != "-":
		get_tree().quit()


## Close pictures of the map's own fires, by the names of their emitters: from the side, from near, from above.
func fires() -> void:
	var p: CharacterBody3D = main.player
	var eye := Camera3D.new()
	main.add_child(eye)
	eye.fov = 45
	for n in OS.get_environment("SG1_FIRES").split(","):
		var at: Vector3 = main.place(main.actors[n]["properties"]["Location"]) + Vector3.UP * 0.35
		var open := Vector3.BACK                                 # where nothing is in the way
		var far := 0.0
		for i in 16:
			var d := Vector3.BACK.rotated(Vector3.UP, i * TAU / 16)
			var hit := eye.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + d * 0.5, at + d * 9.0, 1))
			var free: float = at.distance_to(hit["position"]) if hit else 9.0
			if free > far:
				far = free
				open = d
		p.put(at + open * minf(far - 0.6, 3.5))
		p.hide()
		for v in [[6.0, 0.4], [2.0, 0.1], [1.7, 1.2]]:
			eye.look_at_from_position(at + open * minf(v[0], far - 0.4) + Vector3.UP * v[1], at)
			eye.current = true
			await wait(1.0)
			for k in 2:
				await picture("fire")
				await wait(0.15)
	numbers()
	get_tree().quit()


## Stands among the Jaffa of a few places and lets the squad do the work: is it a fight?
func fight() -> void:
	var p: CharacterBody3D = main.player
	Engine.time_scale = 1.5
	for n in OS.get_environment("SG1_FIGHT").split(","):
		p.put(main.place(main.actors[n]["properties"]["Location"]) + Vector3.UP * 0.5)
		for i in main.squad.size():
			main.squad[i].put(main.beside(i))
		var before: int = main.kills
		var well: float = p.health
		for t in 12:
			await wait(1.5)
			var foes := get_tree().get_nodes_in_group("team1")
			for x in foes:
				if x.sees(p):
					var d: Vector3 = x.global_position - p.global_position
					p.yaw = atan2(-d.x, -d.z)
					break
			if t in [1, 3, 6]:
				await picture("fight")
		var all := get_tree().get_nodes_in_group("team1")
		print("fight at %s: %d Jaffa down, %d left (%d awake, %d follow a script), player %d to %d, squad %s" % [n, main.kills - before, all.size(), all.filter(func(x): return x.awake).size(), all.filter(func(x): return x.script_of != "").size(), well, p.health, main.squad.map(func(x): return int(x.health))])
	numbers()
	get_tree().quit()


func play() -> void:
	if OS.has_environment("SG1_STUDIO") or OS.has_environment("SG1_GYM"):
		var film := Node.new()
		film.set_script(load("res://gym.gd" if OS.has_environment("SG1_GYM") else "res://studio.gd"))
		film.main = main
		add_child(film)
		return
	while not main.begun:
		await get_tree().process_frame
	await wait(1.0)
	var p: CharacterBody3D = main.player
	await picture("start")
	await scene()
	await wait(0.5)
	await picture("free")
	if OS.has_environment("SG1_DIE"):
		main.mission.fire(OS.get_environment("SG1_DIE"))
		var back: Vector3 = main.checkpoint
		p.put(p.global_position + Vector3(4, 0.5, 0))
		await wait(0.5)
		p.health = 1.0
		p.hurt(500.0, p.global_position + Vector3.FORWARD * 3)
		await wait(0.6)
		print("health after the blow: %d" % p.health)
		await picture("dead")
		await wait(7.0)
		print("health after the wait: %d, %.1f m from the checkpoint, on the ground %s" % [p.health, p.global_position.distance_to(back), p.is_on_floor()])
		await picture("back")
		numbers()
		get_tree().quit()
		return
	if OS.has_environment("SG1_MOODS"):                        # the moods asked for by hand, at the seconds given
		main.mission.fire("GotoambientMusic")
		await wait(12.0)
		main.mission.fire("GotoCombatMusic")
		await wait(14.0)
		main.mission.fire("GotoambientMusic")
		await wait(10.0)
		numbers()
		get_tree().quit()
		return
	if OS.has_environment("SG1_FIGHT"):
		await fight()
		return
	if OS.has_environment("SG1_CALLS"):
		await calls()
		return
	if OS.has_environment("SG1_SAYS"):
		await says()
		return
	if OS.has_environment("SG1_FIRES"):
		await fires()
		return
	if OS.has_environment("SG1_LOOK"):
		await look()
		return
	if main.cars:
		p.put(main.cars[0].global_position + main.cars[0].global_basis.x * 2.5 + Vector3.UP)
		await wait(0.3)
		await picture("car")
		p.enter_car(main.cars[0])
		var from: Vector3 = p.car.global_position
		Input.action_press("forward")
		await wait(3.0)
		await picture("drive")
		Input.action_release("forward")
		await wait(0.2)
		print("drove %.1f m, on the ground %s" % [p.car.global_position.distance_to(from), p.car.is_on_floor()])
		p.leave_car()
	var used := {}
	var rounds := 0
	var order := OS.get_environment("SG1_ORDER").split(",", false)
	while not main.leaving and rounds < 90:
		rounds += 1
		await scene()
		var o: Dictionary = main.mission.objective()
		var goal: Vector3 = o["at"] if o else p.global_position
		# next: a switch that is on; else the nearest zone to go off
		var best: Variant = null
		var how := ""
		for a in main.mission.switches:
			var s: Dictionary = main.mission.state[a["name"]]
			if s["on"] and not s["used"] and not used.has(a["name"]):
				best = a
				how = "use"
		if order and rounds <= order.size():                   # the order a player would meet them in
			best = main.actors[order[rounds - 1]]
			how = "use" if best["class"] == "SGUseTrigger" else "go"
			var s: Dictionary = main.mission.state[best["name"]]
			if not s["on"] or s["used"]:
				print("not ready: %s %s" % [best["name"], s])
		elif best == null or rounds % 3 != 0:
			var near := INF
			for z in main.mission.zones:
				var s: Dictionary = main.mission.state[z["actor"]["name"]]
				if s["on"] and not s["used"] and not used.has(z["actor"]["name"]) and "ChangeLevel" not in str(z["actor"]):
					var d: float = z["at"].distance_to(p.global_position)
					if d < near:
						near = d
						best = z["actor"]
						how = "go"
		if best == null:
			for z in main.mission.zones:
				if z["actor"]["properties"].get("Actions", []).any(func(x): return String(x).to_lower().contains("changelevel")):
					best = z["actor"]
					how = "leave"
		if best == null:
			break
		used[best["name"]] = true
		p.put(main.place(best["properties"]["Location"]) + Vector3.UP * 0.5)
		p.health = 1000
		await wait(0.4)
		if how == "use":
			main.mission.use(best)
		await wait(1.2)
		var foes := get_tree().get_nodes_in_group("team1")
		if foes:
			var f: Node3D = foes[0]
			for x in foes:
				if x.global_position.distance_to(p.global_position) < f.global_position.distance_to(p.global_position):
					f = x
			var d := f.global_position - p.global_position
			p.yaw = atan2(-d.x, -d.z)
		if rounds % 3 == 1 or how != "go":
			await wait(0.4)
			await picture(how)
		await wait(2.0)
		for x in get_tree().get_nodes_in_group("team1"):
			x.hurt(5000.0, Vector3.FORWARD, p)
		var now: Dictionary = main.mission.objective()
		if now and not goals.has(now["name"]):
			goals.append(now["name"])
			print("objective: ", now["name"], " (after %s %s)" % [how, best["name"]])
	await wait(0.5)
	await picture("end")
	print("done: ", main.mission.objectives.map(func(o): return "%s%s" % [o["name"].left(28), " +" if o["done"] else " -"]))
	print("kills %d, health %d, left for the next map: %s, rounds %d" % [main.kills, p.health, main.leaving, rounds])
	numbers()
	get_tree().quit()
