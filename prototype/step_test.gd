extends Node
## For tests (SG1_STEP=1): the player walks and runs at a low block on a stage of his own. A step up is a step: the lead foot is on the
## ledge before the body rises, the rise takes its time, no toe goes into the ground, no joint jumps. One line a trial.
var main: Node3D
var eye := Camera3D.new()
var p: CharacterBody3D
var at := Vector3.ZERO
var lane := 0


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func slab(size: Vector3, where: Vector3, tint: Color) -> void:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	m.mesh.material = mat
	m.position = where
	main.add_child(m)
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	var b := StaticBody3D.new()
	b.position = where
	b.add_child(c)
	main.add_child(b)


func _ready() -> void:
	process_priority = 1000
	main.add_child(eye)
	eye.fov = 40
	await wait(2.0)
	p = main.player
	for f in main.squad:
		f.hide()
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.global_position += Vector3.UP * 60
	at = p.global_position + Vector3.UP * 150.0
	print("piece step stage at %.3f, player %.3f" % [at.y, p.global_position.y])
	slab(Vector3(40, 1, 8), at + Vector3(6, -0.5, 0), Color(0.45, 0.47, 0.5))
	for h in [0.35]:
		for slow in [true, false]:
			await trial(h, slow)
	get_tree().quit()


func toe_at(i: int) -> Vector3:
	return (p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.parts["bip01 %s toe0" % ["l", "r"][i]])).origin


func ankle_at(i: int) -> Vector3:
	return (p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.parts["bip01 %s foot" % ["l", "r"][i]])).origin


func trial(h: float, slow: bool) -> void:
	var z := at.z + lane * 2.6 - 2.6
	lane += 1
	var top := at.y + h
	slab(Vector3(0.6, h, 2.2), Vector3(at.x, top - h / 2, z), Color(0.5, 0.42, 0.4))
	p.put(at + Vector3(-3.2, 0.05, z - at.z))
	p.yaw = -PI / 2
	p.facing = -PI / 2
	p.pitch = 0.0
	p.velocity = Vector3.ZERO
	await wait(0.5)
	Input.action_press("forward")
	if slow:
		Input.action_press("walk")
	var t0 := Time.get_ticks_msec()
	var was := 0
	var rose_at := 0
	var rise_ms := 0
	var foot_up := 9.0
	var min_clear := 9.0
	var frames := 0
	var snap := 0.0
	var snap_at := ""
	var clear_at := ""
	var last_q := {}
	var shots := {}
	var done := false
	while Time.get_ticks_msec() - t0 < 6000 and not done:
		await get_tree().process_frame
		frames += 1
		for j in get_tree().get_nodes_in_group("jaffa"):
			j.queue_free()
		var c: int = p.stepup
		if c != was:
			if c == 2:                                         # the lead foot is down: how far under the top of the ledge is it?
				foot_up = top - toe_at(p.stepup_foot).y
				rose_at = Time.get_ticks_msec()
			elif c == 0 and was == 2:
				rise_ms = Time.get_ticks_msec() - rose_at
			was = c
		if p.stepup == 0 and p.global_position.x > at.x - 1.0 and p.global_position.x < at.x - 0.55:
			print("piece pre %.3f toe l %.3f r %.3f asked l %.3f r %.3f x %.3f" % [Time.get_ticks_msec() / 1000.0, toe_at(0).y - at.y, toe_at(1).y - at.y, p.placed[0].y - at.y, p.placed[1].y - at.y, p.global_position.x - at.x])
		if p.stepup == 1:
			print("piece step-frame %.3f: left toe %.3f right toe %.3f above floor, body %.2f, stepup_t %.3f, ankle l %.3f toe-ankle l %.3f, asked l %.3f r %.3f" % [Time.get_ticks_msec() / 1000.0, toe_at(0).y - at.y, toe_at(1).y - at.y, p.global_position.y - at.y, p.stepup_t, ankle_at(0).y - at.y, toe_at(0).y - ankle_at(0).y, p.placed[0].y - at.y, p.placed[1].y - at.y])
			for pick in [0.0, 0.05, 0.10, 0.13, 0.155]:
				if absf(p.stepup_t - pick) < 0.003 and not shots.has(pick):
					shots[pick] = true
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("step-%s-%03d.jpg" % ["slow" if slow else "fast", int(pick * 1000)]), 0.9)
		eye.look_at_from_position(p.global_position + Vector3(0.3, 1.2, 3.1), p.global_position + Vector3(0.3, 0.75, 0))
		eye.current = true
		for i in 2:
			var toe := toe_at(i)
			var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(toe + Vector3.UP * 0.3, toe + Vector3.DOWN * 0.6, 1))
			if hit and toe.y - hit["position"].y < min_clear:
				min_clear = toe.y - hit["position"].y
				clear_at = "%s toe %.2f ground %.2f at x %.2f y %.2f stepup %d held %s %s step_ %.2f drift %.2f spot %.2f asked %.2f" % [["l", "r"][i], toe.y - at.y, hit["position"].y - at.y, p.global_position.x - at.x, p.global_position.y - at.y, p.stepup, p.held[i], p.legs.current_animation, p.step_[i], p.drift[i].length(), (p.spot[i].y - at.y) if p.spot[i] != Vector3.INF else -99.0, p.placed[i].y - at.y]
		for jn in ["bip01 l thigh", "bip01 l calf", "bip01 r thigh", "bip01 r calf"]:
			var q: Quaternion = p.skeleton.get_bone_pose_rotation(p.parts[jn])
			if last_q.has(jn):
				var s_now: float = rad_to_deg(2.0 * acos(clampf(absf(q.dot(last_q[jn])), 0.0, 1.0))) / maxf(get_process_delta_time(), 0.001)
				if s_now > 3000.0 and OS.has_environment("SG1_MOVE_LOG"):
					print("piece snap %s %.0f deg/s at stepup %d t %.3f x %.2f" % [jn, s_now, p.stepup, p.stepup_t, p.global_position.x - at.x])
				if s_now > snap:
					snap = s_now
					snap_at = "%s at x %.2f y %.2f stepup %d held %s %s" % [jn, p.global_position.x - at.x, p.global_position.y - at.y, p.stepup, p.held, p.legs.current_animation]
			last_q[jn] = q
		if p.global_position.x > at.x + 2.6:
			done = true
	Input.action_release("forward")
	Input.action_release("walk")
	await wait(0.3)
	print("piece step %.2f m %s: %d frames, lead foot %.3f m under the top when the body rose, rise %.0f ms, toe clear min %.3f m (%s), snap %.0f deg/s (%s), ended at x %.1f y %.2f" % [h, "walk" if slow else "run", frames, foot_up, rise_ms, min_clear, clear_at, snap, snap_at, p.global_position.x - at.x, p.global_position.y - at.y])
