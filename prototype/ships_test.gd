extends Node
## For tests of the ships and the world of the Prologue: SG1_MAP=PROLOGUE SG1_SHIPS=1 photographs each from several sides, SG1_SHIPS=flagship,world only those,
## and says how many milliseconds the graphics card needs for each view.
const VIEWS := [                                           # name, ship, where the camera is, what it looks at, both in the ship's own measure
	["flagship", "flagship", Vector3(38, 46, 92), Vector3(0, -4, 0)],
	["flagship", "flagship", Vector3(-24, 13, 34), Vector3(2, 6, 0)],
	["flagship", "flagship", Vector3(-62, 9, 22), Vector3(-20, 0, 0)],
	["flagship", "flagship", Vector3(30, -40, 60), Vector3(0, -3, 0)],
	["hatak", "hatak", Vector3(-30, 24, 48), Vector3(0, 1, 0)],
	["hatak", "hatak", Vector3(10, 62, 26), Vector3(0, 0, 0)],
	["hatak", "hatak", Vector3(-16, 9, 24), Vector3(0, 3, 0)],
	["glider", "glider", Vector3(-14, 7, 18), Vector3.ZERO],
	["glider", "glider", Vector3(8, 9, -22), Vector3.ZERO],
	["glider", "glider", Vector3(-9, 5, -11), Vector3(0, 0, 0)],
	["alkesh", "alkesh", Vector3(-20, 9, -26), Vector3(0, 1, -2)],
	["alkesh", "alkesh", Vector3(14, -18, -18), Vector3(0, 0, -2)],
	["alkesh", "alkesh", Vector3(-24, 14, 30), Vector3(3, 1, 0)],
	["alkesh", "alkesh", Vector3(30, 8, -26), Vector3(3, 1, 0)],
]
var main: Node3D
var space: Node3D


## In a mission (SG1_MAP=M02D SG1_SHIPS=1): each craft as it flies there, over the ground and from four sides. It flies to the right in the first picture.
func in_mission() -> void:
	while not main.begun:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var eye := Camera3D.new()
	eye.far = 3000.0
	main.add_child(eye)
	for what in ["glider", "alkesh"]:
		var f: Node3D = main.devices.flyer(what, main.player.global_position + Vector3.UP * 70.0, 0.0, 1, "")
		f.set_physics_process(false)
		for plain in [false, true]:
			for m in main.meshes(f):
				m.visible = f.model.is_ancestor_of(m) == plain
			for way in [["side", Vector3(0, 0.25, 1.0)], ["front", Vector3(0.9, 0.35, 0.7)], ["back", Vector3(-0.9, 0.4, 0.5)], ["under", Vector3(0.4, -0.8, 0.5)]]:
				if plain and way[0] != "side":
					continue
				var ahead: Vector3 = -f.global_basis.z
				var from: Vector3 = ahead * way[1].x + Vector3.UP * way[1].y + ahead.cross(Vector3.UP) * way[1].z
				eye.look_at_from_position(f.global_position + from * f.size_.length() * 0.95, f.global_position, Vector3.UP)
				eye.current = true
				await get_tree().create_timer(0.4).timeout
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("%s-%s%s.jpg" % [what, way[0], "-old" if plain else ""]), 0.94)
		f.queue_free()
	print("piece ships done")
	get_tree().quit()


func _ready() -> void:
	var found: Array = main.get_children().filter(func(c): return c.get_script() and c.get_script().resource_path.get_file() == "prologue.gd")
	if found.is_empty():
		await in_mission()
		return
	var b: Node = found[0]
	while not main.begun:
		await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	b.process_mode = Node.PROCESS_MODE_DISABLED
	main.mission.process_mode = Node.PROCESS_MODE_DISABLED
	main.screen.fade(0.0, 0.1)
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	space = b.space
	var eye: Camera3D = space.eye
	var only := OS.get_environment("SG1_SHIPS").split(",")
	space.show()
	space.sun.show()
	eye.current = true
	for f in b.fleet:
		f[0].hide()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var n := 0
	for v in VIEWS:
		n += 1
		if only[0] != "1" and v[0] not in only:
			continue
		var s: Node3D = space.craft(v[1])
		var k := s.scale.x
		eye.position = v[2] * k
		eye.look_at(space.to_global(v[3] * k), Vector3.UP)
		await take("%s-%d" % [v[0], n])
		s.free()
	if only[0] == "1" or "world" in only:
		for v in [["world", Vector3(-46, 21, 150), Vector3(20, -4, -60), 48.0], ["world-near", Vector3(0, 0, 0), Vector3(-60, -250, -520), 22.0], ["world-edge", Vector3(0, 0, 0), Vector3(60, -20, -420), 14.0], ["moon", Vector3.ZERO, space.moon.position, 9.0]]:
			eye.position = v[1]
			eye.fov = v[3]
			eye.look_at(space.to_global(v[2]), Vector3.UP)
			await take(v[0])
		space.planet.set_shader_parameter("war", 1.0)
		for v in [["war", Vector3(38, 20, 78), Vector3(-6, -14, -120), 48.0], ["war-near", Vector3(0, 0, 0), Vector3(-160, -200, -420), 20.0]]:
			eye.position = v[1]
			eye.fov = v[3]
			eye.look_at(space.to_global(v[2]), Vector3.UP)
			await take(v[0])
	print("piece ships done")
	get_tree().quit()


func take(what: String) -> void:
	var loads := []
	for i in 24:
		await get_tree().process_frame
		space.show()                                               # the scene goes on behind it and would hide it
		space.sun.show()
		space.eye.current = true
		loads.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	loads.sort()
	print("piece %s: %.1f ms" % [what, loads[12]])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join(what + ".jpg"), 0.94)
