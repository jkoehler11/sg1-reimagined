extends "res://body.gd"
## Everybody the player does not steer: Jaffa and other enemies, the squad, and people of the story.
## Health, sight, speed and weapons are the original's. How they decide when no script tells them is simpler than the original.

const SIGHT := 60.0
const NOTICE := 0.8
const STUN := 60.0
const TOUGH := 0.35                                       # the part of a hit that one of the squad takes
const WEAK := 0.35                                        # with less than this he is badly hurt
const REST := 6.0                                         # seconds without a hit after which he recovers

var person := ""                                          # whose model, and so whose face
var weapon: Node3D
var arm_kind := "staff"
var team := 1
var tag := ""
var kind := ""
var leads := ""                                            # the class of the squad he came with
var voice: String = ["lija", "meja", "heja"].pick_random()     # a Jaffa's: the original recorded a light, a medium and a heavy one
var death_event := ""
var own_event := ""                                       # at his own death, not at that of the last of his squad
var mates := []                                             # who came with him: in the later missions a squad reports its end once, when the last has fallen
var squad_place := -1                                       # of the player's own squad: which place beside the player
var fast := 3.75
var enemy: Node3D
var seen := 0.0
var combat_event := ""
var combat_script := ""
var awake := false:
	set(v):
		var fresh := v and not awake
		awake = v
		if fresh and combat_event:
			main.mission.fire(combat_event)
		if fresh and combat_script and health > 0:             # what the map has him do once he has seen somebody
			var what := combat_script
			combat_script = ""
			main.mission.give(self, what)
var think := 0.0
var look := 0.0
var ready_to_fire := 1.5
var firing := 0.0
var burst := 0
var alert_now := false
var cried := 0
var dead := 0.0
var down := 0.0
var since_hit := 100.0                                     # seconds since one of the squad was hit
var vanishing := -1.0
var fallen := false
var stunned := false                                        # by a Zat: the first hit does that, a second one kills
var shocked := 0.0                                         # how long the current still runs through
var jerk_in := 0.0
var full := 100.0
var ordered: Node3D                                         # whom to fire at, by order
var drill := Vector3.INF                                    # or a target, for a few seconds
var covering := false                                      # sent into cover by order
var called := 0.0                                          # called back from there: comes at once, even in a fight
var cover := Vector3.INF                                   # where that is, once it is found
var cover_low := true                                      # whether he can fire over it
var cover_way := Vector3.FORWARD                           # what it is a cover from
var cover_tries := 0
var squad_tag := ""
var sight := 60.0                                          # how far he sees and shoots
var holy := false                                          # a script wants him alive
var post: Node3D                                           # the cannon he sits at
var mode := ""                                             # how a script wants him to fight: "charge", "hold" or as he likes
var guard := []                                            # what he stays near, null for the player, and how near
var turned_ := false                                       # under a crystal's control
var shift := 0
var quiet := 0.0                                           # since the last enemy was seen


func _ready() -> void:
	add_to_group("team%d" % team)
	add_to_group("people")
	if team == 1:
		add_to_group("jaffa")
	collision_layer = 4 if team == 1 else 16
	collision_mask = 1 | 8 | (2 | 4 | 16 | main.HOLDS_FOES if team == 1 else main.HOLDS_TEAM)
	build(weapon, "weapon bone" if set_ in ["jaffa", "haaken"] else "bone weapon")
	for m in main.meshes(model) + (main.meshes(weapon) if weapon else []):
		m.layers = 2 | 4
	full = health
	face = Face.new(skeleton, main.content, person)
	look = randf() * 0.3
	alertness = 3


func sees(who: Node3D) -> bool:
	if global_position.distance_to(who.global_position) > sight:
		return false
	return main.clear(global_position + Vector3.UP * 1.6, who.global_position + Vector3.UP * (chest(who) if who.has_method("middle_high") else 0.9 if who.crouched else 1.3))


func choose() -> void:
	var best := INF
	enemy = null
	if is_instance_valid(ordered) and ordered.health > 0 and not ordered.get("stunned"):
		if sees(ordered):
			enemy = ordered
			return
	else:
		ordered = null
	for who in get_tree().get_nodes_in_group("team%d" % (1 - team)):
		if who.health <= 0 or who.get("stunned") or who.has_method("unseen") and who.unseen():
			continue
		var d := global_position.distance_to(who.global_position)
		if d < best and (d < 12.0 or -global_basis.z.dot(who.global_position - global_position) > -0.2 * d or awake) and sees(who):
			best = d
			enemy = who


func _physics_process(delta: float) -> void:
	velocity.y -= 9.5 * delta
	if vanishing >= 0:
		return
	if post and dead <= 0 and down <= 0:                       # he sits at a cannon and leaves the rest to it
		if is_instance_valid(post) and not post.broken:
			velocity = Vector3.ZERO
			stride(Vector2.ZERO, true)
			return
		post = null
	if dead > 0:
		dead -= delta
		if dead <= 0:                                             # the fallen stay, but not all of them for ever
			dead = 4.0
			var others := get_tree().get_nodes_in_group("fallen")
			if others.size() > 14 and others[0] == self and (not main.in_view(doll.middle()) or others.size() > 24):
				doll.queue_free()
				queue_free()
		return
	if down > 0:
		down -= delta
		if shocked > 0 and doll:
			shocked -= delta
			jerk_in -= delta
			if jerk_in <= 0:
				jerk_in = randf_range(0.05, 0.13)
				doll.jerk(clampf(shocked, 0.25, 1.0))
				if randf() < 0.3:
					main.fx.arcs(self, doll.middle())
		if down <= 0:
			health = health if stunned else full * 0.6
			stunned = false
			seen = 0.0
			ready_to_fire = 1.5
			get_up()
		return
	if rising > 0:
		velocity = Vector3(0, velocity.y, 0)
		move_and_slide()
		return
	if squad_place >= 0 and health < full:
		since_hit += delta
		if since_hit > REST:
			health = minf(health + full * 0.03 * delta, full)
	look -= delta
	if look <= 0:
		look = 0.25
		choose()
	quiet = 0.0 if enemy else quiet + delta
	if team == 0 and quiet > 8.0:
		awake = false
	var calm: bool = alertness < 2 or main.mission.scene_on
	if enemy and is_instance_valid(enemy) and not calm:
		seen += delta
		if seen > NOTICE and not awake:
			awake = true
			if team == 0:
				main.bark(self, "spotenemy", 0.8)
			if team == 1:
				main.shout(self)
	else:
		seen = maxf(seen - delta * 0.3, 0.0)
	var fighting: bool = awake and not calm
	if fighting and alertness >= 3 and script_of != "" and enemy:
		free_will()
	if covering and (script_of != "" or main.mission.scene_on):
		leave_cover()
	if script_of == "" and not main.mission.scene_on:
		decide(delta, fighting)
	var way := follow(delta)
	if firing > 0 and script_of == "":
		way *= 0.0
	hasten(way, delta)
	var close_by: bool = global_position.distance_squared_to(main.player.global_position) < 1600.0
	var aside := apart() if close_by else Vector3.ZERO
	if close_by and arm_kind == "staff" and (path.is_empty() or script_of == ""):
		aside = (aside + elbow_room()).limit_length(2.6)
	velocity += aside
	walk(delta)
	velocity -= Vector3(aside.x, 0, aside.z)
	if global_position.y < main.bottom:
		if squad_place >= 0:
			put(main.beside(squad_place))
		else:
			hurt(100000, Vector3.ZERO, null)
	var ahead := Vector3(velocity.x, 0, velocity.z)
	if fighting and enemy and is_instance_valid(enemy):
		ahead = enemy.global_position - global_position
	elif look_point != null and ahead.length() < 0.5:
		ahead = look_point - global_position
	if Vector2(ahead.x, ahead.z).length() > 0.3:
		turn_to(atan2(-ahead.x, -ahead.z), delta)
	aim_at = enemy.global_position + Vector3.UP * chest(enemy) if (arm_kind != "staff" and fighting and alert_now or firing > 0.05) and enemy and is_instance_valid(enemy) and enemy.health > 0 else Vector3.INF
	if drill != Vector3.INF:
		aim_at = drill
		turn_to(atan2(global_position.x - drill.x, global_position.z - drill.z), delta * 2.0)
	gaze = null if fighting else main.mission.whom(self)
	if firing > 0:
		firing -= delta
	elif fighting:
		attack(delta)
	var flat := Vector3(velocity.x + aside.x, 0, velocity.z + aside.z)
	var here := global_basis.inverse() * flat
	alert_now = firing > 0 or drill != Vector3.INF or (fighting or not relaxed()) and not blocked(1.5 if arm_kind == "staff" else 0.95, 1 | 2 | 16 if team == 0 else 1)
	stride(Vector2(here.x, here.z), alert_now)


func _process(delta: float) -> void:
	if dead <= 0 and down <= 0:
		finish(delta)


func shooting() -> bool:
	return firing > 0 or drill != Vector3.INF


## Without a fight and without a script that wants the weapon ready, it hangs low.
func relaxed() -> bool:
	return alertness < 2 or squad_place >= 0 and script_of == "" and not awake or gait == "walk"


func decide(delta: float, fighting: bool) -> void:
	think -= delta
	var p: CharacterBody3D = main.player
	if covering:
		if (global_position if cover == Vector3.INF else cover).distance_to(p.global_position) > main.COVER_REACH + 3.0:
			leave_cover()                                      # as in the original: whoever would stay too far behind comes along
		else:
			keep_cover()
			return
	if squad_place >= 0 and not turned_:
		var far := global_position.distance_to(p.global_position)
		called = maxf(called - delta, 0.0) if far > 4.0 else 0.0
		if far > 32.0 and not main.in_view(global_position):
			put(main.beside(squad_place))
		elif think <= 0 and (far > (11.0 if fighting and called <= 0 else 4.2) or not path.is_empty() and far > 2.8) and main.may_search():      # asked last: whoever has no need would take the turn of the others
			think = 0.3
			var his := Vector2(p.velocity.x, p.velocity.z).length()
			gait = "run"
			pace = INF if fighting or far > 11.0 else clampf(his + (far - 3.5) * 0.7, 1.5, 6.0)       # keeps up, instead of dashing and waiting
			crouched = false
			go(main.beside(squad_place))
		return
	if guard and think <= 0:
		var mid: Vector3 = p.global_position if guard[0] == null else guard[0]
		if global_position.distance_to(mid) > guard[1] and path.is_empty() and main.may_search():
			think = 1.0
			gait = "run"
			go(mid + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)))
			return
	if not fighting or think > 0 or mode == "hold" and enemy or not main.may_search():
		return
	think = randf_range(1.2, 2.8)
	if not enemy or not is_instance_valid(enemy):
		if team == 1 and global_position.distance_to(p.global_position) < 45.0:
			gait = "run"
			crouched = false
			go(p.global_position)
		return
	gait = "run"
	var to := enemy.global_position - global_position
	crouched = randf() < 0.25 and to.length() > 10.0
	if not crouched:
		var side := to.cross(Vector3.UP).normalized() * randf_range(-5, 5)
		go(global_position + side + to.normalized() * clampf(to.length() - (4.0 if mode == "charge" else 11.0), -3.0, 9.0 if mode == "charge" else 5.0))


## The crystals of the Haaken turn one of the team against the others until they break.
func turn_coat(on: bool) -> void:
	turned_ = on
	team = 1 if on else 0
	for g in ["team0", "team1"]:
		remove_from_group(g)
	add_to_group("team%d" % team)
	collision_layer = 4 if team == 1 else 16
	collision_mask = 1 | 8 | (2 | 4 | 16 | main.HOLDS_FOES if team == 1 else main.HOLDS_TEAM)
	awake = on
	enemy = null
	free_will()


## Who has no bone for a weapon never holds the one he was given, so it is in no scene and would stay in memory.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(weapon) and not weapon.get_parent():
		weapon.free()


## Takes another weapon into his hands.
func rearm(what: String) -> void:
	var kind_: String = {"staffweapon": "staff", "p90prototype": "p90", "zatgun": "zat", "shotgun": "p90", "goauldribbondevice": "ribbon", "sniperrifle": "p90", "kulldisruptor": "p90", "handoflight": "ribbon"}.get(what, "")
	if kind_ == "" or kind_ == arm_kind or person in ["haaken", "warrior", "leader", "kull_"]:
		return
	arm_kind = kind_
	if set_ == "jaffa" and kind_ == "zat":                      # a Jaffa keeps the staff in his hands: he has no moves for the other
		return
	var new_: String = {"ribbon": ""}.get(kind_, kind_)
	var hold: Node3D = null
	if weapon and is_instance_valid(weapon):
		hold = weapon.get_parent()
		hold.remove_child(weapon)
		weapon.queue_free()
	weapon = main.copy_of(new_) if new_ else null
	set_ = main.Kinds.moves_of(person, new_)
	staff_ = null
	barrel_bone = -1
	barrel_sign = 0
	soften()
	arms.stop()
	if weapon and hold:
		hold.add_child(weapon)
		for m in main.meshes(weapon):
			m.layers = 2 | 4
		long_one(weapon)
	skins = []


## Goes about between places near a point as long as no other script comes and nobody disturbs him.
func wander(mid: Variant, far: float) -> void:
	shift += 1
	var mine := shift
	var home: Vector3 = mid if mid != null else global_position
	var map := get_world_3d().navigation_map
	while is_inside_tree() and dead <= 0 and shift == mine and not awake and not main.mission.over:
		if script_of == "" or path.is_empty():
			gait = "walk"
			go(NavigationServer3D.map_get_closest_point(map, home + Vector3(randf_range(-far, far), 0, randf_range(-far, far)) * 0.7))
		await get_tree().create_timer(randf_range(3.0, 7.0), false).timeout


## Vehicles are not on the walking net: a way that leads through one is bent round it, on the shorter side that can be walked.
func go(to: Vector3) -> void:
	super(to)
	if squad_place < 0:
		return
	var map := get_world_3d().navigation_map
	for c in main.cars:
		var r: float = c.long * 0.5 + 0.7
		var mid := Vector2(c.global_position.x, c.global_position.z)
		if absf(c.global_position.y - global_position.y) > 4.0 or Vector2(to.x, to.z).distance_to(mid) < r:
			continue
		var all := PackedVector3Array([global_position])
		all.append_array(path)
		var first := -1
		var last := -1
		for i in all.size() - 1:
			var a := Vector2(all[i].x, all[i].z)
			var b := Vector2(all[i + 1].x, all[i + 1].z)
			if Geometry2D.get_closest_point_to_segment(mid, a, b).distance_to(mid) < r - 0.1:
				first = i if first < 0 else first
				last = i + 1
		if first < 0:
			continue
		var begin := Vector2(all[first].x, all[first].z) - mid
		var end := Vector2(all[last].x, all[last].z) - mid
		var turn := begin.angle_to(end)
		for way in [turn, turn - signf(turn) * TAU]:
			var bend := PackedVector3Array()
			var n := maxi(ceili(absf(way) / 0.6), 2)
			for k in range(0 if begin.length() < r else 1, n + 1 if end.length() < r else n):
				var at := mid + begin.normalized().rotated(way * k / n) * r
				var on := NavigationServer3D.map_get_closest_point(map, Vector3(at.x, global_position.y, at.y))
				if Vector2(on.x, on.z).distance_to(at) > 0.6 or absf(on.y - global_position.y) > 2.5:
					bend.clear()
					break
				bend.append(on)
			if not bend.is_empty():
				path = all.slice(1, first + 1) + bend + all.slice(last)
				break


## Into the nearest cover, by order. Says whether there is one; without it he goes down where he stands, as in the original.
func take_cover() -> bool:
	covering = true
	cover = Vector3.INF
	cover_tries = 0
	path = PackedVector3Array()
	var found: Dictionary = await main.shelter(self)
	if not covering:
		return false
	cover = found.get("at", global_position)
	cover_low = found.get("low", true)
	cover_way = found["way"]
	think = 0.0
	return found.has("at")


func leave_cover() -> void:
	covering = false
	cover = Vector3.INF
	look_point = null
	crouched = false
	think = 0.0


## Runs there, stays down, and comes up only to fire.
func keep_cover() -> void:
	if cover == Vector3.INF:
		return
	var gap := cover - global_position
	if Vector2(gap.x, gap.z).length() > 0.7:
		crouched = false
		if path.is_empty() and think <= 0 and main.may_search():
			think = 0.5
			cover_tries += 1
			gait = "run"
			pace = INF
			if cover_tries > 6:                                  # no way there
				cover = global_position
			else:
				go(cover)
		return
	path = PackedVector3Array()
	look_point = global_position + cover_way * 6.0
	var up: bool = drill != Vector3.INF or firing > 0 or awake and enemy != null and is_instance_valid(enemy) and ready_to_fire < 0.5
	crouched = cover_low and not up


## An order of the player: at an enemy until he falls, at a target a few rounds.
func order(foe: Node3D, at: Vector3) -> void:
	if health <= 0 or down > 0:
		return
	if foe:
		ordered = foe
		awake = true
		seen = NOTICE
		look = 0.0
		return
	drill = at
	await get_tree().create_timer(0.7 + randf() * 0.4, false).timeout
	for n in (2 if arm_kind == "staff" else 9):
		if health > 0 and drill != Vector3.INF:
			shoot(at, 0.08)
		await get_tree().create_timer(1.3 if arm_kind == "staff" else 0.13 if n % 3 < 2 else 0.6, false).timeout
	drill = Vector3.INF


## How high the middle of somebody is. Creatures say so themselves.
func chest(who: Node3D) -> float:
	return who.middle_high() if who.has_method("middle_high") else 0.6 if who.crouched else 1.05


func attack(delta: float) -> void:
	ready_to_fire -= delta
	if not enemy or not is_instance_valid(enemy) or enemy.health <= 0 or seen < NOTICE or ready_to_fire > 0 or arm_kind == "":
		return
	var at := enemy.global_position + Vector3.UP * chest(enemy)
	if arm_kind in ["haaken", "kull", "zat", "ribbon"]:
		if burst <= 0:
			burst = randi_range(2, 4) if arm_kind != "zat" and arm_kind != "ribbon" else 1
		burst -= 1
		ready_to_fire = 0.32 if burst > 0 else randf_range(1.5, 2.8)
		firing = 0.3
		at += enemy.velocity * global_position.distance_to(at) / 40.0 * randf_range(0.0, 0.8)
		shoot(at, 0.34)
		return
	if arm_kind == "staff":
		ready_to_fire = randf_range(1.5, 3.0) if team == 1 else randf_range(2.0, 3.6)
		firing = 0.45
		at += enemy.velocity * global_position.distance_to(at) / 12.0 * randf_range(0.0, 0.8)
		shoot(at, 0.32)
	else:
		if burst <= 0:
			burst = randi_range(3, 6)
		burst -= 1
		ready_to_fire = 0.12 if burst > 0 else randf_range(1.2, 2.4)
		shoot(at, 0.6 if chest(enemy) > 0.5 else 0.22)      # at what is as low as a Replicator they aim with more care


func shoot(at: Vector3, miss: float) -> void:
	at += Vector3(randfn(0, miss), randfn(0, miss * 0.6), randfn(0, miss))
	var from := global_position + Vector3.UP * (0.85 if crouched else 1.3) - global_basis.z * 0.9
	if not main.clear(global_position + Vector3.UP * 1.3, from):
		return
	var fires: String = find_move(SETS[set_]["fire"])
	gesture(SETS[set_]["fire"], 0.7 if set_ == "jaffa" else 1.0, set_ != "p90" or not arms.is_playing() or arms.current_animation != fires)      # the first shot of a burst comes out of whatever the arms did; between shots there is no time to blend
	if arm_kind in ["haaken", "kull", "zat", "ribbon"]:
		var tip: Vector3 = barrel_mouth() if barrel_bone >= 0 and arm_kind != "kull" else from
		if arm_kind == "kull" and parts.has("bip01 r hand"):       # out of the weapon on his arm
			tip = skeleton.global_transform * skeleton.get_bone_global_pose(parts["bip01 r hand"]).origin - global_basis.z * 0.3
		if not main.clear(global_position + Vector3.UP * 1.3, tip):
			tip = from
		main.bolt(self, tip, (at - tip).normalized(), "drone" if arm_kind == "ribbon" else arm_kind)
		return
	if arm_kind == "staff":
		await get_tree().create_timer(0.13, false).timeout      # until the staff is level
		if health <= 0:
			return
		var tip := barrel_mouth() if barrel_bone >= 0 and raised > 0.5 else from
		if not main.clear(global_position + Vector3.UP * 1.3, tip):
			tip = from
		main.bolt(self, tip, (at - tip).normalized())
	else:
		main.bullet(self, barrel_mouth() if barrel_bone >= 0 and raised > 0.5 else from, from, (at - from).normalized(), 8.0, 60.0)
		main.say("P90firetail", from, -7.0, randf_range(1.0, 1.15), 0.0, 12.0)


## How hard one is pushed: a bullet hardly, a staff's blast much, a car most.
func force(amount: float, by: Node3D) -> float:
	if amount >= 900.0:
		return 520.0
	if by and (by.get("arm_kind") == "staff" or by.get("arm_now") == "staff"):
		return 190.0
	return 55.0


## Hit by a Zat. As in the original: once stuns, for a minute; whoever is hit again while lying there dies.
func zapped(way: Vector3, by: Node3D) -> void:
	if person == "kull_" or holy or person == "leader":         # his armour swallows it
		main.fx.arcs(self, global_position + Vector3.UP)
		awake = true
		return
	if dead > 0:
		vanish()
		return
	if down > 0 and not stunned:
		return
	if stunned:
		hurt(9999.0, way, by)
		return
	stunned = true
	down = STUN
	shocked = 1.8
	jerk_in = 0.0
	firing = 0.0
	burst = 0
	path = PackedVector3Array()
	arms.stop()
	awake = true
	enemy = null
	collapse(way * 40.0)
	doll.open_to_shots(true)


## Shot by O'Neill in the tutorial: out of it until the checkpoint is loaded.
func fall(way: Vector3) -> void:
	fallen = true
	stunned = true
	down = 1000.0
	path = PackedVector3Array()
	arms.stop()
	collapse(way * 60.0)


## The third hit, as in the series: nothing is left. The weapon stays, it is no part of the body.
func vanish() -> void:
	if vanishing >= 0 or not doll:
		return
	vanishing = 0.0
	remove_from_group("fallen")
	for k in doll.limbs:
		doll.limbs[k]["body"].collision_layer = 0
	if doll.weapon and is_instance_valid(doll.weapon):
		var left: Node3D = doll.weapon
		main.leave(left, doll)
		doll.weapon = null
		doll.held = null
		skins = main.meshes(holder)
	doll.jerk(1.0)
	while vanishing < 1.0:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		vanishing += get_process_delta_time() / 1.1
		jerk_in -= get_process_delta_time()
		if jerk_in <= 0 and vanishing < 0.75:
			jerk_in = 0.16
			main.fx.arcs(self, doll.middle())
			main.fx.streaks(doll.middle(), Vector3.UP, 8, 1.6, 0.7, Color(0.7, 1.4, 3.2))
		fade(smoothstep(0.15, 1.0, vanishing))
	doll.queue_free()
	queue_free()


func hurt(amount: float, way: Vector3, by: Node3D) -> void:
	if dead > 0 or down > 0 and not stunned or alertness == 0 and squad_place >= 0:
		return
	if holy and health - amount * (0.5 if squad_place >= 0 else 1.0) <= 0:
		health = maxf(health, 1.0)
		awake = true
		return
	if person == "kull_":                                       # hardly anything goes through that armour
		main.fx.spark(struck if struck != Vector3.INF else global_position + Vector3.UP * 1.3, Color(0.8, 0.85, 1.0))
	if post and is_instance_valid(post) and health - amount <= 0:
		post.leave()
	if squad_place >= 0:                                       # when one of them falls all is lost, so they stand more, and most when little is left
		amount *= TOUGH * (0.55 if health < full * WEAK else 1.0)
		since_hit = 0.0
		if health >= full * WEAK and health - amount < full * WEAK and health > amount:
			main.note(main.full_name(tag) + " is badly hurt", 3.0)
	health -= amount
	awake = true
	seen = NOTICE
	if health > 0 and stunned:
		return
	if health > 0:
		if team == 0:
			main.bark(self, "wounded", 0.5)
		elif randf() < 0.3 and Time.get_ticks_msec() - cried > 1500:
			cried = Time.get_ticks_msec()
			main.say(main.cry(voice, "wounded"), global_position, -5.0, 1.0, 0.0, 9.0, "Voice")
		if by and enemy == null:
			look_point = by.global_position
		return
	arms.stop()
	path = PackedVector3Array()
	if squad_place >= 0:
		health = 0
		var lost: bool = main.lose(self)
		down = 1e9 if lost else 8.0
		if OS.has_environment("SG1_TEST"):
			print("piece fallen: ", tag, " at ", global_position.snappedf(0.1), " by ", by.get("arm_kind") if by else null)
		leave_cover()
		collapse(way * force(amount, by))
		main.note(main.full_name(tag) + " is down", 2.5)
		main.bark(main.player, "mandown_" + {"carter": "ca", "tealc": "te", "jackson": "ja"}.get(String(tag).to_lower(), "x"))
		return
	dead = 6.0
	health = 0
	for g in get_groups():
		remove_from_group(g)
	collision_layer = 0
	add_to_group("fallen")
	if stunned and doll:
		doll.open_to_shots(false)
		doll.shove(way * force(minf(amount, 100.0), by))
	else:
		collapse(way * force(amount, by))
	stunned = false
	down = 0.0
	doll.open_to_shots(false)
	main.let_lie(self)
	main.mission.fire(own_event)
	if not mates.any(func(w): return is_instance_valid(w) and w != self and w.health > 0):
		main.mission.fire(death_event)
	if team == 1:
		main.kills += 1
		if by and by != main.player and by.get("team") == 0:
			main.bark(by, "enmykilld", 0.5)
		main.fought += 1
		if main.fought >= 3 and Time.get_ticks_msec() - main.cleared > 45000 and not get_tree().get_nodes_in_group("team1").any(func(e): return e != self and e.awake and e.health > 0):
			main.fought = 0                                       # a real fight is over, and it was not said just now
			main.cleared = Time.get_ticks_msec()
			main.bark_wait = minf(main.bark_wait, 0.0)
			main.bark(main.squad.pick_random() if main.squad else main.player, "allenmykilld", 0.8)
		main.say(main.cry(voice, "dying"), global_position, -5.0, 1.0, 0.0, 10.0)
