extends Node
## Takes the pictures the loading screen (loading.gd) puts its gate together from: body, symbol ring, chevrons dark and lit, each alone and seen from the front.
## own_pictures.gd has them taken at the first start. Again: SG1_MAP=MainMenu SG1_GATE_PICTURES=1 with run-test.sh. They go to content/menu/loading_*.png.

const SIDE := 1536
const WIDE := 10.6                                         # metres from edge to edge; loading.gd counts on it
signal taken
var main: Node3D
var at_start := false                                      # in the game: it goes on afterwards
var room := SubViewport.new()


func _ready() -> void:
	room.size = Vector2i(SIDE, SIDE)
	room.own_world_3d = true
	room.transparent_bg = true
	room.msaa_3d = Viewport.MSAA_8X
	room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(room)
	var gate: Node3D = main.gates.values()[0]
	var body: MeshInstance3D
	for m in main.meshes(main):
		if String(m.name).ends_with("_Gate_Body"):
			body = m
	var chevrons: Node3D = gate.bones
	while chevrons.get_parent() != gate:
		chevrons = chevrons.get_parent()
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = WIDE
	room.add_child(eye)
	eye.look_at_from_position(Vector3(20, 0, 0), Vector3.ZERO)
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_CLEAR_COLOR
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color(0.6, 0.72, 0.9)
	eye.environment.ambient_light_energy = 0.35
	eye.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	eye.environment.tonemap_exposure = 1.5
	for l in [[Vector3(6, 9, 5), Color(1.0, 0.9, 0.76), 2.6], [Vector3(3, -4, -9), Color(0.45, 0.65, 1.0), 1.3]]:      # warm from above, cold from below
		var sun := DirectionalLight3D.new()
		room.add_child(sun)
		sun.look_at_from_position(l[0], Vector3.ZERO)
		sun.light_color = l[1]
		sun.light_energy = l[2]
		sun.shadow_enabled = l[2] > 2.0
	var things := {"body": body, "ring": gate.symbols, "chevrons": chevrons}
	for k in things:
		var one: Node3D = things[k].duplicate(0)
		room.add_child(one)
		one.transform = gate.global_transform.affine_inverse() * things[k].global_transform
		one.show()
		for m in main.meshes(one) + ([one] if one is MeshInstance3D else []):
			m.visibility_range_end = 0.0
			m.layers = 1
		things[k] = one
	for k in ["body", "ring", "chevrons", "lit"]:
		for t in things:
			things[t].visible = t == ("chevrons" if k == "lit" else k)
		for c in gate.chevrons:
			c[0].emission = Color.WHITE * (3.2 if k == "lit" else 0.0)
		for n in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var i := room.get_texture().get_image()
		i.convert(Image.FORMAT_RGBA8)
		i.save_png(main.content.path_join("menu/loading_%s.png" % k))
		print("piece picture %s: %s, %d%% covered" % [k, i.get_size(), 100 * covered(i)])
	if at_start:
		for c in gate.chevrons:
			c[0].emission = Color.BLACK
		for k in things:
			things[k].queue_free()
		taken.emit()
	else:
		get_tree().quit()


func covered(i: Image) -> float:
	var n := 0
	for y in range(0, SIDE, 16):
		for x in range(0, SIDE, 16):
			n += int(i.get_pixel(x, y).a > 0.5)
	return n / pow(SIDE / 16.0, 2)
