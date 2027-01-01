extends Node
## For tests (SG1_SPOTS=1 or "x,y,z;..."): pictures of the ground from standing height wherever the map puts Jaffa, one for each group of them.
var main: Node3D


func _ready() -> void:
	await get_tree().create_timer(1.5).timeout
	while main.mission.scene_on:
		main.mission.skip = true
		await get_tree().create_timer(0.3).timeout
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var p: Node3D = main.player
	var at := []
	if OS.get_environment("SG1_SPOTS") != "1":
		for s in OS.get_environment("SG1_SPOTS").split(";"):
			var v := s.split_floats(",")
			at.append([Vector3(v[0], v[1], v[2]), "own"])
	else:
		for a in main.actors.values():
			if a["class"] == "IntelligentSpawner" and a["properties"].has("Location"):
				var v: Vector3 = main.place(a["properties"]["Location"])
				if at.all(func(o): return o[0].distance_to(v) > 14.0):
					at.append([v, a["name"]])
	var eye := Camera3D.new()
	main.add_child(eye)
	eye.fov = 62
	eye.far = 1500
	p.hide()
	for f in main.squad:
		f.hide()
	var n := 0
	for s in at:
		for d in [0.6, 3.7]:
			var from: Vector3 = s[0] + Vector3.UP * 1.0
			var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP, from + Vector3.DOWN * 6.0, 1))
			var foot: Vector3 = hit["position"] if hit else from
			p.global_position = foot + Vector3.UP * 0.2
			eye.global_position = foot + Vector3.UP * 1.7
			eye.global_basis = Basis.from_euler(Vector3(-0.3, d, 0))
			eye.current = true
			for i in 10:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var i := get_viewport().get_texture().get_image()
			i.convert(Image.FORMAT_RGB8)
			i.save_jpg(OS.get_environment("SG1_TEST").path_join("t%03d.jpg" % n), 0.85)
			print("piece spot %03d %s at %s" % [n, s[1], foot.snappedf(0.1)])
			n += 1
	get_tree().quit()
