extends Node
## For tests (SG1_HILLS=file): takes a picture from each place of a list [[x, y, z, which way (radians), up or down], ...] and says what it costs to draw.
var main: Node3D


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _ready() -> void:
	var v := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(v, true)
	await wait(2.0)
	for i in 60:
		if not main.mission or not main.mission.scene_on:
			break
		main.mission.skip = true
		await wait(0.25)
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var eye := Camera3D.new()
	eye.fov = 70.0
	eye.far = 2000.0
	main.add_child(eye)
	var p: CharacterBody3D = main.player
	p.torch_on = false
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SG1_HILLS")))
	for n in list.size():
		var at := Vector3(list[n][0], list[n][1], list[n][2])
		var way := Vector3(cos(list[n][3]), tan(list[n][4]), sin(list[n][3]))
		p.put(main.free_place(at - way.slide(Vector3.UP) * 2.5 + Vector3.DOWN * 0.9))      # he stands behind the camera, so that grass grows round it
		eye.look_at_from_position(at, at + way)
		eye.current = true
		await wait(1.6)
		var card := 0.0
		var from := Time.get_ticks_usec()
		for k in 40:
			await get_tree().process_frame
			card += RenderingServer.viewport_get_measured_render_time_gpu(v)
		print("piece hill %d: card %.1f ms, %.1f ms a frame, %d calls, %dk triangles, %d MB" % [n, card / 40.0, (Time.get_ticks_usec() - from) / 40000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
		if OS.has_environment("SG1_LESS"):                       # what each part costs
			var said := []
			for part in ["trees", "crowns", "bushes", "plants", "hills"]:
				var off := func(yes: bool) -> void:
					for m in get_tree().get_nodes_in_group(part):
						m.visible = not yes
					if part == "hills":
						for m in main.find_children("*", "MeshInstance3D", true, false):
							var skin: Material = m.get_surface_override_material(0) if m.mesh and m.mesh.get_surface_count() else null
							if skin is ShaderMaterial and skin.get_shader_parameter("hills") != null:
								skin.set_shader_parameter("hills", 0.0 if yes else 1.0)
				off.call(true)
				await wait(0.35)
				var less := 0.0
				for k in 30:
					await get_tree().process_frame
					less += RenderingServer.viewport_get_measured_render_time_gpu(v)
				off.call(false)
				await wait(0.1)
				said.append("%s %.1f" % [part, card / 40.0 - less / 30.0])
			print("piece costs %d (ms): %s" % [n, ", ".join(said)])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("hill%d.jpg" % n), 0.92)
	get_tree().quit()
