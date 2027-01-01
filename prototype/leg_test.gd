extends Node
## For tests (SG1_LEGS=seed): jumps again and again, running, going sideways, turning in the air, with every weapon, and counts the pictures in
## which a knee, a shin or a foot points the wrong way. The worst ones as leg*.jpg.
const Arsenal := preload("res://arsenal.gd")
var main: Node3D
var p: CharacterBody3D
var eye := Camera3D.new()
var rest := {}
var bad := {}
var seen := 0
var air := 0
var now := ""
var worst := 1.0
var shots := 0
var plain := RandomNumberGenerator.new()


func bone(n: String) -> Transform3D:
	return p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.parts["bip01 " + n])


func _ready() -> void:
	process_priority = 1000
	main.add_child(eye)
	eye.fov = 40
	p = main.player
	plain.seed = OS.get_environment("SG1_LEGS").to_int()
	set_process(false)
	await get_tree().create_timer(2.0).timeout
	for n in ["pelvis", "l thigh", "r thigh", "l calf", "r calf", "l foot", "r foot"]:      # which way the right side of the body lies in each bone
		var b: Transform3D = p.skeleton.get_bone_global_rest(p.parts["bip01 " + n])
		var side: Vector3 = (p.skeleton.get_bone_global_rest(p.parts["bip01 r thigh"]).origin - p.skeleton.get_bone_global_rest(p.parts["bip01 l thigh"]).origin).normalized()
		rest[n] = b.basis.inverse() * side
	for k in Arsenal.ORDER:
		p.pick_up(k, 100)
	set_process(true)
	var home: Vector3 = p.global_position
	var end := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < end:
		for j in get_tree().get_nodes_in_group("jaffa"):
			j.queue_free()
		p.health = 1000.0
		if p.global_position.distance_to(home) > 9.0:
			p.put(home)
		p.change_to(Arsenal.ORDER[plain.randi() % Arsenal.ORDER.size()])
		var keys := []
		keys.append(["", "forward", "back", "left", "right"][plain.randi() % 5])
		keys.append(["", "", "left", "right"][plain.randi() % 4])
		keys.append(["", "", "zoom", "walk"][plain.randi() % 4])
		var spin: float = [0.0, 0.0, plain.randf_range(-9, 9), plain.randf_range(-4, 4)][plain.randi() % 4]
		now = "%s spin %.1f %s" % [" ".join(keys), spin, p.arm_now]
		for k in keys:
			if k:
				Input.action_press(k)
		await turn(spin, plain.randf_range(0.05, 0.5))
		Input.action_press("jump")
		await turn(spin, 0.1)
		Input.action_release("jump")
		await turn(spin if plain.randf() < 0.6 else -spin, plain.randf_range(0.5, 0.9))
		for k in keys:
			if k:
				Input.action_release(k)
		await turn(0.0, plain.randf_range(0.0, 0.25))
	set_process(false)
	print("piece legs: %d pictures, %d in the air; wrong %s" % [seen, air, bad])
	get_tree().quit()


func turn(spin: float, time: float) -> void:
	while time > 0:
		await get_tree().process_frame
		p.yaw += spin * get_process_delta_time()
		time -= get_process_delta_time()


func _process(_d: float) -> void:
	seen += 1
	if p.air_time > 0:
		air += 1
	var right: Vector3 = (bone("pelvis").basis.orthonormalized() * rest["pelvis"]).normalized()
	for s in ["l", "r"]:
		var h := bone(s + " thigh").origin
		var k := bone(s + " calf").origin
		var a := bone(s + " foot").origin
		var says := {}
		var bend_ := (k - h).normalized().cross((a - k).normalized())
		if bend_.length() > 0.3:
			says["knee"] = -bend_.dot((bone(s + " thigh").basis.orthonormalized() * rest[s + " thigh"]).normalized())      # about the thigh's own right
		for b in ["thigh", "calf", "foot"]:
			says[b] = (bone(s + " " + b).basis.orthonormalized() * rest[s + " " + b]).normalized().dot(right)
		for w in says:
			if says[w] < 0.35:
				bad[w] = bad.get(w, 0) + 1
				bad[w + " worst"] = minf(bad.get(w + " worst", 1.0), snappedf(says[w], 0.01))
			if says[w] < 0.0 and says[w] < worst + 0.3 and shots < 8:
				worst = minf(says[w], worst)
				shots += 1
				print("piece leg %s %s %.2f: %s, air %.2f, fly %.2f, twisted %.2f, standing %s" % [s, w, says[w], now, p.air_time, p.fly, p.twisted[0 if s == "l" else 1], p.standing])
				photo("leg%02d-%s-%s" % [shots, s, w])


func photo(name_: String) -> void:
	var c := p.global_position + Vector3.UP * 0.7
	eye.look_at_from_position(c + p.global_basis * Vector3(1.6, 0.3, -1.9), c)
	eye.current = true
	await RenderingServer.frame_post_draw
	var i := get_viewport().get_texture().get_image()
	i.convert(Image.FORMAT_RGB8)
	i.save_jpg(OS.get_environment("SG1_TEST").path_join(name_ + ".jpg"), 0.88)
	p.camera.current = true
