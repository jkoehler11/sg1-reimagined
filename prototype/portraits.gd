extends Node
## For tests (SG1_PORTRAITS): close pictures of people, weapons and vehicles, and whether one can get past the vehicles.
var main: Node3D


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	while main.mission.scene_on:
		main.mission.skip = true
		await get_tree().create_timer(0.3).timeout
	await get_tree().create_timer(1.0).timeout
	var eye := Camera3D.new()
	main.add_child(eye)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 9.0
	lamp.light_energy = 1.3
	eye.add_child(lamp)
	lamp.position = Vector3(1.2, 0.9, 0.0)
	var n := 0
	var list := []
	for who in [main.player] + main.squad + get_tree().get_nodes_in_group("jaffa").slice(0, 1):
		list.append([who, 1.63, 1.15, 26.0, "face"])
		list.append([who, 1.15, 1.6, 42.0, "body"])
	for c in main.cars:
		list.append([c, 1.2, 5.5, 50.0, "car"])
		list.append([c, 1.0, 3.0, 50.0, "car-near"])
	for l in list:
		if not is_instance_valid(l[0]):
			continue
		await get_tree().create_timer(0.2).timeout
		for i in 12:
			var who: Node3D = l[0]
			var at: Vector3 = who.global_position + Vector3.UP * l[1]
			eye.fov = l[3]
			eye.look_at_from_position(at - (who.global_basis.z + who.global_basis.x * 0.55).normalized() * l[2] + Vector3.UP * 0.05, at)
			eye.current = true
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("p%02d-%s.jpg" % [n, l[4]]), 0.9)
		n += 1
	for who in main.squad.slice(0, 1) + get_tree().get_nodes_in_group("jaffa").slice(0, 3):     # how the fallen lie
		who.hurt(100000.0, Vector3.ZERO, main.player)
		await get_tree().create_timer(2.6).timeout
		print("piece fallen: %s playing %s at %.2f, dead %.1f, health %.0f" % [who.legs.current_animation, who.legs.is_playing(), who.legs.current_animation_position if who.legs.is_playing() else -1.0, who.dead, who.health])
		var bones := []
		for b in ["bip01 pelvis", "bip01 head", "bip01 l foot", "bip01 r foot"]:
			bones.append(snappedf((who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.parts[b])).origin.y - who.global_position.y, 0.01))
		print("piece pelvis, head, feet over the ground: ", bones)
		var at: Vector3 = who.global_position
		var from: Vector3 = at + Vector3.UP * 1.9 + who.global_basis.x * 2.6
		var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, from, 1))
		eye.fov = 60
		eye.look_at_from_position(hit["position"].lerp(at, 0.15) if hit else from, at + who.global_basis.z * 0.7)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("p%02d-fallen.jpg" % n), 0.9)
		n += 1
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.5
	for c in main.cars:
		var free := []
		for side in [-1.0, 1.0]:
			var ways := 0
			for by in range(4, 40):
				var ok := true
				for along in range(-4, 5):
					var at: Vector3 = c.global_position + c.global_basis.x * side * by * 0.15 + c.global_basis.z * along * c.long / 8.0
					var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 2.0, 1))
					if not hit or absf(hit["position"].y - at.y) > 0.9:
						ok = false
						break
					var q := PhysicsShapeQueryParameters3D.new()
					q.shape = body
					q.collision_mask = 1 | 8
					q.transform.origin = hit["position"] + Vector3.UP * 1.15
					if main.get_world_3d().direct_space_state.intersect_shape(q, 1):
						ok = false
						break
				ways += int(ok)
			free.append(ways)
		print("piece past the %s: free lanes left %d, right %d" % [c.kind, free[0], free[1]])
	get_tree().quit()
