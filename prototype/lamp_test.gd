extends Node
## For tests (SG1_LAMPS=1): looks at lamps from a fixed place and says how much of the picture is burnt out and how much its light changes from one
## picture to the next, first with nobody moving and then while the player goes by, when lamps take and lose their shadows.
var main: Node3D


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func light() -> Array:
	await RenderingServer.frame_post_draw
	var i := get_viewport().get_texture().get_image()
	i.convert(Image.FORMAT_RGB8)
	i.resize(160, 90, Image.INTERPOLATE_BILINEAR)
	var d := i.get_data()
	var out := PackedFloat32Array()
	var burnt := 0
	for k in range(0, d.size(), 3):
		var l := (d[k] * 0.3 + d[k + 1] * 0.59 + d[k + 2] * 0.11) / 255.0
		out.append(l)
		burnt += 1 if l > 0.92 else 0
	return [out, 100.0 * burnt / out.size()]


func _ready() -> void:
	await wait(2.0)
	for i in 60:
		if not main.mission or not main.mission.scene_on:
			break
		main.mission.skip = true
		await wait(0.25)
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var eye := Camera3D.new()
	main.add_child(eye)
	var p: CharacterBody3D = main.player
	p.torch_on = false
	var seen := []
	for l in main.lamps:
		if seen.size() >= 4:
			break
		if seen.any(func(s): return s.distance_to(l.global_position) < 15.0):
			continue
		for i in 12:
			var at: Vector3 = l.global_position + Vector3(4.5, -0.3, 0).rotated(Vector3.UP, i * TAU / 12)
			if main.clear(l.global_position, at) and main.ground_under(at):
				seen.append(l.global_position)
				p.put(main.free_place(at + Vector3.DOWN))
				eye.look_at_from_position(at, l.global_position)
				eye.current = true
				await wait(0.9)
				var n := seen.size()
				get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("lamp%d.jpg" % n), 0.92)
				var said := []
				for moving in [false, true]:
					var was := []
					var most := 0.0
					var sum := 0.0
					var burnt := 0.0
					for k in 45:
						if moving:
							p.global_position += eye.global_basis.x * 0.12 * (1.0 if k < 23 else -1.0)
						for j in 3:
							await get_tree().process_frame
						var now: Array = await light()
						burnt += now[1] / 45.0
						if was:
							var d := 0.0
							for m in now[0].size():
								d += absf(now[0][m] - was[0][m])
							d *= 100.0 / now[0].size()
							most = maxf(most, d)
							sum += d / 44.0
						was = now
					said.append("%s: burnt out %.1f%%, changes %.2f%% a picture, at most %.2f%%" % ["going by" if moving else "still", burnt, sum, most])
				print("piece lamp %d %s" % [n, " | ".join(said)])
				break
	get_tree().quit()
