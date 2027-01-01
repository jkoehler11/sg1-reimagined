extends Node
## For tests (SG1_CLIP): walks the player along the ways between the objectives with real keys and counts what goes through what.
var main: Node3D
var counts := {"samples": 0, "camera behind a wall": 0, "camera in a person": 0, "weapon in a wall": 0, "weapon samples": 0, "people in people": 0}
var far_side := []
var shots := 0
var last := {}
var who_ := {}
var reach_ := {}


func tip(who: Node3D, weapon: Node3D) -> Vector3:
	var from := who.global_position + Vector3.UP * (0.8 if who.crouched else 1.25)
	var out := from
	for m in main.meshes(weapon):
		var box: AABB = m.get_aabb()
		for i in 8:
			var p: Vector3 = m.global_transform * box.get_endpoint(i)
			if p.distance_to(from) > out.distance_to(from):
				out = p
	return from.lerp(out, 0.92)


func sample() -> void:
	var p: CharacterBody3D = main.player
	var c := get_viewport().get_camera_3d()
	if c != p.camera or p.scripted or p.dead > 0:
		return
	counts["samples"] += 1
	var head := p.global_position + Vector3.UP * (0.95 if p.crouched else 1.5)
	far_side.append(absf((c.global_position - head).dot(c.global_basis.x)))
	if not main.clear(head, c.global_position):
		note("camera behind a wall")
	var all := get_tree().get_nodes_in_group("people").filter(func(w): return w.is_visible_in_tree() and w.health > 0 and w.global_position.distance_to(p.global_position) < 25.0)
	for i in all.size():
		var w: Node3D = all[i]
		var at := Geometry3D.get_closest_point_to_segment(c.global_position, w.global_position + Vector3.UP * 0.3, w.global_position + Vector3.UP * 1.65)
		if at.distance_to(c.global_position) < 0.38 and not (w.get("faded") and w.faded > 0.9):
			note("camera in a person")
		for j in range(i + 1, all.size()):
			var d: Vector3 = all[j].global_position - w.global_position
			if absf(d.y) < 1.2 and Vector2(d.x, d.z).length() < 0.5:
				note("people in people")
		var weapon: Node3D = p.gun if w == p else w.weapon
		if weapon:
			counts["weapon samples"] += 1
			if not main.clear(w.global_position + Vector3.UP * (0.8 if w.crouched else 1.25), tip(w, weapon)):
				note("weapon in a wall")
				var way: Vector3 = w.global_basis.inverse() * (tip(w, weapon) - w.global_position)
				var k := "%s %s %s%s" % [w.set_, w.legs.current_animation, "ahead" if way.z < -0.4 else "behind" if way.z > 0.4 else "beside", " low" if w.in_way else ""]
				who_[k] = who_.get(k, 0) + 1
				reach_[k] = way.snapped(Vector3.ONE * 0.1)


func note(what: String) -> void:
	counts[what] += 1
	if Time.get_ticks_msec() - last.get(what, -9999) > 6000 and shots < 10:
		last[what] = Time.get_ticks_msec()
		shots += 1
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("c%02d-%s.jpg" % [shots, what.replace(" ", "-")]), 0.85)


func _ready() -> void:
	var p: CharacterBody3D = main.player
	await get_tree().create_timer(2.0).timeout
	var map := p.get_world_3d().navigation_map
	var began := Time.get_ticks_msec()
	var goals: Array = main.mission.objectives.filter(func(o): return o["name"]).map(func(o): return o["at"])
	seed(5)
	while main.mission.scene_on:
		main.mission.skip = true
		await get_tree().create_timer(0.3).timeout
	began = Time.get_ticks_msec()
	var gone := 0.0
	var stuck := 0
	var turn := 0.0
	while Time.get_ticks_msec() - began < 33000 and not main.leaving:
		var goal: Vector3 = goals.pop_front() if goals else p.global_position + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
		var way := NavigationServer3D.map_get_path(map, p.global_position, NavigationServer3D.map_get_closest_point(map, goal), true)
		var i := 1
		var wait := 0.0
		var from := Time.get_ticks_msec()
		while i < way.size() and Time.get_ticks_msec() - began < 33000 and Time.get_ticks_msec() - from < 11000 and not main.leaving:
			await get_tree().physics_frame
			if main.mission.scene_on:
				main.mission.skip = true
				from = Time.get_ticks_msec()
				continue
			var flat := way[i] - p.global_position
			flat.y = 0
			if flat.length() < 0.5:
				i += 1
				continue
			turn = sin((Time.get_ticks_msec() - began) / 900.0) * 0.5              # looks about, and so walks along walls
			p.yaw = lerp_angle(p.yaw, atan2(-flat.x, -flat.z) + turn, 0.15)
			p.pitch = sin((Time.get_ticks_msec() - began) / 1700.0) * 0.4
			var keys := Basis(Vector3.UP, p.yaw).inverse() * flat.normalized()
			for k in [["forward", -keys.z], ["back", keys.z], ["left", -keys.x], ["right", keys.x]]:
				if k[1] > 0.05:
					Input.action_press(k[0], k[1])
				else:
					Input.action_release(k[0])
			gone += Vector2(p.velocity.x, p.velocity.z).length() / 60.0
			wait = wait + 1.0 / 60.0 if Vector2(p.velocity.x, p.velocity.z).length() < 0.5 else 0.0
			if wait > 1.5:
				stuck += 1
				print("piece stuck at ", p.global_position.snapped(Vector3.ONE * 0.1))
				break
			if Engine.get_physics_frames() % 6 == 0:
				sample()
	far_side.sort()
	print("piece walked %.0f m, stuck %d times; camera to the side %.2f m (median), %.2f at most" % [gone, stuck, far_side[far_side.size() / 2] if far_side else 0.0, far_side[-1] if far_side else 0.0])
	print("piece clipping ", counts)
	var ks := who_.keys()
	ks.sort_custom(func(a, b): return who_[a] > who_[b])
	for k in ks.slice(0, 9):
		print("piece weapon %d: %s, tip %s" % [who_[k], k, reach_[k]])
	get_tree().quit()
