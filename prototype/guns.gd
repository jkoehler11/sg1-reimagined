extends Node3D
## The guns of the vehicles: two machine guns at the back of the Humvee, one on each side, and the staff cannon at the front of the Semekhtet. As in the
## original the team mans them while O'Neill drives; while he holds the trigger they follow his eyes instead. Hangs on a vehicle (car.gd).
## The original's Humvee has only bones where its machine guns are. Here the M60 of the turrets stands there, without its tripod; riders.gd holds on to its handles.

const GUNS := {
	"Hummvee": {"bones": [["Gunner_L_Gun", 180.0], ["Gunner_R_Gun", 180.0]], "wide": 100.0, "inside": 10.0, "idle": 45.0, "every": 0.1, "reach": 90.0, "burst": 9},
	"Semektet": {"bones": [["Gun", 0.0]], "wide": 80.0, "every": 0.7, "reach": 120.0, "burst": 2}}
const PIVOT := Vector3(-0.28, 1.19, 0)                     # where the M60 lies on the rail, in its own measure: it points along x
const HANDLES := Vector3(-0.577, 1.30, 0.114)              # the middle of the right one, upright, the other one across from it
const HANDLE := 0.019                                      # half as thick as one
var main: Node3D
var car: Node3D
var form := {}
var guns := []                                             # [bone, how it stands at rest, the way it looks at rest, how far it is turned, how far up, seconds to the next shot, shots left]
var skeleton: Skeleton3D
var seen := []                                             # the foe of each
var look_in := 0.0


func _ready() -> void:
	form = GUNS.get(car.kind, {})
	if form.is_empty():
		return
	for s in car.model.find_children("*", "Skeleton3D", true, false):
		for b in form["bones"]:
			var i: int = s.find_bone(b[0])
			if i >= 0:
				skeleton = s
				guns.append([i, s.get_bone_global_rest(i), deg_to_rad(b[1]), 0.0, 0.0, randf(), form["burst"]])
				seen.append(null)
	if car.kind == "Hummvee":
		for g in guns:
			g.append(weapon())
			g[3] = idle(g)
			turn(g)


## The M60 alone, out of the turret it is a part of.
func weapon() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var whole: Node3D = main.copy_of("m60")
	for m in main.meshes(whole):
		for i in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(i).resource_name.to_lower().contains("m60_s"):
				var shape := ArrayMesh.new()
				var parts: Array = m.mesh.surface_get_arrays(i)
				parts[Mesh.ARRAY_BONES] = null
				parts[Mesh.ARRAY_WEIGHTS] = null
				shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
				out.mesh = shape
				out.set_surface_override_material(0, m.get_active_material(i))
				out.layers = m.layers
	whole.free()
	car.model.add_child(out)
	return out


## On which side of the vehicle it is: -1 left, 1 right.
func side_of(g: Array) -> float:
	return signf(car.model.to_local(skeleton.to_global((g[1] as Transform3D).origin)).z)


## Nobody sits at the far side of a gun: it turns outwards as far as `wide` and only a little over the vehicle itself.
func within(g: Array, side: float) -> float:
	var out := deg_to_rad(form["wide"])
	var in_ := deg_to_rad(form.get("inside", form["wide"]))
	return clampf(side, -out, in_) if side_of(g) < 0 else clampf(side, -in_, out)


func idle(g: Array) -> float:
	return deg_to_rad(form.get("idle", 0.0)) * side_of(g)


## The handles of the gun on this side, as the vehicle's model counts: where the left and the right one are for who stands behind it, and the way they stand up.
func handles(left: bool) -> Array:
	for g in guns:
		if (side_of(g) < 0) == left and g.size() > 7:
			var at: Transform3D = g[7].transform
			return [at * (HANDLES * Vector3(1, 1, -1)), at * HANDLES, at.basis.y.normalized(), at.basis.x.normalized()]
	return []


## Where the shot leaves, and the way the gun points now.
func mouth(g: Array) -> Vector3:
	return skeleton.global_transform * (g[1] as Transform3D).origin + ahead(g) * (0.98 if g.size() > 7 else 0.9) + Vector3.UP * (0.16 if g.size() > 7 else 0.12)


func ahead(g: Array) -> Vector3:
	return car.shown().basis.orthonormalized() * (Basis.from_euler(Vector3(g[4], g[2] + g[3], 0)) * Vector3.FORWARD)


func _physics_process(delta: float) -> void:
	if guns.is_empty() or not car.seat or main.mission.scene_on or main.player.dead > 0:
		return
	var own: bool = Input.is_action_pressed("fire") and not main.player.wants_out
	look_in -= delta
	if look_in <= 0:
		look_in = 0.4
		for i in guns.size():
			seen[i] = foe_of(guns[i])
	var base: Basis = car.global_basis.orthonormalized()
	for i in guns.size():
		var g: Array = guns[i]
		g[5] -= delta
		var at := Vector3.INF
		if own:
			at = aimed()
		elif is_instance_valid(seen[i]) and seen[i].health > 0 and main.squad.any(func(s): return is_instance_valid(s)):
			at = seen[i].global_position + Vector3.UP * 1.0
		if at == Vector3.INF:
			g[3] = move_toward(g[3], idle(g), delta)
			g[4] = move_toward(g[4], 0.0, delta)
			turn(g)
			continue
		var to: Vector3 = base.inverse() * (at - mouth(g))
		var side := angle_difference(g[2], atan2(-to.x, -to.z))
		g[3] = move_toward(g[3], within(g, side), delta * 3.0)
		g[4] = move_toward(g[4], clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.4, 0.9), delta * 3.0)
		turn(g)
		var way := (at - mouth(g)).normalized()
		if g[5] > 0 or ahead(g).angle_to(way) > 0.12:
			continue
		g[5] = form["every"]
		g[6] -= 1
		if g[6] <= 0:
			g[6] = form["burst"]
			if not own:
				g[5] = randf_range(0.7, 1.6)
		var loose := 0.006 if own else 0.02
		fire(mouth(g), (way + Vector3(randfn(0, loose), randfn(0, loose * 0.6), randfn(0, loose))).normalized())


func fire(from: Vector3, way: Vector3) -> void:
	if car.kind == "Semektet":
		main.bolt(main.player, from, way, "cannon")
	else:
		main.bullet(main.player, from, from, way, 30.0, 220.0)
		main.say("M60fire", from, -7.0, randf_range(0.97, 1.03), 0.0, 16.0)


## What O'Neill looks at.
func aimed() -> Vector3:
	var c: Camera3D = main.player.camera
	var from := c.global_position - c.global_basis.z * (c.global_position.distance_to(car.global_position) + 1.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - c.global_basis.z * 300.0, 1 | 4, [car.get_rid(), car.hull.get_rid()]))
	return hit["position"] if hit else from - c.global_basis.z * 300.0


## The nearest one that this gun can turn to and see.
func foe_of(g: Array) -> Node3D:
	var from := mouth(g)
	var best: Node3D = null
	var near: float = form["reach"]
	var base: Basis = car.global_basis.orthonormalized().inverse()
	for who in get_tree().get_nodes_in_group("team1"):
		var to: Vector3 = who.global_position + Vector3.UP - from
		if who.health > 0 and to.length() < near and can_turn(g, base * to) and main.clear(from, who.global_position + Vector3.UP):
			best = who
			near = to.length()
	return best


func turn(g: Array) -> void:
	var by := skeleton.global_basis.orthonormalized()
	var up := Basis(car.global_basis.orthonormalized() * Vector3.UP, g[3])
	var rest: Transform3D = g[1]
	skeleton.set_bone_global_pose(g[0], Transform3D(by.inverse() * up * by * rest.basis, rest.origin))
	if g.size() > 7:
		var way: Vector3 = Basis(Vector3.UP, -PI / 2) * (Basis.from_euler(Vector3(g[4], g[2] + g[3], 0)) * Vector3.FORWARD)      # the model points along x
		var across := way.cross(Vector3.UP).normalized()
		var on := Basis(way, across.cross(way), across)
		g[7].transform = Transform3D(on, car.model.to_local(skeleton.to_global(rest.origin)) + Vector3.UP * 0.04 - on * PIVOT)


func can_turn(g: Array, to: Vector3) -> bool:
	var side := angle_difference(g[2], atan2(-to.x, -to.z))
	return absf(within(g, side) - side) < 0.01
