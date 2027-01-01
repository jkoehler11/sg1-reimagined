extends Node
## The first start of a game somebody has built: takes the pictures that only the finished game can give, behind the loading screen of the main menu.
## The gate of the loading screen (gate_pictures.gd) and the portraits beside the captions (people.gd). What is there is left alone.
## SG1_OWN=1 takes them in a test too; with run-test.sh, SG1_TITLE=M00 and SG1_CONTENT naming a folder without them.

const People := preload("res://people.gd")
const WHO := ["oneill", "carter", "jackson", "tealc", "grey", "doctor", "hammond", "walter", "thor", "selmak", "siler"]
const GATE := ["body", "ring", "chevrons", "lit"]
var main: Node3D
var hidden := []


static func gate_missing(content: String) -> bool:
	return not GATE.all(func(k): return FileAccess.file_exists(content.path_join("menu/loading_%s.png" % k)))


static func file_of(content: String, who: String) -> String:
	return content.path_join("portraits/%s.png" % who)


## Called once the menu's map is there and before it is shown.
func take() -> void:
	if OS.has_environment("SG1_TEST") and not OS.has_environment("SG1_OWN"):
		return
	# Whoever has no model yet gets his picture at a later start.
	var faces := WHO.filter(func(w): return not FileAccess.file_exists(file_of(main.content, w)) and FileAccess.file_exists(main.content.path_join("people/%s.glb" % w)))
	var gate: bool = gate_missing(main.content) and not main.gates.is_empty()
	if faces.is_empty() and not gate:
		return
	main.loading.only_once()
	if gate:
		var g := Node.new()
		g.set_script(load("res://gate_pictures.gd"))
		g.main = main
		g.at_start = true
		add_child(g)
		await g.taken
		g.queue_free()
		main.loading.pictures()
	if not faces.is_empty():
		await portraits(faces)


func portraits(faces: Array) -> void:
	for l in main.find_children("*", "Light3D", true, false):
		if l.visible:
			l.hide()
			hidden.append(l)
	var room := SubViewport.new()
	room.size = Vector2i(768, 768)
	room.msaa_3d = Viewport.MSAA_4X
	room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(room)
	var eye := Camera3D.new()
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	eye.environment.ambient_light_energy = 0.35
	eye.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	eye.environment.ssao_enabled = true
	room.add_child(eye)
	eye.current = true
	var p: Node = People.new()
	p.main = main
	p.room = room
	add_child(p)
	var before := main.get_children()
	var at := Vector3(0, People.UP + 0.05, 0)
	p.lamp(at + Vector3(1.6, 2.6, 2.2), at + Vector3.UP * 1.4, 5.0, Color(1.0, 0.95, 0.88))
	p.lamp(at + Vector3(-2.4, 1.8, 1.6), at + Vector3.UP * 1.3, 1.4, Color(0.75, 0.85, 1.0))
	p.lamp(at + Vector3(-0.8, 2.6, -2.4), at + Vector3.UP * 1.4, 2.6, Color(0.9, 0.95, 1.0))
	var ground := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(10, 1, 10)
	ground.add_child(box)
	main.add_child(ground)
	ground.global_position = Vector3(0, People.UP - 0.5, 0)
	for w in faces:
		var who: Node3D
		if w == "thor":                                          # he only stands and talks
			who = Node3D.new()
			who.set_script(load("res://thor.gd"))
			who.main = main
			main.add_child(who)
			who.dress(false)
			who.model.show()
		else:
			who = main.pawn(w, "staff" if w == "tealc" else "p90", at, 0)
			who.tag = w
			who.script_of = "studio"
			who.alertness = 0
		who.global_position = at
		who.rotation.y = PI
		await p.icon(w, who, eye)
		who.queue_free()
		await get_tree().process_frame
	for c in main.get_children():
		if not c in before:
			c.queue_free()
	for l in hidden:
		if is_instance_valid(l):
			l.show()
	room.queue_free()
	p.queue_free()
