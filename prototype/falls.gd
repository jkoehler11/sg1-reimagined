extends Node
## For tests (SG1_FALLS): people are shot in several ways and filmed from the side; how they lie is measured.
var main: Node3D


func height(at: Vector3) -> float:
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 4.0, 1))
	return at.y - hit["position"].y if hit else 99.0


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	while main.mission.scene_on:
		main.mission.skip = true
		await get_tree().create_timer(0.3).timeout
	await get_tree().create_timer(1.0).timeout
	var eye := Camera3D.new()
	eye.fov = 50
	main.add_child(eye)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 12.0
	lamp.light_energy = 2.0
	eye.add_child(lamp)
	var folder := OS.get_environment("SG1_TEST")
	var many: Array = main.squad.slice(0, 2) + get_tree().get_nodes_in_group("jaffa").slice(0, 4)
	# name, where it is struck over the feet, from the front or the back, a staff's blast or a bullet
	var ways := [["bullet-chest", 1.3, 1.0, false], ["staff-chest", 1.25, 1.0, true], ["bullet-head", 1.62, 1.0, false], ["bullet-back", 1.3, -1.0, false], ["staff-back", 1.1, -1.0, true], ["bullet-leg", 0.6, 1.0, false]]
	for n in many.size():
		var who: Node3D = many[n]
		if not is_instance_valid(who) or who.health <= 0:
			continue
		var how: Array = ways[n % ways.size()]
		who.awake = true
		var ahead: Vector3 = -who.global_basis.z.normalized()
		var side := ahead.cross(Vector3.UP)
		var at: Vector3 = who.global_position
		var from: Vector3 = at + side * 4.2 + Vector3.UP * 1.5
		var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, from, 1))
		if hit:
			from = at - side * 4.2 + Vector3.UP * 1.5
		eye.look_at_from_position(from, at + Vector3.UP * 0.75)
		eye.current = true
		for i in 10:
			await get_tree().process_frame
		who.struck = at + Vector3.UP * how[1] + ahead * how[2] * 0.12
		var by: Node3D = null
		if how[3]:
			for j in get_tree().get_nodes_in_group("jaffa"):
				if j != who:
					by = j
		who.health = 1.0
		who.hurt(100.0, -ahead * how[2], by)
		var clock := 0.0
		var shot := 0
		var worst := {}
		var most := {}
		var rest := -1.0
		var speed := 0.0
		while clock < 4.0 and is_instance_valid(who.doll):
			await RenderingServer.frame_post_draw
			var stops := [0.0, 0.15, 0.3, 0.5, 0.8, 1.2, 2.0, 3.9]
			if shot < 8 and clock >= stops[shot]:
				var image := get_viewport().get_texture().get_image()
				image.resize(480, 270)
				image.save_jpg(folder.path_join("f%d-%d-%s.jpg" % [n, shot, how[0]]), 0.9)
				shot += 1
			var b: Dictionary = who.doll.bent()
			for k in b:
				worst[k] = minf(worst.get(k, 999.0), b[k])
				most[k] = maxf(most.get(k, -999.0), b[k])
			for l in who.doll.limbs.values():
				speed = maxf(speed, l["body"].linear_velocity.length())
			if who.doll.settled and rest < 0:
				rest = clock
			await get_tree().process_frame
			clock += get_process_delta_time()
		if not is_instance_valid(who.doll):
			continue
		var low := {}
		for k in who.doll.limbs:
			low[k] = snappedf(height(who.doll.limbs[k]["body"].global_position), 0.01)
		print("piece fall %s %s: rest after %.1f s, fastest %.1f m/s, bend from %s to %s, moved %.2f m, heights %s" % [who.tag, how[0], rest, speed, worst, most, who.doll.middle().distance_to(at + Vector3.UP * 0.95), low])
	var up: Node3D = main.squad[0]
	if up.down <= 0:
		up.health = 1.0
		up.hurt(100.0, up.global_basis.z, null)
		await get_tree().create_timer(3.0).timeout
	up.down = 0.01
	var clock := 0.0
	var shot := 0
	var last := {}
	var jump := 0.0
	while clock < 2.6:
		await RenderingServer.frame_post_draw
		var middle: Vector3 = up.skeleton.global_transform * up.skeleton.get_bone_global_pose(up.parts["bip01 pelvis"]).origin
		eye.look_at_from_position(middle * Vector3(1, 0, 1) + Vector3(0, up.global_position.y + 1.4, 0) + up.global_basis.x * 3.6, Vector3(middle.x, up.global_position.y + 0.8, middle.z))
		eye.current = true
		if last:
			jump = maxf(jump, middle.distance_to(last["at"]))
		last["at"] = middle
		if shot < 8 and clock >= [0.05, 0.2, 0.4, 0.7, 1.0, 1.3, 1.7, 2.4][shot]:
			var image := get_viewport().get_texture().get_image()
			image.resize(480, 270)
			image.save_jpg(folder.path_join("g0-%d.jpg" % shot), 0.9)
			shot += 1
		await get_tree().process_frame
		clock += get_process_delta_time()
	print("piece fall and up again: hips moved at most %.2f m in one picture" % jump)
	get_tree().quit()
