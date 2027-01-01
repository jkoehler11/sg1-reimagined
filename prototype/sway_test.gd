extends "res://gym.gd"
## For tests (SG1_SWAY=oneill:none,carter:p90,tealc:staff or 1): how far somebody who only stands moves. A line each: how far the hips, the neck, the head
## and the hands go from one end to the other, in mm sideways / up / forwards, as shown and as the clip alone has it.
## SG1_ALERT=1 with the weapon ready, SG1_SAY=1 while talking, SG1_LONG=seconds for each; SG1_FILM=1 keeps the pictures, SG1_LINES=1 prints every
## tenth of a second. SG1_SWAY=watch measures everybody in the scene or map as it is. SG1_ROCK=1 leaves the clips as the original has them, to compare.
const Gaits_ := preload("res://gaits.gd")
const BONES := ["pelvis", "spine1", "neck", "head", "l hand", "r hand", "l toe0"]
const ALL := "oneill:none,oneill:p90,carter:p90,jackson:p90,tealc:staff,jaffa:staff,doctor:none,hammond:none,grey:p90,soldier:p90,haaken:haaken"
var seen := {}
var on_ := false
var since := 0.0


## SG1_SWAY=watch: everybody in the scene or map as it is, SG1_LONG seconds. For each who stands, in pieces of 4 s: how far the place, the hips and the
## head go, in mm across the ground and up, and how far the body turns, in degrees.
var crowd := {}
var turn_ := {}


func watch_() -> void:
	set_process(false)
	var left := maxf(OS.get_environment("SG1_LONG").to_float(), 30.0)
	var since_ := 0.0
	while left > 0.0:
		await get_tree().process_frame
		var d := get_process_delta_time()
		left -= d
		since_ += d
		for w in get_tree().get_nodes_in_group("people") + [main.player]:
			if not is_instance_valid(w) or not w.get("skeleton") or not w.is_visible_in_tree() or not w.get("standing") or not w.parts.has("bip01 head"):
				if is_instance_valid(w):
					crowd.erase(w)
				continue
			if not crowd.has(w):
				crowd[w] = []
			var sk: Transform3D = w.skeleton.global_transform
			crowd[w].append([w.shown().origin, sk * w.skeleton.get_bone_global_pose(w.parts["bip01 pelvis"]).origin, sk * w.skeleton.get_bone_global_pose(w.parts["bip01 head"]).origin, Vector3(0, w.rotation.y, 0), w.face != null and w.face.clock >= 0, String(w.legs.current_animation), String(w.arms.current_animation), w.get("tag")])
		if since_ < 4.0:
			continue
		since_ = 0.0
		for w in crowd:
			var l: Array = crowd[w]
			if not is_instance_valid(w) or l.size() < 60:
				continue
			var out := []
			for i in 4:
				var lo: Vector3 = l[0][i]
				var hi := lo
				for r in l:
					lo = lo.min(r[i])
					hi = hi.max(r[i])
				var v := hi - lo
				out.append("%.1f" % rad_to_deg(v.y) if i == 3 else "%.1f/%.1f" % [Vector2(v.x, v.z).length() * 1000.0, v.y * 1000.0])
			print("piece crowd %s %s place %s hips %s head %s turn %s talks %s clip %s arms %s" % [w.get("person"), l[0][7], out[0], out[1], out[2], out[3], l.any(func(r): return r[4]), l[-1][5], l[-1][6]])
		crowd = {}
	get_tree().quit()


func play() -> void:
	if OS.get_environment("SG1_SWAY") == "watch":
		watch_()
		return
	await get_tree().create_timer(1.0).timeout
	while main.mission and main.mission.scene_on:
		main.mission.skip = true
		await get_tree().create_timer(0.3).timeout
	var at := Vector3(0, 400, 0)
	stage(at)
	var want := OS.get_environment("SG1_SWAY")
	for one in (ALL if want == "1" else want).split(","):
		var name_ := one.get_slice(":", 0)
		var arm := one.get_slice(":", 1).replace("none", "")
		who = main.pawn(name_, arm, at + Vector3.UP * 0.02, 0)
		who.tag = "studio"
		who.script_of = "studio"
		who.alertness = 3 if OS.has_environment("SG1_ALERT") else 0
		who.bored = 9999.0
		await get_tree().create_timer(2.5).timeout
		seen = {}
		if OS.has_environment("SG1_SAY"):
			var line := "m02_15_b_daniel"
			who.speak(line, main.speech(line))
		on_ = true
		film(true)
		await get_tree().create_timer(maxf(OS.get_environment("SG1_LONG").to_float(), 8.0)).timeout
		on_ = false
		filming = false
		tell(one)
		who.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _process(delta: float) -> void:
	if not is_instance_valid(who):
		return
	var body: Transform3D = who.shown()
	var at := body.origin + Vector3.UP * 0.95
	eye.current = true
	eye.look_at_from_position(at + Vector3(3.4, 0.2, -1.2), at)
	if not on_:
		return
	if who.legs.current_animation == "":
		return
	var a: Animation = who.legs.get_animation(who.legs.current_animation)
	var tracks := Gaits_.tracks_of(a, who.skeleton)
	var held: Transform3D = body.affine_inverse() * who.skeleton.global_transform
	for b in BONES:
		var i: int = who.parts.get("bip01 " + b, -1)
		if i < 0:
			continue
		note(b, held * who.skeleton.get_bone_global_pose(i).origin)
		note("clip " + b, held * Gaits_.pose(a, tracks, who.skeleton, Gaits_.chain_to(who.skeleton, i), who.legs.current_animation_position).origin)
	if OS.has_environment("SG1_LINES"):                          # every tenth of a second, to see the shape of it
		since += delta
		if since >= 0.1:
			since = 0.0
			var p: Vector3 = seen["pelvis"][-1] * 1000.0
			var h: Vector3 = seen["head"][-1] * 1000.0
			print("piece line %s pelvis %.1f %.1f %.1f head %.1f %.1f %.1f low %.1f tall %.1f held %s step %s" % [who.person, p.x, p.y, p.z, h.x, h.y, h.z, who.low * 1000.0, who.tall * 1000.0, who.held, who.step_])
	note("tall low sunk", Vector3(who.tall, who.low, who.sunk))
	note("tilt unbent", Vector3(who.tilt.x, who.tilt.y, who.unbent))
	note("back chest nape", Vector3(who.tallness[0], who.tallness[1], who.tallness[2]))


func note(k: String, v: Vector3) -> void:
	if not seen.has(k):
		seen[k] = []
	seen[k].append(v)


func tell(name_: String) -> void:
	var a: Animation = who.legs.get_animation(who.legs.current_animation)
	print("piece sway %s: %s, %.2f s x%.2f, %d pictures" % [name_, who.legs.current_animation, a.length, who.legs.speed_scale, seen["head"].size()])
	for k in seen:
		var lo: Vector3 = seen[k][0]
		var hi: Vector3 = lo
		for v in seen[k]:
			lo = lo.min(v)
			hi = hi.max(v)
		print("piece   %-16s %s" % [k, ((hi - lo) * 1000.0).snappedf(0.1)])
