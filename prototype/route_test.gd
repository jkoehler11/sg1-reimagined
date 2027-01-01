extends Node
## Walks a mission as a player has to (SG1_ROUTE=1): never put anywhere, only along the ways to the next aim. SG1_ROUTE=drive takes the first vehicle.
## SG1_FROM=x,y,z: only the way out, from there, everything else done. Says where it cannot go on. SG1_VIA=x,y,z;... (the map's own units) are places to pass before the objective of that number of the list.
## In the later missions he has no list of aims: he follows the goals shown, steps on and uses what he finds, waits for whoever leads him, and picks out targets with the binoculars. "helped" counts how often he found
## no way and was put there; the log then says where each way ends. SG1_REACH=[[x,y,z],...] asks at that moment which places he can reach. ROUND, VIEW and AFTER hold what a player sees and he cannot.
var main: Node3D
var clock := 0.0
var path := PackedVector3Array()
var stuck := 0.0
var safe := []
var safe_at := 0.0
var deaths := 0
var hold := 0.0
var fired_then := 0
var quiet_since := 0.0
var past := false
var parked := 0.0                                             # when the car was last looked at, and where it was
var parked_at := Vector3.INF
var best := INF
var aim_name := ""
var aim_ := Vector3.INF
var said := ""
var tries := 0
var told := false
var last_ := false
var open_: NavigationMesh
var via: Array[Vector3] = []
var foot := OS.get_environment("SG1_ROUTE") == "foot"        # leaves the vehicles alone
var aside := 0.0
var side := 1.0
var pinned := 0.0
var hung := 0
var last_there := 0.0
var left_at := -99.0
var back := 0.0
var walked := 0.0
var was := Vector3.INF
var done_ := false
var begun_ := false
const ROUND := {"M19C/Trigger6": [[440, -10240, 330], [300, -10460, 330], [300, -10580, 330], [380, -10700, 340], [500, -10820, 370], [620, -10820, 400], [640, -10940, 370], [640, -11180, 330], [680, -11420, 330], [800, -11540, 330]],      # round rubble that came down after the walking net was made
	"M19D/Trigger14": [[980, -19950, 95], [980, -19400, 351]],      # straight up the ramp of the bunker, not over its side
	"M12A/TriggeredScript7": [[15900, 21200, 6070], [15503, 21150, 6075], [15503, 20500, 5985], [15503, 19000, 5985], [15503, 18450, 6075], [16000, 18300, 6070]],      # over the drawbridge, which the net does not know
	"M12B/Trigger3": [[15040, -5120, 6330], [15040, -5800, 6330], [15040, -6420, 6330]],      # and this one
	"M14A/Trigger5": [[9100, 5620, 9536], [9313, 5842, 9536], [9400, 5600, 8959]],      # down where the grate was
	"M14A/TriggeredScript0": [[7000, -10600, 10304], [6720, -10596, 10304]],
	"M07E/Trigger5": [[-4945, 3400, -4752], [-4950, 3490, -4200], [-5070, 3440, -4096], [-4900, 3650, -4096], [-4680, 3650, -4288]],      # up the ladder from under the planks
	"M07A/DecipheringPawn2": [[-11671, -4760, -3968], [-11671, -5080, -3990]],      # over planks that will not hold for ever
	"M14C/Trigger4": GORGE, "M14C/TriggeredScript4": GORGE,
	"M17B/Trigger57": [[-1400, 1600, -496], [-1400, 1823, -496], [-3790, 1823, -496]], "M17B/Trigger62": [[-3975, 1823, -496], [-3975, 3000, -496]],      # along the air ducts, straight and bent like the VENT
	"M20C/Trigger1": VENT, "M20C/Trigger8": VENT, "M20C/Trigger0": VENT}
const GORGE := [[450, 5000, -3600], [1000, 5150, -3830], [1000, 6200, -4450], [900, 7200, -4500], [900, 8900, -4540], [-700, 9150, -4540]]      # down a slope too steep for the net and on to the gate
const VENT := [[1000, 5830, -1820], [1100, 5700, -1870], [1100, 5600, -1887], [1190, 5475, -1887], [1330, 5420, -1887], [1490, 5390, -1887], [1500, 5080, -1887],
	[1430, 4950, -1887], [1150, 4900, -1887], [1000, 4850, -1887], [960, 4620, -1887], [955, 4560, -1887], [955, 4300, -1100]]      # through a pipe too low for the net, then up its ladder: straight from place to place, bent
const VIEW := {"M19C": [968, -6400, 330], "M19E": [1371, -12233, 530]}                       # where the marks for the binoculars can be seen from
const AFTER := {"M19C/Trigger6": "buildingmover",            # nobody goes there before the missiles have cleared the way
	"M12A/TriggeredScript7": "bridge_lowered",
	"M12B/Trigger3": "bridge",
	"M14A/Trigger5": "ev_06_crate", "M14A/TriggeredScript0": "mev_15_col",
	"M14C/Trigger4": "mo_backtostargate", "M14C/TriggeredScript4": "mo_backtostargate",
	"M17B/Trigger57": "t_09e", "M17B/Trigger62": "t_09b", "M17B/SGUseTrigger3": "never", "M17B/SGUseTrigger5": "never",      # those two only say that a card is missing
	"M17D/C4Mission0": "ev_23t", "M17D/SGUseTrigger2": "never", "M17D/SGUseTrigger4": "never",      # the trolley is only his way up to the crate: hoist()
	"M19D/Trigger14": "leavinggeneratorroomon",
	"M20C/SGUseTrigger0": "never",      # Carter opens that grate; pressed as well, it shuts again
	"M12A/SGUseTrigger3": "never",      # the drawbridge is down already
	"M20A/SGUseTrigger8": "never", "M20A/SGUseTrigger1": "never"}      # that door is Carter's to open; from the far side he would only run back to it
var helped_to := ""
var pictures := 0
var vain := 0                                                # aims he did not reach, one after another
var used_at := {}                                            # switches he pressed, and when
var told_waits := false
var seen := Vector3.ZERO                                     # where he stood a step ago, in scenes too
var low := 0.0                                                # until when he goes bent


func _ready() -> void:
	Engine.time_scale = OS.get_environment("SG1_SPEED").to_float() if OS.has_environment("SG1_SPEED") else 7.0
	Engine.max_physics_steps_per_frame = 32
	Engine.physics_ticks_per_second = 60
	for t in OS.get_environment("SG1_VIA").split(";", false):
		var w := t.split_floats(",")
		via.append(Vector3(w[0], w[2], w[1]) * 0.01)


## SG1_SHUT=x,y,z,radius;...: gates that are closed, which the ways do not know. They end there until the switch behind them has been used.
func shut() -> void:
	var nav: NavigationMesh = main.region.navigation_mesh
	open_ = nav
	var v := nav.get_vertices()
	var new := NavigationMesh.new()
	new.cell_size = nav.cell_size
	new.cell_height = nav.cell_height
	new.agent_radius = nav.agent_radius
	new.set_vertices(v)
	var places := []
	var never := {"M20B": "-1950,1550,1568,800"}                  # its Jaffa shut this door behind them: the way on is upstairs, through the laboratory
	for t: String in (OS.get_environment("SG1_SHUT") + ";" + String(never.get(main.MAP, ""))).split(";", false):
		var w := t.split_floats(",")
		places.append([Vector3(w[0], w[2], w[1]) * 0.01, w[3] * 0.01])
	var deadly: Array = main.devices.volumes.filter(func(x): return x["hurts"] >= 1000.0 and x["on"]) if main.MAP == "M18A" else []      # a room under current: one goes round it
	if places.is_empty() and deadly.is_empty():
		return
	for i in nav.get_polygon_count():
		var p := nav.get_polygon(i)
		var m := Vector3.ZERO
		for q in p:
			m += v[q] / p.size()
		if deadly.any(func(x): return main.devices.inside(x, m + Vector3.UP * 0.5) or Array(p).any(func(q): return main.devices.inside(x, v[q] + Vector3.UP * 0.5))):
			continue
		if not places.any(func(s): return s[0].distance_to(m) < s[1]):
			new.add_polygon(p)
	main.region.navigation_mesh = new


## Without the limit on how much of the map a search looks through.
func way_(map: RID, from: Vector3, to: Vector3, _best: bool) -> PackedVector3Array:
	var ask := NavigationPathQueryParameters3D.new()
	ask.map = map
	ask.start_position = from
	ask.target_position = to
	ask.path_search_max_polygons = 0
	ask.path_search_max_distance = 0.0
	var out := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(ask, out)
	return out.path


# ---- the later missions: he looks round like a player. Whatever can be stepped on or used and has not been is an errand.
var errand := {}
var tried := {}
var been := {}
var hopeless := {}
var missed := {}
var exact := 0.0
var stand := ""
var waited_for := {}
var waited := 0.0
var searched := -99.0
var sniped := 0
var swiped := {}
var helped := 0
var drove := -99.0
var driving := Vector3.INF


## Whether he can step off the end of the way and is there: a ledge no higher than a storey, with nothing between.
func drops(edge: Vector3, to: Vector3) -> bool:
	var down := edge.y + 0.9 - to.y
	return main.later_map and down > 0.4 and down < 4.0 and Vector2(edge.x - to.x, edge.z - to.z).length() < 9.0 and main.clear(edge + Vector3.UP * 0.9, to)


func reaches(to: Vector3, near := 3.0, zone := {}) -> float:
	var p: Vector3 = main.player.global_position
	var w := way_(main.player.get_world_3d().navigation_map, p, to, true)
	if w.is_empty():
		return INF
	var flat := Vector2(w[-1].x - to.x, w[-1].z - to.z).length()
	if w[-1].distance_to(to) > near and flat > (2.2 if near == 2.5 else near * 0.5) and not (zone and flat < zone["wide"] * 0.85 and absf(w[-1].y + 0.9 - to.y) < zone["tall"]) and not drops(w[-1], to):      # into a wide zone is enough
		return INF
	var long := p.distance_to(w[0])
	for i in range(1, w.size()):
		long += w[i].distance_to(w[i - 1])
	return long


var asked := -99.0
var could := false
var asked_for := Vector3.INF


## The same, but not asked every frame.
func can_reach(at: Vector3) -> bool:
	if clock > asked + 1.5 or asked_for.distance_to(at) > 5.0:
		asked = clock
		asked_for = at
		could = reaches(at) < INF
	return could


var last_errand := 0.0


## What the scripts wait for right now: the event, and whose wait it is.
func awaited() -> Array:
	var out := []
	for n in main.mission.doing:
		var w: Array = main.mission.doing[n]
		if String(w[0]).to_lower().trim_prefix("action_") == "waitforevent":
			out.append("%s@%s" % [String(w[1].get("ExternalEvent", "")).to_lower(), n])
	return out


func errands() -> Array:
	var out := []
	var m: Node = main.mission
	for e in awaited():                                       # a script came to wait for it after he had been there: then he goes again
		if not waited_for.has(e):
			waited_for[e] = true
			for n in m.state:
				var it: Dictionary = main.actors.get(n, {})
				if it and String(it["properties"].get("Event", "")).to_lower() == e.get_slice("@", 0) and it["class"] in ["Trigger", "SGUseTrigger"]:
					been.erase(n)
					tried.erase(n)
					missed.erase(n)
	for a in m.switches:
		if AFTER.has(main.MAP + "/" + a["name"]) and not m.heard.has(AFTER[main.MAP + "/" + a["name"]]):
			continue
		if m.state[a["name"]]["on"] and not m.state[a["name"]]["used"]:
			var tag := String(a["properties"].get("Event", "")).to_lower()
			if main.puzzle_tags.has(tag):                          # he knows the answer
				if main.devices.puzzles.any(func(z): return z["on"] and not z["done"] and z["pushed"].size() < z["right"].size() and z["right"][z["pushed"].size()] == tag):
					been.erase(a["name"])
					tried.erase(a["name"])
				else:
					continue
			if main.MAP == "M07A" and String(a["properties"].get("Event", "")).to_lower().rstrip("123") != String(a["properties"].get("Event", "")).to_lower() and tag.begins_with("t_7a_doorsymbol"):      # he has read which symbol opens the door: the one without a number
				continue
			if main.MAP == "M19A" and tag.begins_with("puzzletrigger"):      # two hatches of which one is always shut, and a force field: he knows the order
				var field_on: bool = m.state["ForceField0"]["on"]
				var first_shut: bool = main.movers["puzzlehatch1"][0]["open"]      # their second place is the shut one
				var outside: bool = main.player.global_position.z > 11.2 or main.player.global_position.y > 21.5      # before the building or on its roof, where the switch of the field stands
				if tag == "puzzletriggerf21" and first_shut and outside or tag == "puzzletrigger21" and (not first_shut and not field_on or first_shut and field_on and not outside) or tag == "puzzletriggerf" and field_on and not first_shut:
					been.erase(a["name"])
					tried.erase(a["name"])
				else:
					continue
			out.append([a["name"], main.devices.where(a), true])
	for z in m.zones:
		if AFTER.has(main.MAP + "/" + z["actor"]["name"]) and not m.heard.has(AFTER[main.MAP + "/" + z["actor"]["name"]]):
			continue
		var s: Dictionary = m.state[z["actor"]["name"]]
		if z["actor"]["properties"].get("TriggerType", 0) == 2 and not [m.hero(), "oneill"].any(func(h): return String(z["actor"]["properties"].get("ClassProximityType", "")).containsn(h)):      # for somebody else, or for a car
			continue
		if s["on"] and not s["used"] and (z["actor"]["properties"].get("Event") or z["actor"]["properties"].get("Actions") or z["actor"]["properties"].get("URL")):
			var at: Vector3 = z["at"]
			var by_room := false
			for r in m.rooms:                                    # a room elsewhere works for it: there he goes
				if r["actor"] == z["actor"] and (not by_room or main.player.global_position.distance_to(r["middle"]) < main.player.global_position.distance_to(at)):
					at = r["middle"]
					by_room = true
			out.append([z["actor"]["name"], at, false] if by_room else [z["actor"]["name"], at, false, z])
	for g in main.devices.turrets.values():
		if is_instance_valid(g) and g.enter_event and not g.broken and g.visible:
			out.append([g.name, g.global_position, true])
	return out


## What he came to use is where a player could use it.
func at_hand() -> bool:
	return errand and errand["use"] and main.actors.has(errand["name"]) and main.actors[errand["name"]]["class"] == "DecipheringPawn" and main.mission.in_reach(main.actors[errand["name"]]) or errand and errand["use"] and main.mission.near_hand(errand["at"])


## The switch he came for has worked: one press is enough, a second would undo it.
func pressed() -> bool:
	if not errand or not errand["use"]:
		return false
	var event := String(main.actors.get(errand["name"], {}).get("properties", {}).get("Event", "")).to_lower()
	if not errand.has("from"):
		errand["from"] = Time.get_ticks_msec()
	return event != "" and main.mission.heard.get(event, -1) >= errand["from"]


## A closed door stops him: he swipes his card or presses the switch beside it, as a player would.
func swipe(p: CharacterBody3D) -> void:
	for a in main.mission.switches:
		var card: bool = a["class"] == "SGC_SecurityReader"
		if not card and (a["class"] != "SGUseTrigger" or not main.mission.state[a["name"]]["on"] or main.mission.state[a["name"]]["used"]):
			continue
		if main.devices.where(a).distance_to(p.global_position + Vector3.UP) < (3.0 if card else 4.5):
			var door: Array = main.movers.get(String(a["properties"].get("SecurityDoorTag" if card else "Event", "")).to_lower(), [])
			if door and not door.any(func(x): return x.get("moving", false)) and (not door.any(func(x): return x["open"]) or card and clock > swiped.get(a["name"], -99.0) + 15.0):      # some stand open at first, and their card shuts them: "open" says little
				print("  opens the door with %s" % a["name"])
				swiped[a["name"]] = clock
				if main.MAP == "M04A":
					hold = clock + 20.0                             # until the drawbridge is down
				main.mission.use(a)
				return


## In the warehouse: onto the trolley, up with it, and to the crate on the shelf.
func hoist(p: CharacterBody3D, to: Vector3) -> Vector3:
	var l: Dictionary = main.movers["ut_23t"][0]
	var top: Vector3 = main.place([9420.0, 3640.0, -200.0])
	var on_it: bool = Vector2(top.x - p.global_position.x, top.z - p.global_position.z).length() < 0.9 and absf(p.global_position.y - (-2.0 + (3.18 if l["open"] else 0.0))) < 0.5
	if on_it and not l["open"] and not l.get("moving", false):
		main.mission.use(main.actors["SGUseTrigger4"])
	if l["open"] and not l.get("moving", false):
		if p.global_position.y < 0.0:                         # it went without him
			main.mission.use(main.actors["SGUseTrigger4"])
		return to
	return top


## His way goes up or down a shaft: he calls the lift if it is at the other end, and standing on it he presses the switch that is on it.
func ride(p: CharacterBody3D, next: Vector3) -> void:
	if not main.later_map or absf(next.y - p.global_position.y) < 2.5:
		return
	for tag in main.movers:
		for l in main.movers[tag]:
			if l["how"] != "TriggerToggle" or l["once"] or l.get("moving", false) or absf(l["by"].y) < 2.5 or not is_instance_valid(l["body"]):
				continue
			var off: Vector3 = l["body"].global_position - p.global_position
			if Vector2(off.x, off.z).length() > 9.0:
				continue
			var on := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.4, p.global_position + Vector3.DOWN * 0.8, 1))
			var on_it: bool = on and on["collider"] == l["body"]
			var over_there: bool = ((l["by"].y > 0) == l["open"]) == (next.y > p.global_position.y)      # at the end he wants to go to
			if on_it == over_there:                               # he has arrived, or it stands before him and he only has to step on
				continue
			for a in main.mission.switches:
				var s: Dictionary = main.mission.state[a["name"]]
				var at: Vector3 = main.devices.where(a)
				if a["class"] == "SGUseTrigger" and s["on"] and not s["used"] and String(a["properties"].get("Event", "")).to_lower() == tag and absf(at.y - p.global_position.y - 1.2) < 2.5 and at.distance_to(p.global_position) < 9.0:
					print("  %s the lift with %s" % ["rides" if on_it else "calls", a["name"]])
					main.mission.use(a)
					return


## A car stands there and nothing else is left on foot: a player gets in and drives to where only a car sets something off.
func drives(p: CharacterBody3D) -> Vector3:
	var best_ := INF
	var to := Vector3.INF
	if p.car:
		for z in main.mission.zones:
			var s: Dictionary = main.mission.state[z["actor"]["name"]]
			if s["on"] and not s["used"] and not been.has(z["actor"]["name"]) and String(z["actor"]["properties"].get("ClassProximityType", "")).contains("Hummvee"):
				var far := reaches(z["at"], 6.0)
				if far < 6.0:
					been[z["actor"]["name"]] = true
				elif far < best_:
					best_ = far
					to = z["at"]
		return to
	for c in main.cars:
		if c.visible and not c.get_meta("locked", false) and reaches(c.global_position, 5.0) < best_:
			best_ = reaches(c.global_position, 5.0)
			to = c.global_position
	if to != Vector3.INF and to.distance_to(p.global_position) < 5.0:
		Input.action_press("use")
		Input.action_release.call_deferred("use")
	return to


func explore(delta: float) -> Vector3:
	var p: CharacterBody3D = main.player
	var m: Node = main.mission
	var o: Dictionary = m.objective(true)
	if errand:
		var near := at_hand() or Vector2(errand["at"].x - p.global_position.x, errand["at"].z - p.global_position.z).length() < (2.2 if errand["use"] else maxf(1.0, errand.get("wide", 0.0) if errand["time"] > 12.0 else 0.0)) and absf(errand["at"].y - p.global_position.y) < 3.0
		errand["time"] += delta
		if near or p.post:
			errand["there"] += delta
		var s: Dictionary = m.state.get(errand["name"], {})
		if s.get("used", false) or main.puzzle_tags.has(String(main.actors.get(errand["name"], {}).get("properties", {}).get("Event", "")).to_lower()) and errand["there"] > 1.0 or errand["there"] > 4.0 and not main.devices.work or errand["time"] > 90.0 or errand["time"] > 25.0 and stuck > 8.0:
			if errand["there"] > 0:
				been[errand["name"]] = true
				hold = clock + (8.0 if errand["use"] else 0.0)
				vain = 0
				if errand["use"]:
					used_at[errand["name"]] = clock
			print("  errand %s: %s" % [errand["name"], "done" if s.get("used", false) else "been there" if errand["there"] > 0 else "NOT REACHED"])
			if errand["there"] <= 0 and not told_waits and main.later_map:
				told_waits = true
				waits()
			if errand["there"] <= 0:                              # three times in vain is enough: there may be somebody left to fight instead
				missed[errand["name"]] = missed.get(errand["name"], 0) + 1
				vain += 1
				if vain % 3 == 0:                                    # what he pressed may have shut his way: he presses again what he can, the longest untouched first
					var again := used_at.keys().filter(func(n): return main.MAP != "M19A" and m.state[n]["on"] and not m.state[n]["used"] and main.actors[n]["class"] == "SGUseTrigger" and not main.actors[n]["properties"].get("bTriggerOnceOnly", false) and main.devices.where(main.actors[n]).distance_to(p.global_position) < 40.0)
					again.sort_custom(func(a, b): return used_at[a] < used_at[b])
					if again:
						been.erase(again[0])
						tried.erase(again[0])
						missed.erase(again[0])
						used_at[again[0]] = clock
				if missed.get(errand["name"], 0) >= 3:
					been[errand["name"]] = true
				else:
					for w in m.switches:                              # a lift or a bed that carries him there has gone back: he presses its switch again
						if w["name"] != errand["name"] and w["class"] == "SGUseTrigger" and m.state[w["name"]]["on"] and not m.state[w["name"]]["used"] and main.devices.where(w).distance_to(errand["at"]) < 6.0:
							been.erase(w["name"])
							tried.erase(w["name"])
							tried.erase(errand["name"])
			if p.post and errand["there"] < 14.0:
				return errand["at"]
			if p.post:
				p.leave_post()
			errand = {}
			last_errand = clock
			waited = 0.0
			searched = clock
		else:
			return errand["at"]
	var state_ := "%s" % [m.objectives.map(func(q): return [q["done"], q["active"]])]
	if state_ != stand:                                        # an objective is met: what he could not reach before may be open now
		stand = state_
		for n in missed:
			if missed[n] >= 3:
				been.erase(n)
		missed = {}
	if o and main.MAP in ["M19C", "M19D", "M19E", "M20A", "M20B"] and o["actor"]["properties"].get("Tag", "") in ["PrimaryMissionObjective", "PMO1"]:      # the aim of the whole mission: its mark only lies about
		o = {}
	if o:
		var at: Vector3 = o["at"]
		var gap := p.global_position.distance_to(at)
		if gap < 6.0:                                             # the mark may hang on a crystal or a gun he cannot stand in
			hopeless[o["name"]] = hopeless.get(o["name"], 0.0) + delta * (1.0 if gap < 2.2 else 0.4)
		if hopeless.get(o["name"], 0.0) < 6.0 and can_reach(at):
			for a in m.switches:
				var s: Dictionary = m.state[a["name"]]
				if s["on"] and not s["used"] and main.devices.where(a).distance_to(at) < 5.0 and not tried.has(a["name"]):
					at = main.devices.where(a)
			waited = 0.0
			return at
	if main.cars and (p.car or waited > 6.0):
		if clock > drove + 1.5:
			drove = clock
			driving = drives(p)
		if driving != Vector3.INF:
			return driving
	waited += delta
	if searched > clock - 1.5:
		return Vector3.INF
	searched = clock
	var tired := clock - last_errand > 40.0                    # some fights bring new Jaffa for ever: then he goes on beside them
	if waited > 3.0 and not tired:                             # whoever can be seen from here first
		for x in get_tree().get_nodes_in_group("team1"):
			if x.dead <= 0 and x.visible and not x.holy and x.global_position.distance_to(p.global_position) < 260.0 and (x.get("post") or main.clear(p.global_position + Vector3.UP * 1.6, x.global_position + Vector3.UP * 1.3)):
				x.hurt(100000.0, Vector3.FORWARD, p)
				if x.dead <= 0:                                   # this one a script keeps alive
					x.holy = true
				print("piece shot %s at %.0f m" % [x.kind, x.global_position.distance_to(p.global_position)])
				waited = 2.0
				return Vector3.INF
	if waited > 3.0 or tired:                                 # what a script waits to see broken, and he has in sight
		var wished := awaited().map(func(e): return e.get_slice("@", 0))
		for b in get_tree().get_nodes_in_group("breaks"):
			var list: Variant = main.actors.get(b.get_meta("actor", ""), {}).get("properties", {}).get("ExplosionEventList", [])
			if not b.broken and b.health < 1e8 and b.only != "c4" and list is Array and list.any(func(e): return String(e).to_lower() in wished) and b.global_position.distance_to(p.global_position) < 40.0:
				print("piece shot to pieces: %s at %.0f m" % [b.name, b.global_position.distance_to(p.global_position)])
				b.only = ""
				b.hurt(1e7, Vector3.FORWARD, p)
				waited = 2.0
				return Vector3.INF
	if waited > 4.0 or tired:                                 # a mark for the binoculars that a script waits for
		var asked_ := awaited().map(func(e): return e.get_slice("@", 0))
		for a in main.actors.values():
			if a["class"] == "BinocularCommandTrigger" and not m.state[a["name"]]["used"] and String(a["properties"].get("Event", "")).to_lower() in asked_ and main.devices.where(a).distance_to(p.global_position) < a["properties"].get("MaxViewDist", 30000.0) / 100.0 and main.devices.sees(p.global_position + Vector3.UP * 1.5, main.devices.where(a)):
				print("piece picks out %s through the binoculars" % a["properties"].get("UntriggeredText", ""))
				m.state[a["name"]]["used"] = true
				m.fire(a["properties"]["Event"])
				waited = -20.0                                        # what flies there takes a while
				been = {}
				return Vector3.INF
		if VIEW.has(main.MAP) and p.global_position.distance_to(main.place(VIEW[main.MAP])) > 3.0 and main.actors.values().any(func(a): return a["class"] == "BinocularCommandTrigger" and not m.state[a["name"]]["used"] and String(a["properties"].get("Event", "")).to_lower() in asked_):
			searched = 0.0                                         # not to be seen from here: he goes up to where it is
			return main.place(VIEW[main.MAP])
	if waited > 4.0 or tired:                                  # somebody who leads the way stands and waits for him
		for n in m.doing:
			var w: Array = m.doing[n]
			if is_instance_valid(w[2]) and w[2] != p and String(w[0]).to_lower().trim_prefix("action_") in ["sgwaitforplayer", "waitforplayer"]:
				var key := "%s step %s" % [n, (w[2].global_position / 3.0).round()]      # he may wait at several places
				if not been.has(key) and not tried.has(key) and w[2].global_position.distance_to(p.global_position) > 2.5 and reaches(w[2].global_position) < INF:
					tried[key] = m.fired
					last_errand = clock
					errand = {"name": key, "at": w[2].global_position, "use": false, "there": 0.0, "time": 0.0}
					print("piece errand at %.0f s: to %s, who waits for him, %.0f m" % [clock, w[2].get("tag"), w[2].global_position.distance_to(p.global_position)])
					return errand["at"]
	if waited > 5.0 or tired:
		var best_ := INF
		var pick := []
		for e in errands():
			if not been.has(e[0]) and (not tried.has(e[0]) or tried[e[0]] < main.mission.fired - 3):      # again only after something has happened
				var far := reaches(e[1], 2.5 if e[2] else 2.0, e[3] if e.size() > 3 else {})
				if far == INF and ROUND.has(main.MAP + "/" + String(e[0])):      # over something the net does not know
					far = reaches(main.place(ROUND[main.MAP + "/" + String(e[0])][0]), 2.0)
				if far < best_:
					best_ = far
					pick = e
		if pick:
			tried[pick[0]] = main.mission.fired
			last_errand = clock
			errand = {"name": pick[0], "at": pick[1], "use": pick[2], "there": 0.0, "time": 0.0, "wide": pick[3]["wide"] * 0.87 if pick.size() > 3 else 0.0}
			var round_: Array = ROUND.get(main.MAP + "/" + String(pick[0]), [])
			if main.MAP == "M07E" and round_ and p.global_position.y > main.place(round_[0]).y + 2.5:
				round_ = []                                        # he did not fall through them
			if main.MAP == "M14A" and round_ and p.global_position.y < main.place(round_[0]).y - 2.5:
				round_ = []                                        # he is down there already
			if main.MAP == "M20C" and round_ and p.global_position.y > -14.0:
				round_ = []                                        # he is up the ladder already
			for x in round_:
				via.append(main.place(x))
			print("piece errand at %.0f s: %s %s at %s, %.0f m" % [clock, main.actors.get(pick[0], {}).get("class", "turret"), pick[0], (pick[1] * 100).round(), best_])
			return pick[1]
	if waited > 8.0:                                          # nothing to go to: is there somebody to be shot from afar?
		var any := false
		for x in get_tree().get_nodes_in_group("team1") + main.devices.flyers:
			if is_instance_valid(x) and x.team == 1 and x.dead <= 0 and x.visible and x.global_position.distance_to(p.global_position) < (1200.0 if x in main.devices.flyers else 400.0) and not x.holy:
				x.hurt(100000.0, Vector3.FORWARD, p)
				any = true
				print("piece sniped %s at %.0f m" % [x.kind, x.global_position.distance_to(p.global_position)])
				break
		if not any:
			for b in get_tree().get_nodes_in_group("breaks"):
				if not b.broken and b.health < 1e8 and b.only != "c4":
					print("piece shot to pieces: %s at %.0f m" % [b.name, b.global_position.distance_to(p.global_position)])
					b.only = ""
					b.hurt(1e7, Vector3.FORWARD, p)
					any = true
					break
		if any:
			waited = 6.0
			tried = {}
			hopeless = {}
	var left := errands().filter(func(e): return not been.has(e[0]))
	if main.mission.fired != fired_then or main.mission.scene_on:                       # something still goes on: a car on its way, a talk
		fired_then = main.mission.fired
		quiet_since = clock
	if (waited > 45.0 or tired) and (clock - quiet_since > 75.0 or clock - last_errand > 180.0) and left and helped < 8:             # no way there: the test is put there, and says so
		var e: Array = left[0]
		for x in left:
			if x[1].distance_to(p.global_position) < e[1].distance_to(p.global_position):
				e = x
		helped += 1
		last_errand = clock
		print("piece HELPED at %.0f s from %s to %s %s at %s" % [clock, (p.global_position * 100).round(), main.actors.get(e[0], {}).get("class", ""), e[0], (e[1] * 100).round()])
		for x in (JSON.parse_string(OS.get_environment("SG1_REACH")) if OS.get_environment("SG1_REACH") else []):      # places asked about, in the original's centimetres
			print("  reach %s: %.1f" % [x, reaches(main.place(x), 1.0)])
		for x in left:                                        # why it had to: where the way to each of them ends
			var w := way_(p.get_world_3d().navigation_map, p.global_position, x[1], true)
			print("  no way to %s at %s: it ends at %s, begins at %s" % [x[0], (x[1] * 100).round(), (w[-1] * 100).round() if w else "nothing", (w[0] * 100).round() if w else "nothing"])
		if helped == 1:
			waits()
		if helped_to == e[0]:                                 # twice to the same place is of no use
			been[e[0]] = true
		helped_to = e[0]
		p.put(e[1] + Vector3.UP * 0.3)
		safe = []
		if not e[2] and e[1].y - p.global_position.y > 1.5:       # a zone in a shaft: he falls through it
			p.global_position = e[1]
		was = Vector3.INF
		tried = {e[0]: main.mission.fired}
		hopeless = {}
		errand = {"name": e[0], "at": e[1], "use": e[2], "there": 0.0, "time": 0.0}
		return e[1]
	return Vector3.INF


func goal() -> Vector3:
	if via:
		return via[0]
	if main.later_map:
		return explore(get_physics_process_delta_time())
	var o: Dictionary = main.mission.objective(true)
	for a in main.mission.switches:                           # something to use near the aim
		var s: Dictionary = main.mission.state[a["name"]]
		var at: Vector3 = main.place(a["properties"]["Location"])
		if o and s["on"] and not s["used"] and at.distance_to(o["at"]) < 14.0:
			return at
	return o["at"] if o else Vector3.INF


func _physics_process(delta: float) -> void:
	var p: CharacterBody3D = main.player
	if done_ or not p or not main.begun:
		return
	if clock == 0.0:
		shut()
	clock += delta
	if main.later_map:                                        # he cannot die here: where a player would, he is set back to where he stood some seconds before
		if seen.distance_to(p.global_position) > 3.0 + p.velocity.length() * delta * 1.5:         # brought somewhere else in one step, by a scene as well, not fallen
			safe = []
			if seen != Vector3.ZERO and seen.distance_to(p.global_position) > 30.0:      # what he was after is behind him now, as on the other side of the gate
				errand = {}
				via.clear()
				path = PackedVector3Array()
		seen = p.global_position
		if p.health < 400.0 and clock > 5.0 and safe:
			deaths += 1
			print("piece DIED at %.0f s at %s, back to %s" % [clock, (p.global_position * 100).round(), (safe[0] * 100).round()])
			p.put(safe[0] + Vector3.UP * 0.2)
			p.velocity = Vector3.ZERO
			path = PackedVector3Array()
			was = Vector3.INF
			hold = clock + 8.0
		elif (p.is_on_floor() or p.get_real_velocity().length() < 0.3) and safe and safe[0 if main.MAP == "M04A" else -1].y - p.global_position.y > 14.0:      # nobody lives through such a fall
			print("piece FELL from %s to %s" % [(safe[-1] * 100).round(), (p.global_position * 100).round()])
			p.put(safe[0] + Vector3.UP * 0.2)
			was = Vector3.INF
			path = PackedVector3Array()
		elif p.is_on_floor() and clock - safe_at > 1.0:
			safe_at = clock
			safe.append(p.global_position)
			if safe.size() > (15 if main.MAP == "M04A" else 4):      # one slides a long way down into that chasm
				safe.pop_front()
	p.health = 1000.0
	if main.mission.scene_on:
		main.mission.skip = clock > 3.0 and not (begun_ and OS.has_environment("SG1_WATCH"))
		if begun_:
			via.clear()                                            # a scene moved him on
		if begun_ and fmod(clock, 1.0) < delta:
			print("  scene %.0f s: he is at %s, lift %s" % [clock, (p.global_position * 100).round(), main.movers.get("m_pdlift", []).map(func(m): return (m["body"].global_position * 100).round())])
		Input.action_release("forward")
		return
	if main.leaving:
		end("the next map")
		return
	if OS.has_environment("SG1_FROM") and not begun_ and clock > 15.0:          # only the way out, from here on
		begun_ = true
		var w := OS.get_environment("SG1_FROM").split_floats(",")
		for o in main.mission.objectives:
			var out_: bool = String(o["actor"]["properties"].get("Tag", "")) == "MO_Transition"
			o["done"] = not out_
			o["active"] = out_
		p.put(Vector3(w[0], w[2], w[1]) * 0.01 + Vector3.UP * 0.2)
		was = Vector3.INF
		return
	if was != Vector3.INF:
		walked += was.distance_to(p.global_position)
	was = p.global_position
	for x in get_tree().get_nodes_in_group("team1"):          # who stands in the way for long
		if x.global_position.distance_to(p.global_position) < (30.0 if main.later_map else 14.0) and x.dead <= 0 and x.awake:
			x.hurt((200.0 if main.later_map else 60.0) * delta, Vector3.FORWARD, p)
	for x in main.devices.flyers:
		if x.team == 1 and x.dead <= 0 and x.file == "drone" and x.global_position.distance_to(p.global_position) < 30.0:
			x.hurt(100.0 * delta, Vector3.FORWARD, p)
	if main.devices.work or p.post or p.scripted:
		Input.action_release("forward")
		if p.post:
			explore(delta)
		stuck = 0.0
		return
	if clock < hold and (main.movers.values().any(func(l): return l.any(func(m): return m.get("moving", false))) or hold - clock > 6.0):      # a bridge that comes down, a door that opens
		Input.action_release("forward")
		return
	var to := goal()
	if to == Vector3.INF:
		Input.action_release("forward")
		stuck = 0.0 if main.mission.scene_on else stuck + delta     # a long talk at the end is no standstill
		if stuck > (100.0 if main.later_map else 40.0) and (not main.later_map or clock - quiet_since > 60.0 or stuck > 420.0):      # as long as something goes on he waits
			end("STUCK without an objective")
		return
	if not via and OS.has_environment("SG1_LAST") and main.mission.objective(true).get("name", "") in ["Leave for the next area", "Take the lift out of the pit"] and not last_:
		last_ = true                                             # places on the way out
		for t in OS.get_environment("SG1_LAST").split(";", false):
			var w := t.split_floats(",")
			via.append(Vector3(w[0], w[2], w[1]) * 0.01)
		return
	var name_: String = errand["name"] if errand else main.mission.objective(true).get("name", "")
	if to != aim_ and main.later_map and name_ == aim_name and to.distance_to(aim_) < 12.0:      # it moves
		aim_ = to
	if to != aim_:
		aim_name = name_
		if not via and open_ and OS.has_environment("SG1_VIA") and aim_ != Vector3.INF and main.mission.objectives.any(func(o): return o["done"]):
			main.region.navigation_mesh = open_
		aim_ = to
		told = false
		best = INF
		stuck = 0.0
		tries = 0
		path = PackedVector3Array()
		var o: Dictionary = main.mission.objective(true)
		if OS.has_environment("SG1_PAST") and o["name"].begins_with(OS.get_environment("SG1_PAST").get_slice(";", 0)) and not past:      # behind a place where only the test gets stuck
			past = true
			var to_: PackedFloat64Array = OS.get_environment("SG1_PAST").get_slice(";", 1).split_floats(",")
			if p.car:
				p.leave_car()
			left_at = clock + 1e6                                  # and on foot from there
			p.put(main.free_place(Vector3(to_[0], to_[1], to_[2])))
		print("piece route %.0f s, %.0f m: to %s, %.0f m away" % [clock, walked, "a place on the way" if via else errand["name"] if errand else o.get("name", ""), to.distance_to(p.global_position)])
	var there := p.global_position.distance_to(to)
	if via and Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < (0.4 if errand and ROUND.get(main.MAP + "/" + errand["name"]) == VENT and via.size() < 4 else 0.6 if main.MAP in ["M19C", "M07E"] else 1.2) and absf(to.y - p.global_position.y) < (0.8 if main.MAP == "M07E" else 2.5):
		via.pop_front()
		return
	if there < best - 0.6:
		best = there
	if path.is_empty() and not p.car or fmod(clock, 4.0) < delta and clock > exact:
		path = way_(p.get_world_3d().navigation_map, p.global_position, to, true)
		var here := "%.0f m left, way ends %.1f m from it" % [there, path[-1].distance_to(to) if path else INF]
		if path and path[-1].distance_to(to) > 15.0 and not told:
			told = true
			print("  THE WAY ENDS at %s, for %s; from the aim back it ends at %s" % [(path[-1] * 100).round(), (to * 100).round(), (way_(p.get_world_3d().navigation_map, to, p.global_position, true)[-1] * 100).round()])
		if fmod(clock, 20.0) < delta:
			print("  %.0f s: %s at %s, %s" % [clock, "driving" if p.car else "on foot", (p.global_position * 100).round(), here])
	if not foot and not p.car and there > 120.0 and main.cars and main.cars[0].global_position.distance_to(p.global_position) < 60.0 and left_at + 25.0 < clock:
		var c: Node3D = main.cars[0]
		path = way_(p.get_world_3d().navigation_map, p.global_position, c.global_position, true)
		if c.global_position.distance_to(p.global_position) < 4.5:
			Input.action_press("use")
			Input.action_release.call_deferred("use")
	if via and there < 20.0 and path and path[-1].distance_to(to) > 2.0:
		path = PackedVector3Array([to])                         # down a ledge, which the ways do not know
	if via and errand and (main.MAP == "M17B" or ROUND.get(main.MAP + "/" + errand["name"]) == VENT and via.size() < VENT.size()):
		path = PackedVector3Array([to])
		low = clock + 1.0
	if not via and at_hand() and main.actors.get(errand["name"], {}).get("class", "") == "DecipheringPawn":
		path = PackedVector3Array([to])                         # he stays before it
	var hoisting: bool = errand and errand["name"] == "C4Mission0" and main.MAP == "M17D"
	if hoisting:
		path = PackedVector3Array([hoist(p, to)])
	var close := 4.0 if p.car else 0.7 if clock > exact else 0.25
	while path.size() > 1 and Vector2(path[0].x - p.global_position.x, path[0].z - p.global_position.z).length() < close:
		path.remove_at(0)
	if (not hoisting and there < 2.6 or hoisting and main.mission.nearest_switch().get("name", "") == "C4Mission0" or not hoisting and errand and errand["use"] and at_hand()) and not p.car and not pressed() and not (main.MAP in ["M17D", "M19A"] and errand and not errand["use"]) and not (foot and main.cars.any(func(c): return c.global_position.distance_to(p.global_position) < 5.0)):
		Input.action_press("use")
		Input.action_release.call_deferred("use")
	if errand and not via and path.size() == 1 and path[0].distance_to(to) > 2.0 and Vector2(path[0].x - p.global_position.x, path[0].z - p.global_position.z).length() < 0.8 and drops(path[0], to):
		path = PackedVector3Array([to])                         # off the ledge
	var next: Vector3 = path[0] if path else to
	var d := next - p.global_position
	p.yaw = atan2(-d.x, -d.z)
	back -= delta
	aside -= delta
	if aside > 0 and not p.car:                              # round what stands there
		p.yaw += side * 1.45
	for k in ["forward", "back", "left", "right"]:
		Input.action_release(k)
	if back > 0:
		Input.action_press("back")
		Input.action_press("left" if tries % 2 else "right")
	else:
		Input.action_press("forward")
		if p.car:                                              # it is steered, not turned
			var off := angle_difference(p.car.rotation.y, p.yaw)
			if absf(off) > 0.06:
				Input.action_press("left" if off > 0 else "right", clampf(absf(off) * 2.0, 0.2, 1.0))
	stuck = stuck + delta if p.velocity.length() < 0.8 else maxf(stuck - delta, 0.0)
	if p.car and clock > parked + 12.0:                       # the wheels turn, but it does not get on: that is stuck as well
		if p.car.global_position.distance_to(parked_at) < 1.5:
			stuck = maxf(stuck, 9.1)
		parked = clock
		parked_at = p.car.global_position
	if best < INF and clock > pinned + 10.0 and not p.car:       # no nearer in ten seconds
		if absf(there - last_there) < 1.0:
			var list := []
			for i in p.get_slide_collision_count():
				var k := p.get_slide_collision(i)
				list.append("%s layer %d normal %s" % [k.get_collider().get_meta("name", k.get_collider().name), k.get_collider().collision_layer, k.get_normal().snapped(Vector3.ONE * 0.1)])
			for tag in main.movers:
				for x in main.movers[tag]:
					if is_instance_valid(x["body"]) and x["body"].global_position.distance_to(p.global_position) < 3.0:
						print("    %s %s open %s moving %s" % [x["body"].name, tag, x["open"], x.get("moving", false)])
			print("  NO NEARER at %s, next %s, touches %s" % [(p.global_position * 100).round(), (next * 100).round(), list])
			hung += 1
			if main.later_map and hung % 2:                       # he may have cut a corner: once more, along the way itself
				exact = clock + 9.0
				path = way_(p.get_world_3d().navigation_map, p.global_position, to, true)
				var map: RID = p.get_world_3d().navigation_map       # on a ledge the net does not know the nearest way may begin behind a wall: first to a part of it he can see
				var eye := p.global_position + Vector3.UP * 0.9
				var near_ := INF
				for i in 48:
					var spot_ := p.global_position + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0) * (0.8 + 0.9 * floorf(i / 16.0))
					var on := NavigationServer3D.map_get_closest_point(map, spot_)
					var far := on.distance_to(p.global_position)
					if Vector2(on.x - spot_.x, on.z - spot_.z).length() < 0.3 and absf(on.y - p.global_position.y) < 1.2 and far < near_ and main.clear(eye, on + Vector3.UP * 0.9):
						near_ = far
						path = PackedVector3Array([on]) + way_(map, on, to, true)
			else:
				aside = 2.2
			side = -side
			swipe(p)
			ride(p, next)
			if hung > 2 and errand:
				errand["time"] = 100.0
			elif hung > 2 and main.later_map:
				hopeless[main.mission.objective(true).get("name", "")] = 99.0
				hung = 0
			if hung > 5 and not main.later_map:
				end("STUCK for a minute at %s" % (p.global_position * 100).round())
				return
		else:
			hung = 0
		pinned = clock
		last_there = there
	if main.later_map and not p.car and p.velocity.length() < 1.5 and clock > low:       # something before his head and nothing before his waist: a vent, he goes in bent
		var ahead := -Basis(Vector3.UP, p.yaw).z * 0.9
		var free_ := func(h: float) -> bool: return main.clear(p.global_position + Vector3.UP * h, p.global_position + Vector3.UP * h + ahead)
		if free_.call(1.0) and free_.call(0.7) and not (free_.call(1.7) and free_.call(1.45)):
			low = clock + 2.5
	if main.MAP == "M20C" and AABB(Vector3(8.0, -11.6, 35.8), Vector3(3.4, 1.6, 10.0)).has_point(p.global_position):
		low = clock + 0.5                                       # the duct above the ladder rises to its grate, and its ceiling with it
	if clock < low:
		Input.action_press("crouch")
	else:
		Input.action_release("crouch")
	if stuck > 5.0 and fmod(stuck, 4.0) < delta and not p.car:
		aside = 1.6
		side = -side
	if fmod(clock, 1.0) < delta and OS.has_environment("SG1_TRAIL"):
		print("  trail %.0f %s next %s" % [clock, (p.global_position * 100).round(), (next * 100).round()])
	if stuck > 2.0 and fmod(stuck, 2.0) < delta:
		Input.action_press("jump")
		Input.action_release.call_deferred("jump")
	if p.car and there < 26.0 and walked > 60.0 and main.MAP == "M02A":      # parks a little way off
		p.leave_car()
		left_at = clock + 60.0
	if p.car and stuck > 9.0:                                # as a player would: get out and see whether it goes on foot
		var c: CharacterBody3D = p.car
		var list := []
		for i in c.get_slide_collision_count():
			var k := c.get_slide_collision(i)
			list.append("%s layer %d at %s normal %s" % [k.get_collider().name, k.get_collider().collision_layer, (k.get_position() * 100).round(), k.get_normal().snapped(Vector3.ONE * 0.1)])
		print("  THE CAR IS STUCK at %s, speed %.1f, touches %s" % [(c.global_position * 100).round(), c.speed, list])
		if tries < 3:                                           # first back a bit and round it
			tries += 1
			stuck = 0.0
			back = 2.5
		else:
			p.leave_car()
			left_at = clock
			stuck = 0.0
	if stuck > 14.0 and main.later_map:        # not there, then something else first
		stuck = 0.0
		hung += 1
		if errand:
			errand["time"] = 100.0
		else:
			hopeless[main.mission.objective(true).get("name", "")] = 99.0
		return
	if stuck > 14.0:
		print("  what is on: ", main.mission.zones.filter(func(z): return main.mission.state[z["actor"]["name"]]["on"] and not main.mission.state[z["actor"]["name"]]["used"]).map(func(z): return z["actor"]["name"]))
		end("STUCK at %s, %.0f m from the aim, next point %s, way ends %.1f m from it" % [(p.global_position * 100).round(), there, (next * 100).round(), path[-1].distance_to(to) if path else INF])


func end(why: String) -> void:
	done_ = true
	Input.action_release("forward")
	print("piece route ends: %s after %.0f s and %.0f m" % [why, clock, walked])
	print("done: ", main.mission.objectives.map(func(o): return "%s%s" % [o["name"].left(28), " +" if o["done"] else " -"]))
	print("kills %d" % main.kills)
	if why != "the next map":
		waits()
	get_tree().quit()


## Says what every script waits for.
func waits() -> void:
	for n in main.mission.doing:
		var w: Array = main.mission.doing[n]
		if String(w[0]).to_lower().trim_prefix("action_") in ["waitforevent", "sgwaitforplayer", "movetopoint", "squadmoveinformation", "waitforplayer", "talk", "squadmovetoplayer"]:
			var him := " (%s at %s)" % [w[2].get("tag"), (w[2].global_position * 100).round()] if is_instance_valid(w[2]) else ""
			print("  waits: %s%s %s %s" % [n, him, w[0], w[1].get("ExternalEvent", w[1].get("DestinationTag", ""))])
