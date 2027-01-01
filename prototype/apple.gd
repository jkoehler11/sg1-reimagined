extends Node3D
## The apple O'Neill eats while Daniel explains the tablet (talks.gd, VISIONS). The recording has his bites and his full mouth; the original has no clip
## for it, so the right arm is put where it belongs after everything else has moved: before his chest with the apple in the hand, and at a bite to the mouth,
## held as a hand brings something to its own mouth. He opens his mouth for it, tears the piece off and chews.
## When he bites is listened off the recordings (BITES): talks.gd says which line begins, and the hand is up in time, also for a bite that opens the next line.

const R := 0.038
const MOUTH := Vector3(0.008, 0.005, -0.136)                # the apple at his teeth, from the bone of the head
const LIFT := 0.5                                         # so long before a bite the hand sets off
# line: [from, to] of each crunch in it, in seconds
const BITES := {
	"m02int_01_a_oneill": [[0.0, 1.4]],
	"m02int_01_i_oneill": [[0.0, 1.35]],
	"m02int_03_o_oneill": [[0.85, 1.9]],
	"m02int_03_r_oneill": [[6.75, 7.8]],
}
const TEETH := [Vector3(0.0, 0.10, -1.28), Vector3(0.36, -0.2, -1.22), Vector3(-0.34, -0.14, -1.25), Vector3(0.05, -0.5, -1.18)]
const SKIN := """shader_type spatial;
uniform float bitten = 0.0;
varying vec3 at;
varying float flesh;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { at = VERTEX / 0.038; flesh = COLOR.r; }
void fragment() {
	float a = atan(at.z, at.x);
	float streaks = n(vec2(a * 14.0, at.y * 1.6)) * 0.6 + n(vec2(a * 37.0, at.y * 3.0)) * 0.4;
	vec3 red = mix(vec3(0.30, 0.012, 0.012), vec3(0.56, 0.06, 0.025), streaks);
	vec3 c = mix(red, vec3(0.55, 0.42, 0.08), smoothstep(0.45, 0.9, streaks * 0.6 + 0.55 * smoothstep(0.2, 1.0, abs(at.y))) * 0.8);
	c = mix(c, vec3(0.45, 0.38, 0.2), step(0.93, n(at.xz * 26.0 + at.y * 31.0)) * 0.25);
	float in_ = smoothstep(0.35, 0.6, flesh);
	ALBEDO = mix(c, vec3(0.80, 0.70, 0.46) * (0.88 + 0.16 * n(at.xy * 18.0)), in_);
	ALBEDO *= 0.42;                                            // lamps for people are strong
	ROUGHNESS = mix(0.3, 0.6, in_);
	SPECULAR = 0.35;
}"""
var main: Node3D
var who: Node3D
var stages := []                                           # the apple whole, and after each bite
var bitten := 0
var up := 0.0                                              # 0 in the hand before his chest, 1 at the mouth
var wants := 0.0
var clock := 0.0
var plans := []                                            # [when, what]
var shut := false                                          # the teeth are in it
var shut_at := 0.0
var away := 0.0                                            # how far the apple is torn off the bite
var chews := 0.0                                           # seconds he still chews
var gape := 0.0
var said := false


func _ready() -> void:
	process_priority = 500                                   # after the body has done all of its own
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = SKIN
	for n in TEETH.size() + 1:
		var m := MeshInstance3D.new()
		m.mesh = form(n)
		m.material_override = look
		m.layers = 2
		m.visible = n == 0
		add_child(m)
		stages.append(m)
		var stem := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0016
		c.bottom_radius = 0.0012
		c.height = 0.02
		var brown := StandardMaterial3D.new()
		brown.albedo_color = Color(0.12, 0.07, 0.03)
		c.material = brown
		stem.mesh = c
		stem.layers = 2
		stem.position.y = R * 0.86
		stem.rotation.z = 0.2
		m.add_child(stem)


## A ball with a hollow at each end; where he bit, smaller balls are taken out of it.
func form(bites: int) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 56
	var round_ := 72
	for i in rows + 1:
		var a := PI * i / rows
		for k in round_ + 1:
			var b := TAU * k / round_
			var r := R * (0.60 + 0.44 * pow(sin(a), 0.55)) * (1.0 + 0.02 * cos(b * 5.0) * (1.0 if a > 1.6 else 0.3))
			var v := Vector3(sin(a) * cos(b) * r, cos(a) * r * 1.17 - 0.42 * R * exp(-pow(sin(a) / 0.24, 2.0)) * signf(cos(a)) * 0.9, sin(a) * sin(b) * r)
			var flesh := 0.0
			for bite in TEETH.slice(0, bites):
				var mid: Vector3 = bite * R
				if (v - mid).length() < R * 0.66:                    # pressed in to the far side of that ball
					var way := v.normalized()
					var along := mid.dot(way)
					var in_ := along - sqrt(maxf(along * along - mid.length_squared() + pow(R * 0.66, 2.0), 0.0))
					if in_ > 0.0 and in_ < v.length():
						v = way * in_
						flesh = 1.0
			t.set_color(Color(flesh, 0, 0))
			t.add_vertex(v)
	for i in rows:
		for k in round_:
			var o := i * (round_ + 1) + k
			for x in [o, o + round_ + 1, o + 1, o + 1, o + round_ + 1, o + round_ + 2]:
				t.add_index(x)
	t.generate_normals()
	return t.commit()


## A line begins: `long` seconds of it, and then `next`.
func hears(line: String, long: float, next: String) -> void:
	for b in BITES.get(line, []):
		plans.append([clock + b[0] - LIFT, "up"])
		plans.append([clock + b[0] + 0.1, "bite"])
		plans.append([clock + b[1], "down"])
	if BITES.has(next) and BITES[next][0][0] < LIFT:
		plans.append([clock + long + 0.15 + BITES[next][0][0] - LIFT, "up"])      # 0.15 is the pause between two lines
	plans.sort_custom(func(a, b): return a[0] < b[0])


func _process(delta: float) -> void:
	if not is_instance_valid(who) or not who.visible or who.doll:
		hide()
		return
	show()
	clock += delta
	while plans and plans[0][0] <= clock:
		match plans.pop_front()[1]:
			"up":
				wants = 1.0
				shut = false
			"down":
				wants = 0.0
				shut = false
				chews = 2.6
			"bite":
				shut = true
				shut_at = clock
				bitten = mini(bitten + 1, stages.size() - 1)
				for n in stages.size():
					stages[n].visible = n == bitten
				if OS.has_environment("SG1_TEST"):
					print("piece bite %d, the hand is up by %.2f" % [bitten, up])
	who.arms_of()
	up = move_toward(up, wants, delta / (LIFT * 0.9))
	var much := smoothstep(0.0, 1.0, up)
	var s: Skeleton3D = who.skeleton
	var body := who.global_basis.orthonormalized()
	var head: Transform3D = s.global_transform * s.get_bone_global_pose(who.parts["bip01 head"])
	var low: Vector3 = who.global_position + body * Vector3(0.21, 1.13, -0.30) + Vector3.UP * 0.004 * sin(Time.get_ticks_msec() * 0.0016)
	var mouth: Vector3 = head.origin + body * MOUTH
	var at := low.lerp(mouth, much) + body * Vector3(0.05, -0.02, -0.08) * sin(much * PI)
	at += body * Vector3(0.0, -0.035, -0.045) * away                 # torn off the apple, a piece stays between the teeth
	# as a hand brings something to its own mouth: the palm to the face and a little from below, the fingers across the front, the thumb up the side
	var fingers := (body * Vector3(-0.45, 0.1, -0.9).lerp(Vector3(-0.75, -0.1, -0.6), much)).normalized()
	var palm := body * Vector3(-0.35, 0.9, 0.25).lerp(Vector3(-0.3, 0.75, 0.6), much)
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	var flat := palm
	var arm: Array = who.arm_bones["r"]
	for n in 4:                                               # a wrist is straight when it lifts something to the mouth: the hand goes where the forearm points
		var wrist := at - fingers * 0.095 - palm * (R + 0.012)
		who.reach("r", wrist, who.global_position + body * Vector3(0.36, 0.6, -0.05).lerp(Vector3(0.62, 1.12, 0.0), much), 1.0, null)      # the elbow goes out and up, or the hand would stand before his face
		if n == 3:
			break
		fingers = (world(s, arm[2]).origin - world(s, arm[1]).origin).normalized()
		palm = (flat - fingers * flat.dot(fingers)).normalized()
	turn_hand(s, fingers, palm)
	curl(s, at, fingers.cross(palm), fingers)
	who.sleeves()                                             # the glove and the sleeve come along
	# the side he bites looks at his mouth when the apple is there
	global_transform = Transform3D((body * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, lerpf(-0.6, 0.3, much) - 0.5 * away)).orthonormalized(), at)
	if OS.has_environment("SG1_TEST") and up >= 1.0 and not said:
		said = true
		var along := (world(s, bone(s, "finger2")).origin + world(s, bone(s, "finger1")).origin) / 2 - world(s, arm[2]).origin
		print("piece wrist bent by %.0f degrees at the bite" % rad_to_deg(along.angle_to(world(s, arm[2]).origin - world(s, arm[1]).origin)))
	if who.face:
		gape = move_toward(gape, (smoothstep(0.45, 0.95, up) if not shut else 0.3) if wants > 0.5 else (0.12 + 0.12 * sin(chews * 11.0) if chews > 0.0 else 0.0), delta * 5.0)
		who.face.gape = gape
	chews = maxf(chews - delta, 0.0)
	away = move_toward(away, 1.0 if shut and clock > shut_at + 0.35 else 0.0, delta * 3.0)


func bone(s: Skeleton3D, name_: String) -> int:
	return who.parts.get("bip01 r " + name_, -1)


func world(s: Skeleton3D, i: int) -> Transform3D:
	return s.global_transform * s.get_bone_global_pose(i)


## The hand as a whole: its fingers this way, its palm that way. Where they are in the bone is asked from the fingers' own bones.
func turn_hand(s: Skeleton3D, fingers: Vector3, palm: Vector3) -> void:
	var h := bone(s, "hand")
	var a := world(s, bone(s, "finger1"))
	var thumb := world(s, bone(s, "finger0"))
	var now := world(s, h)
	var along := (a.origin - now.origin).normalized()
	var aside := thumb.origin - now.origin
	aside = (aside - along * aside.dot(along)).normalized()    # to the thumb
	var in_ := aside.cross(along).normalized()                 # out of the palm of a right hand
	var is_ := Basis(aside, along, in_)
	var want := Basis(fingers.cross(palm).normalized(), fingers, palm)
	turn_bone(s, h, want.orthonormalized() * is_.orthonormalized().inverse())


func turn_bone(s: Skeleton3D, i: int, by: Basis) -> void:
	var into := s.global_basis.orthonormalized()
	who.set_global(i, into.inverse() * by * into * s.get_bone_global_pose(i).basis.orthonormalized())


## The fingers lie round the apple as fingers bend, about the row of their knuckles.
func curl(s: Skeleton3D, at: Vector3, aside: Vector3, fingers: Vector3) -> void:
	var wrist := world(s, bone(s, "hand")).origin
	for f in ["finger1", "finger2", "finger0"]:              # these hands have a thumb, a forefinger and the other three in one
		for part in ["", "1"]:
			var i := bone(s, f + part)
			if i < 0:
				continue
			var kids := s.get_bone_children(i)
			var here := world(s, i)
			var end: Vector3 = world(s, kids[0]).origin if kids else here * (s.get_bone_pose_position(i) * 0.85)
			var goes := end - here.origin
			var long := maxf(goes.length(), 0.02)
			var about := aside
			if f == "finger0":                                     # the thumb lies up the side that is nearest to it
				if part == "1":
					var tip := at + (aside * 0.75 - fingers * 0.5).normalized() * (R + 0.008)
					turn_bone(s, i, Basis(Quaternion(goes.normalized(), (tip - here.origin).normalized())))
				continue
			var mid := at - about * (at - here.origin).dot(about)  # of the ring that this finger lies on
			var thick := sqrt(maxf(pow(R + 0.009, 2.0) - at.distance_squared_to(mid), 0.0002))
			var to := mid - here.origin
			var far := maxf(to.length(), 0.001)
			var open := acos(clampf((far * far + long * long - thick * thick) / (2.0 * far * long), -1.0, 1.0))
			var one := Basis(about, open) * to / far
			var other := Basis(about, -open) * to / far
			var way := one if (here.origin + one * long).distance_to(wrist) > (here.origin + other * long).distance_to(wrist) else other      # a finger goes on, away from the wrist
			turn_bone(s, i, Basis(Quaternion(goes.normalized(), way)))
