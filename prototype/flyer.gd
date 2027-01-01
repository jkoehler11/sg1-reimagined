extends AnimatableBody3D
## What flies: death gliders, the Al'kesh, the Tel'tak and the Goa'uld's drones. Scenes and movers of the map carry the ships along, scripts send them somewhere;
## a drone goes by itself. Scripts and weapons treat them like everybody else (pawn.gd).

const Space := preload("res://space.gd")
const FORM := {
	"glider": {"health": 600.0, "speed": 45.0, "every": 0.35, "sight": 160.0, "loop": "glider_idle", "end": "explosion"},
	"alkesh": {"health": 10000.0, "speed": 22.0, "every": 0.9, "sight": 160.0, "loop": "alkeshidleloop", "end": "massivemultiexplosion"},
	"teltak": {"health": 10000.0, "speed": 20.0, "every": 9.0, "sight": 0.0, "loop": "teltakidle", "end": "explosion"},
	"drone": {"health": 600.0, "speed": 4.2, "every": 0.3, "sight": 45.0, "loop": "Hover", "end": "explosion"}}
var main: Node3D
var file := "glider"
var model: Node3D
var team := 1
var tag := ""
var kind := ""
var person := ""
var health := 100.0
var stunned := false                                       # never: a Zat does nothing to a ship
var seen := 0.0
var full := 100.0
var dead := 0.0
var armed := false                                         # whether its guns fire by themselves
var holy := false                                          # a script wants it whole
var by_itself := false                                     # a drone, or a glider that only flies past
var struck := Vector3.INF
var crouched := false
var velocity := Vector3.ZERO
var combat_event := ""
var death_event := ""
var own_event := ""
var awake := false
var enemy: Node3D
var face: RefCounted                                       # it has none; whoever asks finds that out
var weapon: Node3D
var arm_kind := "cannon"
var script_of := ""
var alertness := 3
var gait := "run"
var pace := INF
var look_point: Variant = null
var path := PackedVector3Array()
var squad_place := -1
var goal := Vector3.INF
var wait := 1.0
var think := 0.0
var left := 0.0
var life := INF
var bobbing := randf() * TAU
var size_ := Vector3.ONE


func _ready() -> void:
	sync_to_physics = false
	var f: Dictionary = FORM[file]
	health = f["health"]
	full = health
	add_child(model)
	var across := file not in ["drone", "glider"]            # like the cars it points along the other axis
	if across:
		model.rotation.y = PI / 2
	for m in main.meshes(model):
		m.layers = 2 | 4
		m.extra_cull_margin = 40.0
	var box: AABB = main.bounds(model)
	size_ = box.size
	finer(box, across)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = (Vector3(box.size.z, box.size.y * 0.6, box.size.x) if across else Vector3(box.size.x, box.size.y * (0.6 if file == "glider" else 1.0), box.size.z)) * (0.8 if file != "drone" else 1.0)
	c.shape = s
	c.position = Vector3(box.get_center().z, box.get_center().y, -box.get_center().x) if across else box.get_center()
	add_child(c)
	collision_mask = 0
	if file == "drone":
		by_itself = true
		armed = true
		arm_kind = "drone"
	side(team)
	main.loop_at("flyer%d" % get_instance_id(), f["loop"], global_position, 30.0 if file != "drone" else 6.0, -10.0)
	if main.loops.has("flyer%d" % get_instance_id()):
		main.loops["flyer%d" % get_instance_id()].reparent(self)
		main.loops["flyer%d" % get_instance_id()].position = Vector3.ZERO


## Gliders and the Al'kesh are drawn as tools/craft.py built them, as large as the original's and in the same place; that one stays for its size.
func finer(box: AABB, across: bool) -> void:
	var path: String = main.content.path_join("prologue/%s.glb" % file)
	if file not in Space.CRAFT or not FileAccess.file_exists(path) or OS.has_environment("SG1_PLAIN"):
		return
	for m in main.meshes(model):
		m.hide()
	var ship: Node3D = main.load_scene(path)
	for m in main.meshes(ship):
		m.set_surface_override_material(0, Space.craft_look(main.content, file, false))
		m.layers = 2 | 4
		m.extra_cull_margin = 40.0
	var own: AABB = main.bounds(ship)
	ship.scale = Vector3.ONE * (box.size.x / own.size.x if file == "glider" else maxf(box.size.x, box.size.z) / own.size.z)
	ship.position = (Vector3(box.get_center().z, box.get_center().y, -box.get_center().x) if across else box.get_center()) - own.get_center() * ship.scale.x
	add_child(ship)


func side(which: int) -> void:
	team = which
	for g in ["team0", "team1"]:
		remove_from_group(g)
	collision_layer = 4 if team == 1 else 1
	if armed or file == "drone":
		add_to_group("team%d" % team)


func arm(on: bool) -> void:
	armed = on
	side(team)


func middle_high() -> float:
	return 0.0


func middle() -> Vector3:
	return global_position


func _physics_process(delta: float) -> void:
	if dead > 0:
		dead -= delta
		if file != "drone":                                      # it goes down burning
			velocity.y -= 9.0 * delta
			global_position += velocity * delta
			rotate_object_local(Vector3.FORWARD, delta * 1.3)
			var under := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 3.0, global_position + Vector3.DOWN * 3.0, 1, [get_rid()]))
			if under:
				main.devices.blast(under["position"], 9.0, 0.0, null)
				queue_free()
				return
		if dead <= 0:
			queue_free()
		return
	life -= delta
	if life <= 0:
		queue_free()
		return
	if not visible:
		return
	think -= delta
	if think <= 0:
		think = 0.4 + randf() * 0.2
		look_round()
	if goal != Vector3.INF:
		fly(goal, delta)
	elif by_itself and file == "drone":
		hover(delta)
	elif by_itself:
		velocity = -global_basis.z * FORM[file]["speed"]
		global_position += velocity * delta
	if armed and enemy and is_instance_valid(enemy) and not main.mission.scene_on:
		wait -= delta
		if wait <= 0:
			fire()


func look_round() -> void:
	enemy = null
	if not armed:
		return
	var best: float = FORM[file]["sight"]
	for who in get_tree().get_nodes_in_group("team%d" % (1 - team)):
		if who == self or who.health <= 0 or who.get("stunned"):
			continue
		var d := global_position.distance_to(who.global_position)
		if d < best and main.clear(global_position + (who.global_position - global_position).normalized() * (size_.length() * 0.3 if file != "drone" else 0.0), who.global_position + Vector3.UP):
			best = d
			enemy = who
	if enemy and not awake:
		awake = true
		if combat_event:
			main.mission.fire(combat_event)


func fly(to: Vector3, delta: float) -> void:
	var off := to - global_position
	var fast: float = minf(FORM[file]["speed"], maxf(off.length() * 0.7, 2.0))
	velocity = velocity.move_toward(off.normalized() * fast, 14.0 * delta)
	if off.length() < maxf(velocity.length() * delta * 1.5, 0.6):
		velocity = Vector3.ZERO
		goal = Vector3.INF
		return
	global_position += velocity * delta
	if Vector2(velocity.x, velocity.z).length() > 1.0:
		rotation.y = lerp_angle(rotation.y, atan2(-velocity.x, -velocity.z), 1.0 - exp(-delta * 1.5))


## The drone keeps ten metres off and a little above, and looks for another place when it sees nobody.
func hover(delta: float) -> void:
	bobbing += delta * 2.0
	var who: Node3D = enemy if enemy and is_instance_valid(enemy) else main.player
	var off := who.global_position + Vector3.UP * (2.2 + sin(bobbing) * 0.2) - global_position
	var flat := Vector3(off.x, 0, off.z)
	var want := Vector3(0, clampf(off.y, -1.0, 1.0) * 2.0, 0)
	if (awake or flat.length() < 25.0) and not main.mission.scene_on:
		if flat.length() > (10.0 if enemy else 2.5):
			if path.is_empty() and main.may_search():
				path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, who.global_position, true)
			while not path.is_empty() and Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < 0.8:
				path.remove_at(0)
			var way := (path[0] - global_position if not path.is_empty() else off).slide(Vector3.UP).normalized()
			want += way * FORM[file]["speed"]
		elif enemy:
			path = PackedVector3Array()
			want += flat.cross(Vector3.UP).normalized() * sin(bobbing * 0.4) * 1.6
	velocity = velocity.move_toward(want, 6.0 * delta)
	move_and_collide(velocity * delta)
	if flat.length() > 0.5:
		rotation.y = rotate_toward(rotation.y, atan2(-flat.x, -flat.z), 2.5 * delta)


func fire() -> void:
	wait = float(FORM[file]["every"]) * randf_range(0.8, 1.3)
	left -= 1
	if left <= 0:
		left = randi_range(4, 7)
		wait = randf_range(1.6, 3.0)
	var at := enemy.global_position + Vector3.UP
	var miss := 0.5 + global_position.distance_to(at) * 0.02
	at += Vector3(randfn(0, miss), 0, randfn(0, miss))
	var from := global_position + (at - global_position).normalized() * (size_.length() * 0.32 if file != "drone" else 0.7)
	main.bolt(self, from, (at - from).normalized(), "drone" if file == "drone" else "cannon")


## The Al'kesh lets its bombs fall while it flies over somebody.
func bomb(at: Node3D, many: int, gap: float) -> void:
	for n in many:
		if not is_inside_tree() or dead > 0 or health <= 0:
			return
		if is_instance_valid(at):
			var ahead := at.global_position + Vector3(randfn(0, 5.0), 0, randfn(0, 5.0)) + (at.get("velocity") as Vector3 if at.get("velocity") else Vector3.ZERO) * 1.2
			var from := global_position + Vector3.DOWN * (size_.y * 0.4 + 0.5)
			main.bolt(self, from, (ahead - from).normalized(), "bomb")
		await get_tree().create_timer(gap, false).timeout


func hurt(amount: float, _way: Vector3, by: Node3D = null) -> void:
	if dead > 0 or holy:
		return
	if team == 0:
		return
	health -= amount
	var at := struck if struck != Vector3.INF else global_position
	struck = Vector3.INF
	awake = true
	main.fx.spark(at, Color(1.0, 0.7, 0.3))
	if health > 0:
		return
	health = 0
	fall(by)


func fall(by: Node3D = null) -> void:
	if dead > 0:
		return
	dead = 0.05 if file == "drone" else 9.0
	remove_from_group("team1")
	collision_layer = 0
	if get_parent() != main:
		reparent(main)
	if velocity.length() < 3.0 and file != "drone":
		velocity = -global_basis.z * 14.0
	main.devices.blast(global_position, minf(size_.length() * 0.3, 9.0), 0.0, null, FORM[file]["end"])
	if by and (by == main.player or by.get("team") == 0):
		main.kills += 1
	main.mission.fire(own_event)
	main.mission.fire(death_event)


func zapped(way: Vector3, by: Node3D) -> void:
	hurt(120.0 if file == "drone" else 0.0, way, by)


# ---- what scripts ask of everybody

func travel(to: Vector3) -> void:
	goal = to
	var mine := script_of
	while is_inside_tree() and goal != Vector3.INF and script_of == mine and dead <= 0:
		if main.mission.scene_on and main.mission.skip:
			put(to)
		await get_tree().physics_frame


func go(to: Vector3) -> void:
	goal = to


func put(at: Vector3) -> void:
	global_position = at
	goal = Vector3.INF
	velocity = Vector3.ZERO


func face_way(heading: float) -> void:
	rotation.y = heading - PI / 2


func free_will() -> void:
	script_of = ""


func gesture(_name: String, _speed := 1.0, _soft := true, _blend := -1.0) -> void:
	pass


func shoot(at: Vector3, _miss: float) -> void:
	main.bolt(self, global_position + (at - global_position).normalized() * size_.length() * 0.32, (at - global_position).normalized(), "cannon")


func speak(_line: String, _sound: AudioStreamWAV) -> void:
	pass


func fade(_much: float) -> void:
	pass


func unseen() -> bool:
	return not visible
