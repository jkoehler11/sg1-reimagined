extends Node
## For tests (SG1_CARRY=p90,staff,...; SG1_CARRY_WHO=player,oneill,carter,...): films the chosen character from the side and from the front as
## he stands, walks, runs, runs with the weapon up (player only), crouches and stops, with each weapon the game gives him, on a plain stage.
var main: Node3D
var eye := Camera3D.new()
var p: CharacterBody3D


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Whether each hand is still at the end of its arm, and how far the left one is from where it holds the weapon.
func joints(name_: String) -> void:
	var s: Skeleton3D = p.skeleton
	for side in ["l", "r"]:
		var h: int = p.parts["bip01 %s hand" % side]
		var f: int = p.parts["bip01 %s forearm" % side]
		var u: int = p.parts["bip01 %s upperarm" % side]
		var bent_ := rad_to_deg((s.get_bone_global_pose(h).basis.orthonormalized() * s.get_bone_global_rest(h).basis.orthonormalized().inverse()).get_rotation_quaternion().angle_to((s.get_bone_global_pose(f).basis.orthonormalized() * s.get_bone_global_rest(f).basis.orthonormalized().inverse()).get_rotation_quaternion()))
		print("piece joint %s %s: forearm to hand %.3f (rest %.3f), upper arm %.3f (rest %.3f), wrist turned %.0f, below hand %s, below forearm %s" % [name_, side, s.get_bone_global_pose(h).origin.distance_to(s.get_bone_global_pose(f).origin), s.get_bone_global_rest(h).origin.distance_to(s.get_bone_global_rest(f).origin), s.get_bone_global_pose(f).origin.distance_to(s.get_bone_global_pose(u).origin), s.get_bone_global_rest(f).origin.distance_to(s.get_bone_global_rest(u).origin), bent_, s.get_bone_name(s.get_bone_parent(h)), Array(s.get_bone_children(f)).map(func(i): return s.get_bone_name(i))])
	var g: Dictionary = p.grip_of()
	if g.has("l"):
		var want: Vector3 = (s.get_bone_global_pose(p.parts["bip01 r hand"]) * g["l"]).origin
		print("piece grip %s: left hand %.3f m from its hold, clasp %.2f, port %.2f" % [name_, (s.global_transform * want).distance_to(s.global_transform * s.get_bone_global_pose(p.parts["bip01 l hand"]).origin), p.get("clasp") if p.get("clasp") != null else -1.0, p.port])
	if g.has("l_in_w") and p.barrel_bone >= 0:
		var gun: Transform3D = s.get_bone_global_pose(p.barrel_bone)
		for side in ["r", "l"]:
			var want_: Vector3 = (s.global_transform * (gun * (g[side + "_in_w"] as Transform3D))).origin
			var have_: Vector3 = s.global_transform * s.get_bone_global_pose(p.parts["bip01 %s hand" % side]).origin
			print("piece gripw %s %s: %.3f m from the weapon's own hold, off by %s" % [name_, side, have_.distance_to(want_), (have_ - want_).snappedf(0.001)])


func strip(name_: String, from: Vector3, count: int, every: float) -> void:
	var sheet: Image
	var gun_node: Node3D = p.get("gun") if p.get("gun") else p.get("weapon")
	if gun_node:
		gun_node.visible = not (OS.get_environment("SG1_BARE") == "1")
	for i in count:
		await wait(every)
		var at: Vector3 = p.shown().origin + Vector3.UP * 0.95
		eye.look_at_from_position(at + p.global_basis * from, at)
		eye.current = true
		if i == count / 2:
			joints(name_)
		await RenderingServer.frame_post_draw
		var pic := get_viewport().get_texture().get_image()
		var wide := int(pic.get_height() * 0.72)
		pic = pic.get_region(Rect2i((pic.get_width() - wide) / 2, 0, wide, pic.get_height()))
		pic.resize(pic.get_width() / 2, pic.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		pic.convert(Image.FORMAT_RGB8)
		if not sheet:
			sheet = Image.create(pic.get_width() * count, pic.get_height(), false, Image.FORMAT_RGB8)
		sheet.blit_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), Vector2i(i * pic.get_width(), 0))
	if gun_node:
		gun_node.visible = true
	sheet.save_jpg(OS.get_environment("SG1_TEST").path_join("c-%s.jpg" % name_), 0.9)


func _ready() -> void:
	main.add_child(eye)
	eye.fov = 38
	await wait(1.5)
	for f in main.squad:
		f.hide()
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.global_position += Vector3.UP * 60
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var g: Node = load("res://gym.gd").new()
	g.main = main
	var from: Vector3 = g.stage(main.player.global_position + Vector3.UP * 150.0)
	var who_list: PackedStringArray = OS.get_environment("SG1_CARRY_WHO").split(",", false) if OS.has_environment("SG1_CARRY_WHO") else PackedStringArray(["player"])
	for who in who_list:
		if who == "player":
			await player_run(from, OS.get_environment("SG1_CARRY").split(","))
		else:
			await pawn_run(who, from)
	get_tree().quit()


func player_run(from: Vector3, only: PackedStringArray) -> void:
	p = main.player
	p.yaw = -PI / 2
	p.pitch = 0.0
	for kind in only:
		if not p.kit.has(kind):
			p.pick_up(kind, 0)
		p.put(from + Vector3.UP * 0.1)
		p.yaw = -PI / 2
		p.change_to(kind)
		await wait(1.3)
		await strip(kind + "-0stand", Vector3(2.4, 0.2, -2.4), 2, 0.2)
		for l in [["1walk", ["forward", "walk"], Vector3(3.4, 0.2, 0)], ["2run", ["forward"], Vector3(3.4, 0.2, 0)], ["3front", ["forward"], Vector3(0.9, 0.2, -3.3)], ["4back", ["forward"], Vector3(-0.8, 0.5, 3.3)], ["5up", ["forward", "zoom"], Vector3(3.4, 0.2, 0)], ["6crouch", ["crouch"], Vector3(2.4, 0.2, -2.4)]]:
			p.put(from + Vector3.UP * 0.1)
			p.yaw = -PI / 2
			for k in l[1]:
				Input.action_press(k)
			await wait(0.75)
			await strip("%s-%s" % [kind, l[0]], l[2], 8, 0.05)
			for k in l[1]:
				Input.action_release(k)
			await wait(0.25)


func pawn_run(who: String, from: Vector3) -> void:
	var kind := "staff" if who in ["jaffa", "tealc"] else "p90"
	var q: CharacterBody3D = main.pawn(who, kind, from + Vector3.UP * 0.3, 0)
	q.tag = who
	q.script_of = "carry"
	p = q
	q.put(from + Vector3.UP * 0.1)
	q.rotation.y = -PI / 2
	await wait(1.2)
	await strip("%s-%s-0stand" % [who, kind], Vector3(2.4, 0.2, -2.4), 2, 0.2)
	for l in [["1walk", 1.8], ["2run", 4.4]]:
		q.put(from + Vector3.UP * 0.1)
		q.rotation.y = -PI / 2
		q.pace = l[1]
		q.gait = "sprint"
		q.alertness = 2
		await wait(0.3)
		q.path = PackedVector3Array([from + Vector3(8, 0, 0)])
		await wait(1.0)
		await strip("%s-%s-%s" % [who, kind, l[0]], Vector3(3.4, 0.2, 0), 8, 0.05)
		q.path = PackedVector3Array()
		await wait(0.4)
	q.crouched = true
	await wait(0.7)
	await strip("%s-%s-3crouch" % [who, kind], Vector3(2.4, 0.2, -2.4), 2, 0.2)
	q.crouched = false
	await wait(0.2)
	q.queue_free()
	await wait(0.2)
