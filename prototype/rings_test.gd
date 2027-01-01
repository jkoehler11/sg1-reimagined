extends Node
## Transport rings to look at: SG1_RINGS=1 with a map that has some (M02B, M02C, M02D, M13B). In a test they run once at the first place (SG1_ONLY=1, 2, ... another), half as fast, and a picture
## is kept every tenth of a second of theirs: from the side, and with SG1_RINGS=above from above. SG1_RINGS=time brings who really comes, at full speed and without pictures, and says what it costs. In the game (SG1_MAP=M02B SG1_RINGS=1 ./play.sh) O'Neill stands before the first ones and they come again and again.
## SG1_RINGS=2 takes the second place.
var main: Node3D
var testing := OS.has_environment("SG1_TEST")


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _ready() -> void:
	await wait(1.5)
	for i in 60:
		if not main.mission.scene_on:
			break
		main.mission.skip = true
		await wait(0.25)
	var all: Array = main.actors.values().filter(func(a): return a["class"] == "TransportRings")
	if all.is_empty():
		print("piece rings: none in this map")
		return
	if not testing:
		var a: Dictionary = all[clampi(OS.get_environment("SG1_RINGS").to_int() - 1, 0, all.size() - 1)]
		var at: Vector3 = main.place(a["properties"]["Location"])
		main.player.put(main.free_place(at + Vector3(0, 0, 6.5)))
		main.player.yaw = 0.0
		while is_inside_tree():
			await main.mission.ring_down(a, true)
			await wait(3.0)
		return
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var above := OS.get_environment("SG1_RINGS") == "above"
	var eye := Camera3D.new()
	eye.fov = 55.0
	eye.far = 1500.0
	main.add_child(eye)
	var n := 0
	var seen := []
	for a in all:
		var at: Vector3 = main.place(a["properties"]["Location"])
		if seen.any(func(o): return o.distance_to(at) < 3.0):
			continue
		seen.append(at)
		if seen.size() - 1 != OS.get_environment("SG1_ONLY").to_int():
			n += 1
			continue
		var way := Vector3(0.45, 0, 0.9).normalized()
		main.player.put(main.free_place(at + way * 14.0))
		main.player.hide()
		eye.look_at_from_position(at + way * (5.0 if above else 7.5) + Vector3.UP * (5.5 if above else 1.6), at + Vector3.UP * (0.6 if above else 1.2))
		eye.current = true
		await wait(1.0)
		if OS.get_environment("SG1_RINGS") == "time":
			await measure(a)
			break
		Engine.time_scale = 0.5
		main.mission.ring_down(a)
		var from := Time.get_ticks_msec()
		for k in 58:
			while Time.get_ticks_msec() - from < k * 200:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("r%d-%02d.jpg" % [n, k]), 0.9)
		Engine.time_scale = 1.0
		print("piece rings %d %s: enemies there now %d" % [n, a["name"], get_tree().get_nodes_in_group("jaffa").size()])
		n += 1
	get_tree().quit()


func measure(a: Dictionary) -> void:
	var v := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(v, true)
	for turn in ["before", "first time", "second time"]:
		if turn != "before":
			main.mission.ring_down(a, turn == "second time")
		var card := []
		var longest := 0.0
		var last := Time.get_ticks_usec()
		var from := last
		while Time.get_ticks_usec() - from < (2000000 if turn == "before" else 7000000):
			await get_tree().process_frame
			card.append(RenderingServer.viewport_get_measured_render_time_gpu(v))
			var took := (Time.get_ticks_usec() - last) / 1000.0
			longest = maxf(longest, took)
			if took > 30.0:
				print("piece rings %s: %.0f ms at %.2f s" % [turn, took, (last - from) / 1000000.0])
			last = Time.get_ticks_usec()
		card.sort()
		print("piece rings %s: %d frames, longest %.1f ms, card %.1f ms, at most %.1f ms, enemies %d" % [turn, card.size(), longest, card[card.size() / 2], card[-1], get_tree().get_nodes_in_group("jaffa").size()])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("r9-99.jpg"), 0.9)
