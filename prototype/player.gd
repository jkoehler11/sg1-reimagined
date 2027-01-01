extends "res://body.gd"
## O'Neill. Speeds, the magazine, damage and the camera's place are the original's; the rate of fire is a guess.

const Arsenal := preload("res://arsenal.gd")
const Session := preload("res://session.gd")
const RUN := 6.0
const fast := 6.0
const WALK := 2.2                                         # as fast as he goes by himself; to run he has to be asked
const AIMED := 4.2                                        # with the weapon up, as shooters of today have it; zoomed in, WALK
const SETTLE := 0.35                                      # s after the last round that the weapon stays shouldered
const CREEP := 2.0                                        # the original creeps at 3 m/s, twice as fast as its own steps, and slides
const WEIGHT := 17.0                                       # the original falls at 9.5 m/s2, which floats; as high as before with the ledge he climbs in the air
const JUMP := 6.1
const SPEEDUP := 15.0
const BRAKE := 21.0
const NURSE := 15.0                                         # metres within which a medkit also helps his team
const FULL := 1000.0
const SWAP := 0.56                                        # the old one goes down until RAISE is left, then the new one comes up
const RAISE := 0.34

var run_on := false
var always := OS.has_environment("SG1_TEST")              # tests run by themselves, and walk with the action "walk"
var footing := Vector3.ZERO                               # where the feet last stood
var falling := 0.0
var gun: Node3D
var arm := SpringArm3D.new()
var camera := Camera3D.new()
var yaw := 0.0
var pitch := 0.0
var arm_now := "p90"                                      # what he has in his hands, and all he carries, one of each
var kit := Arsenal.at_start()
var guns := {}
var clip := 50
var pocket := 450
var next_arm := ""
var folded := 1.0                                         # how far the Zat is closed
var opening := false
var swapping := 0.0                                       # the old one goes down, the new one comes up
var loading := ""                                         # the shotgun takes its shells one by one
var reload_full := 1.0
var asked := 0.0                                          # a pull at the trigger, until the weapon is up
var reloading := 0.0
var cooling := 0.0
var team := 0
var scripted := false                                      # while a scene runs, its script steers him
var post: Node3D                                           # the cannon he sits at
var kept_here := 0.0                                            # a script keeps him where he is, for so long
var light := 1.0                                           # what is left of the weight of everything
var car: Node3D
var jump_asked := 0.0
var winding := -1.0                                       # the knees bend first
var pulled := 0.0
var heavy := WEIGHT
var as_before := false                                    # for tests: the original's jump, to compare
var dead := 0.0
var home := {}
var distance := 1.75
var muzzle: Node3D
var fire_sound := AudioStreamPlayer.new()
var kick := 0.0
var torch_on := true
var torch := SpotLight3D.new()
var wide := 100.0                                         # degrees across a 16:9 screen; a wider screen shows more at the sides
var look_speed := 1.0
var centre := Vector3.INF                                 # what the camera turns about, before it goes to the shoulder
var shoulder := 0.0
var room := PhysicsShapeQueryParameters3D.new()
var first := false                                        # seen through his own eyes
var inside := 0.0                                         # and how far the camera has come to them
var facing := 0.0                                         # where the body points; the camera goes its own way unless he aims
var since_shot := 99.0
var wants_out := false                                    # out of the vehicle, as soon as it stands
var own_parts := []
var own_cloth := []
var eye_off := Vector3(0, 1.6, 0)
var sway := Vector2.ZERO
var eye_dip := 0.0
var view: Node3D                                          # hands and weapon as he sees them himself
var own_gun := {}                                         # what is drawn of the weapon he has in his real hands
var eyes := 1.5                                           # how high the camera looks from; it goes down and up with the body


func _ready() -> void:
	health = FULL
	collision_layer = 2
	collision_mask = 1 | 4 | 8 | main.HOLDS_PLAYER
	add_to_group("team0")
	add_to_group("people")
	guns["p90"] = gun
	build(gun, "bone weapon")
	face = Face.new(skeleton, main.content, "oneill")
	for b in gun.find_children("*", "Skeleton3D", true, false):
		for i in b.get_bone_count():
			if b.get_bone_name(i).to_lower() == "muzzle_flash":
				var hold := BoneAttachment3D.new()
				b.add_child(hold)
				hold.bone_idx = i
				muzzle = hold
	for m in main.meshes(model):
		var names: Array = m.get_meta("parts", [])
		for i in names.size():
			if ["head", "teeth", "eye", "packs", "hands", "strands", "hair", "new_oneill"].any(func(k): return names[i].contains(k)) and m.get_surface_override_material(i) is ShaderMaterial:
				own_parts.append(m.get_surface_override_material(i))
			elif ["torso", "legs"].any(func(k): return names[i].contains(k)) and m.get_surface_override_material(i) is ShaderMaterial:
				own_cloth.append(m.get_surface_override_material(i))
	arm.collision_mask = 1
	arm.margin = 0.12
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	arm.shape = ball
	var wide_ := SphereShape3D.new()
	wide_.radius = 0.2
	room.shape = wide_
	room.collision_mask = 1
	add_child(arm)
	arm.top_level = true
	arm.add_child(camera)
	camera.fov = 65
	camera.near = 0.05
	camera.far = 1500.0
	camera.current = true
	view = Node3D.new()
	view.set_script(load("res://view.gd"))
	view.main = main
	view.who = self
	camera.add_child(view)
	torch_on = not main.unarmed                              # the base has lamps
	torch.light_color = Color(1, 0.96, 0.86)
	torch.light_energy = 11.0
	torch.spot_range = 28.0
	torch.spot_angle = 33.0
	torch.spot_angle_attenuation = 2.2                       # brighter in the middle, without an edge
	torch.light_cull_mask = 1 | 4                            # not O'Neill himself
	torch.shadow_caster_mask = 1 | 4
	torch.light_volumetric_fog_energy = 0.6                  # more, and whoever looks at him sees a white ball before his chest
	torch.light_size = 0.03
	add_child(torch)
	torch.top_level = true
	var fill := OmniLight3D.new()                            # a soft light from the camera's side, for him alone
	fill.light_cull_mask = 2
	fill.light_color = Color(0.85, 0.92, 1.0)
	fill.light_energy = 0.55
	fill.light_specular = 0.2
	fill.light_volumetric_fog_energy = 0.0
	fill.omni_range = 5.0
	camera.add_child(fill)
	fill.position = Vector3(0.9, 0.7, 0.2)
	add_child(fire_sound)
	if main.sounds.has("P90fireloop"):
		var s: AudioStreamWAV = main.sounds["P90fireloop"]
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		fire_sound.stream = s


func spawn(at: Dictionary) -> void:
	home = at
	get_up_now()
	leave_car()
	scripted = false
	free_will()
	main.checkpoint = at["at"] + Vector3.UP * 0.2
	global_position = at["at"] + Vector3.UP * 0.2
	yaw = at["yaw"] - PI / 2
	facing = yaw
	pitch = 0.0
	velocity = Vector3.ZERO
	health = FULL
	dead = 0.0
	if not main.begun:
		Session.began = Session.kit.duplicate(true)          # for a new start of this part (lost.gd)
		Session.began_arm = Session.arm
	if main.unarmed and not main.begun:
		kit = {"none": Arsenal.full("none")}
		arm_now = "none"
		Session.aside = Session.kit
		Session.kit = {}
	elif main.waves:
		kit = Arsenal.at_start()
		arm_now = "p90"
	elif not Session.kit.is_empty():                         # what he had at the end of the part before
		kit = Session.kit.duplicate(true)
		arm_now = Session.arm
		Session.kit = {}
	if not main.unarmed and main.replicators_here():         # whatever he had in his hands before
		if not kit.has("p90"):
			kit["p90"] = Arsenal.full("p90")
		arm_now = "p90"
	for k in kit:                                            # and no weapon is empty after a new start
		var new_ := Arsenal.full(k)
		kit[k] = {"clip": new_["clip"], "pocket": maxi(kit[k]["pocket"], new_["pocket"]), "charge": new_["charge"]}
	reloading = 0.0
	loading = ""
	swapping = 0.0
	take_up(arm_now if kit.has(arm_now) else "p90")


## What he carries, in the order in which left and right go through it.
func carried() -> Array:
	return Arsenal.ORDER.filter(func(k): return kit.has(k))


func beside_arm(way: int) -> String:
	var all := carried()
	if all.is_empty():
		return arm_now
	return all[posmod(all.find(arm_now) + way, all.size())]


func note_kit() -> void:
	if kit.has(arm_now):
		kit[arm_now]["clip"] = clip
		kit[arm_now]["pocket"] = pocket


## Puts away what he has and takes another weapon into his hands.
func change_to(kind: String) -> void:
	if not kit.has(kind) or kind == (next_arm if swapping > RAISE else arm_now) or dead > 0 or car or scripted:
		return
	next_arm = kind
	if swapping <= RAISE:
		swapping = SWAP
		if view:
			view.play("away", SWAP - RAISE)
	reloading = 0.0
	loading = ""
	fire_sound.stop()
	arms.stop()
	soften()
	main.screen.changed(kind)


## The other weapon is in his hands from this moment.
func take_up(kind: String) -> void:
	if not guns.has(kind):
		guns[kind] = Node3D.new() if kind == "none" else main.copy_of(kind)
		for m in main.meshes(guns[kind]):
			m.layers = 2
	arm_now = kind
	set_ = Arsenal.ALL[kind]["set"]
	clip = kit[kind]["clip"]
	pocket = kit[kind]["pocket"]
	if guns[kind] == gun:
		return
	var hold := gun.get_parent()
	hold.remove_child(gun)
	gun = guns[kind]
	hold.add_child(gun)
	barrel_sign = 0
	staff_ = null
	squeezed = 0.0
	soften()
	arms.stop()
	long_one(gun)


func _exit_tree() -> void:
	for k in guns:
		if is_instance_valid(guns[k]) and guns[k] != gun:
			guns[k].free()


## A weapon that he does not have yet goes into his hands; of one that he has he takes the rounds, if there is room for them.
func pick_up(kind: String, rounds: int) -> bool:
	var w: Dictionary = Arsenal.ALL[kind]
	if kit.has(kind):
		var has_: int = pocket if kind == arm_now else kit[kind]["pocket"]
		if w.has("refill") or has_ >= w["most"] or rounds <= 0:
			return false
		var more: int = mini(rounds, w["most"] - has_)
		if kind == arm_now:
			pocket += more
		else:
			kit[kind]["pocket"] += more
		main.screen.feed("+ %d  %s" % [more, w["rounds"]])
		main.say(w["select"], global_position, -10.0)
		return true
	kit[kind] = Arsenal.full(kind)
	main.screen.feed("Picked up  " + w["name"], Color(1.0, 0.82, 0.45))
	kit.erase("none")
	change_to(kind)
	return true


## The Zat opens to be used and closes when he only carries it.
func fold_zat(delta: float) -> void:
	if arm_now != "zat" or not is_instance_valid(gun):
		folded = 1.0
		opening = false
		return
	var fast := Vector2(velocity.x, velocity.z).length()
	if car:                                                    # put away; else it would open and close with the speed of the vehicle
		folded = 1.0
		opening = false
		return
	var used := swapping <= 0 and dead <= 0 and not scripted and (aiming() or asked > 0 or first and fast < 2.6)
	if used != opening:
		opening = used
		main.say("zatselect" if used else "zatdeselect", global_position, -12.0)
	folded = move_toward(folded, 0.0 if used else 1.0, delta * (6.0 if used else 3.2))
	main.fold(gun, smoothstep(0.0, 1.0, folded))


func choose_arm(delta: float) -> void:
	fold_zat(delta)
	for k in kit:                                            # the weapons of the Goa'uld fill up by themselves, in the hand or not
		var w: Dictionary = Arsenal.ALL[k]
		if w.has("refill"):
			if cooling < -0.25 or k != arm_now:
				kit[k]["charge"] = minf(kit[k]["charge"] + delta * w["clip"] / w["refill"], w["clip"])
			if k == arm_now:
				clip = int(kit[k]["charge"] + 0.001)
	if scripted or car or post:
		return
	if Input.is_action_just_pressed("arm_next"):
		change_to(beside_arm(1))
	elif Input.is_action_just_pressed("arm_before"):
		change_to(beside_arm(-1))
	for i in Arsenal.ORDER.size():
		if Input.is_action_just_pressed("arm_%d" % (i + 1)):
			change_to(Arsenal.ORDER[i])
	if swapping > 0:
		var was_ := swapping
		swapping -= delta
		if was_ > RAISE and swapping <= RAISE:
			note_kit()
			take_up(next_arm)
			main.say(Arsenal.ALL[next_arm]["select"], global_position, -8.0)


func unseen() -> bool:
	return scripted


## Sits down at a cannon, and gets up again.
func take_post(gun_: Node3D) -> void:
	post = gun_
	gun_.man(self)
	fire_sound.stop()
	yaw = gun_.rotation.y + gun_.yaw
	pitch = gun_.pitch
	main.mission.fire(gun_.enter_event)


func leave_post() -> void:
	if post and is_instance_valid(post):
		var was_ := post
		post = null
		was_.leave()
		main.mission.fire(was_.exit_event)
	post = null


## A script gives him something: a weapon that he then has in his hands.
func given(what: String) -> void:
	var k: String = main.Kinds.WEAPONS.get(what, "")
	if k == "" or not Arsenal.ALL.has(k):
		return
	if kit.has(k):
		change_to(k)
	else:
		pick_up(k, 0)


## On a ladder he goes up and down with forward and back, in water he floats.
func off_the_ground(want: Vector2, delta: float) -> bool:
	if main.devices.climb:
		var ahead := -Basis(Vector3.UP, yaw).z
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 0.3 + ahead * 0.9, 1))
		if want.length() < 0.1 and is_on_floor():
			return false
		var up_ := -want.y * (1.0 if pitch > -0.7 else -1.0)
		if up_ < 0 and is_on_floor():
			return false
		velocity = Vector3(0, up_ * 2.8, 0) + ahead * (0.7 if wall or up_ <= 0 else 2.2) * absf(up_) * (1.0 if up_ > 0 else 0.0)
		if up_ > 0 and not wall:                                 # a landing before him, and nothing under him: he steps onto it, not past it up to the ceiling
			var space := get_world_3d().direct_space_state
			var front := global_position + ahead * 0.8 + Vector3.UP * 0.7
			var landing := space.intersect_ray(PhysicsRayQueryParameters3D.create(front, front + Vector3.DOWN * 1.1, 1))
			var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 0.8, 1))
			if landing and not under and space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.7, front, 1)).is_empty():
				var short: float = landing["position"].y - global_position.y      # its edge is still above his feet: he goes on up as well, or he hangs before it for ever (the air duct of mission 20)
				velocity = ahead * 2.2 + Vector3.UP * (2.8 if short > 0.02 else 0.0)
		if Input.is_action_just_pressed("jump"):
			velocity = -ahead * 2.5
		falling = 0.0
		return true
	if main.devices.swim:
		var way := Basis(Vector3.UP, yaw) * Vector3(want.x, 0, want.y) * 2.6
		velocity.x = move_toward(velocity.x, way.x, 6.0 * delta)
		velocity.z = move_toward(velocity.z, way.z, 6.0 * delta)
		velocity.y = move_toward(velocity.y, 1.8 if Input.is_action_pressed("jump") else -1.6 if Input.is_action_pressed("crouch") else clampf(pitch * -want.y * 2.6, -2.0, 2.0) + 0.25, 9.0 * delta)
		falling = 0.0
		return true
	return false


func enter_car(what: Node3D) -> void:
	car = what
	wants_out = false
	hide()
	shape.disabled = true
	arm.add_excluded_object(car.get_rid())
	fire_sound.stop()
	yaw = car.rotation.y
	pitch = -0.12
	car.enter()
	main.bark(self, "spotusevehicle_hum" if car.kind == "Hummvee" else "spotusevehicle_sem", 0.7)
	main.ride(true)


func leave_car() -> void:
	if not car:
		return
	car.leave()
	var from := car
	car = null
	show()
	shape.disabled = false
	arm.remove_excluded_object(from.get_rid())
	wants_out = false
	put(from.way_out())
	facing = yaw
	main.ride(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var slow := 0.0022 * look_speed * camera.fov / 65.0
		yaw -= event.relative.x * slow
		pitch = clampf(pitch - event.relative.y * slow, -1.3, 1.2)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance - 0.2, 0.8)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance + 0.2, 4.0)


func _physics_process(delta: float) -> void:
	if car:
		global_position = car.global_position + Vector3.UP * 0.3
		velocity = car.velocity
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		yaw -= stick.x * absf(stick.x) * 3.2 * look_speed * delta
		pitch = clampf(pitch - stick.y * absf(stick.y) * 2.2 * look_speed * delta, -0.8, 0.5)
		return
	if post:
		if not is_instance_valid(post) or post.broken or scripted or dead > 0:
			leave_post()
		else:
			var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
			yaw -= stick.x * absf(stick.x) * 2.2 * look_speed * delta
			pitch = clampf(pitch - stick.y * absf(stick.y) * 1.6 * look_speed * delta, -0.8, 0.9)
			post.steer(self, delta)
			stride(Vector2.ZERO, true)
			return
	velocity.y -= heavy * light * delta
	kept_here = maxf(kept_here - delta, 0.0)
	if scripted:
		aim_at = Vector3.INF
		var on := follow(delta)
		hasten(on, delta)
		walk(delta)
		var ahead := Vector3(velocity.x, 0, velocity.z)
		if look_point != null and ahead.length() < 0.5:
			ahead = look_point - global_position
		if Vector2(ahead.x, ahead.z).length() > 0.3:
			turn_to(atan2(-ahead.x, -ahead.z), delta)
		gaze = main.mission.whom(self)
		yaw = rotation.y
		facing = yaw
		pitch = 0.0
		lean = 0.0
		fire_sound.stop()
		var seen := global_basis.inverse() * Vector3(velocity.x, 0, velocity.z)
		stride(Vector2(seen.x, seen.z), alertness >= 2 and gait != "walk")
		return
	if dead > 0:
		dead -= delta
		velocity = Vector3.ZERO
		if dead <= 0:
			main.revive()
		return
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	yaw -= look.x * absf(look.x) * 3.2 * look_speed * delta
	pitch = clampf(pitch - look.y * absf(look.y) * 2.2 * look_speed * delta, -1.3, 1.2)
	crouched = Input.is_action_pressed("crouch") or crouched and test_move(global_transform, Vector3.UP * 0.6)
	var tall := 1.2 if crouched else 1.8
	shape.shape.height = tall
	shape.position.y = tall / 2
	var want := Input.get_vector("left", "right", "forward", "back") if kept_here <= 0.0 else Vector2.ZERO
	if off_the_ground(want, delta):
		move_and_slide()
		pose()
		if main.devices.swim:
			shoot(delta)
		return
	var speed := CREEP if crouched else WALK if not hurries(want) or Input.is_action_pressed("zoom") else AIMED if aiming() else RUN
	if crouched:
		speed = lerpf(1.3, speed, clampf(absf(want.y), 0.0, 1.0))      # sideways at the pace of the crouched strafe itself
	if first and not crouched:                               # nobody sprints sideways or backwards
		speed = minf(speed, lerpf(AIMED, RUN, clampf(-want.y * 1.6 - 0.4, 0.0, 1.0)))
	var way := Basis(Vector3.UP, yaw) * Vector3(want.x, 0, want.y) * speed
	var flat := Vector3(velocity.x, 0, velocity.z)
	var slows := way.length() < flat.length() or way.dot(flat) < 0
	flat = flat.move_toward(way, (BRAKE if slows else SPEEDUP) * (1.0 if is_on_floor() else 0.3) * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	jump_asked = 0.13 if Input.is_action_just_pressed("jump") else jump_asked - delta      # a moment too early or too late still counts
	if air_time == 0.0 and not hopped:
		heavy = WEIGHT
	if jump_asked > 0 and winding < 0 and not hopped and air_time < 0.1:
		jump_asked = 0.0
		winding = 0.07
		dip_v -= 2.0
	if winding >= 0:
		winding -= delta
		if winding < 0:
			velocity.y = leap()
			hopped = true
			dip_v = maxf(dip_v, 0.0) + 1.2
			main.say("jump", global_position, -16.0, randf_range(0.95, 1.05), 0.0, 4.0)
	walk(delta)
	if is_on_floor():
		footing = global_position
		falling = 0.0
	else:
		falling += delta
		if falling > 0.4 and not main.waves and footing != Vector3.ZERO:
			falling = 0.0
			if not main.ground_under(global_position):
				put(main.free_place(footing if footing.distance_to(global_position) < 15.0 else global_position) + Vector3.UP * 0.3)
	if global_position.y < main.bottom:
		hurt(100000.0, Vector3.ZERO, null, true)
	elif main.waves and global_position.y < -9.0:
		hurt(600.0 * delta, Vector3.ZERO, null, true)
	pose()
	shoot(delta)


## Whether he runs: while Shift is held, or from a press on the left stick until he stops or gets down.
func hurries(want: Vector2) -> bool:
	if Input.is_action_just_pressed("run_on"):
		run_on = not run_on
	if want.length() < 0.2 or crouched:
		run_on = false
	return Input.is_action_pressed("run") or run_on or always and not Input.is_action_pressed("walk")


## How fast he leaves the ground. Before a gap that this jump would fall into he makes the original's higher and longer jump, so that every gap
## of its maps can still be crossed.
func leap() -> float:
	heavy = WEIGHT
	if as_before:
		heavy = 9.5
		return 5.4
	var flat := Vector3(velocity.x, 0, velocity.z)
	var fast := flat.length()
	if fast < 3.0:
		return JUMP
	var way := flat / fast
	var usual := fast * 2.0 * JUMP / WEIGHT
	var near_ := floor_at(way * usual)
	if not is_nan(near_) and near_ > -0.7:
		return JUMP
	var d := usual + 0.15
	while d < fast * 1.2:
		var there := floor_at(way * d)
		if not is_nan(there) and (is_nan(near_) or there > near_ + 0.6) and not is_nan(floor_at(way * (d + 0.3))):      # not merely downhill
			heavy = 9.5
			return 5.4
		d += 0.2
	return JUMP


## How high the ground is there against his feet, or nothing if it is too far up or down.
func floor_at(off: Vector3) -> float:
	var at := global_position + off
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.4, at + Vector3.DOWN * 1.6, 1))
	return hit["position"].y - global_position.y if hit and hit["normal"].y > 0.6 else NAN


func pose() -> void:
	var delta := get_physics_process_delta_time()
	since_shot += delta
	var fast := Vector2(velocity.x, velocity.z).length()
	var aims := first or aiming()
	if aims:
		var off := angle_difference(facing, yaw)
		facing = yaw if first else facing + clampf(off * 18.0, -16.0, 16.0) * delta
	elif fast > 0.5:
		facing += clampf(angle_difference(facing, atan2(-velocity.x, -velocity.z)) * 10.0, -10.0, 10.0) * delta
	up = aims and arm_now != "none" and reloading <= 0 and swapping <= 0
	rotation.y = facing
	lean = lerpf(lean, pitch * (0.95 if first else 0.25 if pitch > 0.0 else 0.8) + (0.5 if first and (reloading > 0.25 or swapping > 0.12) else 0.0) if aims else 0.0, 1.0 - exp(-delta * 12.0))
	gaze = null if aims else global_position + Vector3.UP * 1.62 + Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD * 12.0      # he looks where the camera looks
	var here := Basis(Vector3.UP, facing).inverse() * Vector3(velocity.x, 0, velocity.z)
	stride(Vector2(here.x, here.z) if fast > 0.4 else Vector2.ZERO, (aims or since_shot < 6.0) and (not blocked(0.95, 1 | 16) or aiming()))


func shooting() -> bool:
	return aiming()


func aiming() -> bool:
	return arm_now != "none" and (cooling > -SETTLE or Input.is_action_pressed("zoom"))      # empty hands have nothing to raise


func _process(delta: float) -> void:
	choose_arm(delta)
	if dead <= 0 and not car:
		finish(delta)
	kick = move_toward(kick, 0.0, delta * 0.15)
	if Input.is_action_just_pressed("view") and not car and not scripted:
		main.options.flip("first")
	if Input.is_action_just_pressed("torch"):
		torch_on = not torch_on
	torch.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), global_position + Vector3.UP * (1.35 if not crouched else 0.85) - Basis(Vector3.UP, yaw).z * 0.3)
	var ahead := PhysicsRayQueryParameters3D.create(torch.global_position, torch.global_position - torch.global_basis.z * 6.0, 1 | 4)
	var near := get_world_3d().direct_space_state.intersect_ray(ahead)
	var reach: float = torch.global_position.distance_to(near["position"]) if near else 6.0
	for who in get_tree().get_nodes_in_group("people") if torch_on else []:      # nor blinding whoever stands beside the middle of it
		var to: Vector3 = who.global_position + Vector3.UP * 1.3 - torch.global_position
		if who != self and to.length() < reach:
			reach = lerpf(to.length(), reach, smoothstep(0.35, 0.56, (-torch.global_basis.z).angle_to(to)))
	torch.light_energy = lerpf(torch.light_energy, 11.0 * clampf(pow(reach / 5.0, 1.6), 0.03, 1.0), 1.0 - exp(-delta * 10.0))      # as an eye would adapt
	torch.visible = torch_on and not scripted
	eyes = lerpf(eyes, 0.95 if crouched else 1.5, 1.0 - exp(-delta * 7.0))
	var high: float = car.broad if car else eyes
	eye_dip = dip * 0.55
	var target: Vector3 = doll.middle() + Vector3.UP * 0.7 if doll else shown().origin + Vector3.UP * (high + eye_dip)
	if car:                                                  # the camera rides along; only bumps are evened out
		var seat_: Transform3D = car.shown()
		target = seat_.origin + Vector3.UP * (high + 0.3)
		centre = Vector3(target.x, lerpf(centre.y, target.y, 1.0 - exp(-delta * 9.0)) if absf(centre.y - target.y) < 2.0 else target.y, target.z)
		if absf(car.speed) > 2.0 and not Input.get_last_mouse_velocity().length() > 30.0:
			yaw = lerp_angle(yaw, seat_.basis.get_euler().y, 1.0 - exp(-delta * 2.0))
	else:
		centre = centre.lerp(target, 1.0 - exp(-delta * 25.0)) if centre.distance_to(target) < 3.0 else target
	arm.global_basis = Basis.from_euler(Vector3(pitch + kick, yaw, 0))
	var close := Input.is_action_pressed("zoom") and dead <= 0
	arm.spring_length = lerpf(arm.spring_length, (car.long + 2.0 if car else distance) * (0.65 if close else 1.0), 1.0 - exp(-delta * 12.0))
	camera.fov = lerpf(camera.fov, tall_view() * (0.6 if close else 1.0), 1.0 - exp(-delta * 12.0))
	var side := 0.0 if car else 0.62                         # the shoulder, but not through a wall
	room.transform = Transform3D(Basis.IDENTITY, centre)
	room.motion = arm.global_basis.x * (side + 0.02)
	var free: float = get_world_3d().direct_space_state.cast_motion(room)[0] * side
	shoulder = minf(free, lerpf(shoulder, free, 1.0 - exp(-delta * 8.0)))
	arm.global_position = centre + arm.global_basis.x * shoulder
	eye_view(delta)


func look_from(own: bool) -> void:
	first = own
	facing = yaw if own else facing


## Through his own eyes: the camera sits where the eyes are, his head is not drawn (its shadow is), and arms, weapon and legs are the real ones.
func eye_view(delta: float) -> void:
	var on := first and not car and not scripted and dead <= 0 and rising <= 0 and not doll
	inside = move_toward(inside, 1.0 if on else 0.0, delta * 6.0)
	var hidden := inside > 0.55
	for m in own_parts:
		m.set_shader_parameter("unseen", 1.0 if hidden else 0.0)
	for m in own_cloth:
		m.set_shader_parameter("unseen", 0.5 if hidden else 0.0)
	hide_gun(hidden)
	camera.near = 0.02 if hidden else 0.05
	if inside <= 0:
		arm.collision_mask = 1
		view.step(delta, false, 0.0)
		return
	var fast := Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	var part := legs.current_animation_position / maxf(legs.current_animation_length, 0.1) * TAU if legs.is_playing() and fast > 0.4 else 0.0
	sway = sway.lerp(Vector2(sin(part), absf(sin(part)) - 0.5) * minf(fast / 6.0, 1.0) * 0.022, 1.0 - exp(-delta * 10.0))
	var way := Basis.from_euler(Vector3(pitch + kick, yaw, 0))
	var level := Basis(Vector3.UP, yaw)
	var body := shown().origin
	var skull: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(parts["bip01 head"]).origin - body
	var want: Vector3 = level.inverse() * skull + Vector3(0, 0.1, -0.13)
	eye_off = eye_off.lerp(want, 1.0 - exp(-delta * 9.0)) if inside > 0.2 else want      # steadier than a head is
	var eye: Vector3 = body + level * eye_off + level.x * sway.x * 0.5
	var w := smoothstep(0.0, 1.0, inside)
	fade(smoothstep(0.15, 0.5, inside) * (1.0 - smoothstep(0.93, 1.0, inside)))      # the eye goes through him: not half a man on the way
	arm.spring_length *= 1.0 - w
	if hidden:
		arm.spring_length = 0.0
	arm.global_position = arm.global_position.lerp(eye, w)
	arm.global_basis = way
	view.step(delta, hidden, part)


## The weapon in his real hands is not where he sees it: only its shadow is drawn.
func hide_gun(hidden: bool) -> void:
	if not own_gun.has(arm_now):
		var list := []
		for m in main.meshes(gun):
			for i in m.mesh.get_surface_count():
				var one := m.get_surface_override_material(i) as ShaderMaterial
				if one:
					one = one.duplicate()                         # others have the same weapon
					m.set_surface_override_material(i, one)
					list.append(one)
		own_gun[arm_now] = [list, false]
	if own_gun[arm_now][1] != hidden:
		own_gun[arm_now][1] = hidden
		for one in own_gun[arm_now][0]:
			one.set_shader_parameter("unseen", 1.0 if hidden else 0.0)


func tall_view() -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(wide) / 2.0) * 9.0 / 16.0))


func shoot(delta: float) -> void:
	cooling -= delta
	var sight := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - camera.global_basis.z * 90.0, 1 | 4 | 16 | 256))
	var near_: float = sight["position"].distance_to(camera.global_position) if sight else 30.0
	main.screen.on_enemy = not sight.is_empty() and (sight["collider"].is_in_group("team1") or sight["collider"].get("whose") != null)
	if arm_now == "none":
		aim_at = Vector3.INF
		return
	var ahead := -camera.global_basis.z
	var least := arm.spring_length + 2.0                      # something right before the camera would turn the barrel sideways
	var w: Dictionary = Arsenal.ALL[arm_now]
	var target: Vector3 = camera.global_position + ahead * maxf(near_ if sight else 80.0, least)
	var ready_ := reloading <= 0 and swapping <= 0
	aim_at = target if (first or aiming()) and ready_ else Vector3.INF
	asked = 0.22 if Input.is_action_just_pressed("fire") or asked > 0 and arm_now == "zat" and folded > 0.15 else asked - delta      # it waits for a Zat to open
	if swapping > 0:
		pulled = 0.0
		return
	if reloading > 0:
		reloading -= delta
		if reloading <= 0:
			loaded(w)
	var pull: bool = reloading <= 0 and clip > 0 and (Input.is_action_pressed("fire") if w["auto"] else asked > 0)
	if fire_sound.playing and (not pull or arm_now != "p90"):
		fire_sound.stop()
		main.say("P90firetail", global_position, -3.0)
	if reloading <= 0 and pocket > 0 and not w.has("refill") and cooling <= 0 and (Input.is_action_just_pressed("reload") and clip < w["clip"] or clip == 0):
		load_up(w)
	pulled = pulled + delta if pull else 0.0
	if not pull or cooling > 0:
		return
	if (not view.ready_() if first else raised < 0.9 or off_line > 0.12) and pulled < 0.2 or arm_now == "zat" and folded > 0.15:   # the weapon comes up before it fires
		cooling = 0.0
		aim_at = target
		return
	cooling = w["gap"]
	asked = 0.0
	since_shot = 0.0
	kick = minf(kick + w["kick"], 0.05)
	if w.has("refill"):
		kit[arm_now]["charge"] -= 1.0
	clip -= 1
	if port > 0.05 and not first and not aiming():
		recoil = 1.0                                      # carried: the shot pushes the weapon, the arms keep their hold
	else:
		gesture(SETS[set_]["fire"], 1.0, false, 0.16 if port > 0.05 else -1.0)
	if first:
		view.shot(1.0)
	var zoomed := Input.is_action_pressed("zoom")
	var mouth: Vector3 = view.mouth() if view.visible else barrel_mouth() if barrel_bone >= 0 else global_position + Vector3.UP * 1.3
	if w.has("refill"):
		var chest_ := global_position + Vector3.UP * eyes
		if not main.clear(chest_, mouth):
			mouth = chest_
		var ask_ := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + ahead * 200.0, 1 | 4 | 256 | (512 if arm_now == "zat" else 0))
		var at_ := get_world_3d().direct_space_state.intersect_ray(ask_)
		var to: Vector3 = at_["position"] if at_ else camera.global_position + ahead * 200.0
		if arm_now == "stinger":                                 # the missile goes after whatever flies near the middle of the picture
			var prey: Node3D = null
			var near_by := 0.35
			for f in main.devices.flyers:
				var off_: float = ahead.angle_to(f.global_position - camera.global_position)
				if f.team == 1 and f.dead <= 0 and f.visible and off_ < near_by:
					near_by = off_
					prey = f
			main.bolt(self, mouth, ahead, arm_now).prey = prey
			return
		main.bolt(self, mouth, (to - mouth).normalized() if mouth.distance_to(to) > 0.6 else ahead, arm_now)
		return
	if arm_now == "p90":
		if not fire_sound.playing:
			fire_sound.volume_db = main.evened("P90fireloop") - 2.0
			fire_sound.bus = "Effects"
			fire_sound.play()
	else:
		main.say(w["sound"], mouth, -3.0, randf_range(0.97, 1.03))
		if arm_now == "spas12":
			get_tree().create_timer(0.4, false).timeout.connect(func(): main.say("ShotgunPump", global_position, -10.0))
	var spread: float = w["spread"] * (0.34 if zoomed and w["pellets"] == 1 else 0.7 if zoomed else 1.0)
	var hurt_ := {}
	for n in w["pellets"]:
		one_shot(w, mouth, spread, hurt_, n)
	main.fx.muzzle(mouth, ahead, self)
	if w["pellets"] > 1:
		main.fx.flash(mouth, Color(1, 0.7, 0.35), 5.0, 0.09, 8.0)
	main.fx.shell(mouth - ahead * 0.35, camera.global_basis.x + Vector3.UP * 0.6)
	for who in hurt_:                                        # all that one shot did to somebody counts as one hit
		who.struck = hurt_[who]["at"]
		who.hurt(hurt_[who]["damage"], hurt_[who]["way"], self)
		scored(who, hurt_[who]["head"])


func one_shot(w: Dictionary, mouth: Vector3, spread: float, hurt_: Dictionary, n: int) -> void:
	var from := camera.global_position
	var way := (-camera.global_basis.z + camera.global_basis.x * randfn(0, spread) + camera.global_basis.y * randfn(0, spread)).normalized()
	var ask := PhysicsRayQueryParameters3D.create(from, from + way * 200.0, 1 | 4 | 256 | (512 if arm_now == "zat" else 0))
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	var chest := global_position + Vector3.UP * eyes
	if hit and not first:                                    # what stands before him and not before the camera stops the shot too
		var near := PhysicsRayQueryParameters3D.create(chest, hit["position"] + way * 0.02, 1)
		var wall := get_world_3d().direct_space_state.intersect_ray(near)
		if wall and wall["position"].distance_to(hit["position"]) > 0.1:
			hit = wall
	var end: Vector3 = hit["position"] if hit else from + way * 200.0
	if n < 3:
		main.fx.tracer(mouth, end)
	main.mission.shot_through(from, end)
	if not hit:
		return
	var who: Object = hit["collider"]
	var limb: Object = who if who.get("whose") else null
	if limb:
		who = limb.whose
	if who is StaticBody3D and who.has_method("hurt") and not who.is_in_group("team1"):      # a barrel, a door, a crystal
		who.struck = end
		who.hurt(w["damage"], way, self)
		main.fx.impact(hit)
		return
	if who.is_in_group("team1"):
		var head: bool = limb.head if limb else not who.get("headless") and end.y - who.global_position.y > (1.52 if not who.crouched else 1.0)
		var one: Dictionary = hurt_.get_or_add(who, {"damage": 0.0, "head": false, "way": way, "at": end})
		var far: float = clampf(1.4 - from.distance_to(end) / 30.0, 0.3, 1.0) if w["pellets"] > 1 else 1.0
		one["damage"] += (w["head"] if head else w["damage"]) * far
		one["head"] = one["head"] or head
		main.fx.smoke(end, -way, Color(0.35, 0.03, 0.02, 0.4), 0.16, 4)
	else:
		main.fx.impact(hit)


## His shot has hit an enemy.
func scored(who: Node3D, head: bool) -> void:
	main.screen.hit(head)
	if who.health <= 0 or who.dead > 0:
		main.screen.killed(head)
	elif who.get("stunned"):
		main.screen.stunned()
	if who.health <= 0 or who.dead > 0:
		main.bark(self if randf() < 0.55 else main.squad.pick_random() if main.squad else self, "enmykilld" if randf() < 0.6 else "niceshot", 0.4)


func load_up(w: Dictionary) -> void:
	if arm_now == "spas12":
		loading = "open"
		load_part("spas12_reload1", 0.4)
		return
	load_part(w["reload"], w["reload_time"])
	main.say(w["reload_sound"], global_position, -11.0)


func load_part(move_: String, time: float) -> void:
	reloading = time
	reload_full = time
	if first:
		view.play(move_, time)
	var n := find_move(move_)
	if n:
		gesture(move_, legs.get_animation(n).length / time)


func loaded(w: Dictionary) -> void:
	if loading == "":
		var n := mini(w["clip"] - clip, pocket)
		clip += n
		pocket -= n
		return
	if loading == "shell":
		clip += 1
		pocket -= 1
	if loading == "pump":
		loading = ""
	elif clip < w["clip"] and pocket > 0 and (clip == 0 or not Input.is_action_pressed("fire")):
		loading = "shell"
		load_part("spas12_reload2", 0.46)
		main.say("shotgunshell", global_position, -9.0)
	else:
		loading = "pump"
		load_part("spas12_reload3", 0.5)
		main.say("ShotgunPump", global_position, -9.0)


func hurt(amount: float, way: Vector3, _by: Node3D = null, quiet := false) -> void:
	if dead > 0 or scripted:
		return
	if car:
		amount *= 0.4
	health -= amount
	main.screen.wounded(way, 0.1 if quiet else 0.45)
	if health <= 0:
		health = 0
		leave_car()
		dead = 1e9 if main.lose(self) else 4.0
		fire_sound.stop()
		reloading = 0
		loading = ""
		swapping = 0.0
		arms.stop()
		var staff: bool = _by != null and _by.get("arm_kind") == "staff"
		collapse(way * (190.0 if staff else 60.0))
		main.say("oneill_death1", global_position, -2.0)
		main.note("O'Neill is down")
	elif not quiet:
		main.say("oneill_pain%d" % randi_range(1, 3), global_position, -5.0)


func take(kind: String) -> bool:
	if Arsenal.LYING.has(kind):
		var k: String = Arsenal.LYING[kind]
		return pick_up(k, Arsenal.ALL[k].get("box", 0))
	var near: Array = main.team_here().filter(func(w): return w.health > 0 and w.health < w.full and w.global_position.distance_to(global_position) < NURSE)
	if health >= FULL and near.is_empty():
		return false
	health = minf(health + 350.0, FULL)
	for w in near:                                         # there is enough in it for whoever stands by
		w.health = minf(w.health + w.full * 0.35, w.full)
	main.screen.feed("+ 35  health" + (" for the team" if near else ""), Color(0.45, 0.95, 0.6))
	main.say("P90select", global_position)
	return true
