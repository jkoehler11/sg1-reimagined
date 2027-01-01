extends Node
## For tests (SG1_ARMS=1): takes every weapon in turn, filmed from outside, by his own camera and through his own eyes; shoots a Jaffa with each,
## lets it die, picks up what fell, and goes left and right through all of them. Pictures as w*.jpg.
const Arsenal := preload("res://arsenal.gd")
var main: Node3D
var eye := Camera3D.new()


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func press(k: String, t := 0.08) -> void:
	await get_tree().process_frame
	Input.action_press(k)
	await wait(t)
	Input.action_release(k)


func snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var i := get_viewport().get_texture().get_image()
	i.convert(Image.FORMAT_RGB8)
	i.save_jpg(OS.get_environment("SG1_TEST").path_join("w%s.jpg" % name_), 0.88)


func outside(p: Node3D, side: Vector3, name_: String) -> void:
	eye.look_at_from_position(p.global_position + p.global_basis * side, p.global_position + Vector3.UP * 1.0)
	eye.current = true
	await wait(0.03)
	await snap(name_)
	p.camera.current = true


func clear_out() -> void:
	for j in get_tree().get_nodes_in_group("jaffa"):
		j.queue_free()


func _ready() -> void:
	main.add_child(eye)
	eye.fov = 45
	await wait(2.0)
	var p: CharacterBody3D = main.player
	var best := 0.0                                          # where there is room before him
	var at_: Vector3 = p.global_position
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
				p.yaw = atan2(-way.x, -way.z)
	var yaw_: float = p.yaw
	print("piece room before him: %.1f m" % best)
	print("piece kit at the start %s" % [p.carried()])
	var only := OS.get_environment("SG1_ARMS")
	for kind in Arsenal.ORDER:
		if only != "1" and not only.contains(kind):
			continue
		clear_out()
		p.put(at_); p.yaw = yaw_; p.facing = yaw_; p.pitch = 0.0
		if not p.kit.has(kind):
			print("piece picked up %s: %s" % [kind, p.pick_up(kind, 0)])
			print("piece a second one refused: %s" % [not p.pick_up(kind, 0)])
		else:
			p.change_to(kind)
		await wait(0.8)
		print("piece holds %s, wanted %s" % [p.arm_now, kind])
		await outside(p, Vector3(1.7, 1.3, -1.9), kind + "-1calm")
		Input.action_press("forward"); await wait(0.5); await outside(p, Vector3(2.3, 1.2, -0.6), kind + "-2run"); Input.action_release("forward")
		await wait(0.3)
		Input.action_press("crouch"); await wait(0.9); await outside(p, Vector3(1.7, 1.0, -1.7), kind + "-3low"); Input.action_release("crouch"); await wait(0.4)
		p.put(at_); p.yaw = yaw_; p.pitch = 0.0
		p.as_held = true
		Input.action_press("zoom"); await wait(0.6); p.held_way(); await outside(p, Vector3(1.7, 1.3, -1.9), kind + "-0held"); Input.action_release("zoom")
		p.as_held = false
		p.health = 1000.0
		var ahead: Vector3 = -Basis(Vector3.UP, p.yaw).z
		var j: Node3D = main.spawn_jaffa(NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, p.global_position + ahead * 5.0))
		j.process_mode = Node.PROCESS_MODE_INHERIT
		await wait(0.2)
		var shots := 0
		var began := Time.get_ticks_msec()
		var off := []
		while j.dead <= 0 and shots < 40 and Time.get_ticks_msec() - began < 7000:
			var d: Vector3 = j.global_position + Vector3.UP * 1.15 - p.camera.global_position
			p.yaw = atan2(-d.x, -d.z)
			p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
			var before: int = p.clip
			p.health = 1000.0
			await press("fire", 0.1)
			if p.clip < before:
				shots += before - p.clip
				off.append(p.off_line)
				if shots <= 2:
					await snap(kind + "-4fire%d" % shots)
			await wait(0.12)
		print("piece %s: Jaffa %s after %d rounds and %.1f s, barrel off by at most %.1f degrees" % [kind, "down" if j.dead > 0 else "STILL UP", shots, (Time.get_ticks_msec() - began) / 1000.0, rad_to_deg(off.max() if off else 0.0)])
		if j.dead <= 0:
			print("piece WRONG %s" % kind)
		await outside(p, Vector3(1.6, 1.4, -2.0), kind + "-5aims")
		var clip: int = p.clip
		await press("reload")
		await wait(0.7); await outside(p, Vector3(1.6, 1.4, -2.0), kind + "-6reload")
		await wait(2.6)
		print("piece %s reload %d to %d, pocket %d" % [kind, clip, p.clip, p.pocket])
		await press("view"); await wait(0.6); await snap(kind + "-7eyes")
		Input.action_press("zoom"); await wait(0.6); await snap(kind + "-7sights"); Input.action_release("zoom"); await wait(0.3)
		Input.action_press("forward"); await wait(0.9); await snap(kind + "-7runs"); Input.action_release("forward"); await wait(0.4)
		p.clip -= 1; await press("reload"); await wait(0.6); await snap(kind + "-9reload"); await wait(0.7); await snap(kind + "-9reload2"); await wait(1.6)
		await press("fire", 0.1); await wait(0.03); await snap(kind + "-8eyesfire"); await press("view"); await wait(0.3)
	if only == "1" or only.contains("stun"):
		await stuns(p, at_, yaw_)
	if only.contains("fold"):
		await folds(p, at_, yaw_)
	if only == "1" or only.contains("pick"):
		clear_out()
		p.put(at_); p.yaw = yaw_
		p.kit.erase("staff"); p.kit.erase("zat"); p.kit.erase("spas12"); p.change_to("p90"); await wait(0.7)
		var at := NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, p.global_position - Basis(Vector3.UP, p.yaw).z * 2.0)
		var j: Node3D = main.spawn_jaffa(at)
		await wait(0.2)
		j.hurt(9999.0, -Basis(Vector3.UP, p.yaw).z, p)
		await wait(2.5)
		print("piece lying about: %s" % [main.loose.map(func(l): return l["kind"])])
		for l in main.loose:
			if l["kind"] == "staff":
				p.put(l["node"].global_position + Vector3(0.7, 0.4, 0.0))
				var d: Vector3 = l["node"].global_position - p.global_position
				p.yaw = atan2(-d.x, -d.z); p.pitch = -0.4
				break
		await wait(0.4)
		print("piece the screen says: %s" % main.screen.hint)
		await snap("pick-1offer")
		var n: int = main.loose.size()
		await press("use"); await wait(0.7)
		print("piece after the key: holds %s, carries %s, lying %d of %d" % [p.arm_now, p.carried(), main.loose.size(), n])
		await snap("pick-2has")
		main.lay_down("staff", p.global_position + Vector3(0.5, 0.8, 0)); await wait(1.0)
		print("piece a second staff: offered %s, lying %d" % [main.reach_for, main.loose.size()])
		main.lay_down("zat", p.global_position + Vector3(0.4, 0.8, 0)); await wait(1.0); await press("use"); await wait(0.7)
		var went := []
		for i in 5:
			await press("arm_next"); await wait(0.6); went.append(p.arm_now)
		went.append("|")
		for i in 3:
			await press("arm_before"); await wait(0.6); went.append(p.arm_now)
		print("piece through all: %s of %s" % [went, p.carried()])
		await snap("pick-3all")
		p.hurt(560.0, Vector3.RIGHT); await wait(0.2); await snap("pick-4hurt")
		await wait(1.2); p.health = 210.0; await wait(1.6); await snap("pick-5low")
		var lying := []
		for q in main.pickups:
			if Arsenal.LYING.has(q["kind"]):
				lying.append(q["kind"])
				p.put(q["at"] + Vector3(1.9, 0.3, 0.4)); await wait(0.4)
				var d: Vector3 = q["at"] - p.global_position - Vector3.UP * 1.4
				p.yaw = atan2(-d.x, -d.z); p.pitch = -0.3; await wait(0.2); await snap("place-" + q["kind"])
		print("piece on this map: %s" % [lying])
		p.health = 1.0; p.hurt(50.0, Vector3.RIGHT); await wait(5.0)
		print("piece after a death: carries %s, holds %s" % [p.carried(), p.arm_now])
	get_tree().quit()


func aim_for(p: Node3D, at: Vector3) -> void:
	for i in 6:
		var d: Vector3 = at - p.camera.global_position
		p.yaw = atan2(-d.x, -d.z)
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await get_tree().physics_frame


func look_at_him(j: Node3D, name_: String) -> void:
	var at: Vector3 = j.doll.middle() if j.doll else j.global_position + Vector3.UP
	eye.look_at_from_position(at + Basis(Vector3.UP, 0.6 + main.player.yaw) * Vector3(1.6, 1.3, 1.6), at)
	eye.current = true
	await wait(0.03)
	await snap(name_)
	main.player.camera.current = true


func stuns(p: Node3D, at_: Vector3, yaw_: float) -> void:
	p.pick_up("zat", 0)
	for how in ["wakes", "zat", "p90"]:
		clear_out()
		p.change_to("zat")
		p.put(at_); p.yaw = yaw_
		await wait(0.8)
		var ahead: Vector3 = -Basis(Vector3.UP, yaw_).z
		var j: Node3D = main.spawn_jaffa(NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, p.global_position + ahead * 2.6))
		await wait(0.3)
		var n := 0
		while not j.stunned and j.dead <= 0 and n < 6:
			n += 1
			p.health = 1000.0
			await aim_for(p, j.global_position + Vector3.UP * 1.1)
			await press("fire"); await wait(0.5)
		print("piece stun %s: %d shots, stunned %s, dead %s, health %d, for %.0f s" % [how, n, j.stunned, j.dead > 0, j.health, j.down])
		await look_at_him(j, "stun-%s-1hit" % how)
		await wait(1.8)
		await look_at_him(j, "stun-%s-2lies" % how)
		if how == "wakes":
			j.down = 0.6
			await wait(1.1); await look_at_him(j, "stun-wakes-3rises"); await wait(0.6); await look_at_him(j, "stun-wakes-4rises"); await wait(1.6); await look_at_him(j, "stun-wakes-5stands")
			print("piece stun wakes: stunned %s, dead %s, down %.1f, health %d, has his staff %s, enemy %s" % [j.stunned, j.dead > 0, j.down, j.health, j.weapon.is_visible_in_tree(), j.enemy])
			continue
		if how == "p90":
			p.change_to("p90"); await wait(0.8)
		n = 0
		while j.dead <= 0 and n < 12:
			n += 1
			p.health = 1000.0
			await aim_for(p, j.doll.middle() + Vector3.UP * 0.05)
			await press("fire", 0.15); await wait(0.5)
		print("piece stun %s: then %d presses, dead %s, body still there %s" % [how, n, j.dead > 0, is_instance_valid(j.doll)])
		await look_at_him(j, "stun-%s-3dead" % how)
		p.change_to("zat"); await wait(2.0)
		var doll: Node3D = j.doll
		var staff: Node3D = doll.weapon
		var count: int = main.kills
		n = 0
		while is_instance_valid(j) and j.vanishing < 0 and n < 8:
			n += 1
			await aim_for(p, doll.middle() + Vector3.UP * 0.05)
			await press("fire"); await wait(0.45)
		if is_instance_valid(j) and j.doll:
			await look_at_him(j, "stun-%s-4goes" % how)
		await wait(1.5)
		print("piece stun %s: a third hit after %d shots, body gone %s, staff left %s and can be taken %s, kills still %s" % [how, n, not is_instance_valid(j) and not is_instance_valid(doll), is_instance_valid(staff), main.loose.any(func(l): return is_instance_valid(staff) and l["node"] == staff and l["kind"] == "staff"), main.kills == count])


func folds(p: Node3D, at_: Vector3, yaw_: float) -> void:
	p.pick_up("zat", 0)
	clear_out()
	p.put(at_); p.yaw = yaw_
	await wait(1.6)
	for step in ["calm", "aim", "runs", "eyes", "eyesrun"]:
		p.put(at_); p.yaw = yaw_; p.pitch = 0.0
		if step == "aim":
			Input.action_press("zoom")
		if step == "eyes":
			await press("view")
		if step.contains("run"):
			Input.action_press("forward")
		await wait(0.9)
		if step == "eyesrun":
			await wait(0.8)
		print("piece fold %s: %.2f, %.1f m/s" % [step, p.folded, p.velocity.length()])
		if step.begins_with("eyes"):
			await snap("fold-" + step)
			if step == "eyes":
				await press("fire"); await wait(0.25); await snap("fold-eyes-fire")
		else:
			var at: Vector3 = p.gun.global_position
			for side in [["right", Vector3(0.9, 0.15, 0)], ["front", Vector3(0.35, 0.2, -0.9)]]:
				at = p.gun.global_position
				eye.look_at_from_position(at + p.global_basis * side[1], at + Vector3.UP * 0.05)
				eye.current = true
				await RenderingServer.frame_post_draw
				await snap("fold-%s-%s" % [step, side[0]])
			p.camera.current = true
		Input.action_release("zoom"); Input.action_release("forward")
		await wait(0.2)
