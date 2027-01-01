extends Node3D
## Who is seen in the Humvee on a drive: Teal'c at the wheel, as O'Neill tells him to when they
## get in (or O'Neill himself without him), O'Neill beside him and the other two at the guns behind, as in the original, whose seats
## are bones of the vehicle. The real ones are hidden and wait (main.gd, ride); these are their likenesses, without a script, sat down by code because the
## original has no clip for it. The Semekhtet is closed all round: nobody could be seen in it. Hangs on a vehicle (car.gd).

const SEATS := [["Driver", ""], ["Passenger", ""], ["Gunner_L", "Gunner_L_Gun"], ["Gunner_R", "Gunner_R_Gun"]]
var main: Node3D
var car: Node3D
var dolls := []                                            # {"doll", "bones", "names", "gun", "side"}


## Sits everybody down who is in the team now. They may have changed their clothes or weapons since the last ride, so they are made anew.
func sit() -> void:
	rise()
	var frame: Array = car.model.find_children("*", "Skeleton3D", true, false)
	if car.kind != "Hummvee" or frame.is_empty():
		return
	var there: Array = [main.player] + main.squad.filter(func(s): return is_instance_valid(s) and s.health > 0)
	for who in there:
		if who != main.player and who.tag == "tealc":
			there.erase(who)
			there.push_front(who)
			break
	for i in mini(there.size(), SEATS.size()):
		var bone: int = frame[0].find_bone(SEATS[i][0])
		if bone >= 0 and there[i].model:
			seat(there[i], frame[0], bone, SEATS[i])


func rise() -> void:
	for d in dolls:
		d["doll"].queue_free()
	dolls.clear()


func seat(who: Node3D, frame: Skeleton3D, bone: int, form: Array) -> void:
	var doll: Node3D = who.model.duplicate(0)
	for a in doll.find_children("*", "AnimationPlayer", true, false):
		a.free()
	for h: Variant in doll.find_children("*", "BoneAttachment3D", true, false):      # their hands are needed; a weapon has some of its own
		if not is_instance_valid(h):
			continue
		if h.bone_name.to_lower().contains("weapon") or h.bone_name.to_lower().contains("hand"):
			h.free()
	car.model.add_child(doll)
	doll.show()
	var s: Skeleton3D = doll.find_children("*", "Skeleton3D", true, false)[0]
	var names := {}
	for b in s.get_bone_count():
		var n := s.get_bone_name(b).to_lower().replace("_", " ")
		names[n] = b
		s.reset_bone_pose(b)
	var d := {"doll": doll, "bones": s, "names": names, "frame": frame, "gun": frame.find_bone(form[1]) if form[1] else -1, "driver": form[0] == "Driver"}
	dolls.append(d)
	var at: Vector3 = in_car(frame, bone)
	var side := signf(at.z)
	var faces := Vector3.RIGHT                                # a vehicle points along x, a person along z
	if d["gun"] >= 0:
		faces = Vector3(-0.9, 0, side * 0.43).normalized()
	doll.basis = Basis(Vector3.UP, atan2(faces.x, faces.z)) * Basis(Vector3.RIGHT, 0.0 if d["gun"] >= 0 else -0.14)
	doll.position = Vector3.ZERO
	var hip := at + (Vector3(-0.06, 0.10, 0) if d["gun"] < 0 else Vector3(0.08, 0.12, 0))
	doll.position = hip - spot(d, "bip01 pelvis")
	var ahead := faces
	var across := Vector3.UP.cross(faces)                      # to his left
	for l in [["l", 1.0], ["r", -1.0]]:
		var foot: Basis = s.get_bone_global_rest(names["bip01 %s foot" % l[0]]).basis
		var to: Vector3 = hip + ahead * (0.66 if d["gun"] < 0 else 0.44) + across * l[1] * 0.14 + Vector3.DOWN * (0.30 if d["gun"] < 0 else 0.10)
		limb(d, "bip01 %s thigh" % l[0], "bip01 %s calf" % l[0], "bip01 %s foot" % l[0], to, Vector3.UP + ahead * 0.3)
		var i: int = names["bip01 %s foot" % l[0]]
		s.set_bone_global_pose(i, Transform3D(foot, s.get_bone_global_pose(i).origin))
	d["faces"] = faces
	d["left"] = side < 0
	d["loose"] = []                                         # what moves while the legs stay
	for n in names:
		if not (n.contains("pelvis") or n.contains("thigh") or n.contains("calf") or n.contains("foot") or n.contains("toe") or n.contains("root")):
			d["loose"].append(names[n])
	if d["driver"]:
		for l in [["l", 1.0], ["r", -1.0]]:
			grip(d, l[0], WHEEL + (WHEEL_UP * sin(HOLDS) + WHEEL_LEFT * l[1] * cos(HOLDS)) * RIM, WHEEL_UP * cos(HOLDS) - WHEEL_LEFT * l[1] * sin(HOLDS), RIM_THICK, Vector3.DOWN + across * l[1] * 0.45)
	elif d["gun"] < 0:
		for l in [["l", 1.0], ["r", -1.0]]:
			lay(d, l[0], l[1], across)
	aim_guns()


## The two behind turn to their guns from the waist and hold both handles. All above the legs begins anew each time, else small turns would add up.
func aim_guns() -> void:
	for d in dolls:
		if d["gun"] < 0:
			continue
		var at: Array = car.guns.handles(d["left"])
		if at.is_empty():
			continue
		for b in d["loose"]:
			d["bones"].reset_bone_pose(b)
		var middle: Vector3 = (at[0] + at[1]) / 2.0
		var to := flat(middle - spot(d, "bip01 spine1"))
		var turn := clampf((d["faces"] as Vector3).signed_angle_to(to, Vector3.UP), -1.5, 1.5)
		for b in ["bip01 spine", "bip01 spine1", "bip01 spine2"]:
			bend(d, b, Basis(Vector3.UP, turn / 3.0))
		to = (d["faces"] as Vector3).rotated(Vector3.UP, turn)
		var left := Vector3.UP.cross(to)
		var gap := flat(middle - (spot(d, "bip01 l upperarm") + spot(d, "bip01 r upperarm")) / 2.0).dot(to) - 0.40
		for b in ["bip01 spine", "bip01 spine1"]:                # as far as the arms are too short or too long
			bend(d, b, Basis(left, clampf(gap * 1.1, -0.18, 0.5)))
		var look := clampf(to.signed_angle_to(flat(at[3]), Vector3.UP), -0.9, 0.9)
		bend(d, "bip01 neck", Basis(Vector3.UP, look * 0.4) * Basis(left, -clampf(gap * 1.1, -0.18, 0.5)))
		bend(d, "bip01 head", Basis(Vector3.UP, look * 0.6))
		for l in [["l", 1.0, 0], ["r", -1.0, 1]]:
			grip(d, l[0], at[l[2]], at[2], car.guns.HANDLE, Vector3.DOWN + left * l[1] * 0.5)


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


# ---- hands

## The steering wheel, which is a part of the vehicle's one shape: its middle, the two ways along it, how large it is and where it is held (above the middle).
const WHEEL := Vector3(1.032, 0.46, -0.617)
const WHEEL_UP := Vector3(0.468, 0.883, 0.035)
const WHEEL_LEFT := Vector3(-0.084, -0.005, -0.996)
const RIM := 0.168
const RIM_THICK := 0.015
const HOLDS := 0.3
const FLESH := 0.011                                       # half as thick as a finger

## How a hand is made, in its own measure: x along the fingers, y towards the index finger, z out of the palm; and how far its palm is from the wrist.
func palm(d: Dictionary, side: String) -> Array:
	var s: Skeleton3D = d["bones"]
	var one := s.get_bone_rest(d["names"]["bip01 %s finger1" % side]).origin
	var two := s.get_bone_rest(d["names"]["bip01 %s finger2" % side]).origin
	var ahead := ((one + two) / 2.0).normalized()
	var across := (one - two - ahead * (one - two).dot(ahead)).normalized()
	return [Basis(ahead, across, ahead.cross(across) * (1.0 if side == "l" else -1.0)), (one + two).length() / 2.0 - 0.022]


## A hand closes around a bar at `at`, with its thumb towards `up`. It comes the way its forearm does, so that the wrist stays straight; where the forearm
## comes from depends on the hand again, which a few rounds settle.
func grip(d: Dictionary, side: String, at: Vector3, up: Vector3, thick: float, out: Vector3) -> void:
	up = up.normalized()
	var made := palm(d, side)
	var wrist := at - (at - spot(d, "bip01 %s upperarm" % side)).normalized() * 0.09
	var on := Basis()
	for i in 5:
		arm(d, side, wrist, out)
		var along := spot(d, "bip01 %s hand" % side) - spot(d, "bip01 %s forearm" % side)
		along = (along - up * along.dot(up)).normalized()
		on = Basis(along, up, along.cross(up) * (1.0 if side == "l" else -1.0))
		wrist = at - on.x * made[1] - on.z * (thick + FLESH)
	arm(d, side, wrist, out)
	lie(d, side, on * made[0].inverse())
	close(d, side, at, up, on, thick)


## A hand that has nothing to do lies on the thigh.
func lay(d: Dictionary, side: String, sign_: float, left: Vector3) -> void:
	var made := palm(d, side)
	var hip := spot(d, "bip01 %s thigh" % side)
	var knee := spot(d, "bip01 %s calf" % side)
	var x := (knee - hip).normalized().rotated(Vector3.UP, -0.25 * sign_)
	var z := (Vector3.DOWN - x * Vector3.DOWN.dot(x)).normalized()
	var at := hip.lerp(knee, 0.74) - z * 0.088
	arm(d, side, at - x * made[1], Vector3.DOWN + left * sign_ * 0.7)
	lie(d, side, Basis(x, z.cross(x) * sign_, z) * made[0].inverse())


func arm(d: Dictionary, side: String, to: Vector3, out: Vector3) -> void:
	limb(d, "bip01 %s upperarm" % side, "bip01 %s forearm" % side, "bip01 %s hand" % side, to, out)


## Turns the hand as it is said, and the sleeve with it: that hangs on two bones of the upper arm and stays behind if nobody takes it along (body.gd, sleeves).
func lie(d: Dictionary, side: String, on: Basis) -> void:
	var s: Skeleton3D = d["bones"]
	var f: int = d["names"]["bip01 %s forearm" % side]
	var h: int = d["names"]["bip01 %s hand" % side]
	s.set_bone_global_pose(h, Transform3D(into(d) * on, s.get_bone_global_pose(h).origin))
	var fore := s.get_bone_global_pose(f)
	var rest := s.get_bone_global_rest(f)
	var along := (s.get_bone_global_pose(h).origin - fore.origin).normalized()
	var still_: Basis = fore.basis.orthonormalized() * rest.basis.orthonormalized().inverse() * s.get_bone_global_rest(h).basis.orthonormalized()
	var by := (s.get_bone_global_pose(h).basis.orthonormalized() * still_.inverse()).get_rotation_quaternion()
	var turned := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(along), by.w), -PI, PI)
	for part in [["foretwist", 0.33], ["foretwist1", 0.66]]:
		var b: int = d["names"].get("bip01 %s %s" % [side, part[0]], -1)
		if b < 0:
			continue
		var goal := fore * (rest.affine_inverse() * s.get_bone_global_rest(b))
		goal.basis = Basis(along, turned * part[1]) * goal.basis
		s.set_bone_global_pose(b, goal)


## Fingers and thumb go around the bar: each joint turns until its far end lies on it (body.gd, close_hand).
func close(d: Dictionary, side: String, middle: Vector3, axis: Vector3, on: Basis, thick: float) -> void:
	var s: Skeleton3D = d["bones"]
	var round_ := signf(axis.dot(on.x.cross(on.z)))
	for f in ["finger1", "finger2", "finger0"]:
		var a := "bip01 %s %s" % [side, f]
		if not d["names"].has(a + "1"):
			continue
		var thumb: bool = f == "finger0"
		for joint in [a, a + "1"]:
			var here := spot(d, joint)
			var end := spot(d, a + "1")
			if joint != a:                                       # the last joint is about as long as the one before it
				end = car.model.to_local(s.to_global(s.get_bone_global_pose(d["names"][joint]) * (s.get_bone_rest(d["names"][joint]).origin * 0.85)))
			var goes := end - here
			var to := middle - here
			to -= axis * to.dot(axis)
			var aside := clampf(goes.dot(axis), -0.3 * goes.length(), 0.3 * goes.length())      # it goes around, not along
			var long := sqrt(maxf(goes.length_squared() - aside * aside, 0.0))
			var part := long * (1.0 if joint == a else 1.5 if thumb else 0.5)
			var far := to.length()
			if part < 0.004 or far < 0.004:
				continue
			var near := thick + (0.006 if thumb else FLESH)
			var open := acos(clampf((far * far + part * part - near * near) / (2.0 * far * part), -1.0, 0.8))
			var want := to.normalized().rotated(axis, (round_ if thumb else -round_) * open)
			bend(d, joint, Basis(Quaternion(goes.normalized(), (want * long + axis * aside).normalized())))


## From the vehicle's directions to those of somebody's bones.
func into(d: Dictionary) -> Basis:
	return d["bones"].global_basis.orthonormalized().inverse() * car.model.global_basis.orthonormalized()


## Turns a bone and all that hangs on it, as the vehicle sees it.
func bend(d: Dictionary, bone: String, by: Basis) -> void:
	var s: Skeleton3D = d["bones"]
	var i: int = d["names"].get(bone, -1)
	if i < 0:
		return
	var way := into(d)
	var now := s.get_bone_global_pose(i)
	s.set_bone_global_pose(i, Transform3D(way * by * way.inverse() * now.basis, now.origin))


func _process(_delta: float) -> void:
	aim_guns()


## Where a bone of the vehicle is, as the vehicle's model counts.
func in_car(frame: Skeleton3D, bone: int) -> Vector3:
	return car.model.to_local(frame.to_global(frame.get_bone_global_rest(bone).origin))


func spot(d: Dictionary, bone: String) -> Vector3:
	return car.model.to_local(d["bones"].to_global(d["bones"].get_bone_global_pose(d["names"][bone]).origin))


## An arm or a leg reaches a place with its end; its middle joint goes the way of `bend`.
func limb(d: Dictionary, upper: String, lower: String, end: String, to: Vector3, bend: Vector3) -> void:
	var from := spot(d, upper)
	var a := from.distance_to(spot(d, lower))
	var b := spot(d, lower).distance_to(spot(d, end))
	var way := to - from
	var far := clampf(way.length(), absf(a - b) + 0.01, (a + b) * 0.995)
	way = way.normalized()
	var out := (bend - way * bend.dot(way)).normalized()
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var joint := from + way * along + out * sqrt(maxf(a * a - along * along, 0.0))
	point(d, upper, lower, joint)
	point(d, lower, end, from + way * far)


func point(d: Dictionary, bone: String, next: String, at: Vector3) -> void:
	var s: Skeleton3D = d["bones"]
	var i: int = d["names"][bone]
	var now := s.get_bone_global_pose(i)
	var is_ := (s.get_bone_global_pose(d["names"][next]).origin - now.origin).normalized()
	var to := (s.to_local(car.model.to_global(at)) - now.origin).normalized()
	s.set_bone_global_pose(i, Transform3D(Basis(Quaternion(is_, to)) * now.basis, now.origin))
