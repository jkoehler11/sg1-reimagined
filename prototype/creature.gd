extends CharacterBody3D
## What walks on more than two legs: Replicators and their queen. The shapes and moves are the disc's own; health, speed and how they fight follow the
## original's classes: they come as a swarm, all know when one is hit, and they bite at close range. The queen is only hurt from the front,
## and a Zat does nothing to her. Reetou cannot be seen: only O'Neill's torch, close enough and pointed at them, shows them, and only then a shot counts.
## A Reetou of his own side (team 0, mission 14) shows itself, does what the map's script tells it and fights only whom that names.

const Rubble := preload("res://rubble.gd")
const NOTICE := 0.8
const STAGGER := 0.7                                       # seconds the queen still stands after the last shot
const KINDS := {
	"replicator": {"health": 50.0, "speed": 3.5, "radius": 0.22, "high": 0.4, "size": 1.0, "reach": 1.3, "bite": 14.0, "every": 1.4, "sight": 40.0},
	"queen": {"health": 2600.0, "speed": 3.5, "radius": 1.2, "high": 2.6, "size": 1.0, "reach": 4.0, "bite": 110.0, "every": 1.6, "sight": 60.0},
	"reetou": {"health": 160.0, "speed": 3.75, "radius": 0.55, "high": 1.5, "size": 1.0, "reach": 2.2, "bite": 90.0, "every": 1.9, "sight": 40.0}}
const AHEAD := {"replicator": -PI / 2, "queen": PI}           # the disc's models look elsewhere than they walk: the small ones to the side, the queen back
const SOLE := {"replicator": -0.157, "queen": -1.67}         # how far their feet reach below the model's middle; tools/replicators.py measures it
const SHOWN := 1.6                                         # how long a Reetou stays to be seen after the light has left it

var main: Node3D
var file := "replicator"
var model: Node3D
var moves: AnimationPlayer
var form := {}
var swarm := []                                            # those who came together
var health := 50.0
var full := 50.0
var team := 1
var tag := ""
var kind := ""
var voice := ""
var arm_kind := ""
var set_ := "creature"
var person := ""
var script_of := ""
var combat_event := ""
var death_event := ""
var squad_place := -1
var alertness := 3
var crouched := false
var headless := true                                       # no shot at it counts as one in the head, however high it lands
var stunned := false
var fallen := false
var dead := 0.0
var down := 0.0
var seen := 0.0
var struck := Vector3.INF
var energy := false                                       # bolt.gd says so while its blow lasts
var look_point = null
var enemy: Node3D
var doll = null
var face = null
var path := PackedVector3Array()
var awake := false:
	set(v):
		if v and not awake:
			awake = true
			if combat_event:
				main.mission.fire(combat_event)
			for x in swarm:
				if is_instance_valid(x) and not x.awake:
					x.awake = true
		awake = v
var ordered: Node3D                                        # a friend fights only him
var mates := []
var gait := "walk"
var think := randf() * 0.4
var wait := 0.0
var busy := 0.0                                            # while a bite or a shot plays
var step_in := 0.0
var stuck := 0.0
var faded := 0.0
var lit := 0.0
var walk_ := "Walk"


func _ready() -> void:
	form = KINDS[file]
	if file != "reetou":
		Rubble.read(main, file)
	health = form["health"]
	full = health
	if team == 1:
		add_to_group("team1")
	add_to_group("people")
	collision_layer = 4
	collision_mask = 1 | 8 | 2 | 4 | 16 | main.HOLDS_FOES
	var c := CollisionShape3D.new()
	var ball := CapsuleShape3D.new()
	ball.radius = form["radius"]
	ball.height = maxf(form["high"], form["radius"] * 2.0)
	c.shape = ball
	c.position.y = ball.height / 2.0
	add_child(c)
	add_child(model)
	model.scale = Vector3.ONE * form["size"]
	model.rotation.y = AHEAD.get(file, 0.0)
	moves = model.find_children("*", "AnimationPlayer", true, false)[0]
	walk_ = "walk_fast" if file == "reetou" else "Walk"
	visible = file != "reetou" or team == 0
	for n in [walk_, "Idle"]:
		moves.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	moves.play("Idle")
	moves.advance(randf())
	model.position.y = -SOLE.get(file, main.bounds(model).position.y) * form["size"]      # its feet on the ground, wherever the model's middle is


func put(at: Vector3) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 5.0, 1))
	global_position = (hit["position"] if hit else at) + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	path = PackedVector3Array()


func face_way(heading: float) -> void:
	rotation.y = heading - PI / 2


func free_will() -> void:
	script_of = ""


func go(to: Vector3) -> void:
	path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, to, true)


## Walks there as its script says, and gives up when it takes far too long.
func travel(to: Vector3) -> void:
	var mine := script_of
	go(to)
	var patience: float = global_position.distance_to(to) / form["speed"] * 2.5 + 3.0
	while is_inside_tree() and health > 0 and script_of == mine and not path.is_empty():
		if not get_tree().paused:                                # behind the menu nobody walks, and nobody gives up
			patience -= get_physics_process_delta_time()
		if patience <= 0 or main.mission.scene_on and main.mission.skip:
			path = PackedVector3Array()
			if main.mission.scene_on:
				put(to)
			return
		await get_tree().physics_frame


## Its shot, where the script wants one: whoever of the other side stands there feels it.
func shoot(at: Vector3, _spread := 0.0) -> void:
	busy = 0.7
	moves.play("melee01", 0.1)
	main.say("reetoufire", middle(), -6.0, randf_range(0.95, 1.05), 0.0, 9.0)
	for x in get_tree().get_nodes_in_group("people"):
		if x.team != team and x.health > 0 and x.global_position.distance_to(at) < 2.0:
			x.hurt(form["bite"] * 0.5, (at - global_position).normalized(), self)
			return


## Gives itself up, as the script wants, and takes whom it was sent against with it.
func give_up() -> void:
	if is_instance_valid(ordered) and ordered.health > 0 and ordered.global_position.distance_to(global_position) < 10.0:
		ordered.hurt(100000.0, (ordered.global_position - global_position).normalized(), self)
	hurt(1e9, Vector3.UP)


func speak(_line: String, _sound: AudioStreamWAV) -> void:
	pass


func middle_high() -> float:
	return form["high"] * 0.5


func middle() -> Vector3:
	return global_position + Vector3.UP * middle_high()


func sees(who: Node3D) -> bool:
	return global_position.distance_to(who.global_position) < form["sight"] and main.clear(middle() + Vector3.UP * 0.3, who.global_position + Vector3.UP)


func choose() -> void:
	if team == 0:
		enemy = ordered if is_instance_valid(ordered) and ordered.health > 0 else null
		return
	var best := INF
	enemy = null
	for who in get_tree().get_nodes_in_group("team0"):
		if who.health <= 0 or who.get("stunned"):
			continue
		var d := global_position.distance_to(who.global_position)
		if d < best and (awake or sees(who)):
			best = d
			enemy = who


func play(name_: String, over := 0.15) -> void:
	if moves.has_animation(name_) and moves.current_animation != name_:
		moves.play(name_, over)


func _physics_process(delta: float) -> void:
	if dead > 0:
		dead -= delta
		if dead <= 0:
			queue_free()
		return
	velocity.y = 0.0 if is_on_floor() else velocity.y - 17.0 * delta
	if main.mission.scene_on or main.mission.over:
		velocity = Vector3(0, velocity.y, 0)
		play("Idle")
		move_and_slide()
		return
	if file == "reetou":
		light(delta)
	wait -= delta
	busy -= delta
	think -= delta
	if think <= 0 and main.may_search():
		think = 0.4 + randf() * 0.3
		choose()
		if enemy:
			awake = true
			path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, enemy.global_position, true)
	var to := Vector3.ZERO
	if enemy and is_instance_valid(enemy):
		var d := enemy.global_position - global_position
		var flat := Vector3(d.x, 0, d.z)
		if flat.length() < form["reach"] and absf(d.y) < 2.0:
			turn(flat, delta)
			if wait <= 0:
				bite()
		elif busy <= 0:
			while not path.is_empty() and Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < maxf(form["radius"], 0.3):
				path.remove_at(0)
			to = (path[0] - global_position if not path.is_empty() else d).slide(Vector3.UP).normalized()
			for x in swarm:                                     # they keep a little apart
				if is_instance_valid(x) and x != self and x.dead <= 0:
					var off: Vector3 = (global_position - x.global_position).slide(Vector3.UP)
					if off.length() < form["radius"] * 3.0 and off != Vector3.ZERO:
						to += off.normalized() * 0.5
			to = to.normalized()
	elif team == 0:                                           # on its way for the script
		while not path.is_empty() and Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < maxf(form["radius"], 0.3):
			path.remove_at(0)
		if not path.is_empty():
			to = (path[0] - global_position).slide(Vector3.UP).normalized()
		elif look_point != null:
			turn((look_point - global_position).slide(Vector3.UP), delta)
	velocity.x = move_toward(velocity.x, to.x * form["speed"], 14.0 * delta)
	velocity.z = move_toward(velocity.z, to.z * form["speed"], 14.0 * delta)
	var before := global_position
	move_and_slide()
	if to != Vector3.ZERO:
		turn(to, delta)
		if busy <= 0:
			play(walk_)
		stuck = stuck + delta if before.distance_to(global_position) < form["speed"] * delta * 0.2 else 0.0
		if stuck > 1.5:                                       # held by an edge: on to the next place of the way
			stuck = 0.0
			if path.size() > 1:
				path.remove_at(0)
		step_in -= delta
		if step_in <= 0:
			step_in = randf_range(0.35, 0.6)
			if file == "reetou":                                # all one has of them in the dark
				step_in = randf_range(0.9, 1.8)
				main.say("reetouclick%d" % randi_range(1, 3), global_position, -6.0, randf_range(0.95, 1.05), 0.0, 9.0)
			else:
				main.say("repstep%d" % randi_range(1, 3), global_position, -16.0 if file == "replicator" else -6.0, randf_range(0.95, 1.05), 0.0, 6.0)
	elif busy <= 0:
		play("Idle")
	if global_position.y < main.bottom:
		hurt(99999.0, Vector3.UP, null)


func turn(way: Vector3, delta: float) -> void:
	if way.length() > 0.01:
		rotation.y = rotate_toward(rotation.y, atan2(-way.x, -way.z), (8.0 if file == "replicator" else 2.5) * delta)


## Whether the torch is on it: within 20 m and 14 degrees, with nothing between.
func light(delta: float) -> void:
	lit -= delta
	var t: SpotLight3D = main.player.torch
	if main.player.torch_on and t.is_inside_tree():
		var to := middle() - t.global_position
		if to.length() < 20.0 and (-t.global_basis.z).angle_to(to) < 0.245 and main.clear(t.global_position, middle()):
			lit = SHOWN
	visible = lit > 0 or team == 0


func unseen() -> bool:
	return file == "reetou" and lit <= 0 and team == 1


func bite() -> void:
	wait = form["every"]
	if file == "queen":
		busy = 0.9
		moves.play("melee01", 0.1)
	elif file == "reetou":
		busy = 0.7
		moves.play("melee01", 0.1)
		main.say("reetoufire", middle(), -6.0, randf_range(0.95, 1.05), 0.0, 9.0)
		enemy.hurt(form["bite"], (enemy.global_position - global_position).normalized(), self)
		return
	main.say("repacidspray", middle(), -8.0, randf_range(0.95, 1.05), 0.0, 8.0)
	enemy.hurt(form["bite"], (enemy.global_position - global_position).normalized(), self)


## Before the camera it is thinned out, like everybody else.
func fade(much: float) -> void:
	if absf(much - faded) < 0.01 and (much > 0.0) == (faded > 0.0):
		return
	faded = much
	for m in main.meshes(model):
		m.set_instance_shader_parameter("gone", much)


func zapped(way: Vector3, by: Node3D) -> void:
	if file == "replicator":                                  # the queen does not even notice
		hurt(form["health"], way, by)


## Into its blocks. Says whether that is known of it.
func apart(power: float, way: Vector3, every := 1) -> bool:
	var r := Rubble.new()
	main.add_child(r)
	if r.begin(main, self, file, power, way, every):
		return true
	r.queue_free()
	return false


## The queen rears up once more, sparks run over her, and then she is only blocks.
func burst(way: Vector3) -> void:
	for n in 4:
		main.fx.spark(middle() + Vector3(randfn(0, 0.5), randfn(0.2, 0.4), randfn(0, 0.5)), Color(1.0, 0.8, 0.5))
		await get_tree().create_timer(STAGGER / 4.0, false).timeout
		if not is_inside_tree():
			return
	if apart(2.6, way):
		main.fx.flash(middle(), Color(1.0, 0.85, 0.6), 5.0, 0.25, 9.0)
		main.fx.chips(middle(), Vector3.UP, Color(0.30, 0.31, 0.33), 60, 0.05)
	model.hide()
	var at := middle()
	var all := main                                           # she is gone before the last of them has landed
	for n in 3:
		all.get_tree().create_timer(0.02 + n * 0.3, false).timeout.connect(func(): all.say("m01_rep_drop%d" % (n + 1), at, -1.0, randf_range(0.6, 0.8), 0.0, 14.0))


func hurt(amount: float, way: Vector3, by: Node3D = null) -> void:
	if dead > 0 or team == 0 and (by == main.player or by and by.get("team") == 0):      # a friend is not shot by friends
		return
	awake = true
	var at := struck if struck != Vector3.INF else middle()
	struck = Vector3.INF
	if file == "queen" and by and way.dot(-global_basis.z) > -0.3:      # from behind or the side it only sparks
		main.fx.spark(at, Color(0.9, 0.8, 0.5))
		return
	if file in ["replicator", "queen"] and energy:            # they drink what a staff or a Zat gives them; only bullets and blasts break them
		main.fx.spark(at, Color(1.0, 0.7, 0.35))
		return
	if unseen():                                              # a shot in the dark: it only shows for a moment
		lit = 0.5
		main.fx.spark(at, Color(0.5, 0.8, 1.0))
		return
	health -= amount
	main.fx.chips(at, -way, Color(0.07, 0.07, 0.08) if file == "replicator" else Color(0.42, 0.44, 0.47), 5, 0.03)
	if health > 0:
		if randf() < 0.3:
			main.say("reetouclick1" if file == "reetou" else "rephit%d" % randi_range(1, 2), at, -8.0, 1.0, 0.0, 8.0)
		return
	health = 0
	collision_layer = 0
	collision_mask = 1
	for g in ["team1", "people"]:
		if is_in_group(g):
			remove_from_group(g)
	if by and by.get("team") == 0 or by == main.player:
		main.kills += 1
	main.say(("reetoudeath%d" if file == "reetou" else "m01_rep_drop%d") % randi_range(1, 3), global_position, -5.0, randf_range(0.95, 1.05), 0.0, 9.0)
	if file == "queen":
		dead = STAGGER + 0.5
		moves.play("Death", 0.1)
		burst(way)
	elif file == "reetou":                                    # as in the original it bursts, but hurts nobody
		dead = 0.1
		hide()
		main.fx.flash(middle(), Color(0.5, 0.8, 1.0), 6.0, 0.3, 7.0)
		main.fx.smoke(middle(), Vector3.UP, Color(0.3, 0.36, 0.3, 0.4), 0.7, 9)
	else:                                                     # it falls apart into its blocks
		dead = 0.1
		if Rubble.many < 12 and apart(1.3, way, 2 if Rubble.many < 3 else 3):
			main.fx.chips(middle(), Vector3.UP, Color(0.07, 0.07, 0.08), 8, 0.03)
		else:
			main.fx.chips(middle(), Vector3.UP, Color(0.07, 0.07, 0.08), 32, 0.06)
		model.hide()
	if death_event and swarm.all(func(x): return not is_instance_valid(x) or x.health <= 0):
		main.mission.fire(death_event)
