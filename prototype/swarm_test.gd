extends Node
## Stands still among the creatures of mission 1 or 5 and only turns and fires (SG1_SWARM=1 on M01A or M05A): is it a fight, and can it be lost?
## SG1_ONLY=bolts on M01A: what a staff, a Zat and a bullet each do to one Replicator, and what the team carries (that also on M05A, where nobody needs a P90).
## SG1_ONLY=queen on M01A: O'Neill alone fires at the queen's front, high and low in turn; her health after every second, the most one shot took, and how long she lasts. SG1_ONLY=QueenComes: her whole fight with the team, O'Neill walking round her.
var main: Node3D
var clock := 0.0
var least := INF
var moving := OS.get_environment("SG1_ONLY") == "QueenComes"


## Aims at the nearest and holds the trigger, with a pause now and then to load.
func _physics_process(delta: float) -> void:
	clock += delta
	var p: CharacterBody3D = main.player
	var best: Node3D
	for x in get_tree().get_nodes_in_group("team1"):
		if x.health > 0 and (best == null or x.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = x
	if moving and best and p.camera:                            # as a player would: the queen first, unless a small one is at his feet, and never within her reach
		var big: Array = get_tree().get_nodes_in_group("team1").filter(func(x): return x.file == "queen" and x.health > 0)
		if big and best.global_position.distance_to(p.global_position) > 2.5:
			best = big[0]
		var near: float = big[0].global_position.distance_to(p.global_position) if big else 99.0
		for k in [["back", near < 9.0], ["left", near < 14.0]]:
			if k[1]:
				Input.action_press(k[0])
			else:
				Input.action_release(k[0])
	if best and p.camera:
		var d: Vector3 = best.middle() - p.camera.global_position
		p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), 6.0 * delta)
		p.pitch = lerpf(p.pitch, atan2(d.y, Vector2(d.x, d.z).length()), 6.0 * delta)
	if best and fmod(clock, 3.0) < 2.2:
		Input.action_press("fire")
	else:
		Input.action_release("fire")


func _ready() -> void:
	Engine.time_scale = 1.0
	await get_tree().create_timer(3.0).timeout
	if OS.get_environment("SG1_ONLY") == "bolts":
		await bolts()
		get_tree().quit()
		return
	if OS.get_environment("SG1_ONLY") == "queen":
		await queen()
		get_tree().quit()
		return
	for tag in ["InHall", "InLab", "InPower"] if main.MAP == "M05A" else ["SwarmA", "HoldWave1", "QueenComes"]:
		if main.MAP == "M01A" and OS.get_environment("SG1_ONLY") not in ["", tag]:
			continue
		var a: Dictionary = main.mission.by_tag[tag.to_lower()][0]
		for x in main.mission.by_tag[tag.to_lower()]:
			if x["class"] == "IntelligentSpawner":
				a = x
				break
		var here: Vector3 = main.place(a["properties"]["Location"]) + Vector3(0, 0.5, 9)      # beside a bending way that would be outside
		main.player.put(NavigationServer3D.map_get_closest_point(main.get_world_3d().navigation_map, here) + Vector3.UP * 0.5)
		for i in main.squad.size():
			main.squad[i].put(main.beside(i))
		for x in get_tree().get_nodes_in_group("team1"):         # each swarm by itself
			x.queue_free()
		main.player.health = main.player.full if "full" in main.player else 1000.0
		await get_tree().create_timer(0.3).timeout
		var health: float = main.player.health
		var kills: int = main.kills
		main.mission.fire(tag)
		var slow := 0.0
		for t in 42 if tag == "QueenComes" else 12:
			await get_tree().create_timer(1.0).timeout
			least = minf(least, main.player.health)
			slow = maxf(slow, 1000.0 / maxf(Engine.get_frames_per_second(), 1.0))
			if tag == "QueenComes" and t % 5 == 4:
				print("piece queen after %d s: %s, player %.0f" % [t + 1, get_tree().get_nodes_in_group("team1").filter(func(x): return x.file == "queen").map(func(x): return roundi(x.health)), main.player.health])
			if t in [2, 6, 14, 24]:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("%s-%d.jpg" % [tag, t]), 0.85)
		var left := get_tree().get_nodes_in_group("team1")
		print("piece swarm %s: %d down, %d left, player %.0f to %.0f, squad %s, nearest %.1f m, slowest second %.1f ms a frame" % [tag, main.kills - kills, left.size(), health, main.player.health,
			main.squad.map(func(x): return roundi(x.health)), left.map(func(x): return x.global_position.distance_to(main.player.global_position)).min() if left else -1.0, slow])
	get_tree().quit()


func bolts() -> void:
	set_physics_process(false)
	print("piece the squad carries ", main.squad.map(func(x): return "%s %s" % [x.who if "who" in x else x.name, x.arm_kind if "arm_kind" in x else "?"]))
	var session: Script = load("res://session.gd")
	var arsenal: Script = load("res://arsenal.gd")
	session.kit = {"staff": arsenal.full("staff")}              # as if he came with nothing but a staff
	session.arm = "staff"
	main.player.spawn(main.starts[0])
	print("piece O'Neill came with a staff and holds: ", main.player.arm_now)
	if main.MAP != "M01A":
		return
	main.mission.fire("SwarmA")
	await get_tree().create_timer(1.0).timeout
	for kind in ["staff", "zat", "bullet"]:
		var x: Node3D = get_tree().get_nodes_in_group("team1").filter(func(y): return y.health > 0)[0]
		var before: float = x.health
		var from: Vector3 = x.middle() + Vector3(0, 1.2, 0)
		if kind == "bullet":
			x.hurt(20.0, Vector3.DOWN, main.player)
		else:
			main.bolt(main.player, from, (x.middle() - from).normalized(), kind)
		for i in 20:
			await get_tree().physics_frame
		print("piece %s: Replicator %.0f to %.0f" % [kind, before, x.health if is_instance_valid(x) else 0.0])


func queen() -> void:
	set_physics_process(false)
	var p: CharacterBody3D = main.player
	main.mission.fire("QueenComes")
	await get_tree().create_timer(1.0).timeout
	for x in get_tree().get_nodes_in_group("team1"):           # only she, and only he
		if x.file != "queen":
			x.queue_free()
	for x in main.squad:
		x.process_mode = PROCESS_MODE_DISABLED
	var who: Node3D = get_tree().get_nodes_in_group("team1").filter(func(x): return x.file == "queen")[0]
	who.awake = true
	p.put(NavigationServer3D.map_get_closest_point(main.get_world_3d().navigation_map, who.global_position - who.global_basis.z * 9.0) + Vector3.UP * 0.4)
	var before: float = who.health
	var most := 0.0
	var fired := 0
	var second := 0
	var rate := Engine.physics_ticks_per_second
	print("piece queen: health %.0f, he holds %s" % [before, p.arm_now])
	while is_instance_valid(who) and who.health > 0 and fired < rate * 40:
		p.health = p.FULL
		var d: Vector3 = who.global_position + Vector3.UP * (2.0 if fired / (rate * 2) % 2 else 1.0) - p.camera.global_position
		p.yaw = atan2(-d.x, -d.z)
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		Input.action_press("fire")
		await get_tree().physics_frame
		fired += 1
		most = maxf(most, before - who.health)
		before = who.health
		if fired / rate > second:
			second = fired / rate
			print("piece queen after %d s: %.0f of %.0f" % [second, who.health, who.full])
			if second in [1, 5, 10]:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("queen-%d.jpg" % second), 0.85)
	Input.action_release("fire")
	print("piece queen: %s after %.1f s, the most in one moment %.0f" % ["fell" if before <= 0 else "STANDS", float(fired) / rate, most])
