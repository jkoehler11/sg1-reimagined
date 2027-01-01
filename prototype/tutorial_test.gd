extends Node
## Plays the tutorial as a player would (SG1_TUTOR=1): walks to where the script wants him, uses, picks up, aims and fires with the keys, orders the team.
var main: Node3D
var shot := 0
var clock := 0.0
var hops := 0
var gpu := []


func _ready() -> void:
	Engine.time_scale = float(OS.get_environment("SG1_SPEED")) if OS.has_environment("SG1_SPEED") else 1.0
	Engine.max_physics_steps_per_frame = 32
	play()


func _process(delta: float) -> void:
	clock += delta
	gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))


## Only looks around (SG1_TUTOR=look): six places, how fast each is, and with SG1_BAKED=1:0.5,2:1 how each looks at these strengths of the painted and the general light.
func look() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	main.mission.skip = true
	await until(func(): return not main.mission.scene_on, 60.0, "opening scene over")
	var p: CharacterBody3D = main.player
	var map := p.get_world_3d().navigation_map
	for at in [[661, 6190, 59, 2.4], [-170, 1100, -34, 0.0], [-170, 1100, -34, 3.0], [-699, 311, -144, 0.0], [661, 1100, -34, 1.6], [900, 7000, 0, 1.0]]:
		p.put(NavigationServer3D.map_get_closest_point(map, main.place([at[0], at[1], at[2]])) + Vector3.UP * 0.2)
		p.yaw = at[3]
		p.pitch = 0.0
		await wait(1.5)
		gpu.clear()
		var first := Engine.get_process_frames()
		await wait(2.0)
		gpu.sort()
		print("piece speed at %s: graphics card %.1f ms, slowest twentieth %.1f ms, %.0f frames a second" % [p.global_position.snappedf(0.1), gpu[gpu.size() / 2], gpu[gpu.size() * 19 / 20], (Engine.get_process_frames() - first) / 2.0])
		for much in OS.get_environment("SG1_BAKED").split(",", false):
			RenderingServer.global_shader_parameter_set("baked_light", float(much.get_slice(":", 0)))
			main.surround.ambient_light_energy = float(much.get_slice(":", 1))
			await wait(0.5)
			await picture("baked" + much.replace(":", "-"))
	get_tree().quit()


func picture(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("m%02d-%s.jpg" % [shot, name_]), 0.85)
	shot += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func heard(name_: String) -> bool:
	return main.mission.heard.has(name_.to_lower())


func press(key: String, long := 0.1) -> void:
	await get_tree().process_frame
	Input.action_press(key)
	await wait(long)
	await get_tree().process_frame
	Input.action_release(key)


func until(what: Callable, longest: float, name_: String) -> bool:
	var since := clock
	while not what.call():
		if clock - since > longest:
			print("piece STUCK at %s after %.0f s; player at %s, doctor %s" % [name_, longest, main.player.global_position.snappedf(0.1), main.person("female_doctor").global_position.snappedf(0.1) if main.person("female_doctor") else "gone"])
			for z in main.mission.zones:
				var d: float = z["at"].distance_to(main.player.global_position)
				if d < 6.0:
					print("piece zone %s %.1f m, wide %.1f, in %s, %s" % [z["actor"]["name"], d, z["wide"], z["in"], main.mission.state[z["actor"]["name"]]])
			await picture("stuck")
			return false
		await get_tree().process_frame
	print("piece %5.1f s: %s" % [clock, name_])
	return true


## The player does not wait to be asked (SG1_EARLY=1; with "asked" he waits for that first): he opens the infirmary himself and runs ahead, and is away behind the menu while the scene at the
## range walks him in. Dr. Fraiser has to come after him all the same, and he has to be inside when the door shuts.
func early() -> void:
	var p: CharacterBody3D = main.player
	p.put(main.place([900, 6700, 20]))
	p.yaw = 0.0
	p.pitch = 1.0
	await wait(0.6)
	await picture("ducts")
	p.put(main.place([940, 7000, 20]))
	p.yaw = PI
	p.pitch = 0.8
	await wait(0.6)
	await picture("ducts")
	if OS.get_environment("SG1_EARLY") == "asked":
		await until(func(): return heard("MissionObjective_1_open_door"), 60.0, "asked to open the door")
	await walk(main.place([661, 6190, 59]))
	await press("use")
	print("piece asked before he opened it: %s" % heard("MissionObjective_1_open_door"))
	await wait(1.5)
	await walk(main.place([1279, 6059, -36]))
	await walk(main.place([1850, 3800, -36]))
	if not await until(func(): return heard("m_accessdoor"), 90.0, "Dr. Fraiser opens the next door"):
		await finish()
		return
	await walk(main.place([330, 2250, -36]))
	if not await until(func(): return main.mission.scene_on, 90.0, "scene at the range"):
		await finish()
		return
	await wait(1.0)
	main.menu(true)
	await get_tree().create_timer(20.0, true).timeout
	main.menu(false)
	await until(func(): return not main.mission.scene_on, 40.0, "range scene over")
	await wait(4.0)
	var door: Dictionary = main.movers["m_entrydoor"][0]
	print("piece the door is open: %s, he is %s at %s" % [door["open"], "inside" if p.global_position.z < 20.9 else "SHUT OUT", p.global_position.snappedf(0.1)])
	await picture("inside")
	await until(func(): return heard("M_pistol_carrier"), 60.0, "pistol on its tray")
	await finish()


## On foot along the walkways, or put there if there is no way.
func walk(to: Vector3, near_ := 0.8) -> void:
	var p: CharacterBody3D = main.player
	var map := p.get_world_3d().navigation_map
	var way := NavigationServer3D.map_get_path(map, p.global_position, to, true)
	var n := 0
	var slow := 0
	var before := heard("sm_firingrange_enter")
	var since := clock
	while n < way.size() and clock - since < 60.0:
		var d := way[n] - p.global_position
		d.y = 0
		if d.length() < 0.5:
			n += 1
			continue
		p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), 0.2)
		p.pitch = 0.0
		Input.action_press("forward")
		if heard("sm_firingrange_enter") != before:
			break
		slow = slow + 1 if Vector2(p.velocity.x, p.velocity.z).length() < 1.0 else 0
		if slow > 40:                                          # a ledge: a player would jump
			slow = 0
			hops += 1
			press("jump")
		await get_tree().physics_frame
	Input.action_release("forward")
	var left := Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length()
	if left > near_ + 1.5:
		print("piece could not walk to %s, %.1f m short, at %s, way %s" % [to.snappedf(0.1), left, p.global_position.snappedf(0.1), way])


func aim(at: Vector3) -> void:
	var p: CharacterBody3D = main.player
	for i in 6:
		var d: Vector3 = at - p.camera.global_position
		p.yaw = atan2(-d.x, -d.z) - (atan2(p.camera.global_basis.z.x, p.camera.global_basis.z.z) - p.yaw if false else 0.0)
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await get_tree().process_frame


func doctor() -> Node3D:
	return main.person("female_doctor")


func shoot_boards(tag: String, count: String) -> void:
	var since := clock
	var hits := 0
	while not heard(count) and clock - since < 70.0:
		var m: Dictionary = main.movers[tag][0]
		if m["open"]:
			await get_tree().process_frame
			continue
		await aim(m["body"].global_position + Vector3.UP * 0.9)
		await press("fire", 0.12)
		await wait(0.15)
		hits += 1
	print("piece boards %s: %s after %d shots" % [tag, "done" if heard(count) else "NOT DONE", hits])


## Shoots somebody of the base, waits for the cell and sees whether all goes on afterwards.
func brig(tag: String) -> void:
	var who: Node3D = main.person(tag)
	if who == null:
		print("piece brig: no %s here" % tag)
		return
	print("piece brig: %s at %s, seen from %s" % [tag, who.global_position.snappedf(0.1), main.player.global_position.snappedf(0.1)])
	for i in 6:
		await aim(who.global_position + Vector3.UP * (1.45 if i % 2 else 1.6))
		await picture("mark") if i == 0 else null
		await press("fire", 0.12)
		await wait(0.5)
		if who.down > 0:
			break
	print("piece brig: down %.0f after shots" % who.down)
	await wait(0.6)
	await picture("shot")
	await until(func(): return main.mission.scene_on, 10.0, "the cell")
	await wait(4.5)
	await picture("cell")
	await wait(4.0)
	await picture("cell")
	await until(func(): return not main.mission.scene_on, 20.0, "out of the cell")
	await wait(2.5)
	await picture("back")
	print("piece brig: %s stands %s, player at %s" % [tag, who.down <= 0 and not who.stunned, main.player.global_position.snappedf(0.1)])


func pick(tag: String, event: String) -> void:
	var at := Vector3.INF
	for p in main.pickups:
		if p["on"] == tag:
			at = p["at"]
	await walk(at)
	await aim(at)
	await picture("tray")
	for i in 30:
		if heard(event):
			break
		await press("use")
		await wait(0.3)
	print("piece picked up at %s: %s, has %s" % [tag, heard(event), main.player.carried()])


func play() -> void:
	while not main.begun:
		await get_tree().process_frame
	if OS.get_environment("SG1_TUTOR") == "look":
		await look()
		return
	record(true)
	await wait(3.0)
	await picture("scene")
	await wait(6.0)
	await picture("scene")
	await until(func(): return not main.mission.scene_on, 60.0, "opening scene over")
	await picture("free")
	if OS.has_environment("SG1_EARLY"):
		await early()
		return
	if not await until(func(): return heard("MissionObjective_1_open_door"), 60.0, "asked to open the door"):
		return finish()
	await walk(main.place([661, 6190, 59]))
	await until(func(): return main.mission.nearest_switch() != {}, 5.0, "the door button in reach")
	await press("use")
	await wait(1.5)
	await picture("door")
	var last := ""
	var since := clock
	while not heard("sm_firingrange_enter") and clock - since < 120.0:
		if doctor():
			await walk(doctor().global_position + (main.player.global_position - doctor().global_position).limit_length(1.4))
		await wait(0.5)
		if int(clock) % 12 == 0:
			await picture("follow")
	await until(func(): return main.mission.scene_on or heard("sm_firingrange_enter"), 5.0, "at the range")
	await wait(3.0)
	await picture("range")
	await until(func(): return not main.mission.scene_on, 30.0, "range scene over")
	if not await until(func(): return heard("M_pistol_carrier"), 60.0, "pistol on its tray"):
		return finish()
	await wait(1.0)
	await pick("m_pistol_carrier", "PistolPickup_event")
	await walk(main.place([-170, 1100, -34]))
	await walk(main.place([-699, 311, -144]))
	if not await until(func(): return heard("T_instruct_to_fire"), 60.0, "told to fire"):
		return finish()
	await aim(main.movers["m_cutout4"][0]["body"].global_position + Vector3.UP)
	await wait(0.5)
	await picture("board")
	await shoot_boards("m_cutout4", "T_next_phase")
	await picture("boards")
	if OS.has_environment("SG1_BRIG"):
		await brig("female_doctor")
	await walk(main.place([-718, 1060, -60]))
	await until(func(): return heard("M_shotgun_carrier"), 30.0, "shotgun on its tray")
	await wait(1.0)
	await pick("m_shotgun_carrier", "ShotgunPickup_event")
	if OS.has_environment("SG1_BRIG"):
		await brig("weapon_dispenser")
	await walk(main.place([13, 281, -144]))
	await until(func(): return main.movers["t_turnon_rangedoor2"][0]["open"], 20.0, "second range open")
	await wait(3.0)
	await shoot_boards("m_cutout6", "T_next_phase_shotgun1")
	await shoot_boards("m_cutout7", "T_next_phase_shotgun2")
	await walk(main.place([660, 1060, -60]))
	await until(func(): return heard("M_P90_carrier"), 40.0, "P90 on its tray")
	await wait(1.0)
	await pick("m_p90_carrier", "P90Pickup_event")
	await walk(main.place([768, 336, -144]))
	await wait(4.0)
	await shoot_boards("m_cutout8", "T_next_phase_Aiming_crouching")
	if not await until(func(): return heard("mat_trigger_sg1_arrival"), 60.0, "SG-1 comes"):
		return finish()
	await wait(8.0)
	await picture("sg1")
	await until(func(): return not main.mission.scene_on, 60.0, "arrival scene over")
	if not await until(func(): return main.mission.objective().get("name", "").contains("SG1"), 60.0, "told to order SG-1"):
		return finish()
	await wait(1.0)
	var at: Vector3 = main.drills.filter(func(d): return d["tag"].ends_with("_team"))[0]["at"]
	await aim(at)
	await picture("order")
	await press("order")
	await wait(1.5)
	await picture("ordered")
	await until(func(): return main.mission.objective().get("name", "").contains("Tealc"), 60.0, "told to order Teal'c")
	await wait(1.0)
	await aim(main.person("tealc").global_position + Vector3.UP * 1.1)
	await press("order")
	await wait(0.5)
	await picture("chosen")
	print("piece chosen: ", main.chosen_one.tag if main.chosen_one else "nobody")
	at = main.drills.filter(func(d): return d["tag"].ends_with("_tealc"))[0]["at"]
	await aim(at)
	await press("order")
	await wait(1.5)
	await picture("ordered")
	if not await until(func(): return heard("MissionObjectiveGoto_gateroom"), 60.0, "called to the gate room"):
		return finish()
	await wait(1.0)
	await walk(main.place([-2204, 5075, 0]))
	await picture("way")
	await walk(main.place([-2460, 5074, -18]))
	await until(func(): return main.leaving, 10.0, "the next map")
	finish()


## Voices, effects and music each for itself (SG1_RECORD=1), to see whether one drowns another.
func record(on: bool) -> void:
	if not OS.has_environment("SG1_RECORD"):
		return
	for bus in ["Voice", "Effects", "Music"]:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		if on:
			AudioServer.add_bus_effect(i, AudioEffectRecord.new(), 0)
			AudioServer.get_bus_effect(i, 0).set_recording_active(true)
		else:
			AudioServer.get_bus_effect(i, 0).get_recording().save_to_wav(OS.get_environment("SG1_TEST").path_join(bus.to_lower() + ".wav"))


func finish() -> void:
	await picture("end")
	record(false)
	print("done: ", main.mission.objectives.map(func(o): return "%s%s" % [o["name"].left(28), " +" if o["done"] else " -"]))
	print("left for the next map: %s, %.0f s played, %d jumps, has %s" % [main.leaving, clock, hops, main.player.carried()])
	get_tree().quit()
