extends Node3D
## What he sees of himself through his own eyes: two hands and the weapon in them, the original's own models and moves for this view. They hang on the
## camera, are drawn with a narrower lens of their own and never dip into a wall; his real body keeps its legs and its shadow. All that makes a weapon
## feel heavy is worked out here: it lags behind a turn, swings with the steps, sinks at a landing, jumps at a shot and is carried low in a full run.

const HIP := 50.0                                         # degrees from top to bottom
const SIGHTS := 40.0
## turn: which way the model looks. hip: where it hangs. sight: the point of it that goes before the eye. low: where a run carries it, and how it is turned.
## push: what a shot does, metres back and degrees up. held: how far the hands move on the weapon; the original's leave a gap over the web of the thumb.
const WAYS := {
	"p90": {"weapon": "p90", "hands": "p90", "turn": PI, "hip": Vector3(-0.015, -0.2, -0.02), "sight": Vector3(-0.146, 0.151, -0.02), "low": [Vector3(-0.05, 0.015, -0.05), Vector3(6, 40, 24)], "push": [0.011, 0.5],
		"idle": "Idle", "fire": "Fire", "out": "get_out", "away": "put_away", "P90_reload_P90": "Reload"},
	"pistol": {"weapon": "pistol", "hands": "pistol", "held": Vector3(0, 0.018, 0.012), "turn": PI, "hip": Vector3(0.05, -0.225, -0.1), "sight": Vector3(-0.078, 0.183, -0.1), "low": [Vector3(-0.03, -0.015, 0.03), Vector3(20, 16, 10)], "push": [0.02, 3.6],
		"idle": "idle_a", "fire": "fire_a", "out": "get_out", "away": "put_away_a", "pistol_com_reload": "reload_a"},
	"spas12": {"weapon": "spas12", "hands": "spas12", "turn": PI, "hip": Vector3(-0.03, -0.18, -0.2), "sight": Vector3(-0.178, 0.156, -0.24), "low": [Vector3(-0.06, 0.0, 0.02), Vector3(8, 40, 20)], "push": [0.06, 5.0],
		"idle": "Idle", "fire": "Fire", "out": "get_out", "away": "put_away", "spas12_reload1": "reload01", "spas12_reload2": "reload02", "spas12_reload3": "reload03"},
	"staff": {"weapon": "staff", "hands": "staff", "turn": 0.0, "hip": Vector3(-0.07, -0.12, 0.06), "sight": Vector3(0.17, 0.07, 0.05), "low": [Vector3(-0.02, -0.01, 0.04), Vector3(7, 17, 8)], "push": [0.05, 2.0],
		"idle": "Idle", "fire": "fire_quick", "out": "get_out", "away": "put_away"},
	"zat": {"weapon": "zat", "hands": "pistol", "turn": PI, "hip": Vector3(0.0, -0.215, -0.06), "sight": Vector3(-0.078, 0.3, -0.06), "low": [Vector3(-0.02, -0.0, 0.0), Vector3(12, 14, 8)], "push": [0.012, 1.6],
		"idle": "idle_n", "fire": "fire_n", "out": "get_out", "away": "put_away_n", "idle_a": "idle_a", "fire_a": "fire_a", "to": "n_to_a", "from": "a_to_n"},
}
var main: Node3D
var who: CharacterBody3D
var kinds := {}                                           # what has been built: {node, players, mouth, looks}
var now := ""
var here := {}
var aimed := 0.0
var low := 0.0
var wall := 0.0
var fall := 0.0
var last := Vector2.INF
var at := Vector3.ZERO                                    # springs: a place and a turn, and how fast they change
var at_v := Vector3.ZERO
var turn := Vector3.ZERO
var turn_v := Vector3.ZERO
var breath := 0.0
var held_aim := false
var was_low := 0.0


func _ready() -> void:
	hide()


func build(kind: String) -> Dictionary:
	if kinds.has(kind):
		return kinds[kind]
	kinds[kind] = {}
	if not WAYS.has(kind):
		return {}
	var w: Dictionary = WAYS[kind]
	var hands: Node3D = main.for_own_eyes("hands_" + w["hands"])
	var weapon: Node3D = main.copy_of("zat") if kind == "zat" else main.for_own_eyes(w["weapon"])
	if hands == null or weapon == null:
		return {}
	var node := Node3D.new()
	add_child(node)
	var body := Node3D.new()
	node.add_child(body)
	body.rotation.y = w["turn"]
	body.add_child(hands)
	hands.position += w.get("held", Vector3.ZERO)
	var players := []
	if kind == "zat":
		var s: Skeleton3D = hands.find_children("*", "Skeleton3D", true, false)[0]
		var hold := BoneAttachment3D.new()
		s.add_child(hold)
		hold.bone_name = "StandardHumanRArm1Palm"
		hold.add_child(weapon)
		weapon.transform = main.zat_grip
	else:
		body.add_child(weapon)
	for part in [hands] if kind == "zat" else [hands, weapon]:
		for a in part.find_children("*", "AnimationPlayer", true, false):
			for n in a.get_animation_list():
				if n.to_lower().begins_with("idle"):
					a.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			players.append(a)
	var looks := []
	for m in main.meshes(node):
		m.layers = 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 4.0                             # drawn by another lens than the one that decides what is in sight
		for i in m.mesh.get_surface_count():
			var one := m.get_surface_override_material(i) as ShaderMaterial
			if one:
				one = one.duplicate()
				m.set_surface_override_material(i, one)
				looks.append(one)
	var mouth: Node3D
	for s in weapon.find_children("*", "Skeleton3D", true, false):
		for i in s.get_bone_count():
			if s.get_bone_name(i).to_lower().begins_with("muzzle"):
				mouth = BoneAttachment3D.new()
				s.add_child(mouth)
				mouth.bone_idx = i
	node.hide()
	kinds[kind] = {"node": node, "body": body, "players": players, "mouth": mouth, "looks": looks, "weapon": weapon, "way": w}
	return kinds[kind]


func play(what: String, time := -1.0, blend := 0.07) -> void:
	if here.is_empty():
		return
	var name_: String = here["way"].get(what, "")
	if held_aim and here["way"].has(what + "_a"):
		name_ = here["way"][what + "_a"]
	if name_ == "":
		return
	for a in here["players"]:
		var full: String = main.move_in(a, name_)
		if full:
			a.stop(true)
			a.play(full, blend, a.get_animation(full).length / time if time > 0 else 1.0)


func rest() -> void:                                       # what he does when nothing else goes on
	if here.is_empty():
		return
	for a in here["players"]:
		if not a.is_playing():
			var full: String = main.move_in(a, here["way"]["idle_a" if held_aim and here["way"].has("idle_a") else "idle"])
			if full:
				a.play(full, 0.12)


func take(kind: String) -> void:
	if not here.is_empty():
		here["node"].hide()
	now = kind
	here = build(kind)
	if here.is_empty():
		return
	here["node"].show()
	held_aim = false
	for a in here["players"]:
		a.stop()
	play("out", 0.36, 0.0)


func shot(hard: float) -> void:
	if here.is_empty():
		return
	play("fire", -1.0, 0.02)
	var p: Array = here["way"]["push"]
	var soft := lerpf(1.0, 0.55, aimed)
	at_v.z += p[0] * 26.0 * soft * hard
	at_v.y += p[0] * randf_range(2.0, 5.0) * soft
	turn_v.x += deg_to_rad(p[1]) * 24.0 * soft * hard
	turn_v.y += deg_to_rad(p[1]) * randf_range(-6.0, 6.0) * soft
	turn_v.z += deg_to_rad(p[1]) * randf_range(-9.0, 9.0) * soft


func ready_() -> bool:
	return low < 0.35


## The muzzle, where the wide lens of the world would have to put it to be seen before the barrel.
func mouth() -> Vector3:
	var cam: Camera3D = who.camera
	if here.is_empty() or not is_instance_valid(here["mouth"]):
		return cam.global_position - cam.global_basis.z * 0.7 + cam.global_basis * Vector3(0.12, -0.1, 0)
	var p: Vector3 = cam.global_transform.affine_inverse() * here["mouth"].global_position
	var k := lens()
	return cam.global_transform * Vector3(p.x / k, p.y / k, p.z)


## How much larger the narrow lens shows things.
func lens() -> float:
	return tan(deg_to_rad(who.camera.fov) / 2.0) / tan(deg_to_rad(lerpf(HIP, SIGHTS, aimed)) / 2.0)


func spring(delta: float, to_at: Vector3, to_turn: Vector3) -> void:
	var left := minf(delta, 0.1)
	while left > 0:
		var d := minf(left, 0.008)
		left -= d
		at_v += ((to_at - at) * 210.0 - at_v * 21.0) * d
		at += at_v * d
		turn_v += ((to_turn - turn) * 190.0 - turn_v * 19.0) * d
		turn += turn_v * d


func step(delta: float, on: bool, part: float) -> void:
	visible = on and who.arm_now != "none" and not here.is_empty()
	if now != who.arm_now:
		take(who.arm_now)
	if not visible or here.is_empty():
		last = Vector2.INF
		return
	var busy: bool = who.reloading > 0 or who.swapping > 0
	var zoomed: bool = Input.is_action_pressed("zoom") and not busy
	aimed = move_toward(aimed, 1.0 if zoomed else 0.0, delta / 0.2)
	if zoomed != held_aim and here["way"].has("to") and not busy:
		play("to" if zoomed else "from", 0.18)
	held_aim = zoomed
	rest()
	var flat := Vector3(who.velocity.x, 0, who.velocity.z)
	var side := Basis(Vector3.UP, who.yaw).inverse() * flat
	var fast := flat.length() if who.is_on_floor() else 0.0
	low = move_toward(low, 1.0 if fast > 4.6 and side.z < -3.5 and not busy and not who.aiming() and who.asked <= 0 else 0.0, delta / (0.28 if low < was_low else 0.36))
	was_low = low
	var cam: Camera3D = who.camera
	var hit := who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 0.9, 1))
	wall = lerpf(wall, clampf(1.0 - (cam.global_position.distance_to(hit["position"]) - 0.25) / 0.65, 0.0, 1.0) if hit else 0.0, 1.0 - exp(-delta * 9.0))
	var a := smoothstep(0.0, 1.0, aimed)
	var l := smoothstep(0.0, 1.0, low)
	var calm := lerpf(1.0, 0.14, a)
	# it lags behind a turn, leans into a step to the side
	var spin := Vector2(who.pitch, who.yaw)
	var rate := Vector2(spin.x - last.x, angle_difference(last.y, spin.y)) / maxf(delta, 0.004) if last != Vector2.INF else Vector2.ZERO
	last = spin
	rate = rate.limit_length(7.0)
	var to_turn := Vector3(-rate.x * 0.016, -rate.y * 0.02, rate.y * 0.012 - side.x * 0.012) * lerpf(1.0, 0.3, a)
	var to_at := Vector3(rate.y * 0.0045 - side.x * 0.0022, rate.x * 0.0035, side.z * -0.0012) * lerpf(1.0, 0.25, a)
	# steps: down at each foot, from side to side with both
	var much := clampf(fast / 6.0, 0.0, 1.0)
	var swing := lerpf(0.55, 1.0, much) * smoothstep(0.3, 1.2, fast) * calm
	to_at += Vector3(sin(part) * lerpf(0.009, 0.026, l), (absf(sin(part)) - 0.6) * lerpf(0.009, 0.022, l), 0) * swing
	to_turn += Vector3((absf(sin(part)) - 0.6) * lerpf(0.012, 0.05, l), sin(part) * lerpf(0.012, 0.07, l), sin(part) * lerpf(0.014, 0.05, l)) * swing
	# breath, never quite still
	breath += delta * lerpf(1.4, 1.0, a)
	to_at += Vector3(sin(breath * 0.7) * 0.0016, sin(breath) * 0.0024, 0) * lerpf(1.0, 0.25, a)
	to_turn += Vector3(sin(breath + 0.6) * 0.0045, sin(breath * 0.6) * 0.004, 0) * lerpf(1.0, 0.2, a)
	# in the air it floats up, at the landing it sinks
	fall = lerpf(fall, clampf(-who.velocity.y * 0.006, -0.03, 0.045) if not who.is_on_floor() else 0.0, 1.0 - exp(-delta * 12.0))
	to_at.y += fall + who.dip * 0.16
	to_turn.x += who.dip * 0.35
	spring(delta, to_at, to_turn)
	var w: Dictionary = here["way"]
	var s: Vector3 = w["sight"]
	var to: Vector3 = Vector3(s.x if w["turn"] else -s.x, -s.y, s.z) if w["turn"] else Vector3(-s.x, -s.y, s.z)
	var run: Array = w["low"]
	var place: Vector3 = (w["hip"] as Vector3).lerp(to, a) + run[0] * l + at + Vector3(0, -0.03, 0.1) * wall * (1.0 - a * 0.6)
	var bend := Vector3(deg_to_rad(run[1].x), deg_to_rad(run[1].y), deg_to_rad(run[1].z)) * l + turn + Vector3(-0.12, 0.1, 0.05) * wall * (1.0 - a)
	if who.crouched:
		bend.z += 0.05 * (1.0 - a)
		place.y -= 0.008 * (1.0 - a)
	var pivot := Vector3(0.14, -0.1, -0.12).lerp(Vector3(0, 0, -0.25), a)      # it turns about the hand, not about the eye
	var by := Basis.from_euler(bend)
	here["node"].transform = Transform3D(by, pivot + place - by * pivot)
	var k := lens()
	for m in here["looks"]:
		m.set_shader_parameter("own_view", k)
	if now == "zat":
		main.fold(here["weapon"], smoothstep(0.0, 1.0, who.folded))
