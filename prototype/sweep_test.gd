extends "res://gym.gd"
## For tests (SG1_SWEEP=player:none,player:p90,tealc:staff,doctor: ; SG1_ONLY=walk,aim picks states): every way to move, for each character with each
## weapon, on flat ground, a ramp and stairs. A line a state (each number as low/middle/high: lean of the body forwards in degrees, speed, how far each
## hand is from its hold in m) and a second with slip and snap as in the gym; pictures NAME-WEAPON-N.jpg, a row a state. clips:staff gives the lean of clips. SG1_NEAR=1 looks at the hands.
const Gaits_ := preload("res://gaits.gd")
const Arsenal := preload("res://arsenal.gd")
var acc := {}
var on_ := false
var sheet: Array = []
var ups := 0
var low_lean := 99.0
var up_was := 0
var named := []                                            # the poses in the sheet
var look_up := 0.95                                        # the height the camera looks at
var view_from := Vector3(2.2, 0.3, -2.6)

func su() -> int:
	return int(who.get("stepup")) if who.get("stepup") != null else 0

var grip_told := 0
## Where the shaft of a staff is in each hand, as the palm sees it: along the fingers, across them, out of the palm.
func tell_grip() -> void:
	if who.staff_ == null or not is_instance_valid(who.staff_) or Engine.get_process_frames() - grip_told < 25:
		return
	grip_told = Engine.get_process_frames()
	var ax: Vector3 = (who.staff_.global_basis * who.staff_axis).normalized()
	for side in ["l", "r"]:
		var h := bone_at("bip01 %s hand" % side)
		var i1 := bone_at("bip01 %s finger1" % side)
		var i2 := bone_at("bip01 %s finger2" % side)
		var t := bone_at("bip01 %s finger0" % side)
		var ahead := ((i1 + i2) / 2.0 - h).normalized()
		var across := (i1 - i2 - ahead * (i1 - i2).dot(ahead)).normalized()
		var out := ahead.cross(across) * (1.0 if side == "l" else -1.0)
		var to_palm := func(v: Vector3) -> Vector3: return Vector3(v.dot(ahead), v.dot(across), v.dot(out)).snappedf(0.001)
		var c: Vector3 = who.staff_.global_position + ax * (h - who.staff_.global_position).dot(ax)
		print("piece grip %s %s along %.2f shaft at %s runs %s | thumb %s %s index %s %s rest %s %s" % [who.legs.current_animation, side, (h - who.staff_.global_position).dot(ax), to_palm.call(c - h), to_palm.call(ax), to_palm.call(t - h), to_palm.call(bone_at("bip01 %s finger01" % side) - h), to_palm.call(i1 - h), to_palm.call(bone_at("bip01 %s finger11" % side) - h), to_palm.call(i2 - h), to_palm.call(bone_at("bip01 %s finger21" % side) - h)])

func bone_at(n: String) -> Vector3:
	return who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.parts[n]).origin

func _process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(who):
		return
	if who.get("first"):                                     # through his own eyes; the gym takes the picture back each frame
		who.camera.current = true
		return
	var at: Vector3 = who.shown().origin + Vector3.UP * look_up
	eye.look_at_from_position(at + who.global_basis * view_from, at)
	if OS.has_environment("SG1_NEAR"):                        # hands from close by: front left, or front right with SG1_NEAR=right
		at = (bone_at("bip01 l hand") + bone_at("bip01 r hand") + bone_at("bip01 neck")) / 3.0
		eye.look_at_from_position(at + who.global_basis * Vector3(1.5 if OS.get_environment("SG1_NEAR") == "right" else -1.5, 0.35, -1.5), at)
		var one: String = OS.get_environment("SG1_NEAR").left(2)      # l1, l2, r1, r2: one hand alone, from its outer side or from the body's other side
		if one in ["l1", "l2", "r1", "r2"]:
			at = bone_at("bip01 %s finger1" % one[0])
			var x := (-1.0 if one[0] == "l" else 1.0) * (1.0 if one[1] == "1" else -1.0)
			eye.fov = 16.0                                     # from far enough that nobody is faded out before the camera
			eye.look_at_from_position(at + who.global_basis * Vector3(x * 1.3 if one != "r2" else -0.5, 0.45 if one != "r2" else -0.2, -1.1 if one != "r2" else -1.7), at)
	tell_grip()
	if su() > 0 and up_was == 0 and on_:
		ups += 1
	up_was = su()
	if not on_:
		return
	if rows and rows[-1]["snap"] > 25.0:
		print("piece jolt %.0f %s, in the air %.2f fly %.2f, %s, stands %s" % [rows[-1]["snap"], rows[-1]["joint"], who.air_time, who.fly, who.legs.current_animation, who.held])
	var v: Vector3 = who.global_basis.inverse() * (bone_at("bip01 neck") - bone_at("bip01 pelvis"))
	put_("lean", rad_to_deg(atan2(-v.z, v.y)))
	low_lean = minf(low_lean, rad_to_deg(atan2(-v.z, v.y)))
	var ch: Vector3 = who.global_basis.inverse() * (bone_at("bip01 neck") - bone_at("bip01 spine1"))
	put_("chest", rad_to_deg(atan2(-ch.z, ch.y)))
	put_("side", rad_to_deg(atan2(v.x, v.y)))
	# the head from the neck; the shoulders in cm ahead of the neck, as the chest sees it; each elbow ahead of hanging down
	var he: Vector3 = who.global_basis.inverse() * (bone_at("bip01 head") - bone_at("bip01 neck"))
	put_("head", rad_to_deg(atan2(-he.z, he.y)))
	var sh: Vector3 = who.global_basis.inverse() * ((bone_at("bip01 l upperarm") + bone_at("bip01 r upperarm")) / 2.0 - bone_at("bip01 neck"))
	put_("shoulders", -100.0 * sh.rotated(Vector3.RIGHT, atan2(-ch.z, ch.y)).z)
	for s in ["l", "r"]:
		var u: Vector3 = who.global_basis.inverse() * (bone_at("bip01 %s forearm" % s) - bone_at("bip01 %s upperarm" % s))
		put_("arm_" + s, rad_to_deg(atan2(-u.z, -u.y)))
	if who.barrel_bone >= 0:                                 # where the muzzle points: to the left, up, and how far the weapon is rolled onto its side
		var hold: Basis = who.global_basis.inverse() * who.skeleton.global_basis * who.skeleton.get_bone_global_pose(who.barrel_bone).basis
		var m: Vector3 = (hold * who.barrel_axis).normalized() * (-1.0 if who.barrel_sign < 0 else 1.0)
		put_("muzzle_left", rad_to_deg(atan2(-m.x, -m.z)))
		put_("muzzle_up", rad_to_deg(asin(clampf(m.y, -1, 1))))
		var top: Vector3 = hold.orthonormalized() * Vector3.UP
		put_("rolled", rad_to_deg(atan2(top.dot(m.cross(Vector3.UP).normalized()), top.dot(m.cross(Vector3.UP).normalized().cross(m)))))
	put_("speed", Vector2(who.velocity.x, who.velocity.z).length())
	put_("stop", 1.0 if su() > 0 else 0.0)
	put_("wide", (who.global_basis.inverse() * (bone_at("bip01 r foot") - bone_at("bip01 l foot"))).x)
	put_("held", (1.0 if who.held[0] else 0.0) + (1.0 if who.held[1] else 0.0))
	put_("bears", (1.0 if who.bears(0) else 0.0) + (1.0 if who.bears(1) else 0.0))
	put_("air", who.air_time)
	put_("hip", rad_to_deg(who.hip))
	put_("y", who.global_position.y)
	put_("low", who.low)
	# how far each knee is bent, as shown and as the clip has it
	var a_: Animation = who.legs.get_animation(who.legs.current_animation) if who.legs.current_animation != "" else null
	var tr_: Dictionary = Gaits_.tracks_of(a_, who.skeleton) if a_ else {}
	for s in ["l", "r"]:
		var b := ["thigh", "calf", "foot"].map(func(n): return "bip01 %s %s" % [s, n])
		var q := b.map(bone_at)
		put_("knee_" + s, rad_to_deg((q[1] - q[0]).angle_to(q[2] - q[1])))
		if a_:
			q = b.map(func(n): return Gaits_.pose(a_, tr_, who.skeleton, who.chain_to(who.parts[n]), who.legs.current_animation_position).origin)
			put_("clip_" + s, rad_to_deg((q[1] - q[0]).angle_to(q[2] - q[1])))
	for k in ["lift", "tall", "sunk", "rise", "dip", "jolt", "settle"]:
		put_(k, who.get(k))
	put_("off", rad_to_deg(who.off_line))
	if who.barrel_bone >= 0:
		var g: Dictionary = who.grip_of()
		if g.has("l_in_w"):
			var gun: Transform3D = who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.barrel_bone)
			for s in ["l", "r"]:
				put_("hand_" + s, bone_at("bip01 %s hand" % s).distance_to((gun * (g[s + "_in_w"] as Transform3D)).origin))
	if who.staff_ and is_instance_valid(who.staff_):
		var o: Vector3 = who.staff_.global_position
		var ax: Vector3 = (who.staff_.global_basis * who.staff_axis).normalized()
		for s in ["l", "r"]:
			var d: Vector3 = bone_at("bip01 %s hand" % s) - o
			put_("line_" + s, (d - ax * d.dot(ax)).length())
		put_("tilt", rad_to_deg(asin(clampf(ax.y, -1, 1))))
		put_("tight", who.squeezed)

func put_(k: String, v: float) -> void:
	if not acc.has(k):
		acc[k] = []
	acc[k].append(v)

func begin() -> void:
	acc = {}; ups = 0; low_lean = 99.0; last = {}; before = {}; rows.clear(); pause_ = 0.05; on_ = true

func finish_(name_: String) -> void:
	named.append(name_.get_slice("/", 2).get_slice(" ", 0))
	on_ = false
	var out := ""
	for k in acc:
		var l: Array = acc[k].duplicate(); l.sort()
		out += " %s %.2f/%.2f/%.2f" % [k, l[l.size() / 20], l[l.size() / 2], l[l.size() * 19 / 20]]
	for k in ["held", "bears"]:                               # how many feet stand on average, and how many the clip wants to
		out += " %s~ %.2f" % [k, acc[k].reduce(func(a, b): return a + b) / acc[k].size()]
	print("piece SW %s | stepups %d |%s" % [name_, ups, " leanmin %.1f" % low_lean + out])
	var slips := [0.0]; var snaps := [0.0]; var knees := 0; var worst := {}
	for r in rows:
		slips.append_array(r["slip"]); snaps.append(r["snap"]); knees += r.get("knee", 0)
		if r["snap"] > 6.0: worst[r["joint"]] = worst.get(r["joint"], 0) + 1
	slips.sort(); snaps.sort()
	print("piece SF %s | slip p50 %.2f p90 %.2f | snap p95 %.1f max %.1f | knee %d of %d | leg %s arm %s | jumps %s" % [name_, slips[slips.size() / 2], slips[slips.size() * 9 / 10], snaps[snaps.size() * 95 / 100], snaps[-1], knees, rows.size() * 2, who.legs.current_animation, who.arms.current_animation if who.arms.is_playing() else "-", worst])
	rows.clear()

## SG1_NEAR=all: the pose stands still while both hands are photographed: he as a whole from the front left and right, then each hand from two sides.
func photos_() -> Array:
	var row := []
	get_tree().paused = true
	var hands: Vector3 = (bone_at("bip01 l hand") + bone_at("bip01 r hand") + bone_at("bip01 neck")) / 3.0
	var looks_ := [[hands, Vector3(-1.9, 0.35, -1.9), 30.0], [hands, Vector3(1.9, 0.35, -1.9), 30.0]]
	for side in ["l", "r"]:
		var x := -1.0 if side == "l" else 1.0
		var at := bone_at("bip01 %s finger1" % side)
		looks_.append([at, Vector3(x * 1.3, 0.45, -1.1), 14.0])
		looks_.append([at, Vector3(-x * 1.3, 0.45, -1.1) if side == "l" else Vector3(0.25, 1.5, -0.9), 14.0])
	for l in looks_:
		eye.fov = l[2]
		eye.look_at_from_position(l[0] + who.global_basis * l[1], l[0])
		for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var pic := get_viewport().get_texture().get_image()
		var w := pic.get_height()
		pic = pic.get_region(Rect2i((pic.get_width() - w) / 2, 0, w, w))
		pic.resize(360, 360, Image.INTERPOLATE_LANCZOS)
		pic.convert(Image.FORMAT_RGB8)
		row.append(pic)
	eye.fov = 36
	get_tree().paused = false
	return row

func shots(n: int, every: float) -> Array:
	if OS.get_environment("SG1_NEAR") == "all":
		await wait(n * every * 0.5)
		return await photos_()
	var row := []
	for i in n:
		await wait(every)
		await RenderingServer.frame_post_draw
		var pic := get_viewport().get_texture().get_image()
		var w := int(pic.get_height() * 0.8)
		pic = pic.get_region(Rect2i((pic.get_width() - w) / 2, 0, w, pic.get_height()))
		pic.resize(230, 288, Image.INTERPOLATE_LANCZOS)
		pic.convert(Image.FORMAT_RGB8)
		row.append(pic)
	return row

func save_(name_: String) -> void:
	if OS.get_environment("SG1_NEAR") == "all":               # a strip for each pose
		for i in sheet.size():
			var strip := Image.create(360 * 6, 360, false, Image.FORMAT_RGB8)
			for c in 6: strip.blit_rect(sheet[i][c], Rect2i(0, 0, 360, 360), Vector2i(c * 360, 0))
			strip.save_jpg(OS.get_environment("SG1_TEST").path_join("%s-%s.jpg" % [name_, named[i]]), 0.82)
		sheet = []; named = []
		return
	var part := 0
	while part * 7 < sheet.size():
		var some := sheet.slice(part * 7, part * 7 + 7)
		var img := Image.create(230 * 5, 288 * some.size(), false, Image.FORMAT_RGB8)
		for r in some.size():
			for c in some[r].size():
				img.blit_rect(some[r][c], Rect2i(0, 0, 230, 288), Vector2i(c * 230, r * 288))
		img.save_jpg(OS.get_environment("SG1_TEST").path_join("%s-%d.jpg" % [name_, part]), 0.85)
		part += 1
	sheet = []

func play() -> void:
	await wait(1.5)
	while not main.begun:
		await get_tree().process_frame
	await settle()
	Engine.max_fps = 60
	var p: CharacterBody3D = main.player
	for f in main.squad:
		f.hide(); f.process_mode = Node.PROCESS_MODE_DISABLED; f.global_position += Vector3.UP * 60
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var from := stage(p.global_position + Vector3.UP * 150.0)
	eye.fov = 36
	await wait(0.2)
	for job in OS.get_environment("SG1_SWEEP").split(","):
		var a := job.split(":")
		if a[0] == "film":
			await film_(p, a[1], from)
		elif a[0] == "clips":
			await clips_(p, a[1])
		elif a[0] == "player":
			await player_(p, a[1], from)
		else:
			p.hide()
			await pawn_(a[0], a[1], from)
	get_tree().quit()

func player_(p: CharacterBody3D, kind: String, from: Vector3) -> void:
	p.show(); p.scripted = false; p.free_will(); who = p
	if kind == "none":
		p.kit = {"none": Arsenal.full("none")}
		p.take_up("none")
	else:
		if not p.kit.has(kind):
			p.kit[kind] = Arsenal.full(kind)
		p.take_up(kind)
	await wait(0.8)
	var S := [["stand", "", 0, 0], ["walk", "forward walk", 0, 0], ["run", "forward", 0, 0], ["run-left", "left", 0, 0], ["run-back", "back", 0, 0],
		["aim", "zoom", 0, 0], ["aim-fwd", "zoom forward", 0, 0], ["aim-left", "zoom left", 0, 0], ["aim-right", "zoom right", 0, 0], ["aim-back", "zoom back", 0, 0], ["fire", "fire", 0, 0], ["fire-run", "fire forward", 0, 0],
		["crouch", "crouch", 0, 0], ["crouch-walk", "crouch forward", 0, 0], ["crouch-aim", "crouch zoom", 0, 0],
		["aim-up", "zoom", 0, 0, 0.6], ["aim-down", "zoom", 0, 0, -0.5], ["aim-turned", "zoom", 0, 0, 0.0, PI], ["aim-turned-side", "zoom", 0, 0, 0.0, PI / 2], ["aim-turned-other", "zoom", 0, 0, 0.0, -PI / 2],
		["jump", "jump", 0, 2], ["jump-run", "forward jump", 0, 2], ["raise", "zoom", 0, 2], ["raise-up", "zoom", 0, 2, 0.6], ["fire-up", "fire", 0, 2, 0.6], ["fire-now", "fire", 0, 2], ["ramp-run", "forward", 6, 1], ["ramp-walk", "forward walk", 6, 1], ["ramp-aim", "forward zoom", 6, 1], ["stairs-run", "forward", -6, 1], ["stairs-walk", "forward walk", -6, 1], ["stairs-aim", "forward zoom", -6, 1]]
	if kind == "spas12" or Arsenal.ALL[kind].has("reload"):
		for n in ["15", "35", "55", "75", "95"]: S.append(["reload-" + n, "reload", 0, 0])      # how much of two seconds in
	var pick := OS.get_environment("SG1_ONLY").split(",", false)
	for s in S:
		if pick and not s[0] in pick:
			continue
		await settle()
		p.clip = 50 if kind == "p90" else p.clip
		if s[0].begins_with("reload"): p.clip = Arsenal.ALL[kind]["clip"] - 3; p.pocket = 30
		p.put(from + Vector3(9.0 if s[3] != 1 else 0.6, 0.05, s[2]))
		p.yaw = -PI / 2; p.facing = p.yaw; p.pitch = s[4] if s.size() > 4 else 0.0
		if s.size() > 5 and kind != "none":
			p.facing = p.yaw + s[5]
			var other := "p90" if kind != "p90" else "pistol"
			if not p.kit.has(other):
				p.kit[other] = Arsenal.full(other)
			p.take_up(other); p.take_up(kind)
		p.since_shot = 99.0
		view_from = Vector3(float(OS.get_environment("SG1_VX")), 0.4, float(OS.get_environment("SG1_VZ"))) if OS.has_environment("SG1_VX") else Vector3(2.2, 0.3, -2.6) if s[3] != 1 else Vector3(3.6, 0.2, -0.3)
		await wait(0.35)
		await get_tree().process_frame
		for k in String(s[1]).split(" ", false): Input.action_press(k)
		if s[0].begins_with("reload"): await wait(float(s[0].get_slice("-", 1)) * 0.022)
		elif s[3] == 0: await wait(0.55)
		begin()
		var t0 := Time.get_ticks_msec()
		if s[3] == 2:
			sheet.append(await shots(5, 0.16))
			await wait(0.3)
		elif s[3] == 0:
			sheet.append(await shots(5, 0.09))
			await wait(0.35)
		else:
			await wait(0.45 if s[1] == "forward" else 0.7)
			sheet.append(await shots(5, 0.13))
			while p.global_position.x < from.x + 2.2 + 4.4 and p.global_position.y > from.y - 1 and Time.get_ticks_msec() - t0 < 9000:
				await get_tree().process_frame
		var took := (Time.get_ticks_msec() - t0) / 1000.0
		finish_("player/%s/%s sign %d %.2fs to x %.2f" % [kind, s[0], p.barrel_sign, took, p.global_position.x - from.x])
		for k in String(s[1]).split(" ", false): Input.action_release(k)
		await wait(0.25)
	save_("player-" + kind)

func pawn_(name_: String, arm_: String, from: Vector3) -> void:
	var q: CharacterBody3D = main.pawn(name_, arm_, from + Vector3.UP * 0.3, 0)
	q.tag = name_; q.script_of = "gym"; who = q
	await wait(0.5)
	# state, pace, alertness, crouched, drill, lane
	var S := [["stand-calm", 0, 0, false, false, 0], ["stand-ready", 0, 3, false, false, 0], ["walk-calm", 1.5, 0, false, false, 0], ["walk-ready", 1.8, 3, false, false, 0], ["run", 3.75, 3, false, false, 0], ["sprint", 5.6, 3, false, false, 0], ["aim", 0, 3, false, true, 0], ["crouch", 0, 3, true, false, 0], ["crouch-walk", 1.6, 3, true, false, 0],
		["ramp-walk", 1.8, 0, false, false, 6], ["ramp-run", 3.75, 3, false, false, 6], ["stairs-walk", 1.8, 0, false, false, -6], ["stairs-run", 3.75, 3, false, false, -6]]
	# and as they fight: what they look at, which way they go (from where they stand), whether they shoot
	for f in [["fight-aim-up", 0, Vector3(9, 6, 0), Vector3.ZERO, false], ["fight-aim-down", 0, Vector3(9, -3, 0), Vector3.ZERO, false], ["fight-fire", 0, Vector3(14, 1.3, 0), Vector3.ZERO, true],
			["fight-fire-up", 0, Vector3(9, 6, 0), Vector3.ZERO, true], ["fight-fire-crouched", 0, Vector3(14, 1.0, 0), Vector3.ZERO, true], ["fight-left", 3.75, Vector3(30, 1.3, 0), Vector3(0, 0, -5), false],
			["fight-right", 3.75, Vector3(30, 1.3, 0), Vector3(0, 0, 5), false], ["fight-back", 3.75, Vector3(30, 1.3, 0), Vector3(-6, 0, 0), false], ["fight-run-fire", 3.75, Vector3(30, 1.3, 0), Vector3(9, 0, 0), true]]:
		S.append([f[0], f[1], 3, f[0].ends_with("crouched"), false, 0, f[2], f[3], f[4]])
	if arm_ == "":
		S = S.filter(func(x): return x.size() < 7)
	var pick := OS.get_environment("SG1_ONLY").split(",", false)
	for s in S:
		if pick and not s[0] in pick:
			continue
		q.path = PackedVector3Array(); q.drill = Vector3.INF
		q.put(from + Vector3(1.0 if s[5] == 0 else 0.4, 0.05, s[5]))
		q.rotation.y = -PI / 2
		q.gait = "sprint"; q.pace = s[1] if s[1] > 0 else INF; q.alertness = s[2]; q.crouched = s[3]
		view_from = Vector3(2.2, 0.3, -2.6) if s[5] == 0 else Vector3(3.6, 0.2, -0.3)
		if s[4]: q.drill = from + Vector3(14, 1.3, 0)
		if s.size() > 6:
			q.drill = from + s[6]
			if s[0] == "fight-back": q.put(from + Vector3(7, 0.05, 0)); q.rotation.y = -PI / 2
		await wait(0.4)
		if s[1] > 0: q.path = PackedVector3Array([from + Vector3(14.0, 0, s[5])] if s.size() < 7 else [q.global_position + s[7]])
		if s.size() > 6 and s[8]: shoots_(q, from + s[6])
		if s[5] == 0: await wait(0.7)
		begin()
		var t0 := Time.get_ticks_msec()
		if s[5] == 0:
			sheet.append(await shots(5, 0.09))
			await wait(0.35)
		else:
			await wait(1.0 if s[1] < 3 else 0.7)
			sheet.append(await shots(5, 0.13))
			while q.global_position.x < from.x + 2.2 + 4.4 and Time.get_ticks_msec() - t0 < 9000:
				await get_tree().process_frame
		finish_("%s/%s/%s %.2fs to x %.2f" % [name_, arm_ if arm_ else "none", s[0], (Time.get_ticks_msec() - t0) / 1000.0, q.global_position.x - from.x])
	save_(name_ + "-" + (arm_ if arm_ else "none"))
	q.queue_free()
	who = null
	await wait(0.2)

func shoots_(q: CharacterBody3D, at: Vector3) -> void:
	for n in 2:
		if is_instance_valid(q): q.shoot(at, 0.05)
		await wait(0.75)

## film:spas12 — holding, aiming, a shot and loading, close by from both sides and through his own eyes, a row each; and how far a shot moves the body, the
## head and the weapon ahead, in cm.
func film_(p: CharacterBody3D, kind: String, from: Vector3) -> void:
	p.show(); p.scripted = false; p.free_will(); who = p
	if not p.kit.has(kind):
		p.kit[kind] = Arsenal.full(kind)
	p.take_up(kind)
	await wait(0.8)
	for look in ["left", "right", "own"]:
		var rows_ := []
		p.first = look == "own"
		eye.fov = 20
		look_up = 1.3
		view_from = {"left": Vector3(-3.0, 0.45, -1.2), "right": Vector3(3.0, 0.45, -1.2)}.get(look, view_from)
		for act in ["stand", "aim", "fire", "aim-fire", "reload"]:
			if OS.get_environment("SG1_ONLY") and not act in OS.get_environment("SG1_ONLY").split(","):
				continue
			await settle()
			p.put(from + Vector3(9.0, 0.05, 0)); p.yaw = -PI / 2; p.facing = p.yaw; p.pitch = 0.0; p.since_shot = 99.0
			p.clip = Arsenal.ALL[kind]["clip"] - (2 if act == "reload" else 0); p.pocket = 30
			if act.begins_with("aim"): Input.action_press("zoom")
			await wait(1.2)
			var a0 := bone_at("bip01 pelvis"); var b0 := bone_at("bip01 head"); var c0 := bone_at("bip01 r hand")
			var key: String = {"fire": "fire", "aim-fire": "fire", "reload": "reload"}.get(act, "")
			if key: Input.action_press(key)
			var row := []
			var way := -p.global_basis.z
			var most := [0.0, 0.0, 0.0]; var least := [0.0, 0.0, 0.0]
			for i in 12 if act == "reload" else 6 if key else 2:
				var until := Time.get_ticks_msec() + (165 if act == "reload" else 70)
				while Time.get_ticks_msec() < until:
					await get_tree().process_frame
					var n := 0
					for d in [bone_at("bip01 pelvis") - a0, bone_at("bip01 head") - b0, bone_at("bip01 r hand") - c0]:
						most[n] = maxf(most[n], d.dot(way) * 100.0); least[n] = minf(least[n], d.dot(way) * 100.0); n += 1
				if key: Input.action_release(key)
				await RenderingServer.frame_post_draw
				var pic := get_viewport().get_texture().get_image()
				var w := pic.get_height()
				pic = pic.get_region(Rect2i((pic.get_width() - w) / 2, 0, w, w))
				pic.resize(330, 330, Image.INTERPOLATE_LANCZOS); pic.convert(Image.FORMAT_RGB8)
				row.append(pic)
			if key: print("piece FILM %s %s %s body %.1f..%.1f head %.1f..%.1f hand %.1f..%.1f clip %s" % [kind, look, act, least[0], most[0], least[1], most[1], least[2], most[2], p.arms.current_animation])
			Input.action_release("zoom")
			for h in range(0, row.size(), 6): rows_.append(row.slice(h, h + 6))
			await wait(1.0)
		var img := Image.create(330 * 6, 330 * rows_.size(), false, Image.FORMAT_RGB8)
		for r in rows_.size():
			for c in rows_[r].size(): img.blit_rect(rows_[r][c], Rect2i(0, 0, 330, 330), Vector2i(c * 330, r * 330))
		img.save_jpg(OS.get_environment("SG1_TEST").path_join("film-%s-%s.jpg" % [kind, look]), 0.88)
	p.first = false; look_up = 0.95; eye.fov = 36

## The lean of every clip as it is, nothing laid over it.
func clips_(p: CharacterBody3D, word: String) -> void:
	who = p
	var sk: Skeleton3D = p.skeleton
	var to: Transform3D = p.holder.global_transform.affine_inverse() * sk.global_transform
	for n in p.legs.get_animation_list():
		if not String(n).to_lower().contains(word):
			continue
		var a: Animation = p.legs.get_animation(n)
		var tr: Dictionary = Gaits_.tracks_of(a, sk)
		var l := []
		var c := []
		var more := {"head": [], "shoulders": [], "arm l": [], "arm r": []}      # head: neck to head; shoulders: cm ahead of the neck; arm: how far the elbow is ahead of hanging down
		for i in 13:
			var at_ := func(b: String) -> Vector3: return (to * Gaits_.pose(a, tr, sk, p.chain_to(p.parts["bip01 " + b]), a.length * i / 13.0)).origin
			var tip := func(v: Vector3) -> float: return rad_to_deg(atan2(-v.z, v.y))
			l.append(tip.call(at_.call("neck") - at_.call("pelvis")))
			c.append(tip.call(at_.call("neck") - at_.call("spine1")))
			more["head"].append(tip.call(at_.call("head") - at_.call("neck")))
			more["shoulders"].append(-100.0 * ((at_.call("l upperarm") + at_.call("r upperarm")) / 2.0 - at_.call("neck")).z)
			for s in ["l", "r"]:
				var u: Vector3 = at_.call(s + " forearm") - at_.call(s + " upperarm")
				more["arm " + s].append(rad_to_deg(atan2(-u.z, -u.y)))
		var tail := ""
		for k in more: tail += " %s %.0f..%.0f" % [k, more[k].min(), more[k].max()]
		print("piece CL %s whole %.0f..%.0f chest %.0f..%.0f%s" % [n, l.min(), l.max(), c.min(), c.max(), tail])
