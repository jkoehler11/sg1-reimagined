extends Node
## The devices of the later missions: turrets, ships, panels to hack, writing to decipher, puzzles of buttons, force fields, explosives, card readers, the Haaken's pods and
## crystals, ladders, water, trains and whatever rides on something else. How each of them behaves is the original's; mission.gd hands them over by class.

const Kinds := preload("res://kinds.gd")
const Mission := preload("res://mission.gd")
const NEAR := 2.6

var main: Node3D
var ridden := {}                                           # what rides on something: by name, on what and where there
var carriers := {}                                         # what others may ride on, by tag
var turrets := {}
var flyers := []
var volumes := []
var pods := {}
var crystals := {}
var puzzles := []
var trains := []
var work := {}                                             # what he hacks or deciphers now
var progress := {}
var shakes := []
var swim := false
var climb := false
var hurt_wait := 0.0
var pressed := 0.0
var doors := []
var shocking := {}


func begin() -> void:
	var m: Node = main.mission
	for a in main.actors.values():
		var p: Dictionary = a["properties"]
		var at: Vector3 = main.place(p.get("Location", [0, 0, 0]))
		var tag := String(p.get("Tag", "")).to_lower()
		match String(a["class"]).to_lower():
			"staffcannon", "m60turretemplacement":
				turret(a, at)
			"deathglider", "alkeshbomber":
				var f := flyer("glider" if a["class"] == "DeathGlider" else "alkesh", at, main.heading(p.get("Rotation", [0, 0, 0])), 1, String(p.get("Tag", "")))
				f.death_event = String(p.get("Event", ""))
				f.visible = not p.get("bHidden", false)
				f.set_meta("shoot", p.get("bCollideActors", true))
				if p.get("bTurretActive", false):
					f.arm(true)
				if not p.get("bCollideActors", true) or f.file == "glider" and not p.has("Event"):
					f.side(0)
					f.collision_layer = 0
				if p.get("AIScriptTag"):
					later(func(): m.give(f, String(p["AIScriptTag"])))
				m.state[a["name"]]["node"] = f
			"hackingpawn", "hackingpawnforbot", "decipheringpawn":
				var deciphers: bool = a["class"] == "DecipheringPawn"
				if not p.get("StaticMesh") and not p.get("bHidden", false):
					var panel: Node3D = put_model("fresco" if deciphers else "hackpanel", at, p)
					m.state[a["name"]]["node"] = panel
				m.state[a["name"]]["on"] = p.get("bEnabled", true)
				p["InteractionText"] = "decipher the writing" if deciphers else "hack the panel"
				if a["class"] != "HackingPawnForBot":
					m.switches.append(a)
			"c4mission":
				m.state[a["name"]]["on"] = p.get("bInitiallyActive", true)
				p["InteractionText"] = said(p, "to plant C4")
				m.state[a["name"]]["node"] = put_model("c4", at, p)
				m.state[a["name"]]["node"].visible = false
				m.switches.append(a)
			"alarmpanel":
				p["InteractionText"] = "use the alarm"
				m.switches.append(a)
			"dialhomedevice":                                  # only where a script waits for it: elsewhere the team or a scene opens the gate
				if p.get("DialCompleteEvent") and not p.get("bForceDiallingError", false):
					p["InteractionText"] = "dial the gate"
					m.switches.append(a)
			"sgc_securityreader":
				if String(p.get("SecurityDoorTag", "None")) != "None":
					p["InteractionText"] = "swipe your card"
					p["bTriggerOnceOnly"] = false
					m.switches.append(a)
			"skinswapusetrigger":
				m.state[a["name"]]["on"] = false
				m.switches.append(a)
			"puzzletrigger":
				puzzle(a)
			"puzzlemover":
				for x in main.movers.get(tag, []):
					x["puzzle"] = true
			"se_advexplosivemeshactor", "explosivestaticmeshactor", "destructableactor":
				explosive(a)
			"sgc_destructiblesecuritydoor":
				strong_door(a)
			"haakenpod":
				pod(a, at)
			"mindcontrolcrystal":
				crystal(a, at)
			"forcefield":
				if main.nodes.has(a["name"]):
					field(a["name"], p.get("bEnabled", true))
			"train":
				train(a, at)
			"teleporter":
				if p.get("URL"):
					m.zones.append({"actor": a, "at": at, "wide": 1.0, "tall": 2.0, "in": false})
			"autosavecheckpoint":
				m.zones.append({"actor": a, "at": at, "wide": p.get("CollisionRadius", 40.0) / 100.0 + 0.4, "tall": p.get("CollisionHeight", 40.0) / 100.0 + 1.4, "in": false})
			"se_animatedactor":
				if not main.brief:                              # there the people are those of the scene
					still_person(a, at)
			"autodoor":
				doors.append({"tag": String(p.get("DoorTag", "")).to_lower(), "at": at})
		if String(a["class"]) in ["SGC_SecurityDoor", "SGC_DestructibleSecurityDoor"] and not p.get("bInitiallyLocked", false):
			later(func():
				for x in main.movers.get(tag, []):
					if x["name"] == a["name"] and not x["open"]:
						main.swing(x, true), 1.0)
	for v in volumes_of():
		volumes.append(v)
	riders()


func later(what: Callable, time := 0.4) -> void:
	await get_tree().create_timer(time, false).timeout
	while not main.begun:
		await get_tree().process_frame
	if not main.mission.over:
		what.call()


func said(p: Dictionary, otherwise: String) -> String:
	return String(p.get("InteractionText", otherwise)).trim_prefix("to ").strip_edges()


func put_model(file: String, at: Vector3, p: Dictionary) -> Node3D:
	var n: Node3D = main.copy_of(file)
	main.add_child(n)
	var s: Array = p.get("DrawScale3D", [1, 1, 1])
	var k: float = p.get("DrawScale", 1.0)
	n.global_transform = Transform3D(main.turned(p.get("Rotation", [0, 0, 0])) * Basis.from_scale(Vector3(s[0], s[2], s[1]) * k), at)
	var off: Array = p.get("PrePivot", [0, 0, 0])
	n.global_position -= n.global_basis * main.place(off)
	for m in main.meshes(n):
		m.layers = 1
		m.extra_cull_margin = 5.0
	return n


# ---- what rides on something

func riders() -> void:
	for a in main.actors.values():
		var p: Dictionary = a["properties"]
		var on := String(p.get("AttachTag", "")).to_lower()
		if on in ["", "none"] or not p.has("Location"):
			continue
		var by := carrier(on)
		if by == null:
			continue
		var name_: String = a["name"]
		var n: Node3D = null
		if main.nodes.has(name_):
			if String(a["class"]) in ["Mover", "PuzzleMover"] and main.movers.has(on):
				continue                                         # those are joined by main.gd
			n = main.nodes[name_][1]
			if main.nodes[name_][0].get_parent() != n:
				main.nodes[name_][0].reparent(n)
		elif main.mission.state[name_].has("node"):
			n = main.mission.state[name_]["node"]
		elif main.loops.has(name_):
			n = main.loops[name_]
		if n and n != by and not by.is_ancestor_of(n) and not n.is_ancestor_of(by):
			n.reparent(by)
			for x in main.movers.get(String(p.get("Tag", "")).to_lower(), []):
				if x["body"] == n:
					x["home"] = n.position
		ridden[name_] = [by, by.global_transform.affine_inverse() * Transform3D(main.turned(p.get("Rotation", [0, 0, 0])), main.place(p["Location"]))]
	for z in main.mission.zones + main.mission.objectives:
		if ridden.has(z["actor"]["name"]):
			z["rides"] = true


func carrier(tag: String) -> Node3D:
	if carriers.has(tag):
		return carriers[tag] if is_instance_valid(carriers[tag]) else null      # it may be gone by now, shot down
	var out: Node3D = null
	if main.movers.has(tag):
		out = main.movers[tag][0]["body"]
	else:
		for f in flyers:
			if f.tag.to_lower() == tag:
				out = f
		for c in main.cars:
			if String(c.get_meta("tag", "")).to_lower() == tag:
				out = c
		for a in main.tagged(tag):
			if out == null and main.nodes.has(a["name"]):
				out = main.nodes[a["name"]][1]
			elif out == null and String(a["class"]) in ["AmbientSound", "LookTarget"]:      # nothing to be seen: a point that a scene moves
				out = Node3D.new()
				main.add_child(out)
				out.global_transform = Transform3D(main.turned(a["properties"].get("Rotation", [0, 0, 0])), main.place(a["properties"]["Location"]))
				main.mission.state[a["name"]]["node"] = out
	carriers[tag] = out
	return out


## Where an actor of the map is now.
func where(a: Dictionary) -> Vector3:
	if ridden.has(a["name"]) and is_instance_valid(ridden[a["name"]][0]):
		var r: Array = ridden[a["name"]]
		return (r[0].global_transform * r[1]).origin
	var s: Dictionary = main.mission.state.get(a["name"], {})
	if s.has("node") and is_instance_valid(s["node"]):
		return s["node"].global_position
	if main.nodes.has(a["name"]) and main.nodes[a["name"]][1] is AnimatableBody3D:
		return main.nodes[a["name"]][1].global_position
	return main.place(a["properties"].get("Location", [0, 0, 0]))


## The thing itself that a scene moves about.
func thing(name_: String) -> Node3D:
	if main.nodes.has(name_):
		return main.nodes[name_][1]
	var s: Dictionary = main.mission.state.get(name_, {})
	if s.get("node") and is_instance_valid(s["node"]):
		return s["node"]
	for c in main.cars:
		if c.get_meta("name", "") == name_:
			return c
	if main.actors.has(name_):
		return carrier(String(main.actors[name_]["properties"].get("Tag", "")).to_lower())
	return null


# ---- ships and guns

func flyer(file: String, at: Vector3, heading: float, team: int, tag: String) -> Node3D:
	var f := AnimatableBody3D.new()
	f.set_script(load("res://flyer.gd"))
	f.main = main
	f.file = file
	f.model = main.copy_of(file)
	f.team = team
	f.tag = tag
	main.add_child(f)
	f.global_position = at
	f.face_way(heading)
	flyers.append(f)
	if tag:
		main.people[tag.to_lower()] = f
	return f


func turret(a: Dictionary, at: Vector3) -> Node3D:
	var p: Dictionary = a["properties"]
	var t := StaticBody3D.new()
	t.set_script(load("res://turret.gd"))
	t.main = main
	t.file = "m60" if String(a["class"]).begins_with("M60") else "cannon"
	t.model = main.copy_of(t.file)
	t.tag = String(p.get("Tag", ""))
	t.rotation.y = main.heading(p.get("Rotation", [0, 0, 0])) - PI / 2
	t.enter_event = String(p.get("EventEnterVehicle", ""))
	t.exit_event = String(p.get("EventExitVehicle", ""))
	main.add_child(t)
	t.global_position = main.floor_under(at)
	turrets[a["name"]] = t
	if p.get("bHidden", false):
		t.hide()
		t.collision_layer = 0
	return t


func turret_by(tag: String) -> Node3D:
	for t in turrets.values():
		if is_instance_valid(t) and t.tag.to_lower() == tag.to_lower():
			return t
	return null


func near_turret(at: Vector3) -> Node3D:
	for t in turrets.values():
		if is_instance_valid(t) and not t.broken and t.visible and t.gunner == null and t.global_position.distance_to(at) < 2.4:
			return t
	return null


## A script brings something to its own place: a cannon that is set up, gliders that fly past.
func spawn(a: Dictionary, p: Dictionary) -> void:
	var cls := Mission.object(p.get("actorClass", p.get("ActorClass"))).to_lower()
	var home: Vector3 = where(a) if a["properties"].has("Location") else Vector3.ZERO
	var r: Array = a["properties"].get("Rotation", [0, 0, 0])
	var off: Vector3 = main.turned(r) * main.place(p.get("LocationOffset", [0, 0, 0]))
	var turn: Array = main.plus(r, p.get("RotationOffset", [0, 0, 0]))
	var tag := String(p.get("ActorTag", ""))
	var facing: float = main.heading(turn)
	if ridden.has(a["name"]) and is_instance_valid(ridden[a["name"]][0]):
		var way: Vector3 = (ridden[a["name"]][0].global_transform * ridden[a["name"]][1]).basis.x
		facing = atan2(-way.z, way.x)
	if cls.contains("staffcannon"):
		var made := {"name": "%s_%s" % [a["name"], tag], "class": "StaffCannon", "properties": {"Tag": tag, "Rotation": turn}}
		var t := turret(made, home + off)
		if tag:
			main.mission.by_tag.get_or_add(tag.to_lower(), []).append(made)
			main.mission.state[made["name"]] = {"on": true, "used": false, "count": 0, "node": t}
	elif cls.contains("deathglider") or cls.contains("alkesh") and not cls.contains("turret"):
		var f := flyer("glider" if cls.contains("glider") else "alkesh", home + off, facing, 1, tag)
		f.by_itself = true
		f.life = 16.0
		main.say("glider_flyby%d" % randi_range(1, 5), home + off, 2.0, 1.0, 0.0, 60.0)


# ---- what he does with his hands

## Whether one of the original's things to use is one of these.
func used(a: Dictionary) -> bool:
	var p: Dictionary = a["properties"]
	var s: Dictionary = main.mission.state[a["name"]]
	match String(a["class"]).to_lower():
		"hackingpawn", "decipheringpawn":
			begin_work(a)
		"c4mission":
			plant(a)
		"dialhomedevice":
			s["used"] = true
			dial(a)
		"alarmpanel":
			s["alarm"] = not s.get("alarm", false)
			s["used"] = true
			main.say("consoleactivate", where(a))
			if s["alarm"]:
				main.mission.fire(p.get("Event", ""))
				var loud := Mission.object(p.get("AlarmLoopSound")).get_extension().to_lower()
				if loud:
					main.loop_at(a["name"], loud, where(a), 25.0, -10.0)
		"sgc_securityreader":
			main.say("accessgranted", where(a), -6.0)
			var tag := String(p["SecurityDoorTag"]).to_lower()
			var leaves: Array = main.movers.get(tag, [])
			var opens := not leaves.all(func(x): return x["open"])      # both halves do the same, even when one was left behind
			for x in leaves:
				if not x.get("moving", false) and x["open"] != opens:
					main.swing(x, opens)
			main.mission.fire(p.get("Event", ""))
		"skinswapusetrigger":
			s["used"] = true
			s["on"] = false
			main.mission.fire(p.get("Event", ""))
			main.say("glassbreak", where(a))
			if main.nodes.has(a["name"]):
				main.fx.chips(where(a), Vector3.UP, Color(0.6, 0.75, 0.8), 24, 0.05)
		_:
			return false
	return true


## Seven signs, one after the other; whoever walks away in between begins again.
func dial(a: Dictionary) -> void:
	var p: Dictionary = a["properties"]
	for n in 7:
		if main.mission.over or not is_instance_valid(main.player):
			return
		if main.player.global_position.distance_to(where(a)) > NEAR + 2.5 or main.player.dead > 0:
			main.note("Dialling stopped", 2.0)
			main.mission.state[a["name"]]["used"] = false
			return
		main.say("dhdfinal" if n == 6 else "dhd%d" % (n % 3 + 1), where(a), -4.0)
		main.note("Chevron %d %s" % [n + 1, "locked" if n == 6 else "encoded"], 1.4)
		if n < 6:
			await get_tree().create_timer(maxf(p.get("ChevronDialTime", 1.0), 0.4), false).timeout
	main.mission.fire(p["DialCompleteEvent"])


func times(p: Dictionary) -> float:
	return p.get("DecipheringTime", p.get("HackingTime", 10.0))


func begin_work(a: Dictionary) -> void:
	if work:
		return
	work = a
	var p: Dictionary = a["properties"]
	fire_all(p, "StartEvent" if p.has("DecipheringTime") or a["class"] == "DecipheringPawn" else "HackStartEvent")
	main.say(Mission.object(p.get("HackStartSound", "Sound'x.decipherend'")).get_extension().to_lower(), where(a), -8.0)
	main.loop_at("work", "decipherloop" if a["class"] == "DecipheringPawn" else "m12_hackcomputerloop", where(a), 6.0, -14.0)


func fire_all(p: Dictionary, key: String) -> void:
	for n in ["", "[1]", "[2]", "[3]"]:
		if p.get(key + n):
			main.mission.fire(p[key + n])


## He has to stay with it; if he leaves, what is done stays done.
func go_on(delta: float) -> void:
	var p: Dictionary = work["properties"]
	var deciphers: bool = work["class"] == "DecipheringPawn"
	var done: float = progress.get(work["name"], 0.0) + delta
	progress[work["name"]] = done
	var part := clampf(done / maxf(times(p), 0.1), 0.0, 1.0)
	main.hud["use"].text = "%s  %d %%" % ["DECIPHERING" if deciphers else "HACKING", int(part * 100.0)]
	if part >= 1.0:
		var a := work
		stop_work()
		main.mission.state[a["name"]]["used"] = true
		main.say("m15_hackcomputercomplete", where(a), -6.0)
		fire_all(p, "CompleteEvent" if deciphers else "HackCompleteEvent")
	elif not main.mission.in_reach(work, NEAR + 1.4) or main.player.dead > 0 or main.mission.scene_on:
		fire_all(p, "QuitEvent" if deciphers else "HackQuitEvent")
		stop_work()


func stop_work() -> void:
	main.stop_loop("work")
	work = {}


## A panel that one of the team works at.
func bot_hacks(who: Node3D, tag: String) -> void:
	for a in main.tagged(tag):
		var p: Dictionary = a["properties"]
		await who.travel(where(a) if where(a).distance_to(who.global_position) > 2.0 else who.global_position)
		who.look_point = where(a)
		fire_all(p, "HackStartEvent")
		var left := times(p)
		while left > 0 and is_instance_valid(who) and not main.mission.over:
			who.gesture("hack_move02", 1.0)
			var bit := minf(left, 2.0)
			await get_tree().create_timer(bit, false).timeout
			left -= bit
		main.mission.state[a["name"]]["used"] = true
		fire_all(p, "HackCompleteEvent")
		return


func plant(a: Dictionary) -> void:
	var p: Dictionary = a["properties"]
	var s: Dictionary = main.mission.state[a["name"]]
	s["used"] = true
	if s.has("node"):
		s["node"].visible = true
	main.say("c4putdown", where(a), -4.0)
	fire_all(p, "ActivateEvent")
	if p.get("bNoCountDown", false):
		return
	var left := float(p.get("ExplodeTimer", 10))
	while left > 0 and not main.mission.over:
		main.note("C4: %d" % ceili(left), 1.1)
		main.say("c4preexplosionbeep", where(a), -8.0)
		await get_tree().create_timer(minf(left, 1.0), false).timeout
		left -= 1.0
	blast(where(a), 5.0, 600.0, main.player)
	for n in get_tree().get_nodes_in_group("breaks"):
		if n.global_position.distance_to(where(a)) < 5.0 or n.get_meta("middle", Vector3.INF).distance_to(where(a)) < 5.0:
			n.only = ""
			n.hurt(100000.0, Vector3.UP, main.player)
	if s.has("node"):
		s["node"].hide()
	main.mission.fire(p.get("Event", ""))


# ---- buttons in the right order

func puzzle(a: Dictionary) -> void:
	var p: Dictionary = a["properties"]
	var z := {"actor": a, "right": [], "wrong": [], "pushed": [], "on": not p.get("bPuzzleInitiallyDisabled", false), "done": false}
	for n in ["", "[1]", "[2]", "[3]", "[4]", "[5]", "[6]", "[7]"]:
		if p.get("CorrectPuzzleMoverTag" + n):
			z["right"].append(String(p["CorrectPuzzleMoverTag" + n]).to_lower())
		if p.get("IncorrectPuzzleMoverTag" + n):
			z["wrong"].append(String(p["IncorrectPuzzleMoverTag" + n]).to_lower())
	puzzles.append(z)
	if not z["on"]:
		later(func():
			for t in z["right"] + z["wrong"]:
				for x in main.movers.get(t, []):
					if not z["on"] and not x["open"]:
						main.swing(x, true, true), 0.2)


func puzzle_starts(a: Dictionary) -> void:
	for z in puzzles:
		if z["actor"] == a and not z["on"]:
			for t in z["right"] + z["wrong"]:
				for x in main.movers.get(t, []):
					if x["open"]:
						main.swing(x, false, true)
			await get_tree().create_timer(1.0, false).timeout
			z["on"] = true


## A button may be pushed only while its puzzle is on and not solved.
func may_push(tag: String) -> bool:
	return puzzles.all(func(z): return not tag in z["right"] + z["wrong"] or z["on"] and not z["done"])


func pushed(m: Dictionary, tag: String) -> void:
	for z in puzzles:
		if not z["on"] or z["done"] or not tag in z["right"] + z["wrong"]:
			continue
		if not m["open"]:
			z["pushed"].erase(tag)
			return
		z["pushed"].append(tag)
		if z["pushed"].size() < z["right"].size():
			return
		var p: Dictionary = z["actor"]["properties"]
		main.mission.fire(p.get("FinishEvent", ""))
		var good: bool = z["pushed"] == z["right"] if p.get("PuzzleType", 0) == 1 else z["right"].all(func(t): return t in z["pushed"])
		var all: Array = z["pushed"]
		z["pushed"] = []
		if good:
			z["done"] = true
			fire_all(p, "SuccessEvent")
		else:
			fire_all(p, "FailureEvent")
			main.say("stoneelevatorstop", main.player.global_position)
			for t in all:
				for x in main.movers.get(t, []):
					main.swing(x, false, true)


# ---- what blocks the way and what breaks

func field(name_: String, on: bool) -> void:
	main.shown(name_, on)
	main.mission.state[name_]["on"] = on
	if main.blocked.has(name_):
		main.blocked[name_].enabled = not on


func breaks(a: Dictionary, much: float, end: Callable) -> StaticBody3D:
	if not main.nodes.has(a["name"]):
		return null
	var body: StaticBody3D = main.nodes[a["name"]][1]
	var firm := body.get_child_count() > 0
	if not body.get_script():
		var meta : Variant = body.get_meta("stuff", "metal")
		body.set_script(load("res://breakable.gd"))
		body.set_meta("stuff", meta)
	body.health = much
	body.full = much
	body.at_end = end
	body.add_to_group("breaks")
	body.set_meta("actor", a["name"])
	if firm:
		var m: MeshInstance3D = main.nodes[a["name"]][0]
		body.set_meta("middle", (m.global_transform * m.get_aabb()).get_center())
	return body


## The screens at the tutorial's shooting ranges are of the kind that explodes, but show how many boards have fallen: a picture for each number.
func counts(a: Dictionary) -> bool:
	var p: Dictionary = a["properties"]
	return p.get("bUseInteraction", false) and not p.get("bSelfDestroy", true) and not p.get("InteractionMatieralList", []).is_empty()


func numbers(a: Dictionary) -> Array:
	return a["properties"]["InteractionMatieralList"].map(func(r): return "%s.utx.%s" % [Mission.object(r).get_slice(".", 0), Mission.object(r).get_extension()])


func one_more(a: Dictionary) -> void:
	var s: Dictionary = main.mission.state[a["name"]]
	var list := numbers(a)
	s["shown"] = mini(s.get("shown", 0) + 1, list.size())
	var picture: String = list[s["shown"] - 1]
	var m: MeshInstance3D = main.nodes[a["name"]][0]
	var i: int = a["properties"].get("InteractionSkinID", 0)
	var skin := m.get_active_material(i).duplicate() as ShaderMaterial
	if skin and main.looks.textures.has(picture + "_c"):
		skin.set_shader_parameter("picture", main.looks.textures[picture + "_c"])
		skin.set_shader_parameter("bumps", main.looks.textures.get(picture + "_n"))
		m.set_surface_override_material(i, skin)


func explosive(a: Dictionary) -> void:
	var p: Dictionary = a["properties"]
	if counts(a):
		main.looks.need(numbers(a))
		return
	var much: float = p.get("Health", p.get("MaxDamage", 0.0))
	var b := breaks(a, much if much > 0.0 else INF, func(): burst(a))
	if b and p.get("DestroyerClassName"):
		b.only = {"C4Weapon": "c4", "SuperSoldierGun": "kull", "StaffWeapon": "staff"}.get(String(p["DestroyerClassName"]), "")
	if b and not p.has("Health") and not p.has("MaxDamage"):
		b.health = INF                                          # only a script sets it off


func burst(a: Dictionary) -> void:
	var s: Dictionary = main.mission.state[a["name"]]
	if s.get("burst", false):
		return
	s["burst"] = true
	var p: Dictionary = a["properties"]
	var at := where(a)
	if main.nodes.has(a["name"]):
		at = main.nodes[a["name"]][1].get_meta("middle", at)
		if main.nodes[a["name"]][1].get_script():
			main.nodes[a["name"]][1].broken = true
	var sounds: Array = p.get("ExplosionSoundList", [])
	var noise := Mission.object(sounds.pick_random() if sounds else p.get("ExplosionSound")).get_extension().to_lower()
	var wide: float = clampf(p.get("BlastRadius", 200.0) / 100.0, 1.0, 30.0)
	blast(at, wide, minf(p.get("BlastDamage", 0.0), 1500.0), null, noise if noise else "explosion1")
	if p.get("BlastDamage", 0.0) > 20000.0:                   # a missile takes the strongest door with it: the bunker's in mission 19, which would hang half shut in the only way
		for d in main.actors.values():
			if d["class"] == "SGC_DestructibleSecurityDoor" and where(d).distance_to(at) < wide and main.nodes.has(d["name"]) and main.nodes[d["name"]][1].has_method("hurt"):
				main.nodes[d["name"]][1].hurt(p["BlastDamage"], Vector3.UP, null)
	if main.nodes.has(a["name"]):
		if p.get("PostExplosionStaticMesh") or p.get("bHideOnDeath", true) == false:
			scorch(main.nodes[a["name"]][0])
		else:
			main.shown(a["name"], false)
	for e in p.get("ExplosionEventList", []):
		main.mission.fire(e)
	if not (main.later_map and p.get("DestroyerClassName", "") == "C4Weapon"):      # in the original a planted charge never breaks these: the script calls what they would call, and twice would put the force field of mission 15 up again
		main.mission.fire(p.get("Event", ""))


## Burnt black.
func scorch(n: Node3D) -> void:
	var soot := StandardMaterial3D.new()
	soot.albedo_color = Color(0.03, 0.027, 0.025, 0.82)
	soot.roughness = 1.0
	soot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for m in ([n] if n is MeshInstance3D else []) + main.meshes(n):
		m.material_overlay = soot


func blast(at: Vector3, wide: float, damage: float, by: Node3D, noise := "explosion1") -> void:
	main.say(noise if main.has_sound(noise) else "explosion1", at, 2.0, randf_range(0.95, 1.05), 0.0, 30.0)
	main.fx.flash(at, Color(1, 0.6, 0.25), 9.0, 0.45, maxf(wide * 3.0, 8.0))
	main.fx.streaks(at, Vector3.UP, 46, 11.0, 0.9)
	main.fx.cloud(at, Vector3.UP, Color(1.0, 0.45, 0.12, 0.8), minf(0.5 + wide * 0.14, 2.6), 12, 3.4, 0.6, 180.0)
	main.fx.cloud(at + Vector3.UP * 0.5, Vector3.UP, Color(0.1, 0.09, 0.085, 0.7), minf(0.8 + wide * 0.2, 4.0), 16, 2.6, 3.2, 90.0)
	shake(at, wide * 4.0, 0.12, 0.6)
	if damage <= 0.0:
		return
	for who in get_tree().get_nodes_in_group("people") + get_tree().get_nodes_in_group("breaks") + flyers.filter(func(f): return is_instance_valid(f)):
		if who == by and by == main.player and damage < 1000.0:
			continue
		var mid: Vector3 = who.get_meta("middle", who.global_position + Vector3.UP * (0.9 if who is CharacterBody3D else 0.0))
		var d := mid.distance_to(at)
		if d < wide and who.has_method("hurt") and main.clear(at + (mid - at) * 0.1 + Vector3.UP * 0.2, mid - (mid - at) * 0.1):
			who.hurt(damage * (1.0 - d / wide * 0.8), (mid - at).normalized(), by)


func strong_door(a: Dictionary) -> void:
	var p: Dictionary = a["properties"]
	var tag := String(p.get("Tag", "")).to_lower()
	var b := breaks(a, p.get("InitialHealth", 1000.0), func():
		blast(main.nodes[a["name"]][1].get_meta("middle", where(a)), 4.0, 0.0, null)
		main.shown(a["name"], false)
		main.mission.fire(p.get("DestroyedEvent", p.get("Event", ""))))
	if b and p.get("DestroyerClassName"):
		b.only = {"SuperSoldierGun": "kull", "C4Weapon": "c4"}.get(String(p["DestroyerClassName"]), "")


# ---- the Haaken

func pod(a: Dictionary, at: Vector3) -> void:
	var p: Dictionary = a["properties"]
	var c := String(p.get("ConditionTag", ""))
	if c:
		var made := {"name": "calm_" + a["name"], "class": "TriggeredCondition", "properties": {"Tag": c, "bEnabled": true}}
		main.mission.by_tag.get_or_add(c.to_lower(), []).append(made)
		main.mission.state[made["name"]] = {"on": true, "used": false, "count": 0, "enabled": true}
	pods[a["name"]] = {"actor": a, "locked": p.get("bLocked", false), "calm": made_name(c, a), "state": "idle"}
	var b := breaks(a, p.get("Health", 500.0), func(): thaw(a))
	if b:
		pods[a["name"]]["body"] = b
		if p.get("bLocked", false):
			b.full = b.health
			b.health = INF
	var doors_ := []
	for i in 3:                                               # three shells round it, a third of a turn apart
		var turn := i * TAU / 3.0
		doors_.append(turn)
	pods[a["name"]]["doors"] = doors_
	pods[a["name"]]["at"] = at


func made_name(c: String, a: Dictionary) -> String:
	return "calm_" + a["name"] if c else ""


func lock_pod(tag: String, on: bool) -> void:
	for x in pods.values():
		if String(x["actor"]["properties"].get("Tag", "")).to_lower() == tag.to_lower():
			x["locked"] = on
			if x.has("body") and not x["body"].broken:
				x["body"].health = INF if on else x["body"].full


func thaw(a: Dictionary) -> void:
	var x: Dictionary = pods[a["name"]]
	if x["state"] != "idle":
		return
	x["state"] = "thaw"
	var p: Dictionary = a["properties"]
	if x["calm"]:
		main.mission.state[x["calm"]]["enabled"] = false
	main.mission.fire(p.get("ThawInitiatedEvent", ""))
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 1.0, 0.6)
	glow.light_energy = 6.0
	glow.omni_range = 9.0
	main.add_child(glow)
	glow.global_position = x["at"] + Vector3.UP * 3.0
	await get_tree().create_timer(p.get("ThawCycleTime", 10.0), false).timeout
	main.mission.fire(p.get("ThawCompletedEvent", ""))
	if x["state"] != "thaw":
		glow.queue_free()
		return
	x["state"] = "open"
	main.say("haakenshieldopen", x["at"], 0.0, 1.0, 0.0, 20.0)
	main.fx.cloud(x["at"] + Vector3.UP * 2.0, Vector3.UP, Color(0.7, 0.8, 0.78, 0.5), 1.6, 16, 2.0, 3.0, 120.0)
	await get_tree().create_timer(1.6, false).timeout
	glow.queue_free()
	var q: Dictionary = p.duplicate()
	var out: Vector3 = main.floor_under(x["at"] + main.turned(p.get("Rotation", [0, 0, 0])) * Vector3(4.6, 1.0, 0))
	q["Location"] = [out.x * 100.0, out.z * 100.0, out.y * 100.0 + 60.0]
	main.spawn_squad({"name": a["name"], "class": a["class"], "properties": q})


## A pod is fired out into space.
func launch(a: Dictionary) -> void:
	var x: Dictionary = pods[a["name"]]
	if x["state"] in ["gone", "open"]:
		return
	x["state"] = "gone"
	main.say("haakencharge", x["at"], 2.0, 1.0, 0.0, 30.0)
	shake(x["at"], 40.0, 0.06, 5.0)
	await get_tree().create_timer(4.0, false).timeout
	if x["calm"]:
		main.mission.state[x["calm"]]["enabled"] = true
	main.mission.fire(a["properties"].get("FiredEvent", ""))
	if main.nodes.has(a["name"]):
		var body: Node3D = main.nodes[a["name"]][1]
		if main.nodes[a["name"]][0].get_parent() != body:
			main.nodes[a["name"]][0].reparent(body)
		body.collision_layer = 0
		var t := create_tween()
		t.tween_property(body, "position", body.position + Vector3.DOWN * 60.0, 8.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await t.finished
		main.shown(a["name"], false)


func crystal(a: Dictionary, at: Vector3) -> void:
	var p: Dictionary = a["properties"]
	var n := put_model("crystal", at, p)
	var b := StaticBody3D.new()
	b.set_script(load("res://breakable.gd"))
	b.set_meta("stuff", "glass")
	main.add_child(b)
	b.global_position = at
	b.collision_layer = 1
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = maxf(p.get("CollisionRadius", 40.0) / 100.0, 0.4)
	s.height = minf(p.get("CollisionHeight", 200.0) / 50.0, 9.0)
	c.shape = s
	b.add_child(c)
	b.health = p.get("Health", 1000.0)
	b.full = b.health
	b.add_to_group("breaks")
	var l := OmniLight3D.new()
	l.light_color = Color(0.45, 1.0, 0.6)
	l.light_energy = 2.0
	l.omni_range = 7.0
	n.add_child(l)
	var x := {"actor": a, "node": n, "body": b, "holds": []}
	crystals[String(p.get("Tag", "")).to_lower()] = x
	b.at_hit = func(_left): main.fx.chips(b.struck if b.struck != Vector3.INF else at, Vector3.UP, Color(0.4, 0.9, 0.6), 6, 0.04)
	b.at_end = func():
		main.say("glassbreak", at, 2.0, 0.8, 0.0, 25.0)
		main.fx.chips(at, Vector3.UP, Color(0.4, 0.9, 0.6), 60, 0.12)
		main.fx.flash(at, Color(0.5, 1.0, 0.7), 8.0, 0.5, 14.0)
		n.hide()
		b.collision_layer = 0
		for who in x["holds"]:
			if is_instance_valid(who):
				who.turn_coat(false)
		x["holds"] = []
		main.mission.fire(p.get("DeathEvent", ""))


func mind_control(tag: String, whom: String) -> void:
	var x: Dictionary = crystals.get(tag.to_lower(), {})
	var who: Node3D = main.person(whom)
	if x and who and who != main.player and not x["body"].broken:
		x["holds"].append(who)
		who.turn_coat(true)
		main.note("%s is under the crystal's control. Destroy the crystal." % main.full_name(whom), 6.0)


# ---- trains, people who only lie there

func train(a: Dictionary, at: Vector3) -> void:
	var p: Dictionary = a["properties"]
	var t := AnimatableBody3D.new()
	t.sync_to_physics = false
	t.collision_layer = 1
	var n: Node3D = main.copy_of("train")
	t.add_child(n)
	main.add_child(t)
	n.rotation.y = PI / 2
	for m in main.meshes(n):
		m.layers = 1
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(3.6, 5.0, 14.8)
	c.shape = s
	c.position.y = 2.7
	t.add_child(c)
	var to: Vector3 = main.place(p.get("GoalLocation", [0, 0, 0]))
	t.global_position = at
	var way := to - at
	t.rotation.y = atan2(-way.x, -way.z)
	t.visible = false
	t.collision_layer = 0
	trains.append({"node": t, "from": at, "to": to, "speed": p.get("MoveSpeed", 1000.0) / 100.0, "every": p.get("IntervalTime", 60.0), "wait": 4.0, "runs": false, "actor": a})
	main.mission.state[a["name"]]["node"] = t


func run_trains(delta: float) -> void:
	for t in trains:
		var n: AnimatableBody3D = t["node"]
		if not t["runs"]:
			t["wait"] -= delta
			if t["wait"] <= 0:
				t["runs"] = true
				t["wait"] = t["every"]
				n.global_position = t["from"]
				n.show()
				n.collision_layer = 1
				main.loop_at(t["actor"]["name"], "m10_trainloop", n.global_position, 40.0, -4.0)
				if main.loops.has(t["actor"]["name"]):
					main.loops[t["actor"]["name"]].reparent(n)
			continue
		var way: Vector3 = t["to"] - n.global_position
		if way.length() < t["speed"] * delta * 2.0:
			t["runs"] = false
			n.hide()
			n.collision_layer = 0
			main.stop_loop(t["actor"]["name"])
			continue
		n.global_position += way.normalized() * t["speed"] * delta
		for who in get_tree().get_nodes_in_group("people"):
			var d: Vector3 = n.global_basis.inverse() * (who.global_position - n.global_position)
			if absf(d.x) < 2.2 and absf(d.z) < 8.2 and d.y > -1.0 and d.y < 4.0:
				who.hurt(100000.0, way.normalized(), null)


func still_person(a: Dictionary, at: Vector3) -> void:
	var p: Dictionary = a["properties"]
	var file := Kinds.file_of(Mission.object(p.get("Mesh")).to_lower())
	if not FileAccess.file_exists(main.file_of(file)):
		return
	var n: Node3D = main.copy_of(file)
	main.add_child(n)
	n.global_transform = Transform3D(main.turned(p.get("Rotation", [0, 0, 0])), at)
	n.rotate_object_local(Vector3.UP, -PI / 2)
	for m in main.meshes(n):
		m.layers = 2 | 4
	var player_: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	var move_: String = main.move_names(player_).get(String(p.get("myAnim", "")).to_lower(), "")
	if move_:
		player_.play(move_)
		player_.speed_scale = p.get("AnimRate", 1.0)
	main.mission.state[a["name"]]["node"] = n


# ---- places with a will of their own

func volumes_of() -> Array:
	var out := []
	var file: String = main.content.path_join(main.MAP + "/volumes.json")
	for v in JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else []:
		var kind := String(v.get("kind", ""))
		if kind == "" or not kind in ["LadderVolume", "WaterVolume", "PhysicsVolume", "TriggerablePhysicsVolume", "ElectrifiedObject"]:
			continue
		var p: Dictionary = main.actors.get(v["name"], {}).get("properties", {})
		var hurts: float = p.get("DamagePerSec", 200.0 if kind == "ElectrifiedObject" else 0.0)
		if kind.ends_with("PhysicsVolume") and hurts <= 0.0 and not p.get("bWaterVolume", false) and not p.has("Gravity"):
			continue
		var sides := []
		for q in v["planes"]:
			sides.append(Plane(Vector3(q[0], q[1], q[2]), q[3]))
		out.append({"name": v["name"], "kind": "water" if p.get("bWaterVolume", kind == "WaterVolume") else "ladder" if kind == "LadderVolume" else "current" if kind == "ElectrifiedObject" else "pain", "sides": sides, "hurts": hurts,
			"on": p.get("bPainCausing", true) if kind.ends_with("PhysicsVolume") else true, "needs": p.get("HackTags", []), "low": v["low"][1], "high": v["high"][1], "actor": main.actors.get(v["name"], {})})
	return out


func inside(v: Dictionary, at: Vector3, wide := 0.3) -> bool:
	return v["sides"].all(func(q): return q.distance_to(at) < wide)


func feel(delta: float) -> void:
	var p: CharacterBody3D = main.player
	swim = false
	climb = false
	hurt_wait -= delta
	squeeze(delta)
	if p.dead > 0 or p.scripted:
		return
	var here := p.global_position
	for v in volumes:
		if here.y > v["high"] + 1.0 or here.y < v["low"] - 2.5:
			continue
		match v["kind"]:
			"ladder":
				if inside(v, here + Vector3.UP * 0.9, 0.45) or inside(v, here + Vector3.UP * 0.1, 0.45):
					climb = true
			"water":
				if inside(v, here + Vector3.UP * 1.1, 0.0):
					swim = true
				if v["hurts"] > 0 and inside(v, here + Vector3.UP * 0.3, 0.0):
					p.hurt(v["hurts"] * delta, Vector3.ZERO, null, true)
			_:
				var live: bool = v["on"] and (v["needs"].is_empty() or v["needs"].all(func(t): return main.tagged(t).any(func(a): return main.mission.state[a["name"]]["on"])))
				if live and (inside(v, here + Vector3.UP * 0.2, 0.35) or inside(v, here + Vector3.UP * 1.0, 0.35)):
					p.hurt(v["hurts"] * delta, Vector3.ZERO, null, true)
					if v["kind"] == "current" and hurt_wait <= 0:
						hurt_wait = 0.35
						main.say("startelecshock", here, -6.0)
						main.fx.arcs(p, here + Vector3.UP)


## A ceiling that comes down, a lift that sinks on him: when there is no room left between it and the floor he dies.
func squeeze(delta: float) -> void:
	var p: CharacterBody3D = main.player
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.25, p.global_position + Vector3.UP * 1.0, 1))
	var under := false
	if hit and hit["collider"] is AnimatableBody3D and p.is_on_floor():
		for x in main.movers.values():
			under = under or x.any(func(m): return m["body"] == hit["collider"] and m.get("moving", false) and m["keys"][-1]["by"].y < -1.0)
	pressed = pressed + delta if under else 0.0
	if pressed > 0.3:
		pressed = 0.0
		p.hurt(100000.0, Vector3.DOWN, null, true)


func shake(at: Vector3, wide: float, much: float, time: float) -> void:
	shakes.append({"at": at, "wide": maxf(wide, 1.0), "much": much, "time": time, "full": time})


func _process(delta: float) -> void:
	if main.player == null or get_tree().paused:
		return
	var c := get_viewport().get_camera_3d()
	if c:
		var sum := 0.0
		for s in shakes:
			s["time"] -= delta
			sum += s["much"] * clampf(s["time"] / s["full"], 0.0, 1.0) * clampf(1.3 - c.global_position.distance_to(s["at"]) / s["wide"], 0.0, 1.0)
		shakes = shakes.filter(func(s): return s["time"] > 0)
		sum = minf(sum, 0.16)
		c.h_offset = randf_range(-sum, sum)
		c.v_offset = randf_range(-sum, sum)


func _physics_process(delta: float) -> void:
	if main.player == null or main.mission.over or not main.begun:
		return
	flyers = flyers.filter(func(f): return is_instance_valid(f))
	feel(delta)
	run_trains(delta)
	for z in main.mission.zones + main.mission.objectives:
		if z.get("rides", false):
			z["at"] = where(z["actor"])
	for d in doors:                                          # they open by themselves for whoever comes
		if d["at"].distance_to(main.player.global_position) < 3.2:
			for x in main.movers.get(d["tag"], []):
				if not x["open"] and not x.get("moving", false) and x["how"] != "TriggerToggle":
					main.swing(x, true)
	spy()
	if work:
		go_on(delta)


## The marks that he picks out through the binoculars: here he aims at one for a moment, close up.
var spied := 0.0


func spy() -> void:
	if not Input.is_action_pressed("zoom"):
		spied = 0.0
		return
	var c: Camera3D = main.player.camera
	for a in main.actors.values() if Engine.get_physics_frames() % 3 == 0 else []:
		if String(a["class"]) != "BinocularCommandTrigger" or main.mission.state[a["name"]]["used"]:
			continue
		var p: Dictionary = a["properties"]
		var off: Vector3 = where(a) - c.global_position
		if off.length() < p.get("MaxViewDist", 30000.0) / 100.0 and (-c.global_basis.z).angle_to(off) < 0.05 and sees(c.global_position, where(a)):
			spied += 3.0 / Engine.physics_ticks_per_second
			main.note("%s  %d %%" % [p.get("UntriggeredText", "TARGET"), int(clampf(spied / 1.5, 0, 1) * 100)], 0.3)
			if spied > 1.5:
				spied = 0.0
				main.mission.state[a["name"]]["used"] = true
				main.note(String(p.get("TriggeredText", "TARGETED")), 3.0)
				main.mission.fire(p.get("Event", ""))
			return


## Whether nothing stands before a mark. Many wait under the ground until the map lifts them to their place. One may hang close to a wall.
func sees(from: Vector3, mark: Vector3) -> bool:
	return main.clear(from, mark - (mark - from).normalized() * 1.0)


# ---- what an event does to them

## Says whether the class is one of these.
func trigger(a: Dictionary) -> bool:
	var p: Dictionary = a["properties"]
	var s: Dictionary = main.mission.state[a["name"]]
	match String(a["class"]).to_lower():
		"forcefield":
			if main.nodes.has(a["name"]):
				field(a["name"], not s["on"])
				main.say("shieldpowerdown" if not s["on"] else "shieldon", where(a), -4.0)
		"hackingpawn", "decipheringpawn", "c4mission", "alarmpanel":
			if a["class"] == "AlarmPanel":
				s["used"] = false
				main.stop_loop(a["name"])
				s["alarm"] = false
			else:
				s["on"] = not s["on"]
		"skinswapusetrigger":
			s["on"] = not s["on"]
		"sgc_securityreader":
			used(a)
		"puzzletrigger":
			puzzle_starts(a)
		"se_advexplosivemeshactor", "explosivestaticmeshactor":
			if counts(a):
				one_more(a)
			else:
				burst(a)
		"viewshaker":
			var mag: Array = p.get("OffsetMag", [10, 10, 10])
			shake(where(a), p.get("ShakeRadius", 2000.0) / 100.0, clampf(maxf(absf(mag[0]), absf(mag[2])) * 0.0025, 0.02, 0.14), maxf(p.get("OffsetTime", p.get("RotTime", 1.0)), 0.3))
		"haakenpod":
			launch(a)
		"train":
			for t in trains:
				if t["actor"] == a:
					t["wait"] = 0.0
		"hackableobject", "electrifiedobject", "triggerablephysicsvolume", "physicsvolume":
			s["on"] = not s["on"]
			for v in volumes:
				if v["name"] == a["name"]:
					v["on"] = not v["on"]
		"scriptedspawner":
			main.mission.run(a, null)
		"deathglider", "alkeshbomber":
			var n: Variant = s.get("node")
			if n and is_instance_valid(n):
				n.fall()
		"staffcannon":
			pass
		"levelgravitychange":
			var g: Array = p.get("newGravity", [0, 0, -950])
			main.player.light = clampf(-g[2] / 950.0, 0.1, 1.0)
		"autosavecheckpoint":
			s["on"] = true
		_:
			return false
	return true


## He or she has walked into one of the places that are only here.
func touched(a: Dictionary) -> bool:
	var p: Dictionary = a["properties"]
	match String(a["class"]).to_lower():
		"teleporter":
			for x in main.tagged(String(p["URL"])):
				if String(x["class"]) == "Teleporter" and x != a:
					main.player.put(where(x))
					main.player.yaw = main.heading(x["properties"].get("Rotation", [0, 0, 0])) - PI / 2
					for i in main.squad.size():
						main.squad[i].put(main.beside(i))
					break
		"autosavecheckpoint":
			main.mission.state[a["name"]]["used"] = true
			main.mission.fire(p.get("Event", ""))
		_:
			return false
	return true
