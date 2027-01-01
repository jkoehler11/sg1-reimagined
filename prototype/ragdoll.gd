extends Node3D
## A body that nobody holds up any more: eleven limbs with their weights and joints, which take over from the moves where these leave off.
## The knees give way first, the shot pushes where it struck, and the weapon falls by itself.

# limb: bone, where it ends, radius, weight, limb it hangs on, joint ("cone" with its two angles, or a hinge with the way it bends)
const LIMBS := [
	["hips", "bip01 pelvis", "", 0.12, 13.0, "", []],
	["chest", "bip01 spine1", "bip01 neck", 0.14, 27.0, "hips", ["cone", 28.0, 18.0]],
	["head", "bip01 head", "+", 0.095, 5.0, "chest", ["cone", 38.0, 40.0]],
	["arm_l", "bip01 l upperarm", "bip01 l forearm", 0.05, 2.4, "chest", ["cone", 78.0, 40.0]],
	["arm_r", "bip01 r upperarm", "bip01 r forearm", 0.05, 2.4, "chest", ["cone", 78.0, 40.0]],
	["fore_l", "bip01 l forearm", "bip01 l hand", 0.042, 1.9, "arm_l", ["bend", 1.0, 140.0]],
	["fore_r", "bip01 r forearm", "bip01 r hand", 0.042, 1.9, "arm_r", ["bend", 1.0, 140.0]],
	["thigh_l", "bip01 l thigh", "bip01 l calf", 0.075, 9.0, "hips", ["cone", 58.0, 22.0]],
	["thigh_r", "bip01 r thigh", "bip01 r calf", 0.075, 9.0, "hips", ["cone", 58.0, 22.0]],
	["calf_l", "bip01 l calf", "bip01 l foot", 0.055, 4.2, "thigh_l", ["bend", -1.0, 135.0]],
	["calf_r", "bip01 r calf", "bip01 r foot", 0.055, 4.2, "thigh_r", ["bend", -1.0, 135.0]],
	["foot_l", "bip01 l foot", "bip01 l toe0", 0.04, 1.2, "calf_l", ["cone", 28.0, 12.0]],
	["foot_r", "bip01 r foot", "bip01 r toe0", 0.04, 1.2, "calf_r", ["cone", 28.0, 12.0]],
]
const LAYER := 64
const Limb := preload("res://limb.gd")
const DEAD := 512                                           # only a Zat finds these
const STUNNED := 256                                        # on this layer too as long as shots shall find it
var who: CharacterBody3D
var skeleton: Skeleton3D
var limbs := {}
var age := 0.0
var still := 0.0
var settled := false
var bends := []                                            # for tests: limb above, limb below, the hinge as each sees it
var weapon: RigidBody3D
var held: Node3D                                           # the weapon, where it was held, and how
var hand: Node
var held_as := Transform3D()


## `was`: where each bone was a moment ago, `ago` seconds.
func start(whom: CharacterBody3D, push: Vector3, struck: Vector3, was: Dictionary, ago: float) -> void:
	who = whom
	skeleton = who.skeleton
	who.main.add_child(self)
	var parts: Dictionary = who.parts
	var world := skeleton.global_transform
	var at := func(b: String) -> Vector3: return world * skeleton.get_bone_global_pose(parts[b]).origin
	var rest := func(b: String) -> Vector3: return skeleton.get_bone_global_rest(parts[b]).origin
	var ahead: Vector3 = rest.call("bip01 l toe0") - rest.call("bip01 l foot")      # which way the body faces, in its rest
	ahead.y = 0.0
	ahead = (ahead + (rest.call("bip01 r toe0") - rest.call("bip01 r foot")) * Vector3(1, 0, 1)).normalized()
	for l in LIMBS:
		if not parts.has(l[1]):
			continue
		var bone: int = parts[l[1]]
		var a: Vector3 = at.call(l[1])
		var b := a
		if l[2] == "+":
			b = a + (a - at.call("bip01 neck")).normalized() * 0.13
		elif l[2] == "":
			var side: Vector3 = at.call("bip01 l thigh") - at.call("bip01 r thigh")
			a = a - side * 0.35
			b = a + side * 0.7
		else:
			b = at.call(l[2])
			if l[0].begins_with("fore"):
				b += (b - a).normalized() * 0.09                    # and the hand
			elif l[0].begins_with("foot"):
				b += (b - a).normalized() * 0.05
		var body: RigidBody3D = Limb.new()
		body.whose = who
		body.head = l[0] == "head"
		body.mass = l[4]
		body.collision_layer = LAYER
		body.collision_mask = 1 | LAYER
		body.continuous_cd = true
		body.linear_damp = 0.05
		body.angular_damp = 4.0
		body.can_sleep = true
		var stuff := PhysicsMaterial.new()
		stuff.friction = 0.9
		stuff.bounce = 0.0
		body.physics_material_override = stuff
		var c := CollisionShape3D.new()
		var s := CapsuleShape3D.new()
		s.radius = l[3]
		s.height = maxf(a.distance_to(b) + l[3] * (0.8 if l[0] != "hips" else 2.0), l[3] * 2.02)
		c.shape = s
		body.add_child(c)
		add_child(body)
		var y := (b - a).normalized() if a.distance_to(b) > 0.01 else Vector3.UP
		var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		body.global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2)
		var full := world * skeleton.get_bone_global_pose(bone)
		limbs[l[0]] = {"body": body, "bone": bone, "by": body.global_transform.affine_inverse() * full, "a": a, "b": b, "wide": l[3]}
		body.linear_velocity = who.velocity
		if was.has(bone) and ago > 0.001:                          # as fast as the move had it
			var before: Transform3D = was[bone]
			body.linear_velocity = who.velocity + ((full.origin - before.origin) / ago - who.velocity).limit_length(2.0)
			var turned := (full.basis.orthonormalized() * before.basis.orthonormalized().inverse()).get_rotation_quaternion()
			if turned.get_angle() > 0.001 and turned.get_angle() < 1.0:
				body.angular_velocity = (turned.get_axis() * turned.get_angle() / ago).limit_length(4.0)
	for l in LIMBS:
		if l[5] and limbs.has(l[0]) and limbs.has(l[5]):
			join(l, rest, ahead)
	var all := limbs.keys()                                    # what touches already may go on doing so
	for i in all.size():
		for j in range(i + 1, all.size()):
			var p: Dictionary = limbs[all[i]]
			var q: Dictionary = limbs[all[j]]
			var two := Geometry3D.get_closest_points_between_segments(p["a"], p["b"], q["a"], q["b"])
			if two[0].distance_to(two[1]) < p["wide"] + q["wide"] + 0.03:
				p["body"].add_collision_exception_with(q["body"])
	var nearest := "chest"
	for k in limbs:
		if struck.is_finite() and Geometry3D.get_closest_point_to_segment(struck, limbs[k]["a"], limbs[k]["b"]).distance_to(struck) - limbs[k]["wide"] < \
				Geometry3D.get_closest_point_to_segment(struck, limbs[nearest]["a"], limbs[nearest]["b"]).distance_to(struck) - limbs[nearest]["wide"]:
			nearest = k
	var body: RigidBody3D = limbs[nearest]["body"]
	var limit: float = body.mass * 2.5                         # a hand does not fly off with the push meant for a chest
	body.apply_impulse(push.limit_length(limit), (struck - body.global_position).limit_length(0.25) if struck.is_finite() else Vector3.UP * 0.12)
	if push.length() > limit:
		limbs["chest"]["body"].apply_central_impulse(push - push.limit_length(limit))
	for m in who.main.meshes(who.model):
		m.extra_cull_margin = 12.0
	let_go()


func join(l: Array, rest: Callable, ahead: Vector3) -> void:
	var up: Dictionary = limbs[l[5]]
	var down: Dictionary = limbs[l[0]]
	var how: Array = l[6]
	var joint: Joint3D
	var place := (skeleton.global_transform * skeleton.get_bone_global_pose(down["bone"])).origin
	if how[0] == "cone":
		joint = ConeTwistJoint3D.new()
		joint.swing_span = deg_to_rad(how[1])
		joint.twist_span = deg_to_rad(how[2])
		add_child(joint)
		var x: Vector3 = (down["b"] - down["a"]).normalized()
		var y := x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT).normalized()
		joint.global_transform = Transform3D(Basis(x, y, x.cross(y)), place)
	else:
		# the way it bends, from the rest: arms to the front, knees to the back
		var bone: int = down["bone"]
		var over := skeleton.get_bone_parent(bone)
		var from: Vector3 = rest.call(l[1]) - skeleton.get_bone_global_rest(over).origin
		var axis := from.normalized().cross(ahead * how[1]).normalized()
		var now := skeleton.global_basis.orthonormalized() * skeleton.get_bone_global_pose(over).basis.orthonormalized() * skeleton.get_bone_global_rest(over).basis.orthonormalized().inverse()
		axis = (now * axis).normalized()
		var upper: Vector3 = (up["b"] - up["a"]).normalized()
		var lower: Vector3 = (down["b"] - down["a"]).normalized()
		axis = (axis - upper * axis.dot(upper)).normalized()
		var fold := upper.cross(lower)                        # bent already, a joint shows by itself which way it goes
		if fold.length() > 0.2 and (fold.normalized().dot(axis) > -0.3 or how[1] > 0.0):
			axis = fold.normalized()
		var bent := upper.signed_angle_to(lower, axis)
		joint = HingeJoint3D.new()
		add_child(joint)
		var x := upper.cross(axis).normalized()
		joint.global_transform = Transform3D(Basis(x, axis.cross(x), axis), place)
		joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		var least := minf(deg_to_rad(3.0) - bent, 0.0)
		var most := maxf(deg_to_rad(how[2]) - bent, 0.0)
		joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -most)       # the engine counts the other way round
		joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, -least)
		bends.append([l[0], up["body"], down["body"], up["body"].global_basis.inverse() * axis])
	joint.node_a = joint.get_path_to(up["body"])
	joint.node_b = joint.get_path_to(down["body"])


## The weapon slips out of the hand.
func let_go() -> void:
	var gun: Node3D = who.gun if who.get("gun") else who.get("weapon")
	if gun == null or not is_instance_valid(gun) or not gun.is_inside_tree():
		return
	held = gun
	hand = gun.get_parent()
	held_as = gun.transform
	weapon = RigidBody3D.new()
	weapon.mass = 3.5
	weapon.collision_layer = LAYER * 2
	weapon.collision_mask = 1
	weapon.continuous_cd = true
	weapon.angular_damp = 1.0
	var first := true
	var box := AABB()
	var frame := gun.global_transform.orthonormalized()
	for m in who.main.meshes(gun):
		var one: AABB = frame.affine_inverse() * m.global_transform * m.mesh.get_aabb()
		box = one if first else box.merge(one)
		first = false
	add_child(weapon)
	weapon.global_transform = Transform3D(frame.basis, frame * box.get_center())
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = (box.size * 0.85).max(Vector3.ONE * 0.03)
	c.shape = s
	weapon.add_child(c)
	gun.reparent(weapon)
	var near: RigidBody3D = limbs["fore_r"]["body"] if limbs.has("fore_r") else limbs["chest"]["body"]
	weapon.linear_velocity = near.linear_velocity * 0.7
	weapon.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))


func _physics_process(delta: float) -> void:
	if settled:
		return
	age += delta
	var chest: RigidBody3D = limbs["chest"]["body"]
	if age < 0.45:                                             # the legs still carry a part, less and less: a body crumples, it does not topple like a board
		chest.apply_central_force(Vector3.UP * 80.0 * 9.5 * 0.55 * (1.0 - age / 0.45))
	for k in limbs:
		limbs[k]["body"].angular_damp = lerpf(4.0, 1.2, clampf(age / 0.8, 0.0, 1.0)) if age < 2.5 else 5.0
	var fast := 0.0
	for k in limbs:
		fast = maxf(fast, limbs[k]["body"].linear_velocity.length())
	still = still + delta if fast < 0.12 else 0.0
	if age > 1.5 and still > 0.5 or age > 9.0:
		settled = true
		for k in limbs:
			limbs[k]["body"].freeze = true
		if weapon:
			weapon.freeze = true


func _process(_delta: float) -> void:
	if not is_instance_valid(skeleton):
		return
	var back := skeleton.global_transform.affine_inverse()
	for l in LIMBS:
		if limbs.has(l[0]):
			var one: Dictionary = limbs[l[0]]
			var to: Transform3D = back * one["body"].global_transform * one["by"]
			if l[0] == "hips":
				root(one["bone"], to)
			skeleton.set_bone_global_pose(one["bone"], to)
	who.sleeves()


## In many figures some points of the waist hang on the root, which would stay standing and pull them out into long spikes: it goes with the hips.
func root(hips: int, to: Transform3D) -> void:
	var b := skeleton.get_bone_parent(hips)
	if b >= 0:
		skeleton.set_bone_global_pose(b, to * skeleton.get_bone_global_rest(hips).affine_inverse() * skeleton.get_bone_global_rest(b))


## Whoever lies stunned can still be shot at.
func open_to_shots(yes: bool) -> void:
	for k in limbs:
		var b: RigidBody3D = limbs[k]["body"]
		b.collision_layer = LAYER | (STUNNED if yes else DEAD if who.dead > 0 else 0)


## The current of a Zat goes through the muscles.
func jerk(strength: float) -> void:
	if settled:
		return
	for k in limbs:
		var b: RigidBody3D = limbs[k]["body"]
		if k != "hips" and k != "chest":
			b.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * b.mass * 0.05 * strength)
			b.apply_central_impulse(Vector3(randf_range(-1, 1), randf_range(-0.2, 1), randf_range(-1, 1)) * b.mass * 0.45 * strength)


## Pushed once more, where it lies.
func shove(push: Vector3) -> void:
	settled = false
	age = minf(age, 1.0)
	still = 0.0
	for k in limbs:
		limbs[k]["body"].freeze = false
	if weapon:
		weapon.freeze = false
	limbs["chest"]["body"].apply_central_impulse(push)


func middle() -> Vector3:
	return limbs["hips"]["body"].global_position


## Gives the weapon back, for somebody who gets up again.
func finish() -> void:
	if held and is_instance_valid(held) and is_instance_valid(hand):
		held.reparent(hand)
		held.transform = held_as
	queue_free()


## For tests: how far each knee and elbow is bent, in degrees; less than nothing is broken.
func bent() -> Dictionary:
	var out := {}
	for b in bends:
		out[b[0]] = snappedf(rad_to_deg(b[1].global_basis.y.signed_angle_to(b[2].global_basis.y, b[1].global_basis * b[3])), 1.0)
	return out
