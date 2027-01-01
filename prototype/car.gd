extends CharacterBody3D
## The Humvee and the Jaffa's Semekhtet. They drive simply: speed, steering and the slope of the ground, not wheels and springs as in the original.

var footing := Vector3.ZERO
var main: Node3D
var model: Node3D
var seat := false
var speed := 0.0
var lean_ := Basis.IDENTITY
var lean_was := Basis.IDENTITY
var was_at := Transform3D()                              # where it was one step of the physics ago, to be drawn smoothly between the two
var high := 0.0                                          # how high the model sits in it
var enter_event := ""
var exit_event := ""
const TOP := 17.0
var kind := "Hummvee"
var long := 4.6
var broad := 2.1
var hull := AnimatableBody3D.new()
var guns := Node3D.new()                                 # those it has, and who aims them
var riders := Node3D.new()                               # who is seen in it
var bones: Skeleton3D
var wheels := []                                         # [bone, how it stands at rest, whether it steers, where it is, how far it is up]
var rolled := 0.0
var steered := 0.0
var turning := 0.0
const WHEEL := 0.6
const ENGINES := {"Hummvee": {"on": "hummer_enter_ignition", "off": "hummer_exit", "shift": "hummer_gearchange", "loops": ["hummer_drive1", "hummer_drive2", "hummer_drive3", "hummer_drive4"], "up_to": [4.0, 8.5, 13.0, 17.5]},
	"Semektet": {"on": "semektet_start", "off": "semektet_off", "shift": "", "loops": ["semektet_loop1", "semektet_loop2"], "up_to": [7.0, 17.5]}}
var engine := []                                         # one loop for each gear, of which one is heard
var runs := false
var warm := 0.0
var told := 0
var gear := 0
var revs := 0.0


func _ready() -> void:
	collision_layer = 0                                     # what others meet is the hull, in its real shape
	collision_mask = 1 | 8 | 64 | main.HOLDS_CARS
	floor_max_angle = deg_to_rad(55)
	floor_snap_length = 0.8
	var box: AABB = main.bounds(model)
	long = clampf(box.size.x, 3.0, 9.0)
	broad = clampf(box.size.z, 1.8, 3.6)
	print("car %s is %s" % [kind, box.size.snapped(Vector3.ONE * 0.1)])
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = broad * 0.46
	s.height = maxf(long, s.radius * 2.0 + 0.1)
	c.shape = s
	c.rotation.x = PI / 2
	c.position.y = s.radius + 0.3
	add_child(c)
	add_child(model)
	model.rotation.y = PI / 2                               # a vehicle points along another axis than people
	model.position.y = 0.27 - box.position.y                # the shape it slides on begins 0.3 m up; tyres sink in a little
	high = model.position.y
	was_at = global_transform
	hull.sync_to_physics = false
	hull.collision_layer = 1
	hull.collision_mask = 0
	add_child(hull)
	add_collision_exception_with(hull)
	var points := PackedVector3Array()
	hull.set_meta("stuff", "metal")
	for m in main.meshes(model):
		points.append_array(main.faces(m, main.under(m, self)))
	for c_ in pieces(points):
		hull.add_child(c_)
	add_to_group("cars")
	guns.set_script(load("res://guns.gd"))
	guns.main = main
	guns.car = self
	add_child(guns)
	riders.set_script(load("res://riders.gd"))
	riders.main = main
	riders.car = self
	add_child(riders)
	for n in ENGINES[kind]["loops"] if ENGINES.has(kind) else []:
		engine.append(looped(n))
	for s_ in model.find_children("*", "Skeleton3D", true, false):
		for i in s_.get_bone_count():
			if s_.get_bone_name(i).to_lower().begins_with("wheel"):
				bones = s_
				wheels.append([i, s_.get_bone_global_rest(i), s_.get_bone_name(i).to_lower().contains("_f"), 0.0])


## The shape that others meet, as solid blocks cut from the model: 8 along it, 3 across. The triangles themselves would be a hollow skin of 90000: who
## stood in it or was pushed against it cost up to a quarter of a second in every step of the physics.
func pieces(points: PackedVector3Array) -> Array:
	var box := AABB(points[0], Vector3.ZERO)
	for q in points:
		box = box.expand(q)
	var many := Vector2i(3, 8)
	var cell := Vector2(box.size.x / many.x, box.size.z / many.y)
	var heaps := {}
	for i in range(0, points.size(), 3):
		var a := Vector2i(many)
		var b := Vector2i.ZERO
		for k in 3:
			var at := Vector2i(clampi(int((points[i + k].x - box.position.x) / cell.x), 0, many.x - 1), clampi(int((points[i + k].z - box.position.z) / cell.y), 0, many.y - 1))
			a = a.min(at)
			b = b.max(at)
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				var part := PackedVector3Array([points[i], points[i + 1], points[i + 2]])
				if a != b:                                           # a long one is cut, so that every block has its share
					for w in [Plane(Vector3.LEFT, -(box.position.x + x * cell.x)), Plane(Vector3.RIGHT, box.position.x + (x + 1) * cell.x), Plane(Vector3.FORWARD, -(box.position.z + z * cell.y)), Plane(Vector3.BACK, box.position.z + (z + 1) * cell.y)]:
						part = Geometry3D.clip_polygon(part, w) if part.size() > 2 else PackedVector3Array()
				var heap: Dictionary = heaps.get_or_add(Vector2i(x, z), {})
				for q in part:
					heap[q.snappedf(0.04)] = true                     # neighbours fall together: a hull needs only the outermost
	var out := []
	for heap in heaps.values():
		if heap.size() < 4:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array(heap.keys())
		var c := CollisionShape3D.new()
		c.shape = shape
		out.append(c)
	return out


## Whether somebody who stood there would stand in it.
func covers(at: Vector3) -> bool:
	var q := global_transform.affine_inverse() * at
	return absf(q.x) < broad / 2 + 0.45 and absf(q.z) < long / 2 + 0.45 and q.y > -1.5 and q.y < 3.0


func looped(name_: String) -> AudioStreamPlayer3D:
	var out := AudioStreamPlayer3D.new()
	var s: AudioStreamWAV = main.sound_named(name_)
	if s:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		out.stream = s
	out.bus = "Effects"
	out.unit_size = 9.0
	out.volume_db = -80.0
	out.max_db = 0.0
	out.set_meta("level", main.evened(name_))
	add_child(out)
	return out


## The engine: started, revving with speed and gas, through its gears, and switched off. The recordings and the order are the original's.
func hum(delta: float, gas: float) -> void:
	if engine.is_empty():
		return
	var e: Dictionary = ENGINES[kind]
	if seat != runs:
		runs = seat
		warm = 0.0
		gear = 0
		main.say(e["on"] if seat else e["off"], global_position, -9.0, 1.0, 0.0, 9.0)
	warm = move_toward(warm, 1.0 if runs else 0.0, delta / (1.3 if runs else 0.35))
	var fast := absf(speed)
	var was_ := gear
	while gear < engine.size() - 1 and fast > e["up_to"][gear]:
		gear += 1
	while gear > 0 and fast < e["up_to"][gear - 1] * 0.8:
		gear -= 1
	if gear > was_ and e["shift"]:
		main.say(e["shift"], global_position, -14.0, 1.0, 0.0, 9.0)
		revs *= 0.6
	var low: float = e["up_to"][gear - 1] if gear else 0.0
	revs = lerpf(revs, clampf((fast - low) / (e["up_to"][gear] - low), 0.0, 1.0) * 0.75 + absf(gas) * 0.25, 1.0 - exp(-delta * 5.0))
	for i in engine.size():
		var p: AudioStreamPlayer3D = engine[i]
		var to: float = (smoothstep(0.35, 1.0, warm) if i == gear else 0.0) * (0.55 + 0.45 * revs)
		var now := lerpf(db_to_linear(p.volume_db - p.get_meta("level") + 11.0), to, 1.0 - exp(-delta * 9.0))
		p.volume_db = linear_to_db(maxf(now, 0.0001)) + p.get_meta("level") - 11.0
		p.pitch_scale = 0.82 + revs * 0.42
		if now > 0.002 and not p.playing:
			p.play(randf() * p.stream.get_length() if p.stream else 0.0)
		elif now <= 0.002 and p.playing:
			p.stop()


## Where it is seen: between the last two steps of the physics, which are fewer than the pictures or fall unevenly among them.
func shown() -> Transform3D:
	if was_at.origin.distance_to(global_position) > 1.5:
		was_at = global_transform
	return was_at.interpolate_with(global_transform, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))


## The wheels roll as far as the ground goes by, steer in front, and each goes up and down with the ground under it.
func _process(delta: float) -> void:
	var part := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	model.global_transform = shown() * Transform3D(lean_was.slerp(lean_, part) * Basis(Vector3.UP, PI / 2), Vector3(0, high, 0))
	if wheels.is_empty():
		return
	var real := (-global_basis.z).dot(get_real_velocity()) if absf(speed) > 0.05 else 0.0
	rolled = fposmod(rolled + real * delta / WHEEL, TAU)
	steered = lerpf(steered, turning * 0.5, 1.0 - exp(-delta * 9.0))
	var space := get_world_3d().direct_space_state
	var over := bones.global_transform
	for w in wheels:
		var rest: Transform3D = w[1]
		var middle: Vector3 = over * rest.origin
		var up := global_basis.y
		var ask := PhysicsRayQueryParameters3D.create(middle + up * 0.6, middle - up * (WHEEL + 0.3), 1)
		ask.exclude = [get_rid(), hull.get_rid()]
		var hit := space.intersect_ray(ask)
		var high: float = clampf(WHEEL - (middle - hit["position"]).dot(up), -0.16, 0.2) if hit else -0.16
		w[3] = lerpf(w[3], high, 1.0 - exp(-delta * 14.0))
		var turn := Basis(Vector3.UP, steered if w[2] else 0.0) * Basis(Vector3.BACK, -rolled)      # the model points along x
		bones.set_bone_global_pose(w[0], Transform3D(turn * rest.basis, rest.origin + Vector3.UP * w[3]))


func enter() -> void:
	seat = true
	hull.collision_layer = 0
	riders.sit()
	main.mission.fire(enter_event)


func leave() -> void:
	seat = false
	speed = 0.0
	hull.collision_layer = 1
	riders.rise()
	main.mission.fire(exit_event)


## Where somebody can stand after getting out: beside the driver's door if there is room for a person, else anywhere round the vehicle.
func way_out() -> Vector3:
	var space := get_world_3d().direct_space_state
	var person := CapsuleShape3D.new()
	person.radius = 0.36
	person.height = 1.7
	var turned := Basis(Vector3.UP, global_rotation.y)
	var tries := []
	for off in [0.55, 0.9, 1.4, 2.0]:
		for along in [-0.3, 0.6, -1.4, 1.6]:
			for side in [-1.0, 1.0]:
				tries.append(Vector3(side * (broad / 2 + off), 0, along))
		for side in [1.0, -1.0]:
			for across in [0.0, -1.0, 1.0]:
				tries.append(Vector3(across, 0, side * (long / 2 + off)))
	var middle := global_position + Vector3.UP * 1.5
	for t in tries:
		var at: Vector3 = global_position + turned * t
		var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.5, 1)
		down.exclude = [hull.get_rid()]
		var floor_ := space.intersect_ray(down)
		if not floor_ or floor_["normal"].y < 0.72 or floor_["position"].y > global_position.y + 1.3:      # not onto the roof of something
			continue
		at = floor_["position"]
		var between := PhysicsRayQueryParameters3D.create(middle, at + Vector3.UP * 1.1, 1 | 8)      # not through a wall
		between.exclude = [hull.get_rid(), get_rid()]
		if space.intersect_ray(between):
			continue
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.shape = person
		ask.collision_mask = 1 | 8
		ask.exclude = [get_rid()]
		ask.transform.origin = at + Vector3.UP * (0.85 + 0.2)
		if space.intersect_shape(ask, 1).is_empty():
			return at + Vector3.UP * 0.1
	return main.free_place(global_position)


func _physics_process(delta: float) -> void:
	was_at = global_transform
	lean_was = lean_
	velocity.y -= 9.5 * delta
	var gas := 0.0
	var steer := 0.0
	if seat and not main.mission.scene_on:
		gas = Input.get_axis("back", "forward")
		steer = Input.get_axis("right", "left")
	if seat and main.player.wants_out:                       # brakes first
		gas = 0.0
		speed = move_toward(speed, 0.0, delta * 18.0)
	turning = steer
	hum(delta, gas)
	var want := gas * (TOP if gas > 0 else TOP * 0.4)
	speed = move_toward(speed, want, delta * (7.0 if absf(want) > absf(speed) else 11.0 if gas * speed < 0 else 4.0))
	if Input.is_action_pressed("jump") and seat:
		speed = move_toward(speed, 0.0, delta * 20.0)
		if absf(speed) > 7.0 and kind == "Hummvee" and Input.is_action_just_pressed("jump"):
			main.say("hummer_break", global_position, -13.0, 1.0, 1.4, 9.0)
	rotation.y += steer * delta * clampf(speed / 5.0, -1.0, 1.0) * 1.25
	var ahead := -global_basis.z
	velocity.x = ahead.x * speed
	velocity.z = ahead.z * speed
	move_and_slide()
	for i in get_slide_collision_count() if seat else 0:
		var met := get_slide_collision(i).get_collider() as CollisionObject3D
		if met and met.collision_layer == 64 and Time.get_ticks_msec() > told:
			told = Time.get_ticks_msec() + 12000
			main.note("Too low to drive in. Get out with E / Y and go on foot.", 5.0)
	if is_on_floor():
		footing = global_position
	elif footing != Vector3.ZERO and not main.ground_under(global_position):
		global_position = footing + Vector3.UP * 0.5
		velocity = Vector3.ZERO
		speed = 0.0
	var most := maxf(Vector2(get_real_velocity().x, get_real_velocity().z).length() + 1.5, 1.5)
	if speed > most:                                         # a wall stops it, but one bump in the ground does not brake it at once
		speed = most if is_on_wall() else lerpf(speed, most, 1.0 - exp(-delta * 7.0))
	if is_on_floor():
		var up := (global_basis.inverse() * get_floor_normal()).normalized()
		var tilt := Basis(Quaternion(Vector3.UP, up))
		lean_ = lean_.slerp(tilt, 1.0 - exp(-delta * 8.0)).orthonormalized()
	if seat and absf(speed) > 6.0:
		for who in get_tree().get_nodes_in_group("team1"):
			if who.global_position.distance_to(global_position) < 2.6:
				who.hurt(1000.0, ahead, main.player)
